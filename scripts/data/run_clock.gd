class_name RunClock
extends RefCounted
## How long the current run has taken (Screen 20 shows it, #187).
## Pure data, not stored in GameState: ScreenFlow owns one, starts it when a run starts (Game
## Start on the title, or the new run after Play Again, which reloads the scene) and stops it
## when the final result opens. It counts only time it is advanced, so paused frames (a paused
## SceneTree does not call _process) are left out. Time slips are part of the run and count.

var _seconds: float = 0.0
var _running: bool = false


## Starts a new run from zero.
func start() -> void:
	_seconds = 0.0
	_running = true


## Stops counting; elapsed_seconds() keeps the final time.
func stop() -> void:
	_running = false


func is_running() -> bool:
	return _running


## Adds `delta` seconds while the clock runs. Negative values are ignored.
func advance(delta: float) -> void:
	if _running and delta > 0.0:
		_seconds += delta


func elapsed_seconds() -> float:
	return _seconds
