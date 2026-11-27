extends Control
## A modal dialogue in UI time. The owner suspends gameplay without changing
## the player's pause preference. Completing a page never starts another battle.
signal finished

const FONT = preload("res://assets/fonts/unifont.otf")
const PortraitArt = preload("res://scripts/ui/cirno_story_art.gd")
const TYPE_SPEED := 26.0
var active := false
var pages: Array = []
var page_index := -1
var elapsed := 0.0
var reveal_time := 0.0
var portrait: TextureRect
var dialogue_box: Panel
var speaker_label: Label
var text_label: Label
var hint_label: Label
var page_label: Label
var skip_button: Button
var heading_label: Label
var continue_text := "进入结算"

func _ready() -> void:
	size = Vector2(1180, 660)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var shade := ColorRect.new()
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){ COLOR=vec4(0.025,0.065,0.11,0.43+0.28*smoothstep(0.15,1.0,UV.y)); }"
	var backdrop := ShaderMaterial.new()
	backdrop.shader = shader
	shade.material = backdrop
	add_child(shade)
	heading_label = make_label(self, "", Vector2(46, 30), Vector2(600, 30), 17, Color("b9d8e4"))
	heading_label.add_theme_color_override("font_shadow_color", Color("102737"))
	var portrait_stage := Control.new()
	portrait_stage.size = Vector2(1180, 470)
	portrait_stage.clip_contents = true
	portrait_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait_stage)
	portrait = TextureRect.new()
	portrait.position = Vector2(347, -4)
	portrait.size = Vector2(486, 702)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_stage.add_child(portrait)
	dialogue_box = Panel.new()
	dialogue_box.position = Vector2(44, 470)
	dialogue_box.size = Vector2(1092, 160)
	dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_box.add_theme_stylebox_override("panel", box_style(Color(0.035, 0.09, 0.15, 0.96), Color("749eaf"), 10))
	add_child(dialogue_box)
	var name_plate := Panel.new()
	name_plate.position = Vector2(68, 440)
	name_plate.size = Vector2(156, 42)
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_plate.add_theme_stylebox_override("panel", box_style(Color("183f54"), Color("9fd6e6"), 7))
	add_child(name_plate)
	speaker_label = make_label(name_plate, "", Vector2(20, 4), Vector2(116, 32), 22, Color("edfbff"))
	text_label = make_label(dialogue_box, "", Vector2(36, 34), Vector2(1020, 70), 27, Color("edf5f8"))
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label = make_label(dialogue_box, "", Vector2(38, 120), Vector2(700, 24), 14, Color("9bbdcd"))
	page_label = make_label(dialogue_box, "", Vector2(928, 120), Vector2(128, 24), 14, Color("9bbdcd"))
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_button = Button.new()
	skip_button.text = "跳过剧情"
	skip_button.position = Vector2(1000, 26)
	skip_button.size = Vector2(136, 38)
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.add_theme_font_override("font", FONT)
	skip_button.add_theme_font_size_override("font_size", 16)
	skip_button.add_theme_color_override("font_color", Color("c5e0e9"))
	for state in ["normal", "hover", "pressed"]:
		skip_button.add_theme_stylebox_override(state, box_style(Color("163347") if state == "normal" else Color("28516a"), Color("557f94"), 5))
	skip_button.tooltip_text = "跳过本段剧情（Esc）"
	skip_button.pressed.connect(finish)
	add_child(skip_button)
	hide()
	set_process(false)

func box_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0.01, 0.03, 0.06, 0.3)
	box.shadow_size = 9
	return box

func make_label(parent: Node, value: String, pos: Vector2, extent: Vector2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = pos
	label.size = extent
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func start(dialogue: Array, title := "雾之湖 · 战后", next_text := "进入结算") -> bool:
	if active or dialogue.is_empty(): return false
	pages = dialogue.duplicate(true)
	page_index = 0
	elapsed = 0.0
	heading_label.text = title
	continue_text = next_text
	portrait.material = PortraitArt.portrait_material()
	active = true
	modulate.a = 0.0
	show_page()
	show()
	set_process(true)
	return true

func show_page() -> void:
	var page: Dictionary = pages[page_index]
	speaker_label.text = page.speaker
	text_label.text = page.text
	text_label.visible_characters = 0
	var portrait_path := str(page.get("portrait", ""))
	portrait.visible = not portrait_path.is_empty()
	portrait.texture = null if portrait_path.is_empty() else load(portrait_path)
	page_label.text = "%02d / %02d" % [page_index + 1, pages.size()]
	reveal_time = 0.0
	update_hint()

func _process(delta: float) -> void:
	advance_time(delta)

func advance_time(delta: float) -> void:
	if not active: return
	elapsed += delta
	reveal_time += delta
	modulate.a = clampf(elapsed / 0.24, 0.0, 1.0)
	text_label.visible_characters = mini(text_label.text.length(), floori(reveal_time * TYPE_SPEED))
	update_hint()

func update_hint() -> void:
	if text_label.visible_characters < text_label.text.length():
		hint_label.text = "点击 / 空格  显示全文"
	else:
		hint_label.text = "点击 / 空格  %s  ▸" % continue_text if page_index == pages.size() - 1 else "点击 / 空格  继续  ▸"

func advance_page() -> void:
	if not active: return
	if text_label.visible_characters < text_label.text.length():
		reveal_time = float(text_label.text.length()) / TYPE_SPEED
		text_label.visible_characters = text_label.text.length()
		update_hint()
		return
	if page_index + 1 == pages.size():
		finish()
	else:
		page_index += 1
		show_page()

func finish() -> void:
	if not active: return
	cancel()
	finished.emit()

func cancel() -> void:
	active = false
	hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if not active or not event is InputEventKey: return
	# Consume before closing, so the final Space cannot start a wave underneath.
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: advance_page()
	elif event.keycode == KEY_ESCAPE: finish()

func _gui_input(event: InputEvent) -> void:
	if not active: return
	accept_event()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance_page()
