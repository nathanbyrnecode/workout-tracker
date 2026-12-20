-- The exercise library: the exercises a user can add to a workout
-- (dev/decisions.md 24).
--
-- public.exercises holds one row each time an exercise is performed. Its new
-- library_id says which library exercise that was. Sets reach the library
-- through their exercise.
--
-- Nothing existing is changed or removed: past exercises get a library entry
-- and a link, and keep their name.

-- 1. The library. The app creates the id, so an exercise can be added and
-- linked with no signal. A name is unique within its type for each user,
-- ignoring case and extra spaces; name_key must match exerciseNameKey in
-- lib/data/exercise_library.dart.
create table public.exercise_library (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  name_key text not null generated always as (
    lower(btrim(regexp_replace(name, '\s+', ' ', 'g')))
  ) stored,
  type text not null
    constraint exercise_library_type_check
      check (type in ('strength', 'cardio')),
  created_at timestamptz not null default now(),
  last_used_at timestamptz not null default now(),
  constraint exercise_library_name_check check (name_key <> ''),
  constraint exercise_library_user_type_name_key
    unique (user_id, type, name_key)
);

alter table public.exercise_library enable row level security;

revoke all on table public.exercise_library from anon, authenticated;
grant select, insert, update, delete
  on table public.exercise_library
  to authenticated;
grant select, insert, update, delete
  on table public.exercise_library
  to service_role;

create policy "Users can read their exercise library"
  on public.exercise_library
  for select
  to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

create policy "Users can add to their exercise library"
  on public.exercise_library
  for insert
  to authenticated
  with check (
    (select auth.uid()) is not null and (select auth.uid()) = user_id
  );

create policy "Users can update their exercise library"
  on public.exercise_library
  for update
  to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id)
  with check (
    (select auth.uid()) is not null and (select auth.uid()) = user_id
  );

create policy "Users can delete from their exercise library"
  on public.exercise_library
  for delete
  to authenticated
  using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

-- 2. The link. Removing a library entry only clears it.
alter table public.exercises
  add column library_id uuid
    references public.exercise_library (id) on delete set null;
create index exercises_library_id_idx on public.exercises (library_id);

-- 3. Fill the library from past workouts: one entry for each name and type,
-- spelled as it was most recently. An exercise with no start time of its own
-- counts as used when its workout started.
insert into public.exercise_library (
  id, user_id, name, type, created_at, last_used_at
)
select
  gen_random_uuid(), user_id, name, type, first_used_at, used_at
from (
  select
    workouts.user_id,
    btrim(regexp_replace(exercises.name, '\s+', ' ', 'g')) as name,
    exercises.type,
    coalesce(exercises.start_time, workouts.start_time) as used_at,
    min(coalesce(exercises.start_time, workouts.start_time))
      over same_exercise as first_used_at,
    row_number() over (
      same_exercise
      order by coalesce(exercises.start_time, workouts.start_time) desc,
        exercises.id desc
    ) as recency
  from public.exercises
  join public.workouts on workouts.id = exercises.workout_id
  where coalesce(exercises.start_time, workouts.start_time) is not null
    and btrim(regexp_replace(exercises.name, '\s+', ' ', 'g')) <> ''
  window same_exercise as (
    partition by
      workouts.user_id,
      exercises.type,
      lower(btrim(regexp_replace(exercises.name, '\s+', ' ', 'g')))
  )
) as performed
where recency = 1;

update public.exercises
set library_id = exercise_library.id
from public.workouts, public.exercise_library
where workouts.id = exercises.workout_id
  and exercise_library.user_id = workouts.user_id
  and exercise_library.type = exercises.type
  and exercise_library.name_key =
    lower(btrim(regexp_replace(exercises.name, '\s+', ' ', 'g')));

