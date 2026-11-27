extends Node
## Standalone gallery for reviewing actual story triggers without save files.
const Session = preload("res://scripts/autoload/session.gd")
const Menu = preload("res://scripts/ui/frost_menu.gd")
var game: Node
var menu: Control
var back_button: Button

func _ready() -> void:
	Session.current_slot = -1
	Session.pending_load_slot = -1
	var ui := CanvasLayer.new()
	ui.layer = 100
	add_child(ui)
	menu = Control.new()
	menu.size = Vector2(1180, 660)
	ui.add_child(menu)
	var background := ColorRect.new()
	background.color = Color("0d2030")
	background.size = menu.size
	menu.add_child(background)
	Menu.label(menu, "雾之湖 · 剧情预览", Vector2(210, 60), Vector2(760, 44), 30, Color("effbff"))
	Menu.label(menu, "选择一段剧情，点击或按空格继续。", Vector2(212, 111), Vector2(760, 32), 18)
	var episodes := [["开场前情", "opening"], ["清剿发现", "cleanup"], ["胜利结算", "victory"], ["失败结算", "defeat"], ["下一场远征", "next_battle"]]
	for index in episodes.size():
		Menu.button(menu, episodes[index][0], Vector2(210, 182 + index * 65), Vector2(345, 48), open_segment.bind(episodes[index][1]))
	for wave in range(1, 7):
		Menu.button(menu, "第 %d 波 · 来袭短句" % wave, Vector2(625, 182 + (wave - 1) * 65), Vector2(345, 48), open_segment.bind("wave_%d" % wave))
	back_button = Menu.button(ui, "返回预览列表", Vector2(46, 78), Vector2(178, 36), return_to_gallery)
	back_button.hide()

func return_to_gallery() -> void:
	if is_instance_valid(game):
		game.story_dialogue.cancel()
		game.hide()
		game.set_process(false)
		game.queue_free()
	game = null
	back_button.hide()
	menu.show()

func open_segment(segment: String) -> void:
	if is_instance_valid(game): return_to_gallery()
	menu.hide()
	back_button.show()
	game = load("res://scenes/expedition.tscn").instantiate()
	game.random_map_enabled = false
	add_child(game)
	if segment == "opening": return
	game.story_dialogue.finish()
	game.pick_card("supplies")
	game.pick_card("mana")
	game.confirm_opening_cards()
	game.sim.update_visibility()
	for cell in game.sim.WIDTH * game.sim.HEIGHT: game.sim.explored_cells[cell] = true
	game.sim.visibility_revision += 1
	game.center_camera(Vector2(40, 25))
	if segment.begins_with("wave_"):
		var wave := int(segment.trim_prefix("wave_"))
		for index in wave: game.sim.start_wave()
		game.last_wave_seen = wave - 1
		game.observe_waves()
		game.refresh_ui()
		return
	game.sim.wave = 6
	game.last_wave_seen = 6
	match segment:
		"cleanup":
			game.sim.phase = "cleanup"
		"victory":
			game.sim.units = game.sim.units.filter(func(unit): return unit.team == 0)
			game.sim.buildings = game.sim.buildings.filter(func(building): return building.team == 0)
			game.sim.story_seen["cleanup"] = game.sim.campaign
			game.sim.phase = "cleanup"
			game.sim.check_outcome()
		"defeat":
			game.sim.buildings = game.sim.buildings.filter(func(building): return building.team != 0)
			game.sim.check_outcome()
		"next_battle":
			game.sim.phase = "victory"
			game.start_next_battle()
	game.show_phase_overlay()
