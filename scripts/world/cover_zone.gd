extends Area3D
## Marks a safe area under sturdy furniture (such as a desk) by toggling `in_cover_zone`
## on bodies that enter or leave it.


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if "in_cover_zone" in body:
		body.in_cover_zone = true


func _on_body_exited(body: Node3D) -> void:
	if "in_cover_zone" in body:
		body.in_cover_zone = false
