// HAR runtime recolour (OMF palette remap in 3D).
// The model's COLOR_0 'paint' mask selects the channel: R primary, G secondary, B tertiary,
// black = fixed metal. Each channel is a 16-shade ramp taken from the same player palette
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
	if (min(paint.r, min(paint.g, paint.b)) > 0.5) {
		c = vec3(mix(0.78, 1.0, k)); // white paint: fixed white parts (eyes/lenses), not player colours
	}
	ALBEDO = mix(c, vec3(1.0), flash);
}
