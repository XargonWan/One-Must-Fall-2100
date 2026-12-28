## 3D redraw of arena 0 (stone room), docs/design/ARENAS_3D.md. Own procedural geometry and shaders: only the
## colour numbers below were sampled from the original frame (row means, hex); no original pixel is stored.
## Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m. Real depth: the back wall (stone
## courses + crowd gallery) stands at z = BACK_Z, the side walls are fins at x = +-FIN_X that run from the back
## wall to past the camera plane, the ceiling grid and the blue floor are planes. Beyond the fins the hall
## simply continues (wall courses, gallery, ceiling, floor, next fins every 2 * FIN_X) so a wide frame shows
## the same room instead of a void.
extends Node3D

const PX: float = 0.05
## Logical px per side beyond x 0..320 that carry arena content (checked 48:9, zoom 0.6 = +-890 px, ARENAS_3D.md); >= 400 required.
const LATERAL_PX: float = 880.0
const DIST: float = 40.0
const EYE_ROW: float = 151.4 # vanishing row of this room (fits wall top/bottom rows 72 / 180 at BACK_Z)
const FLOOR_Y: float = 0.5 # row 190 at z = 0
const BACK_Z: float = -14.0 # back wall depth: plane scale 40/54 = 0.741, corners at screen x 43 / 277
const FIN_X: float = 8.0
const WALL_TOP_ROW: float = 72.0 # back wall / gallery edge, as seen on the default frame
const CEIL_ROW: float = 29.0 # gallery / ceiling edge at the back wall
const FIN_NEAR_Z: float = 39.0
const FIN_NEAR_ROW: float = 15.0 # side-wall top edge at z = 0 (the slope towards the camera lowers the cove)

