class_name DrillSprites
extends RefCounted

var _textures: Dictionary[String, Texture2D] = {}


func person(role: String, enemy: bool) -> Texture2D:
	var key := "enemy_" + role if enemy else role
	if _textures.has(key):
		return _textures[key]
	var coat := "#527c9d" if enemy else "#b44b50"
	if not enemy and role == "archer":
		coat = "#a18859"
	if not enemy and role == "prince":
		coat = "#d74856"
	var shapes := '<path d="M-11 0 0 -5 11 0 0 5Z" fill="#213126" opacity="0.53"/>'
	shapes += '<path d="M-4 -1 -5 -16 M4 -1 5 -16" stroke="#292d2c" stroke-width="4"/>'
	shapes += '<path d="M-8 -29 8 -29 7 -12 -7 -12Z" fill="%s"/>' % coat
	shapes += '<circle cy="-33" r="6" fill="#c0c6bb"/>'
	match role:
		"spear":
			shapes += '<path d="M9 -10 13 -45" stroke="#d9c9a2" stroke-width="2"/>'
		"archer":
			shapes += '<path d="M7 -32 A9 9 0 0 1 7 -14" fill="none" stroke="#ead9ae" stroke-width="2"/>'
		"prince":
			shapes += '<path d="M11 -10V-58" stroke="#f1d38c" stroke-width="2"/>'
			shapes += '<path d="M11 -57 31 -53 11 -45Z" fill="%s"/>' % coat
	return _rasterize(key, shapes, Rect2i(-34, -64, 68, 72))


func wall(kind: String) -> Texture2D:
	if _textures.has(kind):
		return _textures[kind]
	var palette := {"wall": Color("#786047"), "stone": Color("#79776b"),
		"rock": Color("#696b60"), "store": Color("#9d7453")}
	var color: Color = palette[kind]
	var shapes := '<path d="M-32 0 0 16V-25L-32 -41Z" fill="#%s"/>' % color.darkened(0.23).to_html(false)
	shapes += '<path d="M0 16 32 0V-41L0 -25Z" fill="#%s"/>' % color.to_html(false)
	shapes += '<path d="M-32 -41 0 -57 32 -41 0 -25Z" fill="#%s"/>' % color.lightened(0.33).to_html(false)
	for i in range(1, 5):
		var offset := i / 5.0
		var a := Vector2(-32, 0).lerp(Vector2(0, 16), offset)
		var b := Vector2(0, 16).lerp(Vector2(32, 0), offset)
		shapes += '<path d="M%f %f v-41 M%f %f v-41" stroke="#554331" opacity="0.6"/>' % [a.x, a.y, b.x, b.y]
	return _rasterize(kind, shapes, Rect2i(-34, -60, 68, 80))


func selection() -> Texture2D:
	if _textures.has("selection"):
		return _textures["selection"]
	return _rasterize("selection", '<circle r="11" fill="none" stroke="#f1d38c" stroke-width="2"/>',
		Rect2i(-14, -14, 28, 28))


func _rasterize(key: String, shapes: String, bounds: Rect2i) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">%s</svg>' % [
		bounds.size.x, bounds.size.y, bounds.position.x, bounds.position.y,
		bounds.size.x, bounds.size.y, shapes]
	var image := Image.new()
	var error := image.load_svg_from_string(svg)
	if error != OK:
		push_error("Could not rasterize drill sprite: " + key)
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	return texture
