# Screen 19: Staircase Evacuation (#20)

Texts are in `assets/data/game_text.gd` (`prompt.stairs.*`).

| When | Text |
|---|---|
| Door prompt | [E] Open Emergency Stairs Door / [E] Close Emergency Stairs Door |
| During the quake (on the landing) | [Door] Take cover! Do not exit during quake |
| After the quake, standing on the landing | Stay low on the stairs! Press [E] to go down. |
| Crouching with [C] | Keep low... hold the handrail. (optional: [E] already goes down) |
| Descending (black screen) | Going down. Stay low. (stays on screen; 5F, 4F, 3F, 2F, 1F appear under it, 0.5 s each) |
| Arrived (after the quake only) | You are on the ground floor. Head outside calmly. (control returns after about 1.8 s; the line stays 4.5 s) |

## Flow

- The emergency stairs door is at the end of the corridor (green STAIRS sign). It is a normal door (open/close with [E])
  (a black barred sliding door that slides sideways into the wall). No elevator is involved.
- Before the simulation (PREP) the stairs work normally: stepping onto the landing goes down at
  once. No crouch, nothing recorded, no text. During the quake only "Take cover!" shows.
- After the quake the player presses [E] on the landing to go down (crouching with [C] for 0.8 s still works). The camera dips low while going down. The route is recorded
  (`Route.STAIRS`, phase EVACUATION).
- Either way the player ends on the 1F lobby floor right next to the elevator (a silver slatted
  double gate and a STAIRS sign on the wall beside it), with control back.
- The stairs do not end the run. The run ends at the evacuation shelter (`ShelterGoal`, which
  calls `GameState.complete_evacuation()`); the final review then shows "You used the stairs".
