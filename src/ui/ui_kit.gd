class_name UiKit
extends RefCounted
## Sandstone-and-gold UI look: styles and small vector icons drawn in code.

const INK := Color("5a3418")
const CREAM := Color("f6e9cf")
const GOLD := Color("ffc83d")
const BORDER := Color("8a5a2b")
const SAND := Color("e3bd7a")
const SLATE := Color("3b4562")


static func style(bg: Color, border: Color, radius := 12, width := 3, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	if shadow > 0:
		s.shadow_color = Color(0.2, 0.1, 0.0, 0.45)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 3)
	return s


# ------------------------------------------------------------------ 3D-looking plates
# Plates are drawn once into small textures (bevel, trim, gloss, grain) and used as 9-slice
# style boxes, so buttons and panels look like carved stone and gold instead of flat colour.

const PLATE_SIZE := 96
const PLATE_MARGIN := 30
const PLATES := {
	"stone": ["dcbf8c", "b99058", "4a2c14", "f0d894", 0.05],
	"gold": ["ffe58a", "f0a52a", "6b3d12", "fff3c0", 0.0],
	"sand": ["f7e2ae", "dcb878", "6b4220", "fff0c8", 0.03],
	"slate": ["5d6a94", "343d5c", "1f2540", "f1dfb8", 0.0],
	"dark": ["5a3a26", "36200f", "1d0f06", "a9742f", 0.02],
	"green": ["9ae884", "3f9a2a", "1d5e26", "dcffd0", 0.0],
	"red": ["ff8f80", "c93030", "5e1010", "ffd0c8", 0.0],
	"parchment": ["f9e9bf", "e6cb8c", "6b4220", "c79a4e", 0.04],
}
static var _plate_cache := {}


static func _rrect_sdf(x: float, y: float, r: float) -> float:
	var half := PLATE_SIZE / 2.0 - 1.0
	var qx := absf(x - PLATE_SIZE / 2.0) - (half - r)
	var qy := absf(y - PLATE_SIZE / 2.0) - (half - r)
	return Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - r


static func _plate_texture(top: Color, bottom: Color, edge: Color, trim: Color, grain: float, radius: float) -> ImageTexture:
	var img := Image.create(PLATE_SIZE, PLATE_SIZE, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.22
	var light := Vector2(-0.6, -0.8)
	for y in PLATE_SIZE:
		for x in PLATE_SIZE:
			var px := x + 0.5
			var py := y + 0.5
			var d := _rrect_sdf(px, py, radius)
			if d > 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var alpha := clampf(0.5 - d, 0.0, 1.0)
			var depth := -d
			var n := Vector2(_rrect_sdf(px + 1, py, radius) - _rrect_sdf(px - 1, py, radius), _rrect_sdf(px, py + 1, radius) - _rrect_sdf(px, py - 1, radius))
			n = n.normalized() if n.length() > 0.001 else Vector2.ZERO
			var facing := n.dot(light)
			var col := Models.soft(top.lerp(bottom, clampf(py / PLATE_SIZE, 0.0, 1.0)), 0.8)
			if grain > 0.0:
				col = col.lightened(noise.get_noise_2d(px, py) * grain)
			if depth < 3.0:
				col = Models.soft(edge, 0.8)
			elif depth < 5.5:
				col = Models.soft(trim, 0.85).lightened(0.15 * maxf(facing, 0.0)).darkened(0.25 * maxf(-facing, 0.0))
			elif depth < 11.0:
				var k := 1.0 - (depth - 5.5) / 5.5
				col = col.lightened(0.28 * k * maxf(facing, 0.0)).darkened(0.34 * k * maxf(-facing, 0.0))
			elif py < PLATE_SIZE * 0.5:
				col = col.lightened(0.09 * (1.0 - py / (PLATE_SIZE * 0.5)))
			col.a = alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


## A bevelled, trimmed plate as a 9-slice style box. `kind` is a key of PLATES, or "tint" with a colour.
static func plate(kind: String, radius := 24.0, tint := Color.WHITE) -> StyleBoxTexture:
	var key := "%s_%d_%s" % [kind, int(radius), tint.to_html()]
	if not _plate_cache.has(key):
		var spec: Array
		if kind == "tint":
			spec = [tint.lightened(0.3).to_html(false), tint.darkened(0.2).to_html(false), tint.darkened(0.65).to_html(false), tint.lightened(0.55).to_html(false), 0.03]
		else:
			spec = PLATES[kind]
		_plate_cache[key] = _plate_texture(Color(spec[0]), Color(spec[1]), Color(spec[2]), Color(spec[3]), float(spec[4]), radius)
	var sb := StyleBoxTexture.new()
	sb.texture = _plate_cache[key]
	sb.set_texture_margin_all(PLATE_MARGIN)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## A dark translucent strip, like the top bar in a strategy-game HUD.
static func glass(radius := 12, alpha := 0.62) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.13, 0.12, alpha)
	sb.set_corner_radius_all(radius)
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## The bottom nav: a light parchment bar with a thin tan top edge.
static func nav_bar() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ecdcb8")
	sb.border_width_top = 4
	sb.border_color = Color("c4a56c")
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, -3)
	return sb


