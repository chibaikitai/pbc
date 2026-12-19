# Screen 19: Staircase Evacuation (#20)

Texts are in `assets/data/game_text.gd` (`prompt.stairs.*`).

| When | Text |
|---|---|
| Door prompt | [E] Open Emergency Stairs Door / [E] Close Emergency Stairs Door |
| Before the simulation (PREP) | no text: the player just goes down (no posture, nothing recorded, play continues outside) |
| During the quake | [Door] Take cover! Do not exit during quake |
| On the landing, standing | Stay low on the stairs! Hold [C] to crouch, then go down. |
| Crouching | Keep low... hold the handrail. |
| Descending (black screen) | Going down the emergency stairs. Stay low. then 5F, 4F, 3F, 2F, 1F |
| Arrived (after the quake only; nothing is shown before the simulation) | You reached the ground floor. You are safe outside! |

## Flow

- The emergency stairs door is in the corridor wall right next to the elevator (green STAIRS sign above it; it opens inward, hinged on the right as you face it) (replaces the old dummy door beside the
  elevator). It is a normal door: no elevator is involved.
- After the quake the player opens it and steps onto the landing. Crouching for 0.8 s starts the
  descent; standing keeps the hint on screen.
- The route is recorded (`Route.STAIRS`, phase EVACUATION), the player appears on the ground floor
  outside the building, and the run ends once as a Game Clear (`GameState.complete_evacuation()`,
  then Screen 20 with the "You used the stairs" review).
- Before the simulation (PREP) the stairs work normally: no crouch needed, no route recorded, no Game Clear. During the quake the landing only shows "Take cover!".
