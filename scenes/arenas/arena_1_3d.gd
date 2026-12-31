## 3D redraw of arena 1 (dark tunnel), docs/design/ARENAS_3D.md. Own procedural geometry and shaders: only the
## colour numbers below were sampled from the original frame (row means, hex); no original pixel is stored.
## Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m. Real depth: a tiled floor, two brick side
## walls at x = +-WALL_X that run from z = +39 to the far end, vault ribs repeating every RIB_STEP metres
## along the left wall (the original's perspective gives 5.4 m), and the far end at z = BACK_Z with the black rim and its
## five spikes under the blue streaked sky. The tunnel simply continues towards the camera, so a wide frame shows
## more wall, ribs and floor instead of a void.
extends Node3D

const PX: float = 0.05
## Logical px per side beyond x 0..320 that carry arena content (checked 48:9, zoom 0.6 = +-890 px, ARENAS_3D.md); >= 400 required.
const LATERAL_PX: float = 880.0
const DIST: float = 40.0
const EYE_ROW: float = 100.0 # vanishing row (floor joints / wall-floor lines converge on it)
const FLOOR_Y: float = 0.5 # row 190 at z = 0
const WALL_X: float = 8.6 # wall-floor junction: col 319 at row 183, col 233 at row 137
const BACK_Z: float = -60.0 # far end: plane scale 0.4, the black rim spans screen cols 91..229
const TOP_Y: float = 27.0 # far plane reaches y=25.83 at zoom 0.6
const RIB_Z0: float = -4.9 # first rib (screen col 7), then every 5.4 m (cols 23, 38, 53, 62, 68, 74, 79, 83)
const RIB_STEP: float = 5.4
const RIB_Y0: float = 6.3
const RIB_Y1: float = 9.5

