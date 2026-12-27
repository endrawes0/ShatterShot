extends SceneTree

# Run from a clean user directory at --fixed-fps 60. Optional -- --extended --seed=N.
const Stage = StateManager.GameState
const PRIORITY: Array[String] = [
	"focus", "rally", "what_doesnt_kill_us", "quickdraw", "ricochet", "barrage", "charge", "bomb",
	"punch", "widen", "purge", "fortify", "last_stand", "guard", "twin", "wound"
]
const PICKS: Array[String] = ["ricochet", "barrage", "charge", "focus", "bomb", "quickdraw", "fortify", "purge", "last_stand"]
const QUICK_TICKS: int = 5400
const EXTENDED_TICKS: int = 36000

var app: Node
var game: Node
var failed: bool = false
var stats: Dictionary
var extended: bool = false
var seed_value: int = 12345
var aimed_x: float
var aim_ball: Node
var last_damage_catch: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _require(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--extended":
			extended = true
		elif arg == "--quick":
			extended = false
		elif arg.begins_with("--seed=") and arg.substr(7).is_valid_int():
			seed_value = arg.substr(7).to_int()
		else:
			_require(false, "Expected --quick, --extended or --seed=N")
	_require(seed_value > 0 and seed_value < 9223372036854775805, "Choose a positive seed with room for three runs")
	app = root.get_node("App")
	for i: int in (3 if extended else 1):
		if failed:
			break
		await _route(seed_value + i)
		app._dispose_run()
		await process_frame
	if not failed:
		await _stress()
	for player: Node in root.get_node("Audio").get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await process_frame
	OS.delay_msec(250)
	await process_frame
	if not failed:
		print("Pilot tests OK")
	quit(1 if failed else 0)

func _route(run_seed: int) -> void:
	stats = {"seed": run_seed, "frames": 0, "cards": 0, "launches": 0, "hits": 0, "damage": 0,
		"catches": 0, "bonus": 0, "bought": 0, "drafted": 0, "drops": 0, "rooms": 0, "clears": 0, "bosses": 0, "elites": 0,
		"hp_lost": 0, "travel": 0.0, "peak_balls": 0, "peak_threat": 0}
	app.start_new_run(run_seed)
	game = app.run_instance
	aim_ball = null
	last_damage_catch = 0
	game.combat.caught.connect(_caught)
	game.combat.ball_lost.connect(func(_ball: Node) -> void: stats.drops += 1)
	game.encounter_manager.encounter_started.connect(_entered)
	game.bricks_root.child_entered_tree.connect(_watch_brick)
	var previous_hp: int = game.run.hp
	var previous_x: float = game.paddle.position.x
	var cleared: bool = false
	var idle_frames: int = 0
	for tick: int in (EXTENDED_TICKS if extended else QUICK_TICKS):
		await physics_frame
		stats.frames = tick + 1
		stats.peak_balls = maxi(stats.peak_balls, game.combat.active_balls.size())
		stats.peak_threat = maxi(stats.peak_threat, game.encounter_manager.calculate_threat(game.act_threat_multiplier))
		stats.travel += absf(game.paddle.position.x - previous_x)
		previous_x = game.paddle.position.x
		stats.hp_lost += maxi(previous_hp - game.run.hp, 0)
		previous_hp = game.run.hp
		if not game.encounter_manager.check_victory():
			cleared = false
		elif stats.rooms > 0 and not cleared:
			cleared = true
			stats.clears += 1
		# Allow intermission fades, but fail a stuck shop, event or planning UI.
		idle_frames = 0 if game.state == Stage.VOLLEY and not cleared else idle_frames + 1
		_require(idle_frames < 1800, "Pilot stuck in %s (seed %d)" % [Stage.keys()[game.state], run_seed])
		if tick % 120 == 0:
			_check_balance()
		if failed or game.state in [Stage.VICTORY, Stage.GAME_OVER]:
			break
		_release()
		if game.state == Stage.VOLLEY and not cleared:
			_steer()
			if game.combat.can_launch_reserve():
				_launch()
		elif tick % 4 == 0 and (game.state == Stage.REST or not game._actions_blocked()):
			_decide()
	_release()
	stats.travel = roundi(stats.travel)
	stats.floor = game.run.floor_index
	stats.hp = game.run.hp
	stats.gold = game.run.gold
	stats.state = Stage.keys()[game.state]
	print("Pilot route ", JSON.stringify(stats))
	_require(game.run_seed == run_seed, "Pilot seed mismatch")
	if run_seed == 12345:
		_require(stats.clears > 0, "Baseline seed should clear at least one room")
	_require(stats.cards > 0 and stats.launches > 0, "Pilot did not play and launch")
	_require(stats.hits > 0 and stats.catches > 0 and stats.travel > 10, "Expected real damage, paddle movement and catches")

func _check_balance() -> void:
	var hp_sum: int = 0
	for brick: Node in game.encounter_manager.bricks:
		hp_sum += brick.hp
	_require(hp_sum == game.encounter_manager.calculate_threat(), "Threat diverged from surviving HP")
	_require(game.run.hp >= 0 and game.run.hp <= game.run.max_hp, "Run HP out of range")
	_require(game.run.energy >= 0 and game.run.gold >= 0, "Overspent run resources")

func _entered(config: EncounterConfig) -> void:
	stats.rooms += 1
	if config.is_boss:
		stats.bosses += 1
	elif config.encounter_kind == "elite":
		stats.elites += 1

func _watch_brick(brick: Node) -> void:
	# Include guards that enter mid-volley. Count negative HP changes only,
	# including collateral damage, never the planning effects or drop regen.
	if brick.is_in_group("bounce_balls"):
		brick.caught.connect(func(_ball: Node) -> void: stats.bonus += 1)
	if brick.is_in_group("bricks"):
		brick.threat_changed.connect(_damage)

func _damage(delta: int) -> void:
	if delta < 0 and game.state == Stage.VOLLEY:
		last_damage_catch = stats.catches
		stats.hits += 1
		stats.damage -= delta

func _caught(_ball: Node) -> void:
	if not game.post_clear_catch_active:
		stats.catches += 1

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)

