# Screen 18: Elevator Trap / Game Over (#19)

Key `elevator_trap` in `assets/data/screen_texts.gd`; prompt key `screen.results_prompt`.

| Part | Text |
|---|---|
| Title (large, red, on top) | GAME OVER |
| Heading (under the title) | TRAPPED IN ELEVATOR! |
| Body | The shaking stopped the elevator between floors.<br>The doors will not open. |
| Prompt | [E] See Results |

## When it shows

- After the earthquake (MITIGATION or EVACUATION phase) the player takes the elevator on the
  apartment floor and presses the **1F** button inside the cab.
- The doors close, the cab seems to start going down, then jolts to a stop (camera shake, dim
  light, display `--`). The doors cannot be opened again.
- The choice is recorded (`Route.ELEVATOR`) and the run ends (`Outcome.GAME_OVER_ELEVATOR`);
  Game Over is terminal. Continuing opens Screen 20 with the GAME OVER title and the
  "trapped in the elevator" review (`review_elevator_trap`, see `education_review.md`).
- Before the quake (PREP) the elevator still works normally.
