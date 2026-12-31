## 3D redraw of arena 2 (blue scaffolding), docs/design/ARENAS_3D.md. Own procedural geometry and shaders: only the colour
## numbers below were sampled from the original frame (hex means), no original pixel is stored.
## Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m. Real depth: a corridor of blue poles (r 0.09,
## x = +-6.9 m, every 8.25 m in z from +33 to the end wall at z = -41.25) joined by rope swags, a row of four posts and a grey
## cross beam at the far end (y 11.6), grey A-frame ladders behind the poles, a tiled floor to z = -203 and a night sky plane.
## The corridor simply continues towards the camera and two more pole rows stand outside it, so a wide frame shows more scaffold.
extends Node3D

const PX: float = 0.05
## Logical px per side beyond x 0..320 that carry arena content (checked 48:9, zoom 0.6 = +-890 px, ARENAS_3D.md); >= 400 required.
const LATERAL_PX: float = 880.0
const DIST: float = 40.0
const EYE_ROW: float = 111.0
const FLOOR_Y: float = 0.5
const POLE_X: float = 6.9
const POLE_R: float = 0.09
const POLE_TOP: float = 32.0
const STEP_Z: float = 8.25
const END_Z: float = -41.25
const Z_NEAR: float = 33.0
const BEAM_Y: float = 11.6
const RAIL_Y: float = 4.2
const RAIL_Z: float = -2.0
const ROPE_LEVELS: Array = [1.9, 4.2, 6.6, 9.0, 11.4]
const ROPE_SAG: float = 0.75
const BACK_X: Array = [-6.9, -3.95, -1.42, 1.11, 3.65, 6.9]
const OUTER_ROWS: Array = [24.0, 36.0]
const FLOOR_FAR: float = -203.0
const SKY_Z: float = -210.0
const LINE_STEP: float = 3.0