func _launch() -> void:
	var count: int = game.combat.active_balls.size()
	root.gui_release_focus()
	_key(KEY_SPACE)
	if game.combat.active_balls.size() > count:
		stats.launches += 1

func _decide() -> void:
	var transition: Node = game.act_transition_manager
	match transition.current_step():
		transition.Step.BUFF:
			_first(game.treasure_rewards)
			return
		transition.Step.TREASURE:
			game.treasure_continue_button.pressed.emit()
			return
		transition.Step.REST:
			return
	match game.state:
		Stage.MAP:
			var choices: Array = ["Shop", "Rest", "Treasure", "Event"] if game.run.gold >= 60 else ["Rest", "Treasure", "Event"]
			for label: String in choices:
				for button: Button in game.map_buttons.get_children():
					if not button.is_queued_for_deletion() and button.text == label:
						button.pressed.emit()
						return
			_first(game.map_buttons)
		Stage.PLANNING:
			for id: String in PRIORITY:
				if not game.card_data.has(id):
					continue
				for button: Button in game.hand_container.get_children():
					if button.disabled or button.get_meta("card_id", "") != id:
						continue
					var instance: int = button.get_meta("instance_id")
					button.grab_focus()
					_key(KEY_ENTER)
					if game.deck_manager.get_card_id_from_hand(instance) == "":
						stats.cards += 1
						return
			_launch()
		Stage.REWARD:
			for id: String in PICKS:
				for card: Button in game.reward_buttons.get_children():
					if not card.is_queued_for_deletion() and card.get_meta("card_id", "") == id:
						card.pressed.emit()
						stats.drafted += 1
						return
			game.reward_skip_button.pressed.emit()
		Stage.TREASURE:
			game.treasure_continue_button.pressed.emit()
		Stage.SHOP:
			var shop: Node = game.shop_manager
			var prices: Dictionary = {"Surge": shop.energy_buff_price, "Upgrade starting": shop.upgrade_price, "Vitality": shop.vitality_price}
			for label: String in prices:
				if game.run.gold < prices[label]:
					continue
				for button: Button in game.shop_buffs_buttons.get_children():
					if not button.disabled and not button.is_queued_for_deletion() and button.text.begins_with(label):
						var before: int = game.run.gold
						button.pressed.emit()
						_require(before - game.run.gold == prices[label], "Shop charged wrong price")
						stats.bought += 1
						return
			game.shop_leave_button.pressed.emit()
		Stage.REST:
			var journey: Variant = game.get("journey")
			if journey != null and journey.has_method("choose_first"):
				journey.choose_first()

func _first(container: Node) -> void:
	for button: Node in container.get_children():
		if button is Button and not button.disabled and not button.is_queued_for_deletion():
			button.pressed.emit()
			return

func _release() -> void:
	Input.action_release("ui_left")
	Input.action_release("ui_right")

