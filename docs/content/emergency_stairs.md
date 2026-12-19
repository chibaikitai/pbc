# Screen 19: Staircase Evacuation (#20)

Texts are in `assets/data/game_text.gd` (`prompt.stairs.*`).

| When | Text |
|---|---|
| Door prompt | [E] Open Emergency Stairs Door / [E] Close Emergency Stairs Door |
| During the quake (on the landing) | [Door] Take cover! Do not exit during quake |
| After the quake, standing on the landing | Stay low on the stairs! Hold [C] to crouch, then go down. |
| Crouching | Keep low... hold the handrail. |
| Descending (black screen) | Walk down slowly. Hold the handrail. Do not run. (stays on screen through the 0.5 s fade and the floor count; 5F, 4F, 3F, 2F, 1F appear in large type above it, 0.5 s each; at least its reading time) |
| Arrived (after the quake only) | You are on the ground floor. Now leave the building. (control returns after the 0.5 s fade in; the line stays for its reading time while the player walks) |

Reading time for these lines: 0.06 s per character, at least 2.5 s (`EmergencyStairs.reading_seconds()`).

## Flow

- The emergency stairs door is at the end of the corridor (green STAIRS sign). It is a normal door (open/close with [E])
  (a black barred sliding door that slides sideways into the wall). No elevator is involved.
- Before the simulation (PREP) the stairs work normally: stepping onto the landing goes down at
  once. No crouch, nothing recorded, no text. During the quake only "Take cover!" shows.
- After the quake the player crouches on the landing for 0.8 s to go down. The route is recorded
  (`Route.STAIRS`, phase EVACUATION).
- Either way the player ends on the 1F lobby floor right next to the elevator (a silver slatted
  double gate and a STAIRS sign on the wall beside it), with control back.
- The stairs do not end the run. The run ends at the evacuation shelter (`ShelterGoal`, which
  calls `GameState.complete_evacuation()`); the final review then shows "You used the stairs".
