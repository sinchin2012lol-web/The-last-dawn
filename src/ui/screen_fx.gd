extends CanvasLayer
class_name ScreenFX
## Постобработка поверх 3D-сцены: виньетка, зерно, лёгкая хроматическая
## аберрация, цветокоррекция и затемнение для переходов (пробуждение, сон).

const SHADER_CODE := """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 2.0) = 1.0;
uniform float grain : hint_range(0.0, 0.2) = 0.02;
uniform float aberration : hint_range(0.0, 4.0) = 1.0;
uniform float lift : hint_range(-0.3, 0.3) = -0.012;
uniform float contrast : hint_range(0.5, 2.0) = 1.04;
uniform float saturation : hint_range(0.0, 2.0) = 0.94;
uniform vec4 tint : source_color = vec4(0.95, 0.98, 1.04, 1.0);
uniform float blur_amount : hint_range(0.0, 4.0) = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	vec2 ca = c * 2.0;
	float r2 = dot(ca, ca);

	vec2 dir = c * aberration * 0.0012 * r2;
	vec3 col;
	col.r = texture(screen_tex, uv + dir).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - dir).b;

	if (blur_amount > 0.01) {
		vec3 soft = vec3(0.0);
		float taps = 0.0;
		for (int i = -1; i <= 1; i++) {
			for (int j = -1; j <= 1; j++) {
				vec2 o = vec2(float(i), float(j)) * 0.0022 * blur_amount;
				soft += texture(screen_tex, uv + o).rgb;
				taps += 1.0;
			}
		}
		col = mix(col, soft / taps, clamp(blur_amount * 0.55, 0.0, 0.9));
	}

	col = (col - 0.5) * contrast + 0.5;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(lum), col, saturation);
	col += lift;
	col *= tint.rgb;

	float vig = 1.0 - vignette * 0.34 * smoothstep(0.22, 1.4, r2);
	col *= vig;

	float g = hash21(uv * vec2(1310.0, 1310.0) + vec2(fract(TIME * 11.0), fract(TIME * 7.0)));
	col += (g - 0.5) * grain;

	col = mix(col, vec3(0.0), clamp(fade, 0.0, 1.0));
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
"""

var rect: ColorRect
var mat: ShaderMaterial

var _fade := 0.0
var _quality := 2


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.name = "Grade"
	rect.color = Color(1, 1, 1, 1)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHADER_CODE
	mat.shader = shader
	rect.material = mat
	add_child(rect)
	visible = false
	apply_quality(2)


## Красочность зависит от качества графики: на «низком» остаётся только затемнение.
func apply_quality(level: int) -> void:
	_quality = clampi(level, 0, 2)
	if mat == null:
		return
	mat.set_shader_parameter("vignette", 0.0 if _quality == 0 else 1.0)
	mat.set_shader_parameter("grain", 0.0 if _quality == 0 else (0.012 if _quality == 1 else 0.022))
	mat.set_shader_parameter("aberration", 0.0 if _quality == 0 else (0.4 if _quality == 1 else 1.0))
	mat.set_shader_parameter("contrast", 1.0 if _quality == 0 else (1.02 if _quality == 1 else 1.05))
	mat.set_shader_parameter("saturation", 1.0 if _quality == 0 else (0.97 if _quality == 1 else 0.93))
	mat.set_shader_parameter("lift", 0.0 if _quality == 0 else -0.01)


func set_fade(value: float) -> void:
	_fade = clampf(value, 0.0, 1.0)
	if mat != null:
		mat.set_shader_parameter("fade", _fade)


func set_blur(value: float) -> void:
	if mat != null:
		mat.set_shader_parameter("blur_amount", maxf(0.0, value))


## Плавно затемнить/осветлить за time секунд.
func fade_to(value: float, time: float) -> void:
	var target := clampf(value, 0.0, 1.0)
	var tween := create_tween()
	tween.tween_method(set_fade, _fade, target, maxf(0.01, time))


func blur_to(value: float, time: float) -> void:
	if mat == null:
		return
	var from: float = float(mat.get_shader_parameter("blur_amount"))
	var tween := create_tween()
	tween.tween_method(set_blur, from, maxf(0.0, value), maxf(0.01, time))
