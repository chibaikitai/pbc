extends Node

# Enum that defines the current phase of the mission
enum Phase {
	PREP,		# pre-earhquake exploration
	QUAKE,		# camera shake, cover under table, etc (earthquake)
	MITIGATION,	# pack emergency kit, turn off gas, breaker, something else?
	EVACUATION	# run out the exit door, go outside, maybe to the evacuation site
}
signal bag_packing_requested
signal evacuation_completed
signal phase_changed(new_phase: Phase)
signal state_changed

var bag_packed: bool = false
var breaker_shut_off: bool = false
var current_phase: Phase = Phase.PREP
var gas_shut_off: bool = false
var packed_items: Array[String] = []
var took_cover_in_quake: bool = false


func reset_run() -> void:
	current_phase = Phase.PREP
	bag_packed = false
	gas_shut_off = false
	breaker_shut_off = false
	took_cover_in_quake = false
	packed_items.clear()
	phase_changed.emit(current_phase)
	state_changed.emit()

func set_phase(new_phase: Phase) -> void:
	if current_phase == new_phase:
		return
	current_phase = new_phase
	phase_changed.emit(current_phase)
	state_changed.emit()

func request_bag_packing() -> void:
	bag_packing_requested.emit()

func set_gas_shut_off(value: bool) -> void:
	gas_shut_off = value
	state_changed.emit()


func set_breaker_shut_off(value: bool) -> void:
	breaker_shut_off = value
	state_changed.emit()


func set_took_cover_in_quake(value: bool) -> void:
	if took_cover_in_quake == value:
		return
	took_cover_in_quake = value
	state_changed.emit()


func complete_bag_packing(items: Array[String]) -> void:
	packed_items = items
	bag_packed = true
	state_changed.emit()
	# TODO: add pickup logic for the bag when finished


func complete_evacuation() -> void:
	evacuation_completed.emit()
	state_changed.emit()
