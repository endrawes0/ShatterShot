extends Node
class_name EncounterManager

const ENCOUNTER_CONFIG_SCRIPT := preload("res://scripts/data/EncounterConfig.gd")
const VARIANT_POLICY_SCRIPT := preload("res://scripts/data/VariantPolicy.gd")

const Campaign = preload("res://scripts/data/Campaign.gd")
var campaign_directory: String = Campaign.directory()

signal encounter_started(config: EncounterConfig)

var board: EncounterBoard
var _resolving_deaths: int = 0
var _threat: int = 0
var _shards: BrickShards
var bricks_root: Node2D
var brick_scene: PackedScene
var brick_size: Vector2
var brick_gap: Vector2
var top_margin: float
var row_palette: Array[Color] = []
var bricks: Array[Node] = []
var core_clusters: Dictionary = {}

var pattern_registry: PatternRegistry = PatternRegistry.new()
var config_library: Array[EncounterConfig] = []
var normal_variant_policy: VariantPolicy
var elite_variant_policy: VariantPolicy
var boss_variant_policy: VariantPolicy
var bonus_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func set_rng(rng_instance: RandomNumberGenerator) -> void:
	if rng_instance != null:
		rng = rng_instance
	else:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	bonus_rng.seed = rng.seed ^ 0x426F6E7573

func _init() -> void:
	normal_variant_policy = VariantPolicy.new()
	elite_variant_policy = VariantPolicy.new()
	elite_variant_policy.shield_chance = 0.2
	elite_variant_policy.regen_chance = 0.18
	elite_variant_policy.curse_chance = 0.12
	boss_variant_policy = VariantPolicy.new()
	boss_variant_policy.shield_chance = 0.4
	boss_variant_policy.regen_chance = 0.35
	boss_variant_policy.curse_chance = 0.25

func load_configs_from_dir(path: String) -> void:
	config_library.clear()
	# ResourceLoader exposes the original names of remapped files in PCKs.
	var files: PackedStringArray = ResourceLoader.list_directory(path)
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".tres"):
			var resource_path := path.path_join(file_name)
			var resource := ResourceLoader.load(resource_path)
			if resource is EncounterConfig:
				config_library.append(resource)

func setup(root: Node2D, scene: PackedScene, size: Vector2, gap: Vector2, margin: float, palette: Array[Color]) -> void:
	bricks_root = root
	brick_scene = scene
	brick_size = size
	brick_gap = gap
	top_margin = margin
	row_palette = palette

func build_config_from_floor(floor_index: int, is_elite: bool, is_boss: bool) -> EncounterConfig:
	var kind := "combat"
	if is_boss:
		kind = "boss"
	elif is_elite:
		kind = "elite"
	var base_config := _select_config(floor_index, kind)
	if base_config == null:
		return _build_fallback_config(floor_index, is_elite, is_boss)
	return _materialize_config(base_config, floor_index, is_elite, is_boss)

func campaign_board(floor_index: int, kind: String, act_config: ActConfig, original: bool = false) -> EncounterConfig:
	var elite: bool = kind == "elite"
	var boss: bool = kind == "boss"
	var config: EncounterConfig = build_config_from_floor(floor_index, elite, boss)
	apply_act(config, elite, boss, act_config)
	config.act = act_config.act_index
	config.level_floor = floor_index
	if not original:
		var error: Error = Campaign.read(config, campaign_directory)
		if error != OK and error != ERR_FILE_NOT_FOUND:
			push_warning("Invalid campaign level %s. Using generated board." % Campaign.key(config))
	return config

func start_encounter(config: EncounterConfig, on_brick_destroyed: Callable, on_brick_damaged: Callable) -> void:
	clear_bricks()
	_shards = BrickShards.new()
	_build_bricks(config, on_brick_destroyed, on_brick_damaged)
	board = EncounterBoard.new()
	bricks_root.add_child(board)
	board.setup(config, bricks, brick_size + brick_gap, top_margin)
	board.reinforcement_requested.connect(_add_guard.bind(config, on_brick_destroyed, on_brick_damaged))
	bricks_root.add_child(_shards)
	encounter_started.emit(config)

