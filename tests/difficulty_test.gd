extends SceneTree
const Sim = preload("res://scripts/game/rts_simulation.gd")
const Rules = preload("res://scripts/data/rts_rules.gd")
const Session = preload("res://scripts/autoload/session.gd")
const Saves = preload("res://scripts/autoload/save_manager.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func fresh(level: String):
	var sim = Sim.new()
	sim.difficulty = level
	sim.choose_card("supplies")
	sim.choose_card("mana")
	return sim

func run() -> void:
	Session.current_slot = -1
	Session.pending_load_slot = -1
	var easy = fresh("baka")
	var hard = fresh("hard")
	for kind in easy.catalog:
		for team in [0, 1, 2]:
			var a: Dictionary = easy.add_unit(kind, team, Vector2(10, 10))
			var b: Dictionary = hard.add_unit(kind, team, Vector2(10, 10))
			check(is_equal_approx(a.max_hp, b.max_hp * (0.6 if team != 0 else 1.0)), "Health scaling: %s team %d" % [kind, team])
			check(is_equal_approx(a.attack, b.attack * (0.5 if team != 0 else 1.0)), "Attack scaling: %s team %d" % [kind, team])
	for kind in Rules.BUILDINGS:
		for team in [0, 1, -1]:
			var a: Dictionary = easy.add_building(kind, team, Vector2(15, 15))
			var b: Dictionary = hard.add_building(kind, team, Vector2(15, 15))
			check(is_equal_approx(a.max_hp, b.max_hp * (0.6 if team == 1 else 1.0)), "Building health scaling: %s team %d" % [kind, team])
	var fort: Dictionary = easy.add_building("outpost", 1, Vector2(55, 35), false)
	check(fort.hp == 1 and fort.max_hp == 600, "Enemy construction starts incomplete with the weakened completion target")
	var house: Dictionary = easy.add_building("house", -1, Vector2(55, 30))
	house.hp = 500
	var occupier: Dictionary = easy.add_unit("archer", 1, Vector2(53, 30))
	check(easy.garrison(occupier, house) and house.hp == 300 and house.max_hp == 600, "Enemy occupation scales neutral-house durability while preserving damage ratio")
	var second: Dictionary = easy.add_unit("archer", 1, Vector2(53, 31))
	check(easy.garrison(second, house) and house.max_hp == 600, "Additional garrison soldiers do not weaken the same house repeatedly")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(easy.snapshot()))
	var restored = Sim.new()
	check(restored.restore(saved) and restored.difficulty == "baka", "Difficulty survives JSON save and restore")
	check(restored.units == saved.units or restored.units.all(func(unit): return is_equal_approx(unit.attack, easy.entity(unit.id).attack) and is_equal_approx(unit.max_hp, easy.entity(unit.id).max_hp)), "Loading does not apply difficulty multipliers twice")
	var reinforcement: Dictionary = restored.add_unit("archer", 1, Vector2(60, 35))
	check(is_equal_approx(reinforcement.attack, float(restored.catalog.archer.attack) * 0.5), "New reinforcements after loading keep the saved difficulty")
	var legacy: Dictionary = hard.snapshot()
	legacy.erase("difficulty")
	check(restored.restore(legacy) and restored.difficulty == "hard", "Older saves retain the original hard balance")
	var expedition = fresh("baka")
	for wave in range(1, 7):
		expedition.start_wave()
		check(expedition.living(1).all(func(unit): return is_equal_approx(unit.attack, float(expedition.catalog[unit.kind].attack) * 0.5)), "Every wave uses weakened enemy stats: %d" % wave)
	expedition.phase = "victory"
	check(expedition.next_battle() and expedition.difficulty == "baka", "Continuing into another expedition retains difficulty")
	var menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	menu._on_new_game_pressed()
	check(menu._difficulty == "baka" and menu._difficulty_buttons.baka.button_pressed, "New-game creation defaults to BAKA")
	menu._difficulty_buttons.hard.pressed.emit()
	check(menu._difficulty == "hard" and menu._difficulty_buttons.hard.button_pressed and not menu._difficulty_buttons.baka.button_pressed, "Hard is a mutually exclusive selection")
	menu._difficulty_buttons.baka.pressed.emit()
	check(menu._difficulty == "baka" and menu._difficulty_hint.text.contains("60%"), "BAKA selection explains the reduction")
	var archive: Panel = menu._slot_overlay.get_node("ArchivePanel")
	check(archive.position.y >= 0 and archive.position.y + archive.size.y <= 660, "Expanded creation panel fits the game viewport")
	menu.queue_free()
	await process_frame
	Session.requested_difficulty = "baka"
	var game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	root.add_child(game)
	game.story_dialogue.finish()
	check(game.sim.difficulty == "baka", "New expedition applies the selected difficulty before enemies spawn")
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	check(game.sim.living(1).all(func(unit): return is_equal_approx(unit.max_hp, float(game.sim.catalog[unit.kind].hp) * 0.6)), "Opening camp defenders use BAKA stats")
	game.queue_free()
	await process_frame
	var training = load("res://scenes/tutorial.tscn").instantiate()
	root.add_child(training)
	check(training.sim.difficulty == "hard", "Training targets keep their independent teaching balance")
	training.queue_free()
	await process_frame
	# Exercise the real menu-to-scene route, including an actual disk save.
	menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._on_new_game_pressed()
	menu._seed_input.text = "42"
	menu._on_slot_chosen(0, true)
	await process_frame
	await process_frame
	game = current_scene
	check(game.sim.difficulty == "baka" and Session.requested_difficulty == "baka", "Menu choice reaches the actual new-game scene")
	check(Saves.read_slot(0).get("difficulty") == "baka" and Saves.get_slot_summary(0).difficulty == "baka", "Automatic initial save and archive summary retain BAKA")
	Session.requested_difficulty = "hard"
	Session.pending_load_slot = 0
	change_scene_to_file("res://scenes/expedition.tscn")
	await process_frame
	await process_frame
	game = current_scene
	check(game.sim.difficulty == "baka", "Reading BAKA ignores the difficulty left over from another menu selection")
	game.story_dialogue.finish()
	game.sim.phase = "defeat"
	game.show_phase_overlay()
	game.story_dialogue.finish()
	var retry: Button
	for child in game.overlay.get_children():
		if child is Button and child.text == "重新开始": retry = child
	retry.pressed.emit()
	await process_frame
	await process_frame
	game = current_scene
	check(game.sim.difficulty == "baka" and game.sim.cards.is_empty(), "Retry resets the run while preserving its saved difficulty")
	Session.current_slot = -1
	game.queue_free()
	await process_frame
	Session.requested_difficulty = "hard"
	var ui_sound := root.get_node_or_null("UISoundManager")
	if ui_sound != null:
		for player in ui_sound.get_children():
			if player is AudioStreamPlayer: player.stop()
	# Allow the audio mixer to release the final menu-click MP3 before shutdown.
	await create_timer(0.15).timeout
	print("DIFFICULTY_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