# TABLES-BEGIN
const CEIL_ROWS: Array = [0.0, 2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0]
const CEIL_COLS: Array[String] = ["#0c5d71", "#165466", "#0c5a6d", "#0f5467", "#105b6e", "#0f5769", "#11596b", "#1b5666", "#1b5463", "#115869", "#115464", "#125868", "#174c5b", "#104e5f", "#194755", "#23282d"]
const GAL_ROWS: Array = [27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0]
const GAL_COLS: Array[String] = ["#0b6075", "#272b30", "#1e1f22", "#1f1e1f", "#232424", "#222228", "#1d1b1e", "#232222", "#1d1e1e", "#202122", "#242424", "#1f1f22", "#292825", "#222224", "#35312d", "#3a3c3f", "#555e69"]
const WALL_ROWS: Array = [69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0]
const WALL_COLS: Array[String] = ["#29251f", "#2b2a2c", "#384049", "#39424a", "#3c444d", "#424b54", "#475059", "#49525c", "#535c66", "#555f68", "#58626c", "#616b77", "#616c77", "#646f7b", "#66727e", "#687581", "#63707a", "#6f7e8b", "#72818e", "#6f7d8a", "#748390", "#73828f", "#72818d", "#7a8996", "#82929f", "#81919c", "#82919e", "#8696a3", "#8797a3", "#7e8d99", "#899aa8", "#8798a5", "#84949f", "#83939e", "#8899a5", "#8999a5", "#798894", "#313759", "#000068"]
const FLOOR_ROWS: Array = [181.0, 183.0, 185.0, 187.0, 189.0, 191.0, 193.0, 195.0, 197.0, 199.0]
const FLOOR_COLS: Array[String] = ["#0e104f", "#000068", "#000072", "#000077", "#00007a", "#000079", "#00007b", "#000079", "#00007b", "#00007c"]
const SIDEL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0, 199.0]
const SIDEL_COLS: Array[String] = ["#114c5e", "#174451", "#1d4751", "#1a353e", "#1c2f35", "#20272b", "#202323", "#20211e", "#1f1f20", "#202023", "#202125", "#202224", "#21221f", "#1f201d", "#1f211e", "#1f201c", "#1f2120", "#242729", "#282a31", "#2c2f36", "#2f333b", "#2d3138", "#30363e", "#31363e", "#343c44", "#333a43", "#31373f", "#31373e", "#343b44", "#384149", "#3b434c", "#3d464f", "#464e59", "#404853", "#485059", "#464e57", "#414952", "#3d464f", "#475059", "#505964", "#525b65", "#505862", "#545d69", "#535c66", "#525b64", "#525b64", "#515b65", "#515a65", "#545d67", "#4c555f", "#4e5761", "#4d5660", "#4d565f", "#4b545e", "#4d5660", "#535d67", "#515a64", "#525a65", "#515a65", "#535b66", "#505962", "#4e5760", "#3d455b", "#282c5e", "#111461", "#000066", "#00006e", "#000071"]
const SIDER_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0, 199.0]
const SIDER_COLS: Array[String] = ["#104e5f", "#154857", "#14404c", "#19363e", "#192f38", "#1e292f", "#1e2222", "#1f2120", "#1d1f20", "#1f1f22", "#1d1e21", "#202222", "#20211f", "#20211e", "#202221", "#202221", "#202222", "#212423", "#25272d", "#292c31", "#2c2f37", "#2b2f36", "#2e323a", "#2f333b", "#323841", "#333a43", "#30363e", "#31383f", "#323941", "#353d46", "#373e47", "#373f47", "#3d4650", "#434b55", "#444c57", "#464e58", "#464f58", "#48515b", "#414a52", "#4a535c", "#4f5862", "#4c555e", "#4f5862", "#4d5660", "#485059", "#4a525b", "#464e58", "#57616b", "#5a636e", "#57616c", "#565f6a", "#59626c", "#59636e", "#59636e", "#58616c", "#5c6772", "#5d6873", "#5e6972", "#606a75", "#5f6974", "#616c78", "#57616e", "#373e61", "#1a1d5c", "#040463", "#00006c", "#000075", "#000076"]
# TABLES-END
## Per-material gain (tuned against the measured region means, see the status table in ARENAS_3D.md).
const GAINS: Dictionary = {"ceil": 1.06, "gal": 1.07, "wall": 0.992, "side": 1.03, "floor": 1.0}
## Linear drift of the gain per 100 default-frame rows around row 100 (the stone detail darkens the lower, brighter courses more).
const SLOPES: Dictionary = {"ceil": 0.0, "gal": 0.0, "wall": 0.103, "side": 0.0, "floor": 0.0}
const LAMP_COL: String = "#ffffff"

