extends Control

@onready var back_button: Button = $Bottom/BackButton

func _ready() -> void:
	var help_text: RichTextLabel = $Panel/HelpText
	var catalog: CardData = preload("res://data/balance/cards.tres")
	var entries: PackedStringArray = []
	for id: String in catalog.card_pool + ["wound"]:
		var card: Dictionary = catalog.card_data[id]
		var line: String = "[color=#78dbe9]%s[/color]  ·  %d EN    %s" % [card.name, card.cost, card.desc]
		if UnlockManager.CARD_UNLOCK_REQUIREMENTS.has(id):
			var unlock: Dictionary = UnlockManager.CARD_UNLOCK_REQUIREMENTS[id]
			line += "  Play %s %d times to unlock." % [catalog.card_data[unlock.card_id].name, unlock.count]
		entries.append(line)
	help_text.text = help_text.text.replace("{catalog}", "\n".join(entries))
	back_button.pressed.connect(_back_to_menu)
	App.bind_button_feedback(self)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var viewport: Viewport = get_viewport()
		if viewport:
			viewport.set_input_as_handled()
		App.close_help()

func _back_to_menu() -> void:
	App.close_help()
