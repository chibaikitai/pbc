class_name BreakerGrid
extends RefCounted
## Rules of the Screen 16 breaker mini-game (#17): "cut the feed". A 4x4 grid of switches
## sits between the power FEED (top left) and the APARTMENT (bottom right). Wires join
## neighbouring switches into several routes. Every switch starts ON (closed); the player
## flips switches OFF until no closed route joins the FEED to the APARTMENT.
##
## - Live pathing: after every flip, power is traced from the FEED through closed switches;
##   wires that are no longer reached go dark.
## - Faulty switches are hidden until flipped: they ARC (spark), keep conducting and are
##   marked burnt, so the player has to cut around them.
## - Each flip (off, back on, or an arc) uses one tick of the budget. If the budget runs out
##   while the apartment still has power, the circuit TRIPS: every switch snaps back ON and
##   the budget refills, but burnt switches stay marked.
##
## Pure data: no UI, input, GameState or player, so the rules are unit tested
## (tests/test_breaker_grid.gd).

enum FlipResult {
	CUT,		# a switch went OFF, the apartment still has power
	RESTORED,	# a switch that was OFF went back ON
	ARCED,		# a faulty switch sparked and stays ON (now marked burnt)
	TRIPPED,	# the budget ran out: every switch reset, the budget refilled
	SOLVED,		# no closed route joins the FEED to the APARTMENT any more
	IGNORED,	# already solved, a burnt switch, or no such switch
}

enum SwitchState { CLOSED, OPEN, BURNT }

const SIZE: int = 4
const CELL_COUNT: int = SIZE * SIZE
## Wire end ids for the two terminals (switches use their cell index 0..15).
const FEED: int = -1
const APARTMENT: int = -2
## Volts at the apartment terminal while it has power (Japanese homes use 100 V).
const SUPPLY_VOLTS: int = 100

## Hand-made layouts. In "rows", "o" is a switch and "x" a faulty switch (shown as a normal
## switch until flipped); "-" and "|" are wires between neighbours. "feed" and "apartment"
## list the cells (row * 4 + column) wired to each terminal. Checked by brute force in the
## tests: the fewest good cuts is 2-4, the budget leaves room for 2-3 extra flips, and
## cutting only the switches next to a terminal never solves it.
const LAYOUTS: Array[Dictionary] = [
	{	# Fewest cuts: 2 (e.g. row 0 col 1 + row 1 col 0). Budget 4.
		"rows": [
			"x-o-o-o",
			"| | | |",
			"o-o-o-o",
			"| |   |",
			"o-o-x-o",
			"| | | |",
			"o o o-x",
		],
		"feed": [0],
		"apartment": [15],
		"budget": 4,
	},
	{	# Fewest cuts: 3 (row 2 col 2 + row 3 col 1 + one on the right). Budget 6.
		"rows": [
			"o-o-o-o",
			"|     |",
			"x-x-o-o",
			"| | | |",
			"o o-o-o",
			"| | | |",
			"o-o-x-o",
		],
		"feed": [0, 4],
		"apartment": [15, 14],
		"budget": 6,
	},
	{	# Fewest cuts: 3 (row 1 col 1 + row 2 col 0 + one on the top row). Budget 5.
		"rows": [
			"o-o-o-o",
			"|     |",
			"x-o-o-x",
			"| | | |",
			"o-o-o-x",
			"| | |  ",
			"o-o-o-o",
		],
		"feed": [0, 4],
		"apartment": [15, 11],
		"budget": 5,
	},
]

var layout_index: int = 0
## Each wire joins two ends: a cell index, FEED or APARTMENT.
var wires: Array[Vector2i] = []
var states: Array[SwitchState] = []
var faulty: Array[bool] = []
var budget: int = 0
var flips_left: int = 0
var solved: bool = false
## How often the circuit tripped in this attempt.
var trips: int = 0
## What the last flip did to its switch (CUT, RESTORED or ARCED), also when the flip then
## tripped the circuit or solved the puzzle.
var last_action: FlipResult = FlipResult.IGNORED
var _live: Array[bool] = []


func _init(index: int = 0) -> void:
	load_layout(index)


static func layout_count() -> int:
	return LAYOUTS.size()


