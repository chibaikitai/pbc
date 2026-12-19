# Godot 4 Project Rules & WebGL 2.0 Team Reference

This guide logs every active rule applied across `disastergame` from our two installed rulesets:
- **WebGL 2.0 / 3D Graphics Ruleset:** `.claude/skills/godot-webgl-3d-graphics/SKILL.md` (mirrored in `.agents/skills/godot-webgl-3d-graphics/SKILL.md`)
- **Godot 4 Scripting & Architecture Skills (`ziva-sh/godot-skills`):** `godot-4-api-pitfalls`, `godot-scene-organization`, `godot-signals`, `godot-control-layout`, and `godot-verify`

---

## 1. Renderer & WebGL 2.0 (`gl_compatibility`) Constraints

- **Target renderer (`project.godot`):** Always commit and export with `renderer/rendering_method="gl_compatibility"` (OpenGL ES 3 / WebGL 2.0).
- **No Forward+-only environment effects:** Never enable `SDFGI`, `VoxelGI`, `VolumetricFog`, `SSIL`, `SSAO`, or `SSR` on `WorldEnvironment`. Use `LightmapGI` + simple `DirectionalLight3D` / `OmniLight3D` / `SpotLight3D` nodes and standard depth/exponential fog.
- **Real-time shadow budget (1–2 active shadow lights per room):**
  - `OmniLight3D` shadows render 6 cube-map faces per light and cause harsh overlapping shadow triangles when stacked inside one room.
  - Keep `shadow_enabled = true` on `Lighting/SunLight` (`DirectionalLight3D`) and at most **1 ceiling light per perimeter room** (`MainRoomBedLight`, `HallwayLight`, `KitchenLight`, `WashroomLight`, `ShowerLight`) so indoor light never leaks through exterior walls onto the walkway or balcony.
  - Keep `shadow_enabled = false` on secondary/interior fill lights (`MainRoomDeskLight`, `ToiletLight`, `SinkLight`, `ElevatorLight`).
- **8-local-light-per-mesh WebGL limit:**
  - `gl_compatibility` caps each `MeshInstance3D` draw call at **8 OmniLights** and **8 SpotLights**.
  - Keep `omni_range` tight per room (`2.2m–4.8m`) so `Geometry/CSGBakedMeshInstance3D` never exceeds 8 overlapping local lights and silently drops lights.
- **Phone flashlight (Screen 11 phone):** `PhoneFlashlight` (`scripts/props/phone_flashlight.gd`) adds one `SpotLight3D` named `PhoneFlashlight` under `Player/Head/Camera3D` the first time the phone flashlight is turned on (no edit to `player.tscn`). It keeps `shadow_enabled = false`, `spot_range` 8 m, `spot_angle` 28 degrees, `light_energy` 2 and `light_bake_mode` disabled, so it adds no shadow pass and never ends up in the lightmap. It is the only runtime light; do not add more lights to the player.
- **`LightmapGI` Forward+ → Compatibility baking workflow:**
  1. Keep `LightmapGI` at the **scene root** (`Apartment1K/LightmapGI`)—Godot only bakes siblings/children of `LightmapGI`'s parent.
  2. Keep `Geometry/ApartmentInterior` (`CSGCombiner3D`, `visible = false`, `use_collision = true`) paired with `Geometry/CSGBakedMeshInstance3D` (`gi_mode = Static`, unwrapped `UV2`). Do **not** rename or reparent `Geometry/CSGBakedMeshInstance3D` without rebaking, as `apartment_1k.lmbake` binds lightmap slices by node path.
  3. Because `gl_compatibility` cannot run the GPU lightmapper (`Parameter "texture" is null`), temporarily switch `renderer/rendering_method` to `"forward_plus"` **only** to click **Bake Lightmaps**, then immediately switch back to `"gl_compatibility"`.
