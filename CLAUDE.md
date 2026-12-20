# CLAUDE.md — `disastergame` (Godot 4.8 / WebGL 2.0)

First-person Japanese apartment (1K) earthquake survival simulation built in **Godot 4.8 (GDScript, Jolt Physics)** for **single-threaded WebGL 2.0 (`gl_compatibility`)**. Built by a 5-person student team using Claude Code.

> **Full Reference:** Always follow `docs/GODOT_RULES.md` and the installed skills in `.claude/skills/` (`godot-webgl-3d-graphics` + `ziva-sh/godot-skills`: `godot-4-api-pitfalls`, `godot-scene-organization`, `godot-signals`, `godot-control-layout`, `godot-verify`).

---

## 1. Workflow & Team Guardrails

- **Plan before editing:** For any multi-file change, scene refactor, or architectural addition, output a brief plan (files touched, signal/collision impact, risks) and wait for approval before modifying files.
- **Branch & merge hygiene:** Do feature work on dedicated branches (`feat/<area>`) to avoid `.tscn` merge conflicts across the 5-person team. Never commit `.godot/` cache files, and discard accidental Godot Editor `unique_id`-only churn when staging.
- **Open Godot Editor warning:** If the Godot Editor is open while Claude edits `.tscn` files on disk, use **Project → Reload Current Project** (do **not** save stale in-memory tabs over disk changes).
- **Keep the demo playable:** Never break the core 4-phase loop (`PREP` → `QUAKE` → `MITIGATION` → `EVACUATION`), `GameState` signal wiring, raycast interaction, or WebGL exportability.
- **Preserve `.uid` & `.import` sidecars:** Godot 4.4+ tracks scripts/shaders via `.uid` sidecars and assets (`.glb`, `.obj`, `.jpg`, `.png`, `.wav`, etc.) via `.import` sidecars. Always commit generated `assets/**/*.import` and `.uid` files alongside new, moved, or renamed assets/scripts (updating `res://` references together) so teammates don't hit fresh first-time GUI import crashes on `git pull`. Keep non-game documentation images (PR screenshots, diagrams) inside `docs/` (excluded from Godot via `docs/.gdignore`).
- **Safe `.tscn` editing:** Keep edits to `.tscn` files targeted and minimal—**never** overwrite `apartment_1k.tscn` wholesale (it contains an embedded ~70 KB baked UV2 `ArrayMesh` subresource). When adding typed `@export` node references by hand in `.tscn`, always include `node_paths=PackedStringArray(...)`.
- **Single-threaded WebGL only:** Pure GDScript only (no C#, no `Thread` / `WorkerThreadPool`). Any audio or Pointer Lock capture must trigger from a direct user gesture (click/keypress) for Safari/Chrome WebGL compatibility.

---

## 2. Project Structure & `GameState` Contract

```text
res://
├── autoloads/                  # Global singleton: game_state.gd (GameState)
├── assets/materials/           # Shared .tres StandardMaterial3D resources
├── assets/data/                # Player-facing text (GameText, ScoreTexts, ScreenTexts)
├── tests/                      # Headless unit tests (run_tests.gd runs every test_*.gd)
├── docs/GODOT_RULES.md         # Canonical team ruleset
├── scenes/
│   ├── world/                  # apartment_1k.tscn, modular world zones, .lmbake/.exr, level controller
│   ├── player/                 # player.tscn, player.gd
│   ├── props/                  # Standalone reusable 3D props (furniture, doors, switches, elevator, interactables)
│   └── ui/                     # title_screen, exploration_ui, bag_packing_experiment, puzzles, smartphone, debrief_ui
└── scripts/
    ├── core/                   # Base classes (Interactable, ToggleInteractable)
    ├── data/                   # Pure rules & typed data (ItemCatalog, BagGrid, Scoring, BreakerGrid, GasValveRules, HomeFire, MissionRules, ResponseRecord, RunClock)
    ├── player/                 # First-person hand and player avatar
    ├── props/                  # Prop behaviors
    ├── ui/                     # UI controllers
    └── world/                  # Room / quake / cover / evacuation controllers
```

- **`GameState` Autoload (`autoloads/game_state.gd`):**
  - **Phases:** `GameState.Phase.{PREP, QUAKE, MITIGATION, EVACUATION}`
  - **Signals:** `phase_changed(new_phase)`, `state_changed`, `evacuation_completed`
  - **Flags & Run Data:** `took_cover_in_quake`, `quake_cover_time: float`, `bag_packed`, `gas_shut_off`, `breaker_shut_off`, `packed_items: Array[String]`, `wore_coat`, `shoes_off`, `wore_shoes`, `stepped_on_glass` (shoes come off at the genkan and go on after the quake; glass cuts once, not used for points yet), `evacuation_route: ResponseRecord.Route`, `run_outcome: ResponseRecord.Outcome`, `urgent_evacuation`, `time_slips: int`

---

## 3. Hard Technical Rules

### Renderer & WebGL 2.0 (`gl_compatibility`)
- **Commit & export** strictly with `renderer/rendering_method="gl_compatibility"`.
- **Banned Forward+ features:** Never enable `SDFGI`, `VoxelGI`, `VolumetricFog`, `SSIL`, `SSAO`, or `SSR` on `WorldEnvironment`.
- **Light & shadow budget:**
  - **No real-time shadows on any light** (`shadow_enabled = false` everywhere, including the apartment ceiling lights). Each shadowed `OmniLight3D` draws its surroundings again into 6 cube-map faces every frame; the 5 shadowed ceiling lights cost about 5–9 ms per frame in the browser, the biggest single cost in the web build.
  - **Mirrors update only when needed:** `mirror.tscn` (`scripts/props/mirror.gd`) renders its `SubViewport` only while the mirror is on screen, in front of the camera and within `max_update_distance` (8 m), and the reflection camera stops at `reflection_far` (10 m) so it never draws the town. Never set a `SubViewport` to `UPDATE_ALWAYS`: each one renders the whole scene again.
  - **No 3D behind opaque screens:** while the title screen or the final result (Screen 20, `DebriefLayer`, dim alpha 0.97) is open `ScreenFlow` sets `get_viewport().disable_3d = true` (the 3D world cost about 2,000 draw calls behind an opaque backdrop) and turns it back on at Game Start (and in `_ready()`, so a scene reload from Play Again or Return to Title shows the world again). The rule lives only in `ScreenFlow` (`_set_world_rendering()`; `test_room.gd` calls `show_final_result_backdrop()`); screen scripts never touch the viewport. Only fully opaque screens qualify: the semi-transparent ones (message 0.72, preparation score 0.85, breaker puzzle 0.88, guide and profile 0.55, fire announcement over the live view, time rewind fading to black) keep the world drawn.
  - WebGL caps each `MeshInstance3D` at **8 OmniLights / 8 SpotLights**—keep `omni_range` tight (`2.2m–4.8m`) so `Geometry/CSGBakedMeshInstance3D` never drops lights.
  - The game is set at night: `Lighting/SunLight` is the moonlight with shadows **off**, and the town around the apartment (`scenes/world/neighborhood.tscn`) uses emissive textures and `light_pool.gdshader` quads instead of real lights (see `docs/GODOT_RULES.md` §3).
  - The phone flashlight (`PhoneFlashlight`, `scripts/props/phone_flashlight.gd`) is the only light added at runtime: one `SpotLight3D` on the player camera, made on first use, `shadow_enabled = false`, `spot_range` 8 m, `light_bake_mode` disabled. Do not add more runtime lights to the player.
- **LightmapGI integrity & exterior matching:**
  - Keep `LightmapGI` at `Apartment1K` root. **Never rename or reparent `Geometry/CSGBakedMeshInstance3D`** without rebaking (`apartment_1k.lmbake` binds slices by node path). Only switch to `"forward_plus"` temporarily to click **Bake Lightmaps**, then immediately revert to `"gl_compatibility"`.
  - Keep `WorldEnvironment` ambient light calibrated in linear space to `LightmapGI`'s custom environment color so unbaked exterior CSGs and dynamic props match `CSGBakedMeshInstance3D` seamlessly.
- **Per-instance safety:** Set `resource_local_to_scene = true` on any `ShaderMaterial`, dynamic mesh, or runtime-toggled emissive `StandardMaterial3D` inside reusable props (`mirror.tscn`, `kitchen_unit.tscn`, `autolock_door.tscn`, etc.).
- **Moving cars:** `scenes/props/moving_car.tscn` (`MovingCar`, models from `docs/models/make_town_traffic.py`) drive left-hand lanes through the town and wrap round outside the boundary walls; no real lights: head/tail lights and indicators are vertex-coloured meshes drawn with `car_lamp.gdshader` (glow) plus one `light_pool.gdshader` quad, about 3 draw calls a car. Main-road lanes keep to the middle (z -18.6 / -20.6), clear of the walking strips at the road edges (z -16.85 / -17.05 and -22.1 / -22.35) where the pedestrians walk; a walking pedestrian waits while a car is in the way (`Pedestrian.car_in_way()`, at crossings and corners). During `QUAKE` they brake, pull over 0.3 m left and stop for good with blinking hazards; they are in the group `town_evacuees` (`start_evacuation()` just keeps them stopped). Place them with `CARS` in `docs/models/make_town_scene.py`, not by hand.
- **Town draw distance:** the web build is draw-call bound (about 8 ms + 7.7 µs per draw call), so small and medium town props set `visibility_range_end` (with `visibility_range_end_margin` and `visibility_range_fade_mode = 1`, fade self) on **every `MeshInstance3D` of the instanced model** (`Model/<mesh>`; a range on the instance root does nothing, it only affects the `GeometryInstance3D` it is set on): street lamps 50 m, utility poles 65 m, traffic lights 45 m, mirrors, guard rails, vending machines, bikes and bins 35-40 m, parked cars 55 m, houses and shops 80 m, school yard props 70 m and fence 85 m. They are set by `DRAW_DISTANCE` in `docs/models/make_town_scene.py` (regenerate, don't hand-edit `scenes/world/town/*.tscn` or the prop scenes). Landmarks the player navigates by (the apartment building, the school and gym, the convenience store, the mansions, the evacuation guide signs and map board) are never ranged. A new town prop is added to `DRAW_DISTANCE` unless it is a landmark. Measure with `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` at fixed viewpoints before and after.
- **Mirror-only render layer:** render layer 11 (bit 1024) is seen only by mirrors: the player's body (`Player/PlayerAvatar`, `PlayerAvatar`) is on it, the player's `Camera3D` excludes it (`cull_mask = 1047551`) and `MirrorCamera` (`mirror.tscn`) includes it (`cull_mask = 1025`). Layer 12 is first-person only (`FirstPersonHand`; mirrors skip it). New cameras must leave layer 11 out. After `CoatPickup` the coat shows on the avatar in the mirror; there are no first-person sleeves.
- **Head injury (`InjuryRules`):** if the quake ends without cover the head is hurt for the rest of the run: `InjuryRules.is_head_injured(phase, took_cover_in_quake)` (`scripts/data/injury_rules.gd`, tested) -> `test_room.gd` `_update_injury()` sets `player.injured` (walking and crouching speed x0.6, `InjuryRules.speed_factor()`) and shows `InjuryVignette` (`scenes/ui/injury_vignette.tscn`, CanvasLayer 1, red border shader `assets/shaders/injury_vignette.gdshader`; it flashes, then stays as a faint pulsing edge). No `GameState` field: it is derived from `took_cover_in_quake`, which a time slip keeps. The Safety Check result (`quake_hit`) says so.
- **Quake hint (no crouch key):** under "EARTHQUAKE! Protect yourself!" there is no "[C] Crouch" line any more; only "[E] Get out of bed" shows, and only in bed. Aiming at the study desk shows "[E] Hide under the desk" (`DeskHide`) in red during `QUAKE`: a prop asks for its own prompt colour with `Interactable.get_prompt_color()` (default `null` = normal), drawn by `player.gd` `_set_prompt_color()` with a dark edge.
- **Glass, shoes and the time score (`Scoring`):** after the quake the full-length mirror falls over (`FullLengthMirror.fall_over()`, called by `QuakeAftermath`; its reflection stops) and glass lies on the floor. Stepping on the glass without shoes costs `GLASS_PENALTY` (-5) **once** (`GameState.stepped_on_glass` is one flag, so more steps cost nothing more); with shoes on nothing happens. Putting the shoes on after the quake gives `SHOES_POINTS` (+5, `wore_shoes`). Both go through `ResponseRecord` (`stepped_on_glass`, `wore_shoes`); the Response Score stays clamped to 0..100. The clear time (`Scoring.time_points`) now runs from the start of the quake until the shelter (`ScreenFlow.quake_clock` / `quake_seconds()`, time slips included), not from the start of the run; the result screen still shows the whole run time (`run_clock`).
- **Emergency stairs [E]:** on the landing after the quake, `[E]` (`interact`) starts the descent at once (`[C]` crouching for a moment still works; nothing requires the crouch key) and the camera dips low on the way down, back up on the ground floor.
- **Pedestrians:** `scenes/props/pedestrian.tscn` (`Pedestrian`, one skinned mesh = one draw call each, posed by `HumanRig`) walk waypoint loops in the town, take cover during `QUAKE`, then stand where they are until the player reaches the ground floor of the apartment building after the quake (stairs or elevator), so they are already running when the player walks out: `Neighborhood/TownEvacuation` (`scenes/world/town_evacuation.tscn`, `TownEvacuation`) then calls `start_evacuation()` on the group `town_evacuees` once (and emits `evacuation_started`). After a reaction delay (0-5 s) they really run (`HumanRig` running gait, `apply(..., run)`) along `evac_route`, scattered across the streets (seeded random points per person, different speeds, friends side by side), stepping round stopped cars, through the school gate and straight in through the gym's open doors (`GymDoor`, `start_open`); nobody waits outside. From the gate on (`evac_ghost_index`) they have `collision_layer = 0`, so they never block the gate, the doorway or the player; inside they walk along `gym_route` to their own mat and sit down (`HumanRig.apply_sit()`); the mats come from `docs/models/gym_shelter_layout.py`. Anything else that should react (cars) joins `town_evacuees` and implements `start_evacuation()`. A time slip (`ScreenFlow._on_time_slip_black()`) calls `TownEvacuation.reset_after_time_slip()`: `started` is cleared and every evacuee with `reset_after_time_slip()` starts over: back at the start of its loop (`start_offset`, as at the start of the game) with its route, collision and outdoor material restored, and walks its loop again (`walking_again`, although it is after the quake; stopped cars are walked round) until the player next reaches the ground floor, when the crowd runs again. Fifteen looks (`Pedestrian.variant` / `MODELS`, from `docs/models/make_people.py`: office workers, students, grandma and grandpa, parents, children, a young woman, a worker; soft round faces); children are smaller models, and `HumanRig.body_scale` scales their crouch, sit and stride. Families (`WALKING_GROUPS`, a child beside each parent) walk and run together at the child's pace. Place them with `PEDESTRIANS` / `WALKING_GROUPS` in `docs/models/make_town_scene.py`, not by hand. While a mission screen (`MessageScreen`, e.g. Mission 3 when the player walks out to evacuate) or a phone notification (alert or Chat App message) is open, `ScreenFlow` holds the crowd still (`ScreenFlow.crowd_should_hold()` -> `TownEvacuation.hold_crowd(on)` -> `Pedestrian.set_held(on)`: no movement and no animation); when it closes they carry on from the same moment. Cars are not held.
- **Materials & Camera:** Reuse `.tres` files in `res://assets/materials/` with `texture_filter = 2` (`NEAREST_WITH_MIPMAPS`). Keep `Camera3D` at `near = 0.05`, `far = 150.0`. Separate translucent glass panes by `>= 0.03m`.
- **Web export preset:** Export only with the shared `Web` preset in `export_presets.cfg` (thread support **off**, VRAM texture compression for desktop **and** mobile). Mobile compression requires `textures/vram_compression/import_etc2_astc=true` in `project.godot`; commit the re-imported `.import` sidecars when textures change. Exports go to `build/web/` (git-ignored), never into the repo.
- **Text glyphs in the web build:** Player-facing text (Labels, `Label3D`, prompts) may only use characters in Godot's built-in font: plain Latin letters, digits and common punctuation. Arrows, symbols such as `▲ ▼ ◀ ▶ ↑ →`, emoji and CJK work on desktop (system font fallback) but render as empty boxes in the browser and log `Parameter "fd" is null` errors, unless a font that contains them is bundled.

### Scene Modularity & Physics Layers
- **No inline props:** Every piece of furniture, fixture, appliance, door, switch, or interactable MUST be a standalone `.tscn` in `res://scenes/props/` instanced into level scenes. Only architectural shells/backdrops stay under `Geometry/`.
- **Prop anatomy:** Root at `Vector3.ZERO`, `scale = Vector3.ONE`, floor-contact pivot (`y = 0.1` on 6F in `apartment_1k.tscn`, `y = -14.9` on 1F). Never non-uniformly scale physics bodies or `CollisionShape3D`. Keep `MeshInstance3D` and `CollisionShape3D` as siblings. Use `AnimatableBody3D` moved in `_physics_process` for moving platforms/elevators (Jolt Physics).
- **Collision contract (`project.godot`):**
  - `Layer 1` (`World`): walls, floors, static furniture (`collision_layer = 1`).
  - `Layer 2` (`Interactables`): raycast-targeted props (`collision_layer = 3` — blocks player on Layer 1 + hit by `Head/RayCast3D` on Layer 2).
- **Node wiring:** Use `%UniqueNames` (`unique_name_in_owner = true`) for UI nodes inside containers and typed `@export` for cross-branch references.

### HUD & `CanvasLayer` Stack
- **Strict layer ordering:**
  - `Layer 1`: `HUD` (objective banner), `Player/CanvasLayer` (crosshair, prompt), `ExplorationUI/ShortcutLayer` (bottom shortcut bar), `PackingInventory` pickup hint, `CoatNotice`, `PainFlash` and `InjuryVignette` (red head-injury border, made by `test_room.gd`)
  - `Layer 2`: `DebugUI` (hidden by default; `F3` toggles it in debug builds)
  - `Layer 3`: `BookshelfProp` 3D item pickup / bag hint bar
  - `Layer 5`: `ExplorationUI/OverlayLayer` (Profile / Bag packing / Guide overlays; opened and closed with the same key; `BagPackingExperiment` locks read-only outside `PREP`) and `BedProp` sleep fade overlay
  - `Layer 10`: `PuzzleLayer` (made by `test_room.gd`: the clockwise gas valve puzzle, Screen 15, and the 4x4 breaker puzzle, Screen 16; only one of these is open at a time)
  - `Layer 15`: `ScreenFlow/MessageScreen` (full-screen "text + [E] Continue" mission screens), `ScreenFlow/Smartphone` (Screen 11 phone; slides up in the bottom-right corner and is put away before any full-screen screen opens), `ScreenFlow/FireAnnouncementScreen` (Screen 12 nearby fire and home-fire cause lines over the live 3D view), `ScreenFlow/TimeRewindScreen` (backward clock during an apartment-fire time slip), `ScreenFlow/DialogueBox` (`scenes/ui/dialogue_box.tscn`, the old lady's opening lines) and `ScreenFlow/TitleScreen` (Screen 01 title with an opaque backdrop; its How to Play guide, Screen 02, opens inside it)
  - `Layer 20`: `DebriefLayer` (Screen 20 Final Result; its Details "Learn More" panel opens inside the same layer)
  - `Layer 30`: the `EmergencyStairs` descent overlay (black fade made in `emergency_stairs.gd`, above everything else)
- **Layout & Pointer Lock:** Use `MarginContainer`/containers + anchors (no hardcoded pixel positions). Set `mouse_filter = Control.MOUSE_FILTER_IGNORE` (`2`) on all non-interactive HUD controls so clicks still capture Pointer Lock in WebGL.
- **Click = interact (#190):** the `interact` action is `[E]` **and** the left mouse button (a touchpad click or tap sends the same), set in `project.godot`. Screens (message, dialogue, preparation score, phone notifications, solved breaker) take a click like `[E]` and consume it in `_input` so it never fires twice; their prompt reads "[E] Continue   (or click)" (`InteractInput.screen_prompt()`, text `screen.click_suffix`). In the 3D world (`player.gd`, held shelf items, bed, first-person hand) use `InteractInput.is_world_press(event, mouse_captured)`: a click only interacts while the mouse is captured, so the click that re-locks the pointer or a click in the bag UI does nothing else. `InputLabels.for_action(&"interact")` still shows `E`.

### GDScript 4 & Signals
- **Strict typing:** Type all vars, params, arrays (`Array[String]`), and return types (`-> void`).
- **Explicit types for Autoload values:** Never use `:=` when the value reads an Autoload such as `GameState` (e.g. `var lit: bool = is_on and not GameState.breaker_shut_off`, not `var lit := ...`). Autoloads are not loaded during `--import`, so `:=` there fails with `Parse Error: Cannot infer the type of "<var>"`, which breaks the CI headless check.
- **Godot 4 APIs only:** Zero-arg `move_and_slide()`, `create_tween()` (kill existing `_tween` before starting a new one), `@onready`, `@export_enum`. For debug hotkeys, check both `event.keycode` and `event.physical_keycode` (Japanese IME safety). Debug keys in use (debug builds only; table in `README.md`): `F3` show/hide the `DebugUI` status readout (hidden by default), `F5` force the quake (`QuakeController`), `F4` the friend's Chat App message (phase unchanged), `F6` Screen 03 Mission 1, `F7` Screen 13 Mission 2, `F9` Screen 11 phone alert, `F10` Screen 12 fire (`ScreenFlow`).
- **Autoload signal safety:** Use Godot 4 first-class signals (`.connect()` / `.emit()`). Always connect **named method `Callable`s** (never anonymous lambdas) to `GameState` signals so `get_tree().reload_current_scene()` cleans them up automatically.

---

## 4. Mandatory Verification Before Finishing

Godot exits with code `0` even on runtime/script errors—always read stdout/stderr and confirm zero `SCRIPT ERROR`, `Parse Error`, `ERROR:`, or broken UID/path warnings. On Windows, use the `*_console.exe` binary so stdout/stderr stay attached.

```powershell
# Windows (PowerShell) — replace <GODOT_CONSOLE> with your local Godot 4.8 *_console.exe path
& "<GODOT_CONSOLE>" --headless --path "." --import
& "<GODOT_CONSOLE>" --headless --path "." --quit-after 60
```

```bash
# macOS — replace <GODOT> with your local binary, e.g. /Applications/Godot.app/Contents/MacOS/Godot
# (Linux: usually just `godot` if it is on your PATH)
"<GODOT>" --headless --path . --import
"<GODOT>" --headless --path . --quit-after 60
```

*(Note: `--check-only --script` works for standalone scripts, but scripts referencing the `GameState` Autoload must be verified via the full headless run above.)*

**Unit tests:** `tests/run_tests.gd` runs every `tests/test_*.gd` file headless and exits 1 if any test fails. Run it after the import step:

```bash
"<GODOT>" --headless --path . --script res://tests/run_tests.gd
```

A test file extends `res://tests/unit_test_base.gd`; each `test_*` method is one test and uses `check()` / `check_eq()`. Autoloads are not loaded in `--script` mode, so tests that need `GameState` create their own instance from `res://autoloads/game_state.gd`. Add tests with any change to `scripts/data/` or `GameState`.

**CI:** `.github/workflows/godot-check.yml` runs the same import + headless run + unit tests (Linux Godot 4.8) and a web export on every PR and push to `main`, and fails if a unit test fails or the output contains `SCRIPT ERROR`, `Parse Error`, `ERROR:`, `invalid UID`, `Failed to load`, `Cannot open file` or `Resource file not found`. Download `godot-logs` from the run to see the full output. Keep it green; still run the checks locally before pushing.

**Web build:** before merging UI, input, audio or rendering changes, export and play the web build (CI also uploads it as the `web-build` artifact on every PR; see `docs/GODOT_RULES.md` §6):

```bash
mkdir -p build/web
"<GODOT>" --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server 8060 --directory build/web   # then open http://localhost:8060
```

---

## 5. Gameplay Architecture Guidelines

### Screen flow and mini-game boundaries
- Keep screen transitions in a gameplay flow controller or clearly defined state transitions. Screens must not directly load unrelated screens or modify unrelated game state.
- **Title screen (Screen 01, #2):** `apartment_1k.tscn` stays the main scene; the title is `ScreenFlow`'s first step (`Step.TITLE`, the default `start_step`), shown in `ScreenFlow/TitleScreen` (`scenes/ui/title_screen.tscn`, `class_name TitleScreen`) with the player frozen and the mouse visible. It never reads `GameState`; it only emits `start_pressed`. On Game Start `ScreenFlow` calls `GameState.reset_run()`, captures the mouse (the click or key press is the user gesture Pointer Lock needs) and goes to Screen 03 (`MISSION1_INTRO`). How to Play Guide opens the same `GuideScreen` scene used in game (Screen 02) inside the title; closing it returns to the title. While open, the title consumes every key, so no game key (F5, F9, F10, phone, overlays) acts behind it. From Screen 20, Return to Title reloads the scene (title again); Play Again calls `ScreenFlow.skip_title_on_next_load()` first, so the new run starts at Screen 03. While the title is open `ScreenFlow` does not render the 3D world (`get_viewport().disable_3d`), because the opaque title hides it. The same goes for the final result (Screen 20): `test_room.gd` `_show_debrief()` calls `ScreenFlow.show_final_result_backdrop()`; the reload from Play Again or Return to Title turns 3D back on in `_ready()`.
- **Start outside, go home (stage P3 in `README.md`):** the run starts on the street, not in the flat: `apartment_1k.tscn` `Player` stands across the main road from the apartment building, on the 1019 store's forecourt (world `(4.0, -14.85, -25.6)`, facing the entrance archway), clear of the road (z -16.1 .. -23.1) and the parked cars; the way home crosses the road (cars stop for the player). Right in front of the entrance an evacuation guide sign (`EVAC_SIGNS[0]` in `make_town_scene.py`, facing the archway) shows people walking out the way to the shelter. The way home uses the normal props: `[E]` on the autolock intercom outside the inner glass doors (`prompt.autolock.unlock`, the resident key), the elevator (call it on 1F, press 6F inside), then the flat's front door (`Interactables/ExitDoor`, which opens normally in `PREP`; a `601` plate hangs above it on the walkway side, `Props/Exterior/DoorNameplate601`, `scenes/props/door_nameplate.tscn`); the emergency stairs only go down. Until the player first walks into the flat's hallway (`HomeArrival`, `scenes/world/home_arrival.tscn` / `scripts/world/home_arrival.gd`, an `Area3D` on mask 1 in the group `home_arrival` that emits `arrived` once), `test_room.gd` shows `objective.go_home` in the top-left corner (the `ObjectiveLabel`, left-aligned, larger and amber only then) and, once they are home, `objective.pack_bag` ("Pack your emergency bag", same top-left amber style) until the bag is packed; then the banner stays empty for the rest of `PREP` (`objective.prep` is no longer shown). The rule is `HomeArrival.prep_objective_key(phase, reached, bag_packed)`. On the way, the first time the player calls the elevator on the ground floor (`ElevatorController.called_to_floor(floor_num)`, emitted by `call_to_floor()`; `ScreenFlow` wires it through the group `elevator_controller` and only reacts to floor 1), `ScreenFlow` shows the friend's Chat App message about 1 s later (`FRIEND_MESSAGE_DELAY`; `Step.FRIEND_MESSAGE`, once per run, only in `PREP`): it freezes the player and calls `Smartphone.show_message()`; on `message_closed` the player moves again. `HomeArrival.go_home_pending(phase, reached)` is the go-home part; the state stays in the level controller (no `GameState` field). The quake cannot start outside: it starts from the bed in the flat (`F5` is a debug key only). A new run (Play Again, Return to Title) starts outside again.
- **Opening scene (old lady):** Game Start now goes to `Step.GRANDMA_INTRO` (added last in the enum; "Play Again" skips it and starts at `MISSION1_INTRO`). `ScreenFlow` freezes the player and instances `scenes/props/old_lady.tscn` (`OldLady`, a plain `Node3D`, no collision, the `ped_grandma.glb` model with `HumanRig`) next to the player: she walks in from the right, the view turns to her, `ScreenFlow/DialogueBox` (`scenes/ui/dialogue_box.tscn`, Layer 15, closed again after the last line) shows her three lines (`screen.grandma.*` in `GameText`, name tag `screen.grandma.name`), then she walks off, is freed, and `MISSION1_INTRO` opens. The scene has no `GameState` field and no `apartment_1k.tscn` change; her points are in the parent's local space.
- **Smartphone (Screen 11, #12):** `ScreenFlow/Smartphone` (`scenes/ui/smartphone.tscn`, `class_name Smartphone`) never reads or writes `GameState` and never freezes the player; `ScreenFlow` does both. About 1 s after the player continues from Screen 10 (Safety Check, shown once when the phase changes from `QUAKE` to `MITIGATION`; once no other screen is open), `ScreenFlow` freezes the player (mouse stays captured) and calls `show_alert()`; on `alert_closed` it resumes the player and continues the flow. While exploring (player can move, no overlay, bag UI, message or result screen, not `QUAKE`), `phone_toggle` (Up) calls `open_phone()`; the player keeps walking and the phone reacts only to `phone_*` actions (arrow keys move, Enter/Space open, Backspace back / put away), while `[F]` (`item_use`, when no usable 3D item is held) toggles the phone flashlight directly. `ScreenFlow` puts the free-mode phone away as soon as the player is frozen by anything else or the quake starts. `flashlight_toggled(on)` drives `PhoneFlashlight` on the player camera. The Map app (`PhoneMapView`) shows the player on the town map: `ScreenFlow` passes the player's position and facing through `set_map_pose()` every frame while the phone is out. The map image (`assets/images/phone/town_map.png`, `docs/models/make_phone_map.py`) marks the player's building as YOUR HOME (orange, with a pin and a tag) so the player can find it from the outside start. The Chat App (`PhoneHome.APP_CHAT`, second on the home screen next to Alerts; Shindo is in the last row; rules in `PhoneChat`, `scripts/ui/phone_chat.gd`; text `phone.chat.*`) holds one conversation with the player's Japanese friend Yuki. Message mode (`show_message()`, like alert mode): a short buzz and the `chat.wav` chime, the lock-screen banner turns teal, then the Chat App opens and the messages arrive one by one ("Yuki is typing..."; the third waits longer than the others, `PhoneChat.typing_time()`, so the second can be read); once all are in, `[E]` closes it and the phone emits `message_closed`. The messages stay in the app for reading again in free mode.
  - **Opening scene (old lady):** Game Start now goes to `Step.GRANDMA_INTRO` (added last in the enum; "Play Again" skips it and starts at `MISSION1_INTRO`). `ScreenFlow` freezes the player and instances `scenes/props/old_lady.tscn` (`OldLady`, a plain `Node3D`, no collision, the `ped_grandma.glb` model with `HumanRig`) next to the player: she walks in from the right, the view turns to her, `ScreenFlow/DialogueBox` (`scenes/ui/dialogue_box.tscn`, Layer 15, closed again after the last line) shows her three lines (`screen.grandma.*` in `GameText`, name tag `screen.grandma.name`), then she walks off, is freed, and `MISSION1_INTRO` opens. The scene has no `GameState` field and no `apartment_1k.tscn` change; her points are in the parent's local space.
- **Gas valve and breaker puzzles (Screens 15 and 16, #16 / #17):** the puzzles (`gas_valve_puzzle.tscn` backed by 5-dial `GasValveRules`, and `BreakerPuzzle` in `breaker_puzzle.tscn`) never read or write `GameState` and never freeze the player. The props (`ToggleInteractable`) only emit `shut_off_requested`, and only once the shaking has stopped (`MITIGATION` / `EVACUATION`; before that the prompt says what to do after an earthquake). Once shut off they stay off for the run. `test_room.gd` freezes the player, calls `start_puzzle()`, and on `finished(success)` calls `GameState.set_gas_shut_off(true)` / `set_breaker_shut_off(true)` (a repeat does nothing, so each is recorded once) and gives control back. The breaker puzzle is a 4x4 switchboard: flip switches OFF until no closed route joins the FEED to the APARTMENT; hidden faulty switches arc and cannot be cut, and each flip uses one tick of a budget bar (running out trips the circuit: every switch resets, burnt marks stay). Its rules (3 hand-made layouts picked at random, live pathing, budget, trips) are in `BreakerGrid` (`scripts/data/breaker_grid.gd`, unit tested with brute-force layout checks in `tests/test_breaker_grid.gd`).
- **Entrance door lock, apartment fire & time slip (`ExitDoor`, `HomeFire`, `ScreenFlow`):** in `QUAKE`, `Interactables/ExitDoor` cannot be used at all (`ExitDoor.locked_during_quake()`, prompt `prompt.door.no_exit_quake`; a door already open is just not toggled); in `MITIGATION`, it requires only the backpack (`ExitDoor.evacuation_ready()`); gas and breaker are not forced at the door. If the player steps onto the street after the quake with gas or breaker still on (`HomeFire.cause_for()`), `ScreenFlow` turns the view up to `Neighborhood/HomeFireFlames` (`Step.HOME_FIRE`), shows the cause hint without instructions, runs `TimeRewindScreen` (`Step.TIME_REWIND`), calls `GameState.rewind_to_mitigation()` (incrementing `GameState.time_slips` while preserving completed prep/mitigation flags), places the player beside the bed, and shows the `Step.LEAK_MISSION` briefing. After a time slip, once the player continues the `Step.LEAK_MISSION` briefing, whatever is still on glows red now and then so it is easy to find (`LeakHintRules`: the stove cabinet door `DoorHint` while the gas is on and the door shut, the gas valve `ValveHint` once the door is open, the breaker `BreakerHint`; a 2.5 s glow every 8 s, first after 4 s). `HintPulse` (a child node, group `hint_pulse`, `hint_id`) puts a translucent red `material_overlay` on its parent's meshes (no lights); `ScreenFlow._update_leak_hint()` calls it while the player explores, and it stops for a thing once that is off, and for good when the player steps out again or a new run starts.
- **Sound effects (`GameSounds`, `SoundRules`, `SoundDirector`):** every sound is built in code (16-bit mono PCM like `ProcAudio`, cached, no audio assets; tune tone, length and loudness through the constants and `VOLUME_DB` in `scripts/props/game_sounds.gd`). `ScreenFlow` creates one `SoundDirector` (`scripts/world/sound_director.gd`, plain 2D `AudioStreamPlayer`s, no threads) that plays them when `SoundRules` (`scripts/data/sound_rules.gd`, no nodes) says so: the city sound (distant traffic) while the player is outside the building (street side of `EntranceExitTrigger`, ground level; it stops indoors and under the title), a dim heartbeat from the quake until the player reaches the gym (`GameState.evacuation_completed`; a new run in `PREP` restarts it), fire engine sirens in the streets while the player evacuates outside (after the quake, until the gym; the same siren sound as the burning-home view), the quake rumble while the phase is `QUAKE`, a distant fire siren from `Step.HOME_FIRE` until the time rewind, the time rewind sound at `Step.TIME_REWIND`, the elevator bell on arrival (`ElevatorController.floor_changed`), the bag pickup sound (`PackingInventory.changed`), a notification chime whenever `MessageScreen.show_message()` pops up a mission or message screen, a zip when the bag opens (`BagPackingExperiment._on_opening()`), a door sound when the player opens or closes the front door (`ExitDoor.interact()` on the `entrance_door` group), the stair footsteps while `EmergencyStairs` descends (`descent_started`/`descent_finished`), and the minigame start (overview Start) and complete sounds in `GasValvePuzzle` and `BreakerPuzzle` through `GameSounds.play_once()`. Looping sounds fade in and out over 1 s. Browsers only start audio after a click or key press, which the title screen already needs.
- Keep each 2D puzzle in its own scene and controller, with a small interface for starting, completing, cancelling, and retrying.
- Mini-games report results through named methods or signals. The flow controller updates `GameState` and chooses the next screen.
- Separate puzzle presentation and input handling from puzzle rules.
- Map screens to the existing `PREP`, `QUAKE`, `MITIGATION`, and `EVACUATION` phases; do not create a phase for every screen.

### 5×8 inventory data
- Represent each item as typed data: stable ID, English display name, grid width and height, priority category. Keep item definitions separate from UI and packing logic.
- Represent the bag as a 5-column × 8-row grid with one source of truth for occupied cells and item placements.
- Validate that placements are in bounds and do not overlap; total occupied area must not exceed 40 cells.
- Keep priority data available to scoring, but do not show priority labels in the packing UI unless the specification changes.
- Store selected item IDs in `GameState.packed_items`. Derive usage count and score from placements and item definitions.

### English UI and text management
- All player-facing text (prompts, labels, alerts, learning explanations) must be in English.
- Keep player-facing strings in a central text resource, not scattered across scripts. Use stable keys for shared text and keep text out of gameplay logic.
- Script text goes in `GameText` (`assets/data/game_text.gd`): `GameText.get_text("prompt.door.open")`, or `GameText.format(key, [args])` for `%s` / `%d` slots. Keys are lower case and grouped by area (`objective.*`, `prompt.<prop>.<state>`, `sign.*`, `screen.*`, `notice.*`, `phone.*`; `debrief.*` / `edu.*` reserved). A missing key shows `[[key]]` and logs a warning. It is a static class, not an autoload, so data scripts and unit tests can use it.
- **Key words (#185):** in subtitles and mission text, the few words that give the cause or the next action are wrapped in `[kw]...[/kw]` in `GameText` / `ScreenTexts` (`KeywordText`, `scripts/data/keyword_text.gd`; at most two per line). `GameText.get_text()` / `format()`, `ScreenTexts.get_body()` / `get_goal()` return plain text; `GameText.get_marked()` / `format_marked()`, `ScreenTexts.get_marked_body()` and the `goal` of `get_style()` keep the tags for a `KeywordLabel` (`scripts/ui/keyword_label.gd`, a `RichTextLabel` with the `[kw]` effect `KeywordEffect`: light yellow text and a dotted underline drawn as small rects, so it works in WebGL and with `visible_characters`). Shown in `FireAnnouncementScreen`, `DialogueBox`, `MessageScreen` rows and goal, the `MissionStrip`, the Profile mission and the Chat App bubbles. Any other text never shows the tags; a plain `Label` must use the plain getters.

### Game Over, Clear, and scoring
- Route terminal outcomes through explicit Game Over and Game Clear states or screens so a finished run cannot continue the mission.
- Define outcome triggers centrally: earthquake hazard impact causes Game Over; elevator entrapment and leaving the gas or the breaker on send the player back in time (`ScreenFlow` time slip, counted in `GameState.time_slips`); walking into the evacuation shelter (the hall of the school gym, `Neighborhood/GymShelterGoal`; its doors, `Neighborhood/GymDoor`, stand open) after the quake (`MITIGATION` or `EVACUATION`, never `PREP`) causes Game Clear.
- Calculate `Preparation Score` from packed items and `Response Score` from recorded response actions. Document weights and outcome rules next to the score code.
- Keep score calculation separate from result-screen presentation. Record score-relevant actions in a typed data structure; never derive results from UI text or node names.
- Explain when optional gas or breaker actions should be skipped in favor of immediate evacuation.

---

## 6. Team Assignments & Git Workflow

Issues #2–#21 in `chibaikitai/pbc` map to Screens 01–20 (issue number = screen number + 1). See the issue list on GitHub for details.

| Member (GitHub) | Role | Issues (Screens) |
|---|---|---|
| AIDAN (`ai-davinci`) | Mini Game Lead | #2 (01), #16 (15), #17 (16) |
| KONATSU (`tunamayo55`) | Gameplay Flow Designer | #3–#6 (02–05), #10–#15 (09–14) |
| HARU (`kiyomiyahf364-cell`) | Content QA Specialist | #7 (06), #8 (07), #21 (20) |
| SANAKO (`mentaiko375`) | Visual Design | #9 (08), #18 (17), #19 (18), #20 (19) |
| ANDY (`aardv44rk`) | QA Tester | none assigned yet |

Roles are the general focus of each member; issue assignments can cross roles.

- Do not push directly to `main`. Work on `feat/<area>` (or `docs/<topic>`) branches and open a Pull Request; push to your fork if you lack write access.
- **Screenshots are required in every Pull Request.** Attach at least one Godot screenshot (or a short GIF) to the PR description showing the change running in the game; for UI or visual changes show before and after. For a change with no visual effect (CI, docs, scripts), attach a screenshot of the game running or of the clean Godot output to show it still works. Add images by dragging them into the PR description on GitHub (preferred). If an image must be committed, keep it small and put it in `docs/pr-screenshots/`. Do not tick "checked in Godot" in the test plan without a screenshot. Claude cannot take Godot screenshots: before opening a PR, ask the author for one and leave the **Screenshots** section for them to fill in.
- Only one person edits `apartment_1k.tscn` or rebakes the lightmap at a time; announce it first. Build new props as their own `scenes/props/*.tscn`.
- Ask before adding fields to `GameState`; several screens depend on it.
- `.gitignore` lists some files that are already tracked (`game_state.gd.uid`, `player.gd.uid`, `test_room.gd.uid`, `apartment_1k.lmbake`, `apartment_1k.exr`); the ignore has no effect on them. Do not delete or regenerate them casually.
- Run `git pull` with the Godot editor closed to avoid local `.tscn` conflicts.

---

## 7. Keeping Docs Synced

When you introduce a new architectural pattern, physics layer, `CanvasLayer`, or WebGL constraint, update `docs/GODOT_RULES.md` (and `CLAUDE.md` / `AGENTS.md` if it is a hard guardrail) in the same commit.
