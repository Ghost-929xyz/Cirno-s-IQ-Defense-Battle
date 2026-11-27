extends RefCounted
## These portraits share the same outline. Mask only white connected to the
## image border; white inside the wings and dress must remain opaque.
const SOURCE := "res://assets/portraits/cirno/normal/cirno_01_smile.png"
const MASK_SHADER := """
shader_type canvas_item;
uniform sampler2D exterior_mask : filter_linear, repeat_disable;
void fragment() {
	COLOR.a *= 1.0 - texture(exterior_mask, UV).r;
}
"""
static var _mask: ImageTexture
static var _material: ShaderMaterial

static func portrait_material() -> ShaderMaterial:
	if _material != null: return _material
	var source: Texture2D = load(SOURCE)
	var image := source.get_image()
	image.convert(Image.FORMAT_RGBA8)
	var width := image.get_width()
	var height := image.get_height()
	var count := width * height
	var pixels := image.get_data()
	var exterior := PackedByteArray()
	exterior.resize(count)
	var visited := PackedByteArray()
	visited.resize(count)
	var queue := PackedInt32Array()
	queue.resize(count)
	var tail := 0
	# Seed every border, including disconnected gaps at the bottom of the image.
	for index in count:
		if index >= width and index < count - width and index % width not in [0, width - 1]: continue
		visited[index] = 1
		var offset := index * 4
		if mini(pixels[offset], mini(pixels[offset + 1], pixels[offset + 2])) >= 245:
			exterior[index] = 255
			queue[tail] = index
			tail += 1
	var head := 0
	while head < tail:
		var index := queue[head]
		head += 1
		for neighbor in [index - width, index + width, index - 1, index + 1]:
			if neighbor < 0 or neighbor >= count: continue
			if absi(neighbor - index) == 1 and neighbor / width != index / width: continue
			if visited[neighbor]: continue
			visited[neighbor] = 1
			var offset: int = neighbor * 4
			if mini(pixels[offset], mini(pixels[offset + 1], pixels[offset + 2])) < 245: continue
			exterior[neighbor] = 255
			queue[tail] = neighbor
			tail += 1
	_mask = ImageTexture.create_from_image(Image.create_from_data(width, height, false, Image.FORMAT_R8, exterior))
	var shader := Shader.new()
	shader.code = MASK_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("exterior_mask", _mask)
	return _material