const COMMON: String = """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

## One shader for every surface: the base colour is the measured row table read at the row this point has on
## the default frame (so the colours match the original row by row); the detail pattern (mode) is zero-mean
## stone / grid structure in world units.
const SURF: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 t_cols[TN];
uniform float t_rows[TN];
uniform float eye_y = 2.43;
uniform float gain = 1.0;
uniform float gain_slope = 0.0;
uniform float row_max = 400.0; // the fins keep their wall colour below the floor line instead of fading to the floor table
uniform float side = 0.0; // -1 left fin, +1 right fin, 0 = centre surfaces
varying vec3 wpos;
""" + COMMON + """
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 tone(float row) {
	vec3 c = t_cols[0];
	for (int k = 1; k < TN; k++) {
		float t = clamp((row - t_rows[k - 1]) / (t_rows[k] - t_rows[k - 1]), 0.0, 1.0);
		c = mix(c, t_cols[k], t * step(t_rows[k - 1], row));
	}
	return c;
}
// stone courses: u = distance along the wall, v = height. Returns brightness factor (mean ~1).
float stone(float u, float v, float seed) {
	float ch = 1.46; float bw = 2.56;
	float cv = (7.79 - v) / ch;
	float ci = floor(cv);
	float yy = fract(cv);
	float xo = u + mod(ci, 2.0) * bw * 0.5;
	float bi = floor(xo / bw);
	float xx = fract(xo / bw);
	float f = 0.96 + 0.08 * hash(vec2(bi, ci) + seed);
	float hj = smoothstep(0.0, 0.03, yy) * smoothstep(1.0, 0.97, yy);
	float vj = smoothstep(0.0, 0.015, xx) * smoothstep(1.0, 0.985, xx);
	f *= mix(0.80, 1.0, hj) * mix(0.82, 1.0, vj);
	f *= 1.0 + 0.06 * smoothstep(0.0, 0.06, yy) * (1.0 - smoothstep(0.06, 0.12, yy)); // lit lower lip of the course above
	// grain: long horizontal streaks, dark veins, a few dark stains (original marble blocks)
	float gr = fbm(vec2(u * 1.6, v * 9.0) + seed * 7.0);
	f *= 1.0 + (gr - 0.5) * 0.16;
	float vein = fbm(vec2(u * 0.55 + v * 0.35, v * 0.8 - u * 0.2) + seed);
	f *= 1.0 - 0.16 * smoothstep(0.6, 0.74, vein);
	float stain = vnoise(vec2(u * 0.18, v * 0.2) + seed * 3.0);
	f *= 1.0 - 0.18 * smoothstep(0.8, 0.9, stain);
	return f;
}
// crowd gallery: 0.12 m cells, dark grid lines, ~14% bright coloured cells (red / yellow / purple / blue)
float gallery(vec2 p, float seed, inout vec3 tint) {
	vec2 uv = p / 0.12;
	vec2 id = floor(uv); vec2 fg = fract(uv);
	float h1 = hash(id + seed); float h2 = hash(id + 3.1 + seed);
	float ln = 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.18, min(fg.x, fg.y)));
	float dot_on = step(0.86, h1);
	vec3 hue = h2 < 0.3 ? vec3(2.2, 0.5, 0.6) : (h2 < 0.6 ? vec3(2.3, 2.2, 0.5) : (h2 < 0.8 ? vec3(1.8, 0.6, 2.2) : vec3(0.6, 0.9, 2.4)));
	tint = mix(vec3(1.0), hue, dot_on);
	return ln * mix(0.84 + 0.16 * h2, 1.3, dot_on);
}
void fragment() {
	float s = DIST_K / (DIST_K - wpos.z);
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	vec3 c = tone(min(row, row_max));
	float f = 1.0;
	vec3 tint = vec3(1.0);
	if (ARMODE == 0) { // ceiling: teal grid + moving caustic streaks; corner patches shimmer A/B (BK anim 0)
		vec2 g = wpos.xz / 1.0;
		vec2 fg = fract(g);
		float ln = 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.05, min(fg.x, fg.y))) * 1.0;
		f *= ln;
		float col = 160.0 + wpos.x * s / 0.05;
		float patch = max(step(col, 83.0) * step(row, 18.0), step(250.0, col) * step(row, 23.0));
		float ph = mix(0.0, mod(floor(TIME * 3.0), 2.0) * 0.35, patch);
		float st = fbm(vec2(wpos.x * 0.22 + TIME * 0.05 + ph * 1.7, wpos.z * 1.8 + ph * 0.9));
		f *= 1.0 + 0.35 * (smoothstep(0.52, 0.68, st) - 0.2);
	} else if (ARMODE == 1) { // gallery: dark fine grid, sparse coloured crowd cells
		f *= gallery(vec2(wpos.x, wpos.y), 0.0, tint);
	} else if (ARMODE == 2) { // back wall: stone courses
		f *= stone(wpos.x, wpos.y, 0.0);
	} else if (ARMODE == 3) { // side fin: courses along z, gallery cells above the wall
		float u = wpos.z * 1.0;
		if (wpos.y > 7.79) {
			f *= gallery(vec2(wpos.z, wpos.y), 5.0, tint);
		} else {
			f *= stone(u * (1.0 + 0.0 * side), wpos.y, 2.0 + side);
		}
	} else { // floor: flat blue with faint 4 m tile joints
		vec2 g = wpos.xz / 4.0;
		vec2 fg = fract(g);
		f *= 1.0 - 0.05 * (1.0 - smoothstep(0.0, 0.02, min(fg.x, fg.y)));
	}
	ALBEDO = clamp(c * tint * f * gain * (1.0 + gain_slope * (row - 100.0) / 100.0), 0.0, 1.0);
}
"""

