class_name AutolockButton
extends Interactable

@export var autolock_door: Node3D
@export var lcd_label: Label3D
@export_enum("intercom", "exit") var mode: String = "intercom"


func get_prompt() -> String:
	if is_instance_valid(autolock_door) and autolock_door.get("is_open"):
		return "[Autolock] Door Open"
	if mode == "exit":
		return "[E] Open Autolock Door (Exit)"
	return "[E] Unlock Autolock (Room 601 Key)"


func interact(interactor: Node) -> void:
	if is_instance_valid(autolock_door):
		if mode == "exit":
			if autolock_door.has_method("open_for_exit"):
				autolock_door.open_for_exit()
		else:
			if autolock_door.has_method("unlock_and_open"):
				autolock_door.unlock_and_open()
			if is_instance_valid(lcd_label):
				lcd_label.text = "601 OK\nUNLOCKED"
				lcd_label.modulate = Color(0.45, 1.0, 0.55, 1.0)
				get_tree().create_timer(4.5).timeout.connect(_reset_lcd)
	super.interact(interactor)


func _reset_lcd() -> void:
	if is_instance_valid(lcd_label):
		lcd_label.text = "AUTOLOCK\nKEY / PIN"
		lcd_label.modulate = Color(0.65, 0.88, 1.0, 1.0)
