extends Node
## Manual test scene (F6): emits every EventBus signal once and prints what arrives.

var _received := 0


func _ready() -> void:
	EventBus.phase_changed.connect(func(previous: EventBus.Phase, current: EventBus.Phase) -> void:
		_report("phase_changed", [EventBus.Phase.keys()[previous], EventBus.Phase.keys()[current]]))
	EventBus.gold_changed.connect(func(previous: int, current: int) -> void:
		_report("gold_changed", [previous, current]))
	EventBus.units_merged.connect(func(troop_id: String, new_star: int, result_unit: Node) -> void:
		_report("units_merged", [troop_id, new_star, result_unit.name]))
	EventBus.tile_selected.connect(func(tile: Vector2i) -> void:
		_report("tile_selected", [tile]))
	EventBus.tile_deselected.connect(func() -> void:
		_report("tile_deselected", []))
	EventBus.combat_started.connect(func(stage_id: String) -> void:
		_report("combat_started", [stage_id]))
	EventBus.turn_started.connect(func(unit: Node, turn_number: int) -> void:
		_report("turn_started", [unit.name, turn_number]))
	EventBus.turn_ended.connect(func(unit: Node, turn_number: int) -> void:
		_report("turn_ended", [unit.name, turn_number]))
	EventBus.combat_ended.connect(func(player_won: bool) -> void:
		_report("combat_ended", [player_won]))

	EventBus.phase_changed.emit(EventBus.Phase.SHOP, EventBus.Phase.COMBAT)
	EventBus.gold_changed.emit(10, 7)
	EventBus.units_merged.emit("pawn", 2, self)
	EventBus.tile_selected.emit(Vector2i(3, 1))
	EventBus.tile_deselected.emit()
	EventBus.combat_started.emit("stage_01_regular")
	EventBus.turn_started.emit(self, 1)
	EventBus.turn_ended.emit(self, 1)
	EventBus.combat_ended.emit(true)

	print("EventBus check: %d of 9 signals received." % _received)


func _report(signal_name: String, args: Array) -> void:
	_received += 1
	print("  %s %s" % [signal_name, str(args)])
