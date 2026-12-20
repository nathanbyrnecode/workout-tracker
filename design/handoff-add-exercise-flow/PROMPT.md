Copy everything below the line into Claude Code, run from the root of the FittenUp Flutter repo, with this folder copied into the repo as `design/handoff-add-exercise-flow/`.

---

Rebuild the "add exercise" flow in the FittenUp Flutter app from a design handoff in `design/handoff-add-exercise-flow/`. The reference frames are PNGs in `screens/`. Open and look at each frame before you build the state it shows. Exact sizes and colours are in the "Visual spec" section at the end.

This builds on the earlier handoffs:

- `handoff-units-cardio`: the Strength/Cardio exercise types and the cardio timer.
- `handoff-resume-hundredths`: resume and the cardio timer's hundredths.

If the Strength/Cardio types aren't in the codebase yet, stop and tell me before doing anything else.

## The problem this solves

Today, adding an exercise means typing its name every time and picking Strength or Cardio separately. The new flow makes every exercise name belong to a type. You pick from exercises you've done before, or create a new one under a type, and then confirm. The type can't be changed after picking, because changing it would mean picking a different exercise.

## The flow at a glance

1. Tapping **Add exercise** (the floating button during a workout) opens the **picker**, a tall bottom sheet (P1–P6).
2. Tapping a past exercise, or creating a new one, swaps the picker for the **confirm sheet** (C1–C3).
3. On the confirm sheet:
   - **Change** reopens the picker, with the current choice ticked (X1).
   - **Add exercise** adds it to the workout as the active exercise.

This **replaces** the current new-exercise sheet with its name field and Strength/Cardio tiles. Remove that sheet once the new flow works.

## Frames → functionality

### 1 · Picker (`screens/1-picker/`)

| Frame | Shows |
|---|---|
| `P1-strength-recent.png` | Opened from Add exercise. The Strength tab is selected and the keyboard is down. The list shows up to 8 recently used strength exercises, each with a summary of last time. |
| `P2-cardio-recent.png` | The Cardio tab, showing only cardio exercises. |
| `P3-one-match.png` | Typed "dea" with the keyboard up. The count shows 1 match (Deadlift), with "dea" in bold. The add-new row is at the top. |
| `P4-many-matches.png` | Typed "press": 8 matches that scroll. Names starting with the text come first. The tab counts show Strength 8, Cardio 0. |
| `P5-no-past-exercises.png` | No past exercises of this type: the "No past strength exercises yet" empty state. |
| `P6-create-new-exercise.png` | Typed "Sled push" with no match. It shows "Add "Sled push" as a new strength exercise" and a no-match note. |

### 2 · Confirm (`screens/2-confirm/`)

| Frame | Shows |
|---|---|
| `C1-past-strength.png` | Picked Bench press. The card shows the name, "Strength" and "Last time: 3 sets · top 70 kg · Today", plus the Change and Add exercise buttons. |
| `C2-past-cardio.png` | Picked Treadmill run. The card shows "Cardio" and "Last time: 19:12 · 4 Oct". |
| `C3-new-exercise.png` | Created "Sled push". The card shows "Strength" and "New exercise" in the accent text colour. |

### 3 · Change (`screens/3-change/`)

| Frame | Shows |
|---|---|
| `X1-change-current-ticked.png` | Change was tapped from C1. The picker reopens on that exercise's tab with Bench press ticked. |

## What to build

### Exercise library (data)

- **Library contents**: a per-user library of exercise names, where each name belongs to exactly one type (strength or cardio). Store it as its own model with `name`, `type`, `createdAt` and `lastUsedAt`.
- **Backfill**: build it from the exercises in the user's existing workouts. If the same name was used with both types, keep the type it was used with most recently.
- **Unique names**: a name is unique per user, compared case-insensitively after trimming, across both types.
- **Recent order**: "recent" means sorted by `lastUsedAt`, newest first. Adding an exercise to a workout updates its `lastUsedAt`.
- **"Last time" summary** for each library entry, taken from the latest workout that used it:
  - **Strength**: "N sets · top X kg · <date>", where top is the heaviest set, converted to kg if it was logged in lb.
  - **Cardio**: "Cardio · mm:ss · <date>", using the active time with no hundredths.
  - **Date**: "Today", "Yesterday", otherwise "d MMM", for example "4 Oct". September is written "Sept".
