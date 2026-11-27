shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float g_snow_line;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear; // r = forest density, g = path/scar
uniform vec2 terrain_origin = vec2(-1024.0);
uniform float terrain_size = 2048.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n1 = texture(noise_tex, wpos.xz * 0.0045).r;
	float n2 = texture(noise_tex, wpos.xz * 0.031).r;
	float n3 = texture(noise_tex, wpos.xz * 0.21).r;
	float n4 = texture(noise_tex, wpos.xz * 1.37).r;
	vec2 muv = (wpos.xz - terrain_origin) / terrain_size;
	vec4 mask = texture(mask_tex, muv);
	float slope = 1.0 - wnorm.y;

	vec3 meadow = mix(vec3(0.21, 0.29, 0.10), vec3(0.31, 0.35, 0.13), smoothstep(0.3, 0.75, n1));
	meadow = mix(meadow, vec3(0.42, 0.33, 0.16), smoothstep(0.62, 0.8, n2) * 0.45); // dry patches
	vec3 moss = mix(vec3(0.14, 0.17, 0.07), vec3(0.20, 0.21, 0.09), n2);
	vec3 needles = mix(vec3(0.17, 0.12, 0.07), vec3(0.25, 0.18, 0.10), n3);
	vec3 forest = mix(moss, needles, smoothstep(0.35, 0.65, n2 + n4 * 0.3));
	vec3 col = mix(meadow, forest, smoothstep(0.25, 0.7, mask.r + (n2 - 0.5) * 0.3));
	col *= 0.82 + 0.36 * n4;

	vec3 dirt = mix(vec3(0.26, 0.20, 0.13), vec3(0.34, 0.27, 0.18), n4);
	col = mix(col, dirt, clamp(mask.g, 0.0, 1.0));

	vec3 rock = mix(vec3(0.30, 0.30, 0.31), vec3(0.47, 0.45, 0.42), smoothstep(0.3, 0.7, n2));
	rock = mix(rock, vec3(0.22, 0.21, 0.21), smoothstep(0.55, 0.8, n3) * 0.6);
	rock *= 0.8 + 0.4 * n4;
	// sedimentary banding on cliffs
	float strata = sin(wpos.y * 1.7 + n2 * 6.0 + n1 * 10.0) * 0.5 + 0.5;
	float strata2 = sin(wpos.y * 5.3 + n3 * 4.0) * 0.5 + 0.5;
	rock *= 0.78 + strata * 0.22 + strata2 * 0.08;
	rock = mix(rock, rock * vec3(1.08, 0.98, 0.9), smoothstep(0.6, 0.9, n1) * 0.5); // iron stains
	float rock_w = smoothstep(0.26, 0.42, slope + (n3 - 0.5) * 0.22);
	// high alpine: bare rock & gravel above the tree line
	float alpine = smoothstep(g_snow_line - 120.0, g_snow_line - 30.0, wpos.y + (n1 - 0.5) * 50.0);
	col = mix(col, mix(rock, vec3(0.40, 0.38, 0.33), 0.35), alpine * 0.8);
	col = mix(col, rock, rock_w);

	float sand_w = 1.0 - smoothstep(1.4, 3.6, wpos.y + (n2 - 0.5) * 2.2);
	vec3 sand = mix(vec3(0.56, 0.51, 0.41), vec3(0.66, 0.61, 0.50), n3) * (0.9 + 0.2 * n4);
	sand = mix(sand, sand * 0.62, 1.0 - smoothstep(-0.2, 0.9, wpos.y)); // wet sand
	col = mix(col, sand, sand_w * (1.0 - rock_w * 0.6));
	// pebbles on the shore
	col = mix(col, vec3(0.35, 0.34, 0.33) * (0.7 + 0.6 * n4), sand_w * smoothstep(0.62, 0.75, n3) * 0.6);

	float snow_h = g_snow_line + (n1 - 0.5) * 70.0 + (n3 - 0.5) * 18.0;
	float snow_w = smoothstep(snow_h - 8.0, snow_h + 14.0, wpos.y);
	float snow_slope = 1.0 - smoothstep(0.42, 0.62, slope - smoothstep(g_snow_line + 120.0, g_snow_line + 260.0, wpos.y) * 0.25);
	snow_w = max(snow_w * snow_slope, g_snow_cover * (1.0 - rock_w) * (1.0 - sand_w));
	vec3 snow = mix(vec3(0.80, 0.85, 0.93), vec3(0.96, 0.97, 1.0), n3) ;
	col = mix(col, snow, clamp(snow_w, 0.0, 1.0));

	float wet = g_wet * (1.0 - snow_w);
	col *= 1.0 - wet * 0.32;
	ALBEDO = min(pow(col, vec3(2.2)) * 1.5, vec3(0.78));
	ROUGHNESS = mix(mix(0.93, 0.55, sand_w * (1.0 - smoothstep(-0.2, 0.9, wpos.y))), 0.45, snow_w) - wet * 0.35;
	SPECULAR = mix(0.3, 0.5, snow_w);
	vec3 nm = texture(normal_tex, wpos.xz * 0.35).rgb;
	vec3 nm2 = texture(normal_tex, wpos.xz * 0.06).rgb;
	NORMAL_MAP = normalize(mix(nm, nm2, 0.5));
	NORMAL_MAP_DEPTH = mix(1.4, 0.5, snow_w);
}
