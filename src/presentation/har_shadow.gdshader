// Shadow's shadow images (HarFx 'clone'): the 3D model as a near-black, slightly see-through silhouette
// with soft fresnel edges and a faint coloured rim.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 body : source_color = vec4(0.02, 0.02, 0.05, 1.0);
uniform vec4 rim : source_color = vec4(0.23, 0.36, 1.0, 1.0);
uniform float alpha = 0.7;

void fragment() {
	float f = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	ALBEDO = mix(body.rgb, rim.rgb, pow(f, 2.5) * 0.8);
	ALPHA = alpha * mix(0.85, 0.35, pow(f, 1.5)); // soft, thinner at the silhouette edge
}