- **Storage**: it must persist locally and sync, like the rest of the app's data. Write the migration, and **ask me before running anything against a remote database**.

### Picker

- **Opening**: it opens from Add exercise on the Strength tab, with the search box empty and the **keyboard down**. The keyboard only appears when the search field is tapped, and the sheet then sits above it.
- **Header**: the title "Choose exercise", then a search field (placeholder "Search or type a new name", with a clear button while it has text) and a **Cancel** text button.
- **Strength / Cardio tabs**:
  - **Filtering**: they filter everything below them.
  - **Counts**: each tab shows how many library entries of that type match the current search, or the total when the search is empty.
- **Search box empty**: the label "RECENT" with up to 8 entries of the selected type, most recent first.
- **While typing**:
  - **Label**: "1 MATCH" or "N MATCHES".
  - **Matching**: case-insensitive, anywhere in the name. Names that **start** with the text come first, then the rest by recency.
  - **Results**: every match is shown, and the list scrolls.
  - **Highlighting**: the matched letters are bold and in the foreground colour, and the rest of the name is muted. With no search, the whole name is in the foreground colour.
- **Add-new row**:
  - **When it shows**: at the top while there's text, **unless** it exactly matches an existing name of either type.
  - **Wording**: 'Add "<typed name>" as a new strength exercise' (or cardio, from the selected tab).
- **No matches for this type** (but the type has history): show 'No past strength exercises match "<text>". It'll be added as a new exercise.'
- **No history for this type**: a centred empty state with a clock icon, "No past strength exercises yet" (or cardio), and "Type a name above to add your first one. Exercises you add will show up here next time."
- **Tapping a row**: goes to the confirm sheet with that exercise.
- **Tapping add-new**: goes to the confirm sheet with a **new** exercise, made of the trimmed name and the selected tab's type. Create the library entry only when **Add exercise** is pressed on the confirm sheet, so backing out leaves nothing behind.
- **Cancel**:
  - **Opened from Change**: goes back to the confirm sheet with the previous choice unchanged.
  - **Otherwise**: closes the flow.

### Confirm sheet

- **Layout**: a normal-height bottom sheet titled "New exercise", holding one summary card and the **Add exercise** button.
- **Summary card**:
  - **Icon**: a lime icon chip showing the dumbbell for strength or the heart-pulse for cardio.
  - **Name**: shortened with an ellipsis if it's too long.
  - **Type**: "Strength" or "Cardio".
  - **Third line**:
    - **For a past exercise**: "Last time: <summary without the 'Cardio ·' prefix>", which wraps onto a second line if needed.
    - **For a new exercise**: "New exercise" in the accent text colour.
  - **Change button**: on the right.
- **Change**: reopens the picker on the chosen exercise's tab, with the search empty, the keyboard down and the current choice ticked.
- **Add exercise**:
  - **Effect**: adds the exercise to the workout as the active exercise, with the exercise timer starting at that moment, as today.
  - **Bottom buttons afterwards**:
    - **Strength**: Add set / End exercise.
    - **Cardio**: the timer is not started and the primary button says Start.
  - **Library**: creates the entry if it's new and updates `lastUsedAt`.

## How I'd like you to work

1. **Explore first and change nothing yet.** Find:
   - the current new-exercise sheet and the floating Add exercise button;
   - the exercise and workout models, storage and sync;
   - the theme tokens (`lib/theme/app_tokens.dart`, `app_typography.dart`);
   - the existing bottom-sheet widgets;
   - the golden and unit tests.

   Then write me a short plan covering:
   - the files you'll touch;
   - the library model and migration, including how you'll backfill it from existing workouts and resolve a name used with both types;
   - anything here that conflicts with the app as it is now.

   **Wait for my OK.**