## Picks a layout at random and starts it fresh. Returns the layout index.
func pick_layout(rng: RandomNumberGenerator) -> int:
	load_layout(rng.randi_range(0, LAYOUTS.size() - 1))
	return layout_index


func load_layout(index: int) -> void:
	layout_index = clampi(index, 0, LAYOUTS.size() - 1)
	var layout: Dictionary = LAYOUTS[layout_index]
	wires.clear()
	faulty.clear()
	faulty.resize(CELL_COUNT)
	faulty.fill(false)
	var rows: Array = layout["rows"]
	for row: int in range(SIZE):
		for col: int in range(SIZE):
			var cell: int = row * SIZE + col
			if _char_at(rows, row * 2, col * 2) == "x":
				faulty[cell] = true
			if col < SIZE - 1 and _char_at(rows, row * 2, col * 2 + 1) == "-":
				wires.append(Vector2i(cell, cell + 1))
			if row < SIZE - 1 and _char_at(rows, row * 2 + 1, col * 2) == "|":
				wires.append(Vector2i(cell, cell + SIZE))
	for cell: int in layout["feed"]:
		wires.append(Vector2i(FEED, cell))
	for cell: int in layout["apartment"]:
		wires.append(Vector2i(cell, APARTMENT))
	budget = int(layout["budget"])
	reset()


## Same layout, everything fresh: all switches ON, no burnt marks, full budget.
func reset() -> void:
	states.clear()
	states.resize(CELL_COUNT)
	states.fill(SwitchState.CLOSED)
	flips_left = budget
	solved = false
	trips = 0
	last_action = FlipResult.IGNORED
	_update_power()


## After a trip: every switch snaps back ON and the budget refills, but the burnt
## switches the player found stay marked.
func reset_after_trip() -> void:
	for cell: int in range(CELL_COUNT):
		if states[cell] == SwitchState.OPEN:
			states[cell] = SwitchState.CLOSED
	flips_left = budget
	solved = false
	_update_power()


func flip(cell: int) -> FlipResult:
	if solved or cell < 0 or cell >= CELL_COUNT or states[cell] == SwitchState.BURNT:
		return FlipResult.IGNORED
	flips_left -= 1
	if states[cell] == SwitchState.OPEN:
		states[cell] = SwitchState.CLOSED
		last_action = FlipResult.RESTORED
	elif faulty[cell]:
		states[cell] = SwitchState.BURNT
		last_action = FlipResult.ARCED
	else:
		states[cell] = SwitchState.OPEN
		last_action = FlipResult.CUT
	_update_power()
	if not apartment_has_power():
		solved = true
		return FlipResult.SOLVED
	if flips_left <= 0:
		trips += 1
		reset_after_trip()
		return FlipResult.TRIPPED
	return last_action


func is_solved() -> bool:
	return solved


func state(cell: int) -> SwitchState:
	if cell < 0 or cell >= CELL_COUNT:
		return SwitchState.OPEN
	return states[cell]


func is_burnt(cell: int) -> bool:
	return state(cell) == SwitchState.BURNT


## True while power reaches this switch (it conducts and a closed route leads to the FEED).
func is_live(cell: int) -> bool:
	return cell >= 0 and cell < CELL_COUNT and _live[cell]


## A wire carries power when both of its ends do (a terminal end counts as live on the
## FEED side; the APARTMENT end only through the switch it is wired to).
func is_wire_live(wire_index: int) -> bool:
	if wire_index < 0 or wire_index >= wires.size():
		return false
	var wire: Vector2i = wires[wire_index]
	return _end_live(wire.x) and _end_live(wire.y)


## Indices into `wires` of the wires that carry power, for drawing.
func live_wires() -> Array[int]:
	var result: Array[int] = []
	for i: int in range(wires.size()):
		if is_wire_live(i):
			result.append(i)
	return result


func apartment_has_power() -> bool:
	for wire: Vector2i in wires:
		if wire.y == APARTMENT and is_live(wire.x):
			return true
	return false


## What the meter at the apartment terminal shows.
func meter_volts() -> int:
	return SUPPLY_VOLTS if apartment_has_power() else 0