- **`SubViewport` & `resource_local_to_scene` (`mirror.tscn`, `kitchen_unit.tscn`):**
  - Keep active `SubViewport`s minimal (currently 2 planar mirrors: `WashroomMirror` and `ElevatorMirror`, using oblique frustum `Camera3D.set_frustum()` and `cull_mask = 1` while mirror meshes sit on visual layer `2`).
  - Always set `resource_local_to_scene = true` on `ShaderMaterial`, dynamic `QuadMesh`/`BoxMesh`, or runtime-toggled emissive `StandardMaterial3D` resources inside reusable props so multiple instances do not overwrite each other at runtime.
- **Transparency discipline:** Use `TRANSPARENCY_DISABLED` for all solid geometry and keep translucent glass panes (`CoverTable`, `SlidingGlassDoor`) physically separated (`>= 0.03m`) to avoid WebGL alpha-sorting flicker.

---

## 2. Scene Organization & Prop Modularity (`godot-scene-organization`)

- **Directory layout:**
  - `res://autoloads/` — global state singleton (`game_state.gd`)
  - `res://assets/materials/` — shared `.tres` `StandardMaterial3D` resources
  - `res://scenes/world/` — level scenes (`apartment_1k.tscn`), baked lightmaps (`.lmbake` / `.exr`), and level controller
  - `res://scenes/player/` — `player.tscn` & `player.gd`
  - `res://scenes/props/` — standalone reusable 3D furniture, doors, fixtures, switches, and disaster interactables
  - `res://scenes/ui/` — 2D UI scenes (`mock_bag_ui.tscn`, `bag_packing_ui.tscn`, `debrief_ui.tscn`)
  - `res://scripts/{core,props,ui,world}/` — modular GDScript classes
  - `res://assets/data/game_text.gd` — `GameText`, the central table of player-facing English text (#33). Scripts look text up by key (`GameText.get_text(key)` / `GameText.format(key, args)`) instead of writing English strings inline. Key groups: `objective.*` (objective banner), `prompt.<prop>.<state>` (crosshair prompts), `sign.*` (in-world signs and displays), `screen.*` (shared UI text such as the close hint); `debrief.*` and `edu.*` are reserved for result and learning text. A missing key shows `[[key]]` and logs a warning. Static class, not an autoload, so it works during `--import` and in unit tests. Older tables (`ScreenTexts`, and the score screens' `ScoreTexts`) move into it later. Prompts set in `.tscn` files and `@export` defaults are not migrated yet.
  - `res://scripts/data/` — pure typed game data with no UI or scene dependencies: `ItemDefinition` (`Resource`) and `ItemCatalog`, the single catalog of the 29 candidate items, kept as a code table (`ITEM_TABLE`) rather than `.tres` files so changes review and merge cleanly. Spec: `docs/ITEMS.md`. Item priority is hidden from the exploration and packing UI.
  - `BagGrid` (`scripts/data/bag_grid.gd`) is the 5 × 6 bag's single source of truth: a list of placements (item ID + top-left cell + rotated flag) from which occupancy and the used-cell count are derived. It validates bounds, overlap and duplicates, and ignores priority. The packing UI (Screen 06) calls it and must not keep its own copy of the grid.
  - `Scoring` (`scripts/data/scoring.gd`) holds every score weight and rule in one comment block and computes the Preparation and Response Scores from packed item IDs and a `ResponseRecord` (`scripts/data/response_record.gd`). It never reads `GameState`, UI text or node names: result screens copy `GameState` into a `ResponseRecord`. Results are lists of `ScoreLine`s (points + reason key), where the reason keys are the text keys in `docs/content/`.
  - `ScoreTexts` (`assets/data/score_texts.gd`) holds the player-facing text of the score result screens, including one feedback line per item (`docs/content/item_feedback.md`; keep both in step). Result screens show a `Scoring` result and look text up here; they never show priority names. It also holds the Screen 20 review text (`review_*`, `docs/content/education_review.md`) and the Details sections (`learn_*`, `docs/content/learn_more.md`). Result screens never read `GameState`: the room computes the result and passes it in, so tests can load them. The Details panel (`scenes/ui/learn_more_panel.tscn`, `LearnMorePanel`) has two tabs: Staying Safe (`ScoreTexts.LEARN_MORE`) and Past Earthquakes (`PastEarthquakes`, `assets/data/past_earthquakes.gd`, spec `docs/content/past_earthquakes.md`). Its photos live in `assets/images/earthquakes/` with credits in `CREDITS.md`; only use freely licensed photos (public domain, CC0, CC BY, CC BY-SA), resize them to at most 1024 px, import them as lossy (`compress/mode=1`) and show their credit line. Videos are linked (official archives open with `OS.shell_open` from a button press), not bundled.
- **No inline props in room scenes:** Every piece of furniture, fixture, appliance, switch, elevator, or door is a standalone `.tscn` under `res://scenes/props/` and instanced into `apartment_1k.tscn`. Architectural walls/backdrops (`ApartmentInterior`, `Balcony`, `ExteriorWalkway`, `NeighboringApartments`, `KitchenPartitionWall`, `DistantCity`) stay under `Geometry/`.
- **Pivot & uniform scale discipline:**
  - Every prop root sits at `Vector3.ZERO` with `scale = Vector3.ONE`.
  - Standing props (`fridge.tscn`, `kitchen_unit.tscn`, `washroom_vanity.tscn`, `washing_machine.tscn`, `bed.tscn`, `desk.tscn`, `toilet_fixture.tscn`, `bathtub.tscn`, `cover_table.tscn`, `emergency_bag.tscn`, `exit_door.tscn`, `interior_door.tscn`, `sliding_glass_door.tscn`, `elevator.tscn`) place their origin at **floor contact** (`y = 0.1` in `apartment_1k.tscn`).
  - Never apply non-uniform scale to physics bodies or `CollisionShape3D` nodes (`sliding_glass_door.tscn` is authored natively at `1.6m` width so `BalconySlidingDoor` uses `scale = Vector3.ONE`).
- **Visual/collision sibling separation:** Keep `MeshInstance3D` and `CollisionShape3D` as clean siblings under physics roots so meshes can be replaced with custom 3D art without breaking raycasts or collisions.
- **Physics layer conventions (`project.godot`):**
  - `Layer 1` (`World`): walls, floors, static furniture, non-interactable dummy doors (`collision_layer = 1`).
  - `Layer 2` (`Interactables`): raycast-targeted props (`collision_layer = 3` so they block player movement on Layer 1 AND respond to `Head/RayCast3D` on Layer 2).
- **Node references (`%UniqueNames` & `@export`):**
  - Use Scene Unique Nodes (`%ObjectiveLabel`, `%DebugStatusLabel` with `unique_name_in_owner = true`) for UI labels wrapped in layout containers so layout refactors never break script paths.
  - Use typed `@export var target_light: Node3D` / `@export var player: CharacterBody3D` for cross-branch references in level scenes (remember `node_paths=PackedStringArray(...)` when editing `.tscn` files by hand).

---

## 3. Materials, Camera & Lighting Setup

- **Shared `.tres` materials (`res://assets/materials/`):**
  - Reuse shared `.tres` materials (`wall_matte.tres`, `wood_warm.tres`, `metal_brushed.tres`, `appliance_grey.tres`, `stove_dark.tres`, `switch_white.tres`, `light_glow.tres`, `emergency_accent.tres`) instead of duplicating inline `SubResource` materials.
- **Crisp low-poly / PS2 filtering:** All shared `StandardMaterial3D` resources set `texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS` (`texture_filter = 2`).
- **Interactable contrast & power-outage readability:**
  - Core disaster mitigation props (`EmergencyBag`, `GasValve` handle, `CircuitBreaker` switch) use `emergency_accent.tres` so players can spot them immediately without relying purely on HUD text.
  - `WorldEnvironment` maintains soft ambient illumination (`ambient_light_color = Color(0.821, 0.852, 0.889)`, `ambient_light_energy = 0.35`) calibrated in linear space to match `LightmapGI`'s baked exterior environment (`Color(0.75, 0.82, 0.9) * 0.3`) so non-lightmapped neighboring apartments match `CSGBakedMeshInstance3D` seamlessly and the interior remains navigable after shutting off the main breaker.
- **Camera clipping planes (`player.tscn`):** `Camera3D` uses `near = 0.05` (prevents Z-fighting in WebGL 24-bit depth buffers) and `far = 150.0` (tight indoor + distant city backdrop range).
- **First-person meshes on the camera (`coat_sleeves.tscn`):** meshes added as children of the player's `Camera3D` (the coat sleeves after `CoatPickup`) use materials with `no_depth_test = true` and a raised `render_priority` (`coat_sleeve.tres`, `coat_cuff.tres`) so they never clip into walls, keep `cast_shadow` off, and use convex meshes (or open rings with caps off) because nothing sorts their own faces without the depth test.
- **Models made from code (`docs/models/make_*.py`):** `clothes_rack.glb` and `coat_hanging.glb` are generated by the Python scripts in `docs/models/` (signed distance shapes, marching cubes, decimated for WebGL). glTF colour factors are linear: convert sRGB values before writing them. Rerun the script and commit the `.glb`, its `.import` and the extracted texture files together.
- **Town around the apartment (`scenes/world/neighborhood.tscn`):** instanced in `apartment_1k.tscn` under `Geometry/Neighborhood` at `y = -14.9` (street level). The ground, roads, houses, mansions, the 1019 convenience store and street props are low-poly glbs in `assets/models/town/` made by `docs/models/make_town_*.py` with the helpers in `town_common.py`. `make_town_scene.py` writes the building scenes (`scenes/world/town/*.tscn`, one `StaticBody3D` on layer 1 with box collisions), the street props (`scenes/props/street_lamp.tscn`, `utility_pole.tscn`, `vending_machine.tscn`) and the layout in `neighborhood.tscn`; change the layout tables in that script and rerun it instead of moving nodes by hand. Ground and lots are flat (no kerbs or steps); invisible walls stop the player 75 m out. Draw calls: `town_common.export()` merges every plain-colour part of a model into one vertex-coloured mesh, so a building costs about 4-6 draw calls; keep new town models that way (windows and siding as repeating textures, not geometry). No real brand names or logos on signs.
- **Night scene:** the whole game is set at night. `WorldEnvironment` uses the sky shader `assets/shaders/night_sky.gdshader` (dark gradient, city glow at the horizon, a few stars, and the moon drawn at `LIGHT0_DIRECTION`, so it always sits where `Lighting/SunLight` comes from). `SunLight` is the moonlight: cool blue, low energy, **shadows off** (with shadows on, the whole apartment interior was drawn again into the shadow map from the street: about 1,750 draw calls instead of about 120 at the entrance). The town is lit without real lights: lit windows, signs and shop interiors are emissive textures in the glbs (glow is on in the environment), and street lamps and vending machines carry an additive `LightPool` quad (`assets/shaders/light_pool.gdshader`) on the ground. Do not add OmniLights or SpotLights to the town: the ground and road meshes are large and would hit WebGL's 8-lights-per-mesh limit. The apartment's lightmap was baked in daylight; rebake it in the editor (see above) so the room matches the night outside.
- **Evacuation route:** street guide signs lead from the entrance to the primary-school gym, the evacuation shelter: west along the main road, north up the west side road, east along the back street (z 40..45) and in through the school gate (about 170 m, three turns). The signs (`evac_sign_left/right/up`) and the area map (`evac_map_board`) come from `docs/models/make_town_evac.py`, the gym, gate and fence from `docs/models/make_town_school.py`, and the main building and school-ground equipment from `docs/models/make_town_school_grounds.py`. The school buildings carry no signs (only the gate has a name plate). Edit the route in `EVAC_SIGNS` in `docs/models/make_town_scene.py`: each sign has a yaw and the way on, and `sign_arrow()` picks the arrow, so a turned sign never points the wrong way. The map board's print shows the route, so redraw it if the route changes. The game ends there: the gym's sliding doors (`Neighborhood/GymDoor`, `scenes/props/gym_door.tscn`, `GymDoor`, an `Interactable` on layers 1 + 2) are shut and locked until the quake; after it (`MITIGATION` or `EVACUATION`) [E] slides them open, and once they are open the run ends: the phase becomes `EVACUATION` and `GameState.complete_evacuation()` fires, so the level controller shows Screen 20. The phone's Map app (`PhoneMapView`) shows the player's position and facing on `assets/images/phone/town_map.png`, drawn by `docs/models/make_phone_map.py` from the same layout; re-run it after any layout change. Like a street map it shows roads, buildings, home, the store and the school's name, but not the shelter or the way there: the street signs lead the player.
- **Centralized `Lighting` group:** `WorldEnvironment`, `SunLight`, and `Lights/*` live together under `Apartment1K/Lighting`.

---

## 4. HUD, `CanvasLayer` Ordering & Control Layout (`godot-control-layout`)

- **Explicit `CanvasLayer` stack:**
  - `Layer 1`: `HUD` (top objective banner) and `Player/CanvasLayer` (crosshair & interaction prompt)
  - `Layer 2`: `DebugUI` (top-left phase/status readout)
  - `Layer 5`: `ExplorationUI/OverlayLayer` (Profile / Bag / Guide overlays opened with `profile_toggle`, `bag_toggle`, `guide_toggle`, closed by pressing the same key again)
  - `Layer 10`: `BagLayer` and gas-valve puzzle (mutually exclusive modal interfaces)
  - `Layer 15`: `ScreenFlow/MessageScreen` (full-screen "text + [E] Continue" mission screens), `ScreenFlow/PrepResultScreen` (Screen 07 Preparation Score; only one of these two is open at a time) and `ScreenFlow/Smartphone` (Screen 11 phone; it slides up in the bottom-right corner and is put away before any full-screen screen opens), and `ScreenFlow/FireAnnouncementScreen` (Screen 12 "It looks like there is a fire nearby...": one line at the bottom over the live 3D view, no dim, so the red window glow stays visible), and `ScreenFlow/TitleScreen` (Screen 01 title with an opaque backdrop; its How to Play guide, Screen 02, opens inside it)
  - `Layer 20`: `DebriefLayer` (Screen 20 Final Result; its Details "Learn More" panel opens inside the same layer)
- **Title screen (Screen 01, #2):** `apartment_1k.tscn` stays the main scene; the title is `ScreenFlow`'s first step (`Step.TITLE`, the default `start_step`), shown in `ScreenFlow/TitleScreen` (`scenes/ui/title_screen.tscn`, `class_name TitleScreen`) with the player frozen and the mouse visible. It never reads `GameState`; it only emits `start_pressed`. On Game Start `ScreenFlow` calls `GameState.reset_run()`, captures the mouse (the click or key press is the user gesture Pointer Lock needs) and goes to Screen 03 (`MISSION1_INTRO`). How to Play Guide opens the same `GuideScreen` scene used in game (Screen 02) inside the title; closing it returns to the title. While open, the title consumes every key, so no game key (F5, F9, F10, phone, overlays) acts behind it. From Screen 20, Return to Title reloads the scene (title again); Play Again calls `ScreenFlow.skip_title_on_next_load()` first, so the new run starts at Screen 03.
- **Smartphone (Screen 11, #12):** `ScreenFlow/Smartphone` shares Layer 15 with the message screens and is never on screen together with them: `ScreenFlow` puts the free-mode phone away when anything else freezes the player (overlay, bag UI, message or result screen, debrief) or the quake starts.
  - **Flow:** when `GameState.phase_changed` goes from `QUAKE` to `MITIGATION`, Screen 10 (Safety Check) appears once; the alert follows about 1 s after the player continues from it (and only once no other screen is open). `ScreenFlow` freezes the player, keeps the mouse captured (the phone has no mouse input) and calls `show_alert()`; on `alert_closed` it resumes the player one frame later and continues with Screen 12.
  - **Input ownership:** `ScreenFlow._unhandled_input` takes the phone out with `phone_toggle` (Up) only while exploring (same rule as `ExplorationUI._can_open_overlay`, plus not already open and no alert on its way) and marks the key handled. Once open, the phone handles its own `phone_*` actions in `_unhandled_input`: arrow keys move, Enter/Space open an app, Backspace goes back or puts the phone away; in alert mode `[E]` (and Enter/Space/Backspace) closes the alert. The player keeps walking and using `[E]` on the world while the free-mode phone is out.
  - **Nearby fire noticed (Screen 12, #13):** there is no building announcement. After `alert_closed`, `ScreenFlow` keeps the player frozen and turns the view to the window by tweening the player yaw and head pitch toward the `FireGlow` haze (`FIRE_VIEW_SECONDS`); then it calls `start()` on every node in the `fire_glow` group (`scenes/props/fire_glow.tscn`, instanced under `Props`): one red `OmniLight3D` on the balcony (the old red haze panel is gone; a `LookTarget` marker keeps the view target) (no shadows, `omni_range` 4.5, never baked; it is the 8th light of the apartment, so do not add another there). After `FIRE_TEXT_DELAY` it starts `FireAnnouncementScreen`, which shows the English line `screen.fire_notice` (`GameText`) and emits `finished`. `ScreenFlow` then goes to `Step.MISSION2_INTRO` (Screen 13, #14): a `MessageScreen` with the `mission2_intro` text and an `[E] Start` prompt (`prompt_key` in `ScreenTexts`); the view stays turned to the window, the glow stays on, and continuing gives the player control back for Screen 14 (evacuation exploration). The burning house is `Neighborhood/FireFlames` (`scenes/props/fire_flames.tscn`, `FireFlames`, #97): flames and smoke on the roof of `HouseC7`, two `CPUParticles3D` emitters (92 quads in all, unshaded billboards, no real lights, CPU particles so the web build needs no GPU feedback). It is in the same `fire_glow` group, so the same `start()` / `stop()` calls drive it, and the view turns to `look_point()` (the smoke column above the roof; the roof itself is below the balcony wall) when a `fire_glow` node has one. Move the fire by moving that one node; keep the particle count under 100. A new run (`PREP`) kills the tween and calls `stop()` on the glow and the flames. The phase stays `MITIGATION`.
  - **No `GameState` in the phone:** the phone only emits `alert_closed`, `phone_closed` and `flashlight_toggled(on)`; `ScreenFlow` freezes the player, reads phases and drives the flashlight.
  - **Clips app:** a made-up short-video feed, the fifth app on the home screen (two columns, three rows; the home tiles are smaller so the third row fits). The rules are in `PhoneFeed` (`scripts/ui/phone_feed.gd`: post order, looping, likes, counts) and the full-screen view in `PhoneClipsView` (`scripts/ui/phone_clips_view.gd`, built in code, added under `Screen` above the wallpaper and below the status bar). Down / Up swipe to the next / previous post, Enter likes it, Backspace goes home. Each post is one 360x640 SVG (`assets/icons/phone/clips/post_<id>.svg`, no text in the picture) with its creator, caption and music line in `GameText` (`phone.clips.<id>.*`). The creators and numbers are fictional; no real app's name, logo or colours. The earthquake post (`quake`) is only pinned to the top of the feed once the phone has received the alert, so the feed never mentions an earthquake before it happens.
- **Container-driven layout:** Wrap HUD labels in `MarginContainer`s using anchor presets (`anchors_preset = 10` top-wide for `HUD/MarginContainer`) rather than hardcoded pixel coordinates so browser canvas resizing works cleanly.
- **WebGL Pointer Lock safety (`MOUSE_FILTER_IGNORE`):** Set `mouse_filter = Control.MOUSE_FILTER_IGNORE` (`2`) on every non-interactive HUD `Control` (`MarginContainer`, `ObjectiveLabel`, `DebugStatusLabel`, `Crosshair`, `PromptLabel`) so overlays never swallow mouse clicks needed to capture Pointer Lock in WebGL.
- **Symbol font for `▲ ▼ ◀ ▶`:** Godot's built-in font has no arrow or triangle glyphs, and the web build cannot borrow them from system fonts (they render as empty boxes). `assets/fonts/DejaVuSans-Bold.ttf` (license: `assets/fonts/DejaVuSans-LICENSE.txt`) is bundled for this: set it as the `font` of any `Label3D` or `Label` that shows such symbols, as the elevator call/door buttons and floor displays do. Plain-text labels keep the built-in font.
- **Icons no font has (emoji, bell):** neither font has emoji, so draw the icon as an SVG in `assets/icons/` and show it with a `Sprite3D` (`alpha_cut = 1`), like the elevator alarm bell (`assets/icons/alarm_bell.svg` on `AlarmButton` in `elevator_panel_inside.tscn`).

---

## 5. GDScript 4, Signals & CLI Verification (`godot-4-api-pitfalls`, `godot-signals`, `godot-verify`)

- **Static typing & Godot 4 APIs:**
  - Type all variables, parameters, and return types (`-> void`, `-> String`, `Array[String]`).
  - Write the type explicitly (never `:=`) whenever the value reads an Autoload such as `GameState`: `var all_safe: bool = GameState.bag_packed and GameState.gas_shut_off`. Autoloads are not loaded during `godot --import`, so `:=` inference on them fails with `Parse Error: Cannot infer the type of "<var>"` (the game still runs, but the import step and CI fail).
  - Use Godot 4 `CharacterBody3D.move_and_slide()` (zero arguments; reads `velocity`), `create_tween()` (kill any running `_tween` before starting a contradictory tween on doors/sliders), and `@export_enum` / `@onready`.
  - Check `event.keycode == KEY_F5 or event.physical_keycode == KEY_F5` for debug hotkeys so non-Latin IME layouts (e.g., Japanese IME) never block key triggers.
  - Debug keys in use: `F5` forces the quake (`QuakeController`), `F9` jumps straight to the Screen 11 phone alert (`ScreenFlow`, only while the player can move and the phone is away); `F10` jumps straight to the Screen 12 fire announcement (same rule). Pick a different free key for new debug actions; avoid `F8` (stops the game when run from the editor) and keys browsers reserve.
- **Signal discipline (`godot-signals`):**
  - Use Godot 4 first-class signal syntax (`GameState.state_changed.connect(_on_state_changed)` and `state_changed.emit()`), never Godot 3 string-based `connect()`.
  - Connect named method `Callable`s (not anonymous lambdas) to `GameState` Autoload signals so Godot automatically cleans up connections when scenes reload via `get_tree().reload_current_scene()`.
  - Wire signals upward/centrally via `GameState` (`bag_packing_requested`, `state_changed`, `phase_changed`, `evacuation_completed`) to keep props decoupled from UI.
- **Headless CLI verification (`godot-verify`):**
  - Note: `--check-only --script` validates standalone scripts, while scripts referencing the `GameState` Autoload must be verified by running the project/scene so autoloads initialize.
  - Run full headless import + startup verification before demos or commits:
    ```powershell
    & "C:\Users\aalaa\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" --headless --path "c:\Users\aalaa\Documents\disastergame" --import
    & "C:\Users\aalaa\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" --headless --path "c:\Users\aalaa\Documents\disastergame" --quit-after 60
    ```
  - Always inspect stdout/stderr for zero `SCRIPT ERROR`, `Parse Error`, `ERROR:`, or broken resource UIDs/paths.
- **Unit tests (`res://tests/`):** `godot --headless --path . --script res://tests/run_tests.gd` runs every `tests/test_*.gd` (each extends `res://tests/unit_test_base.gd`; `test_*` methods with `check()` / `check_eq()`) and exits 1 on any failure; CI runs it on every PR. A test that hits an engine or script error (`SCRIPT ERROR`, `push_error`) also fails; `push_warning` does not. Tests have no `class_name`, and build their own `GameState` instance because autoloads are not loaded in `--script` mode.
  - CI (`.github/workflows/godot-check.yml`) repeats this import + headless run on every PR and push to `main` and fails on any of these patterns; download the `godot-logs` artifact from the run to see the full output.

---

## 6. Web Export, Browser Testing & Preview Links

- **Shared preset:** `export_presets.cfg` holds the only export preset, `Web`. Do not add a second web preset or change these options without telling the team:
  - `variant/thread_support=false`: single-threaded build (CLAUDE.md §1). It needs no COOP/COEP headers, so any static host works.
  - `vram_texture_compression/for_desktop=true` and `for_mobile=true`: desktop browsers use S3TC/BPTC, iPhone/iPad Safari use ETC2/ASTC. Godot refuses the export unless `project.godot` has `textures/vram_compression/import_etc2_astc=true`.
  - `exclude_filter="skills-lock.json, tests/*"`: keeps agent tooling files and the unit tests out of the game data (`docs/` is already excluded by `docs/.gdignore`).
- **Export templates:** a web export needs the Godot 4.8 web templates. Either use **Editor → Manage Export Templates → Download and Install** (1.3 GB, all platforms) or install only the web part (~19 MB):
  ```bash
  python3 .github/scripts/fetch_web_templates.py 4.8 "<templates folder>/4.8.stable"
  # Windows: %APPDATA%\Godot\export_templates   Linux: ~/.local/share/godot/export_templates
  # macOS:   ~/Library/Application Support/Godot/export_templates
  ```
- **Export and play locally:** in the editor, **Project → Export → Web → Export Project** into `build/web/` (or use the **Remote Debug → Run in Browser** button), or from the command line:
  ```bash
  mkdir -p build/web   # Godot does not create the folder itself
  "<GODOT>" --headless --path . --export-release "Web" build/web/index.html
  python3 -m http.server 8060 --directory build/web
  ```
  Open `http://localhost:8060`. Opening `index.html` straight from disk does not work. Check the browser console (F12) for `ERROR:` lines as well as the game itself.
- **Text glyphs:** the web build has no system font fallback. Only use characters from Godot's built-in font (Latin letters, digits, common punctuation) in player-facing text, including `Label3D`. `▲ ▼ ◀ ▶ ↑ →`, emoji and CJK show as empty boxes in the browser and log `Parameter "fd" is null` errors. Use words (`Up`, `Open`) or bundle a font that contains the symbols.
- **CI:** the `web-export` job in `.github/workflows/godot-check.yml` exports the `Web` preset on every PR and push to `main`, fails on export errors, and uploads the build as the `web-build` artifact (kept 14 days). To play an artifact: download and unzip it, then serve the folder with the `http.server` command above.
- **Preview links (Netlify):** when the repository secrets `NETLIFY_AUTH_TOKEN` and `NETLIFY_SITE_ID` are set, the same job deploys every PR to `https://pr-<number>--<site>.netlify.app` (and comments the link on the PR) and deploys `main` to the live site. Without the secrets, the deploy steps are skipped and the job stays green. Setup (once, by a repo admin):
  1. Create a free Netlify account and an empty site (**Add new project → Deploy manually**, drop any folder). Copy its **Project ID** (called **Site ID** in older Netlify screens) from its configuration page.
  2. Create a personal access token under *User settings → Applications → Personal access tokens*.
  3. In GitHub, *Settings → Secrets and variables → Actions*, add `NETLIFY_SITE_ID` and `NETLIFY_AUTH_TOKEN`.
