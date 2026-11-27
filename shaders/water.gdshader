shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

uniform sampler2D height_tex : filter_nearest; // terrain heights (RF)
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec2 terrain_origin = vec2(-1024.0);
uniform float terrain_size = 2048.0;
uniform float terrain_res = 513.0;
uniform float water_y = 0.0;
uniform float wave_amp = 0.35;
uniform vec3 deep_color : source_color = vec3(0.02, 0.08, 0.11);
uniform vec3 shallow_color : source_color = vec3(0.10, 0.30, 0.30);
uniform float foam_amount = 1.0;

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
	vec2 dirs[4] = vec2[](vec2(0.8, 0.6), vec2(-0.5, 0.86), vec2(0.2, -0.98), vec2(-0.9, -0.3));
	float lens[4] = float[](38.0, 21.0, 13.0, 7.5);
	float amps[4] = float[](1.0, 0.55, 0.3, 0.16);
	for (int k = 0; k < 4; k++) {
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

void fragment() {
	float th = terrain_h(wpos.xz);
	float depth = water_y - th;
	vec2 uv1 = wpos.xz * 0.045 + TIME * vec2(0.010, 0.006);
	vec2 uv2 = wpos.xz * 0.11 - TIME * vec2(0.007, 0.012);
	vec3 nm = normalize(texture(normal_tex, uv1).rgb + texture(normal_tex, uv2).rgb - 1.0 + vec3(0.0,0.0,0.0));
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.6;
	float dt = clamp(depth / 9.0, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, sqrt(dt));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float fn = texture(noise_tex, wpos.xz * 0.25 + TIME * 0.03).r;
	float fn2 = texture(noise_tex, wpos.xz * 0.7 - TIME * 0.05).r;
	float shore = 1.0 - smoothstep(0.0, 1.6 + fn * 1.2, depth);
	float band = smoothstep(0.55, 0.75, sin(depth * 3.0 - TIME * 1.6 + fn * 4.0) * 0.5 + 0.5) * (1.0 - smoothstep(0.3, 2.6, depth));
	float foam = clamp(shore * smoothstep(0.35, 0.6, fn2) + band * fn2 * 0.8, 0.0, 1.0) * foam_amount;
	col = mix(col, vec3(0.9, 0.93, 0.95), foam);
	ALBEDO = col;
	ROUGHNESS = mix(0.04, 0.7, foam);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = clamp(mix(0.55, 0.97, smoothstep(0.0, 4.0, depth)) + fres * 0.35 + foam, 0.0, 1.0) * smoothstep(-0.05, 0.35, depth);
}
