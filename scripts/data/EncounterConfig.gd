extends Resource
class_name EncounterConfig

@export var id: String = ""
@export var encounter_kind: String = "combat" # combat, elite, boss
@export var min_floor: int = 1
@export var max_floor: int = 99
@export var weight: int = 1

@export var rows: int = 4
@export var cols: int = 8
@export var base_hp: int = 1

@export var pattern_id: String = "auto"
@export var speed_boost_chance: float = 0.0
@export var speed_boost: bool = false
@export var roll_speed: bool = false
@export var is_boss: bool = false
@export var boss_core: bool = false
@export var boss_core_hp_bonus: int = 2
@export var variant_policy: VariantPolicy

# A saved board records the actual rolls in spawn order. Keys are (row, column).
@export var cells: Dictionary[Vector2i, Dictionary] = {}
@export var behavior: String = "auto"
@export var descend: bool = false
@export var act: int = 1
@export var level_floor: int = 1

func board_rule() -> String:
	if behavior != "auto":
		return behavior
	if is_boss:
		return pattern_id
	if encounter_kind == "elite":
		match pattern_id:
			"elite_split_fortress": return "conduit"
			"elite_pinwheel": return "drift"
			"elite_ring_pylons": return "reserves"
			_: return "fuse"
	match id:
		"combat_mid": return "fuse"
		"combat_late": return "conduit"
	return "plain"

func drops_on_miss() -> bool:
	return is_boss if behavior == "auto" else descend

static func badges(rule: String, count: int) -> Dictionary:
	var result: Dictionary = {}
	match rule:
		"fuse":
			for i: int in range(1, count, 5):
				result[i] = "Fuse"
		"conduit":
			var pairs: int = mini(3, count / 2)
			for i: int in pairs:
				var index: int = floori(float(i) * count / (2 * pairs))
				result[index] = str(i + 1)
				result[count - 1 - index] = str(i + 1)
		"reserves":
			if count > 0:
				result[count - 1] = "Relay"
	return result
