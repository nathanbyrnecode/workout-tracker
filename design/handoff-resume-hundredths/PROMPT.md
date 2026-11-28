Copy everything below the line into Claude Code, run from the root of the FittenUp Flutter repo, with this folder copied into the repo as `design/handoff-resume-hundredths/`.

---

Implement two new features in the FittenUp Flutter app from a design handoff in `design/handoff-resume-hundredths/`. The reference frames are PNGs in `screens/`. Open and look at each frame before you build the state it shows. Exact sizes and colours are listed at the end of this prompt.

These features build on the strength/cardio exercise types, cardio laps and the Start / Pause / Resume / "Start new lap" controls from the earlier handoff (`design/handoff-units-cardio/`). If that work isn't in the codebase yet, stop and tell me before doing anything else.

## Feature 1: Resume the last exercise

**Frames:** `screens/resume/R1`–`R5`

| Frame | What it shows |
|---|---|
| `R1-resume-strength-expanded.png` | The most recent finished exercise (strength) expanded, with **Resume exercise** at the bottom of the card |
| `R2-resume-cardio-expanded.png` | The same for a finished cardio exercise with 2 laps |
| `R3-after-resume-strength.png` | After resuming strength: the active card is back, its timers carry on from where they stopped, and the bottom buttons are Add set / End exercise |
| `R4-after-resume-cardio-2-laps.png` | After resuming cardio with 2 laps: reopened **paused** on lap 2, and the primary button says Resume |
| `R5-after-resume-cardio-1-lap.png` | After resuming cardio with 1 lap: reopened paused, with no lap list |

**What to build:**

1. **When resume is available:**
   - **Which exercise:** only the most recently ended exercise in the current workout.
   - **When:** only while no other exercise is active.
   - **Otherwise:** older finished exercises never show it, and nothing shows it while an exercise is running.
2. **Where the button goes:**
   - **Collapsed:** the card looks exactly as it does today, with no new button.
   - **Expanded:** when the user expands that card (tapping its header, as today), a full-width **Resume exercise** button appears at the bottom of the card, below its set or lap rows.
   - **Cardio with one lap:** the card has no lap rows, so the button sits directly under the header.
3. **Tapping it:** the exercise leaves the finished list and becomes the active exercise again, using the normal active card for its type. The expanded state is cleared.
4. **Resuming a strength exercise:**
   - **Exercise timer:** "In progress · mm:ss" continues from the value it had when the exercise was ended (00:55 in R3). The time it spent ended does **not** count.
   - **Rest timer:** also continues from its value at the moment it was ended (00:38 in R3).
   - **Sets:** all sets are kept.
   - **Bottom buttons:** go back to **Add set** / **End exercise**.
   - **Ending again:** ending it again saves the updated duration.
5. **Resuming a cardio exercise:**
   - **State:** it reopens in the **paused** state. The laps are unchanged, and the primary button reads **Resume**.
   - **The Resume button:** it continues timing the **latest** lap, which is lap 2 in R4 or the only lap in R5. It must **never** start a new lap.
   - **"Paused for":** the counter starts again from 00:00 at the moment of resuming.
   - **Start new lap:** still available, as before.
6. **Workout totals:** the EX / SETS / KG VOL figures are unchanged by resuming, because it's the same exercise rather than a new one.
7. **Persistence and sync:** the "ended" state and the stored timer values must persist and sync, so resume still works after the app is backgrounded or restarted.

## Feature 2: Cardio timer with hundredths of a second

**Frames:** `screens/cardio-hundredths/H1`–`H4`

| Frame | What it shows |
|---|---|
| `H1-running.png` | Running with one lap. The active time is `10:12.48` |
| `H2-running-with-laps.png` | Running with laps. The total `11:47.79` and each lap (`10:12.48`, `01:35.31` live) show hundredths |
| `H3-paused.png` | Paused. The time is frozen with hundredths (`19:12.55`), in the muted colour |
| `H4-finished.png` | Finished cardio in the workout list. The time is `19:12.55` and the lap rows show `10:12.48` / `09:00.07` |

**What to build:**