# TABLES-BEGIN
const BGL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0]
const BGL_COLS: Array[String] = ["#00030e", "#000a22", "#001f54", "#001d56", "#001643", "#00082f", "#00092f", "#001541", "#001347", "#00072f", "#000d3f", "#001551", "#000937", "#00021a", "#00021a", "#000636", "#000d47", "#00073b", "#00053b", "#000538", "#000d58", "#000c56", "#000334", "#000837", "#00042f", "#000229", "#00083d", "#00083d", "#001052", "#00073f", "#000530", "#00083f", "#000943", "#000a47", "#000e5d", "#00053c", "#000944", "#000d43", "#00053d", "#00093c", "#000f55", "#000951", "#000642"]
const BGC_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0]
const BGC_COLS: Array[String] = ["#000514", "#000c2d", "#000c27", "#00001b", "#000e27", "#001a4f", "#000c2f", "#000523", "#000523", "#000c3b", "#000c33", "#00143a", "#00144f", "#000109", "#000529", "#00062c", "#000a2f", "#000733", "#001046", "#001b55", "#000633", "#000a35", "#00052f", "#000429", "#00052d", "#00144e", "#001456", "#00072a", "#000c2e", "#000529", "#001449", "#000f35", "#000927", "#000c30", "#000327", "#001148", "#000526", "#001651", "#00084d", "#00021d", "#000d46", "#001a6b", "#000f5d"]
const BGR_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0]
const BGR_COLS: Array[String] = ["#000407", "#00040e", "#00040e", "#000c24", "#001e5b", "#000426", "#00041c", "#000312", "#00051c", "#00041d", "#000c2e", "#001b57", "#00215a", "#000a39", "#000528", "#000522", "#000830", "#000220", "#000629", "#00083d", "#000429", "#000327", "#000225", "#000328", "#000224", "#000225", "#000425", "#000321", "#000c2c", "#000825", "#000323", "#000320", "#00021d", "#010117", "#000119", "#000116", "#00001c", "#00021e", "#00011b", "#000527", "#000424", "#00031a", "#000215"]
const BGE_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0]
const BGE_COLS: Array[String] = ["#000412", "#000414", "#000010", "#00000b", "#000a1c", "#00145e", "#000115", "#000208", "#000103", "#000109", "#00042a", "#000430", "#000227", "#000129", "#00011c", "#000003", "#000002", "#000004", "#000951", "#000013", "#000004", "#000001", "#000001", "#000435", "#000012", "#000002", "#000213", "#000446", "#000020", "#00001b", "#000230", "#000009", "#00000d", "#00022b", "#000128", "#000230", "#00043d", "#000c50", "#001262", "#000e5c", "#000c57", "#00144b", "#00012c"]
const FLOOR_ROWS: Array = [122.0, 124.0, 126.0, 128.0, 130.0, 132.0, 134.0, 136.0, 138.0, 140.0, 142.0, 144.0, 146.0, 148.0, 150.0, 152.0, 154.0, 156.0, 158.0, 160.0, 162.0, 164.0, 166.0, 168.0, 170.0, 172.0, 174.0, 176.0, 178.0, 180.0, 182.0, 184.0, 186.0, 188.0, 190.0, 192.0, 194.0, 196.0, 198.0]
const FLOOR_COLS: Array[String] = ["#242c37", "#404e68", "#4c5d7c", "#3f4960", "#2c3242", "#44536e", "#4e5e7c", "#2a3c6a", "#131e42", "#3e454f", "#4e5459", "#3b4356", "#384259", "#38435c", "#343d54", "#3f4a62", "#3f4962", "#3c485c", "#435069", "#3e4a5f", "#3f4d62", "#3e4a62", "#374254", "#3f4d63", "#414e65", "#3f4a5c", "#373f56", "#343e58", "#313d58", "#3c485f", "#3a465a", "#3f4c68", "#37425b", "#3c475e", "#3d495f", "#414e67", "#424e67", "#424e68", "#434f68"]
const FLOORL_ROWS: Array = [122.0, 124.0, 126.0, 128.0, 130.0, 132.0, 134.0, 136.0, 138.0, 140.0, 142.0, 144.0, 146.0, 148.0, 150.0, 152.0, 154.0, 156.0, 158.0, 160.0, 162.0, 164.0, 166.0, 168.0, 170.0, 172.0, 174.0, 176.0, 178.0, 180.0, 182.0, 184.0, 186.0, 188.0, 190.0, 192.0, 194.0, 196.0, 198.0]
const FLOORL_COLS: Array[String] = ["#3a455c", "#31394b", "#101c3c", "#121e43", "#0f1a3e", "#1f2846", "#212a45", "#272f48", "#20283d", "#1f273e", "#262f49", "#252f4b", "#1b2440", "#212b49", "#29344d", "#2b3652", "#2c3651", "#2d3751", "#2e3a57", "#263353", "#273457", "#2d3952", "#29344e", "#283759", "#2f3a50", "#445167", "#3c4761", "#34415b", "#313e5a", "#3b485e", "#374457", "#475674", "#404d6b", "#3b475d", "#3b485d", "#3f4c62", "#3f4c62", "#3f4b63", "#404c65"]
const FLOORR_ROWS: Array = [122.0, 124.0, 126.0, 128.0, 130.0, 132.0, 134.0, 136.0, 138.0, 140.0, 142.0, 144.0, 146.0, 148.0, 150.0, 152.0, 154.0, 156.0, 158.0, 160.0, 162.0, 164.0, 166.0, 168.0, 170.0, 172.0, 174.0, 176.0, 178.0, 180.0, 182.0, 184.0, 186.0, 188.0, 190.0, 192.0, 194.0, 196.0, 198.0]
const FLOORR_COLS: Array[String] = ["#313a4e", "#44506e", "#3b4045", "#25282f", "#1c212a", "#47505d", "#515d79", "#556184", "#2f3648", "#2d3346", "#343b4f", "#353e4f", "#292f3d", "#2c3343", "#353c49", "#383f4c", "#373e4b", "#383e4b", "#383e49", "#363a44", "#363d4b", "#3d4555", "#2f3340", "#303744", "#40464c", "#383e4e", "#2f3446", "#333c55", "#303c57", "#3d4760", "#3e4860", "#364159", "#2b3346", "#3f4861", "#3e4962", "#45516d", "#46526f", "#46526e", "#46526e"]
const POLE_CORE: String = "#002c86"
const POLE_EDGE: String = "#000c4e"
const GREY_COL: String = "#414d65"
const ROPE_COL: String = "#00135c"
# TABLES-END
## Per-material gain (tuned against the measured region means, see the status table in ARENAS_3D.md).
const GAINS: Dictionary = {"bg": 1.0, "floor": 1.0, "pole": 0.93, "rope": 1.0, "grey": 1.25}

