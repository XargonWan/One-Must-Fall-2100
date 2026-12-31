## 3D redraw of arena 4 (desert sunset), docs/design/ARENAS_3D.md. Own procedural art: only the colour
## numbers below were sampled from the original palette (row averages of the BK background); no
## original pixel is stored. Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m,
## horizon = row EYE_ROW. The ground and sky extend far beyond the 320 px field in x.
extends Node3D

const PX: float = 0.05
## Logical px per side beyond x 0..320 that carry arena content (checked 48:9, zoom 0.6 = +-890 px, ARENAS_3D.md); >= 400 required.
const LATERAL_PX: float = 880.0
const DIST: float = 40.0
const EYE_ROW: float = 92.0 # horizon row of the 2D original
const FLOOR_Y: float = 0.5 # row 190

## Colour tables: hex NUMBERS measured on the original frame (tools: measure script M, region table in
## docs/design/ARENAS_3D.md); no original pixel is stored. Sky: row means (all columns above the cloud
## band's lower edge, outer columns below it so the central sun glow is added by the shader). Ground: row
## means of the sand columns free of fighters, every 3rd row from the horizon down.
const SKY_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 91.4, 91.6, 94.0, 97.0, 100.0, 103.0]
const SKY_COLS: Array[String] = ["#fc8e35", "#fc8c35", "#fb8a34", "#fb8834", "#fb8734", "#fb8634", "#fa8434", "#f98034", "#f97d34", "#f87834", "#f57032", "#f16a30", "#ea6529", "#e06020", "#e05a21", "#d84e1a", "#d44919", "#cc3c13", "#c7370d", "#d54319", "#f46f31", "#f97e34", "#fa8435", "#fc8c38", "#fc923c", "#fd9541", "#fd903a", "#fc8e3c", "#fc8b39", "#fa8436", "#ee883a", "#ee883a", "#f8cf6e", "#f5cf70", "#caa750", "#d6b255", "#d3af54"]
const GROUND_ROWS: Array = [93, 96, 99, 102, 105, 108, 111, 114, 117, 120, 123, 126, 129, 132, 135, 138, 141, 144, 147, 150, 153, 156, 159, 162, 165, 168, 171, 174, 177, 180, 183, 186, 189, 192, 195, 198]
const GROUND_COLS: Array[String] = ["#f8cf6e", "#e1bd64", "#bd9c45", "#e3bd5a", "#be9c48", "#d6b35d", "#e2b951", "#d9b14b", "#e6c268", "#c7a243", "#d9b24b", "#c5a040", "#b18e35", "#c19d3e", "#bf9b3e", "#927125", "#be993f", "#e9c052", "#e3ba4f", "#e0b74e", "#d5ae49", "#caa443", "#c49f40", "#bf9a3e", "#bd993d", "#c19c3f", "#c49e41", "#c19c3f", "#c59f41", "#be9a3f", "#c29d40", "#d9b14a", "#cfa846", "#d8af49", "#d5ac48", "#d6ad48"]
const HAZE: String = "#f8cf6e"
const SUN_GLOW: String = "#fff9de"
## Horizontal sky falloff: colour ratio edge/centre measured at the outer 30 px of the left / right edge,
## per row zone. Horizon stops compensate for the smooth blend over the outer 56 px.
const EDGE_ROWS: Array = [12.0, 32.5, 49.5, 64.5, 80.5]
const EDGE_L: Array = [[1.0, 0.98, 1.0], [1.025, 1.013, 1.111], [1.076, 1.179, 1.563], [0.95, 0.65, 0.80], [0.875, 0.33, 0.53]]
const EDGE_R: Array = [[0.99, 0.94, 0.99], [0.891, 0.629, 0.583], [0.853, 0.593, 0.039], [0.895, 0.43, 0.55], [0.82, 0.21, 0.36]]
const CHAIN_DARK: String = "#323232"