## Would the apartment still have power with exactly these switches OFF (the rest ON)?
## Faulty switches cannot be cut, so they always conduct. Used by the tests to brute-force
## the layouts; does not change the state.
func powers_apartment_with_cuts(cuts: Array[int]) -> bool:
	var conducts: Array[bool] = []
	conducts.resize(CELL_COUNT)
	conducts.fill(true)
	for cell: int in cuts:
		if cell >= 0 and cell < CELL_COUNT and not faulty[cell]:
			conducts[cell] = false
	var reached: Array[bool] = _trace(conducts)
	for wire: Vector2i in wires:
		if wire.y == APARTMENT and reached[wire.x]:
			return true
	return false


## Preview for the screen: indices into `wires` of the live wires that would go dark if
## the switch at `cell` were flipped OFF now. Uses only what the player can know: a switch
## that is not yet known to be burnt is treated as a normal switch, so hidden faults are
## never revealed. Empty for a switch that is OFF or burnt, or once solved.
func edges_cut_by(cell: int) -> Array[int]:
	var result: Array[int] = []
	if solved or cell < 0 or cell >= CELL_COUNT or states[cell] != SwitchState.CLOSED:
		return result
	var conducts: Array[bool] = []
	for i: int in range(CELL_COUNT):
		conducts.append(states[i] != SwitchState.OPEN and i != cell)
	var reached: Array[bool] = _trace(conducts)
	for i: int in range(wires.size()):
		if is_wire_live(i) and not (_reached_end(reached, wires[i].x) and _reached_end(reached, wires[i].y)):
			result.append(i)
	return result


## Steps from the FEED to each switch through switches that conduct now (breadth-first),
## or -1 where power does not reach. The screen uses it to send the current from the
## FEED towards the APARTMENT.
func power_distances() -> Array[int]:
	var distance: Array[int] = []
	distance.resize(CELL_COUNT)
	distance.fill(-1)
	var queue: Array[int] = []
	for cell: int in feed_cells():
		if states[cell] != SwitchState.OPEN and distance[cell] < 0:
			distance[cell] = 0
			queue.append(cell)
	while not queue.is_empty():
		var cell: int = queue.pop_front()
		for wire: Vector2i in wires:
			var other: int = -100
			if wire.x == cell:
				other = wire.y
			elif wire.y == cell:
				other = wire.x
			if other >= 0 and states[other] != SwitchState.OPEN and distance[other] < 0:
				distance[other] = distance[cell] + 1
				queue.append(other)
	return distance


## Cells wired straight to the FEED terminal.
func feed_cells() -> Array[int]:
	return _terminal_cells(FEED)


## Cells wired straight to the APARTMENT terminal.
func apartment_cells() -> Array[int]:
	return _terminal_cells(APARTMENT)


func _terminal_cells(terminal: int) -> Array[int]:
	var result: Array[int] = []
	for wire: Vector2i in wires:
		if wire.x == terminal:
			result.append(wire.y)
		elif wire.y == terminal:
			result.append(wire.x)
	return result


func _end_live(end: int) -> bool:
	if end == FEED:
		return true
	if end == APARTMENT:
		return true	# the switch on the other end decides
	return is_live(end)


static func _reached_end(reached: Array[bool], end: int) -> bool:
	if end == FEED or end == APARTMENT:
		return true
	return reached[end]


func _update_power() -> void:
	var conducts: Array[bool] = []
	for cell: int in range(CELL_COUNT):
		conducts.append(states[cell] != SwitchState.OPEN)
	_live = _trace(conducts)


## Breadth-first search from the FEED through switches that conduct.
func _trace(conducts: Array[bool]) -> Array[bool]:
	var reached: Array[bool] = []
	reached.resize(CELL_COUNT)
	reached.fill(false)
	var queue: Array[int] = []
	for cell: int in feed_cells():
		if conducts[cell] and not reached[cell]:
			reached[cell] = true
			queue.append(cell)
	while not queue.is_empty():
		var cell: int = queue.pop_front()
		for wire: Vector2i in wires:
			var other: int = -100
			if wire.x == cell:
				other = wire.y
			elif wire.y == cell:
				other = wire.x
			if other >= 0 and conducts[other] and not reached[other]:
				reached[other] = true
				queue.append(other)
	return reached


static func _char_at(rows: Array, row: int, col: int) -> String:
	if row >= rows.size():
		return " "
	var line: String = rows[row]
	return line[col] if col < line.length() else " "
