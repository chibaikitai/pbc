class_name OverlayScreen
extends Control
## Base class for the Profile / Bag / Guide overlays.
## ExplorationUI only relies on this interface: open(), close(), is_open() and the closed signal.

signal closed


func open() -> void:
	_on_opening()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Override to refresh content right before the overlay is shown.
func _on_opening() -> void:
	pass