const COMMON: String = """
uniform vec3 g_cols[GN];
uniform float g_rows[GN];
vec3 tone(float row) {
	vec3 c = g_cols[0];
	for (int k = 1; k < GN; k++) {
		float t = clamp((row - g_rows[k - 1]) / (g_rows[k] - g_rows[k - 1]), 0.0, 1.0);
		c = mix(c, g_cols[k], t);
	}
	return c;
}
float sq(float x) { return x * x; }
// Project onto the sky plane, not onto each dune: the glow must not split during a pan.
float sky_column(vec3 world, float camera_x, float s) {
	return 160.0 + ((world.x - camera_x) * s + camera_x * (40.0 / 640.0)) / 0.05;
}
float sand_glow(float col, float row) {
	return exp(-sq((col - 162.0) / 34.0) - sq((row - 93.0) / 6.0));
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

const GLOW_W: String = "42.0"
const GLOW_A: String = "0.2"
const SKY_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float eye_y = 5.4;
uniform vec3 stops[SKY_N];
uniform float rows[SKY_N];
uniform vec3 glow_col;
varying vec3 wpos;
""" + COMMON + """
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 sky(float row) {
	vec3 c = stops[0];
	for (int k = 1; k < SKY_N; k++) {
		float t = clamp((row - rows[k - 1]) / (rows[k] - rows[k - 1]), 0.0, 1.0);
		c = mix(c, stops[k], t * step(rows[k - 1], row));
	}
	return c;
}
void fragment() {
	float s = 40.0 / (40.0 - wpos.z); // plane scale of this depth
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float col = sky_column(wpos, CAMERA_POSITION_WORLD.x, s);
	vec3 c = sky(row);
	vec3 el = EDGE_L_V[0]; vec3 er = EDGE_R_V[0];
	for (int k = 1; k < 5; k++) {
		float t = clamp((row - EDGE_ROWS_V[k - 1]) / (EDGE_ROWS_V[k] - EDGE_ROWS_V[k - 1]), 0.0, 1.0);
		el = mix(el, EDGE_L_V[k], t);
		er = mix(er, EDGE_R_V[k], t);
	}
	c *= mix(el, vec3(1.0), smoothstep(0.0, 56.0, col)) * mix(vec3(1.0), er, smoothstep(264.0, 320.0, col));
	// long dark cloud streaks across rows 40-60, stronger to the right (original)
	float nb = fbm(vec2(col * 0.012 + TIME * 0.004, row * 0.35));
	float band = exp(-sq((row - 50.0) / 6.0)) * (0.45 + 0.55 * smoothstep(60.0, 330.0, col)) * (0.55 + nb);
	// ragged lower edge + 3 flat tone layers
	float edge = 55.0 + 4.0 * vnoise(vec2(col * 0.09, 1.0)) + 2.0 * vnoise(vec2(col * 0.4, 5.0));
	float lay = step(row, edge) * clamp(band * 2.2, 0.0, 1.0);
	c *= 1.0 + 0.05 * (step(0.25, lay) + step(0.55, lay) - 2.0 * step(0.85, lay)); // 3 flat tone layers
	float thin = exp(-sq((row - 78.0) / 1.4)) * smoothstep(0.55, 0.8, vnoise(vec2(col * 0.02, 3.0)));
	c = mix(c, c * 0.93, thin);
	// sun glow just above the horizon
	float g1 = exp(-sq((col - 162.0) / GLOW_W) - sq((row - 92.0) / 20.0));
	float g2 = exp(-sq((col - 162.0) / 40.0) - sq((row - 91.0) / 9.0));
	c = mix(c, glow_col, clamp(g1 * GLOW_A + g2 * 1.25, 0.0, 1.0));
	if (row > 95.0) {
		c = mix(c, mix(tone(row), glow_col, sand_glow(col, row)), smoothstep(95.0, 97.0, row));
	}
	ALBEDO = clamp(c, 0.0, 1.0);
}
"""

const CHAIN_SHADER: String = """
shader_type spatial;
render_mode unshaded;
uniform vec3 body;
void fragment() {
	vec3 n = normalize(NORMAL);
	float d = dot(n, normalize(vec3(-0.45, 0.6, 0.66)));
	vec3 c = body * mix(0.55, 1.0, step(0.15, d));
	c = mix(c, body * 1.5, step(0.6, d));
	c = mix(c, vec3(1.0), step(0.93, d)); // white specular dot
	c = mix(c, vec3(0.07, 0.07, 0.09), step(n.z, 0.3)); // dark rim
	ALBEDO = c;
}
"""

const RELIEF: String = "0.6"
const WARP: String = "0.8"
const GROUND_SHADER: String = """
shader_type spatial;
render_mode unshaded;
uniform float eye_y = 5.4;
varying vec3 wpos;
""" + COMMON + """
float height(vec2 p) {
	// low dune relief along x, flat on the play plane (z > -9); the tone bands carry the look
	float ramp = smoothstep(9.0, 60.0, -p.y);
	float d = fbm(vec2(p.x * 0.010, p.y * 0.045)) * 2.0 - 1.0;
	return ramp * d * RELIEF * clamp(-p.y * 0.012, 0.15, 1.6);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.y += height(w.xz);
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz;
	// dune faces are bands of constant depth (the original's stepped dune faces): the tone table is read
	// at the row this point has on the default frame, with the band edges warped along x.
	float s = 40.0 / (40.0 - wpos.z);
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float warp = (vnoise(vec2(p.x * 0.02, p.y * 0.05)) - 0.5) * WARP * clamp(-p.y * 0.05, 0.0, 1.0);
	// Keep the distant gradient identical on both surfaces; fade only the detail.
	float detail = smoothstep(-560.0, -380.0, p.y);
	vec3 c = tone(row + warp * detail);
	float gcol = sky_column(wpos, CAMERA_POSITION_WORLD.x, s);
	float rip = vnoise(vec2(p.x * 0.35, p.y * 2.2)) * 0.5 + vnoise(vec2(p.x * 0.9, p.y * 6.0)) * 0.5;
	c *= 1.0 + (rip - 0.5) * 0.05 * detail;
	ALBEDO = mix(c, GLOW_RGB, sand_glow(gcol, row));
}
"""


