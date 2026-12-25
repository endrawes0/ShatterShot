extends CardEffect

func apply(main: Node, _instance_id: int) -> bool:
	main.combat.damage_bonus += 1
	return true
