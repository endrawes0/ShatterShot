extends RefCounted

const RULES: Dictionary = {
	"plain": "Static", "fuse": "Fuse", "conduit": "Conduit", "drift": "Crosswind",
	"reserves": "Reserves", "boss_act1": "Warden", "boss_act2": "Leviathan", "boss_act3": "Crown"
}
const SIDES: Array[String] = ["left", "top", "right", "bottom"]
const BADGES: Array[String] = ["", "Fuse", "Relay", "1", "2", "3"]


static func open_campaign(manager: EncounterManager, act: int, level_floor: int, kind: String, pattern: String = "") -> EncounterConfig:
	var act_config: ActConfig = load("res://data/act_configs/act_%d.tres" % act)
	var config: EncounterConfig = manager.campaign_board(level_floor, kind, act_config, pattern != "")
	if not config.cells.is_empty():
		return config
	if pattern != "":
		config.pattern_id = pattern
	config.roll_speed = not config.is_boss
	config.descend = config.is_boss
	# Show structural attributes only. The campaign rolls random traits on spawn.
	config.cells = manager.roll_cells(config, false)
	for block: Dictionary in config.cells.values():
		block.roll_variants = true
	set_rule(config, config.board_rule())
	return config

static func set_rule(config: EncounterConfig, rule: String) -> void:
	config.behavior = rule
	var badges: Dictionary = EncounterConfig.badges(rule, config.cells.size())
	var index: int = 0
	for cell: Vector2i in config.cells:
		var block: Dictionary = config.cells[cell]
		block.badge = badges.get(index, "")
		if rule in ["boss_act1", "boss_act2"]:
			block.shielded_sides = []
		if rule == "boss_act2":
			block.core_cluster_id = 0 if cell.y < config.cols / 2 else 1
		if rule == "boss_act3":
			block.core_cluster_id = 0
		index += 1

static func validate(config: EncounterConfig) -> String:
	if config.cells.is_empty():
		return "Place at least one block."
	var guards: Dictionary = {}
	var cores: Array[int] = []
	var counts: Dictionary = {}
	for cell: Vector2i in config.cells:
		var block: Dictionary = config.cells[cell]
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