static func _vec3_arr(a: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for v: Array in a:
		parts.append("vec3(%f, %f, %f)" % [v[0], v[1], v[2]])
	return "vec3[%d](%s)" % [a.size(), ", ".join(parts)]


static func _float_arr(a: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for v: float in a:
		parts.append("%f" % v)
	return "float[%d](%s)" % [a.size(), ", ".join(parts)]


static func col(hex: String) -> Color:
	return Color(hex)


func _ready() -> void:
	_environment()
	_sky()
	_ground()
	_chains()
	_dust()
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
	sh.code = SKY_SHADER.replace("GN", str(GROUND_ROWS.size())).replace("SKY_N", str(SKY_ROWS.size())).replace("EDGE_L_V", _vec3_arr(EDGE_L)).replace("EDGE_R_V", _vec3_arr(EDGE_R)).replace("EDGE_ROWS_V", _float_arr(EDGE_ROWS)).replace("GLOW_W", GLOW_W).replace("GLOW_A", GLOW_A)
	sm.shader = sh
	var stops: PackedVector3Array = PackedVector3Array()
	var rows: PackedFloat32Array = PackedFloat32Array()
	for i: int in SKY_ROWS.size():
		var c: Color = col(SKY_COLS[i])
		stops.append(Vector3(c.r, c.g, c.b))
		rows.append(float(SKY_ROWS[i]))
	sm.set_shader_parameter("stops", stops)
	sm.set_shader_parameter("rows", rows)
	var g: Color = col(SUN_GLOW)
	sm.set_shader_parameter("glow_col", Vector3(g.r, g.g, g.b))
	_ground_stops(sm)
	m.material_override = sm
	add_child(m)


func _ground() -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(1800, 620)
	p.subdivide_width = 180
	p.subdivide_depth = 120
	m.mesh = p
	m.position = Vector3(0, FLOOR_Y, -271) # z -581 .. +39, inside the camera's far plane
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	var gl: Color = col(SUN_GLOW)
	sh.code = GROUND_SHADER.replace("GLOW_RGB", "vec3(%f, %f, %f)" % [gl.r, gl.g, gl.b]).replace("GN", str(GROUND_ROWS.size())).replace("RELIEF", RELIEF).replace("WARP", WARP)
	sm.shader = sh
	_ground_stops(sm)
	m.material_override = sm
	m.custom_aabb = p.get_aabb().grow(1.0)
	add_child(m)


func _ground_stops(sm: ShaderMaterial) -> void:
	var gc: PackedVector3Array = PackedVector3Array()
	var gr: PackedFloat32Array = PackedFloat32Array()
	for i: int in GROUND_ROWS.size():
		var c: Color = col(GROUND_COLS[i])
		gc.append(Vector3(c.r, c.g, c.b))
		gr.append(float(GROUND_ROWS[i]))
	sm.set_shader_parameter("g_cols", gc)
	sm.set_shader_parameter("g_rows", gr)
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)


## Cheap dust: 36 CPU particles drifting just above the floor across the field and beyond (sand tone).
func _dust() -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = 36
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(30.0, 0.4, 3.0)
	p.position = Vector3(0.0, FLOOR_Y + 0.5, 1.0)
	p.direction = Vector3(-1, 0.05, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.3, 0.09)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dc: Color = col(GROUND_COLS[GROUND_COLS.size() - 1]).lightened(0.25)
	dc.a = 0.45
	mat.albedo_color = dc
	qm.material = mat
	p.mesh = qm
	p.custom_aabb = AABB(Vector3(-60, -2, -5), Vector3(120, 6, 10))
	add_child(p)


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
	const BEADS := 28
	var cd: Color = col(CHAIN_DARK)
	var sh: Shader = Shader.new() # toon sprite look: dark rim, 2 body tones, white highlight dot
	sh.code = CHAIN_SHADER
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = sh
	smat.set_shader_parameter("body", Vector3(cd.r, cd.g, cd.b))
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radial_segments = 14
	mesh.rings = 8
	for side: int in 2:
		var first: Vector3
		for i: int in BEADS: # past the lower edge even at 0.6 zoom
			var t: float = float(i) / 9.0 # 0..1 = visible part, beyond = outside the 320 frame
			var px: float = 47.0 - 47.0 * t * 1.0
			var row: float = 158.0 + 42.0 * t
			if side == 1:
				px = 320.0 - px
			var fp: Array = floor_point(px, row)
			var s: float = fp[1]
			var rad_px: float = 4.0 + 2.8 * t
			var r: float = rad_px * PX / s
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = smat
			var pos: Vector3 = fp[0]
			mi.position = Vector3(pos.x, FLOOR_Y + r * 0.45, pos.z)
			mi.scale = Vector3.ONE * r * 2.0
			add_child(mi)
			if i == 0:
				first = mi.position
			elif i == BEADS - 1:
				# The beads separate in projection on the far side of a pan.
				var cable := MeshInstance3D.new()
				var core := BoxMesh.new()
				core.size = Vector3(0.10, 0.10, first.distance_to(mi.position))
				cable.mesh = core
				cable.material_override = smat
				cable.position = (first + mi.position) * 0.5
				add_child(cable)
				cable.look_at(first)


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
