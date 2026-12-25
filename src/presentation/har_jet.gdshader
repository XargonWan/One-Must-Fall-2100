// Continuous flame jet for nozzles/fists (HarFx "jets"): ONE tapered tongue per layer from a nozzle, not discrete
// particles. UV.y 0 = tip, 1 = nozzle. The centre line sways with scrolling noise (turbulence), the edge is eroded by
// faster noise (flicker), the whole tongue bends upward (buoyancy) in the vertex stage, width tapers to a point and
// intensity fades along the length. Premultiplied alpha like har_fx.gdshader (transparent fight viewport).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 col_core : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform vec4 col_mid : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform vec4 col_out : source_color = vec4(0.75, 0.14, 0.02, 1.0);
uniform float amp = 1.0;        // 0..1 ramp in/out (also scales the length in the caller)
uniform float seed = 0.0;
uniform float bend = 0.0;       // world units the tip rises (buoyancy)
uniform float taper = 0.85;     // width falloff exponent
uniform float width_mul = 1.0;
uniform float sway = 0.30;      // centre line wobble, fraction of the width at the tip
uniform float flick = 14.0;     // edge flicker speed
uniform float gain = 1.5;
uniform float cover = 0.8;      // darkening of what is behind (0 = pure additive)
uniform float nozzle_w = 0.6;   // width at the nozzle relative to the widest point

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}

void vertex() {
	float t = 1.0 - UV.y;
	vec3 up_l = (inverse(MODEL_MATRIX) * vec4(0.0, bend * amp, 0.0, 0.0)).xyz;
	VERTEX += up_l * t * t;
}

void fragment() {
	float t = 1.0 - UV.y;                     // 0 nozzle .. 1 tip
	float x = UV.x - 0.5;
	float sw = (vnoise(t * 2.2 - TIME * 6.0 + seed) - 0.5) * sway * (0.15 + t);
	float wob = (vnoise(t * 5.0 - TIME * flick + seed * 3.1) - 0.5);
	float w = mix(nozzle_w, 1.0, smoothstep(0.0, 0.22, t)) * pow(max(1.0 - t, 0.0), taper) * 0.5 * width_mul;
	float d = abs(x - sw) / max(w, 0.002) + wob * 0.35 * t;
	float m = clamp(1.0 - d, 0.0, 1.0);
	m *= smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.88, 1.0, t));      // soft ends
	m *= 0.88 + 0.12 * vnoise(TIME * 31.0 + seed);                          // global flicker
	float heat = clamp((1.0 - d) * 1.1 - t * 0.55, 0.0, 1.0);
	vec3 c = mix(col_out.rgb, col_mid.rgb, smoothstep(0.05, 0.5, heat));
	c = mix(c, col_core.rgb, smoothstep(0.45, 0.95, heat));
	float a = m * amp;
	ALBEDO = min(c * a * gain, vec3(1.0));
	ALPHA = a * cover;
}
