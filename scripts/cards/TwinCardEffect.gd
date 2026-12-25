extends CardEffect

func apply(main: Node, _instance_id: int) -> bool:
	main.combat.extra_balls += 1
	return true
