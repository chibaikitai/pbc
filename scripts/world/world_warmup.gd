class_name WorldWarmup
extends RefCounted
## Draws every kind of thing in the world once, behind the loading screen, so the browser
## compiles its shaders during the loading screen and not as freezes while playing.
## WebGL compiles a shader the first time something is drawn, and only things inside the
## camera view are drawn. So the world is hidden first, then shown unit by unit (a unit is a
## prop, a building, a pedestrian...), and a warm-up camera looks at the first unit of each
## kind for one frame. Units that look the same as one already drawn are just shown again.
## Everything (visibility, current camera) is put back at the end. Progress is reported after
## every frame, so the loading bar moves between the freezes.

signal progress(fraction: float)

## Top-level nodes of the level that are never part of the warm-up.
const SKIP_ROOT_NODES: Array[StringName] = [&"Player", &"Lighting", &"PackingSpots"]
## Instanced scenes that only hold other things: they are opened, not drawn as one unit.
const CONTAINER_SCENES: Array[String] = ["res://scenes/world/neighborhood.tscn"]
const FOV: float = 70.0
const MAX_DISTANCE: float = 120.0
## Frames the real view is drawn at the end.
const FINAL_FRAMES: int = 2
## Render layer 11: seen only by mirrors (the player's body).
const MIRROR_ONLY_LAYER_BIT: int = 1 << 10
## How far in front of the warm-up camera the first-person copies are drawn, and their size.
const FIRST_PERSON_DISTANCE: float = 0.6
const FIRST_PERSON_SIZE: float = 0.3

var _tree: SceneTree = null


## Runs the warm-up. world is the level root (the Apartment1K node). The player's own camera
## is current again when it returns.
func run(tree: SceneTree, world: Node3D) -> void:
	_tree = tree
	var started: int = Time.get_ticks_msec()
	var real_camera: Camera3D = world.get_viewport().get_camera_3d()
	var units: Array[Node3D] = []
	for child: Node in world.get_children():
		if child is Node3D and not SKIP_ROOT_NODES.has(child.name):
			_collect_units(child as Node3D, units)
	# The player's body (seen only in mirrors) is the one part of the skipped Player drawn here.
	var avatar: Node3D = world.get_node_or_null(^"Player/PlayerAvatar") as Node3D
	if avatar != null:
		units.append(avatar)
	# Hide everything, then draw it back unit by unit.
	var was_visible: Dictionary = {}
	for unit: Node3D in units:
		was_visible[unit] = unit.visible
		unit.visible = false
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.05
	camera.far = 150.0
	if real_camera != null:
		# Plus the mirror-only layer (the player's body), which mirrors draw.
		camera.cull_mask = real_camera.cull_mask | MIRROR_ONLY_LAYER_BIT
	world.add_child(camera)
	camera.make_current()
	await _next_frame()
	var seen: Dictionary = {}
	var plan: Array = []
	for unit: Node3D in units:
		var box: AABB = _bounds(unit)
		if box.size == Vector3.ZERO:
			plan.append([unit, false, box])
			continue
		var key: String = _kind_key(unit)
		var is_new: bool = not seen.has(key)
		seen[key] = true
		plan.append([unit, is_new, box])
	var total: int = 0
	for entry: Array in plan:
		if entry[1]:
			total += 1
	var done: int = 0
	for entry: Array in plan:
		var unit: Node3D = entry[0] as Node3D
		unit.visible = true
		if entry[1]:
			_aim(camera, entry[2] as AABB)
			await _next_frame()
			done += 1
			progress.emit(float(done) / float(total + 1))
	# The real view last: the first frame the player sees is already drawn.
	for unit: Node3D in units:
		unit.visible = bool(was_visible[unit])
	await _warm_first_person(world, camera)
	camera.queue_free()
	if real_camera != null:
		real_camera.make_current()
	for i: int in FINAL_FRAMES:
		await _next_frame()
	progress.emit(1.0)
	print("[loading] warm-up: %d units, %d looks, %d ms" % [units.size(), total, Time.get_ticks_msec() - started])


