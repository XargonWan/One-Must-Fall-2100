## 3D redraw of arena 3 (red-brown hall), docs/design/ARENAS_3D.md. Own procedural geometry and shaders: only the
## colour numbers below were sampled from the original frame (row means, hex); no original pixel is stored.
## Play plane z = 0, 1 logical px = 0.05 m, floor line = row 190 = y 0.5 m. Real depth: a hall |x| < 8.43 m whose side walls end
## at z = -28.7 (columns 62 / 258 on the default frame) where the back wall folds into a V (three red pillars at the corners and
## the apex z = -41), flat dark ceiling at y = 12.4, marble panel walls with dark alcoves, a pale stone rim and a lava grate
## (|x| < 6.2, z > -21.9) with glowing dots. The side walls, rim and ceiling simply continue towards the camera, so a wide
## frame shows more hall, panels and floor instead of a void.
extends Node3D

const PX: float = 0.05
## Logical px per side beyond x 0..320 that carry arena content (checked 48:9, zoom 0.6 = +-890 px, ARENAS_3D.md); >= 400 required.
const LATERAL_PX: float = 880.0
const DIST: float = 40.0
const EYE_ROW: float = 111.0 # vanishing row (the parallel wall-floor lines of the default frame meet there)
const FLOOR_Y: float = 0.5 # row 190 at z = 0
const WALL_X: float = 8.43 # wall-floor line: col 0 at row 186, col 62 at row 157
const SIDE_END_Z: float = -28.7 # where the side walls end (row 157 on the floor)
const APEX_Z: float = -41.0 # apex of the V-shaped back wall (centre pillar foot, row 150)
const TOP_Y: float = 12.4 # ceiling plane = top of the walls and pillars
const LAVA_X: float = 6.2 # the grate is |x| < 6.2 m; the rest of the floor is the pale stone rim
const LAVA_Z: float = -21.9 # far edge of the grate (row 162)
const PIL_X: float = 7.7
const PIL_R: float = 0.6
const CEN_R: float = 0.8
## Panel seams: back wall verticals as default-frame columns (world-fixed, derived through the projection), horizontals as heights;
## side wall verticals every 10 m, horizontals as heights.
const BACK_COLS: Array = [101.0, 130.0, 190.0, 219.0]
const BACK_HSEAMS: Array = [4.4, 9.5]
const SIDE_SEAM_Z0: float = -5.5
const SIDE_SEAM_STEP: float = 10.0
const SIDE_HSEAMS: Array = [4.4, 9.5]
const ALC_Y0: float = 5.05
const ALC_Y1: float = 6.5
const ALC_SIDE_L: Array = [-16.4, 4.2] # side alcove: z centre, half width at the top (apex down)
const ALC_SIDE_R: Array = [-17.0, 3.9]
const ALC_BACK_L: Array = [115.5, 7.5] # back alcoves: default-frame column centre, half width in columns
const ALC_BACK_R: Array = [201.5, 7.5]

