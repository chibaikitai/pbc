# Screen 19: Staircase Evacuation (#20)

Texts are in `assets/data/game_text.gd` (`prompt.stairs.*`).

| When | Text |
|---|---|
| Door prompt | [E] Open Emergency Stairs Door / [E] Close Emergency Stairs Door |
| Before the quake | [Door] Complete preparation first |
| During the quake | [Door] Take cover! Do not exit during quake |
| On the landing, standing | Stay low on the stairs! Hold [C] to crouch, then go down. |
| Crouching | Keep low... hold the handrail. |
| Descending (black screen) | Going down the emergency stairs. Stay low. then 5F, 4F, 3F, 2F, 1F |
| Arrived | You reached the ground floor. You are safe outside! |

## Flow

- The emergency stairs door is at the end of the corridor (green EMERGENCY STAIRS sign, right of the
  elevator). It is a normal door: no elevator is involved.
- After the quake the player opens it and steps onto the landing. Crouching for 0.8 s starts the
  descent; standing keeps the hint on screen.
- The route is recorded (`Route.STAIRS`, phase EVACUATION), the player appears on the ground floor
  outside the building, and the run ends once as a Game Clear (`GameState.complete_evacuation()`,
  then Screen 20 with the "You used the stairs" review).
- Standing on the landing in PREP or during the quake does nothing.
