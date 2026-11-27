shader_type spatial;
render_mode diffuse_burley, cull_disabled;

global uniform float g_snow_line;
global uniform float g_wind;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform float sway = 1.0;
uniform float snow_amount = 1.0;
uniform float rough = 0.85;
uniform float snow_bias = 0.0;

varying float v_snow;
varying float v_var;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float ph = origin.x * 0.13 + origin.z * 0.17;
	float w = sin(TIME * 1.1 + ph) * 0.6 + sin(TIME * 2.3 + ph * 1.7) * 0.25 + sin(TIME * 5.1 + wp.x + wp.z) * 0.1 * COLOR.a;
	float bend = w * g_wind * sway * (0.004 * h * h + COLOR.a * 0.05);
	VERTEX.x += bend;
	VERTEX.z += bend * 0.6;
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float alt = smoothstep(g_snow_line - 60.0, g_snow_line + 30.0, wp.y + snow_bias);
	v_snow = clamp((alt + g_snow_cover) * smoothstep(0.15, 0.7, wn.y) * snow_amount, 0.0, 1.0);
	v_var = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * 1.6 * (0.8 + 0.4 * v_var);
	col = mix(col, col * vec3(1.1, 1.0, 0.75), clamp(v_var - 0.6, 0.0, 1.0));
	col = mix(col, vec3(0.62, 0.66, 0.72), v_snow);
	col *= 1.0 - g_wet * 0.25 * (1.0 - v_snow);
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.5, v_snow);
	SPECULAR = mix(0.12, 0.4, v_snow);
	BACKLIGHT = col * 0.35 * COLOR.a;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
