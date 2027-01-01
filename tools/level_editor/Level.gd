extends RefCounted

static func open_campaign(manager: EncounterManager, act: int, level_floor: int, kind: String, pattern: String = "") -> EncounterConfig:
	var act_config: ActConfig = load("res://data/act_configs/act_%d.tres" % act)
	var config: EncounterConfig = manager.campaign_board(level_floor, kind, act_config, pattern != "")
	if not config.cells.is_empty():
		return config
	if pattern != "" and (not config.is_boss or pattern.begins_with("boss_act")):
		config.pattern_id = pattern
	config.roll_speed = not config.is_boss
	config.descend = config.is_boss
	# Show structural attributes only. The campaign rolls random traits on spawn.
	config.cells = manager.roll_cells(config, false, pattern)
	for block: Dictionary in config.cells.values():
		block.roll_variants = true
	set_rule(config, config.board_rule())
	# A different shape still uses the act boss's cores, groups and board rule.
	if pattern != "":
		config.pattern_id = pattern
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
