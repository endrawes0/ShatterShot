extends RefCounted
class_name CardContext

# One context per encounter. Card rules don't need a scene, UI or GameRun.
var run: RunState
var combat: CombatManager
var deck: DeckManager
var next_block: int = 0
var next_energy: int = 0
var return_damage: int = 0
var salvage_gold: int = 0

func _init(state: RunState, volley: CombatManager, piles: DeckManager) -> void:
	run = state
	combat = volley
	deck = piles

func find_in_hand(card_id: String) -> int:
	for card: Dictionary in deck.hand:
		if card["card_id"] == card_id:
			return int(card["id"])
	return -1

func begin_turn() -> void:
	run.block += next_block
	run.energy += next_energy
	next_block = 0
	next_energy = 0
	return_damage = 0
	salvage_gold = 0

func on_catch(ball: Ball, after_clear: bool) -> int:
	# Ball resets damage to base_damage before emitting caught. A return
	# bonus should never accumulate on the ball or change its base damage.
	if not after_clear:
		ball.damage += return_damage
	if salvage_gold == 0 or not ball.is_in_group("bounce_balls"):
		return 0
	var earned: int = salvage_gold
	salvage_gold = 0
	run.gold += earned
	return earned
