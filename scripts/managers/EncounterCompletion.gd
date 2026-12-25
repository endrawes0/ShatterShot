extends RefCounted
class_name EncounterCompletion

var game: GameRun

func _init(owner_game: GameRun) -> void:
	game = owner_game

var in_progress: bool = false

func resolve() -> void:
	if in_progress or game.post_clear_catch_active:
		return
	in_progress = true
	game.forfeit_dialog.hide()
	App.stop_combat_music()
	game._hide_all_panels()
	game.post_clear_catch_active = true
	game.combat.reserve = 0
	game._update_reserve_indicator()
	var win_event: String = "volley_win"
	if game.state == StateManager.GameState.GAME_OVER:
		win_event = "resurrect"
		if game.can_archive() and not game._before_defeat.is_empty():
			App.run_archive.revive(game._before_defeat)
			game._before_defeat = {}
		game.info_label.text = ""
		game._apply_victory_revive()
	game._reset_deck_for_next_floor()
	if game.practice_mode:
		in_progress = false
		App.end_run_to_menu()
		return
	var earned: int = game._get_encounter_gold_reward()
	if game.current_is_elite:
		game.journey.grant_relic()
	if game.journey.challenge:
		earned += game.balance_data.challenge_gold
		game.journey.challenge = false
	game.run.gold += earned
	game.readout.record("Room cleared   +%d gold" % earned)
	game._update_labels()
	if game.current_is_boss:
		if not game.map_manager.has_acts() or game.map_manager.is_final_act():
			_finish_clear("victory")
		else:
			game._spawn_act_complete_particles()
			var message: String = "Well done! Act %d Complete!" % (game.map_manager.get_active_act_index() + 1)
			game._show_toast(message, Color("ffe633"), 2.0, _advance_act)
	elif game.state == StateManager.GameState.PLANNING:
		game._show_toast(_get_planning_victory_message(), Color("ffe633"), 2.0, _finish_clear.bind(win_event))
	else:
		_finish_clear(win_event)

func _advance_act() -> void:
	var prev_plan: Dictionary = game._map_plan_with_boss_icon(game.map_manager.get_active_plan_summary(), game.map_manager.get_active_act_index())
	game.map_manager.advance_act()
	var next_plan: Dictionary = game._map_plan_with_boss_icon(game.map_manager.get_active_plan_summary(), game.map_manager.get_active_act_index())
	game.act_manager.refresh_limits()
	game._apply_act_limits()
	game.act_transition_manager.queue_sequence(prev_plan, next_plan)
	_finish_clear("advance_act")

func _finish_clear(event: String) -> void:
	in_progress = false
	game._transition_event(event)

func _get_planning_victory_message() -> String:
	if game.planning_victory_messages.is_empty():
		return "Nice one!"
	var index: int = game.run_rng.randi_range(0, game.planning_victory_messages.size() - 1)
	return String(game.planning_victory_messages[index])
