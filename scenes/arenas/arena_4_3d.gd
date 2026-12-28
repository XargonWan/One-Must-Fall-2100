## 3D redraw of arena 4 (desert sunset), docs/design/ARENAS_3D.md. Own procedural art: only the colour
## numbers below were sampled from the original palette (row averages of the BK background); no
## original pixel is stored. Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m,
## horizon = row EYE_ROW. The ground and sky extend far beyond the 320 px field in x.
extends Node3D

const PX: float = 0.05
const DIST: float = 40.0
const EYE_ROW: float = 92.0 # horizon row of the 2D original
const FLOOR_Y: float = 0.5 # row 190

## Sampled colours (sRGB hex of the original, row averages): sky rows, sand lights/darks.
const SKY_ROWS: Array = [0, 24, 40, 48, 56, 64, 80, 88, 92]
const SKY_COLS: Array[String] = ["#fc8f36", "#f87d33", "#e45f25", "#d7491b", "#c8370e", "#f89451", "#f7a269", "#f39860", "#f6c685"]
const SAND_LIGHT: String = "#efc755"
const SAND_MID: String = "#c8a449"
const SAND_DARK: String = "#ac8d3d"
const SAND_SHADOW: String = "#82611c"
const HAZE: String = "#eacd84"
const SUN_GLOW: String = "#fff1c0"
const CHAIN_DARK: String = "#4a4b52"

const COMMON: String = """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

const SKY_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float eye_y = 5.4;
uniform vec3 stops[9];
uniform float rows[9];
uniform vec3 glow_col;
varying vec3 wpos;
""" + COMMON + """
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 sky(float row) {
	vec3 c = stops[0];
	for (int k = 1; k < 9; k++) {
		float t = clamp((row - rows[k - 1]) / (rows[k] - rows[k - 1]), 0.0, 1.0);
		c = mix(c, stops[k], t * step(rows[k - 1], row));
	}
	return c;
}
void fragment() {
	float s = 40.0 / (40.0 - wpos.z); // plane scale of this depth
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float col = 160.0 + wpos.x * s / 0.05;
	vec3 c = sky(row);
	// long dark cloud streaks across rows 40-60, stronger to the right (original)
	float nb = fbm(vec2(col * 0.012 + TIME * 0.004, row * 0.35));
	float band = exp(-pow((row - 49.0) / 7.0, 2.0)) * (0.35 + 0.65 * smoothstep(60.0, 330.0, col)) * (0.5 + nb);
	c = mix(c, vec3(0.62, 0.15, 0.04), clamp(band * 1.7, 0.0, 0.9));
	float thin = exp(-pow((row - 78.0) / 1.4, 2.0)) * smoothstep(0.55, 0.8, vnoise(vec2(col * 0.02, 3.0)));
	c = mix(c, vec3(0.80, 0.25, 0.10), thin * 0.5);
	// sun glow just above the horizon
	float g1 = exp(-pow((col - 162.0) / 80.0, 2.0) - pow((row - 92.0) / 20.0, 2.0));
	float g2 = exp(-pow((col - 162.0) / 26.0, 2.0) - pow((row - 91.0) / 6.0, 2.0));
	c += glow_col * (g1 * 0.55 + g2 * 0.7);
	ALBEDO = clamp(c, 0.0, 1.0);
}
"""

const GROUND_SHADER: String = """
shader_type spatial;
render_mode unshaded;
uniform vec3 c_light; uniform vec3 c_mid; uniform vec3 c_dark; uniform vec3 c_shadow; uniform vec3 c_haze;
varying vec3 wpos;
""" + COMMON + """
float height(vec2 p) {
	// dunes: long ridges along x, flat on the play plane (z > -9)
	float ramp = smoothstep(-9.0, -60.0, p.y);
	float d = fbm(vec2(p.x * 0.010, p.y * 0.045)) * 2.0 - 1.0;
	float d2 = fbm(vec2(p.x * 0.030 + 7.0, p.y * 0.12)) * 2.0 - 1.0;
	return ramp * (d * 7.0 + d2 * 1.6) * clamp(-p.y * 0.012, 0.15, 1.6);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y += height(w.xz);
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	float e = 0.6;
	float h0 = height(p);
	vec3 n = normalize(vec3(height(p - vec2(e, 0.0)) - height(p + vec2(e, 0.0)), 2.0 * e, height(p - vec2(0.0, e)) - height(p + vec2(0.0, e)) ));
	vec3 L = normalize(vec3(0.05, 0.28, -1.0)); // low sun behind the dunes
	float lit = clamp(dot(n, L) * 2.4 + 0.3, 0.0, 1.0);
	float rip = vnoise(vec2(p.x * 0.35, p.y * 2.2)) * 0.5 + vnoise(vec2(p.x * 0.9, p.y * 6.0)) * 0.5;
	float v = clamp(lit + (rip - 0.5) * 0.18, 0.0, 1.0);
	vec3 c = mix(c_shadow, c_dark, smoothstep(0.0, 0.3, v));
	c = mix(c, c_mid, smoothstep(0.3, 0.6, v));
	c = mix(c, c_light, smoothstep(0.6, 1.0, v));
	float dist = max(0.0, -wpos.z);
	c = mix(c, c_haze, 1.0 - exp(-dist * 0.0038));
	ALBEDO = c;
}
"""


