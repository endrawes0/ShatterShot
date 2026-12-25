extends RefCounted
class_name CardContext

# One context per encounter. Card rules don't need a scene, UI or GameRun.
var run: RunState
var combat: CombatManager
var deck: DeckManager

func _init(state: RunState, volley: CombatManager, piles: DeckManager) -> void:
	run = state
	combat = volley
	deck = piles

func find_in_hand(card_id: String) -> int:
	for card: Dictionary in deck.hand:
		if card["card_id"] == card_id:
			return int(card["id"])
	return -1
