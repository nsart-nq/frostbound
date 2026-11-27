shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Alpha-tested foliage cards (spruce needles, birch leaves, ferns) with wind,
// light transmission, per-instance colour variation and snow on top.
global uniform float g_snow_line;
global uniform float g_wind;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D far_tex : source_color, filter_linear_mipmap;
uniform bool has_far = false;
uniform float far_start = 18.0;
uniform float far_end = 55.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_var = vec3(1.08, 1.02, 0.85);
uniform float sway = 1.0;
uniform float flutter = 0.5;
uniform float snow_amount = 1.0;
uniform float translucency = 0.55;
uniform float alpha_cut = 0.42;

varying float v_snow;
varying float v_var;
varying float v_dist;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float ph = origin.x * 0.13 + origin.z * 0.17;
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 + origin.x * 0.01);
	float w = (sin(TIME * 1.1 + ph) * 0.6 + sin(TIME * 2.3 + ph * 1.7) * 0.25) * gust;
	float bend = w * g_wind * sway * 0.0035 * h * h;
	float fl = sin(TIME * 6.5 + wp.x * 2.1 + wp.z * 1.7 + VERTEX.y * 3.0) * 0.04 * flutter * COLOR.a * g_wind;
	VERTEX.x += bend + fl;
	VERTEX.z += bend * 0.6 + fl * 0.7;
	VERTEX.y += fl * 0.5;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float alt = smoothstep(g_snow_line - 60.0, g_snow_line + 30.0, wp.y);
	v_snow = clamp((alt + g_snow_cover) * smoothstep(0.35, 0.85, wn.y) * snow_amount, 0.0, 1.0);
	v_var = INSTANCE_CUSTOM.r;
	v_dist = length(wp - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (has_far) {
		float ft = smoothstep(far_start, far_end, v_dist);
		if (ft > 0.0) t = mix(t, texture(far_tex, UV), ft);
	}
	vec3 col = t.rgb * tint * COLOR.rgb;
	col *= mix(vec3(0.85), tint_var, v_var);
	col = mix(col, vec3(0.86, 0.89, 0.95), v_snow * smoothstep(0.3, 0.6, t.g + 0.2));
	col *= 1.0 - g_wet * 0.2 * (1.0 - v_snow);
	ALBEDO = col;
	ALPHA = t.a;
	// keep thin needles from vanishing in the distance
	ALPHA_SCISSOR_THRESHOLD = mix(alpha_cut, alpha_cut * 0.45, smoothstep(15.0, 120.0, v_dist));
	ROUGHNESS = mix(0.78, 0.5, v_snow);
	SPECULAR = 0.25;
	BACKLIGHT = col * translucency * (1.0 - v_snow);
}