static func col(hex: String) -> Color:
	return Color(hex)


func _ready() -> void:
	_environment()
	_sky()
	_ground()
	_chains()
	if "--arena3d-markers" in OS.get_cmdline_user_args():
		_markers()


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = col(HAZE)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8743a")
	env.ambient_light_energy = 0.9
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new() # warm key from the upper right, lights the chains
	sun.light_color = Color("#ffe0a8")
	sun.light_energy = 1.4
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)


func _sky() -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(6000, 1600)
	m.mesh = q
	m.position = Vector3(0, 0, -600)
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = SKY_SHADER
	sm.shader = sh
	var stops: PackedVector3Array = PackedVector3Array()
	var rows: PackedFloat32Array = PackedFloat32Array()
	for i: int in SKY_ROWS.size():
		var c: Color = col(SKY_COLS[i])
		stops.append(Vector3(c.r, c.g, c.b))
		rows.append(float(SKY_ROWS[i]))
	sm.set_shader_parameter("stops", stops)
	sm.set_shader_parameter("rows", rows)
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)
	var g: Color = col(SUN_GLOW)
	sm.set_shader_parameter("glow_col", Vector3(g.r, g.g, g.b) * 0.6)
	m.material_override = sm
	add_child(m)


func _ground() -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(1400, 700)
	p.subdivide_width = 180
	p.subdivide_depth = 120
	m.mesh = p
	m.position = Vector3(0, FLOOR_Y, -330) # spans z -680 .. +20, x +-700
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = GROUND_SHADER
	sm.shader = sh
	for k: Array in [["c_light", SAND_LIGHT], ["c_mid", SAND_MID], ["c_dark", SAND_DARK], ["c_shadow", SAND_SHADOW], ["c_haze", HAZE]]:
		var c: Color = col(k[1])
		sm.set_shader_parameter(k[0], Vector3(c.r, c.g, c.b))
	m.material_override = sm
	m.custom_aabb = AABB(Vector3(-700, -20, -350), Vector3(1400, 60, 700))
	add_child(m)


## World point on the floor that the 2D picture shows at (px, row): the play-plane scale s = DIST/(DIST - z).
static func floor_point(px: float, row: float) -> Array:
	var eye: float = (200.0 - EYE_ROW) * PX
	var ph: float = (200.0 - row) * PX
	var s: float = (ph - eye) / (FLOOR_Y - eye)
	var z: float = DIST - DIST / s
	return [Vector3((px - 160.0) * PX / s, FLOOR_Y, z), s]


## The two spiked-chain ropes in the bottom corners (screen (47,158)->(0,200) and mirrored); they keep
## running outwards past the field so the lateral extension shows the same chain going on.
func _chains() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col(CHAIN_DARK)
	mat.metallic = 0.6
	mat.roughness = 0.28
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radial_segments = 14
	mesh.rings = 8
	for side: int in 2:
		for i: int in 15:
			var t: float = float(i) / 9.0 # 0..1 = visible part, beyond = outside the 320 frame
			var px: float = 47.0 - 47.0 * t * 1.0
			var row: float = 158.0 + 42.0 * t
			if side == 1:
				px = 320.0 - px
			var fp: Array = floor_point(px, row)
			var s: float = fp[1]
			var rad_px: float = 3.4 + 2.4 * t
			var r: float = rad_px * PX / s
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			var pos: Vector3 = fp[0]
			mi.position = Vector3(pos.x, FLOOR_Y + r * 0.45, pos.z)
			mi.scale = Vector3.ONE * r * 2.0
			add_child(mi)


## Dev: ArenaView3D.GUIDE_RECTS as cyan unshaded boxes ON the play plane (z = 0); overlaid on the 2D
## magenta guides they must coincide within 1 px (tools/dev/arena_overlay.py, test_arena_3d.gd).
func _markers() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 1, 1)
	mat.no_depth_test = true # rows below the floor line are 'under' the floor plane at z = 0
	mat.render_priority = 100
	for r: Rect2 in ArenaView3D.GUIDE_RECTS:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(r.size.x * PX, r.size.y * PX, 0.02)
		mi.mesh = bm
		mi.material_override = mat
		var c: Vector2 = r.get_center()
		mi.position = Vector3((c.x - 160.0) * PX, (200.0 - c.y) * PX, 0.0)
		add_child(mi)
