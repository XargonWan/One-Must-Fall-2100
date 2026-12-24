// Soft additive-looking glow for HAR effects (HarFx). Premultiplied alpha, so the effect also
// shows when the fight SubViewport (transparent background) is composited over the 2D BK arena.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float use_tex = 1.0;
uniform float gain = 1.6;  // brightness of the added light
uniform float cover = 0.45; // how much the effect darkens what is behind it (0 = pure add)

void fragment() {
	float m = mix(1.0, texture(tex, UV).r, use_tex);
	vec4 c = COLOR * tint;
	ALBEDO = min(c.rgb * m * c.a * gain, vec3(1.0));
	ALPHA = m * c.a * cover;
}
