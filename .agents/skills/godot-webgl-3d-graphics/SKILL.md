---
name: godot-webgl-3d-graphics
description: Graphical, lighting, material, and scene-hygiene rules for Godot 4 3D games targeting the WebGL 2.0 (Compatibility) renderer. Use when auditing or refactoring 3D scenes, props, lighting, environments, materials, or HUD/UI nodes.
---

# Godot 4 3D Graphics & WebGL 2.0 (Compatibility) Ruleset

## 1. Renderer & WebGL 2.0 Constraints
- **Target renderer:** `gl_compatibility` (OpenGL ES 3 / WebGL 2.0). Never enable Forward+-only features that fail or silently degrade in WebGL:
  - No `SDFGI`, `VoxelGI`, `VolumetricFog`, `SSIL`, `SSAO`, or `SSR` on `WorldEnvironment`.
  - Use `LightmapGI` (baked) or simple `DirectionalLight3D` + a few `OmniLight3D` / `SpotLight3D` nodes instead.
- **Shadow budget:** Keep real-time shadow-casting lights to **1–2 active lights** per room. Disable `shadow_enabled` on small fill lights and bounce lights.
- **8-light-per-mesh limit:** `gl_compatibility` (WebGL 2.0) caps each mesh at **8 local lights** (`OmniLight3D`/`SpotLight3D`). Keep `omni_range` tight per room so a single baked interior mesh never exceeds 8 overlapping lights and silently drops lights.
- **`LightmapGI` baking workflow:** Place `LightmapGI` at the scene root (it only bakes siblings/children of its parent), bake `CSGCombiner3D` rooms to visible `MeshInstance3D`s with `gi_mode = Static` and unwrapped `UV2`, and run the bake in `forward_plus` before switching back to `gl_compatibility` for WebGL.
- **`SubViewport` & instanced materials:** Minimize active `SubViewport`s (e.g., mirrors) for WebGL fill-rate, and always set `resource_local_to_scene = true` on `ShaderMaterial` or dynamic meshes inside reusable props so multiple instances don't overwrite each other's textures or dimensions.
- **Transparency:** Avoid overlapping `TRANSPARENCY_ALPHA` meshes (causes sorting artifacts and overdraw in WebGL). Use `TRANSPARENCY_ALPHA_SCISSOR` for cutouts and `TRANSPARENCY_DISABLED` for solid props.

## 2. Prop & Scene Structure
- **No inline props:** Every reusable or interactive object (furniture, valves, breakers, bags, doors, clutter) MUST be its own `.tscn` under `res://scenes/props/` and instanced into level scenes—never left as raw child meshes inside a room scene.
- **Pivot & scale discipline:**
  - Root node of a prop scene sits at `Vector3.ZERO` with `scale = Vector3.ONE`.
  - Place pivot at the base (floor contact) for standing props, or hinge axis for doors/valves.
  - Never apply non-uniform scale to `CollisionShape3D` or physics body roots; scale the mesh or adjust shape dimensions instead.
- **Visual/collision separation:** Keep `MeshInstance3D` (visual) and `CollisionShape3D` (physics) as clean siblings under the prop root so art can be swapped without breaking raycasts or collision layers/masks.

## 3. Materials & Low-Poly / PS2 Aesthetic Hygiene
- **Shared `.tres` materials:** Save reusable `StandardMaterial3D` resources under `res://assets/materials/` rather than duplicating inline `SubResource` materials across every mesh.
- **Texture filtering:** For crisp low-poly / PS2-style textures, set `texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST` (or `NEAREST_WITH_MIPMAPS`) explicitly on materials.
- **Readability over darkness:** Even in nighttime/power-outage interiors, maintain a subtle ambient light (`ambient_light_energy` 0.15–0.35) or weak fill light so players can read silhouettes and interactables without squinting on web monitors.
- **Interactable readability:** Interactive props must have clear visual contrast or a subtle highlight/prompt state—never rely purely on wall-of-text HUD instructions.

## 4. Camera & Lighting Setup
- Keep `Camera3D` `near` plane at `>= 0.05` (prevents Z-fighting in WebGL 24-bit depth buffers) and `far` plane tight for indoor scenes (`50.0`–`150.0`).
- Centralize lighting and `WorldEnvironment` inside a dedicated `Lighting` node group in the level scene so rooms stay scannable and easy to tune.

## 5. HUD & CanvasLayer UI
- Place all 2D HUD/menus under a dedicated `CanvasLayer` with explicit `layer` ordering (e.g., HUD `1`, Modal/Bag UI `10`, Debrief/Pause `20`).
- Use `Control` containers (`MarginContainer`, `VBoxContainer`, `HBoxContainer`) and anchors—never hardcode pixel positions that break when the browser canvas resizes.
- Keep `mouse_filter = Control.MOUSE_FILTER_IGNORE` on non-interactive HUD overlays so they never swallow pointer-lock or click events in WebGL.