# TABLES-BEGIN
const FLOOR_ROWS: Array = [160.0, 162.0, 164.0, 166.0, 168.0, 170.0, 172.0, 174.0, 176.0, 178.0, 180.0, 182.0, 184.0, 186.0, 188.0, 190.0, 192.0, 194.0, 196.0, 198.0]
const FLOOR_COLS: Array[String] = ["#5d403b", "#371b19", "#401f1d", "#3c1717", "#3c1212", "#451010", "#3d1010", "#3e1010", "#3d0e0f", "#572d2b", "#562827", "#471818", "#3a1819", "#532219", "#290c0c", "#52180c", "#4c180c", "#260b0b", "#78460e", "#512d0f"]
const RIMB_ROWS: Array = [144.0, 145.0, 146.0, 147.0, 148.0, 149.0, 150.0, 151.0, 152.0, 153.0, 154.0, 155.0, 156.0, 157.0, 158.0, 159.0, 160.0, 161.0, 162.0, 163.0]
const RIMB_COLS: Array[String] = ["#0d0303", "#020101", "#020101", "#050606", "#0d0505", "#010101", "#010101", "#010101", "#010101", "#92635a", "#6f5248", "#f6c4ac", "#625143", "#d28d80", "#5a4d40", "#f0ae9a", "#271b19", "#5f1f1f", "#010101", "#ffffff"]
const RIML_ROWS: Array = [150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0]
const RIML_COLS: Array[String] = ["#ffffff", "#2fffff", "#010101", "#020101", "#744f46", "#9f7969", "#927062", "#9a7566", "#9a7767", "#936e60", "#906d5e", "#896357", "#7f5b4e", "#916c5e", "#886055", "#825c51", "#724e45"]
const RIMR_ROWS: Array = [150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0, 186.0, 189.0, 192.0, 195.0, 198.0]
const RIMR_COLS: Array[String] = ["#ffffff", "#b6a8ab", "#010100", "#010101", "#583730", "#916d5f", "#8d6b5e", "#906d5e", "#916e60", "#946f60", "#8a6658", "#866255", "#866255", "#946d60", "#976d60", "#946b5e", "#946c5e"]
const WL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0]
const WL_COLS: Array[String] = ["#482221", "#482020", "#461f1f", "#482120", "#4e2524", "#592c2b", "#683834", "#6c3c37", "#6f3e3a", "#794943", "#7d4f47", "#73433e", "#7a4d46", "#7f564a", "#724940", "#6b3e3a", "#70423c", "#795148", "#7c574c", "#744d44", "#785046", "#815a4f", "#8c6659", "#967262", "#957262", "#957262", "#987464", "#815d52", "#7e584d", "#825d51", "#836154", "#825d51", "#7e584d", "#734b42", "#724941", "#613a35", "#6d3f3a", "#561b1c", "#c88174", "#7a544b", "#603732", "#653a35", "#653a35", "#653b36", "#6a403b", "#673d37", "#6d443e", "#623834", "#5e3430", "#5a302d", "#532927", "#512826", "#4c2322", "#492121", "#391616", "#321011", "#341213", "#321011", "#1e090a", "#1d0909", "#090506", "#0a0707"]
const WR_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0, 162.0, 165.0, 168.0, 171.0, 174.0, 177.0, 180.0, 183.0]
const WR_COLS: Array[String] = ["#4f2625", "#4b2322", "#4a2322", "#4c2423", "#512726", "#5c2e2c", "#6b3b37", "#6f3e39", "#73423d", "#7e4e47", "#84574e", "#7e5048", "#865950", "#845c4f", "#784e45", "#744841", "#7d4f47", "#7d554c", "#815c50", "#784f47", "#7d554b", "#865f53", "#906a5c", "#9a7665", "#9b7866", "#9a7867", "#a07d6b", "#836053", "#825d51", "#866355", "#836254", "#835d52", "#7e574c", "#714940", "#754b43", "#633f38", "#75443f", "#5f1f20", "#ce8679", "#7d564d", "#673e39", "#6b403a", "#693f39", "#683d38", "#6e443e", "#6c413b", "#724841", "#663935", "#5d322f", "#562c2a", "#502625", "#4e2524", "#4a2221", "#482020", "#3f1919", "#341011", "#371213", "#321011", "#21090a", "#250c0c", "#281b1d", "#361e1c"]
const BKL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 67.0, 68.0, 69.0, 70.0, 71.0, 72.0, 73.0, 74.0, 75.0, 76.0, 77.0, 78.0, 79.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 106.0, 107.0, 108.0, 109.0, 110.0, 111.0, 112.0, 113.0, 114.0, 115.0, 116.0, 117.0, 118.0, 119.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0]
const BKL_COLS: Array[String] = ["#381212", "#3a1313", "#3b1414", "#3f1717", "#411818", "#3e1616", "#3c1515", "#3b1313", "#3c1414", "#3d1515", "#411918", "#4e2523", "#552d2a", "#5b3430", "#572e2b", "#5f3632", "#5e3430", "#633834", "#673c37", "#6d423b", "#774c44", "#7b5047", "#7a5249", "#785148", "#6d443d", "#795146", "#5d3534", "#754c3f", "#603735", "#5d3632", "#623c32", "#583031", "#7a5145", "#805951", "#916b5b", "#896156", "#8a6357", "#936d5f", "#937160", "#a37869", "#7c574c", "#79554a", "#865f54", "#80584c", "#744b43", "#774e44", "#774d47", "#6a433a", "#6e463f", "#785047", "#270d0d", "#58302d", "#2d1412", "#bc887a", "#674139", "#81564d", "#653b37", "#46201f", "#704943", "#5c3330", "#4e2725", "#421c1c", "#341414", "#301212", "#3b1818", "#371515", "#431f1f", "#451e1e", "#3f1b1b"]
const BKR_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 67.0, 68.0, 69.0, 70.0, 71.0, 72.0, 73.0, 74.0, 75.0, 76.0, 77.0, 78.0, 79.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 106.0, 107.0, 108.0, 109.0, 110.0, 111.0, 112.0, 113.0, 114.0, 115.0, 116.0, 117.0, 118.0, 119.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0]
const BKR_COLS: Array[String] = ["#391313", "#3b1414", "#3c1515", "#3f1717", "#401717", "#3e1616", "#3d1515", "#3b1414", "#3c1414", "#3d1515", "#461d1c", "#4b2321", "#462120", "#582d2b", "#5d322f", "#613532", "#5d3330", "#582e2b", "#572e2c", "#5d332f", "#6d433c", "#7c5149", "#876053", "#82584d", "#754d47", "#845949", "#653d3d", "#6e463a", "#5f3734", "#653c37", "#6e463f", "#764e46", "#825d50", "#8a6357", "#936d5f", "#997364", "#9c7967", "#a6826d", "#a07e6a", "#ae8371", "#80594e", "#7b534a", "#7e534a", "#7b5148", "#71453f", "#744a42", "#73443f", "#5a342f", "#613834", "#72463f", "#24100e", "#542826", "#331917", "#bc8778", "#5f3932", "#7e5049", "#552a29", "#502825", "#5e3331", "#4f2825", "#572e2b", "#5f3531", "#522727", "#421d1d", "#441d1d", "#311212", "#3f1919", "#3f1b1b", "#391919"]
const PL_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0]
const PL_COLS: Array[String] = ["#3d1414", "#411818", "#3e1616", "#381010", "#381010", "#3a1212", "#3a0504", "#812400", "#802800", "#5c0e00", "#5d0f00", "#5c0e00", "#570d00", "#590c00", "#550900", "#560900", "#550900", "#580a00", "#580b00", "#5a0b00", "#5c0b00", "#600d00", "#691000", "#6f1700", "#731a00", "#761c00", "#7d2500", "#791f00", "#791e00", "#6f1900", "#6a1300", "#6c1200", "#7f1e00", "#882700", "#8c2a00", "#8a2600", "#8b2900", "#801f00", "#681000", "#5c0a00", "#570a00", "#550300", "#570b00", "#5e0e00", "#641100", "#631200", "#5d0e00", "#4f0200", "#4c0100", "#4c0100", "#4c0100", "#420100", "#5f0200", "#010100"]
const PC_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0]
const PC_COLS: Array[String] = ["#381010", "#381010", "#381010", "#3d1414", "#4d2222", "#512424", "#512424", "#481e1e", "#3a1212", "#381010", "#340e0e", "#3a0201", "#872a00", "#4d0300", "#520300", "#520900", "#570900", "#5a0b00", "#5c0b00", "#5c0a00", "#610b00", "#6b1300", "#791900", "#8b2800", "#973600", "#963600", "#a44800", "#8c3000", "#812100", "#701500", "#681100", "#6a1200", "#681200", "#671100", "#660f00", "#5f0b00", "#5b0a00", "#5a0b00", "#590b00", "#550900", "#640c00", "#8c2f00", "#872400", "#6d1500", "#540300", "#4b0000", "#4a0100", "#500a00", "#5b0100", "#1f0000", "#d11d00", "#010101", "#471d1a", "#010101"]
const PR_ROWS: Array = [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0, 27.0, 30.0, 33.0, 36.0, 39.0, 42.0, 45.0, 48.0, 51.0, 54.0, 57.0, 60.0, 63.0, 66.0, 69.0, 72.0, 75.0, 78.0, 81.0, 84.0, 87.0, 90.0, 93.0, 96.0, 99.0, 102.0, 105.0, 108.0, 111.0, 114.0, 117.0, 120.0, 123.0, 126.0, 129.0, 132.0, 135.0, 138.0, 141.0, 144.0, 147.0, 150.0, 153.0, 156.0, 159.0]
const PR_COLS: Array[String] = ["#3a1212", "#3f1616", "#3b1212", "#381010", "#381010", "#391111", "#350606", "#650f00", "#610f00", "#560b00", "#580b00", "#570a00", "#570b00", "#570900", "#560800", "#570900", "#550800", "#560900", "#5a0a00", "#5a0a00", "#5f0c00", "#650d00", "#691300", "#6d1600", "#731d00", "#701b00", "#6e1800", "#701900", "#701500", "#681100", "#670f00", "#6c1300", "#721700", "#7f1e00", "#862300", "#852200", "#801f00", "#761800", "#621000", "#500200", "#4d0100", "#4f0100", "#4d0000", "#4b0100", "#520c00", "#4f0200", "#4b0100", "#490000", "#450000", "#400000", "#3f0000", "#460000", "#320100", "#010100"]
const CEIL_ROWS: Array = [0.0, 2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0, 32.0, 34.0, 36.0, 38.0]
const CEIL_COLS: Array[String] = ["#381515", "#3b1717", "#3c1717", "#3d1818", "#3e1818", "#3c1818", "#411a1a", "#411a1a", "#411a1a", "#401a1a", "#3d1818", "#3d1818", "#431b1b", "#3c1818", "#491f20", "#1a0405", "#020101", "#020101", "#030101", "#030101"]
const ALC_COL: String = "#271311"
const PIL_PROFILE: Array = [0.794, 0.395, 0.656, 1.0, 0.94, 0.857, 0.757, 0.5, 0.814]
# TABLES-END
## Per-material gain (tuned against the measured region means, see the status table in ARENAS_3D.md).
const GAINS: Dictionary = {"floor": 1.0, "rim": 1.0, "wl": 1.0, "wr": 1.0, "back": 1.0, "pil": 1.0, "ceil": 1.0}

