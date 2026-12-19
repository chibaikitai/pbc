# Apartment fire and time slip

Texts are in `assets/data/game_text.gd` (`screen.home_fire.*`) and `assets/data/screen_texts.gd`
(`mission_prevent_*`). The hints name the **cause only**. They never tell the player what to do;
the player has to work it out.

## When it happens

The player steps out of the building after the quake while the **gas valve** is open or the
**breaker** is still on, and walks about 16 m away with a clear view of the 6th floor (40 m in
any case). The view turns up by itself to a room on the 6th floor, which is burning.

## Text at the bottom of the screen (one line after another)

| Line | Text | When |
|---|---|---|
| 1 | A room on the 6th floor is on fire. That is your apartment! | always |
| 2 | It seems an electrical leak started the fire. | breaker still on (gas off) |
| 2 | It seems leaking gas started the fire. | gas still open (breaker off) |
| 2 | It seems an electrical leak and a gas leak started the fire. | both still on |

## After the clock runs backwards (mission screen, centre of the screen)

| Cause | Title | Prompt |
|---|---|---|
| Breaker | Prevent the Electrical Leak | [E] Start |
| Gas | Prevent the Gas Leak | [E] Start |
| Both | Prevent the Electrical and Gas Leaks | [E] Start |

## Profile overlay (`P`) after a time slip

Until what is named is prevented, the Current Mission reads (`ScreenTexts.PROFILE_LEAK_MISSIONS`):

| Cause | Text |
|---|---|
| Breaker | Mission: Prevent the Electrical Leak / Your apartment caught fire after you left. Do not let it happen again. |
| Gas | Mission: Prevent the Gas Leak / (same second line) |
| Both | Mission: Prevent the Electrical and Gas Leaks / (same second line) |

## Elevator time slip

Going down in the elevator after the quake: the cab stops between floors, then one line:

> You should never take the elevator after an earthquake.

The clock runs backwards; the player is back in the **corridor outside the door**, with their back to it, looking out over the town. Mission screen: **Get Out Without the Elevator** ([E] Start).

## Going to bed after Mission 1

After the Preparation Score (Next), the player says one line at the bottom, then goes to bed by
themselves (the view moves in front of the bed and the screen fades to black):

> (Yawn) I'm getting really sleepy.

The player is back in the room after the quake, in front of the entrance door with their back to it. Everything they did stays. If they leave again
with both switched off, nothing burns.
