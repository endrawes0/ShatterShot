extends RefCounted
class_name CardContext

# Per-encounter state. The live brick list is owned by EncounterManager.
const CASCADE_RADIUS: float = 80.0

var run: RunState
var combat: CombatManager
var deck: DeckManager
var bricks: Array[Node]
var next_energy: int = 0
var retain_block: bool = false
var return_damage: int = 0
var salvage_gold: int = 0
var magnet_radius: float = 0.0
var overclock: bool = false
var cascade_damage: int = 0
var cascade_count: int = 0
var _next_block: int = 0
var _returns: Dictionary[int, int] = {}

func _init(state: RunState, volley: CombatManager, piles: DeckManager, board: Array[Node] = []) -> void:
	run = state
	combat = volley
	deck = piles
	bricks = board

func find_in_hand(card_id: String) -> int:
	for card: Dictionary in deck.hand:
		if card["card_id"] == card_id:
			return int(card["id"])
	return -1

func apply_threat(threat: int) -> int:
	if retain_block:
		_next_block = maxi(0, run.block - threat)
	return run.apply_threat(threat)

func begin_turn() -> void:
	run.block += _next_block
	run.energy += next_energy
	_next_block = 0
	next_energy = 0
	retain_block = false
	return_damage = 0
	salvage_gold = 0
	magnet_radius = 0.0
	overclock = false
	cascade_damage = 0
	cascade_count = 0
	# A surviving bonus ball may still be in flight when the next turn starts.
	for id: int in _returns:
		var ball: Ball = instance_from_id(id) as Ball
		if ball != null:
			ball.damage = ball.base_damage
	_returns.clear()

func on_catch(ball: Ball, after_clear: bool) -> int:
	if not after_clear and return_damage > 0:
		# The paddle restores base damage before each catch. Track stacks per
		# ball so overkill, extra launches and bonus balls stay independent.
		var id: int = ball.get_instance_id()
		_returns[id] = _returns.get(id, 0) + return_damage
		ball.damage = ball.base_damage + _returns[id]
	if salvage_gold == 0 or not ball.is_in_group("bounce_balls"):
		return 0
	run.gold += salvage_gold
	return salvage_gold

func purge(count: int) -> int:
	var targets: Array[Node] = []
	for brick: Node in bricks:
		if brick.regen_on_drop and brick.hp > 0:
			targets.append(brick)
	var removed: int = mini(count, targets.size())
	for i: int in removed:
		var brick: Node = targets.pop_at(deck.rng.randi_range(0, targets.size() - 1))
		brick.regen_on_drop = false
		brick.indicators.queue_redraw()
	return removed

func on_brick_destroyed(center: Vector2) -> void:
	if cascade_damage == 0:
		return
	cascade_count += 1
	if cascade_count < 3:
		return
	# Reset before damage. Nested destruction contributes to the next blast.
	cascade_count = 0
	for target: Node2D in bricks.duplicate():
		if target.hp > 0 and target.global_position.distance_squared_to(center) <= CASCADE_RADIUS * CASCADE_RADIUS:
			target.apply_damage(cascade_damage)
