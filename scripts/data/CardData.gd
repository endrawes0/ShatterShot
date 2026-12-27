extends Resource
class_name CardData

@export var card_data: Dictionary = {}
@export var card_pool: Array[String] = []
@export var starting_deck: Array[String] = []

const MAX_CHARGE: int = 3

# The HUD and resolver use the same values. Never mutate the shared balance resource.
static func describe(catalog: Dictionary, instance: Dictionary, preview_upgrade: bool = false) -> Dictionary:
	var card_id: String = String(instance.get("card_id", ""))
	if not catalog.has(card_id):
		return {}
	var card: Dictionary = catalog[card_id].duplicate()
	var upgrade: Dictionary = card.get("upgrade", {})
	card.erase("upgrade")
	card["upgraded"] = not upgrade.is_empty() and (preview_upgrade or bool(instance.get("upgraded", false)))
	if card["upgraded"]:
		card.merge(upgrade, true)
		card["name"] += "+"
	if card_id == "charge":
		var charge: int = clampi(int(instance.get("charge", 0)), 0, MAX_CHARGE)
		card["power"] += charge
		card["desc"] = "+%d damage. Retain for +1 per volley (max %d)." % [card["power"], card["power"] + MAX_CHARGE - charge]
	return card
