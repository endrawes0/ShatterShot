extends RefCounted

# The map randomizes routes. Combat floors count fights across the whole run.
# Each act has one boss, regardless of how many optional fights were skipped.
const DIRECTORY: String = "res://data/campaign"
const FIELDS: Array[String] = ["pattern_id", "rows", "cols", "behavior", "descend", "roll_speed", "cells"]

const RULES: Dictionary = {
	"plain": "Static", "fuse": "Fuse", "conduit": "Conduit", "drift": "Crosswind",
	"reserves": "Reserves", "boss_act1": "Warden", "boss_act2": "Leviathan", "boss_act3": "Crown"
}
const SIDES: Array[String] = ["left", "top", "right", "bottom"]
const BADGES: Array[String] = ["", "Fuse", "Relay", "1", "2", "3"]

static func directory() -> String:
	if OS.has_feature("editor"):
		return DIRECTORY
	var folder: String = OS.get_executable_path().get_base_dir()
	var link: String = folder.path_join("campaign-root.txt")
	if FileAccess.file_exists(link):
		return FileAccess.get_file_as_string(link).strip_edges().path_join("data/campaign")
	return folder.path_join("data/campaign")

static func key(board: EncounterConfig) -> String:
	var suffix: String = "boss" if board.is_boss else "%s_%02d" % [board.encounter_kind, board.level_floor]
	return "act_%d_%s.cfg" % [board.act, suffix]

static func read(board: EncounterConfig, folder: String) -> Error:
	var path: String = folder.path_join(key(board))
	if not FileAccess.file_exists(path):
		if OS.has_feature("editor"):
			return ERR_FILE_NOT_FOUND
		path = DIRECTORY.path_join(key(board))
		if not FileAccess.file_exists(path):
			return ERR_FILE_NOT_FOUND
	var file: ConfigFile = ConfigFile.new()
	var error: Error = file.load(path)
	if error != OK:
		return error
	# Validate in isolation before changing the generated fallback or its shared cells.
	var candidate: EncounterConfig = EncounterConfig.new()
	for field: String in FIELDS:
		if not file.has_section_key("board", field):
			return ERR_FILE_CORRUPT
		var value: Variant = file.get_value("board", field)
		if typeof(value) != typeof(candidate.get(field)):
			return ERR_FILE_CORRUPT
		if field == "cells":
			for cell: Variant in value:
				if not cell is Vector2i or not value[cell] is Dictionary:
					return ERR_FILE_CORRUPT
			candidate.cells.assign(value)
		else:
			candidate.set(field, value)
	if not candidate.roll_speed:
		if not file.has_section_key("board", "speed_boost") or not file.get_value("board", "speed_boost") is bool:
			return ERR_FILE_CORRUPT
		candidate.speed_boost = file.get_value("board", "speed_boost")
	if validate(candidate) != "":
		return ERR_FILE_CORRUPT
	apply_layout(board, candidate)
	return OK

# Transfer the editable settings while retaining the destination encounter and roll policy.
static func apply_layout(board: EncounterConfig, source: EncounterConfig) -> void:
	for field: String in FIELDS:
		board.set(field, source.get(field))
	if not board.roll_speed:
		board.speed_boost = source.speed_boost

static func write(board: EncounterConfig, folder: String) -> Error:
	var error: Error = DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	var file: ConfigFile = ConfigFile.new()
	for field: String in FIELDS:
		file.set_value("board", field, board.get(field))
	if not board.roll_speed:
		file.set_value("board", "speed_boost", board.speed_boost)
	var path: String = folder.path_join(key(board))
	error = file.save(path + ".tmp")
	if error == OK:
		error = DirAccess.rename_absolute(path + ".tmp", path)
	return error

static func validate(config: EncounterConfig) -> String:
	if config.behavior not in RULES:
		return "Unknown board rule."
	if config.rows < 1 or config.rows > 10 or config.cols < 1 or config.cols > 12:
		return "Invalid board dimensions."
	if config.cells.is_empty():
		return "Place at least one block."
	var guards: Dictionary = {}
	var cores: Array[int] = []
	var counts: Dictionary = {}
	for cell: Vector2i in config.cells:
		var block: Dictionary = config.cells[cell]
		if cell.x < 0 or cell.y < 0 or cell.x >= config.rows or cell.y >= config.cols:
			return "Block outside the board."
		if not _valid_block(block):
			return "Invalid block at row %d, column %d." % [cell.x + 1, cell.y + 1]
		var sides: Array = block.get("shielded_sides", [])
		if sides.size() >= 4 and SIDES.all(func(side: String) -> bool: return side in sides):
			return "Leave at least one side exposed at row %d, column %d." % [cell.x + 1, cell.y + 1]
		var group: int = block.get("core_cluster_id", -1)
		var badge: String = block.get("badge", "")
		counts[badge] = counts.get(badge, 0) + 1
		if block.get("is_armor_core", false):
			cores.append(group)
		elif group >= 0:
			guards[group] = true
		if not badge.is_empty() and config.behavior in ["drift", "boss_act2", "boss_act3"]:
			return "Moving rows and Crown phases need the badge slot. Clear block specials."
		if config.behavior == "boss_act2" and group not in [0, 1]:
			return "Assign every Leviathan block to wing 0 or 1."
		if config.behavior == "boss_act3" and group != 0:
			return "Crown blocks must share group 0."
	for group: int in cores:
		if not guards.has(group):
			return "Each locked core needs a non-core guard in its group."
	if config.behavior == "boss_act3" and cores.size() != 2:
		return "Crown needs two locked cores in group 0."
	for pair: String in ["1", "2", "3"]:
		if counts.get(pair, 0) not in [0, 2]:
			return "Link %s needs exactly two blocks." % pair
	if counts.get("Relay", 0) > 1:
		return "Use only one reinforcement relay."
	if counts.has("Relay") and (config.rows < 2 or config.cols < 2 or config.cells.has(Vector2i(1, 1))):
		return "Leave row 2, column 2 empty for the reinforcement."
	return ""

static func _valid_block(block: Dictionary) -> bool:
	if not block.get("hp") is int or block.hp < 1 or block.hp > 999:
		return false
	for field: String in ["is_armor_core", "core_locked", "roll_variants", "regen_on_drop", "is_cursed"]:
		if not block.get(field, false) is bool:
			return false
	if block.get("core_locked", false) != block.get("is_armor_core", false):
		return false
	var group: Variant = block.get("core_cluster_id", -1)
	var regen: Variant = block.get("regen_amount", 1)
	if not group is int or group < -1 or group > 99 or not regen is int or regen < 0 or regen > 99:
		return false
	if block.get("badge", "") not in BADGES or not block.get("shielded_sides", []) is Array:
		return false
	for side: Variant in block.get("shielded_sides", []):
		if side not in SIDES:
			return false
	return true
