# FittenUp handoff: new add-exercise flow

What's in this folder:

- **PROMPT.md** is the prompt to paste into Claude Code. It explains the flow, which frame shows what, what to build (including the exercise library data), how to work, and the visual spec.
- **screens/1-picker/**: P1–P6, the "Choose exercise" picker (recent for each type, one match, lots of matches, no history, creating a new exercise).
- **screens/2-confirm/**: C1–C3, the confirm sheet (a past strength exercise, a past cardio exercise, a newly created one).
- **screens/3-change/**: X1, Change reopening the picker with the current choice ticked.

The screenshots are 2× (780×1688) in the dark theme, taken from the design canvas. The keyboard in some frames is a stand-in to show the layout; the app should use the real system keyboard.

This builds on the earlier `handoff-units-cardio` (exercise types) and `handoff-resume-hundredths` handoffs.

## How to use it

1. Copy this folder into the repo as `design/handoff-add-exercise-flow/`.
2. Open Claude Code at the repo root and paste the text from PROMPT.md, starting below the line.
