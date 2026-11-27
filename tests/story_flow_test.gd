extends SceneTree
const Story = preload("res://scripts/data/cirno_story.gd")
const Session = preload("res://scripts/autoload/session.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func spawn_game(snapshot: Dictionary = {}) -> Node:
	var game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	if not snapshot.is_empty(): check(game.sim.restore(snapshot), "Saved expedition is accepted")
	root.add_child(game)
	game.set_process(false)
	game.story_dialogue.set_process(false)
	return game

func save_copy(game: Node) -> Dictionary:
	# JSON conversion exercises the same dictionary/number representation as disk saves.
	return JSON.parse_string(JSON.stringify(game.sim.snapshot()))

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)

func run() -> void:
	Session.current_slot = -1
	Session.pending_load_slot = -1
	var game = spawn_game()
	check(game.active_story == "opening" and game.sim.phase == "cards", "A fresh game begins with the prologue before choosing cards")
	check(game.overlay == null and not game.layer.visible and game.simulation_blocked(), "Prologue blocks card controls and hides the battle HUD")
	check(game.story_dialogue.pages.size() == 5 and game.story_dialogue.speaker_label.text == "前情提要", "Opening contains one narration page and four approved dialogue pages")
	check(not game.story_dialogue.portrait.visible and game.story_dialogue.portrait.texture == null, "Narration cannot leave a stale character portrait on screen")
	var interrupted_opening := save_copy(game)
	check(interrupted_opening.pending_story == "opening" and not interrupted_opening.story_seen.has("opening"), "Unfinished opening is saved as pending rather than completed")
	game._process(1.0)
	check(game.sim.elapsed == 0 and not game.paused, "Opening pauses gameplay without setting the player's pause flag")
	game.story_dialogue.advance_time(3.0)
	game.story_dialogue.advance_page()
	check(game.story_dialogue.portrait.visible and game.story_dialogue.speaker_label.text == "琪露诺", "Dialogue pages restore the appropriate character portrait after narration")
	escape()
	check(not game.story_dialogue.active and game.overlay != null and game.card_buttons.size() == 5, "Skipping opening reveals the original card-selection screen")
	check(game.sim.story_seen.opening == 1 and game.sim.pending_story.is_empty(), "Opening completion is recorded and clears pending state")
	game.show_phase_overlay()
	check(not game.story_dialogue.active, "Refreshing the same card screen cannot replay the opening")
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	game._process(0.05)
	check(game.sim.phase == "prep" and not game.story_dialogue.active, "Opening completion leads to normal card choice and deployment")
	var legacy_prep := save_copy(game)
	legacy_prep.erase("story_seen")
	legacy_prep.erase("pending_story")
	for wave in range(1, 7):
		game.advance_wave()
		game.wave_intro.set_process(false)
		check(game.wave_intro.current_wave == wave and game.wave_intro.subtitle.text.contains(Story.WAVES[wave - 1]), "Wave %d displays its own approved character line" % wave)
		var before: float = game.sim.timer
		game._process(0.2)
		check(game.sim.timer == before and game.simulation_blocked(), "Wave %d hint suspends gameplay" % wave)
		game.wave_intro.advance(game.wave_intro.DURATION + 0.01)
	# Clear the actual assault; the final-wave timer alone no longer ends defense.
	for unit in game.sim.field_assaults(): unit.hp = 0.0
	game.sim.timer = 40.0
	game._process(0.05)
	game.story_dialogue.set_process(false)
	check(game.sim.phase == "cleanup" and game.active_story == "cleanup", "Clearing the sixth assault immediately starts the discovery scene")
	check(game.story_dialogue.pages.size() == 4 and game.overlay == null, "Discovery has four pages and does not reveal result buttons")
	var interrupted_cleanup := save_copy(game)
	game.story_dialogue.finish()
	check(game.sim.phase == "cleanup" and not game.simulation_blocked(), "Discovery completion returns to the existing cleanup battle")
	var completed_cleanup := save_copy(game)
	game.queue_free()
	await process_frame
	game = spawn_game(interrupted_opening)
	check(game.active_story == "opening" and game.story_dialogue.page_index == 0, "Reloading an unfinished opening resumes its segment from the start")
	game.queue_free()
	await process_frame
	game = spawn_game(legacy_prep)
	check(not game.story_dialogue.active and game.sim.phase == "prep", "An old preparation save is not sent back through a new-game opening")
	game.queue_free()
	await process_frame
	game = spawn_game(interrupted_cleanup)
	check(game.active_story == "cleanup" and not game.wave_intro.active, "Unfinished cleanup reloads its dialogue without replaying six wave announcements")
	game.story_dialogue.finish()
	game.show_phase_overlay()
	check(not game.story_dialogue.active, "Completed cleanup cannot immediately repeat")
	game.queue_free()
	await process_frame
	game = spawn_game(completed_cleanup)
	check(not game.story_dialogue.active and not game.simulation_blocked(), "Completed cleanup remains completed after JSON save and restore")
	game.sim.units = game.sim.units.filter(func(unit): return unit.team == 0)
	game.sim.buildings = game.sim.buildings.filter(func(building): return building.team == 0)
	game.sim.check_outcome()
	game._process(0.05)
	game.story_dialogue.set_process(false)
	check(game.active_story == "victory", "Finishing cleanup starts victory without repeating the discovery")
	game.story_dialogue.finish()
	var completed_victory := save_copy(game)
	check(game.overlay != null and game.sim.story_seen.victory == game.sim.campaign, "Completed victory is saved with the original results visible")
	game.queue_free()
	await process_frame
	game = spawn_game(completed_victory)
	check(not game.story_dialogue.active and game.overlay != null, "Reading a completed victory save shows results without repeating the scene")
	var preserved_units: Array = game.sim.living(0).map(func(unit): return unit.id)
	game.start_next_battle()
	game.story_dialogue.set_process(false)
	check(game.active_story == "next_battle" and game.story_dialogue.pages.size() == 2, "Next-expedition action plays the two-line continuation")
	check(game.sim.campaign == 2 and game.sim.living(0).map(func(unit): return unit.id) == preserved_units, "Continuation preserves the surviving army and increments the expedition once")
	var before: float = game.sim.timer
	game._process(0.5)
	check(game.sim.timer == before and game.sim.wave == 0, "Continuation cannot consume preparation time or trigger an early wave")
	var interrupted_next := save_copy(game)
	game.queue_free()
	await process_frame
	game = spawn_game(interrupted_next)
	check(game.active_story == "next_battle" and game.sim.campaign == 2, "Reloading a pending continuation does not increment the campaign again")
	game.paused = true
	game.story_dialogue.finish()
	check(game.paused and game.sim.phase == "prep" and not game.story_dialogue.active, "Continuation completion retains pause preference and returns to deployment")
	game.show_phase_overlay()
	check(not game.story_dialogue.active, "Refreshing preparation cannot repeat the continuation")
	game.paused = false
	game.sim.buildings = game.sim.buildings.filter(func(building): return building.team != 0)
	game.sim.check_outcome()
	game._process(0.05)
	game.story_dialogue.set_process(false)
	check(game.active_story == "defeat" and game.story_dialogue.pages.size() == 1, "Losing the last friendly building starts only the approved defeat line")
	check(game.story_dialogue.portrait.texture.resource_path.ends_with("cirno_07_crying.png"), "Defeat uses the crying expression")
	escape()
	check(not game.story_dialogue.active and game.overlay != null and game.sim.phase == "defeat", "Skipping defeat leads to the original retry/menu panel")
	game.queue_free()
	await process_frame
	var immediate_victory := completed_victory.duplicate(true)
	immediate_victory.story_seen.erase("cleanup")
	immediate_victory.story_seen.erase("victory")
	game = spawn_game(immediate_victory)
	check(game.active_story == "victory" and game.sim.phase == "victory", "A legacy save that already cleared every camp skips the obsolete pursuit scene")
	check(game.simulation_blocked() and not game.layer.visible, "Legacy victory still blocks battle controls during its actual result dialogue")
	game.story_dialogue.finish()
	check(not game.story_dialogue.active and game.overlay != null, "Legacy victory ends at exactly one result panel")
	game.queue_free()
	await process_frame
	var invalid := legacy_prep.duplicate(true)
	invalid.pending_story = "unknown_story"
	invalid.story_seen = []
	game = spawn_game(invalid)
	check(not game.story_dialogue.active and game.sim.pending_story.is_empty(), "Unknown optional story metadata cannot lock an older playable save")
	game.queue_free()
	await process_frame
	for episode in Story.EPISODES.values():
		for page in episode.pages:
			if page.has("portrait"):
				check(ResourceLoader.exists(page.portrait), "Dialogue portrait exists: " + page.portrait)
	print("STORY_FLOW_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
