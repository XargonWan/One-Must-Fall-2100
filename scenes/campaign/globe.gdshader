shader_type canvas_item;
render_mode unshaded;

uniform sampler2D terrain : repeat_enable, filter_linear_mipmap;
uniform vec4 low : source_color;
uniform vec4 high : source_color;
uniform float spin;
uniform float tilt;
uniform bool bands;
uniform bool sun;
uniform bool earth;
uniform bool rings;
uniform bool enceladus;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (rings ? 2.2 : 1.08);
	vec2 axis = vec2(cos(tilt), sin(tilt));
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float d = length(p);
	float edge = max(fwidth(d), 0.001);
	float z = sqrt(max(0.0, 1.0 - d*d));
	// Orthographic sphere: longitude moves under a fixed terminator.
	vec2 uv = vec2(atan(q.x, max(z, 0.0001)) / TAU - TIME * spin,
		asin(clamp(q.y, -1.0, 1.0)) / PI + 0.5);
	float v = texture(terrain, uv).r;
	float detail = texture(terrain, uv * vec2(2.0, 3.0)).r;
	float t = smoothstep(0.22, 0.78, v);
	if (bands) {
		float lat = q.y + 0.065 * (v - 0.5);
		t = 0.48 + 0.23*sin(lat*27.0) + 0.13*sin(lat*49.0) + 0.32*(detail-0.5);
	}
	vec3 c = mix(low.rgb, high.rgb, earth ? smoothstep(0.53, 0.56, v) : t);
	if (enceladus) {
		// Parallel blue fractures across the southern ice cap.
		float stripe = abs(fract((uv.x + 0.18 * uv.y + 0.018 * detail) * 16.0) - 0.5);
		float fissure = (1.0 - smoothstep(0.03, 0.16, stripe)) * smoothstep(0.32, 0.65, q.y);
		c = mix(c, vec3(0.09, 0.62, 0.86), fissure);
	}
	if (earth) {
		c = mix(c, vec3(1.0), max(smoothstep(0.56, 0.77, detail), smoothstep(0.86, 0.98, abs(q.y))));
	}
	float light = max(0.0, dot(vec3(p, z), normalize(vec3(0.52, -0.75, 0.42))));
	c *= sun ? (0.82 + 0.3*z) : (0.16 + 0.94*light);
	if (!sun) { c += vec3(0.32, 0.52, 0.74)*pow(1.0-z, 3.0); }
	float alpha = 1.0 - smoothstep(1.0-edge, 1.0+edge, d);
	if (rings) {
		float radius = length(vec2(q.x, q.y / 0.32));
		float aa = fwidth(radius)*0.55;
		float ring = smoothstep(1.25-aa, 1.25+aa, radius) * (1.0-smoothstep(2.08-aa, 2.08+aa, radius));
		ring *= 0.85 - 0.55*(1.0-smoothstep(0.02, 0.09, abs(radius-1.79)));
		if (q.y < 0.0) { ring *= 1.0-alpha; }
		vec3 dust = vec3(0.98, 0.84, 0.64)*(0.86+0.12*sin(radius*47.0));
		c = mix(c, dust, ring / max(0.001, ring + alpha*(1.0-ring)));
		alpha += (1.0-alpha)*ring;
	}
	COLOR = vec4(c, alpha);
}
