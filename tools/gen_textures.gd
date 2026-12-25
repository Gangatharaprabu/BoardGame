extends SceneTree
## Bakes the painted surface textures (colour + relief map) into assets/tex/*.png.
## Run once after changing a texture, then re-import:
##   godot --headless --path . -s tools/gen_textures.gd
## Every texture tiles seamlessly. "neutral" ones are light grey detail that gets tinted by the material colour;
## the others carry their own colours (painted pottery, bricks, feathers).

const N := 256
var _noise: Array = []


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/tex")
	for i in 4:
		var f := FastNoiseLite.new()
		f.seed = 11 + i * 7
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		f.fractal_type = FastNoiseLite.FRACTAL_FBM
		f.fractal_octaves = 4
		f.frequency = 0.02
		_noise.append(f.get_seamless_image(N, N, false, 0.2, 1.0))
	var kinds := ["skin", "clay", "pot", "weave", "brick", "sandstone", "bronze", "scales", "wood", "leather", "feather", "fur", "petal", "ice", "stone"]
	for k in kinds:
		_bake(k)
	print("textures written: ", kinds.size())
	quit()


## Seamless noise: each channel is one seamless image, tiled a whole number of times for finer detail.
func _n(i: int, u: float, v: float, freq: float) -> float:
	var k := maxi(1, int(round(freq / 5.0)))
	return _nn(i, u, v, k, k)


func _nn(i: int, u: float, v: float, ku: int, kv: int) -> float:
	var img: Image = _noise[i]
	var x := fposmod(u * ku, 1.0) * (N - 1)
	var y := fposmod(v * kv, 1.0) * (N - 1)
	var x0 := int(x)
	var y0 := int(y)
	var fx := x - x0
	var fy := y - y0
	var x1 := (x0 + 1) % N
	var y1 := (y0 + 1) % N
	var a := lerpf(img.get_pixel(x0, y0).r, img.get_pixel(x1, y0).r, fx)
	var b := lerpf(img.get_pixel(x0, y1).r, img.get_pixel(x1, y1).r, fx)
	return lerpf(a, b, fy)


func _bake(kind: String) -> void:
	var col := Image.create(N, N, false, Image.FORMAT_RGB8)
	var hei := PackedFloat32Array()
	hei.resize(N * N)
	for y in N:
		for x in N:
			var u := float(x) / N
			var v := float(y) / N
			var r := _px(kind, u, v)
			col.set_pixel(x, y, r[0])
			hei[y * N + x] = r[1]
	col.save_png("res://assets/tex/%s.png" % kind)
	var nrm := Image.create(N, N, false, Image.FORMAT_RGB8)
	var strength := 3.0
	for y in N:
		for x in N:
			var l: float = hei[y * N + (x - 1 + N) % N]
			var rr: float = hei[y * N + (x + 1) % N]
			var d: float = hei[((y - 1 + N) % N) * N + x]
			var uu: float = hei[((y + 1) % N) * N + x]
			var nv := Vector3((l - rr) * strength, (d - uu) * strength, 1.0).normalized()
			nrm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	nrm.save_png("res://assets/tex/%s_n.png" % kind)