2. **Make a branch** for the work and don't commit to main.
3. **Build it in this order**, with separate commits: library and migration → picker → confirm sheet → wiring it all up and removing the old sheet.
4. **Reuse what's there.** Use existing tokens, text styles, sheet and button widgets, and don't add raw hex colours. Use the real system keyboard; the keyboard in the PNGs is only there to show the layout.
5. **Tests**:
   - **Unit tests for the library**:
     - the backfill;
     - case-insensitive uniqueness;
     - recent ordering;
     - "last time" summaries for strength (including lb→kg) and cardio;
     - date formatting.
   - **Unit tests for search**:
     - matching anywhere in the name;
     - prefix-first ordering;
     - tab counts;
     - the add-new row being hidden on an exact match in either type.
   - **Unit tests for the flow**:
     - Cancel from a fresh picker compared with Cancel from Change;
     - a new exercise is only saved when it's actually added;
     - the added exercise has the right type, and a cardio one isn't started.
   - **Golden tests** for each of the 10 frames, in the dark theme.
6. **When you're done**:
   - run the analyzer and the full test suite;
   - compare your goldens with the PNGs;
   - summarise what changed, anything you did differently from this brief and why, and anything I should check on a device (keyboard behaviour especially).

## Visual spec

The colour names are the canvas token names. Map them to the matching tokens in `app_tokens.dart`. Small-caps labels are Geist Mono 11, letter-spacing 1.54, `muted`.

**Picker sheet**:
- **Sheet**: top inset 54 from the screen top, `sheet` background, top corners radius 32, padding 10 / 20 / 40, and 16 at the bottom when the keyboard is up. The drag handle is as on other sheets.
- **Title**: "Choose exercise", 22, weight 600, letter-spacing −0.44, 14 below.
- **Search row**:
  - **Field**: height 50, radius 15, `card2` background, 1px border (`line`, or `muted` when focused), padding 0 / 6 / 0 / 14, gap 8.
  - **Field contents**: a search icon 17 in `muted`, input text 17 weight 500, and a clear icon (circle-x 18, `muted`) in a 36×44 tap area.
  - **Cancel**: 16, weight 600, `accentText`, 10 to the right of the field.
- **Tabs**:
  - **Track**: 12 below the search, `card2`, radius 13, padding 3.
  - **Segments**: flex 1, height 38, radius 10, gap 7.
  - **Segment content**: icon 15, label 15 weight 600, and the count in Geist Mono 12 weight 500 `muted`.
  - **Selected**: background `card`, text `fg`.
  - **Unselected**: transparent, text `muted`.
- **Add-new row**:
  - **Size**: 12 below the tabs, height 52, gap 12.
  - **Icon chip**: 36×36, radius 11, 1.5px dashed `line` border, with a plus icon 16 in `muted`.
  - **Text**: 15, one line with an ellipsis.
- **Section label**: 14 above the list.
- **List**:
  - **List area**: fills the remaining height and scrolls.
  - **Rows**: height 62, 1px `line` bottom border, gap 12.
  - **Icon chip**: 36×36, radius 11, `card2`, icon 17 in `muted`.
  - **Name**: 16. The matched part is weight 700 `fg`; the rest is `muted` while searching and `fg` otherwise.
  - **Last-time line**: 12, `muted`, one line.
  - **Tick on the current choice**: a check icon 18 in `accentText`, stroke 2.4.
- **No-match note**: 13, `muted`, 8 below.
- **Empty state**: centred, with an icon chip 48×48 radius 14 `card2` holding a clock icon 22. The title is 16 weight 600 and the body 13 `muted` with line-height 1.45, centred with 24 horizontal padding.

**Confirm sheet**:
- **Sheet**: the standard bottom sheet, padding 10 / 20 / 40, with the title "New exercise" (22, weight 600).
- **Card**: 16 below the title, `card2`, radius 20, padding 14 / 12 / 14 / 14, gap 14.
  - **Icon chip**: 44×44, radius 13, `accent` background, with the icon 20 in `accentInk`.
  - **Text column** (gap 3):
    - **Name**: 18, weight 600, letter-spacing −0.2.
    - **Type**: 13, `muted`.
    - **Third line**: 12, line-height 1.35. "Last time: …" is `muted`; "New exercise" is weight 600 in `accentText`.
  - **Change**: height 44, padding 0 14, radius 13, `card` background, 14 weight 600.
- **Add exercise button**: 16 below the card, `accent` background, `accentInk` text, height 56, radius 18, 16 weight 600.

**Icons**: dumbbell for strength (the same as the existing Gym icon), Lucide `heart-pulse` for cardio, and Lucide `search`, `circle-x`, `plus`, `clock` and `check`.
