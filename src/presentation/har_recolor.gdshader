// HAR runtime recolour (OMF palette remap in 3D).
// The model's COLOR_0 'paint' mask selects the channel: R primary, G secondary, B tertiary,
// black = fixed metal, mid grey (~0.34 linear) = STEEL (light fixed metal, Jaguar joints), dark grey (~0.1) = BORE (hollow nozzle interior), white = fixed white (eyes), (0.34, 0, 0) = RED (dark glossy red, Nova fins), (0, 0, 0.34) = NAVY (dark navy, Nova pods), (0.5, 1, 0) = GLOW (r arrives ~0.22 after the sRGB->linear glTF export): the shared crystal/eye material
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
uniform float glow = 0.0;       // incandescence 0..1 on the parts in glow_ids (HarView3D, data/hars/effects.json "heat")
uniform vec4 glow_ids = vec4(-1.0); // authoring part ids (vertex alpha id/255 when materials are off)
uniform float flash = 0.0;      // hit flash / stasis tint
uniform float frame_opacity = 1.0;
uniform float glow_speed = 1.6; // crystal/eye inner glow pulse
// Optional painted decal (assets/hars/<har>/models/<har>_decal.png, loaded by HarView3D.decal_for): R = coverage,
// G = heat of a smooth flame mask in the model's UVs; it replaces the TERTIARY paint by the PRIMARY ramp (so the
// pilot's paint scheme still recolours it). Black default = no decal (every other HAR, and UVs outside the atlas).
uniform sampler2D decal_mask : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

// ---- MATERIAL CLASSES (docs/design/HAR_MATERIALS.md), behind material_quality (0 = the look above, bit for bit) ----
// Class id rides in the vertex colour ALPHA (id/10, 0 = unclassified; ids: 2 paint, 3 joint steel, 4 rubber, 5 emissive, 6 bright steel/blades, 7 tinted metal), written at load time by HarMaterials;
// CUSTOM0.xyz = rest-pose position (swim-free detail), CUSTOM0.w = AO proxy. Lighting stays unshaded: the terms below
// are a cheap analytic spec/env/clear-coat on top of the banded ramp colour, so GL Compatibility and mobile are fine.
uniform float material_quality : hint_range(0.0, 1.0) = 0.0;
uniform vec4 mat_paint = vec4(0.55, 0.42, 0.85, 0.50);  // metallic, roughness, clearcoat, edge wear strength
uniform vec4 mat_steel = vec4(0.95, 0.26, 0.00, 0.20);
uniform float steel_tint = 0.18;      // joint/steel keeps at most ~20% of the palette colour
uniform float rim_strength = 0.55;    // clear-coat fresnel rim on paint
uniform float ao_strength = 0.8;
uniform vec4 mat_rubber = vec4(0.00, 0.85, 0.00, 0.10);
uniform vec4 mat_emissive = vec4(0.00, 0.40, 0.00, 0.00); // w unused; boost in emissive_gain
uniform float emissive_gain = 1.35;
uniform float detail_scale = 0.55;     // world-ish units of the rest-pose noise (higher = finer)
uniform float detail_strength = 1.0;   // scratches + panel lines
uniform vec3 env_sky = vec3(0.78, 0.82, 0.92);
uniform vec3 env_ground = vec3(0.30, 0.28, 0.32); // floor keeps metals from going black in dark arenas

varying vec3 paint;
varying float cls;
varying float partid;
varying vec4 rest;

float h31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	paint = COLOR.rgb;
	partid = COLOR.a;
	cls = floor(COLOR.a * 10.0 + 0.5);
	if (cls > 7.5) { cls = 0.0; } // glTF default alpha 1.0 = unclassified (part-tag alphas are rewritten at load)
	rest = CUSTOM0;
}