1. **Which times change:** every **cardio** time display gains two digits for hundredths of a second, as `mm:ss.cc`, or `h:mm:ss.cc` from an hour upwards. That means:
   - the active-time figure on the cardio card;
   - the lap rows on the cardio card;
   - the finished cardio card's time (where strength shows kg volume);
   - the finished card's expanded lap rows;
   - the lap rows on the workout detail screen.
2. **Style:** the hundredths are the **same font, size, weight and colour** as the rest of the time, separated by a plain `.`. There's no smaller or muted styling; that option was rejected. Use tabular (fixed-width) digits, which Geist Mono already has, so the text never shifts as it counts.
3. **Live updates:**
   - **Running:** the hundredths tick smoothly. Drive this with a `Ticker` or `AnimationController`, not a 10 ms `Timer`.
   - **Performance:** rebuild only the time text (for example with a small `ValueListenableBuilder` or a dedicated widget), not the whole screen.
   - **Paused or finished:** the value is frozen.
4. **Precision:**
   - **Storage:** store and sync cardio lap durations with at least millisecond precision.
   - **Rounding:** truncate (floor) to hundredths when displaying, never round, so the display never runs ahead.
   - **Total:** the total is the sum of the precise laps, then formatted.
5. **What stays as it is:**
   - the workout timer (HH:MM:SS);
   - the strength exercise timer;
   - the rest timer;
   - "Paused for mm:ss";
   - duration text such as "19m 12s" on detail and summary screens.

## How I'd like you to work

1. **Explore first and change nothing yet.** Find:
   - the active and finished exercise cards;
   - the cardio timer logic;
   - the models, storage and sync for exercises and laps;
   - the theme tokens (`lib/theme/app_tokens.dart`, `app_typography.dart`);
   - the existing golden and unit tests.

   Then write me a short plan: the files you'll touch, any model or migration changes, and anything here that conflicts with how the app works now. **Wait for my OK.**
2. **Make a branch** for the work and don't commit to main.
3. **Build Feature 1, then Feature 2**, in separate commits.
4. **Reuse what's there.** Use existing tokens, text styles and widgets, and don't add raw hex colours.
5. **Ask before** running anything against a remote database.
6. **Tests:**
   - **Unit tests for resume:**
     - only the latest ended exercise is eligible;
     - it isn't offered while an exercise is active;
     - for strength, the exercise and rest timers continue from their stored values and the gap is excluded;
     - for cardio, it reopens paused, Resume continues the last lap (with 1 lap and with 2 or more), and no lap is added;
     - ending after resuming saves the correct duration.
   - **Unit tests for hundredths:** the formatter (`mm:ss.cc`, `h:mm:ss.cc`, truncation, values like `09:00.07`) and lap/total precision.
   - **Golden tests** for each frame listed above, in the dark theme.
7. **When you're done:**
   - run the analyzer and the full test suite;
   - compare your goldens with the PNGs;
   - summarise what changed, anything you did differently from this brief and why, and anything I should check on a device.

## Visual details

The colour names are the canvas token names. Map them to the matching tokens in `app_tokens.dart`.

**Resume exercise button:**
- **Spacing:** padding 0 / 16 / 16 inside the card, below the last row.
- **Size and shape:** full width, height 48, radius 14.
- **Colour:** `card2` background.
- **Content:** a centred row with a gap of 8, made of the Lucide `rotate-ccw` icon at 16 and the text "Resume exercise" (15, weight 600, `fg`).

**Hundredths:** they inherit their parent text style exactly:
- active time: Geist Mono 48, weight 500;
- card lap rows: Geist Mono 20, weight 600;
- finished card time: Geist Mono 16, weight 600;
- finished lap rows: Geist Mono 15, weight 600.

The active time is `fg` while running and `muted` while paused or not started, as before.

**Reference values in the frames:**
- **R1 (strength):** ended at 00:55 of exercise time with 00:38 of rest. The workout clock has since moved on to 04:20.
- **R2, R4 and R5:** cardio laps are 10:12 and 09:00, or a single 19:12 lap in R5.
- **H frames:** laps are 612.48 s, 95.31 s and 540.07 s.