# TABLES-BEGIN
const FLOOR_ROWS: Array = [126.0, 128.0, 130.0, 132.0, 134.0, 136.0, 138.0, 140.0, 142.0, 144.0, 146.0, 148.0, 150.0, 152.0, 154.0, 156.0, 158.0, 160.0, 162.0, 164.0, 166.0, 168.0, 170.0, 172.0, 174.0, 176.0, 178.0, 180.0, 182.0, 184.0, 186.0, 188.0, 190.0, 192.0, 194.0, 196.0, 198.0]
const FLOOR_COLS: Array[String] = ["#110e0a", "#151410", "#171612", "#191713", "#1f1a16", "#231c18", "#27201b", "#342c27", "#423730", "#4e4239", "#53473f", "#5e5048", "#66574e", "#6b5b51", "#6e5f53", "#726356", "#766758", "#766658", "#7a6a5c", "#7a6a5a", "#7b6b5d", "#7a6b5f", "#76675b", "#807062", "#7a695c", "#736457", "#766659", "#7a695c", "#726256", "#7c6c5f", "#827164", "#7c6b5d", "#77675a", "#7b6b5e", "#7c6b5f", "#837163", "#756558"]
const WL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0, 199.0]
const WL_COLS: Array[String] = ["#000019", "#02021e", "#040426", "#070939", "#0d1042", "#111558", "#181f63", "#1a2165", "#181f64", "#181f61", "#181e5e", "#131957", "#141a55", "#11174f", "#10154c", "#0f1346", "#0f1343", "#0d103d", "#0b0e37", "#0a0d36", "#05062c", "#04051d", "#01010f", "#000008", "#000007", "#010102", "#050403", "#070504", "#080706", "#090706", "#040302", "#110e0b", "#16130f", "#181410", "#16130f", "#0a0907", "#211c17", "#2a241e", "#27211b", "#1e1a15", "#0e0c09", "#201c17", "#2e2721", "#2a231f", "#211c18", "#181511", "#1e1a16", "#302924", "#2e2722", "#221d18", "#1d1915", "#201b17", "#2c2620", "#39302a", "#493f38", "#594c44", "#6a5c50", "#6c5d51", "#726457", "#756657", "#756559", "#736456", "#7e6d5f", "#746557", "#766759", "#79695c", "#6c5d52", "#615449"]
const WR_ROWS: Array = [30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0, 199.0]
const WR_COLS: Array[String] = ["#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#010000", "#060504", "#0a0807", "#0a0807", "#0a0907", "#0d0b09", "#0e0c0a", "#1c1814", "#201b17", "#1a1612", "#191511", "#16130f", "#28231d", "#352c27", "#251f1a", "#201a16", "#211b16", "#2d2621", "#383029", "#2c2520", "#231d19", "#1f1a16", "#29231d", "#3b322b", "#342c26", "#251f1a", "#241f19", "#2c2520", "#342c25", "#352d27", "#312923", "#3b332b", "#4b4138", "#66584c", "#706154", "#736358", "#776759", "#77675b", "#756558", "#817062", "#726256", "#7a6a5d", "#79695c", "#716155", "#695a4f"]
const TOPC_ROWS: Array = [0.0, 2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0, 32.0, 34.0, 36.0, 38.0, 40.0, 42.0, 44.0, 46.0, 48.0, 50.0, 52.0, 54.0, 56.0, 58.0, 60.0, 62.0, 64.0]
const TOPC_COLS: Array[String] = ["#0f135b", "#0b0c52", "#0a0a51", "#0c0e53", "#0d0f4e", "#0b0e47", "#06063c", "#06063b", "#06063a", "#050538", "#040535", "#040433", "#03032e", "#030229", "#020224", "#01011f", "#000016", "#00000e", "#000008", "#000004", "#000002", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000002", "#000007", "#000009", "#00000b", "#00000b", "#00000b"]
const TOPL_ROWS: Array = [0.0, 2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0, 32.0, 34.0, 36.0, 38.0, 40.0, 42.0, 44.0, 46.0, 48.0, 50.0, 52.0, 54.0, 56.0, 58.0, 60.0, 62.0, 64.0]
const TOPL_COLS: Array[String] = ["#0c0f51", "#0d0f51", "#0c0e50", "#0b0d4f", "#0b0e4e", "#0b0e4b", "#0b0e4a", "#0b0e48", "#0a0d46", "#0a0c44", "#090c44", "#0a0d46", "#0a0c45", "#0a0d47", "#0a0d46", "#0a0c45", "#0b0d43", "#0a0c3e", "#090b39", "#0a0d36", "#0d1136", "#0f1338", "#10143a", "#10153a", "#10153a", "#0f1438", "#0f1337", "#0e1237", "#0e123b", "#0d113a", "#0c0f38", "#0b0e3a", "#0b0e3e"]
const DARK_ROWS: Array = [60.0, 64.0, 68.0, 72.0, 76.0, 80.0, 84.0, 88.0, 92.0, 96.0, 100.0, 104.0, 108.0, 112.0, 116.0, 120.0, 124.0, 128.0, 132.0, 136.0]
const DARK_COLS: Array[String] = ["#000004", "#000001", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#010100", "#060602", "#0d0a06", "#14130f", "#1a1713", "#231b17"]
# TABLES-END
## Per-material gain (tuned against the measured region means, see the status table in ARENAS_3D.md).
const GAINS: Dictionary = {"floor": 1.0, "wl": 1.04, "wr": 1.02, "back": 1.0, "rib": 1.09}
## Floor tile joints: rows of the horizontal joints on the default frame (read off the original) and the joint pitch across.
const JOINT_ROWS: Array = [272.0, 258.0, 246.0, 235.0, 225.0, 216.0, 208.0, 202.0, 196.0, 190.0, 184.0, 178.0, 172.0, 166.0, 160.0, 155.0, 151.0, 147.0, 143.0, 139.0, 135.0, 132.0]
const JOINT_PITCH_X: float = 1.5 # 31.7 px at row 197, 29.5 at row 190

const COMMON: String = """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

## One shader for every surface: base colour = the measured row table read at the row the point has on the default
## frame; detail (mode) is zero-mean brick / tile / rib structure in world units.
const SURF: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 a_cols[NA];
uniform float a_rows[NA];
uniform vec3 b_cols[NB];
uniform float b_rows[NB];
uniform float eye_y = 4.0;
uniform float gain = 1.0;
uniform float flick = 0.0;
varying vec3 wpos;
""" + COMMON + """
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 toneA(float row) {
	vec3 c = a_cols[0];
	for (int k = 1; k < NA; k++) {
		float t = clamp((row - a_rows[k - 1]) / (a_rows[k] - a_rows[k - 1]), 0.0, 1.0);
		c = mix(c, a_cols[k], t * step(a_rows[k - 1], row));
	}
	return c;
}
vec3 toneB(float row) {
	vec3 c = b_cols[0];
	for (int k = 1; k < NB; k++) {
		float t = clamp((row - b_rows[k - 1]) / (b_rows[k] - b_rows[k - 1]), 0.0, 1.0);
		c = mix(c, b_cols[k], t * step(b_rows[k - 1], row));
	}
	return c;
}
// bricks: u along the wall (z), v = height; courses 0.8 m, bricks 1.7 m, running bond
float brick(float u, float v, float seed) {
	float cv = v / 0.8; float ci = floor(cv); float yy = fract(cv);
	float xo = u / 1.7 + mod(ci, 2.0) * 0.5; float bi = floor(xo); float xx = fract(xo);
	float f = 0.93 + 0.14 * hash(vec2(bi, ci) + seed);
	f *= mix(0.55, 1.0, smoothstep(0.0, 0.07, yy)) * mix(0.62, 1.0, smoothstep(0.0, 0.03, min(xx, 1.0 - xx)));
	f *= 1.0 + (fbm(vec2(u * 1.3, v * 4.0) + seed) - 0.5) * 0.25;
	return f;
}
void fragment() {
	float s = DIST_K / (DIST_K - wpos.z);
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float col = 160.0 + wpos.x * s / 0.05;
	vec3 c = vec3(0.0);
	float f = 1.0;
	if (ARMODE == 0) { // floor: tiles (joints at the measured rows / pitch), fading into the dark
		c = toneA(row);
		float jx = abs(fract(wpos.x / JPITCH + 0.5) - 0.5) * JPITCH;
		float lx = 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.06, jx));
		float ly = 1.0;
		for (int k = 0; k < NJ; k++) {
			float zj = j_z[k];
			ly *= 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.14 * s, abs(wpos.z - zj)));
		}
		float gr = 1.0 + (fbm(wpos.xz * 2.2) - 0.5) * 0.18;
		float patch = smoothstep(179.0, 185.0, row) * (1.0 - smoothstep(199.0, 210.0, row)) * ((1.0 - smoothstep(70.0, 100.0, col)) + smoothstep(216.0, 246.0, col));
		f = lx * ly * gr * (1.0 + 0.02 * patch * (mod(floor(TIME * 5.0), 2.0) * 2.0 - 1.0));
	} else if (ARMODE == 1 || ARMODE == 2) { // side walls: bricks below the lit edge, vault above
		float side = ARMODE == 1 ? -1.0 : 1.0;
		float rq = 200.0 - (eye_y + (wpos.y - eye_y) * 0.9) / 0.05;
		float hz = ARMODE == 1 ? 6.9 + 0.15 * wpos.z : 7.9 + 0.27 * (wpos.z + 3.3);
		float lit = 1.0 - smoothstep(hz - 0.5, hz + 0.5, wpos.y);
		float vw = ARMODE == 1 ? smoothstep(14.0, 40.0, col) * (1.0 - smoothstep(60.0, 76.0, row)) : 0.0;
		vec3 base = mix(toneA(rq), toneB(row), vw);
		c = base;
		f = mix(0.14, brick(wpos.z, wpos.y, 2.0 + side), lit);
		if (ARMODE == 1) {
			f = mix(f, mix(0.65, 1.0, vw), smoothstep(6.0, 6.4, wpos.y));
			// Roll the vault into shadow before it meets the end plane.
			f *= mix(1.0, smoothstep(-60.0, -49.0, wpos.z), smoothstep(6.2, 8.0, wpos.y));
		}
		// Keep the bright floor samples out of the near lateral brickwork.
		f *= 1.0 - 0.48 * smoothstep(155.0, 180.0, rq) * smoothstep(-4.0, 8.0, wpos.z);
	} else if (ARMODE == 3) { // far end: sky above the black rim, spikes
		float tx = abs(fract(wpos.x / 2.6 + 0.5) - 0.5) * 2.0; // 0 at tooth centre, 1 between
		float edge = 9.75 + (1.0 - tx) * 3.65;
		if (wpos.y > edge) {
			c = toneA(row) * 1.28; // Sky only: compensate for the narrower crown.
			f = 1.0 + (fbm(vec2(wpos.x * 0.35 + TIME * 0.02, wpos.y * 2.6)) - 0.5) * 0.5;
		} else {
			c = toneB(row);
		}
		if (row >= 62.0) { c = toneB(row); f = 1.0; }
		f *= 1.0 - smoothstep(6.5, 8.6, abs(wpos.x)) * (1.0 - smoothstep(60.0, 100.0, row));
	} else { // Blue light reaches the left spring of the vault only.
		float rq = 200.0 - (eye_y + (wpos.y - eye_y) * 0.9) / 0.05;
		c = toneA(max(10.0, rq));
		f = 1.04 + (fbm(vec2(wpos.z * 2.0, wpos.y * 3.0)) - 0.5) * 0.3;
		f *= mix(0.83, 1.0, abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).x));
		f *= 1.0 - smoothstep(-8.0, -2.0, wpos.x);
	}
	ALBEDO = clamp(c * f * gain, 0.0, 1.0);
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
	_floor()
	_walls()
	_back()
	_ribs()
	if "--arena3d-markers" in OS.get_cmdline_user_args():
		_markers()


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _material(a_rows: Array, a_cols: Array, b_rows: Array, b_cols: Array, mode: int, key: String) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	var jz: PackedFloat32Array = PackedFloat32Array()
	var jl: String = ""
	for r: float in JOINT_ROWS:
		jz.append(row_to_z(r))
		jl += "" if jl == "" else ", "
		jl += "%f" % row_to_z(r)
	var code: String = SURF.replace("NA", str(a_rows.size())).replace("NB", str(b_rows.size())).replace("ARMODE", str(mode)).replace("DIST_K", "%f" % DIST)
	code = code.replace("NJ", str(JOINT_ROWS.size())).replace("JPITCH", "%f" % JOINT_PITCH_X)
	code = code.replace("void vertex()", "const float j_z[%d] = float[](%s);\nvoid vertex()" % [JOINT_ROWS.size(), jl])
	sh.code = code
	sm.shader = sh
	var pa: PackedFloat32Array = PackedFloat32Array()
	for r: float in a_rows:
		pa.append(r)
	var pb: PackedFloat32Array = PackedFloat32Array()
	for r: float in b_rows:
		pb.append(r)
	sm.set_shader_parameter("a_cols", _vec3_arr(a_cols))
	sm.set_shader_parameter("a_rows", pa)
	sm.set_shader_parameter("b_cols", _vec3_arr(b_cols))
	sm.set_shader_parameter("b_rows", pb)
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)
	sm.set_shader_parameter("gain", float(GAINS[key]))
	return sm


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: Material) -> MeshInstance3D:
	var am: ArrayMesh = ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([a, b, c, a, c, d])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-800, -5, -300), Vector3(1600, 60, 400))
	add_child(mi)
	return mi


func _floor() -> void:
	var mat: ShaderMaterial = _material(FLOOR_ROWS, FLOOR_COLS, FLOOR_ROWS, FLOOR_COLS, 0, "floor")
	_quad(Vector3(-WALL_X - 1.0, FLOOR_Y, 39.0), Vector3(WALL_X + 1.0, FLOOR_Y, 39.0), Vector3(WALL_X + 1.0, FLOOR_Y, BACK_Z), Vector3(-WALL_X - 1.0, FLOOR_Y, BACK_Z), mat)


## Side walls at x = +-WALL_X from the far end to z = +39, FLOOR_Y .. TOP_Y.
func _walls() -> void:
	var ml: ShaderMaterial = _material(WL_ROWS, WL_COLS, TOPL_ROWS, TOPL_COLS, 1, "wl")
	var mr: ShaderMaterial = _material(WR_ROWS, WR_COLS, WR_ROWS, WR_COLS, 2, "wr")
	_quad(Vector3(-WALL_X, FLOOR_Y, BACK_Z), Vector3(-WALL_X, FLOOR_Y, 39.0), Vector3(-WALL_X, TOP_Y, 39.0), Vector3(-WALL_X, TOP_Y, BACK_Z), ml)
	_quad(Vector3(WALL_X, FLOOR_Y, 39.0), Vector3(WALL_X, FLOOR_Y, BACK_Z), Vector3(WALL_X, TOP_Y, BACK_Z), Vector3(WALL_X, TOP_Y, 39.0), mr)


## Far end: sky (blue, streaked) above the black rim whose five spikes point up.
func _back() -> void:
	var mat: ShaderMaterial = _material(TOPC_ROWS, TOPC_COLS, DARK_ROWS, DARK_COLS, 3, "back")
	_quad(Vector3(-WALL_X - 1.0, FLOOR_Y, BACK_Z), Vector3(WALL_X + 1.0, FLOOR_Y, BACK_Z), Vector3(WALL_X + 1.0, TOP_Y, BACK_Z), Vector3(-WALL_X - 1.0, TOP_Y, BACK_Z), mat)


## Sweep a rectangular section around the vault. The last rib fills to
## the roof so the sky cannot leak over it on wide views.
func _vault_mesh(end_wall: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const STEPS := 40
	var previous := PackedVector3Array()
	for i in range(-1, STEPS + 2):
		var angle := PI * clampi(i, 0, STEPS) / STEPS
		var radial := Vector3(-cos(angle), sin(angle), 0)
		var base := Vector3.UP * (RIB_Y0 if i < 0 or i > STEPS else RIB_Y1)
		var inner := base + radial * (WALL_X - 0.545)
		var outer := base + radial * (WALL_X + 0.005)
		if end_wall and i >= 0 and i <= STEPS:
			outer.y = TOP_Y
		var depth := Vector3.BACK * 1.55
		var ring := PackedVector3Array([outer + depth, inner + depth, inner - depth, outer - depth])
		if i == -1 or i == STEPS + 1:
			for index in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(ring[index])
		if not previous.is_empty():
			for j in 4:
				var k := (j + 1) % 4
				for v in [previous[j], ring[j], ring[k], previous[j], ring[k], previous[k]]:
					st.add_vertex(v)
		previous = ring
	st.generate_normals()
	return st.commit()


func _ribs() -> void:
	var mat: ShaderMaterial = _material(WL_ROWS, WL_COLS, WL_ROWS, WL_COLS, 4, "rib")
	var rib := _vault_mesh(false)
	var z: float = RIB_Z0 + RIB_STEP * 7.0
	while z > BACK_Z + 4.0:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _vault_mesh(true) if z - RIB_STEP <= BACK_Z + 4.0 else rib
		mi.material_override = mat
		mi.position.z = z
		add_child(mi)
		z -= RIB_STEP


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