## Held things (every ShelfItemProp, which the bag items and the shelf items are) and the
## first-person hand are drawn in front of everything with a copy of their materials that has
## Z clip scale on (FirstPersonHand.set_in_front), and that copy is a different shader. Draw a
## script-free copy of each kind's meshes with those materials once, in front of the camera.
func _warm_first_person(world: Node3D, camera: Camera3D) -> void:
	var roots: Array[Node3D] = []
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ShelfItemProp or n is FirstPersonHand:
			roots.append(n as Node3D)
			continue
		stack.append_array(n.get_children())
	var seen: Dictionary = {}
	for root: Node3D in roots:
		var key: String = _kind_key(root)
		if seen.has(key):
			continue
		seen[key] = true
		var copy: Node3D = _mesh_copy(root)
		if copy == null:
			continue
		FirstPersonHand.set_in_front(copy, true)
		camera.add_child(copy)
		copy.position = Vector3(0.0, 0.0, -FIRST_PERSON_DISTANCE)
		await _next_frame()
		copy.queue_free()


## A Node3D holding a plain MeshInstance3D for every visible mesh under root (same mesh and
## materials, no scripts or bodies), scaled to FIRST_PERSON_SIZE. null if root has no mesh.
func _mesh_copy(root: Node3D) -> Node3D:
	var holder: Node3D = Node3D.new()
	var inverse: Transform3D = root.global_transform.affine_inverse()
	var box: AABB = AABB()
	var first: bool = true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var source: MeshInstance3D = node as MeshInstance3D
		if source.mesh == null:
			continue
		var mesh_copy: MeshInstance3D = MeshInstance3D.new()
		mesh_copy.mesh = source.mesh
		for surface: int in source.mesh.get_surface_count():
			mesh_copy.set_surface_override_material(surface, source.get_active_material(surface))
		mesh_copy.transform = inverse * source.global_transform
		holder.add_child(mesh_copy)
		var part: AABB = mesh_copy.transform * source.mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if first:
		holder.free()
		return null
	var longest: float = maxf(box.get_longest_axis_size(), 0.01)
	holder.scale = Vector3.ONE * (FIRST_PERSON_SIZE / longest)
	for child: Node in holder.get_children():
		(child as Node3D).position -= box.get_center()
	return holder


func _next_frame() -> void:
	await RenderingServer.frame_post_draw


## Units: nodes drawn as one thing. Plain Node3D groups (Props, Buildings, StreetProps...)
## are opened; instanced scenes, meshes and CSG shapes are units.
func _collect_units(node: Node3D, units: Array[Node3D]) -> void:
	var group: bool = node.get_class() == &"Node3D" \
			and (node.scene_file_path.is_empty() or CONTAINER_SCENES.has(node.scene_file_path))
	if group and node.get_child_count() > 0:
		for child: Node in node.get_children():
			if child is Node3D:
				_collect_units(child as Node3D, units)
		return
	if _has_geometry(node):
		units.append(node)


func _has_geometry(node: Node) -> bool:
	if node is GeometryInstance3D or node is GPUParticles3D:
		return true
	for child: Node in node.get_children():
		if _has_geometry(child):
			return true
	return false


## The world-space box round every mesh under node.
func _bounds(node: Node) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			var g: GeometryInstance3D = n as GeometryInstance3D
			var local: AABB = g.get_aabb()
			if local.size != Vector3.ZERO:
				var world_box: AABB = g.global_transform * local
				box = world_box if first else box.merge(world_box)
				first = false
		stack.append_array(n.get_children())
	return box


## What a unit looks like: its scene and the meshes in it (pedestrians share a scene but wear
## different models), so one look per kind is enough.
func _kind_key(node: Node3D) -> String:
	var parts: PackedStringArray = PackedStringArray([node.scene_file_path, node.get_class()])
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh != null:
				parts.append(mesh.resource_path if not mesh.resource_path.is_empty() else str(mesh.get_rid().get_id()))
		stack.append_array(n.get_children())
	parts.sort()
	return "|".join(parts)


func _aim(camera: Camera3D, box: AABB) -> void:
	var center: Vector3 = box.get_center()
	var radius: float = maxf(box.size.length() * 0.5, 0.2)
	var distance: float = clampf(radius * 1.3 + 0.5, 0.5, MAX_DISTANCE)
	var dir: Vector3 = Vector3(0.6, 0.35, 0.7).normalized()
	camera.global_position = center + dir * distance
	camera.look_at(center, Vector3.UP)
