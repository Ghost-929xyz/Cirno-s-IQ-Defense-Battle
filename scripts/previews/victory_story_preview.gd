extends Node
## Run scenes/previews/victory_story.tscn to inspect the actual victory flow.
const Session = preload("res://scripts/autoload/session.gd")

func _ready() -> void:
	# The preview must never read or overwrite a player's save slot.
	Session.current_slot = -1
	Session.pending_load_slot = -1
	var game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	add_child(game)
	game.story_dialogue.finish()
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	game.sim.choose_base(1)
	game.sim.wave = 6
	game.last_wave_seen = 6
	game.sim.units = game.sim.units.filter(func(unit): return unit.team == 0)
	game.sim.buildings = game.sim.buildings.filter(func(building): return building.team == 0)
	game.sim.add_unit("swordsman", 0, Vector2(37, 25))
	game.sim.add_unit("archer", 0, Vector2(40, 27))
	game.sim.add_unit("archer", 0, Vector2(42, 26))
	game.sim.phase = "cleanup"
	game.sim.story_seen["cleanup"] = game.sim.campaign
	game.sim.check_outcome()
	game.sim.update_visibility()
	# The preview represents a cleared battlefield; avoid a small explored patch
	# surrounded by black fog obscuring the composition being reviewed.
	for cell in game.sim.WIDTH * game.sim.HEIGHT:
		game.sim.explored_cells[cell] = true
	game.sim.visibility_revision += 1
	game.center_camera(Vector2(40, 25))
