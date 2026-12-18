# AGENTS.md — `disastergame` (Godot 4.8 / WebGL 2.0)

First-person Japanese apartment (1K) earthquake survival simulation built in **Godot 4.8 (GDScript, Jolt Physics)** for **single-threaded WebGL 2.0 (`gl_compatibility`)**. Built by a 5-person student team using AI coding agents.

> **Full Reference:** Always follow `docs/GODOT_RULES.md` and the installed project skills in `.agents/skills/` and `.claude/skills/` (`godot-webgl-3d-graphics` + `ziva-sh/godot-skills`: `godot-4-api-pitfalls`, `godot-scene-organization`, `godot-signals`, `godot-control-layout`, `godot-verify`).

---

## 1. Workflow & Team Guardrails

- **Plan before editing:** For any multi-file change, scene refactor, or architectural addition, output a brief plan (files touched, signal/collision impact, risks) and wait for approval before modifying files.
- **Branch & merge hygiene:** Do feature work on dedicated branches (`feat/<area>`) to avoid `.tscn` merge conflicts across the 5-person team. Never commit `.godot/` cache files, and discard accidental Godot Editor `unique_id`-only churn when staging.
- **Open Godot Editor warning:** If the Godot Editor is open while an agent edits `.tscn` files on disk, use **Project → Reload Current Project** (do **not** save stale in-memory tabs over disk changes).
- **Keep the demo playable:** Never break the core 4-phase loop (`PREP` → `QUAKE` → `MITIGATION` → `EVACUATION`), `GameState` signal wiring, raycast interaction, or WebGL exportability.
- **Preserve `.uid` files:** Godot 4.4+ tracks resources via `.uid` sidecars. When moving or renaming `.gd`, `.tscn`, `.tres`, or assets, move/update their `.uid` files and `res://` references together—never leave orphaned `.uid` files or broken `ext_resource` paths.
- **Safe `.tscn` editing:** Keep edits to `.tscn` files targeted and minimal—**never** overwrite `apartment_1k.tscn` wholesale (it contains an embedded ~70 KB baked UV2 `ArrayMesh` subresource). When adding typed `@export` node references by hand in `.tscn`, always include `node_paths=PackedStringArray(...)`.
- **Single-threaded WebGL only:** Pure GDScript only (no C#, no `Thread` / `WorkerThreadPool`). Any audio or Pointer Lock capture must trigger from a direct user gesture (click/keypress) for Safari/Chrome WebGL compatibility.

---

## 2. Project Structure & `GameState` Contract

```text
res://
├── autoloads/                  # Global singleton: game_state.gd (GameState)
├── assets/materials/           # Shared .tres StandardMaterial3D resources
├── docs/GODOT_RULES.md         # Canonical team ruleset
├── scenes/
│   ├── world/                  # apartment_1k.tscn, modular world zones, .lmbake/.exr, level controller
│   ├── player/                 # player.tscn, player.gd
│   ├── props/                  # Standalone reusable 3D props (furniture, doors, switches, elevator, interactables)
│   └── ui/                     # mock_bag_ui.tscn, bag_packing_ui.tscn, debrief_ui.tscn
└── scripts/
    ├── core/                   # Base classes (Interactable, ToggleInteractable)
    ├── props/                  # Prop behaviors
    ├── ui/                     # UI controllers
    └── world/                  # Room / quake / cover controllers
```

- **`GameState` Autoload (`autoloads/game_state.gd`):**
  - **Phases:** `GameState.Phase.{PREP, QUAKE, MITIGATION, EVACUATION}`
  - **Signals:** `phase_changed(new_phase)`, `state_changed`, `bag_packing_requested`, `evacuation_completed`
  - **Flags:** `took_cover_in_quake`, `bag_packed`, `gas_shut_off`, `breaker_shut_off`, `packed_items: Array[String]`

---

## 3. Hard Technical Rules

### Renderer & WebGL 2.0 (`gl_compatibility`)
- **Commit & export** strictly with `renderer/rendering_method="gl_compatibility"`.
- **Banned Forward+ features:** Never enable `SDFGI`, `VoxelGI`, `VolumetricFog`, `SSIL`, `SSAO`, or `SSR` on `WorldEnvironment`.
- **Light & shadow budget:**
  - Max **1–2 real-time shadow lights per room** (`SunLight` + at most 1 ceiling light per perimeter room; `shadow_enabled = false` on interior/lobby fill lights).
  - WebGL caps each `MeshInstance3D` at **8 OmniLights / 8 SpotLights**—keep `omni_range` tight (`2.2m–4.8m`) so `Geometry/CSGBakedMeshInstance3D` never drops lights.
- **LightmapGI integrity & exterior matching:**
  - Keep `LightmapGI` at `Apartment1K` root. **Never rename or reparent `Geometry/CSGBakedMeshInstance3D`** without rebaking (`apartment_1k.lmbake` binds slices by node path). Only switch to `"forward_plus"` temporarily to click **Bake Lightmaps**, then immediately revert to `"gl_compatibility"`.
  - Keep `WorldEnvironment` ambient light calibrated in linear space to `LightmapGI`'s custom environment color so unbaked exterior CSGs and dynamic props match `CSGBakedMeshInstance3D` seamlessly.
- **Per-instance safety:** Set `resource_local_to_scene = true` on any `ShaderMaterial`, dynamic mesh, or runtime-toggled emissive `StandardMaterial3D` inside reusable props (`mirror.tscn`, `kitchen_unit.tscn`, `autolock_door.tscn`, etc.).
- **Materials & Camera:** Reuse `.tres` files in `res://assets/materials/` with `texture_filter = 2` (`NEAREST_WITH_MIPMAPS`). Keep `Camera3D` at `near = 0.05`, `far = 150.0`. Separate translucent glass panes by `>= 0.03m`.

### Scene Modularity & Physics Layers
- **No inline props:** Every piece of furniture, fixture, appliance, door, switch, or interactable MUST be a standalone `.tscn` in `res://scenes/props/` instanced into level scenes. Only architectural shells/backdrops stay under `Geometry/`.
- **Prop anatomy:** Root at `Vector3.ZERO`, `scale = Vector3.ONE`, floor-contact pivot (`y = 0.1` on 6F in `apartment_1k.tscn`, `y = -14.9` on 1F). Never non-uniformly scale physics bodies or `CollisionShape3D`. Keep `MeshInstance3D` and `CollisionShape3D` as siblings. Use `AnimatableBody3D` moved in `_physics_process` for moving platforms/elevators (Jolt Physics).
- **Collision contract (`project.godot`):**
  - `Layer 1` (`World`): walls, floors, static furniture (`collision_layer = 1`).
  - `Layer 2` (`Interactables`): raycast-targeted props (`collision_layer = 3` — blocks player on Layer 1 + hit by `Head/RayCast3D` on Layer 2).
- **Node wiring:** Use `%UniqueNames` (`unique_name_in_owner = true`) for UI nodes inside containers and typed `@export` for cross-branch references.

### HUD & `CanvasLayer` Stack
- **Strict layer ordering:**
  - `Layer 1`: `HUD` (objective banner) & `Player/CanvasLayer` (crosshair, prompt)
  - `Layer 2`: `DebugUI`
  - `Layer 10`: `BagLayer` (Mochimono Tetris / bag packing UI)
  - `Layer 20`: `DebriefLayer` (end-of-run evaluation)
- **Layout & Pointer Lock:** Use `MarginContainer`/containers + anchors (no hardcoded pixel positions). Set `mouse_filter = Control.MOUSE_FILTER_IGNORE` (`2`) on all non-interactive HUD controls so clicks still capture Pointer Lock in WebGL.

### GDScript 4 & Signals
- **Strict typing:** Type all vars, params, arrays (`Array[String]`), and return types (`-> void`).
- **Explicit types for Autoload values:** Never use `:=` when the value reads an Autoload such as `GameState` (e.g. `var lit: bool = is_on and not GameState.breaker_shut_off`, not `var lit := ...`). Autoloads are not loaded during `--import`, so `:=` there fails with `Parse Error: Cannot infer the type of "<var>"`, which breaks the CI headless check.
- **Godot 4 APIs only:** Zero-arg `move_and_slide()`, `create_tween()` (kill existing `_tween` before starting a new one), `@onready`, `@export_enum`. For debug hotkeys, check both `event.keycode` and `event.physical_keycode` (Japanese IME safety).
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
# macOS / Linux
godot --headless --path . --import
godot --headless --path . --quit-after 60
```

*(Note: `--check-only --script` works for standalone scripts, but scripts referencing the `GameState` Autoload must be verified via the full headless run above.)*

---

## 5. Keeping Docs Synced

When you introduce a new architectural pattern, physics layer, `CanvasLayer`, or WebGL constraint, update `docs/GODOT_RULES.md` (and `CLAUDE.md` / `AGENTS.md` if it is a hard guardrail) in the same commit.
