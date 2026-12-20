# MOSHIMO: Earthquake Survival (`disastergame`)

A first-person game about surviving a big earthquake in a small Tokyo apartment (a 1K), made by a
five-person student team. You are an international student living alone. You prepare, the
earthquake hits at night, a fire starts nearby, and you must leave the building and reach the
evacuation shelter (the primary-school gym).

- **Engine:** Godot 4.8, GDScript only (Jolt Physics)
- **Target:** single-threaded WebGL 2.0 web build (`gl_compatibility` renderer)
- **Player text:** English and Japanese (switch on the title screen)
- **Version:** 1.0.0, the end-of-course release of the 3-day PBC (Programming Boot Camp). Play it at <https://moshimobousai.vercel.app>; changes are listed in [CHANGELOG.md](CHANGELOG.md).
- **Rules for the team:** [CLAUDE.md](CLAUDE.md) (short) and [docs/GODOT_RULES.md](docs/GODOT_RULES.md) (full). Read them before you edit.

## Run it

1. Install **Godot 4.8** (standard build, not .NET).
2. Open the project (`project.godot`) and press **Play** (`F5` in the editor). The main scene is `scenes/world/apartment_1k.tscn`.
3. Click **Game Start** on the title screen. Close the editor tab before `git pull` (it rewrites `.tscn` files).

Checks to run before a pull request (see CLAUDE.md section 4 for the details):

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script res://tests/run_tests.gd
```

Godot exits with code 0 even on script errors, so read the output: there must be no `SCRIPT ERROR`, `Parse Error` or `ERROR:`.

## The game in one page

The run has **four phases**, held by the `GameState` autoload: `PREP` -> `QUAKE` -> `MITIGATION` -> `EVACUATION`.
`ScreenFlow` (`scripts/world/screen_flow.gd`) decides which screen comes next; screens never open each other.
Below, each phase is split into **stages** as the player sees them. A stage is a teaching aid, not a new
phase: do not add phases to `GameState` for them.

```mermaid
flowchart LR
    subgraph PREP
        P1[P1 Title] --> P2[P2 Mission 1] --> P3[P3 Go home] --> P4[P4 Search the room] --> P5[P5 Pack the bag] --> P6[P6 Score] --> P7[P7 Go to bed]
    end
    subgraph QUAKE
        Q1[Q1 Shaking] --> Q2[Q2 Take cover]
    end
    subgraph MITIGATION
        M1[M1 Safety Check] --> M2[M2 Phone alert] --> M3[M3 Fire] --> M4[M4 Mission 2] --> M5[M5 Act] --> M6[M6 Entrance door]
    end
    subgraph EVACUATION
        E1[E1 Elevator or stairs] --> E2[E2 Down the stairs] --> E3[E3 Out on the street] --> E4[E4 Street to the gym] --> E5[E5 Gym doors]
    end
    P7 --> Q1
    Q2 --> M1
    M6 --> E1
    E5 --> END[Final result]
    E3 -. gas or breaker still on .-> SLIP[Apartment burns, time slip]
    SLIP -.-> M5
    E1 -. elevator .-> SLIP