## Returns [colour, height] for a pixel at (u, v) in 0..1.
func _px(kind: String, u: float, v: float) -> Array:
	var c := Color.WHITE
	var h := 0.5
	match kind:
		"skin":
			var m := _n(0, u, v, 6.0)
			var pores := _n(1, u, v, 60.0)
			var g := 0.86 + 0.1 * m - 0.05 * pores
			c = Color(g, g * 0.97, g * 0.95)
			h = 0.5 + 0.1 * pores
		"clay":
			var m := _n(0, u, v, 5.0)
			var grain := _n(1, u, v, 48.0)
			var g := 0.78 + 0.16 * m - 0.07 * grain
			var streak := _nn(2, u, v, 1, 3)
			g += (streak - 0.5) * 0.1
			c = Color(g, g * 0.95, g * 0.9)
			h = 0.5 + 0.3 * grain
		"pot":
			# painted Harappan pottery: red slip, black and cream bands, pipal leaves, dots and fish-scale rows.
			var base := Color("c4602c")
			var m := _n(0, u, v, 6.0)
			var grain := _n(1, u, v, 50.0)
			c = base.lerp(Color("a84a1e"), m * 0.55)
			c = c.darkened(0.08 * grain)
			var black := Color("2a1410")
			var cream := Color("f0dcb0")
			# horizontal bands (v runs up the pot)
			if (v > 0.30 and v < 0.34) or (v > 0.64 and v < 0.67):
				c = black
			elif (v > 0.345 and v < 0.355) or (v > 0.625 and v < 0.635):
				c = cream
			# fish-scale rows between the black bands
			if v > 0.36 and v < 0.62:
				var cell := 1.0 / 16.0
				var cx := fposmod(u * 16.0 + (0.5 if int(v / (cell * 0.7)) % 2 == 1 else 0.0), 1.0) - 0.5
				var cy := fposmod(v / (cell * 0.7), 1.0)
				if absf(Vector2(cx, cy - 1.0).length() - 0.55) < 0.07:
					c = black
				elif Vector2(cx, cy - 1.0).length() < 0.5 and Vector2(cx, cy - 1.0).length() > 0.4:
					c = cream
			# row of pipal leaves above the upper band
			if v > 0.70 and v < 0.84:
				var lu := fposmod(u * 8.0, 1.0) - 0.5
				var lv := (v - 0.77) / 0.07
				var leaf := absf(lu) * 2.4 + lv * lv * 0.9
				if leaf < 0.7 and lv > -1.0:
					c = black
				if absf(lu) < 0.02 and lv > -1.0 and lv < 1.0:
					c = cream
			# dots near the rim
			if v > 0.88 and v < 0.93:
				var du := fposmod(u * 24.0, 1.0) - 0.5
				var dv := (v - 0.905) / 0.025
				if du * du + dv * dv * 0.3 < 0.14:
					c = black
			h = 0.5 + 0.3 * grain
		"weave":
			var thread := 0.5 + 0.5 * sin(u * TAU * 40.0) * sin(v * TAU * 40.0)
			var wob := _n(0, u, v, 12.0)
			var g := 0.72 + 0.2 * thread + 0.08 * wob
			c = Color(g, g * 0.99, g * 0.96)
			h = thread
		"brick":
			# fired Indus bricks in a running bond, ratio about 4:2:1
			var rows := 8.0
			var ry := v * rows
			var row := int(ry)
			var by := fposmod(ry, 1.0)
			var bx := fposmod(u * 4.0 + (0.5 if row % 2 == 1 else 0.0), 1.0)
			var m := _n(0, u, v, 9.0)
			var grain := _n(1, u, v, 40.0)
			var tone := 0.55 + 0.35 * _n(2, floor(u * 4.0 + (0.5 if row % 2 == 1 else 0.0)) / 4.0, float(row) / rows, 3.0)
			c = Color("c8693a").lerp(Color("8a3f22"), tone - 0.3)
			c = c.darkened(0.12 * grain)
			var joint: bool = by < 0.09 or bx < 0.035 or bx > 0.965
			if joint:
				c = Color("d6c29a").darkened(0.15 * m)
				h = 0.1
			else:
				h = 0.6 + 0.3 * grain
				# softly rounded edges
				h -= 0.25 * maxf(0.0, 1.0 - minf(by - 0.09, 0.2) / 0.2) * 0.0
		"sandstone":
			var layer := _nn(0, u, v, 1, 1)
			var strata := 0.5 + 0.5 * sin(v * TAU * 7.0 + layer * 5.0)
			var grain := _n(1, u, v, 50.0)
			var g := 0.8 + 0.12 * strata - 0.1 * grain
			c = Color(g, g * 0.96, g * 0.88)
			h = 0.45 + 0.3 * strata + 0.2 * grain
		"bronze":
			var brush := _nn(0, u, v, 1, 8)
			var patina := smoothstep(0.55, 0.75, _n(1, u, v, 7.0))
			var base := Color("c58a3c").lerp(Color("8a5a24"), brush * 0.5)
			c = base.lerp(Color("4a9a88"), patina * 0.55)
			h = 0.5 + 0.25 * brush - 0.2 * patina
		"scales":
			# staggered round-edged scales, lighter in the middle, dark at the edges
			var rows := 12.0
			var ry := v * rows
			var row := int(ry)
			var sx := fposmod(u * 12.0 + (0.5 if row % 2 == 1 else 0.0), 1.0) - 0.5
			var sy := fposmod(ry, 1.0)
			var d := Vector2(sx, sy - 0.1).length()
			var edge := smoothstep(0.42, 0.62, d)
			var shine := 1.0 - smoothstep(0.0, 0.5, Vector2(sx * 0.9, sy - 0.4).length())
			var g := 0.95 - 0.4 * edge + 0.12 * shine
			var tint := 0.8 + 0.2 * _n(0, u, v, 8.0)
			c = Color(g * tint, g * tint, g * tint)
			h = 1.0 - edge
		"wood":
			var warp := _n(0, u, v, 3.0)
			var ring := 0.5 + 0.5 * sin((v * 18.0 + warp * 3.0) * TAU * 0.5)
			var fine := _n(1, u * 0.1, v, 40.0)
			var g := 0.72 + 0.2 * ring - 0.08 * fine
			c = Color(g, g * 0.94, g * 0.86)
			h = 0.5 + 0.3 * ring
		"leather":
			var cell := _n(0, u, v, 30.0)
			var m := _n(1, u, v, 6.0)
			var g := 0.6 + 0.16 * cell + 0.1 * m
			c = Color(g, g * 0.93, g * 0.86)
			h = 0.4 + 0.4 * cell
		"feather":
			# barbs running along each feather, a pale centre rib
			var f := 5.0
			var fu := fposmod(u * f, 1.0) - 0.5
			var barb := 0.5 + 0.5 * sin((v * 90.0 + absf(fu) * 40.0) * 1.0)
			var rib := 1.0 - smoothstep(0.0, 0.04, absf(fu))
			var m := _n(0, u, v, 6.0)
			var g := 0.6 + 0.22 * barb + 0.25 * rib + 0.1 * m
			var tint := Color("a8682a").lerp(Color("3a2210"), smoothstep(0.35, 0.65, fposmod(v * 3.0, 1.0)) * 0.6)
			c = Color(g, g, g) * Color(tint.r * 1.5, tint.g * 1.5, tint.b * 1.5)
			h = barb * 0.6 + rib
		"fur":
			var streak := _nn(0, u, v, 2, 12)
			var m := _n(1, u, v, 5.0)
			var g := 0.78 + 0.2 * streak - 0.08 * m
			c = Color(g, g, g)
			h = streak
		"petal":
			# soft veins fanning along the petal (v is length)
			var veins := 0.5 + 0.5 * sin(u * TAU * 16.0)
			var g := 0.86 + 0.12 * veins * smoothstep(0.0, 0.5, v)
			c = Color(g, g * 0.94, g * 0.96)
			h = 0.5 + 0.1 * veins
		"ice":
			var m := _n(0, u, v, 4.0)
			var crack := smoothstep(0.02, 0.0, absf(_n(1, u, v, 5.0) - 0.5) - 0.0)
			var g := 0.86 + 0.1 * m - 0.2 * crack
			c = Color(g * 0.96, g, g * 1.02)
			h = 0.55 + 0.2 * m - 0.4 * crack
		"stone":
			var m := _n(0, u, v, 6.0)
			var grain := _n(1, u, v, 45.0)
			var pit := smoothstep(0.7, 0.85, _n(2, u, v, 18.0))
			var g := 0.78 + 0.14 * m - 0.1 * grain - 0.15 * pit
			c = Color(g, g, g * 1.02)
			h = 0.5 + 0.3 * grain - 0.3 * pit
	return [c, h]
