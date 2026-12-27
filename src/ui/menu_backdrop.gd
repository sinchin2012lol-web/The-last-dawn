extends Control
class_name MenuBackdrop
## Живой фон главного меню: рассвет над Бутурлиновкой, силуэты домов,
## горящие окна, дым и пыль в воздухе.

var _t := 0.0
var _buildings: Array = []
var _dust: Array = []
var _smoke: Array = []
var _clouds: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_generate()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _generate() -> void:
	_rng.seed = 20260501
	_buildings.clear()
	var x := -60.0
	while x < 1860.0:
		var w := _rng.randf_range(45.0, 130.0)
		var h := _rng.randf_range(60.0, 250.0)
		var layer := _rng.randi() % 3
		var windows: Array = []
		var cols := int(w / 16.0)
		var rows := int(h / 22.0)
		for c in range(cols):
			for r in range(rows):
				if _rng.randf() < 0.16:
					windows.append([c, r, _rng.randf_range(0.6, 1.6)])
		_buildings.append({
			"x": x, "w": w, "h": h, "layer": layer, "windows": windows,
			"roof": _rng.randf() < 0.2,
		})
		x += w + _rng.randf_range(4.0, 30.0)

	_dust.clear()
	for i in range(90):
		_dust.append({
			"x": _rng.randf(), "y": _rng.randf(),
			"speed": _rng.randf_range(0.004, 0.02),
			"r": _rng.randf_range(0.6, 2.2),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_smoke.clear()
	for i in range(6):
		_smoke.append({
			"x": _rng.randf_range(0.15, 0.95),
			"w": _rng.randf_range(0.02, 0.05),
			"h": _rng.randf_range(0.25, 0.5),
			"speed": _rng.randf_range(0.01, 0.03),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_clouds.clear()
	for i in range(7):
		_clouds.append({
			"y": _rng.randf_range(0.08, 0.42),
			"x": _rng.randf_range(-0.2, 1.1),
			"w": _rng.randf_range(0.18, 0.5),
			"h": _rng.randf_range(0.015, 0.05),
			"speed": _rng.randf_range(0.002, 0.008),
		})


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 4.0:
		return

	# небо: от холодной синевы к тёплой полосе у горизонта
	var top := Color(0.045, 0.075, 0.125)
	var mid := Color(0.16, 0.19, 0.245)
	var horizon := Color(0.62, 0.38, 0.235)
	var strips := 64
	for i in range(strips):
		var f := float(i) / float(strips - 1)
		var c: Color = top.lerp(mid, clampf(f * 1.8, 0.0, 1.0)) if f < 0.62 else mid.lerp(horizon, clampf((f - 0.62) / 0.38, 0.0, 1.0))
		_canvas_draw(Rect2(0.0, h * f, w, h / float(strips) + 2.0), c)

	# солнце за дымкой
	var sun := Vector2(w * 0.7, h * 0.66)
	for i in range(7):
		var r := 90.0 + i * 46.0
		var a := 0.05 - i * 0.006
		if a <= 0.0:
			continue
		draw_circle(sun, r, Color(0.98, 0.62, 0.32, a))
	draw_circle(sun, 62.0, Color(1.0, 0.78, 0.5, 0.55))
	draw_circle(sun, 44.0, Color(1.0, 0.9, 0.72, 0.85))

	# облака-полосы
	for cloud in _clouds:
		var cx := fmod(float(cloud["x"]) + _t * float(cloud["speed"]), 1.4) - 0.2
		var cy := float(cloud["y"]) * h
		var cw := float(cloud["w"]) * w
		var ch := float(cloud["h"]) * h + 2.0
		draw_rect(Rect2(cx * w, cy, cw, ch), Color(0.72, 0.6, 0.52, 0.06))
		draw_rect(Rect2(cx * w + cw * 0.15, cy + ch * 0.6, cw * 0.7, ch * 0.8), Color(0.78, 0.66, 0.56, 0.045))

	# дома: дальние — светлее, ближние — почти чёрные
	var layers: Array = [
		{"color": Color(0.13, 0.15, 0.18, 0.95), "scale": 0.62, "base": 0.0},
		{"color": Color(0.085, 0.095, 0.115, 0.98), "scale": 0.82, "base": 0.0},
		{"color": Color(0.03, 0.035, 0.045, 1.0), "scale": 1.0, "base": 0.0},
	]
	var map_x := w / 1800.0
	for b in _buildings:
		var layer := int(b["layer"])
		var cfg: Dictionary = layers[layer]
		var scale := float(cfg["scale"])
		var bw := float(b["w"]) * map_x * (0.8 + scale * 0.4)
		var bh := float(b["h"]) * (h / 720.0) * scale
		var bx := float(b["x"]) * map_x
		var by := h - bh
		var color: Color = cfg["color"]
		draw_rect(Rect2(bx, by, bw, bh), color)
		if bool(b["roof"]):
			draw_rect(Rect2(bx + bw * 0.1, by - 8.0 * scale, bw * 0.8, 9.0 * scale), color)
		# окна
		if layer >= 1:
			var step_x := bw / maxf(1.0, floor(float(b["w"]) / 16.0))
			var step_y := bh / maxf(1.0, floor(float(b["h"]) / 22.0))
			for win in b["windows"]:
				var wx := bx + 3.0 + float(win[0]) * step_x
				var wy := by + 6.0 + float(win[1]) * step_y
				if wx + 5.0 > bx + bw - 2.0 or wy + 8.0 > h - 2.0:
					continue
				var flick := 0.55 + 0.45 * sin(_t * 0.8 + float(win[0]) * 1.7 + float(win[1]) * 3.1)
				var warm := Color(1.0, 0.78, 0.45) if layer == 2 else Color(0.9, 0.72, 0.5)
				draw_rect(Rect2(wx, wy, 4.0 * float(win[2]), 6.0 * float(win[2])),
					Color(warm.r, warm.g, warm.b, 0.14 + 0.22 * flick * float(cfg["scale"])))

	# дым пожаров
	for s in _smoke:
		var drift := sin(_t * 0.35 + float(s["phase"])) * 0.02
		var bx := (float(s["x"]) + drift) * w
		var bh := float(s["h"]) * h
		var bw := float(s["w"]) * w
		var offset := fmod(_t * float(s["speed"]), 1.0)
		for i in range(6):
			var f := float(i) / 6.0
			var yy := h * 0.9 - bh * f - offset * bh * 0.2
			var alpha := 0.05 * (1.0 - f)
			draw_rect(Rect2(bx + f * bw * 0.9 - bw * 0.2, yy, bw * (0.7 + f), bh * 0.18),
				Color(0.32, 0.3, 0.3, alpha))

	# земля и туман у подножия
	draw_rect(Rect2(0.0, h * 0.9, w, h * 0.1), Color(0.02, 0.022, 0.026, 1.0))
	for i in range(10):
		var f := float(i) / 10.0
		draw_rect(Rect2(0.0, h * (0.84 + f * 0.06), w, h * 0.012),
			Color(0.6, 0.55, 0.52, 0.05 * (1.0 - f)))

	# пыль
	for d in _dust:
		var dy := fmod(float(d["y"]) + _t * float(d["speed"]) * 0.06, 1.0)
		var dx := float(d["x"]) + sin(_t * 0.5 + float(d["phase"])) * 0.004
		draw_circle(Vector2(dx * w, (1.0 - dy) * h * 0.92), float(d["r"]),
			Color(1.0, 0.9, 0.75, 0.18))


func _canvas_draw(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)