func _steer() -> void:
	# Predict the earliest descending contact with folded wall reflections. Offset
	# the paddle to return toward a reachable brick using the game's curved bat.
	var paddle: Node = game.paddle
	var soonest: float = INF
	var target: Node = null
	for ball: Node in game.combat.active_balls:
		if ball.velocity.y <= 0.0:
			continue
		var eta: float = (paddle.position.y - 16 - ball.position.y) / ball.velocity.y
		if eta >= 0.0 and eta < soonest:
			soonest = eta
			target = ball
	# Chase a reachable rectangular bonus if there is time to get back.
	for bonus: Node in get_nodes_in_group("bounce_balls"):
		if bonus.is_queued_for_deletion() or bonus.velocity.y <= 0:
			continue
		var eta: float = (paddle.position.y - 16 - bonus.position.y) / bonus.velocity.y
		if eta <= 0 or eta + 0.6 >= soonest:
			continue
		var intercept: float = bonus.position.x + eta * bonus.velocity.x
		if absf(intercept - paddle.position.x) < paddle.speed * eta + paddle.half_width:
			target = bonus
			soonest = eta
	if target == null:
		aim_ball = null
		return
	if target != aim_ball:
		aim_ball = target
		var width: float = app.get_layout_size().x - 16
		var unfolded: float = target.position.x - 8 + target.velocity.x * soonest
		var impact: float = 8 + width - absf(fposmod(unfolded, 2 * width) - width)
		var best: float = INF
		var slope: float = 0.0
		for brick: Node in game.encounter_manager.bricks:
			if brick.core_locked:
				continue
			var dx: float = brick.position.x - impact
			var dy: float = paddle.position.y - 36 - brick.position.y
			var score: float = absf(dx) + dy * 0.4 + (200 if brick.is_shielded(Vector2.DOWN) else 0)
			if score < best:
				best = score
				slope = clampf(dx / maxf(dy, 1), -0.65, 0.65)
		# A straight return can repeat forever against a shield. Move the
		# contact point outward, then bank off the ceiling onto its top face.
		var dry: int = stats.catches - last_damage_catch
		if dry >= 2 and dry % 2 == 0:
			slope = (0.32 + 0.05 * (dry % 7)) * (1 if impact < width * 0.5 else -1)
		elif dry >= 3:
			best = INF
			for brick: Node in game.encounter_manager.bricks:
				if brick.core_locked:
					continue
				var dx: float = brick.position.x - impact
				var dy: float = paddle.position.y + brick.position.y - 2 * game.PLAYFIELD_TOP - 52
				var score: float = absf(absf(dx) - 280) + brick.position.y
				if score < best:
					best = score
					slope = clampf(dx / maxf(dy, 1), -0.65, 0.65)
		aimed_x = impact - slope * paddle.half_width / 0.9
		# At the wall the paddle cannot get outside the ball. Bank inward
		# instead of centering under the same vertical return indefinitely.
		if aimed_x < paddle.half_width:
			aimed_x = impact + 0.62 * paddle.half_width
		elif aimed_x > app.get_layout_size().x - paddle.half_width:
			aimed_x = impact - 0.62 * paddle.half_width
	var error: float = aimed_x - paddle.position.x
	if absf(error) > 0.3:
		Input.action_press("ui_right" if error > 0 else "ui_left", minf(1.0, absf(error) * 60 / paddle.speed))

func _stress() -> void:
	# A sealed fixture keeps every real body in play without re-launches or resets.
	var arena: Node2D = Node2D.new()
	root.add_child(arena)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var balls: Array[CharacterBody2D] = []
	var stalled: Array[int] = []
	var previous: Array[Vector2] = []
	var velocities: Array[Vector2] = []
	var frames: int = 1800 if extended else 300
	var count: int = 48 if extended else 24
	for i: int in 4:
		var wall: StaticBody2D = StaticBody2D.new()
		var collider: CollisionShape2D = CollisionShape2D.new()
		var shape: RectangleShape2D = RectangleShape2D.new()
		shape.size = Vector2(320, 20) if i % 2 == 0 else Vector2(20, 240)
		collider.shape = shape
		wall.position = [Vector2(260, 90), Vector2(410, 200), Vector2(260, 310), Vector2(110, 200)][i]
		wall.add_child(collider)
		arena.add_child(wall)
	for i: int in count:
		var scene: String = "BounceBall" if i % 2 else "Ball"
		var ball: CharacterBody2D = load("res://scenes/%s.tscn" % scene).instantiate()
		arena.add_child(ball)
		ball.position = Vector2(163 + (i % 8) * 27, 130 + floori(i / 8.0) * 26)
		ball.speed = rng.randf_range(270, 540)
		ball.launch_with_angle(rng.randf_range(0, TAU))
		balls.append(ball)
		previous.append(ball.position)
		velocities.append(ball.velocity)
		stalled.append(0)
	var worst: int = 0
	var redirects: int = 0
	var interior: Rect2 = Rect2(140, 120, 240, 160)
	await physics_frame
	for tick: int in frames:
		await physics_frame
		for i: int in count:
			var ball: CharacterBody2D = balls[i]
			if not ball.position.is_finite() or not Rect2(120, 100, 280, 200).has_point(ball.position) or not is_equal_approx(ball.velocity.length(), ball.speed):
				_require(false, "Escaped or invalid ball %d at frame %d" % [i, tick])
				arena.queue_free()
				return
			var displacement: Vector2 = ball.position - previous[i]
			# Away from the walls only another ball can redirect a shot.
			if interior.has_point(ball.position) and not ball.velocity.is_equal_approx(velocities[i]):
				redirects += 1
			velocities[i] = ball.velocity
			stalled[i] = stalled[i] + 1 if displacement.length_squared() < 1 else 0
			worst = maxi(worst, stalled[i])
			previous[i] = ball.position
	print("Pilot stress balls=%d frames=%d interior_redirects=%d longest_stall=%d" % [count, frames, redirects, worst])
	_require(redirects >= count and worst < 30, "Dense volley should deflect and keep moving")
	arena.queue_free()
	await process_frame
