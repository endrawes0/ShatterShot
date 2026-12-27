extends SceneTree

var app: Node
var game: Node
var manager: Node
var board: Node
var failures: int = 0
var checks: int = 0
var clears: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _practice(kind: String, act: int, pattern: String) -> void:
	app.start_practice(kind, act, pattern, 4)
	await process_frame
	await process_frame
	game = app.run_instance
	manager = game.encounter_manager
	board = manager.board
	_check(game.playfield.act == act, "Practice loads act scenery")
	_check(not board.title.is_empty(), "Encounter has a name")
	_check(board.boss_status.is_empty() == (kind != "boss"), "Only bosses add a status to the title")
	_check(game.info_label.text in ["Practice", "Practice   ·   Speed Boost"], "Practice HUD has no tutorial text")
	_check(not board.is_physics_processing(), "Planning freezes board motion")

func _check_threat() -> void:
	var sum: int = 0
	for brick: Node in manager.bricks:
		sum += brick.hp
	_check(manager.calculate_threat() == sum, "Cached threat matches live HP")

func _run() -> void:
	app = root.get_node("App")
	await _warden()
	await _leviathan()
	await _crown()
	await _elites()
	_chain()
	app._dispose_run()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if failures == 0:
		print("Encounter tests OK (%d checks)" % checks)
	quit(0 if failures == 0 else 1)

func _warden() -> void:
	await _practice("boss", 1, "boss_act1")
	var first: Node = manager.bricks[0]
	_check(first.is_shielded(Vector2.LEFT), "Warden initial rail")
	game._transition_event("launch_volley")
	_check(board.is_physics_processing(), "Real launch starts the shield clock")
	for side: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		board._physics_process(board.STEP_SECONDS)
		_check(first.is_shielded(side), "Rail rotates clockwise")
	board._physics_process(board.STEP_SECONDS)
	_check(first.shielded_sides.is_empty() and board.boss_status.begins_with("EXPOSED"), "Exposure window")
	board._physics_process(board.STEP_SECONDS)
	_check(first.is_shielded(Vector2.LEFT), "Cycle resumes")
	game.combat.reserve = 1
	game._on_ball_lost(game.combat.active_balls[0])
	_check(not board.is_physics_processing(), "Clock pauses awaiting a reserve")
	_check_threat()

func _leviathan() -> void:
	await _practice("boss", 2, "boss_act2")
	var cluster: Dictionary = manager.core_clusters[0]
	var core: Node = cluster.core_bricks[0]
	var guard: Node = cluster.member_bricks[0]
	var second_row: Node = cluster.member_bricks[4]
	var opposite: Node = manager.core_clusters[1].member_bricks[0]
	_check(opposite.is_shielded(Vector2.DOWN) and not guard.is_shielded(Vector2.DOWN), "Left approach opens first")
	var start: Vector2 = guard.position
	var other_x: float = second_row.position.x
	board._physics_process(1.0)
	_check(guard.position.x > start.x and second_row.position.x < other_x, "Rows counter-slide")
	_check(guard.special == guard.Special.MOVING_RIGHT, "Drift arrow leads motion")
	manager.drop_bricks_one_row(game.paddle.position.y - 48)
	board._physics_process(2.0)
	_check(guard.special == guard.Special.MOVING_LEFT, "Arrow flips on reversal")
	_check(is_equal_approx(guard.position.y, start.y + 32), "Movement preserves boss descent")
	_check(not opposite.is_shielded(Vector2.DOWN) and guard.is_shielded(Vector2.DOWN), "Exposed wing alternates with drift")
	_check(board.boss_status == "Right open", "Wing status tracks shield changes")
	guard.regen_on_drop = true
	for i: int in 4:
		guard.on_ball_drop()
	var grown: int = guard.hp
	second_row.apply_damage(1)
	core.apply_damage(999)
	_check(core.core_locked and second_row.hp == second_row.max_hp, "Core heals guards")
	_check(grown > guard.max_hp and guard.hp == grown, "Core cannot undo uncapped growth")
	for member: Node in cluster.member_bricks.duplicate():
		member.apply_damage(999)
	board._physics_process(1.0)
	_check(not core.core_locked and manager.core_clusters[1].member_bricks.size() > 0, "Only the left wing gates the core")
	_check_threat()

func _crown() -> void:
	await _practice("boss", 3, "boss_act3")
	var cluster: Dictionary = manager.core_clusters[0]
	var guards: Array = cluster.member_bricks
	var cores: Array = cluster.core_bricks
	_check(board.phase == 1 and cores.size() == 2 and cores[0].core_locked, "Crown starts locked")
	var count: int = ceili(guards.size() / 2.0)
	for i: int in count:
		guards[0].apply_damage(999)
	_check(board.phase == 2 and guards[0].special == guards[0].Special.EXPLOSIVE, "Half guards ignite")
	for guard: Node in guards.duplicate():
		guard.apply_damage(999)
	_check(board.phase == 3 and not cores[0].core_locked and cores[0].link == cores[1], "Twin cores unlock together")
	_check(board.boss_status == "Phase III", "Crown status tracks phase changes")
	var before: int = manager.calculate_threat()
	cores[0].apply_damage(1)
	_check(manager.calculate_threat() == before - 2, "Core echoes exactly once")
	_check_threat()

func _elites() -> void:
	await _practice("elite", 1, "elite_split_fortress")
	var first: Node = manager.bricks[0]
	var twin: Node = first.link
	var hp: int = twin.hp
	first.set_rail("left")
	first.apply_damage_with_overkill(1, Vector2.LEFT)
	_check(twin.hp == hp, "Shielded hits do not echo")
	first.apply_damage(999)
	_check(twin.hp == hp - 1 and twin.link == null, "Lethal echo releases survivor")
	_check_threat()
	await _practice("elite", 2, "elite_pinwheel")
	manager.set_in_flight(true)
	_check(board.is_physics_processing(), "Pinwheel moves")
	await _practice("elite", 1, "elite_ring_pylons")
	var count: int = manager.bricks.size()
	manager.regen_bricks_on_drop()
	manager.regen_bricks_on_drop()
	_check(manager.bricks.size() == count + 1, "Only one reinforcement")
	var guard: Node = manager.bricks.back()
	var positions: Dictionary = {}
	for brick: Node in manager.bricks:
		positions[brick.position] = true
	_check(positions.size() == manager.bricks.size(), "Reserve has a free cell")
	guard.apply_damage(999)
	_check_threat()
	await _practice("elite", 1, "elite_ring_pylons")
	manager.bricks.back().apply_damage(999)
	manager.regen_bricks_on_drop()
	_check(manager.bricks.size() == count - 1, "Breaking relay prevents reinforcement")
	await _practice("elite", 1, "elite_donut")
	var target: Node = manager.bricks[0]
	manager.bricks[1].apply_damage(999)
	_check(target.hp == 0, "Explosion damages neighboring bricks")
	_check_threat()

func _on_destroyed(_brick: Node) -> void:
	if manager.check_victory():
		clears += 1

func _chain() -> void:
	var config: EncounterConfig = EncounterConfig.new()
	config.rows = 1
	config.cols = 5
	config.pattern_id = "grid"
	manager.start_encounter(config, _on_destroyed, Callable())
	for brick: Node in manager.bricks:
		brick.set_special(brick.Special.EXPLOSIVE)
	manager.bricks[0].apply_damage(999)
	_check(manager.check_victory() and clears == 1, "Nested blasts report victory exactly once")
	_check_threat()
