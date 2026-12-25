// HAR runtime recolour (OMF palette remap in 3D).
// The model's COLOR_0 'paint' mask selects the channel: R primary, G secondary, B tertiary,
// black = fixed metal, mid grey (~0.34 linear) = STEEL (light fixed metal, Jaguar joints), dark grey (~0.1) = BORE (hollow nozzle interior), white = fixed white (eyes), (0.5, 1, 0) = GLOW (r arrives ~0.22 after the sRGB->linear glTF export): the shared crystal/eye material
// (secondary hue, translucent-looking facets with a fresnel rim and a soft inner glow, never shaded dark). Each channel is a 16-shade ramp taken from the same player palette
// the sprites use (arena palette + ALTPALS ranges), indexed by a quantised lambert term so
// the result keeps the original's banded palette shading instead of smooth PBR.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D ramps : filter_nearest, repeat_disable; // 16 x 4: rows primary, secondary, tertiary, metal
uniform vec3 light_dir = vec3(-0.45, 0.6, 0.66); // view space, key light from the upper left front
uniform float ambient = 0.28;
uniform float shade_lo = 3.0;   // darkest ramp index used
uniform float shade_hi = 14.0;  // brightest ramp index used
uniform float flash = 0.0;      // hit flash / stasis tint
uniform float glow_speed = 1.6; // crystal/eye inner glow pulse
// Optional painted decal (assets/hars/<har>/models/<har>_decal.png, loaded by HarView3D.decal_for): R = coverage,
// G = heat of a smooth flame mask in the model's UVs; it replaces the TERTIARY paint by the PRIMARY ramp (so the
// pilot's paint scheme still recolours it). Black default = no decal (every other HAR, and UVs outside the atlas).
uniform sampler2D decal_mask : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 paint;

void vertex() {
	paint = COLOR.rgb;
}

void fragment() {
	float l = clamp(dot(normalize(NORMAL), normalize(light_dir)), 0.0, 1.0);
	float k = clamp(ambient + (1.0 - ambient) * l, 0.0, 1.0);
	float idx = floor(mix(shade_lo, shade_hi, k) + 0.5);
	float row = 3.0;
	float m = max(paint.r, max(paint.g, paint.b));
	if (m > 0.5) {
		row = paint.r >= m ? 0.0 : (paint.g >= m ? 1.0 : 2.0);
	}
	vec3 c = texture(ramps, vec2((idx + 0.5) / 16.0, (row + 0.5) / 4.0)).rgb;
	if (row == 2.0) {
		vec2 dm = texture(decal_mask, UV).rg;
		float fi = clamp(idx + (dm.g - 0.45) * 5.0, shade_lo, 15.0);
		vec3 fc = texture(ramps, vec2((floor(fi + 0.5) + 0.5) / 16.0, 0.5 / 4.0)).rgb;
		fc = mix(fc, texture(ramps, vec2((min(floor(fi + 0.5) + 1.0, 15.0) + 0.5) / 16.0, 0.5 / 4.0)).rgb, fract(fi + 0.5));
		c = mix(c, fc, dm.r);
	}
	if (min(paint.r, min(paint.g, paint.b)) > 0.5) {
		c = vec3(mix(0.78, 1.0, k)); // white paint: fixed white parts (eyes/lenses), not player colours
	}
	if (paint.g > 0.5 && paint.r > 0.1 && paint.r < 0.75 && paint.b < 0.25) {
		// crystal/eye glow: bright secondary ramp, view-dependent facet bands (refraction-like), fresnel rim
		vec3 n = normalize(NORMAL);
		float fres = pow(1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0), 2.0);
		float band = 0.5 + 0.5 * sin(dot(n, vec3(7.0, 5.0, 3.0)) + TIME * glow_speed);
		vec3 hi = texture(ramps, vec2(15.5 / 16.0, 1.5 / 4.0)).rgb;
		vec3 mid = texture(ramps, vec2(10.5 / 16.0, 1.5 / 4.0)).rgb;
		c = mix(mid, hi, 0.35 + 0.45 * band) * (1.15 + 0.15 * sin(TIME * glow_speed * 1.3));
		c = mix(c, vec3(1.0), 0.55 * fres + 0.25 * pow(band, 8.0));
	}
	if (m > 0.04 && m < 0.2 && abs(paint.r - paint.g) < 0.02 && abs(paint.g - paint.b) < 0.02) {
		// BORE: the dark inside of a hollow nozzle/tube end (barely lit, never player colours)
		c = vec3(0.012, 0.010, 0.012) * (0.6 + 0.4 * k);
	}
	if (m > 0.2 && m < 0.5 && abs(paint.r - paint.g) < 0.02 && abs(paint.g - paint.b) < 0.02) {
		// STEEL: fixed light metal (joint balls), same for every paint scheme: metal ramp lifted to its bright half
		float si = clamp(idx + 3.0, 8.0, 15.0);
		c = texture(ramps, vec2((si + 0.5) / 16.0, 3.5 / 4.0)).rgb;
		float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
		c = mix(c * 1.12, vec3(0.9), 0.25 * fr);
	}
	ALBEDO = mix(c, vec3(1.0), flash);
}
