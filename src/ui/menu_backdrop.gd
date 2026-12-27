extends Control
class_name MenuBackdrop
## Живой фон главного меню: рассвет над мёртвым городом.
## Параллакс от мыши, лучи солнца, прожекторы, горящие дома с углями,
## далёкие молнии, вороны, провода ЛЭП и мёртвое дерево на переднем плане.

var _t := 0.0
var _flash := 0.0
var _flash_timer := 6.0
var _rng := RandomNumberGenerator.new()
var _grain_rng := RandomNumberGenerator.new()

var _buildings: Array = []
var _dust: Array = []
var _embers: Array = []
var _smoke: Array = []
var _clouds: Array = []
var _stars: Array = []
var _birds: Array = []
var _fires: Array = []
var _searchlights: Array = []
var _mouse := Vector2(0.5, 0.5)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_generate()


func _process(delta: float) -> void:
	_t += delta
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		_flash_timer = _rng.randf_range(7.0, 16.0)
		_flash = 1.0
	_flash = maxf(0.0, _flash - delta * 2.6)
	var local := get_local_mouse_position()
	if size.x > 1.0 and size.y > 1.0:
		var target := Vector2(local.x / size.x, local.y / size.y)
		_mouse = _mouse.lerp(target.clamp(Vector2.ZERO, Vector2.ONE), minf(1.0, delta * 3.0))
	queue_redraw()


