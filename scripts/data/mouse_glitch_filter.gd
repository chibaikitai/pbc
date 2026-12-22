class_name MouseGlitchFilter
extends RefCounted
## Drops the bogus mouse jumps Chrome sometimes reports while the pointer is locked.
##
## In Chrome on Windows a single pointer-locked mouse event now and then says the mouse moved
## 300-900 px (often followed by a jump back the other way) while it barely moved; the view
## snaps as if the mouse had been lifted. Firefox and the editor do not do this. Measured in a
## 2026-12-21 playthrough: 57 such events, while the largest real event in a second was about
## 40 px (median). A real fast flick builds up over several events, so an event is only a glitch
## when it is both large (`MIN_GLITCH_PX`) and many times (`GLITCH_FACTOR`) the recent movement.
## The export's head_include also asks Chrome for raw input (unadjustedMovement), which avoids
## most of them; this filter catches the rest.
##
## Usage: var keep: bool = filter.accept(event.relative)

## Events shorter than this are always kept.
const MIN_GLITCH_PX: float = 200.0
## An event longer than MIN_GLITCH_PX is a glitch when it is this many times the recent average.
const GLITCH_FACTOR: float = 6.0
## The recent average never counts as smaller than this, so slow movement does not make a
## normal quick turn look like a glitch.
const MIN_AVERAGE_PX: float = 12.0
## How fast the recent average follows new events (0..1).
const SMOOTHING: float = 0.3

## Recent average length of kept events, in pixels.
var average: float = 0.0


## True if the movement is real and should turn the view; false for a glitch (dropped).
func accept(relative: Vector2) -> bool:
	var length: float = relative.length()
	if is_glitch(length, average):
		return false
	average = lerpf(average, length, SMOOTHING)
	return true


## The rule on its own: is an event of this length a glitch after this recent average?
static func is_glitch(length: float, recent_average: float) -> bool:
	return length > MIN_GLITCH_PX and length > GLITCH_FACTOR * maxf(recent_average, MIN_AVERAGE_PX)