func _add_guard(cell: Vector2i, config: EncounterConfig, destroyed: Callable, damaged: Callable) -> void:
	_spawn_brick(cell.x, cell.y, config.rows, config.cols, EncounterBoard.REINFORCEMENT_HP, Color("84ffcb"), {}, destroyed, damaged)

func set_in_flight(active: bool) -> void:
	if board != null:
		board.set_in_flight(active)

func get_bricks() -> Array[Node]:
	return bricks.duplicate()

func calculate_threat(multiplier: float = 1.0) -> int:
	return roundi(float(_threat) * maxf(0.0, multiplier))

func threat_after_drop(multiplier: float) -> int:
	var total: int = _threat + (board.pending_guard_hp() if board != null else 0)
	for brick: Node in bricks:
		if brick.regen_on_drop and brick.hp > 0:
			total += brick.regen_amount
	return roundi(float(total) * maxf(0.0, multiplier))

func _on_threat_changed(delta: int) -> void:
	_threat += delta

func check_victory() -> bool:
	# Let the outermost destruction callback finish curse resolution before rewards.
	return bricks.is_empty() and _resolving_deaths == 0

func regen_bricks_on_drop() -> void:
	for brick: Node in bricks:
		brick.on_ball_drop()
	if board != null:
		board.on_drop()

func _build_bricks(config: EncounterConfig, on_brick_destroyed: Callable, on_brick_damaged: Callable) -> void:
	if bricks_root == null:
		return
	var cells: Dictionary = config.cells if not config.cells.is_empty() else roll_cells(config)
	for cell: Vector2i in cells:
		var data: Dictionary = cells[cell]
		if data.get("roll_variants", false):
			data = data.duplicate()
			data.merge(config.variant_policy.roll_variants(rng), true)
		var color: Color = Color(0.85, 0.2, 0.2) if data.get("is_armor_core", false) else _row_color(cell.x)
		_spawn_brick(cell.x, cell.y, config.rows, config.cols, data.hp, color, data, on_brick_destroyed, on_brick_damaged)

func roll_cells(config: EncounterConfig, random_traits: bool = true, shape: String = "") -> Dictionary[Vector2i, Dictionary]:
	var result: Dictionary[Vector2i, Dictionary] = {}
	var policy: VariantPolicy = config.variant_policy if config.variant_policy != null else normal_variant_policy
	if shape.is_empty():
		shape = config.pattern_id
	for cell: Vector2i in _get_layout_cells(config.rows, config.cols, shape, config.pattern_id):
		var data: Dictionary = _apply_cell_variants(cell.x, cell.y, config, policy.roll_variants(rng) if random_traits else {})
		data.hp = config.base_hp + int(cell.x / 2.0)
		result[cell] = data
	return result