func _generate() -> void:
	_rng.seed = 20260501
	_buildings.clear()
	var x := -120.0
	while x < 1980.0:
		var w := _rng.randf_range(40.0, 140.0)
		var h := _rng.randf_range(55.0, 270.0)
		var layer := _rng.randi() % 3
		var windows: Array = []
		var cols := maxi(1, int(w / 15.0))
		var rows := maxi(1, int(h / 20.0))
		for c in range(cols):
			for r in range(rows):
				if _rng.randf() < 0.15:
					windows.append([c, r, _rng.randf_range(0.6, 1.7)])
		_buildings.append({
			"x": x, "w": w, "h": h, "layer": layer, "windows": windows,
			"roof": _rng.randf() < 0.28,
			"antenna": _rng.randf() < 0.3,
			"tank": _rng.randf() < 0.12,
		})
		x += w + _rng.randf_range(2.0, 26.0)

	# очаги пожаров — на ближних силуэтах
	_fires.clear()
	for b in _buildings:
		if int(b["layer"]) == 2 and _rng.randf() < 0.14 and _fires.size() < 3:
			_fires.append({
				"x": float(b["x"]) + float(b["w"]) * _rng.randf_range(0.3, 0.7),
				"h": float(b["h"]),
				"phase": _rng.randf_range(0.0, TAU),
				"size": _rng.randf_range(0.7, 1.4),
			})

	_dust.clear()
	for i in range(120):
		_dust.append({
			"x": _rng.randf(), "y": _rng.randf(),
			"speed": _rng.randf_range(0.004, 0.018),
			"r": _rng.randf_range(0.6, 2.4),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_embers.clear()
	for i in range(70):
		_embers.append({
			"fire": _rng.randi() % maxi(1, _fires.size()),
			"x": _rng.randf_range(-0.06, 0.06),
			"speed": _rng.randf_range(0.02, 0.08),
			"phase": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(0.8, 2.2),
		})

	_smoke.clear()
	for i in range(4):
		_smoke.append({
			"x": _rng.randf_range(0.2, 0.9),
			"w": _rng.randf_range(0.03, 0.07),
			"h": _rng.randf_range(0.3, 0.6),
			"speed": _rng.randf_range(0.01, 0.03),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_clouds.clear()
	for i in range(9):
		_clouds.append({
			"y": _rng.randf_range(0.05, 0.45),
			"x": _rng.randf_range(-0.2, 1.1),
			"w": _rng.randf_range(0.2, 0.55),
			"h": _rng.randf_range(0.012, 0.05),
			"speed": _rng.randf_range(0.002, 0.008),
		})

	_stars.clear()
	for i in range(140):
		_stars.append({
			"x": _rng.randf(), "y": _rng.randf() * 0.5,
			"r": _rng.randf_range(0.5, 1.6),
			"phase": _rng.randf_range(0.0, TAU),
			"speed": _rng.randf_range(0.6, 2.4),
		})

	_birds.clear()
	for i in range(9):
		_birds.append({
			"x": _rng.randf_range(-0.1, 1.0),
			"y": _rng.randf_range(0.12, 0.34),
			"speed": _rng.randf_range(0.008, 0.02),
			"size": _rng.randf_range(4.0, 9.0),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_searchlights.clear()
	_searchlights.append({"base": Vector2(0.12, 0.94), "phase": 0.0, "speed": 0.22, "width": 0.035})
	_searchlights.append({"base": Vector2(0.88, 0.97), "phase": 1.7, "speed": 0.16, "width": 0.028})


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 4.0:
		return
	var par := (_mouse - Vector2(0.5, 0.5))
	_draw_sky(w, h)
	_draw_clouds(w, h, par)
	_draw_sun(w, h)
	_draw_rays(w, h)
	_draw_city(w, h, par)
	_draw_fires(w, h, par)
	_draw_searchlights(w, h)
	_draw_birds(w, h)
	_draw_foreground(w, h, par)
	_draw_ash(w, h)
	if _flash > 0.01:
		var a := _flash * _flash * 0.55
		draw_rect(Rect2(0, 0, w, h), Color(0.86, 0.9, 1.0, a * 0.35))
		for i in range(3):
			draw_line(Vector2(0, h * (0.05 + i * 0.08)), Vector2(w, h * (0.02 + i * 0.09)), Color(1, 1, 1, a * 0.5), 1.0)
	_draw_grain(w, h)
	_draw_vignette(w, h)


# ---------------------------------------------------------------------
#  Небо
# ---------------------------------------------------------------------

func _draw_sky(w: float, h: float) -> void:
	var top := Color(0.03, 0.055, 0.1)
	var mid := Color(0.12, 0.15, 0.21)
	var low := Color(0.36, 0.24, 0.22)
	var horizon := Color(0.78, 0.42, 0.2)
	var strips := 72
	for i in range(strips):
		var f := float(i) / float(strips - 1)
		var c: Color
		if f < 0.55:
			c = top.lerp(mid, clampf(f / 0.55, 0.0, 1.0))
		elif f < 0.82:
			c = mid.lerp(low, clampf((f - 0.55) / 0.27, 0.0, 1.0))
		else:
			c = low.lerp(horizon, clampf((f - 0.82) / 0.18, 0.0, 1.0))
		draw_rect(Rect2(0.0, h * f, w, h / float(strips) + 2.0), c)

	# звёзды в верхней части, гаснут к горизонту
	for s in _stars:
		var f := float(s["y"])
		var a := (1.0 - f * 1.9) * (0.35 + 0.35 * sin(_t * float(s["speed"]) + float(s["phase"])))
		if a <= 0.02:
			continue
		draw_circle(Vector2(float(s["x"]) * w, f * h), float(s["r"]), Color(0.85, 0.9, 1.0, a * 0.5))


func _draw_clouds(w: float, h: float, par: Vector2) -> void:
	for cloud in _clouds:
		var depth := 0.4 + float(cloud["y"]) * 1.6
		var cx := fmod(float(cloud["x"]) + _t * float(cloud["speed"]), 1.5) - 0.25
		var cy := float(cloud["y"]) * h + par.y * -8.0 * depth
		var cw := float(cloud["w"]) * w
		var ch := float(cloud["h"]) * h + 2.0
		var drift := par.x * -26.0 * depth
		draw_rect(Rect2(cx * w + drift, cy, cw, ch), Color(0.16, 0.14, 0.16, 0.35))
		draw_rect(Rect2(cx * w + drift + cw * 0.12, cy + ch * 0.55, cw * 0.72, ch * 0.7), Color(0.22, 0.18, 0.19, 0.28))
		# подсветка снизу от пожара
		draw_rect(Rect2(cx * w + drift + cw * 0.2, cy + ch * 0.9, cw * 0.6, maxf(1.0, ch * 0.25)),
			Color(0.55, 0.24, 0.12, 0.16))


func _draw_sun(w: float, h: float) -> void:
	var sun := Vector2(w * 0.71, h * 0.72)
	for i in range(9):
		var r := 80.0 + float(i) * 54.0
		var a := 0.055 - float(i) * 0.0055
		if a <= 0.0:
			continue
		draw_circle(sun, r, Color(0.98, 0.6, 0.3, a))
	draw_circle(sun, 70.0, Color(1.0, 0.74, 0.46, 0.42))
	draw_circle(sun, 50.0, Color(1.0, 0.86, 0.64, 0.8))
	draw_circle(sun, 34.0, Color(1.0, 0.96, 0.86, 0.92))


## Лучи из-за горизонта: широкие клинья с очень низкой альфой.
func _draw_rays(w: float, h: float) -> void:
	var sun := Vector2(w * 0.71, h * 0.72)
	for i in range(11):
		var a := -2.7 + float(i) * 0.24 + sin(_t * 0.07 + float(i)) * 0.03
		var len := h * 1.5
		var spread := 0.055
		var p1 := sun
		var p2 := sun + Vector2(cos(a - spread), sin(a - spread)) * len
		var p3 := sun + Vector2(cos(a + spread), sin(a + spread)) * len
		var alpha := 0.022 + 0.012 * sin(_t * 0.4 + float(i) * 1.3)
		draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(1.0, 0.82, 0.58, maxf(0.0, alpha)))


# ---------------------------------------------------------------------
#  Город
# ---------------------------------------------------------------------

func _draw_city(w: float, h: float, par: Vector2) -> void:
	var layers: Array = [
		{"color": Color(0.16, 0.17, 0.2, 0.95), "scale": 0.6, "depth": 0.18},
		{"color": Color(0.09, 0.1, 0.12, 0.98), "scale": 0.82, "depth": 0.45},
		{"color": Color(0.025, 0.03, 0.04, 1.0), "scale": 1.0, "depth": 1.0},
	]
	var map_x := w / 1800.0
	for b in _buildings:
		var layer := int(b["layer"])
		var cfg: Dictionary = layers[layer]
		var scale := float(cfg["scale"])
		var depth := float(cfg["depth"])
		var bw := float(b["w"]) * map_x * (0.8 + scale * 0.4)
		var bh := float(b["h"]) * (h / 720.0) * scale
		var bx := float(b["x"]) * map_x + par.x * -50.0 * depth
		var by := h - bh + par.y * 14.0 * depth
		var color: Color = cfg["color"]
		draw_rect(Rect2(bx, by, bw, bh), color)
		# крыша / парапет
		if bool(b["roof"]):
			draw_rect(Rect2(bx + bw * 0.08, by - 9.0 * scale, bw * 0.84, 10.0 * scale), color)
			draw_rect(Rect2(bx + bw * 0.34, by - 18.0 * scale, bw * 0.16, 12.0 * scale), color)
		if bool(b["antenna"]):
			var ax := bx + bw * 0.7
			draw_line(Vector2(ax, by), Vector2(ax, by - 42.0 * scale), color, maxf(1.0, 2.0 * scale))
			draw_line(Vector2(ax - 7.0 * scale, by - 30.0 * scale), Vector2(ax + 7.0 * scale, by - 30.0 * scale), color, maxf(1.0, 1.6 * scale))
		if bool(b["tank"]):
			var tx := bx + bw * 0.25
			var ty := by - 26.0 * scale
			draw_rect(Rect2(tx, ty, 18.0 * scale, 20.0 * scale), color)
			draw_line(Vector2(tx + 2.0, ty + 20.0 * scale), Vector2(tx + 2.0, by), color, 1.5 * scale)
			draw_line(Vector2(tx + 16.0 * scale, ty + 20.0 * scale), Vector2(tx + 16.0 * scale, by), color, 1.5 * scale)
		# окна
		if layer >= 1:
			var step_x := bw / maxf(1.0, floor(float(b["w"]) / 15.0))
			var step_y := bh / maxf(1.0, floor(float(b["h"]) / 20.0))
			for win in b["windows"]:
				var wx := bx + 3.0 + float(win[0]) * step_x
				var wy := by + 6.0 + float(win[1]) * step_y
				if wx + 5.0 > bx + bw - 2.0 or wy + 8.0 > h - 2.0:
					continue
				var flick := 0.55 + 0.45 * sin(_t * 0.9 + float(win[0]) * 1.7 + float(win[1]) * 3.1)
				var warm := Color(1.0, 0.74, 0.4) if layer == 2 else Color(0.86, 0.68, 0.46)
				draw_rect(Rect2(wx, wy, 4.0 * float(win[2]), 6.0 * float(win[2])),
					Color(warm.r, warm.g, warm.b, 0.1 + 0.3 * flick))
				# отсвет на стене — только у ближнего слоя, чтобы не грузить отрисовку
				if layer == 2:
					draw_rect(Rect2(wx - 3.0, wy - 2.0, 10.0 * float(win[2]), 12.0 * float(win[2])),
						Color(warm.r, warm.g, warm.b, 0.03 + 0.06 * flick))


func _draw_fires(w: float, h: float, par: Vector2) -> void:
	var map_x := w / 1800.0
	for f in _fires:
		var fx := float(f["x"]) * map_x + par.x * -50.0
		var fh := float(f["h"]) * (h / 720.0)
		var fy := h - fh * 0.45
		var size := float(f["size"]) * (h / 720.0)
		var pulse := 0.75 + 0.25 * sin(_t * 6.0 + float(f["phase"])) + 0.1 * sin(_t * 17.0)
		for i in range(7):
			var k := float(i) / 6.0
			var r := size * (26.0 - k * 20.0) * pulse
			var a := 0.18 * (1.0 - k * 0.8)
			draw_circle(Vector2(fx, fy - k * size * 26.0), r, Color(1.0, 0.55 - k * 0.25, 0.18, a))
		draw_circle(Vector2(fx, fy), size * 9.0 * pulse, Color(1.0, 0.85, 0.5, 0.5))
		# дым от пожара
		for i in range(8):
			var k := float(i) / 8.0
			var sy := fy - size * (18.0 + k * 130.0) - fmod(_t * 12.0, 40.0)
			var sx := fx + sin(_t * 0.6 + k * 3.0 + float(f["phase"])) * size * (8.0 + k * 26.0)
			var sr := size * (12.0 + k * 34.0)
			draw_circle(Vector2(sx, sy), sr, Color(0.15, 0.13, 0.13, 0.06 * (1.0 - k)))
	# угли
	if _fires.size() > 0:
		for e in _embers:
			var idx := mini(int(e["fire"]), _fires.size() - 1)
			var f: Dictionary = _fires[idx]
			var base := Vector2(float(f["x"]) * map_x, h - float(f["h"]) * (h / 720.0) * 0.45)
			var life := fmod(_t * float(e["speed"]) + float(e["phase"]), 1.0)
			var pos := base + Vector2(float(e["x"]) * w * 0.5 + sin(_t * 1.4 + float(e["phase"])) * 22.0, -life * h * 0.42)
			draw_circle(pos, float(e["size"]) * (1.0 - life * 0.4), Color(1.0, 0.62, 0.22, 0.75 * (1.0 - life)))


func _draw_searchlights(w: float, h: float) -> void:
	for s in _searchlights:
		var base: Vector2 = Vector2(float(s["base"].x) * w, float(s["base"].y) * h)
		var angle := -PI * 0.5 + sin(_t * float(s["speed"]) + float(s["phase"])) * 0.55
		var len := h * 1.25
		var spread := float(s["width"])
		var p2 := base + Vector2(cos(angle - spread), sin(angle - spread)) * len
		var p3 := base + Vector2(cos(angle + spread), sin(angle + spread)) * len
		draw_colored_polygon(PackedVector2Array([base, p2, p3]), Color(0.7, 0.8, 1.0, 0.05))
		draw_line(base, (p2 + p3) * 0.5, Color(0.8, 0.88, 1.0, 0.05), 2.0)


func _draw_birds(w: float, h: float) -> void:
	for b in _birds:
		var bx := fmod(float(b["x"]) + _t * float(b["speed"]), 1.25) - 0.1
		var by := float(b["y"]) * h + sin(_t * 0.8 + float(b["phase"])) * 8.0
		var s := float(b["size"])
		var flap := sin(_t * 6.0 + float(b["phase"])) * 0.5
		var pos := Vector2(bx * w, by)
		draw_line(pos, pos + Vector2(-s, -s * 0.35 - s * flap), Color(0.05, 0.05, 0.06, 0.85), maxf(1.0, s * 0.16))
		draw_line(pos, pos + Vector2(s, -s * 0.35 - s * flap), Color(0.05, 0.05, 0.06, 0.85), maxf(1.0, s * 0.16))


# ---------------------------------------------------------------------
#  Передний план
# ---------------------------------------------------------------------

func _draw_foreground(w: float, h: float, par: Vector2) -> void:
	var ink := Color(0.012, 0.014, 0.018, 1.0)
	var off := par.x * -110.0
	# земля
	draw_rect(Rect2(0.0, h * 0.915, w, h * 0.085), Color(0.02, 0.021, 0.024, 1.0))
	draw_rect(Rect2(0.0, h * 0.895, w, h * 0.03), Color(0.05, 0.045, 0.045, 1.0))

	# мёртвое дерево слева
	var tree := Vector2(w * 0.085 + off * 0.8, h * 0.9)
	draw_line(tree, tree + Vector2(-6.0, -h * 0.42), ink, 13.0)
	draw_line(tree + Vector2(-3.0, -h * 0.18), tree + Vector2(-w * 0.05, -h * 0.36), ink, 6.0)
	draw_line(tree + Vector2(-2.0, -h * 0.26), tree + Vector2(w * 0.045, -h * 0.44), ink, 5.0)
	draw_line(tree + Vector2(-5.0, -h * 0.34), tree + Vector2(-w * 0.03, -h * 0.47), ink, 4.0)
	draw_line(tree + Vector2(-4.0, -h * 0.4), tree + Vector2(w * 0.02, -h * 0.5), ink, 3.0)
	draw_line(tree, tree + Vector2(w * 0.03, h * 0.09), ink, 8.0)

	# опора ЛЭП справа
	var pole := Vector2(w * 0.9 + off * 0.6, h * 0.9)
	draw_line(pole, pole + Vector2(0.0, -h * 0.62), ink, 9.0)
	draw_line(pole + Vector2(-w * 0.055, -h * 0.55), pole + Vector2(w * 0.055, -h * 0.55), ink, 5.0)
	draw_line(pole + Vector2(-w * 0.038, -h * 0.48), pole + Vector2(w * 0.038, -h * 0.48), ink, 4.0)
	# провисающие провода уходят за край
	for k in range(3):
		var start := pole + Vector2(-w * 0.05 + float(k) * w * 0.05, -h * 0.55 + float(k) * h * 0.02)
		var prev := start
		for i in range(1, 25):
			var f := float(i) / 24.0
			var sag := sin(f * PI) * h * 0.1
			var p := Vector2(start.x - f * w * 1.02, start.y + sag)
			draw_line(prev, p, ink, 1.6)
			prev = p
	# колючая проволока внизу
	for row in range(2):
		var y := h * (0.945 + row * 0.022)
		draw_line(Vector2(0, y), Vector2(w, y + 6.0), Color(0.03, 0.03, 0.034, 1.0), 1.6)
		var x := 0.0
		while x < w:
			draw_line(Vector2(x, y - 5.0), Vector2(x + 9.0, y + 5.0), Color(0.04, 0.04, 0.045, 1.0), 1.2)
			draw_line(Vector2(x, y + 5.0), Vector2(x + 9.0, y - 5.0), Color(0.04, 0.04, 0.045, 1.0), 1.2)
			x += 26.0


func _draw_ash(w: float, h: float) -> void:
	for d in _dust:
		var dy := fmod(float(d["y"]) + _t * float(d["speed"]) * 0.08, 1.0)
		var dx := float(d["x"]) + sin(_t * 0.5 + float(d["phase"])) * 0.006
		draw_circle(Vector2(dx * w, (1.0 - dy) * h * 0.95), float(d["r"]), Color(1.0, 0.88, 0.72, 0.16))


func _draw_grain(w: float, h: float) -> void:
	_grain_rng.seed = int(_t * 24.0) * 7919 + 1
	for i in range(200):
		var p := Vector2(_grain_rng.randf() * w, _grain_rng.randf() * h)
		draw_circle(p, 0.9, Color(1, 1, 1, 0.028))


func _draw_vignette(w: float, h: float) -> void:
	for i in range(26):
		var f := float(i) / 26.0
		var a := 0.05 * (1.0 - f)
		var thickness := h * 0.022
		var inset := f * h * 0.36
		draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0),
			Color(0.0, 0.0, 0.0, a), false, thickness)
