class_name StaticMeshMerge
extends Node
## Web performance: a furniture model is dozens of small meshes (the kitchen is 358: every
## cabinet panel, grate bar, hinge and pot), and the browser pays about 7.7 us for every draw
## call. This node (a child of a prop scene, `target` = the prop's root) joins the static,
## non-interactive meshes that share a material into ONE mesh per material, once, when the
## prop is ready. The look is unchanged (same materials, same positions).
##
## Never merged (they stay as they are, so scripts, tweens and hints keep working):
##  - anything with a script on it or above it, or that sits under a script node's parent (a door
##    pivot whose DoorBody child has the script, a drawer, a hint pulse),
##  - anything a script points to through an exported NodePath / Node (knob pivots, display,
##    glow, plate...), with everything below it,
##  - the subtrees in `keep` (paths relative to `target`), hidden meshes, meshes with a material
##    override, blend shapes, a skin or a mirrored (negative scale) transform, and any
##    see-through material (sorting) or shader material,
##  - anything inside a node that is itself a collision body with a script (items, drawers).
## Meshes that differ in culling-relevant settings (shadows, layers, visibility range, GI mode)
## or in vertex layout are merged in separate groups.

@export var target: NodePath = ^".."
## Subtrees (relative to `target`) that must not be merged.
@export var keep: Array[NodePath] = []
## Node names (anywhere below `target`) that must not be merged, with everything below them.
@export var keep_names: PackedStringArray = []
## Node names a script may point to without protecting them (a script's `model_path` to the
## whole model would otherwise keep everything unmerged).
@export var ignore_refs_to: PackedStringArray = []
## Node names whose script is only a wrapper (an item's `Item_Model` pickup box): treated as a
## plain node, so the meshes below it are merged and stay below it.
@export var allow_scripts_on: PackedStringArray = []

var merged_count: int = 0
var surface_count: int = 0


func _ready() -> void:
	# Deferred: the prop's own _ready (shelf items are wrapped there) runs first.
	_merge.call_deferred()


func _merge() -> void:
	var root: Node3D = get_node_or_null(target) as Node3D
	if root == null or not root.is_inside_tree():
		return
	var protected: Dictionary = {}
	_collect_protected(root, root, protected)
	for ignored: String in ignore_refs_to:
		var ignored_node: Node = root.find_child(ignored, true, false)
		if ignored_node != null:
			protected.erase(ignored_node)
	for path: NodePath in keep:
		var node: Node = root.get_node_or_null(path)
		if node != null:
			protected[node] = true
	var sources: Array[MeshInstance3D] = []
	_collect_sources(root, root, protected, sources)
	if sources.is_empty():
		return
	var groups: Dictionary = {}
	for mi: MeshInstance3D in sources:
		if relative_transform(mi, root).basis.determinant() <= 0.0:
			continue
		for s: int in mi.mesh.get_surface_count():
			var material: Material = mi.get_active_material(s)
			var key: String = group_key(mi, s, material)
			if key == "":
				continue
			if not groups.has(key):
				groups[key] = {"material": material, "items": [], "owner": mi}
			(groups[key]["items"] as Array).append([mi, s])
	var by_flags: Dictionary = {}
	for key: String in groups:
		var group: Dictionary = groups[key]
		var items: Array = group["items"]
		var flags: String = key.get_slice("|", 0)
		if not by_flags.has(flags):
			by_flags[flags] = []
		(by_flags[flags] as Array).append(group)
	var used: Dictionary = {}
	for flags: String in by_flags:
		var groups_here: Array = by_flags[flags]
		var out: MeshInstance3D = MeshInstance3D.new()
		out.name = "MergedStatic"
		var mesh: ArrayMesh = ArrayMesh.new()
		var anchor: Node3D = common_parent(groups_here, root)
		for group: Dictionary in groups_here:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for item: Array in group["items"]:
				var src: MeshInstance3D = item[0]
				st.append_from(src.mesh, item[1], relative_transform(src, anchor))
				used[src] = true
			st.set_material(group["material"])
			st.commit(mesh)
			surface_count += 1
		if mesh.get_surface_count() == 0:
			continue
		out.mesh = mesh
		var first: MeshInstance3D = (groups_here[0] as Dictionary)["owner"]
		copy_settings(first, out)
		anchor.add_child(out)
	# Hide and remove what was merged (only meshes whose every surface went into a group).
	for src: MeshInstance3D in used:
		if is_instance_valid(src):
			src.visible = false
			src.queue_free()
			merged_count += 1


