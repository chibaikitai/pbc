extends Area3D
## Marks the low area under and just in front of a desk where a crouching player ducks by toggling `in_duck_zone`
## on bodies that enter or leave it.


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if "in_duck_zone" in body:
		body.in_duck_zone = true


func _on_body_exited(body: Node3D) -> void:
	if "in_duck_zone" in body:
		body.in_duck_zone = false
