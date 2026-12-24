// Soft additive-looking glow for HAR effects (HarFx). Premultiplied alpha, so the effect also
// shows when the fight SubViewport (transparent background) is composited over the 2D BK arena.
// shape 1 = flame tongue: the quad is stretched along the particle velocity (UV.y 0 = leading tip),
// a narrow flickering tongue with a hot core; colour over life comes from the particle ramp.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float use_tex = 1.0;
uniform float gain = 1.6;  // brightness of the added light
uniform float cover = 0.45; // how much the effect darkens what is behind it (0 = pure add)
uniform float shape = 0.0;

varying float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x * 37.0 + float(INSTANCE_ID) * 1.7;
}

void fragment() {
	vec4 c = COLOR * tint;
	if (shape > 0.5) {
		float v = UV.y;
		float wob = sin(TIME * 17.0 + seed + v * 9.0) * 0.06 * v + sin(TIME * 29.0 + seed * 2.3) * 0.03;
		float half_w = mix(0.06, 0.46, smoothstep(0.0, 0.75, v)) * mix(1.0, 0.75, smoothstep(0.85, 1.0, v));
		float d = abs(UV.x - 0.5 - wob) / max(half_w, 0.001);
		float m = clamp(1.0 - d, 0.0, 1.0);
		m *= smoothstep(0.0, 0.18, v) * (1.0 - smoothstep(0.82, 1.0, v));
		m *= 0.85 + 0.15 * sin(TIME * 23.0 + seed);
		float core = pow(m, 2.5);
		ALBEDO = min((c.rgb + vec3(core * 0.6, core * 0.45, core * 0.2)) * m * c.a * gain, vec3(1.0));
		ALPHA = m * c.a * cover;
	} else {
		float m = mix(1.0, texture(tex, UV).r, use_tex);
		ALBEDO = min(c.rgb * m * c.a * gain, vec3(1.0));
		ALPHA = m * c.a * cover;
	}
}