## The deepest Node3D that holds every mesh of the groups (their merged mesh goes there, so it
## moves with them when a wrapper such as an item's box is carried).
func common_parent(groups_here: Array, root: Node3D) -> Node3D:
	var anchor: Node3D = null
	for group: Dictionary in groups_here:
		for item: Array in group["items"]:
			var parent: Node3D = (item[0] as MeshInstance3D).get_parent() as Node3D
			if anchor == null:
				anchor = parent
			else:
				while anchor != root and not anchor.is_ancestor_of(parent) and anchor != parent:
					anchor = anchor.get_parent() as Node3D
	return anchor if anchor != null else root


## Meshes that must stay (referenced by a script) or whose parents are interactive.
func _collect_protected(node: Node, root: Node, protected: Dictionary) -> void:
	if node != root and node.get_script() != null and not allow_scripts_on.has(str(node.name)):
		protected[node] = true
		var parent: Node = node.get_parent()
		if parent != null and parent != root:
			protected[parent] = true
	if node.get_script() != null and not allow_scripts_on.has(str(node.name)):
		for info: Dictionary in node.get_property_list():
			var usage: int = int(info.get("usage", 0))
			if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var value: Variant = node.get(str(info["name"]))
			if value is Node and root.is_ancestor_of(value as Node):
				protected[value] = true
			elif value is NodePath and not (value as NodePath).is_empty():
				var ref: Node = node.get_node_or_null(value as NodePath)
				if ref != null and root.is_ancestor_of(ref):
					protected[ref] = true
			elif value is Array:
				for entry: Variant in value as Array:
					if entry is Node and root.is_ancestor_of(entry as Node):
						protected[entry] = true
					elif entry is NodePath:
						var ref2: Node = node.get_node_or_null(entry as NodePath)
						if ref2 != null and root.is_ancestor_of(ref2):
							protected[ref2] = true
	for child: Node in node.get_children():
		_collect_protected(child, root, protected)


func _collect_sources(node: Node, root: Node, protected: Dictionary, out: Array[MeshInstance3D]) -> void:
	if node != root:
		if protected.has(node) or node == self:
			return
		if node.get_script() != null and not allow_scripts_on.has(str(node.name)):
			return
		if keep_names.has(str(node.name)):
			return
	if node is MeshInstance3D and is_mergeable(node as MeshInstance3D):
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_sources(child, root, protected, out)


static func is_mergeable(mi: MeshInstance3D) -> bool:
	if not mi.mesh is ArrayMesh or not mi.visible or mi.material_override != null or mi.skin != null:
		return false
	if mi.get_blend_shape_count() > 0:
		return false
	for g: StringName in mi.get_groups():
		if not str(g).begins_with("_"):
			return false
	for s: int in mi.mesh.get_surface_count():
		if group_key(mi, s, mi.get_active_material(s)) == "":
			return false
	return true


## One merge group per material and vertex layout; "" means the surface is left alone.
static func group_key(mi: MeshInstance3D, surface: int, material: Material) -> String:
	var m: BaseMaterial3D = material as BaseMaterial3D
	if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return ""
	if mi.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
		return ""
	var keep_bits: int = Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_COLOR \
			| Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_TANGENT
	var format: int = mi.mesh.surface_get_format(surface) & keep_bits
	var flags: String = "%d,%d,%d,%d,%s,%s,%s,%s,%s,%d,%s,%s" % [
		mi.cast_shadow, mi.layers, mi.gi_mode, mi.visibility_range_fade_mode,
		mi.visibility_range_begin, mi.visibility_range_end, mi.visibility_range_begin_margin,
		mi.visibility_range_end_margin, mi.extra_cull_margin, format, mi.lod_bias,
		mi.ignore_occlusion_culling]
	return "%s|%d" % [flags, material.get_instance_id()]


static func copy_settings(from: MeshInstance3D, to: MeshInstance3D) -> void:
	to.cast_shadow = from.cast_shadow
	to.layers = from.layers
	to.gi_mode = from.gi_mode
	to.visibility_range_begin = from.visibility_range_begin
	to.visibility_range_end = from.visibility_range_end
	to.visibility_range_begin_margin = from.visibility_range_begin_margin
	to.visibility_range_end_margin = from.visibility_range_end_margin
	to.visibility_range_fade_mode = from.visibility_range_fade_mode
	to.extra_cull_margin = from.extra_cull_margin


## The transform of `node` in `root`'s space, from the local transforms on the way up.
static func relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xf = (current as Node3D).transform * xf
		current = current.get_parent()
	return xf
