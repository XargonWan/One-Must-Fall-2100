// Projected floor shadow of a HAR (HarView3D): the fighter's own mesh, flattened onto the floor line and
// sheared away from the arena key light, drawn as one flat translucent dark silhouette. The stencil keeps
// overlapping limbs from darkening twice. Cheap: one extra draw of the same mesh, no shadow map.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

uniform float alpha = 0.4;
uniform vec3 tint : source_color = vec3(0.0, 0.02, 0.02);

void fragment() {
	ALBEDO = tint;
	ALPHA = alpha;
}