const COMMON: String = """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

## Sky plane and floor: base colour = measured row table (left / centre / right band by default-frame column) times structure.
const SURF: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 a_cols[NA];
uniform float a_rows[NA];
uniform vec3 b_cols[NA];
uniform vec3 c_cols[NA];
uniform vec3 d_cols[NA];
uniform float eye_y = 4.0;
uniform float gain = 1.0;
varying vec3 wpos;
""" + COMMON + """
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 tone(float row, float col) {
	int k = 0;
	for (int i = 1; i < NA; i++) { k += int(row >= a_rows[i]); }
	int k1 = min(k + 1, NA - 1);
	float t = clamp((row - a_rows[k]) / max(a_rows[k1] - a_rows[k], 0.001), 0.0, 1.0);
	float wl = 1.0 - smoothstep(70.0, 110.0, col);
	float wr = smoothstep(210.0, 250.0, col);
	vec3 l = mix(a_cols[k], a_cols[k1], t);
	vec3 m = mix(b_cols[k], b_cols[k1], t);
	vec3 r = mix(mix(c_cols[k], c_cols[k1], t), mix(d_cols[k], d_cols[k1], t), smoothstep(285.0, 300.0, col));
	return l * wl + r * wr + m * (1.0 - wl - wr);
}
void fragment() {
	float s = DIST_K / (DIST_K - wpos.z);
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float col = 160.0 + wpos.x * s / 0.05;
	vec3 c;
	float f = 1.0;
	if (ARMODE == 0) { // night sky: dark navy with wavy lighter streaks
		float w = fbm(vec2(wpos.x * 0.07 + 0.3 * sin(wpos.y * 0.4), wpos.y * 0.45));
		// Bend long streaks outside the measured frame instead of extruding
		// each boundary pixel across the entire ultrawide sky.
		float wing = smoothstep(150.0, 340.0, abs(col - 160.0));
		float offset = wing * (w - 0.5) * 14.0;
		c = tone(clamp(row + offset, 0.0, 126.0), col);

		f = 1.0 + (w - 0.5) * 0.5;
	} else { // floor: grey-blue tiles, dark joints parallel to the corridor
		c = tone(clamp(row, 122.0, 199.0), clamp(col, 0.0, 319.0));
		float u = (wpos.x / LINE_STEP);
		float d = abs((u - floor(u + 0.5)) * LINE_STEP);
		float line = 1.0 - smoothstep(0.05, 0.12 + 0.002 * max(-wpos.z, 0.0), d);
		float zc = wpos.z / 9.0;
		float dz = abs((zc - floor(zc + 0.5)) * 9.0);
		float lz = 1.0 - smoothstep(0.05, 0.1 + 0.002 * max(-wpos.z, 0.0), dz);
		f = 1.0 - 0.28 * max(line, lz * 0.15);
	}
	ALBEDO = clamp(c * f * gain, 0.0, 1.0);
}
"""