void fragment() {
	// Screen-door fade: every layer of the rig drops the same pixels, retaining opaque depth sorting.
	if (frame_opacity < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= frame_opacity) {
		discard;
	}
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
	if (m > 0.2 && m < 0.5 && paint.g < 0.05 && paint.b < 0.05) {
		// RED: fixed dark glossy red (Nova head fins), never player colours
		c = vec3(0.34, 0.012, 0.02) * (0.45 + 0.75 * k);
	}
	if (m > 0.2 && m < 0.5 && paint.r < 0.05 && paint.g < 0.05) {
		// NAVY: fixed dark navy (Nova pods/spikes), never player colours
		c = vec3(0.025, 0.045, 0.15) * (0.5 + 0.7 * k);
	}
	if (m > 0.2 && m < 0.5 && abs(paint.r - paint.g) < 0.02 && abs(paint.g - paint.b) < 0.02) {
		// STEEL: fixed light metal (joint balls), same for every paint scheme: metal ramp lifted to its bright half
		float si = clamp(idx + 3.0, 8.0, 15.0);
		c = texture(ramps, vec2((si + 0.5) / 16.0, 3.5 / 4.0)).rgb;
		float fr = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
		c = mix(c * 1.12, vec3(0.9), 0.25 * fr);
	}
	if (m > 0.35 && m < 0.6 && paint.b > 0.35 && paint.r > 0.15 && paint.g > 0.08 && paint.g < paint.r) {
		// VIOLET: fixed silver-gray (Nova helmet, ear discs), never player colours; lit per flat facet
		c = vec3(0.44, 0.45, 0.49) * (0.45 + 0.8 * k);
	}
	if (material_quality > 0.5 && cls > 1.5) {
		vec3 n = normalize(NORMAL);
		vec3 v = normalize(VIEW);
		vec3 l = normalize(light_dir);
		vec3 hv = normalize(l + v);
		float ndh = max(dot(n, hv), 0.0);
		float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
		vec3 rp = rest.xyz * detail_scale;
		float grain = vnoise(rp * 9.0);
		float blot = vnoise(rp * 2.3);
		float scr = (1.0 - smoothstep(0.0, 0.03, abs(vnoise(rp * vec3(34.0, 3.0, 34.0)) - 0.5))) * smoothstep(0.58, 0.72, vnoise(rp * 4.0 + 7.0)); // sparse short scratches
		float panel = 1.0 - smoothstep(0.0, 0.03, abs(fract(rest.y * detail_scale * 0.5 + 0.5) - 0.5));
		vec4 mp = mat_paint;
		if ((cls > 2.5 && cls < 3.5) || cls > 5.5) { mp = mat_steel; }
		if (cls > 3.5 && cls < 4.5) { mp = mat_rubber; }
		if (cls > 4.5) { mp = mat_emissive; }
		float ao = mix(1.0, rest.w, ao_strength);
		vec3 rf = reflect(-v, n);
		vec3 env = mix(env_ground, env_sky, clamp(rf.y * 0.5 + 0.5, 0.0, 1.0));
		float rough = clamp(mp.y + (grain - 0.5) * 0.25 * detail_strength, 0.05, 1.0);
		float sp = (pow(ndh, mix(4.0, 70.0, 1.0 - rough)) * (1.0 - rough) * 1.15 + pow(ndh, 10.0) * 0.18 * mp.x);  // broad lobe + core
		vec3 base = c;
		if (cls > 2.5 && cls < 3.5 || cls > 5.5) {
			// steel: desaturated bright metal, palette colour only as a tint (<= steel_tint)
			float lum = dot(c, vec3(0.30, 0.59, 0.11));
			float ts = cls > 6.5 ? 0.55 : (cls > 5.5 ? 0.04 : steel_tint);  // 7 = tinted metal (gold nozzles), 6 = blades
			base = mix(vec3(lum * 0.55 + 0.52), c, ts) * (cls > 5.5 ? 1.12 : 1.0);
		}
		vec3 tint = mix(vec3(1.0), base, mp.x);
		vec3 m = base * mix(1.0, 0.9, mp.x) + (env - 0.5) * tint * (0.5 * mp.x) + sp * tint * 0.8;
		m += mix(vec3(1.0), env_sky, 0.5) * (pow(ndh, 140.0) * 0.6 + fres * rim_strength) * mp.z;      // clear-coat sheen + visible rim
		// edge wear: bare metal showing through the paint on silhouettes/edges, broken up by noise
		float wear = smoothstep(0.5, 0.82, blot + fres * 1.0 - 0.2) * mp.w * 1.6;
		if (cls < 2.5) { m = mix(m, vec3(0.62, 0.63, 0.66) * (0.55 + 0.45 * k), clamp(wear, 0.0, 0.7) * detail_strength); }
				m *= 1.0 - 0.10 * panel * detail_strength * (cls < 2.5 ? 1.0 : 0.0);
		m = mix(m, vec3(0.78, 0.79, 0.82), 0.45 * scr * detail_strength * step(cls, 3.5));          // lighter scratch core
		m *= ao;
		if (cls > 4.5) { m = c * emissive_gain + fres * 0.25; } // eyes/lights: lifted, never shaded dark
		m = min(m, vec3(0.96));       // no blown highlights
		c = mix(c, m, material_quality);
	}
	if (glow > 0.001) {
		float pid = floor(partid * 255.0 + 0.5);
		bool tagged = material_quality > 0.5 ? cls > 6.5 && cls < 7.5 : (abs(pid - glow_ids.x) < 0.5 || abs(pid - glow_ids.y) < 0.5 || abs(pid - glow_ids.z) < 0.5 || abs(pid - glow_ids.w) < 0.5);
		if (tagged && glow_ids.x >= 0.0) {
			vec3 hot = mix(vec3(1.0, 0.32, 0.06), vec3(1.0, 0.86, 0.55), smoothstep(0.55, 1.0, glow));
			c = mix(c, hot, clamp(glow * 0.9, 0.0, 0.92)) + hot * glow * 0.25;
		}
	}
	ALBEDO = mix(c, vec3(1.0), flash);
}
