class_name LoadingScreen
extends CanvasLayer
## The loading screen shown after Game Start while the 3D world is drawn for the first time
## (WebGL compiles every shader on its first draw, which freezes the browser for a while).
## It is opaque, never reads GameState and has no buttons: ScreenFlow opens it, feeds it the
## progress of the warm-up (WorldWarmup) and closes it. While open it consumes every key so no
## game key acts behind it.

@onready var label_chip: Label = %LabelChip
@onready var title_label: Label = %TitleLabel
@onready var tip_label: Label = %TipLabel
@onready var bar: ProgressBar = %Bar
@onready var progress_label: Label = %ProgressLabel


func _ready() -> void:
	visible = false
	label_chip.text = GameText.get_text("screen.loading.label")
	title_label.text = GameText.get_text("screen.loading.title")
	tip_label.text = GameText.get_text("screen.loading.tip")
	set_progress(0.0)


func open() -> void:
	set_progress(0.0)
	visible = true


func close() -> void:
	visible = false


## fraction is 0..1.
func set_progress(fraction: float) -> void:
	var f: float = clampf(fraction, 0.0, 1.0)
	bar.value = f
	progress_label.text = GameText.format("screen.loading.progress", [int(round(f * 100.0))])


func _input(event: InputEvent) -> void:
	if visible and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