## Props (poles, ropes, grey steel): cylinder shading, dark edge to bright core, slightly dimmer with distance.
const PROP: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 edge = vec3(0.0, 0.05, 0.3);
uniform vec3 core = vec3(0.0, 0.17, 0.52);
uniform float gain = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c = mix(edge, core, smoothstep(0.12, 0.9, d));
	float k = 1.0 - 0.13 * clamp(-wpos.z / 41.0, 0.0, 1.0);
	// The right scaffold is less illuminated. Keep the falloff in world
	// space so a camera pan never sweeps a shadow over the steel.
	k *= 1.0 - 0.16 * smoothstep(6.0, 9.0, wpos.x);
	ALBEDO = clamp(c * gain * k, 0.0, 1.0);
}
"""

static func col(hex: String) -> Color:
	return Color(hex)


static func _vec3_arr(cols: Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for h: String in cols:
		var c: Color = col(h)
		out.append(Vector3(c.r, c.g, c.b))
	return out


## Plane scale at depth z (1 on the play plane).
static func plane_scale(z: float) -> float:
	return DIST / (DIST - z)


## World height of the screen row `row` (default frame) on the plane at depth z.
static func y_at_row(row: float, z: float) -> float:
	var eye: float = (200.0 - EYE_ROW) * PX
	return eye + ((200.0 - row) * PX - eye) / plane_scale(z)


## World point on the floor that the 2D picture shows at (px, row).
static func floor_point(px: float, row: float) -> Array:
	var eye: float = (200.0 - EYE_ROW) * PX
	var ph: float = (200.0 - row) * PX
	var s: float = (ph - eye) / (FLOOR_Y - eye)
	var z: float = DIST - DIST / s
	return [Vector3((px - 160.0) * PX / s, FLOOR_Y, z), s]


## Depth z of the floor row on the default frame.
static func row_to_z(row: float) -> float:
	return float(floor_point(160.0, row)[0].z)


func _ready() -> void:
	_environment()
	_sky_floor()
	_poles()
	_ropes()
	_steel()
	if "--arena3d-markers" in OS.get_cmdline_user_args():
		_markers()


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0.12)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _surf_material(mode: int, rows: Array, a: Array, b: Array, c: Array, d: Array, key: String) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = SURF.replace("NA", str(rows.size())).replace("ARMODE", str(mode)).replace("DIST_K", "%f" % DIST).replace("LINE_STEP", "%f" % LINE_STEP)
	sm.shader = sh
	var pa: PackedFloat32Array = PackedFloat32Array()
	for r: float in rows:
		pa.append(r)
	sm.set_shader_parameter("a_rows", pa)
	sm.set_shader_parameter("a_cols", _vec3_arr(a))
	sm.set_shader_parameter("b_cols", _vec3_arr(b))
	sm.set_shader_parameter("c_cols", _vec3_arr(c))
	sm.set_shader_parameter("d_cols", _vec3_arr(d))
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)
	sm.set_shader_parameter("gain", float(GAINS[key]))
	return sm


func _prop_material(edge: String, core: String, key: String) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = PROP
	sm.shader = sh
	var e: Color = col(edge)
	var c: Color = col(core)
	sm.set_shader_parameter("edge", Vector3(e.r, e.g, e.b))
	sm.set_shader_parameter("core", Vector3(c.r, c.g, c.b))
	sm.set_shader_parameter("gain", float(GAINS[key]))
	return sm


func _quad(pts: Array, mat: Material) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	for k: int in range(1, pts.size() - 1):
		for p: Vector3 in [pts[0], pts[k], pts[k + 1]]:
			verts.append(p)
			norms.append(Vector3.UP)
	var am: ArrayMesh = ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-800, -5, -300), Vector3(1600, 200, 400))
	add_child(mi)


func _sky_floor() -> void:
	var sky: ShaderMaterial = _surf_material(0, BGC_ROWS, BGL_COLS, BGC_COLS, BGR_COLS, BGE_COLS, "bg")
	_quad([Vector3(-900, -20, SKY_Z), Vector3(900, -20, SKY_Z), Vector3(900, 400, SKY_Z), Vector3(-900, 400, SKY_Z)], sky)
	var fl: ShaderMaterial = _surf_material(1, FLOOR_ROWS, FLOORL_COLS, FLOOR_COLS, FLOORR_COLS, FLOORR_COLS, "floor")
	_quad([Vector3(-900, FLOOR_Y, 39.5), Vector3(900, FLOOR_Y, 39.5), Vector3(900, FLOOR_Y, FLOOR_FAR), Vector3(-900, FLOOR_Y, FLOOR_FAR)], fl)


## Tube (or square beam: sides 4) from a to b, appended to the arrays of one mesh.
func _tube(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, r: float, sides: int, rot: float = 0.0, r2: float = -1.0) -> void:
	# Ropes follow a vertical parabola. Sweep a fixed ring along each bay
	# so adjacent sections share vertices rather than leaving open elbows.
	var axis: Vector3 = b - a
	if sides == 5:
		axis.y = 0.0
	var ax: Vector3 = axis.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var u: Vector3 = ax.cross(ref).normalized()
	var w: Vector3 = ax.cross(u).normalized()
	for i: int in sides:
		var t0: float = rot + TAU * float(i) / float(sides)
		var t1: float = rot + TAU * float(i + 1) / float(sides)
		var d0: Vector3 = u * cos(t0) + w * sin(t0)
		var d1: Vector3 = u * cos(t1) + w * sin(t1)
		var rb: float = r if r2 < 0.0 else r2
		var q: Array = [a + d0 * r, b + d0 * rb, b + d1 * rb, a + d1 * r]
		var nn: Array = [d0, d0, d1, d1]
		if sides == 4:
			nn.fill((d0 + d1).normalized())
			# Close the steel ends at ladder peaks and crossbar overhangs.
			v.append_array(PackedVector3Array([a, q[0], q[3], b, q[2], q[1]]))
			n.append_array(PackedVector3Array([-ax, -ax, -ax, ax, ax, ax]))
		for k: int in [0, 1, 2, 0, 2, 3]:
			v.append(q[k])
			n.append(nn[k])


func _mesh(v: PackedVector3Array, n: PackedVector3Array, mat: Material) -> void:
	var am: ArrayMesh = ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-800, -5, -300), Vector3(1600, 200, 400))
	add_child(mi)


func _pole_zs() -> Array:
	var zs: Array = []
	var z: float = Z_NEAR
	while z >= END_Z - 0.01:
		zs.append(z)
		z -= STEP_Z
	return zs


func _rows_x() -> Array:
	var xs: Array = [-POLE_X, POLE_X]
	for o: float in OUTER_ROWS:
		xs.append(-o)
		xs.append(o)
	return xs


func _poles() -> void:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	for x: float in _rows_x():
		for z: float in _pole_zs():
			_tube(v, n, Vector3(x, FLOOR_Y + 1.3, z), Vector3(x, POLE_TOP, z), POLE_R, 12)
			_tube(v, n, Vector3(x, FLOOR_Y, z), Vector3(x, FLOOR_Y + 1.3, z), POLE_R * 2.3, 12, 0.0, POLE_R)
	# end wall: four posts between the corner poles, up to the cross beam
	for x: float in BACK_X.slice(1, -1):
		_tube(v, n, Vector3(x, FLOOR_Y, END_Z), Vector3(x, BEAM_Y, END_Z), POLE_R, 12)
	_mesh(v, n, _prop_material(POLE_EDGE, POLE_CORE, "pole"))


## Rope swags between neighbouring poles of every row (catenary-like sag).
func _ropes() -> void:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var zs: Array = _pole_zs()
	for x: float in _rows_x():
		for k: int in range(zs.size() - 1):
			for y0: float in ROPE_LEVELS:
				_swag(v, n, Vector3(x, y0, zs[k]), Vector3(x, y0, zs[k + 1]))
	for k: int in range(BACK_X.size() - 1):
		for y0: float in ROPE_LEVELS:
			if y0 < BEAM_Y:
				_swag(v, n, Vector3(BACK_X[k], y0, END_Z), Vector3(BACK_X[k + 1], y0, END_Z))
	_mesh(v, n, _prop_material(ROPE_COL, ROPE_COL, "rope"))


func _swag(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var prev: Vector3 = a
	var segs: int = 6
	for i: int in range(1, segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t)
		p.y -= ROPE_SAG * 4.0 * t * (1.0 - t)
		_tube(v, n, prev, p, 0.06, 5)
		prev = p


func _a_frame(v: PackedVector3Array, n: PackedVector3Array, x: float, z: float, h: float, half: float) -> void:
	var apex: Vector3 = Vector3(x, h, z)
	_tube(v, n, apex, Vector3(x - half, FLOOR_Y, z), 0.14, 4, PI / 4.0)
	_tube(v, n, apex, Vector3(x + half, FLOOR_Y, z), 0.14, 4, PI / 4.0)
	for i: int in range(1, 7):
		var t: float = float(i) / 7.0
		var y: float = lerpf(h, FLOOR_Y, t)
		var hw: float = half * t
		_tube(v, n, Vector3(x - hw, y, z), Vector3(x + hw, y, z), 0.07, 4, PI / 4.0)


## Grey steel: the cross beam at the end wall, a rail across the corridor, A-frame ladders behind the poles.
func _steel() -> void:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	_tube(v, n, Vector3(-POLE_X - 0.2, BEAM_Y, END_Z), Vector3(POLE_X + 0.2, BEAM_Y, END_Z), 0.22, 4, PI / 4.0)
	_tube(v, n, Vector3(-POLE_X, RAIL_Y, RAIL_Z), Vector3(POLE_X, RAIL_Y, RAIL_Z), 0.07, 4, PI / 4.0)
	# Return the floating rail to the front posts; the gap opens on pans.
	for x: float in [-POLE_X, POLE_X]:
		_tube(v, n, Vector3(x, RAIL_Y, RAIL_Z), Vector3(x, RAIL_Y, 0), 0.07, 4, PI / 4.0)
	for x: float in [-5.2, 0.4, 5.2]:
		_a_frame(v, n, x, END_Z - 6.0, 11.8, 1.3)
	for s: float in [-1.0, 1.0]:
		for z: float in [-16.0, -30.0, -44.0]:
			_a_frame(v, n, s * 9.4, z, 10.5, 2.4)
	_mesh(v, n, _prop_material("#2a3446", GREY_COL, "grey"))


## Dev: ArenaView3D.GUIDE_RECTS as cyan unshaded boxes ON the play plane (z = 0).
func _markers() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 1, 1)
	mat.no_depth_test = true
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
