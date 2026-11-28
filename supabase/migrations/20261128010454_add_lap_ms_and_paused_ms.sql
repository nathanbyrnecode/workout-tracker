-- Cardio laps to the millisecond, and the time a resumed exercise spent
-- ended.
--
-- lap_ms holds each lap in milliseconds, in order. Rows saved before this
-- have it empty and keep their whole seconds in lap_seconds, which is still
-- filled so older app versions read laps as before.
--
-- paused_ms is the total time an exercise spent ended before it was resumed.
-- The exercise's duration is end_time - start_time - paused_ms.
alter table public.exercises
  add column lap_ms bigint[] not null default '{}',
  add column paused_ms bigint not null default 0
    constraint exercises_paused_ms_check check (paused_ms >= 0);

-- As before, but each exercise's lap_ms and paused_ms are saved too. A
-- payload from an older app has neither, which means no millisecond laps and
-- no time paused.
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
      lap_seconds, lap_ms, paused_ms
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
      coalesce((v_exercise ->> 'paused_ms')::bigint, 0)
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
