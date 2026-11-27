extends SceneTree
const Sim = preload("res://scripts/game/rts_simulation.gd")
const Training = preload("res://scripts/game/tutorial_simulation.gd")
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

func fresh(level := "hard"):
	var sim = Sim.new()
	sim.difficulty = level
	sim.configure_terrain([])
	sim.phase = "prep"
	sim.add_building("base", 0, Vector2(40, 25))
	return sim

func run() -> void:
	Session.current_slot = -1
	Session.pending_load_slot = -1
	for level in ["hard", "baka"]:
		var sim = fresh(level)
		var sword: Dictionary = sim.add_unit("swordsman", 0, Vector2(10, 10))
		var fort: Dictionary = sim.add_building("outpost", 1, Vector2(70, 10))
		var construction: Dictionary = sim.add_building("outpost", 1, Vector2(70, 35), false)
		var original_gold: float = sim.gold
		for wave in range(0, 7):
			sim.wave = wave
			sim.phase = "prep" if wave == 0 else "defense"
			var health: float = fort.hp
			sim.hit(sword, fort, 100000.0, false)
			sim.hit(sword, construction, 100000.0, true)
			check(sim.building_protected(fort) and fort.hp == health and construction.hp == 1.0, "%s wave %d protects both finished and unfinished enemy camps" % [level, wave])
		check(sim.gold == original_gold and sword.kill_value == 0.0, "Blocked camp damage grants neither gold nor experience")
		sim.command([sword.id], "attack", sim.point(fort), int(fort.id))
		check(sword.order == "idle" and sim.message.contains("护罩"), "Ordering an early camp attack explains the shield without replacing the troop's task")
		var raider: Dictionary = sim.add_unit("swordsman", 1, Vector2(66, 25))
		raider.assault_wave = 6
		var before: float = raider.hp
		sim.hit(sword, raider, 1.0, false)
		check(raider.hp < before, "Enemy soldiers remain vulnerable while buildings are protected")
		sim.timer = 0.0
		sim.step(0.05)
		check(sim.phase == "defense" and sim.building_protected(fort), "An expired final-wave timer cannot unlock camps while the assault lives")
		check(sim.living(1).size() == 1, "The expired final timer does not spawn extra raids")
		sim.timer = 49.0
		check(not sim.is_visible(sim.point(fort)), "Remote camp starts hidden before cleanup")
		raider.hp = 0.0
		sim.step(0.05)
		check(sim.phase == "cleanup" and not sim.building_protected(fort), "Clearing the last assault unlocks cleanup immediately with time still left")
		check(sim.timer > 34.0 and sim.field_assaults().is_empty(), "Cleanup gets its own reinforcement timer without creating a new assault immediately")
		check(sim.is_visible(sim.point(fort)) and sim.is_visible(sim.point(construction)), "All remaining enemy structures, including construction sites, are revealed")
		sim.update_visibility()
		check(sim.is_visible(sim.point(fort)), "Cleanup structure vision persists across ordinary fog updates")
		var saved: Dictionary = JSON.parse_string(JSON.stringify(sim.snapshot()))
		var restored = Sim.new()
		check(restored.restore(saved) and restored.phase == "cleanup" and not restored.building_protected(restored.entity(fort.id)), "Cleanup unlock survives save and restore")
		check(restored.is_visible(restored.point(restored.entity(fort.id))), "Restoring cleanup also restores building vision without replaying a reveal event")
		sim.hit(sword, fort, 100000.0, false)
		check(fort.hp == 0.0, "Unlocked camp can actually be destroyed")
		sim.check_outcome()
		check(sim.phase == "cleanup", "A remaining enemy construction site still blocks victory")
		sim.hit(sword, construction, 100000.0, false)
		sim.check_outcome()
		check(sim.phase == "victory", "Victory follows only after unlocked structures and enemy forces are gone")
	var sim = fresh()
	var house: Dictionary = sim.add_building("house", -1, Vector2(65, 25))
	var occupant: Dictionary = sim.add_unit("archer", 1, Vector2(63, 25))
	check(sim.garrison(occupant, house), "Enemy can occupy a neutral house")
	occupant.assault_wave = 6
	sim.wave = 6
	sim.phase = "defense"
	sim.timer = 50.0
	sim.check_outcome()
	check(sim.phase == "cleanup" and not sim.building_protected(house) and house.hp > 0, "A wave troop in a protected house cannot deadlock the final-wave unlock")
	sim = fresh()
	sim.wave = 6
	sim.phase = "defense"
	var raider: Dictionary = sim.add_unit("swordsman", 1, Vector2(70, 25))
	raider.assault_wave = 6
	var saved_defense: Dictionary = JSON.parse_string(JSON.stringify(sim.snapshot()))
	var restored = Sim.new()
	check(restored.restore(saved_defense) and restored.phase == "defense", "Unfinished sixth-wave saves remain in defense")
	var training = Training.new()
	var practice: Dictionary = training.add_building("outpost", 1, Vector2(50, 25))
	check(not training.building_protected(practice), "One-wave teaching targets remain destructible")
	var game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	root.add_child(game)
	game.set_process(false)
	game.story_dialogue.finish()
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	game.sim.units = game.sim.units.filter(func(unit): return unit.team == 0)
	game.sim.wave = 6
	game.last_wave_seen = 6
	game.sim.phase = "defense"
	game.last_phase = "defense"
	game.sim.timer = 40.0
	game._process(0.05)
	game.story_dialogue.set_process(false)
	check(game.active_story == "cleanup" and game.sim.phase == "cleanup", "The real game enters discovery as soon as the sixth-wave field is clear")
	check(game.sim.cleanup_targets().size() >= 2 and game.overlay == null, "Protected forts survive until discovery and prevent an immediate victory panel")
	game.story_dialogue.finish()
	check(not game.story_dialogue.active and game.sim.phase == "cleanup", "Discovery returns to a real cleanup battle instead of chaining directly to victory")
	check(game.cleanup_focus_campaign == game.sim.campaign and game.cleanup_focus_id != -1, "Finishing discovery automatically focuses a surviving enemy structure")
	check(game.wave_button.text.contains("定位") and not game.wave_button.disabled, "The former wave button now offers target navigation")
	var first_target: int = game.cleanup_focus_id
	game.zoom = game.minimum_zoom()
	game.advance_wave()
	check(game.cleanup_focus_id != first_target and game.sim.wave == 6, "Space cycles cleanup targets without creating another wave")
	check(game.zoom >= game.CELL, "Cleanup navigation zooms in from the full-map view so locating a target is visible")
	for building in game.sim.cleanup_targets(): building.hp = 0.0
	game.sim.units = game.sim.living(0)
	game._process(0.05)
	game.story_dialogue.set_process(false)
	check(game.active_story == "victory", "Destroying the real cleanup targets finally triggers victory dialogue")
	game.queue_free()
	await process_frame
	print("FINAL_WAVE_CLEANUP_TEST checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
