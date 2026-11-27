shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

// Ocean / lake: gerstner-like waves, screen-space reflections of the scene,
// refraction of the shallow bottom, depth tint and shoreline foam.
uniform sampler2D height_tex : filter_nearest; // terrain heights (RF)
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 terrain_origin = vec2(-1024.0);
uniform float terrain_size = 2048.0;
uniform float terrain_res = 513.0;
uniform float water_y = 0.0;
uniform float wave_amp = 0.35;
uniform vec3 deep_color = vec3(0.012, 0.05, 0.075);
uniform vec3 shallow_color = vec3(0.07, 0.22, 0.22);
uniform float foam_amount = 1.0;
uniform float clarity = 6.0;     // metres of visible depth
uniform bool ssr = true;

varying vec3 wpos;

float terrain_h(vec2 xz) {
	vec2 g = (xz - terrain_origin) / terrain_size * (terrain_res - 1.0);
	g = clamp(g, vec2(0.0), vec2(terrain_res - 1.001));
	ivec2 i = ivec2(floor(g));
	vec2 f = fract(g);
	float a = texelFetch(height_tex, i, 0).r;
	float b = texelFetch(height_tex, i + ivec2(1, 0), 0).r;
	float c = texelFetch(height_tex, i + ivec2(0, 1), 0).r;
	float d = texelFetch(height_tex, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 wave(vec2 p, float t, out vec3 n) {
	float h = 0.0; vec2 grad = vec2(0.0);
	vec2 dirs[5] = vec2[](vec2(0.8, 0.6), vec2(-0.5, 0.86), vec2(0.2, -0.98), vec2(-0.9, -0.3), vec2(0.6, -0.4));
	float lens[5] = float[](42.0, 23.0, 13.0, 7.5, 4.2);
	float amps[5] = float[](1.0, 0.55, 0.3, 0.16, 0.07);
	for (int k = 0; k < 5; k++) {
		float w = 6.2831 / lens[k];
		float ph = dot(dirs[k], p) * w + t * sqrt(9.8 * w);
		h += sin(ph) * amps[k];
		grad += dirs[k] * w * cos(ph) * amps[k];
	}
	h *= wave_amp; grad *= wave_amp;
	n = normalize(vec3(-grad.x, 1.0, -grad.y));
	return vec3(0.0, h, 0.0);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float depth = water_y - terrain_h(wpos.xz);
	float damp = clamp(depth / 3.0, 0.15, 1.0);
	vec3 n;
	vec3 off = wave(wpos.xz, TIME, n);
	VERTEX.y += off.y * damp;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), n, damp));
	wpos.y += off.y * damp;
}

vec3 view_pos(vec2 uv, float d, mat4 inv_proj) {
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	#else
	vec4 ndc = vec4(uv * 2.0 - 1.0, d, 1.0);
	#endif
	vec4 v = inv_proj * ndc;
	return v.xyz / v.w;
}

void fragment() {
	float th = terrain_h(wpos.xz);
	float depth = water_y - th;
	// detail normals (two scrolling layers) in world space, then to view space
	vec2 uv1 = wpos.xz * 0.045 + TIME * vec2(0.010, 0.006);
	vec2 uv2 = wpos.xz * 0.13 - TIME * vec2(0.007, 0.012);
	vec3 d1 = texture(normal_tex, uv1).rgb * 2.0 - 1.0;
	vec3 d2 = texture(normal_tex, uv2).rgb * 2.0 - 1.0;
	vec3 detail = vec3(d1.x + d2.x, 0.0, -(d1.y + d2.y)) * 0.22;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + detail);
	vec3 vn = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 V = normalize(-VERTEX);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(vn, V), 0.0, 1.0), 5.0);

	// refraction: what is under the surface, distorted by the waves
	vec2 ruv = clamp(SCREEN_UV + vn.xz * 0.035 * clamp(depth, 0.0, 2.0), vec2(0.001), vec2(0.999));
	float sd = texture(depth_tex, ruv).r;
	vec3 under_vs = view_pos(ruv, sd, INV_PROJECTION_MATRIX);
	if (under_vs.z > VERTEX.z) { ruv = SCREEN_UV; sd = texture(depth_tex, ruv).r; under_vs = view_pos(ruv, sd, INV_PROJECTION_MATRIX); }
	float water_path = max(VERTEX.z - under_vs.z, 0.0);
	vec3 below = texture(screen_tex, ruv).rgb;
	float absorb = clamp(1.0 - exp(-water_path / clarity), 0.0, 1.0);
	vec3 water_col = mix(below * mix(vec3(0.75, 0.9, 0.88), shallow_color * 3.0, 0.3), deep_color, absorb);
	water_col = mix(water_col, shallow_color, clamp(absorb * 0.4, 0.0, 0.4));

	// screen-space reflection
	vec3 refl = vec3(0.0);
	float hit = 0.0;
	if (ssr) {
		vec3 R = normalize(reflect(-V, vn));
		vec3 p = VERTEX;
		float stp = 0.6 + length(VERTEX) * 0.02;
		for (int i = 0; i < 28; i++) {
			p += R * stp;
			stp *= 1.17;
			vec4 c = PROJECTION_MATRIX * vec4(p, 1.0);
			if (c.w <= 0.0) break;
			vec2 suv = c.xy / c.w * 0.5 + 0.5;
			if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) break;
			float d = texture(depth_tex, suv).r;
			vec3 sp = view_pos(suv, d, INV_PROJECTION_MATRIX);
			float diff = sp.z - p.z;
			if (diff > 0.0 && diff < stp * 2.5 + 0.5) {
				vec2 edge = smoothstep(vec2(0.0), vec2(0.08), suv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - suv);
				hit = edge.x * edge.y * (1.0 - smoothstep(24.0, 28.0, float(i)));
				refl = texture(screen_tex, suv).rgb;
				break;
			}
		}
	}

	// shoreline foam
	float fn = texture(noise_tex, wpos.xz * 0.25 + TIME * 0.03).r;
	float fn2 = texture(noise_tex, wpos.xz * 0.7 - TIME * 0.05).r;
	float shore = 1.0 - smoothstep(0.0, 1.4 + fn * 1.2, depth);
	float band = smoothstep(0.55, 0.75, sin(depth * 3.0 - TIME * 1.6 + fn * 4.0) * 0.5 + 0.5) * (1.0 - smoothstep(0.3, 2.6, depth));
	float foam = clamp(shore * smoothstep(0.35, 0.6, fn2) + band * fn2 * 0.8, 0.0, 1.0) * foam_amount;
	// wave crests
	foam += smoothstep(0.78, 0.95, fn) * smoothstep(0.2, 0.6, wpos.y - water_y) * 0.4 * foam_amount;
	foam = clamp(foam, 0.0, 1.0);

	vec3 col = water_col * (1.0 - fres * hit);
	ALBEDO = mix(col * 0.35, vec3(0.92, 0.94, 0.96), foam);
	EMISSION = mix(water_col * 0.65 + refl * fres * hit, vec3(0.0), foam);
	ROUGHNESS = mix(0.03, 0.7, foam);
	SPECULAR = mix(0.5, 0.15, hit);
	METALLIC = 0.0;
	NORMAL = vn;
	ALPHA = smoothstep(-0.05, 0.25, depth);
}
