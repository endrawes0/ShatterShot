extends RefCounted
class_name RunArchive

# Use Godot's object-free Variant encoding to retain 64-bit seeds and RNG states.
# The checksum covers the payload before decoding, including the version.
const VERSION: int = 1
const HISTORY_LIMIT: int = 30
const MAX_BYTES: int = 2 * 1024 * 1024
var checkpoint: Dictionary = {}
var history: Array[Dictionary] = []
var expert_unlocked: bool = false
var notice: String = ""
var _path: String
var _read_only: bool = false
var _displaced_record: Dictionary = {}

func _init(path: String = "user://runs.dat") -> void:
	_path = path
	for suffix: String in ["", ".tmp", ".bak"]:
		if not FileAccess.file_exists(_path + suffix):
			continue
		var data: Dictionary = _read(_path + suffix)
		if _read_only:
			notice = "Run data needs a newer version. Saving is disabled."
			return
		if data.is_empty():
			notice = "Run data is damaged. No usable backup found."
			continue
		checkpoint = data.checkpoint
		history.assign(data.history)
		expert_unlocked = data.expert_unlocked
		if suffix != "":
			notice = "Recovered run data from backup."
		return

func _read(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 65 or file.get_length() > MAX_BYTES:
		return {}
	# Only ASCII is valid here. Avoid decoding corrupt bytes as UTF-8.
	var checksum: String = file.get_buffer(64).get_string_from_ascii()
	if file.get_8() != 10:
		return {}
	var body: String = file.get_buffer(file.get_length() - 65).get_string_from_ascii()
	if body.length() != file.get_length() - 65 or body.sha256_text() != checksum:
		return {}
	var data: Variant = Marshalls.base64_to_variant(body, false)
	if not data is Dictionary or not data.get("version") is int:
		return {}
	if data.version > VERSION:
		_read_only = true
		return {}
	if data.version != VERSION or not data.get("checkpoint") is Dictionary or not data.get("history") is Array:
		return {}
	if not data.checkpoint.is_empty() and not RunSnapshot.valid(data.checkpoint):
		return {}
	if not data.get("expert_unlocked") is bool or data.history.size() > HISTORY_LIMIT:
		return {}
	for record: Variant in data.history:
		if not record is Dictionary or not record.get("won") is bool or not record.get("date") is String:
			return {}
		for key: String in RunSnapshot.STATS + ["seed", "act", "floor", "gold", "deck_size", "difficulty"]:
			if not record.get(key) is int or record[key] < 0:
				return {}
		if record.seed == 0 or record.act == 0 or record.difficulty > 1:
			return {}
	return data

func save_room(game: GameRun, first_room: bool = false) -> bool:
	checkpoint = RunSnapshot.capture(game)
	return _commit(first_room)

func finish(record: Dictionary) -> bool:
	checkpoint = {}
	expert_unlocked = expert_unlocked or record.won
	history.push_front(record)
	# A late clear can undo a defeat while this scene is alive.
	_displaced_record = history.pop_back() if history.size() > HISTORY_LIMIT else {}
	return _commit(true)

func abandon() -> bool:
	checkpoint = {}
	return _commit(true)

# A bonus ball can still shatter the last brick after lethal damage.
func revive(previous: Dictionary) -> bool:
	if not history.is_empty() and not history.front().won:
		history.pop_front()
		if not _displaced_record.is_empty():
			history.append(_displaced_record)
			_displaced_record = {}
	checkpoint = previous
	return _commit(true)

func _commit(replace_backup: bool = false) -> bool:
	if _read_only:
		return false
	var body: String = Marshalls.variant_to_base64({
		"version": VERSION, "checkpoint": checkpoint, "history": history, "expert_unlocked": expert_unlocked
	}, false)
	if not _write(body, replace_backup):
		notice = "Autosave failed. Check free disk space."
		return false
	notice = ""
	return true

func _write(body: String, replace_backup: bool) -> bool:
	var temp: String = _path + ".tmp"
	var backup: String = _path + ".bak"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_line(body.sha256_text())
	file.store_string(body)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if error != OK or _read(temp).is_empty():
		return false
	# Never rotate a corrupt primary over the last known-good copy.
	if FileAccess.file_exists(_path) and not _read(_path).is_empty():
		if DirAccess.rename_absolute(_path, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp, _path) != OK:
		return false
	# A completed or abandoned run must not be resumable via recovery.
	if replace_backup or not FileAccess.file_exists(backup):
		return DirAccess.copy_absolute(_path, backup) == OK
	return true
