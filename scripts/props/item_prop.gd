class_name ItemProp
extends Node3D
## A small item (bread, flashlight, ...) lying around the apartment, built from a Blender model
## that is the child named `Model`. Before the simulation the player can take it in the hand
## ([E]) and put it in the bag ([B]), exactly like the things on the bookshelf (ShelfItemProp).
## Hints and the bag list come from the BookshelfProp node, which hosts the pickup hint line.

## Shown in the prompts and in the bag list.
@export var display_name: String = "Item"
## Meshes hidden until a script switches them on (e.g. the flashlight's beam cone).
@export var hide_nodes: PackedStringArray = []
## Meshes whose glow (emission) is switched off, so the item starts "off".
@export var dark_nodes: PackedStringArray = []
## Some Blender models are not in metres: this scales the model's children.
@export var model_scale: float = 1.0
## Switch off the lights that come with the model (flashlight and battery start "off").
@export var lights_off: bool = false
@export var pickable: bool = true
@export var take_prompt: String = "[E] Take %s"
@export var put_back_prompt: String = "[E] Put Back %s"

var item: ShelfItemProp = null


func _ready() -> void:
	var model: Node3D = get_node_or_null("Model") as Node3D
	if model == null:
		return
	if not is_equal_approx(model_scale, 1.0):
		for child: Node in model.get_children():
			(child as Node3D).scale *= model_scale
	for node_name: String in hide_nodes:
		var node: Node3D = model.find_child(node_name, true, false) as Node3D
		if node != null:
			node.visible = false
	if lights_off:
		for light: Node in model.find_children("*", "Light3D", true, false):
			(light as Light3D).visible = false
	for node_name: String in dark_nodes:
		_switch_off_glow(model.find_child(node_name, true, false) as MeshInstance3D)
	if pickable:
		item = ShelfItemProp.new()
		item.setup_model(model, display_name, take_prompt, put_back_prompt)
		_adopt.call_deferred()


func _adopt() -> void:
	var hud: Node = get_tree().get_first_node_in_group(&"pickup_hud")
	if hud != null and hud.has_method(&"adopt"):
		hud.call(&"adopt", item)


func _switch_off_glow(mesh: MeshInstance3D) -> void:
	if mesh == null:
		return
	for surface: int in mesh.get_surface_override_material_count():
		var source: Material = mesh.get_active_material(surface)
		if source is StandardMaterial3D:
			var dark: StandardMaterial3D = (source as StandardMaterial3D).duplicate()
			dark.emission_enabled = false
			mesh.set_surface_override_material(surface, dark)
