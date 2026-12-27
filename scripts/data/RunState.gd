extends RefCounted
class_name RunState

# One instance per run. Permanent upgrades never live in shared resources.
var difficulty: int = 0 # 0 Standard, 1 Expert
var relics: Array[String] = []
var max_hp: int = 150
var hp: int = 150:
	set(value):
		damage_taken += maxi(0, hp - value)
		hp = value
var gold: int = 0:
	set(value):
		gold_earned += maxi(0, value - gold)
		gold = value
var damage_taken: int = 0
var damage_dealt: int = 0
var catches: int = 0
var cards_played: int = 0
var gold_earned: int = 0
var floor_index: int = 0
var max_energy: int = 3
var energy: int = 3
var base_max_energy: int = 3
var max_energy_bonus: int = 0
var block: int = 0
var starting_hand_size: int = 4
var volley_ball_bonus_base: int = 0
var shop_discount_multiplier: float = 1.0
var shop_entry_card_bonus: int = 0
var base_paddle_half_width: float = 50.0
var base_paddle_speed: float = 420.0

func begin_turn() -> void:
	energy = max_energy
	block = 0

func apply_threat(threat: int) -> int:
	var incoming: int = maxi(0, threat - block)
	hp = maxi(0, hp - incoming)
	return incoming