-- 4. Records a use of one of the caller's library exercises and returns its
-- id, creating it if needed.
--
-- If the caller already has that name under the same type with another id,
-- which happens when two phones create it while offline, the existing entry
-- is used and its id returned. Returns null if there is no usable name.
-- Calling it again with the same values changes nothing. Runs as the caller,
-- so row level security applies.
create function public.use_library_exercise(
  p_id uuid,
  p_name text,
  p_type text,
  p_created_at timestamptz,
  p_used_at timestamptz
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_caller uuid := (select auth.uid());
  v_name text := btrim(regexp_replace(p_name, '\s+', ' ', 'g'));
  v_id uuid;
begin
  update public.exercise_library
  set last_used_at = greatest(last_used_at, p_used_at)
  where id = p_id and user_id = v_caller and type = p_type
  returning id into v_id;
  if v_id is not null then
    return v_id;
  end if;

  if p_id is null or coalesce(v_name, '') = '' then
    return null;
  end if;

  insert into public.exercise_library (
    id, user_id, name, type, created_at, last_used_at
  )
  values (
    p_id, v_caller, v_name, p_type,
    coalesce(p_created_at, now()), coalesce(p_used_at, now())
  )
  on conflict do nothing
  returning id into v_id;
  if v_id is not null then
    return v_id;
  end if;

  update public.exercise_library
  set last_used_at = greatest(last_used_at, p_used_at)
  where user_id = v_caller and type = p_type and name_key = lower(v_name)
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function public.use_library_exercise(
  uuid, text, text, timestamptz, timestamptz
) from public, anon;
grant execute on function public.use_library_exercise(
  uuid, text, text, timestamptz, timestamptz
) to authenticated, service_role;

-- 5. Saves the library entries a device has that the server may not:
--   [ { id, name, type, created_at, last_used_at } ]
create function public.save_library_exercises(entries jsonb)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_entry jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'save_library_exercises needs a signed-in user'
      using errcode = '42501';
  end if;
  if jsonb_typeof(entries) is distinct from 'array' then
    raise exception 'save_library_exercises needs a list of entries'
      using errcode = '22023';
  end if;

  for v_entry in select value from jsonb_array_elements(entries)
  loop
    perform public.use_library_exercise(
      (v_entry ->> 'id')::uuid,
      v_entry ->> 'name',
      v_entry ->> 'type',
      (v_entry ->> 'created_at')::timestamptz,
      (v_entry ->> 'last_used_at')::timestamptz
    );
  end loop;
end;
$$;

revoke all on function public.save_library_exercises(jsonb) from public, anon;
grant execute on function public.save_library_exercises(jsonb)
  to authenticated, service_role;

-- 6. As before, but each exercise's library_id is saved too, and its library
-- entry is created if it has not synced yet. A payload from an older app has
-- no library_id; its exercises are saved without a link.
create or replace function public.save_workout(payload jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_caller uuid := (select auth.uid());
  v_workout_id uuid := (payload ->> 'id')::uuid;
  v_inserted_id uuid;
  v_exercise jsonb;
  v_exercise_position bigint;
  v_exercise_id bigint;
  v_set jsonb;
  v_set_position bigint;
  v_lap_seconds integer[];
  v_lap_ms bigint[];
begin
  if v_caller is null then
    raise exception 'save_workout needs a signed-in user'
      using errcode = '42501';
  end if;
  if v_workout_id is null
    or payload ->> 'start_time' is null
    or payload ->> 'end_time' is null
    or jsonb_typeof(payload -> 'exercises') is distinct from 'array' then
    raise exception 'save_workout needs id, start_time, end_time and exercises'
      using errcode = '22023';
  end if;

  insert into public.workouts (
    id, user_id, start_time, end_time, created_at, title, location_type,
    place_name, place_address, place_lat, place_lng
  )
  values (
    v_workout_id,
    v_caller,
    (payload ->> 'start_time')::timestamptz,
    (payload ->> 'end_time')::timestamptz,
    now(),
    payload ->> 'title',
    payload ->> 'location_type',
    payload ->> 'place_name',
    payload ->> 'place_address',
    (payload ->> 'place_lat')::double precision,
    (payload ->> 'place_lng')::double precision
  )
  on conflict (id) do nothing
  returning id into v_inserted_id;

  if v_inserted_id is null then
    return v_workout_id;
  end if;

  for v_exercise, v_exercise_position in
    select value, ordinality
    from jsonb_array_elements(payload -> 'exercises') with ordinality
  loop
    v_lap_seconds := '{}';
    if jsonb_typeof(v_exercise -> 'lap_seconds') = 'array' then
      select coalesce(array_agg(lap.value::integer order by lap.ordinality), '{}')
      into v_lap_seconds
      from jsonb_array_elements_text(v_exercise -> 'lap_seconds')
        with ordinality as lap(value, ordinality);
    end if;

    v_lap_ms := '{}';
    if jsonb_typeof(v_exercise -> 'lap_ms') = 'array' then
      select coalesce(array_agg(lap.value::bigint order by lap.ordinality), '{}')
      into v_lap_ms
      from jsonb_array_elements_text(v_exercise -> 'lap_ms')
        with ordinality as lap(value, ordinality);
    end if;

    insert into public.exercises (
      workout_id, name, start_time, end_time, exercise_number, type,
      lap_seconds, lap_ms, paused_ms, library_id
    )
    values (
      v_workout_id,
      v_exercise ->> 'name',
      (v_exercise ->> 'start_time')::timestamptz,
      (v_exercise ->> 'end_time')::timestamptz,
      v_exercise_position,
      coalesce(v_exercise ->> 'type', 'strength'),
      v_lap_seconds,
      v_lap_ms,
      coalesce((v_exercise ->> 'paused_ms')::bigint, 0),
      case when v_exercise ->> 'library_id' is not null then
        public.use_library_exercise(
          (v_exercise ->> 'library_id')::uuid,
          v_exercise ->> 'name',
          coalesce(v_exercise ->> 'type', 'strength'),
          (v_exercise ->> 'start_time')::timestamptz,
          (v_exercise ->> 'start_time')::timestamptz
        )
      end
    )
    returning id into v_exercise_id;

    for v_set, v_set_position in
      select value, ordinality
      from jsonb_array_elements(coalesce(v_exercise -> 'sets', '[]'::jsonb))
        with ordinality
    loop
      insert into public.exercise_sets (
        exercise_id, set_number, reps, weight, unit, created_at
      )
      values (
        v_exercise_id,
        v_set_position - 1,
        (v_set ->> 'reps')::integer,
        (v_set ->> 'weight')::double precision,
        coalesce(v_set ->> 'unit', 'kg'),
        coalesce((v_set ->> 'created_at')::timestamptz, now())
      );
    end loop;
  end loop;

  return v_workout_id;
end;
$$;