func _get_layout_cells(rows: int, cols: int, shape: String, pattern_id: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in range(rows):
		for col in range(cols):
			if not pattern_registry.allows(row, col, rows, cols, shape):
				continue
			cells.append(Vector2i(row, col))
	if pattern_id.begins_with("boss_act"):
		for core_cell in _boss_core_cells(pattern_id, rows, cols):
			if core_cell.x < 0 or core_cell.y < 0 or core_cell.x >= rows or core_cell.y >= cols:
				continue
			if not cells.has(core_cell):
				cells.append(core_cell)
	return cells

func _spawn_brick(row: int, col: int, _rows: int, cols: int, hp_value: int, color: Color, data: Dictionary, on_brick_destroyed: Callable, on_brick_damaged: Callable) -> void:
	if bricks_root == null or brick_scene == null:
		return
	var brick: Node = brick_scene.instantiate()
	var total_width: float = cols * brick_size.x + (cols - 1) * brick_gap.x
	var layout_size: Vector2 = App.get_layout_size()
	var start_x: float = (layout_size.x - total_width) * 0.5
	var start_y: float = top_margin
	var x: float = start_x + col * (brick_size.x + brick_gap.x) + brick_size.x * 0.5
	var y: float = start_y + row * (brick_size.y + brick_gap.y) + brick_size.y * 0.5
	if brick is Node2D:
		brick.position = Vector2(x, y)
	brick.shards = _shards
	brick.bonus_rng = bonus_rng
	brick.add_to_group("bricks")
	bricks_root.add_child(brick)
	_register_brick(brick)
	var cluster_id: int = int(data.get("core_cluster_id", -1))
	if cluster_id >= 0:
		_register_cluster_brick(brick, cluster_id, bool(data.get("is_armor_core", false)))
	if on_brick_destroyed.is_valid():
		brick.destroyed.connect(on_brick_destroyed)
	if on_brick_damaged.is_valid():
		brick.damaged.connect(on_brick_damaged)
	brick.setup(hp_value, color, data)

func _row_color(row: int) -> Color:
	if row_palette.is_empty():
		return Color(1, 1, 1)
	return row_palette[row % row_palette.size()]

func clear_bricks() -> void:
	if bricks_root == null:
		return
	for brick: Node in bricks:
		brick.threat_changed.disconnect(_on_threat_changed)
	if board != null:
		board.set_in_flight(false)
		board = null
	_threat = 0
	bricks.clear()
	core_clusters.clear()
	for child in bricks_root.get_children():
		child.queue_free()

func _register_brick(brick: Node) -> void:
	bricks.append(brick)
	_threat += brick.hp
	brick.threat_changed.connect(_on_threat_changed)
	brick.destroyed.connect(_on_brick_removed)
	brick.core_blocked_hit.connect(_on_core_blocked_hit)

func _on_brick_removed(brick: Node) -> void:
	bricks.erase(brick)
	brick.threat_changed.disconnect(_on_threat_changed)
	if brick.core_cluster_id >= 0:
		_unregister_cluster_brick(brick, brick.core_cluster_id)
	if board != null:
		_resolving_deaths += 1
		board.on_removed(brick)
		_resolving_deaths -= 1

func _pick_pattern(floor_index: int, is_elite: bool, is_boss: bool) -> String:
	if is_boss:
		return "boss_act1"
	if is_elite:
		var elite_patterns: Array[String] = ["elite_ring_pylons", "elite_split_fortress", "elite_pinwheel", "elite_donut"]
		return elite_patterns[floor_index % elite_patterns.size()]
	var patterns: Array[String] = [
		"grid",
		"stagger",
		"pyramid",
		"zigzag",
		"ring",
		"split_lanes",
		"core",
		"criss_cross",
		"hollow_diamond",
		"checker_gate"
	]
	return patterns[floor_index % patterns.size()]

func _roll_speed_boost(floor_index: int, is_boss: bool) -> bool:
	if is_boss:
		return true
	var difficulty: int = max(1, floor_index)
	return rng.randf() < (0.15 + 0.05 * difficulty)

func _variant_policy_for_floor(floor_index: int, is_elite: bool, is_boss: bool) -> VariantPolicy:
	if is_boss:
		return boss_variant_policy.duplicate() as VariantPolicy
	if floor_index >= 3 or is_elite:
		return elite_variant_policy.duplicate() as VariantPolicy
	return normal_variant_policy.duplicate() as VariantPolicy

func _build_fallback_config(floor_index: int, is_elite: bool, is_boss: bool) -> EncounterConfig:
	var config := EncounterConfig.new()
	config.is_boss = is_boss
	config.encounter_kind = "boss" if is_boss else ("elite" if is_elite else "combat")
	config.pattern_id = _pick_pattern(floor_index, is_elite, is_boss)
	config.speed_boost = _roll_speed_boost(floor_index, is_boss)
	config.variant_policy = _variant_policy_for_floor(floor_index, is_elite, is_boss)
	if is_boss:
		config.rows = 6 + int(floor_index / 2.0)
		config.cols = 10
		config.base_hp = 4 + int(floor_index / 2.0)
		config.boss_core = false
	else:
		config.rows = (5 if is_elite else 4) + int(floor_index / 2.0)
		config.cols = 9
		config.base_hp = (2 if is_elite else 1) + int(floor_index / 3.0)
	return config

func _select_config(floor_index: int, kind: String) -> EncounterConfig:
	var candidates: Array[EncounterConfig] = []
	for config in config_library:
		if config == null:
			continue
		var config_kind := config.encounter_kind.strip_edges().to_lower()
		if config_kind == "":
			config_kind = "boss" if config.is_boss else "combat"
		if config_kind != kind:
			continue
		if floor_index < config.min_floor or floor_index > config.max_floor:
			continue
		candidates.append(config)
	if candidates.is_empty():
		return null
	return _weighted_pick(candidates)

func _weighted_pick(candidates: Array[EncounterConfig]) -> EncounterConfig:
	var total_weight: int = 0
	for candidate in candidates:
		total_weight += max(1, candidate.weight)
	var roll: int = rng.randi_range(0, total_weight - 1)
	var cumulative: int = 0
	for candidate in candidates:
		cumulative += max(1, candidate.weight)
		if roll < cumulative:
			return candidate
	return candidates[0]

func _materialize_config(base_config: EncounterConfig, floor_index: int, is_elite: bool, is_boss: bool) -> EncounterConfig:
	var config := base_config.duplicate() as EncounterConfig
	if config == null:
		config = EncounterConfig.new()
	config.is_boss = base_config.is_boss or is_boss

	if config.pattern_id == "auto":
		config.pattern_id = _pick_pattern(floor_index, is_elite, config.is_boss)
	if not config.speed_boost:
		config.speed_boost = rng.randf() < config.speed_boost_chance
	if config.variant_policy == null:
		config.variant_policy = _variant_policy_for_floor(floor_index, is_elite, is_boss)
	return config

func _apply_cell_variants(row: int, col: int, config: EncounterConfig, base_variants: Dictionary) -> Dictionary:
	var pattern_id := config.pattern_id
	var variants := base_variants.duplicate()
	if config.is_boss:
		var cluster_id: int = _boss_cluster_id_for_cell(pattern_id, row, col, config.cols)
		if cluster_id >= 0:
			variants["core_cluster_id"] = cluster_id
		var is_core: bool = _is_boss_core_cell(pattern_id, row, col, config.rows, config.cols)
		if is_core:
			variants["is_armor_core"] = true
			variants["core_locked"] = true
	return variants

func _boss_cluster_id_for_cell(pattern_id: String, _row: int, col: int, cols: int) -> int:
	match pattern_id:
		"boss_act1", "boss_act2":
			return 0 if col <= int(cols / 2.0) - 1 else 1
		"boss_act3":
			return 0
	return -1

func _boss_core_cells(pattern_id: String, rows: int, cols: int) -> Array[Vector2i]:
	var core_cells: Array[Vector2i] = []
	match pattern_id:
		"boss_act2":
			var core_row: int = clampi(int(floor(rows * 0.5)), 0, max(0, rows - 1))
			var core_col: int = clampi(int(floor(cols * 0.3)), 0, max(0, cols - 1))
			core_cells.append(Vector2i(core_row, core_col))
		"boss_act3":
			var core_row: int = clampi(int(floor(rows * 0.5)), 0, max(0, rows - 1))
			var center_col: int = clampi(int(floor(cols * 0.5)), 0, max(0, cols - 1))
			var left_col: int = clampi(center_col - 1, 0, max(0, cols - 1))
			core_cells.append(Vector2i(core_row, left_col))
			core_cells.append(Vector2i(core_row, center_col))
	return core_cells

func _is_boss_core_cell(pattern_id: String, row: int, col: int, rows: int, cols: int) -> bool:
	for core_cell in _boss_core_cells(pattern_id, rows, cols):
		if core_cell.x == row and core_cell.y == col:
			return true
	return false

func _register_cluster_brick(brick: Node, cluster_id: int, is_core: bool) -> void:
	if not core_clusters.has(cluster_id):
		core_clusters[cluster_id] = {
			"core_bricks": [],
			"member_bricks": []
		}
	var entry: Dictionary = core_clusters[cluster_id]
	var key := "core_bricks" if is_core else "member_bricks"
	var bucket: Array = entry.get(key, [])
	bucket.append(brick)
	entry[key] = bucket
	core_clusters[cluster_id] = entry

func _unregister_cluster_brick(brick: Node, cluster_id: int) -> void:
	if not core_clusters.has(cluster_id):
		return
	var entry: Dictionary = core_clusters[cluster_id]
	var core_bricks: Array = entry.get("core_bricks", [])
	var member_bricks: Array = entry.get("member_bricks", [])
	core_bricks.erase(brick)
	member_bricks.erase(brick)
	entry["core_bricks"] = core_bricks
	entry["member_bricks"] = member_bricks
	core_clusters[cluster_id] = entry
	if _cluster_members_cleared(member_bricks):
		_unlock_cluster_cores(core_bricks)

func _cluster_members_cleared(member_bricks: Array) -> bool:
	for brick in member_bricks:
		if is_instance_valid(brick) and brick.has_method("get") and int(brick.get("hp")) > 0:
			return false
	return true

func _unlock_cluster_cores(core_bricks: Array) -> void:
	for brick in core_bricks:
		if is_instance_valid(brick) and brick.has_method("set_core_locked"):
			brick.set_core_locked(false)

func _on_core_blocked_hit(brick: Node) -> void:
	if brick == null or not brick.has_method("get"):
		return
	var cluster_id: int = int(brick.get("core_cluster_id"))
	if cluster_id < 0 or not core_clusters.has(cluster_id):
		return
	var entry: Dictionary = core_clusters[cluster_id]
	var core_bricks: Array = entry.get("core_bricks", [])
	var member_bricks: Array = entry.get("member_bricks", [])
	if _cluster_members_cleared(member_bricks):
		_unlock_cluster_cores(core_bricks)
		return
	for member in member_bricks:
		if is_instance_valid(member) and member.has_method("restore_to_max"):
			member.restore_to_max()
	for core in core_bricks:
		if is_instance_valid(core) and core.has_method("restore_to_max"):
			core.restore_to_max()

func drop_bricks_one_row(bottom_limit: float) -> bool:
	var distance: float = brick_size.y + brick_gap.y
	var formation: Array[Node] = get_bricks()
	for brick: Node in formation:
		if brick.position.y + brick_size.y * 0.5 + distance >= bottom_limit:
			return false
	for brick: Node in formation:
		brick.position.y += distance
	if board != null and not formation.is_empty():
		board.on_descent(top_margin)
	return not formation.is_empty()

func _scaled_variant_policy(policy: VariantPolicy, multiplier: float) -> VariantPolicy:
	if policy == null:
		return null
	var scaled := policy.duplicate() as VariantPolicy
	if scaled == null:
		return policy
	var scalar: float = max(0.0, multiplier)
	scaled.shield_chance = clamp(policy.shield_chance * scalar, 0.0, 1.0)
	scaled.regen_chance = clamp(policy.regen_chance * scalar, 0.0, 1.0)
	scaled.curse_chance = clamp(policy.curse_chance * scalar, 0.0, 1.0)
	return scaled

func apply_act(config: EncounterConfig, is_elite: bool, is_boss: bool, act_config: Resource) -> void:
	if config == null or act_config == null:
		return
	if is_boss:
		config.base_hp = max(1, int(round(float(config.base_hp) * act_config.boss_hp_multiplier)))
		if act_config.boss_pattern_id != "":
			config.pattern_id = act_config.boss_pattern_id
		if act_config.boss_variant_policy != null:
			config.variant_policy = act_config.boss_variant_policy
			if act_config.boss_variant_chance_multiplier != 1.0:
				config.variant_policy = _scaled_variant_policy(config.variant_policy, act_config.boss_variant_chance_multiplier)
		elif config.variant_policy != null and act_config.variant_chance_multiplier != 1.0:
			config.variant_policy = _scaled_variant_policy(config.variant_policy, act_config.variant_chance_multiplier)
	elif is_elite:
		config.base_hp = max(1, int(round(float(config.base_hp) * act_config.elite_hp_multiplier)))
	if not is_boss and config.variant_policy != null and act_config.variant_chance_multiplier != 1.0:
		config.variant_policy = _scaled_variant_policy(config.variant_policy, act_config.variant_chance_multiplier)
