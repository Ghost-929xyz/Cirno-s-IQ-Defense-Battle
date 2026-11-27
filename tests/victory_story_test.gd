extends SceneTree
const Session = preload("res://scripts/autoload/session.gd")
const PortraitArt = preload("res://scripts/ui/cirno_story_art.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func key_event(code: Key, echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.echo = echo
	return event

func run() -> void:
	Session.current_slot = -1
	Session.pending_load_slot = -1
	var game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	root.add_child(game)
	game.story_dialogue.finish() # Skip opening for this gameplay fixture.
	await process_frame
	game.set_process(false)
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	game.sim.choose_base(1)
	check(not game.story_dialogue.active, "Normal opening and preparation do not play the victory story")
	game.sim.units = game.sim.units.filter(func(unit): return unit.team == 0)
	game.sim.buildings = game.sim.buildings.filter(func(building): return building.team == 0)
	game.sim.phase = "cleanup"
	game.sim.check_outcome()
	game._process(0.05)
	var story = game.story_dialogue
	story.set_process(false)
	check(game.sim.phase == "victory" and story.active, "Actual cleanup victory triggers the story before the result panel")
	check(game.overlay == null and not game.layer.visible, "Result controls and battle HUD are absent during dialogue")
	check(game.simulation_blocked() and not game.paused, "Story blocks simulation without changing the player's pause preference")
	check(story.page_index == 0 and story.text_label.visible_characters == 0, "First page starts with the typewriter unrevealed")
	var time_before: float = game.sim.elapsed
	var campaign_before: int = game.sim.campaign
	game._process(0.4)
	check(game.sim.elapsed == time_before and game.sim.campaign == campaign_before, "Story advances neither battle time nor expedition number")
	game.toggle_pause()
	game.toggle_overview()
	game.open_game_menu()
	game._unhandled_input(key_event(KEY_H))
	game.advance_wave()
	check(not game.paused and not game.tactical_overlay.visible and game.game_menu == null and game.sim.wave == 0, "Battle shortcuts and menus cannot interrupt dialogue")
	story.advance_time(0.2)
	check(story.text_label.visible_characters > 0 and story.text_label.visible_characters < story.text_label.text.length(), "Typewriter shows a partial line")
	root.push_input(key_event(KEY_SPACE, true))
	check(story.page_index == 0 and story.text_label.visible_characters < story.text_label.text.length(), "Holding a key does not skip pages")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(250, 320)
	root.push_input(click, true)
	check(story.page_index == 0 and story.text_label.visible_characters == story.text_label.text.length(), "Clicking the backdrop completes the current line rather than losing it")
	click.pressed = false
	root.push_input(click, true)
	root.push_input(key_event(KEY_SPACE))
	check(story.page_index == 1 and story.text_label.text == "那这算咱赢了两次，还是输了一次……", "Next press reaches the second approved line")
	check(story.portrait.texture.resource_path.ends_with("cirno_05_sweat.png"), "Confused line uses the awkward expression")
	game.show_phase_overlay()
	check(story.active and story.page_index == 1 and game.overlay == null, "Repeated phase refresh cannot restart the story or expose result buttons")
	story.advance_time(3.0)
	story.advance_page()
	check(story.page_index == 2 and story.portrait.texture.resource_path.ends_with("cirno_04_eyes_closed_smile.png"), "Final line uses the confident eyes-closed expression")
	var finish_count := [0]
	story.finished.connect(func(): finish_count[0] += 1)
	story.advance_time(3.0)
	root.push_input(key_event(KEY_ENTER))
	check(not story.active and game.layer.visible and is_instance_valid(game.overlay), "Final confirm restores the HUD and opens the original victory result")
	check(game.sim.phase == "victory" and game.sim.campaign == campaign_before, "Completing dialogue does not silently start another expedition")
	story.finish()
	game.show_phase_overlay()
	check(finish_count[0] == 1 and not story.active, "Completion is emitted once and the same victory is not replayed")
	var next_button: Button
	for child in game.overlay.get_children():
		if child is Button and child.text == "保留军团 · 下一场远征": next_button = child
	check(next_button != null, "Original next-expedition button remains available")
	next_button.pressed.emit()
	game._process(0.05)
	check(game.sim.phase == "prep" and story.active and game.active_story == "next_battle" and game.sim.campaign == campaign_before + 1, "Result button starts the next expedition with its two-line introduction")
	story.finish()
	game.sim.phase = "victory"
	game.paused = true
	game._process(0.05)
	story.set_process(false)
	check(story.active and story.page_index == 0, "A later expedition victory gets its own dialogue")
	story.skip_button.pressed.emit()
	check(not story.active and game.paused and game.overlay != null, "Skip opens the result while retaining an existing pause preference")
	game.sim.campaign += 1
	game.show_phase_overlay()
	story.set_process(false)
	story._input(key_event(KEY_ESCAPE))
	check(not story.active and game.overlay != null, "Escape skips the entire sequence into the result")
	game.sim.campaign += 1
	game.show_phase_overlay()
	story.set_process(false)
	game.sim.phase = "defeat"
	game.show_phase_overlay()
	check(story.active and game.active_story == "defeat" and game.overlay == null, "Leaving victory cancels that story and starts the one-line defeat")
	story.finish()
	check(not story.active and game.layer.visible and game.overlay != null, "Defeat completion restores its original result panel")
	var mask: Texture2D = PortraitArt.portrait_material().get_shader_parameter("exterior_mask")
	var mask_image := mask.get_image()
	check(mask_image.get_size() == Vector2i(623, 900) and mask_image.get_pixel(0, 0).r > 0.9, "Display mask removes the exterior white background at original resolution")
	check(mask_image.get_pixel(313, 300).r < 0.1 and mask_image.get_pixel(200, 630).r < 0.1, "Display mask preserves the body and white skirt interior")
	var saved_victory: Dictionary = game.sim.snapshot()
	saved_victory.phase = "victory"
	saved_victory.erase("story_seen")
	saved_victory.erase("pending_story")
	game.queue_free()
	await process_frame
	var restored = load("res://scenes/expedition.tscn").instantiate()
	restored.random_map_enabled = false
	check(restored.sim.restore(saved_victory), "Existing victory snapshots remain loadable")
	root.add_child(restored)
	restored.set_process(false)
	restored.story_dialogue.set_process(false)
	check(restored.story_dialogue.active and restored.overlay == null, "Restored victory enters the story safely during scene initialization")
	root.push_input(key_event(KEY_ESCAPE))
	check(not restored.story_dialogue.active and restored.overlay != null, "Restored victory can still skip into its original result panel")
	restored.queue_free()
	await process_frame
	print("VICTORY_STORY_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
