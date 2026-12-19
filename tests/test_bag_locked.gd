extends "res://tests/unit_test_base.gd"
## The bag can be packed only in PREP. After the quake (Mission 2) it opens read-only: no
## FINISH PREPARATION, no selecting, clicking or dragging.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func test_only_prep_lets_the_player_pack() -> void:
	check(not BagPackingExperiment.is_locked_in_phase(GameStateScript.Phase.PREP), "PREP: open")
	check(BagPackingExperiment.is_locked_in_phase(GameStateScript.Phase.QUAKE), "QUAKE: locked")
	check(BagPackingExperiment.is_locked_in_phase(GameStateScript.Phase.MITIGATION), "MITIGATION: locked")
	check(BagPackingExperiment.is_locked_in_phase(GameStateScript.Phase.EVACUATION), "EVACUATION: locked")


func test_locked_grid_and_tile_refuse_drags() -> void:
	var grid: BagPackingExperiment.BackpackGrid = BagPackingExperiment.BackpackGrid.new()
	grid.bag = BagGrid.new()
	grid.size = Vector2(280, 448)
	grid.bag.place(ItemCatalog.all_items()[0], Vector2i(0, 0), false)
	grid.locked = true
	check_eq(grid._get_drag_data(Vector2(10, 10)), null, "locked grid: no drag")
	check(not grid._can_drop_data(Vector2(10, 10), "water_2l"), "locked grid: no drop")
	grid.free()
	var tile: BagPackingExperiment.InventoryTile = BagPackingExperiment.InventoryTile.new()
	tile.item_id = "water_2l"
	tile.locked = true
	check_eq(tile._get_drag_data(Vector2.ZERO), null, "locked tile: no drag")
	tile.free()
