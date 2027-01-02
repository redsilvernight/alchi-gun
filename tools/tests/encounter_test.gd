extends Node

# Usage : bash tools/tests/encounter_test.sh

const TABLE: String = "res://resources/spawn_tables/enemies_normal.tres"
const DRAWS: int = 2000

var _failures: int = 0

func _ready() -> void:
	seed(11)
	var table: SpawnTable = load(TABLE) as SpawnTable
	_check_data(table)
	for floor_level in range(1, 11):
		_check_floor(table, floor_level)
	_check_unlock(table)
	print("OK : compositions verifiees" if _failures == 0 else "ECHEC : %d" % _failures)
	get_tree().quit(mini(_failures, 1))

func _check_data(table: SpawnTable) -> void:
	var paths: Array = table.entries.map(func(entry: SpawnTableEntry) -> String: return entry.item_path)
	_check(table.encounters.size() >= 3, "compositions declarees")
	_check(table.encounter_chance > 0.0 and table.encounter_chance < 1.0, "le tirage aleatoire reste majoritairement possible")
	for encounter in table.encounters:
		_check(encounter.size() <= table.max_count, "composition sous le plafond : %s" % str(encounter))
		for path in encounter:
			_check(path in paths, "membre present dans la table : " + path)

func _check_floor(table: SpawnTable, floor_level: int) -> void:
	var allowed: Array = table.available_entries(floor_level).map(func(entry: SpawnTableEntry) -> String: return entry.item_path)
	var expected: Array = []
	for encounter in table.encounters:
		if Array(encounter).all(func(path: String) -> bool: return path in allowed):
			expected.append(Array(encounter))
	var seen: Dictionary = {}
	var random_draws: int = 0
	for i in DRAWS:
		var drawn: Array[String] = table.pick_room(floor_level)
		for path in drawn:
			if not path in allowed:
				_check(false, "etage %d : %s hors gating" % [floor_level, path])
				return
		if Array(drawn) in expected:
			seen[str(drawn)] = true
		else:
			random_draws += 1
	_check(seen.size() == expected.size(), "etage %d : %d/%d compositions tirees" % [floor_level, seen.size(), expected.size()])
	_check(random_draws > DRAWS / 2, "etage %d : tirage aleatoire toujours present (%d)" % [floor_level, random_draws])

func _check_unlock(source: SpawnTable) -> void:
	var locked: SpawnTableEntry = SpawnTableEntry.new()
	locked.item_path = "res://test/locked.tscn"
	locked.requires_unlock = true
	var table: SpawnTable = SpawnTable.new()
	table.entries.assign([source.entries[0], locked])
	table.encounters.assign([PackedStringArray([locked.item_path, locked.item_path])])
	table.encounter_chance = 1.0
	for i in 50:
		if locked.item_path in table.pick_room(10):
			_check(false, "composition non debloquee tiree")
			return

func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("ECHEC : " + label)
