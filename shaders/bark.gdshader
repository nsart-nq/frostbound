shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Tree trunks: photo bark texture with wind sway matching the foliage.
global uniform float g_snow_line;
global uniform float g_wind;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 0.5);
uniform float sway = 1.0;

varying float v_snow;
varying float v_var;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float ph = origin.x * 0.13 + origin.z * 0.17;
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 + origin.x * 0.01);
	float w = (sin(TIME * 1.1 + ph) * 0.6 + sin(TIME * 2.3 + ph * 1.7) * 0.25) * gust;
	float bend = w * g_wind * sway * 0.0035 * h * h;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.6;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float alt = smoothstep(g_snow_line - 60.0, g_snow_line + 30.0, wp.y);
	v_snow = clamp((alt + g_snow_cover) * smoothstep(0.5, 0.9, wn.y), 0.0, 1.0);
	v_var = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = texture(albedo_tex, uv).rgb * COLOR.rgb * (0.85 + 0.3 * v_var);
	col = mix(col, vec3(0.85, 0.88, 0.93), v_snow);
	col *= 1.0 - g_wet * 0.3;
	ALBEDO = col;
	ROUGHNESS = 0.9 - g_wet * 0.3;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
}
