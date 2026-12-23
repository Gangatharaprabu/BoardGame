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


static func sand_button(b: Button, font := 22, active := false) -> void:
	var base := Color("ffe08a") if active else Color("f2d9a0")
	var edge := Color("a8362e") if active else BORDER
	b.add_theme_stylebox_override("normal", style(base, edge, 14, 3, 4))
	b.add_theme_stylebox_override("hover", style(base.lightened(0.08), edge, 14, 3, 4))
	b.add_theme_stylebox_override("pressed", style(base.darkened(0.12), edge, 14, 3, 0))
	b.add_theme_stylebox_override("disabled", style(Color("cdbd98"), Color("8c7a5c"), 14, 3, 0))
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


## A vector icon: coin, scroll, dust, dice, hero, map, board.
class Icon extends Control:
	var kind := "coin"

	func _init(k := "coin", px := 40) -> void:
		kind = k
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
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
