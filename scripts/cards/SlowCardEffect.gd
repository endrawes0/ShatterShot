extends CardEffect

const SPEED_MULTIPLIER: float = 0.7

func apply(main: Node, _instance_id: int) -> bool:
	main.combat.speed_multiplier = SPEED_MULTIPLIER
	return true