const LAMP_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float phase = 0.0;
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = 1.0 - smoothstep(0.7, 1.0, r);
	float fl = 0.97 + 0.03 * sin(TIME * 6.0 + phase);
	ALBEDO = vec3(1.0) * fl;
	ALPHA = a;
}
"""

## Lamp positions on the default frame (logical px: x, y, 1 = larger lamp): numbers read off the original's lamp banks.
const LAMPS_L: Array = [[40.2, 39.4, 0], [44.4, 34.1, 1], [46.0, 41.0, 0], [50.6, 36.7, 1], [50.8, 42.8, 0], [56.3, 38.6, 0], [60.2, 46.4, 0], [65.2, 41.6, 0], [65.8, 47.6, 0], [70.0, 43.5, 0], [70.2, 49.4, 0], [75.0, 45.3, 1], [77.5, 52.0, 0], [81.8, 52.8, 0], [82.7, 47.7, 0], [86.2, 54.4, 0], [86.9, 49.1, 1], [91.0, 50.5, 0]]
const LAMPS_R: Array = [[232.0, 49.5, 0], [236.0, 48.5, 0], [236.0, 53.5, 0], [240.7, 47.0, 1], [240.8, 52.4, 0], [245.0, 51.0, 0], [248.7, 44.6, 0], [253.2, 48.6, 0], [253.9, 42.9, 1], [258.5, 47.3, 0], [259.2, 41.4, 0], [264.0, 45.8, 0], [268.6, 38.3, 1], [273.0, 43.0, 0], [274.6, 36.3, 1], [278.4, 41.4, 0], [281.5, 34.2, 1], [284.6, 39.6, 0]]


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


## World point on the floor that the 2D picture shows at (px, row) (same helper as arena 4).
static func floor_point(px: float, row: float) -> Array:
	var eye: float = (200.0 - EYE_ROW) * PX
	var ph: float = (200.0 - row) * PX
	var s: float = (ph - eye) / (FLOOR_Y - eye)
	var z: float = DIST - DIST / s
	return [Vector3((px - 160.0) * PX / s, FLOOR_Y, z), s]


func _ready() -> void:
	_environment()
	_surfaces()
	_fins()
	_lamps()
	if "--arena3d-markers" in OS.get_cmdline_user_args():
		_markers()


func _environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = col("#1f2123")
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _material(rows: Array, cols: Array, mode: int, key: String, side: float = 0.0) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = SURF.replace("TN", str(rows.size())).replace("ARMODE", str(mode)).replace("DIST_K", "%f" % DIST)
	sm.shader = sh
	var pr: PackedFloat32Array = PackedFloat32Array()
	for r: float in rows:
		pr.append(float(r))
	sm.set_shader_parameter("t_cols", _vec3_arr(cols))
	sm.set_shader_parameter("t_rows", pr)
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)
	sm.set_shader_parameter("gain", float(GAINS[key]))
	sm.set_shader_parameter("gain_slope", float(SLOPES[key]))
	sm.set_shader_parameter("side", side)
	sm.set_shader_parameter("row_max", 176.0 if mode == 3 else 400.0)
	return sm


## Quad from 4 world points (counter-clockwise seen from the room), double sided material.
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
	mi.custom_aabb = AABB(Vector3(-800, -5, -300), Vector3(1600, 40, 400))
	add_child(mi)
	return mi


func _surfaces() -> void:
	var xe: float = 700.0
	var y_wall: float = y_at_row(WALL_TOP_ROW, BACK_Z)
	var y_ceil: float = y_at_row(CEIL_ROW, BACK_Z)
	var z: float = BACK_Z
	# back wall (stone courses), gallery band above it, both running on past the field
	_quad(Vector3(-xe, FLOOR_Y, z), Vector3(xe, FLOOR_Y, z), Vector3(xe, y_wall, z), Vector3(-xe, y_wall, z), _material(WALL_ROWS, WALL_COLS, 2, "wall"))
	_quad(Vector3(-xe, y_wall, z), Vector3(xe, y_wall, z), Vector3(xe, y_ceil, z), Vector3(-xe, y_ceil, z), _material(GAL_ROWS, GAL_COLS, 1, "gal"))
	# ceiling grid, flat; floor
	_quad(Vector3(-xe, y_ceil, z), Vector3(xe, y_ceil, z), Vector3(xe, y_ceil, 36.0), Vector3(-xe, y_ceil, 36.0), _material(CEIL_ROWS, CEIL_COLS, 0, "ceil"))
	_quad(Vector3(-xe, FLOOR_Y, 38.0), Vector3(xe, FLOOR_Y, 38.0), Vector3(xe, FLOOR_Y, z), Vector3(-xe, FLOOR_Y, z), _material(FLOOR_ROWS, FLOOR_COLS, 4, "floor"))


## Side walls: thin fins at x = +-FIN_X, +-3 FIN_X ... from the back wall to past the camera plane. The top edge slopes
## towards the camera (the original's side cove): row FIN_NEAR_ROW at z = 0, the ceiling edge at the back wall.
func _fins() -> void:
	var y_back: float = y_at_row(CEIL_ROW, BACK_Z)
	var y_zero: float = y_at_row(FIN_NEAR_ROW, 0.0)
	var slope: float = (y_back - y_zero) / absf(BACK_Z)
	var y_near: float = y_zero - slope * FIN_NEAR_Z
	var ml: ShaderMaterial = _material(SIDEL_ROWS, SIDEL_COLS, 3, "side", -1.0)
	var mr: ShaderMaterial = _material(SIDER_ROWS, SIDER_COLS, 3, "side", 1.0)
	for k: int in 6:
		var x: float = FIN_X * float(2 * k + 1)
		# left fin: face towards +x (the room); right fin mirrored
		_quad(Vector3(-x, FLOOR_Y, BACK_Z), Vector3(-x, FLOOR_Y, FIN_NEAR_Z), Vector3(-x, y_near, FIN_NEAR_Z), Vector3(-x, y_back, BACK_Z), ml)
		_quad(Vector3(x, FLOOR_Y, FIN_NEAR_Z), Vector3(x, FLOOR_Y, BACK_Z), Vector3(x, y_back, BACK_Z), Vector3(x, y_near, FIN_NEAR_Z), mr)


## Ceiling lamp banks: two clusters of white oval lights per side on the gallery wall (mirrored), slightly in
## front of the wall, with a slow brightness flicker.
func _lamps() -> void:
	var sh: Shader = Shader.new()
	sh.code = LAMP_SHADER
	var z: float = BACK_Z + 0.05
	var s: float = plane_scale(BACK_Z)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(4.2 * PX / s, 2.7 * PX / s)
	for side: int in 2:
		var lamps: Array = LAMPS_L if side == 0 else LAMPS_R
		for i: int in lamps.size():
			var p: Array = lamps[i]
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = quad
			mi.scale = Vector3.ONE * (1.25 if float(p[2]) > 0.5 else 0.95)
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("phase", float(i) * 1.7 + float(side))
			mi.material_override = sm
			mi.position = Vector3((float(p[0]) - 160.0) * PX / s, y_at_row(float(p[1]), BACK_Z), z)
			add_child(mi)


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