static func plate_shaded(kind: String, shade: Color, radius := 24.0) -> StyleBoxTexture:
	var sb := plate(kind, radius)
	sb.modulate_color = shade
	return sb


static func sand_button(b: Button, font := 22, active := false) -> void:
	var kind := "gold" if active else "sand"
	b.add_theme_stylebox_override("normal", plate(kind, 22.0))
	b.add_theme_stylebox_override("hover", plate_shaded(kind, Color(1.06, 1.06, 1.06), 22.0))
	b.add_theme_stylebox_override("pressed", plate_shaded(kind, Color(0.82, 0.78, 0.74), 22.0))
	b.add_theme_stylebox_override("disabled", plate_shaded(kind, Color(0.7, 0.7, 0.7, 0.9), 22.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color("7c6a4c"))
	b.add_theme_font_size_override("font_size", font)


static func outline_label(l: Label, size: int, color := Color.WHITE) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))


## An icon. The ones in ICONS_3D are small 3D models rendered once on a transparent background;
## the rest ("plus") are drawn as vectors.
class Icon extends Control:
	const ICONS_3D := []
	const ICONS_PNG := ["hero", "shop", "map", "towers", "battle", "coin", "scroll", "dust"]  # flat cream-and-brown icons in assets/ui
	var kind := "coin"
	var _view: SubViewport
	var _tex: TextureRect

	func _init(k := "coin", px := 40) -> void:
		kind = k
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		_rebuild()

	func set_kind(k: String) -> void:
		kind = k
		_rebuild()
		queue_redraw()

	func _rebuild() -> void:
		if _view:
			_view.queue_free()
			_tex.queue_free()
			_view = null
		if ICONS_PNG.has(kind):
			_view = SubViewport.new()  # unused placeholder so the next rebuild frees the texture node
			_tex = TextureRect.new()
			_tex.texture = load("res://assets/ui/icon_%s.png" % {"dust": "sundust", "hero": "hero_line", "shop": "shop_line", "map": "map_line", "towers": "towers_line", "battle": "battle_line"}.get(kind, kind))
			_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
			_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_view)
			add_child(_tex)
			return
		if not ICONS_3D.has(kind):
			return
		_view = SubViewport.new()
		_view.size = Vector2i(192, 192)
		_view.own_world_3d = true
		_view.transparent_bg = true
		_view.msaa_3d = Viewport.MSAA_4X
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 1.75
		cam.position = Vector3(0, 0.55, 2.6)
		cam.rotation_degrees = Vector3(-12, 0, 0)
		_view.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, -30, 0)
		sun.light_energy = 1.1
		_view.add_child(sun)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1, 0.96, 0.9)
		env.ambient_light_energy = 0.55
		var we := WorldEnvironment.new()
		we.environment = env
		_view.add_child(we)
		_view.add_child(Models.icon_model(kind))
		add_child(_view)
		_tex = TextureRect.new()
		_tex.texture = _view.get_texture()
		_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_SCALE
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tex)

	func _draw() -> void:
		if ICONS_PNG.has(kind) or ICONS_3D.has(kind):
			return
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 1.0
		match kind:
			"coin":
				draw_circle(c, r, Color("9a5f10"))
				draw_circle(c, r - 2.5, Color("ffc83d"))
				draw_circle(c, r * 0.55, Color("ffe27a"))
				draw_arc(c, r * 0.55, 0, TAU, 20, Color("c98a1a"), 2.0)
			"scroll":
				var w := r * 1.35
				draw_rect(Rect2(c.x - w * 0.5, c.y - r * 0.6, w, r * 1.2), Color("f7e8bd"))
				draw_rect(Rect2(c.x - w * 0.5, c.y - r * 0.6, w, r * 1.2), Color("8a5a2b"), false, 2.0)
				draw_rect(Rect2(c.x - r, c.y - r * 0.8, r * 2.0, r * 0.4), Color("d9a94e"))
				draw_rect(Rect2(c.x - r, c.y + r * 0.4, r * 2.0, r * 0.4), Color("d9a94e"))
				draw_line(Vector2(c.x - w * 0.3, c.y - r * 0.1), Vector2(c.x + w * 0.3, c.y - r * 0.1), Color("b23a2e"), 2.5)
				draw_line(Vector2(c.x - w * 0.3, c.y + r * 0.15), Vector2(c.x + w * 0.1, c.y + r * 0.15), Color("b23a2e"), 2.5)
			"dust":
				var pts := PackedVector2Array()
				for i in 8:
					var rr := r if i % 2 == 0 else r * 0.38
					var a := -PI / 2.0 + i * PI / 4.0
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(pts, Color("c58cff"))
				pts.append(pts[0])
				draw_polyline(pts, Color("6a2fb0"), 2.0)
			"dice":
				var s := r * 1.7
				var rect := Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s))
				draw_style_box(UiKit.style(Color("fffaf0"), Color("6b3d12"), int(s * 0.22), 3), rect)
				for p in [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]]:
					draw_circle(c + Vector2(p[0], p[1]) * s * 0.25, s * 0.09, Color("a8362e"))
			"cube":
				# a white isometric die with soft shaded faces, like the big round roll button
				var k := r * 0.95
				var top := c + Vector2(0, -k)
				var ur := c + Vector2(k * 0.87, -k * 0.5)
				var lr := c + Vector2(k * 0.87, k * 0.5)
				var bot := c + Vector2(0, k)
				var ll := c + Vector2(-k * 0.87, k * 0.5)
				var ul := c + Vector2(-k * 0.87, -k * 0.5)
				draw_colored_polygon(PackedVector2Array([top, ur, c, ul]), Color("ffffff"))
				draw_colored_polygon(PackedVector2Array([ul, c, bot, ll]), Color("f1e4dc"))
				draw_colored_polygon(PackedVector2Array([c, ur, lr, bot]), Color("e2cfc4"))
				var edge := Color("9b6b3a")
				for seg in [[top, ur], [ur, lr], [lr, bot], [bot, ll], [ll, ul], [ul, top], [ul, c], [ur, c], [c, bot]]:
					draw_line(seg[0], seg[1], edge, 3.0, true)
				for corner in [top, ur, lr, bot, ll, ul, c]:
					draw_circle(corner, 1.5, edge)  # round off the joints
				var pip := Color("b8412a")
				var pr := k * 0.1
				draw_circle(c + Vector2(0, -k * 0.5), pr, pip)                                   # top: 1
				for q in [-1.0, 1.0]:                                                           # left: 2
					draw_circle(c + Vector2(-k * 0.435 + q * k * 0.2, k * 0.25 + q * k * 0.12), pr, pip)
				for q in [-1.0, 0.0, 1.0]:                                                      # right: 3
					draw_circle(c + Vector2(k * 0.435 + q * k * 0.22, k * 0.25 - q * k * 0.13), pr, pip)
			"heart":
				var hc := Color("f4f0ea")
				draw_circle(c + Vector2(-r * 0.34, -r * 0.2), r * 0.42, hc)
				draw_circle(c + Vector2(r * 0.34, -r * 0.2), r * 0.42, hc)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.74, -r * 0.05), c + Vector2(r * 0.74, -r * 0.05), c + Vector2(0, r * 0.85)]), hc)
			"skull":
				var sc := Color("f4f0ea")
				draw_circle(c + Vector2(0, -r * 0.12), r * 0.72, sc)
				draw_rect(Rect2(c.x - r * 0.4, c.y + r * 0.3, r * 0.8, r * 0.55), sc)
				draw_circle(c + Vector2(-r * 0.3, -r * 0.05), r * 0.2, Color("2a3a44"))
				draw_circle(c + Vector2(r * 0.3, -r * 0.05), r * 0.2, Color("2a3a44"))
				draw_rect(Rect2(c.x - r * 0.08, c.y + r * 0.18, r * 0.16, r * 0.2), Color("2a3a44"))
			"bolt":
				var bp := PackedVector2Array([c + Vector2(r * 0.15, -r), c + Vector2(-r * 0.6, r * 0.1), c + Vector2(-r * 0.05, r * 0.1), c + Vector2(-r * 0.2, r), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)])
				draw_colored_polygon(bp, Color("ffe14a"))
				bp.append(bp[0])
				draw_polyline(bp, Color("a8731a"), 1.5)
			"hero":
				var pts := PackedVector2Array()
				for i in 13:
					var a := PI + i * PI / 12.0
					pts.append(c + Vector2(cos(a) * r * 0.85, sin(a) * r * 0.85 + r * 0.25))
				draw_colored_polygon(pts, Color("d7dbe3"))
				draw_polyline(pts, UiKit.INK, 2.5)
				draw_rect(Rect2(c.x - r * 0.85, c.y + r * 0.2, r * 1.7, r * 0.3), Color("b23a2e"))
				draw_line(Vector2(c.x, c.y - r * 0.6), Vector2(c.x, c.y), UiKit.INK, 2.5)
			"map":
				var a := PackedVector2Array([c + Vector2(-r, -r * 0.7), c + Vector2(-r * 0.35, -r * 0.9), c + Vector2(-r * 0.35, r * 0.7), c + Vector2(-r, r * 0.9)])
				var b := PackedVector2Array([c + Vector2(-r * 0.35, -r * 0.9), c + Vector2(r * 0.35, -r * 0.7), c + Vector2(r * 0.35, r * 0.9), c + Vector2(-r * 0.35, r * 0.7)])
				var d := PackedVector2Array([c + Vector2(r * 0.35, -r * 0.7), c + Vector2(r, -r * 0.9), c + Vector2(r, r * 0.7), c + Vector2(r * 0.35, r * 0.9)])
				draw_colored_polygon(a, Color("f7e8bd"))
				draw_colored_polygon(b, Color("ecd9a0"))
				draw_colored_polygon(d, Color("f7e8bd"))
				for poly in [a, b, d]:
					var closed: PackedVector2Array = poly.duplicate()
					closed.append(poly[0])
					draw_polyline(closed, UiKit.INK, 2.0)
				draw_line(c + Vector2(-r * 0.6, r * 0.3), c + Vector2(r * 0.7, -r * 0.3), Color("b23a2e"), 2.5)
			"board":
				var top := PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r, -r * 0.2), c + Vector2(0, r * 0.5), c + Vector2(-r, -r * 0.2)])
				draw_colored_polygon(top, Color("8ec06c"))
				var closed2: PackedVector2Array = top.duplicate()
				closed2.append(top[0])
				draw_polyline(closed2, UiKit.INK, 2.5)
				draw_line(c + Vector2(-r, r * 0.1), c + Vector2(0, r * 0.8), UiKit.INK, 2.5)
				draw_line(c + Vector2(0, r * 0.8), c + Vector2(r, r * 0.1), UiKit.INK, 2.5)
			"plus":
				draw_line(c + Vector2(-r * 0.6, 0), c + Vector2(r * 0.6, 0), Color.WHITE, 3.5)
				draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, r * 0.6), Color.WHITE, 3.5)
