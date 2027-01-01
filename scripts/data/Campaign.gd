extends RefCounted

# The map randomizes routes. Combat floors count fights across the whole run.
# Each act has one boss, regardless of how many optional fights were skipped.
const DIRECTORY: String = "res://data/campaign"
const FIELDS: Array[String] = ["pattern_id", "rows", "cols", "behavior", "descend", "roll_speed", "cells"]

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
	for field: String in FIELDS:
		if not file.has_section_key("board", field):
			return ERR_FILE_CORRUPT
	var cells: Variant = file.get_value("board", "cells")
	if not cells is Dictionary or cells.is_empty() or cells.size() > 120:
		return ERR_FILE_CORRUPT
	for cell: Variant in cells:
		if not cell is Vector2i or not cells[cell] is Dictionary or not cells[cell].get("hp") is int:
			return ERR_FILE_CORRUPT
	for field: String in FIELDS:
		if field != "cells" and typeof(file.get_value("board", field)) != typeof(board.get(field)):
			return ERR_FILE_CORRUPT
	var rows: int = file.get_value("board", "rows")
	var cols: int = file.get_value("board", "cols")
	if rows < 1 or rows > 10 or cols < 1 or cols > 12:
		return ERR_FILE_CORRUPT
	for cell: Vector2i in cells:
		if cell.x < 0 or cell.y < 0 or cell.x >= rows or cell.y >= cols or cells[cell].hp < 1:
			return ERR_FILE_CORRUPT
	# The generated template is shallow-duplicated and shares its empty dictionary.
	board.cells = {}
	board.cells.assign(cells)
	for field: String in FIELDS:
		if field != "cells":
			board.set(field, file.get_value("board", field))
	if not board.roll_speed:
		board.speed_boost = file.get_value("board", "speed_boost", false)
	return OK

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
