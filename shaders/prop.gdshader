shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Textured props: logs, structures, ship, bunker, temple. Vertex colour tints
// the photo texture; snow settles on upward faces outdoors, rain makes it wet.
global uniform float g_snow_line;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal = false;
uniform float uv_scale = 1.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float snow_amount = 1.0;
uniform float tint_boost = 1.0;

varying float v_snow;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float alt = smoothstep(g_snow_line - 40.0, g_snow_line + 40.0, wp.y) * step(-100.0, wp.y);
	v_snow = clamp((alt + g_snow_cover) * smoothstep(0.55, 0.9, wn.y) * snow_amount, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 tex = texture(albedo_tex, uv).rgb;
	vec3 col = tex * COLOR.rgb * tint_boost;
	col = mix(col, vec3(0.85, 0.88, 0.93), v_snow);
	float wet = g_wet * (1.0 - v_snow);
	col *= 1.0 - wet * 0.25;
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.5, v_snow) - wet * 0.3;
	METALLIC = metal;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	}
}