```

### PREP: get ready (a calm evening)

| Stage | What the player does and sees | Screen | Ends when |
|---|---|---|---|
| **P1 Title** | Game Start or How to Play Guide. | 01 Title, 02 Guide | Game Start (the run is reset) |
| **P2 Mission 1** | Briefing: you live alone in Tokyo and are on your way home; go home, search the room and prepare your emergency bag. | 03 Mission 1 | `[E] Start` |
| **P3 Go home** | You start on the street across the road from your apartment building (by the 1019 store); cross the road (watch the cars). Top left: "Go to your home: Room 601, 6F" (the phone's Map, `Up`, marks YOUR HOME). Through the entrance, `[E]` unlocks the autolock with your key, take the elevator to 6F; your door is just to the left as you step out. | 04 Exploration | You walk into your flat (the objective changes) |
| **P4 Search the room** | Walk around, find and pick up supplies. `P` Profile, `G` Guide. | 04 Exploration, 05 Profile | The bag is opened |
| **P5 Pack the bag** | Fit items into the grid bag. Priority labels are never shown here. | 06 Bag packing | The bag is packed |
| **P6 Preparation Score** | Not shown here any more: the Preparation Score is part of the final result (Screen 20). | (07 is not used) | The bag is packed |
| **P7 Go to bed** | The player says one line, "(Yawn) I'm getting really sleepy.", then goes to bed **by themselves**: the view moves in front of the bed, the screen fades to black and stays dark for a few seconds. You cannot get into the bed by hand (aiming at it shows nothing). | 08 Bed | The earthquake starts |

### QUAKE: the earthquake (night, you are in bed)

| Stage | What the player does and sees | Screen | Ends when |
|---|---|---|---|
| **Q1 Shaking** | You wake lying in bed, looking at the ceiling. Red text: "EARTHQUAKE! Protect yourself!". `[E]` gets you out of bed (you face away from it). | 09 Earthquake | You are out of bed and crouching |
| **Q2 Take cover** | Hold `[C]` to crouch (a desk to hide under is planned). The sooner the better: cover time is scored. If you never take cover the shaking times out (15 s) and you are hit. | 09 Earthquake | Shaking stops after a short calm |

### MITIGATION: the minutes after the shaking

| Stage | What the player does and sees | Screen | Ends when |
|---|---|---|---|
| **M1 Safety Check** | "Well done, you appear to be uninjured" (took cover) or "Head injury" (no cover: red screen border, slower walking). | 10 Safety Check | `[E] Continue` |
| **M2 Phone alert** | About 1 s later the phone slides up with the earthquake alert (place, magnitude, intensity, tsunami, advice). | 11 Smartphone | `[E]` closes it |
| **M3 Fire noticed** | The view turns to the window; the sky glows red, flames and smoke rise from a nearby house; the text "It looks like there is a fire nearby..." appears. | 12 Nearby fire | The text ends |
| **M4 Mission 2** | Briefing: it is not safe to stay, get ready to leave, take your bag. | 13 Mission 2 | `[E] Start` |
| **M5 Prepare to leave** | Free exploring. Take the backpack (**required**). Closing the gas valve and turning off the breaker (mini games) are not forced, but skipping them has a price (see E3). Putting on a coat is optional. The bag opens (`B`) to look at but cannot be changed any more. The phone (`Up`) has a map. | 14 Exploration, 15 Gas valve, 16 Breaker | You have the backpack |
| **M6 Entrance door** | The entrance door stays shut until you have the backpack: aiming at it shows "You are not ready to evacuate yet". Then open it. | 17 Entrance door | The door is open |

### EVACUATION: get out and reach the shelter

| Stage | What the player does and sees | Screen | Ends when |
|---|---|---|---|
| **E1 Elevator or stairs** | In the corridor the elevator is a trap: going down in it stops the cab between floors. The text says you should never take the elevator after an earthquake, the clock runs backwards (**time slip**, as in E3) and you are back in the **corridor outside your door**, with your back to it, looking out over the town, with the mission "Get Out Without the Elevator". The emergency stairs door is at the end of the corridor. | 19 Stairs | You choose the stairs |
| **E2 Down the stairs** | Press `[E]` on the landing (crouching with `[C]` also works), then a black screen counts 5F to 1F. You arrive in the 1F lobby ("Now get out of the building!"). The route is recorded. | 19 Stairs | You walk out |
| **E3 Out on the street** | You step out of the building. If the gas valve or the breaker is still on, then once you are about 16 m away with a clear view of the 6th floor (or 40 m away in any case), the view turns up by itself and you see a room on the 6th floor burning: your apartment. The text only hints at the cause ("an electrical leak", "leaking gas"); it never says what to do. The clock runs backwards (**time slip**) and you are back in the room after the quake with a mission such as "Prevent the Electrical Leak"; the Profile overlay (`P`) shows the same mission until it is done. Everything you did stays; the way out is undone. Leave again: if both are off, nothing burns. | (none) | Nothing is left on |
| **E4 Street to the gym** | Follow the green evacuation signs and the phone's map, about 170 m with three turns, to the primary-school gym. | (free exploring) | You reach the gym entrance |
| **E5 Gym shelter** | Walk through the open gym doors into the hall (`GymShelterGoal`). The run ends (Game Clear). | (none) | The final result opens |

After E5 (or a Game Over): **Screen 20 Final Result** shows both scores and what to learn ("Learn More").

Phase changes: `PREP` at Game Start, `QUAKE` when the shaking starts (Q1), `MITIGATION` when it stops (M1),
`EVACUATION` when the player goes down the stairs after the quake (E2) or enters the gym shelter hall (E5). The time slip (E3) sets the phase back to `MITIGATION` and counts in `GameState.time_slips`.
Screen numbers match the GitHub issues: **issue number = screen number + 1** (Screen 12 = #13).
Still open among screen issues: #5 (Screen 04, item discovery).

### Scoring

- **Preparation Score:** from the items packed in the bag (item data in `scripts/data/`, rules in `scripts/data/scoring.gd`).
- **Response Score (100):** taking cover (30, faster is better), the stairs (40), gas shut off (15) and breaker shut off (15).
- Game Over: a hazard hits you, or you are trapped in the elevator. Game Clear: you reach the gym shelter hall after the earthquake.
- HARU owns the final scoring review (#74). Change weights only in `scoring.gd`, with tests.

### Where things live

```text
autoloads/game_state.gd   phases, signals, run flags (ask before adding fields)
scenes/world/             apartment_1k.tscn (main scene), neighborhood and town, level controller
scenes/props/             every furniture, door, switch and interactable (one .tscn each)
scenes/ui/, scripts/ui/   title, message screens, bag packing, smartphone, debrief
scripts/world/            ScreenFlow, QuakeController, cover and evacuation controllers
scripts/data/             items, bag grid, scoring (no UI code here)
assets/data/              GameText / ScreenTexts: all player-facing text
tests/                    unit tests (one test_*.gd per area)
docs/                     rules, content text (docs/content), models and tools
```

## Controls

| Key | Action |
|---|---|
| `W` `A` `S` `D` / mouse | Move / look |
| `E` | Interact, continue on a message screen |
| `C` | Crouch (hold) |
| `F` | Toggle the phone flashlight (or use a held item such as the first aid kit or mobile battery) |
| `T` / `R` | Put a held item in the bag / take the last bagged item out (`R` also rotates an item in the bag UI) |
| `P` / `B` / `G` | Profile / Bag / How to Play guide (press again to close) |
| `Up` | Take out the phone while exploring (arrows move, `Enter` or `Space` open, `Backspace` back) |
| `Esc` | Close an overlay or cancel a mini-game |

## Debug keys (development only)

These jump to a screen so you do not replay the whole game. They work **only in debug builds**: the
editor's Play button or `godot --path .`. They do nothing in the exported release web build, so
players cannot skip the game. They also need free exploration: not on the title, not while a screen,
the bag or the phone is open.

| Key | Jumps to |
|---|---|
| `F3` | Show / hide the debug status readout (phase, cover, bag, gas, breaker; hidden by default) |
| `F4` | Chat App: the friend's message on the way home (the phase stays as it is) |
| `F5` | Force the earthquake now (only in `PREP`) |
| `F6` | Screen 03: Mission 1 briefing (starts the preparation over; stops the fire effects) |
| `F7` | Screen 13: Mission 2 briefing (phase becomes `MITIGATION`) |
| `F9` | Screen 11: smartphone earthquake alert (phase becomes `MITIGATION`) |
| `F10` | Screen 12: nearby fire (view to the window, flames, text; phase becomes `MITIGATION`) |

- **Mac laptops:** hold `Fn` with the F key unless "Use F1, F2, etc. keys as standard function keys" is on.
- Avoid `F8`: it stops the game when run from the editor.
- A jump does not set the other flags (bag, gas, breaker). To test a later screen with realistic state, play up to that point once.
- The keys are defined in `ScreenFlow` (`DEBUG_KEY_STEPS`) and `QuakeController`. Add new ones to the table above and to `docs/GODOT_RULES.md`.

## Working together

- Never push to `main`. Work on `feat/<area>` (or `docs/<topic>`) and open a pull request.
- **Every PR needs a Godot screenshot** (or short GIF) in the description. For UI changes show before and after. Claude cannot take Godot screenshots, so add them yourself.
- Only one person edits `apartment_1k.tscn` or rebakes the lightmap at a time; say so in the team chat first. Build new props as their own `scenes/props/*.tscn`.
- Commit the `.uid` and `.import` files that come with new or moved scripts and assets. Do not commit `.godot/`, or `.import` / `.tres` changes that only appear because Godot was opened.
- Keep the web build working: no threads, no Forward+ effects, no real-time shadows on any light, no extra real lights. Test the `web-build` artifact from CI before merging UI, input, audio or rendering changes.
- Player-facing text goes through `GameText` / `ScreenTexts`, in plain Latin characters (arrows and emoji show as empty boxes in the browser).

| Member | GitHub | Focus |
|---|---|---|
| AIDAN | `ai-davinci` | Mini games |
| KONATSU | `tunamayo55` | Gameplay flow |
| HARU | `kiyomiyahf364-cell` | Content QA, scoring |
| SANAKO | `mentaiko375` | Visual design |
| ANDY | `aardv44rk` | QA testing |