const COMMON: String = """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int k = 0; k < 4; k++) { s += a * vnoise(p); p *= 2.03; a *= 0.5; } return s; }
"""

## One shader for every surface: base colour = the measured row table read at the row the point has on the default
## frame; detail (mode) is zero-mean-ish seam / streak / dot structure in world units.
const SURF: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 a_cols[NA];
uniform float a_rows[NA];
uniform vec3 b_cols[NB];
uniform float b_rows[NB];
uniform vec3 alc_col = vec3(0.1, 0.03, 0.03);
uniform float eye_y = 4.0;
uniform float gain = 1.0;
uniform float pil_cx = 0.0;
uniform float pil_r = 0.5;
varying vec3 wpos;
""" + COMMON + """
const float prof[9] = float[](PROFILE);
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
float seam1(float v, float w) { return 1.0 - smoothstep(w * 0.5, w, abs(v)); }
// marble streaks: vertical, zero mean
float marble(float u, float v, float seed) {
	return 1.0 + (fbm(vec2(u * 1.1 + seed, v * 0.35)) - 0.5) * 0.45;
}
// dark triangle with its apex down: u across, y up; hw = half width at the top, soft = edge softness
float alcove(float u, float y, float uc, float hw, float soft) {
	float k = clamp((y - ALC_Y0) / (ALC_Y1 - ALC_Y0), 0.0, 1.0);
	return step(ALC_Y0, y) * step(y, ALC_Y1) * (1.0 - smoothstep(hw * k - soft, hw * k + soft * 0.3, abs(u - uc)));
}
void fragment() {
	float s = DIST_K / (DIST_K - wpos.z);
	float row = 200.0 - (eye_y + (wpos.y - eye_y) * s) / 0.05;
	float col = 160.0 + wpos.x * s / 0.05;
	vec3 c = vec3(0.0);
	float f = 1.0;
	if (ARMODE == 0) { // lava grate: dark mesh with glowing dots on a staggered lattice (rows ~5 px apart near the camera)
		float fade = smoothstep(160.0, 170.0, row);
		c = toneA(min(row, 192.0)) * mix(1.0, 0.8, fade);
		float pz = (wpos.z - 0.5) / 2.6;
		float iz = floor(pz + 0.5);
		float fz = (pz - iz) * 2.6;
		float px = (wpos.x + mod(iz, 2.0) * 0.75) / 1.5;
		float ix = floor(px + 0.5);
		float fx = (px - ix) * 1.5;
		float dot_ = 1.0 - smoothstep(0.7, 1.0, length(vec2(fx / 0.22, fz / 0.2)));
		vec3 dc = mix(mix(vec3(0.9, 0.03, 0.02), vec3(1.0, 0.14, 0.03), smoothstep(172.0, 188.0, min(row, 196.0))), vec3(1.0, 0.9, 0.15), smoothstep(190.0, 199.0, min(row, 196.0)));
		c = mix(c, dc * (0.7 + 0.3 * hash(vec2(ix, iz))), dot_ * fade);
		f = 1.0 + (fbm(wpos.xz * 1.7) - 0.5) * 0.25;
	} else if (ARMODE == 5) { // pale stone rim along the side walls
		c = toneA(min(row, 199.0)); // below the default frame the rim keeps the row-199 tone
		f = 1.0 + (fbm(wpos.xz * 0.9) - 0.5) * 0.25;
	} else if (ARMODE == 9) { // ground outside the side walls (only visible in the lowest corners of a wide frame): the wall foot tone
		c = toneA(168.0);
	} else if (ARMODE == 8) { // pale stone rim behind the grate
		c = toneA(row);
		f = 1.0 + (fbm(wpos.xz * 0.9) - 0.5) * 0.25;
	} else if (ARMODE == 1 || ARMODE == 2) { // side walls: marble panels, dark seams, alcove
		bool left = ARMODE == 1;
		c = toneA(min(row, 168.0)); // the wall foot is row 186 at col 0 (157 at col 62): the table rows below 168 are rim / shadow
		float sz = (wpos.z - SEAMZ0) / SEAMSTEP;
		float dz = (sz - floor(sz + 0.5)) * SEAMSTEP;
		float sm = seam1(dz, 0.3);
		float hs = max(seam1(wpos.y - h_seams[0], 0.3), seam1(wpos.y - h_seams[1], 0.35));
		f = marble(wpos.z, wpos.y, left ? 1.0 : 4.0) * (1.0 - 0.4 * sm) * (1.0 - 0.45 * hs) * 1.06;
		float al = left ? alcove(wpos.z, wpos.y, ALCZ_L, ALCH_L, 0.3) : alcove(wpos.z, wpos.y, ALCZ_R, ALCH_R, 0.3);
		c = mix(c * f, alc_col, al);
		f = 1.0;
	} else if (ARMODE == 3) { // back wall panels (V): marble, seams at fixed columns, alcoves
		c = wpos.x < 0.0 ? toneA(row) : toneB(row);
		float sm = 0.0;
		for (int k = 0; k < 4; k++) { sm = max(sm, seam1(col - b_cols_s[k], 1.2)); }
		float hs = max(seam1(wpos.y - 4.4, 0.3), seam1(wpos.y - 9.5, 0.35));
		f = marble(col * 0.1, wpos.y, 7.0) * (1.0 - 0.4 * sm) * 1.06; // the horizontal ledges are in the row table (hs kept for reference: no double darkening)
		float al = max(alcove(col, wpos.y, ALCB_L, ALCBH_L, 1.5), alcove(col, wpos.y, ALCB_R, ALCBH_R, 1.5));
		c = mix(c * f, alc_col, al);
		f = 1.0;
	} else if (ARMODE == 6) { // pillar: red lacquer, cylinder profile measured across the shaft
		float u = clamp((wpos.x - pil_cx) / pil_r, -1.0, 1.0);
		float q = (u * 0.5 + 0.5) * 8.0;
		int i0 = int(floor(q));
		int i1 = min(i0 + 1, 8);
		float pf = mix(prof[i0], prof[i1], q - float(i0));
		c = toneA(row);
		f = pf / 0.82;
	} else { // ceiling slab: dark with soft lighter scallops
		c = toneA(row);
		f = 1.0 + (vnoise(vec2(wpos.x * 0.55, wpos.z * 0.55)) - 0.5) * 0.35;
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
	_ceiling()
	_pillars()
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
	var code: String = SURF.replace("NA", str(a_rows.size())).replace("NB", str(b_rows.size())).replace("ARMODE", str(mode)).replace("DIST_K", "%f" % DIST)
	code = code.replace("PROFILE", ", ".join(PIL_PROFILE.map(func(v: float) -> String: return "%f" % v)))
	code = code.replace("SEAMZ0", "%f" % SIDE_SEAM_Z0).replace("SEAMSTEP", "%f" % SIDE_SEAM_STEP)
	code = code.replace("ALCZ_L", "%f" % float(ALC_SIDE_L[0])).replace("ALCH_L", "%f" % float(ALC_SIDE_L[1])).replace("ALCZ_R", "%f" % float(ALC_SIDE_R[0])).replace("ALCH_R", "%f" % float(ALC_SIDE_R[1]))
	code = code.replace("ALCB_L", "%f" % float(ALC_BACK_L[0])).replace("ALCBH_L", "%f" % float(ALC_BACK_L[1])).replace("ALCB_R", "%f" % float(ALC_BACK_R[0])).replace("ALCBH_R", "%f" % float(ALC_BACK_R[1]))
	code = code.replace("ALC_Y0", "%f" % ALC_Y0).replace("ALC_Y1", "%f" % ALC_Y1)
	code = code.replace("void vertex()", "const float h_seams[2] = float[](%f, %f);\nconst float b_cols_s[4] = float[](%s);\nvoid vertex()" % [float(SIDE_HSEAMS[0]), float(SIDE_HSEAMS[1]), ", ".join(BACK_COLS.map(func(v: float) -> String: return "%f" % v))])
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
	var ac: Color = col(ALC_COL)
	sm.set_shader_parameter("alc_col", Vector3(ac.r, ac.g, ac.b))
	sm.set_shader_parameter("eye_y", (200.0 - EYE_ROW) * PX)
	sm.set_shader_parameter("gain", float(GAINS[key]))
	return sm


## Convex polygon as a triangle fan.
func _poly(pts: Array, mat: Material) -> MeshInstance3D:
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
	mi.custom_aabb = AABB(Vector3(-800, -5, -300), Vector3(1600, 60, 400))
	add_child(mi)
	return mi


## Lava grate in the middle, pale stone rim around it (back part is the V-shaped strip behind the grate).
func _floor() -> void:
	var fz: float = 39.5
	_poly([Vector3(-LAVA_X, FLOOR_Y, fz), Vector3(LAVA_X, FLOOR_Y, fz), Vector3(LAVA_X, FLOOR_Y, LAVA_Z), Vector3(-LAVA_X, FLOOR_Y, LAVA_Z)], _material(FLOOR_ROWS, FLOOR_COLS, FLOOR_ROWS, FLOOR_COLS, 0, "floor"))
	_poly([Vector3(-WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(0.0, FLOOR_Y, APEX_Z), Vector3(WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(WALL_X, FLOOR_Y, LAVA_Z), Vector3(-WALL_X, FLOOR_Y, LAVA_Z)], _material(RIMB_ROWS, RIMB_COLS, RIMB_ROWS, RIMB_COLS, 8, "rim"))
	_poly([Vector3(-WALL_X, FLOOR_Y, LAVA_Z), Vector3(-LAVA_X, FLOOR_Y, LAVA_Z), Vector3(-LAVA_X, FLOOR_Y, fz), Vector3(-WALL_X, FLOOR_Y, fz)], _material(RIML_ROWS, RIML_COLS, RIML_ROWS, RIML_COLS, 5, "rim"))
	_poly([Vector3(WALL_X, FLOOR_Y, LAVA_Z), Vector3(WALL_X + 40.0, FLOOR_Y, LAVA_Z), Vector3(WALL_X + 40.0, FLOOR_Y, fz), Vector3(WALL_X, FLOOR_Y, fz)], _material(WR_ROWS, WR_COLS, WR_ROWS, WR_COLS, 9, "wr"))
	_poly([Vector3(-WALL_X - 40.0, FLOOR_Y, LAVA_Z), Vector3(-WALL_X, FLOOR_Y, LAVA_Z), Vector3(-WALL_X, FLOOR_Y, fz), Vector3(-WALL_X - 40.0, FLOOR_Y, fz)], _material(WL_ROWS, WL_COLS, WL_ROWS, WL_COLS, 9, "wl"))
	_poly([Vector3(LAVA_X, FLOOR_Y, LAVA_Z), Vector3(WALL_X, FLOOR_Y, LAVA_Z), Vector3(WALL_X, FLOOR_Y, fz), Vector3(LAVA_X, FLOOR_Y, fz)], _material(RIMR_ROWS, RIMR_COLS, RIMR_ROWS, RIMR_COLS, 5, "rim"))


## Side walls at x = +-WALL_X from z = -28.7 to +30, the back wall folds into a V towards the apex.
func _walls() -> void:
	var ml: ShaderMaterial = _material(WL_ROWS, WL_COLS, WL_ROWS, WL_COLS, 1, "wl")
	var mr: ShaderMaterial = _material(WR_ROWS, WR_COLS, WR_ROWS, WR_COLS, 2, "wr")
	_poly([Vector3(-WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(-WALL_X, FLOOR_Y, 39.5), Vector3(-WALL_X, TOP_Y, 39.5), Vector3(-WALL_X, TOP_Y, SIDE_END_Z)], ml)
	_poly([Vector3(WALL_X, FLOOR_Y, 39.5), Vector3(WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(WALL_X, TOP_Y, SIDE_END_Z), Vector3(WALL_X, TOP_Y, 39.5)], mr)
	var mb: ShaderMaterial = _material(BKL_ROWS, BKL_COLS, BKR_ROWS, BKR_COLS, 3, "back")
	_poly([Vector3(-WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(0.0, FLOOR_Y, APEX_Z), Vector3(0.0, TOP_Y, APEX_Z), Vector3(-WALL_X, TOP_Y, SIDE_END_Z)], mb)
	_poly([Vector3(0.0, FLOOR_Y, APEX_Z), Vector3(WALL_X, FLOOR_Y, SIDE_END_Z), Vector3(WALL_X, TOP_Y, SIDE_END_Z), Vector3(0.0, TOP_Y, APEX_Z)], mb)


func _ceiling() -> void:
	var mat: ShaderMaterial = _material(CEIL_ROWS, CEIL_COLS, CEIL_ROWS, CEIL_COLS, 7, "ceil")
	_poly([Vector3(-WALL_X, TOP_Y, SIDE_END_Z), Vector3(0.0, TOP_Y, APEX_Z), Vector3(WALL_X, TOP_Y, SIDE_END_Z), Vector3(WALL_X, TOP_Y, 39.5), Vector3(-WALL_X, TOP_Y, 39.5)], mat)


func _pillar(x: float, z: float, r: float, rows: Array, cols: Array, g: float) -> void:
	var mat: ShaderMaterial = _material(rows, cols, rows, cols, 6, "pil")
	mat.set_shader_parameter("gain", g)
	mat.set_shader_parameter("pil_cx", x)
	mat.set_shader_parameter("pil_r", r)
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = r
	shaft.bottom_radius = r
	shaft.height = TOP_Y - FLOOR_Y
	shaft.radial_segments = 32
	shaft.rings = 1
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = shaft
	mi.material_override = mat
	mi.position = Vector3(x, (TOP_Y + FLOOR_Y) * 0.5, z)
	add_child(mi)
	var base: CylinderMesh = CylinderMesh.new()
	base.top_radius = r * 1.2
	base.bottom_radius = r * 1.45
	base.height = 0.8
	base.radial_segments = 32
	base.rings = 1
	var bi: MeshInstance3D = MeshInstance3D.new()
	bi.mesh = base
	bi.material_override = mat
	bi.position = Vector3(x, FLOOR_Y + 0.4, z)
	add_child(bi)
	var capm: CylinderMesh = CylinderMesh.new()
	capm.top_radius = r * 1.4
	capm.bottom_radius = r * 1.1
	capm.height = 0.7
	capm.radial_segments = 32
	capm.rings = 1
	var ci: MeshInstance3D = MeshInstance3D.new()
	ci.mesh = capm
	ci.material_override = mat
	ci.position = Vector3(x, TOP_Y - 0.35, z)
	add_child(ci)


## Three red lacquer columns: left / right at the ends of the side walls, one at the apex of the back wall.
func _pillars() -> void:
	_pillar(-PIL_X, SIDE_END_Z, PIL_R, PL_ROWS, PL_COLS, 1.0)
	_pillar(PIL_X, SIDE_END_Z, PIL_R, PR_ROWS, PR_COLS, 1.0)
	_pillar(0.0, APEX_Z + 0.1, CEN_R, PC_ROWS, PC_COLS, 1.0)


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
