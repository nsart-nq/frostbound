shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Boulders and cave walls: world-space triplanar photo rock (same texture as the
// cliffs), moss on upward faces in the forest, snow above the snow line.
global uniform float g_snow_line;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moss = 0.6;
uniform float tile = 3.5;

varying vec3 wpos;
varying vec3 wnorm;
varying float v_var;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_var = INSTANCE_CUSTOM.r;
}

vec4 tri(float layer, vec3 p, vec3 bw, out vec3 n) {
	float s = 1.0 / tile;
	vec4 ax = texture(albedo_arr, vec3(p.zy * s, layer));
	vec4 ay = texture(albedo_arr, vec3(p.xz * s, layer));
	vec4 az = texture(albedo_arr, vec3(p.xy * s, layer));
	vec3 nx = texture(normal_arr, vec3(p.zy * s, layer)).rgb * 2.0 - 1.0;
	vec3 ny = texture(normal_arr, vec3(p.xz * s, layer)).rgb * 2.0 - 1.0;
	vec3 nz = texture(normal_arr, vec3(p.xy * s, layer)).rgb * 2.0 - 1.0;
	vec3 wx = vec3(nx.z * sign(wnorm.x), -nx.y, nx.x);
	vec3 wy = vec3(ny.x, ny.z * sign(wnorm.y), -ny.y);
	vec3 wz = vec3(nz.x, -nz.y, nz.z * sign(wnorm.z));
	n = normalize(wx * bw.x + wy * bw.y + wz * bw.z);
	return ax * bw.x + ay * bw.y + az * bw.z;
}

void fragment() {
	vec3 bw = pow(abs(wnorm), vec3(5.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 n;
	vec4 rock = tri(3.0, wpos, bw, n);
	vec3 col = rock.rgb * (0.8 + 0.35 * v_var);
	// moss / forest litter on top faces below the alpine zone
	float alpine = smoothstep(g_snow_line - 120.0, g_snow_line - 40.0, wpos.y);
	float top = smoothstep(0.45, 0.85, wnorm.y + (rock.g - 0.4) * 0.6);
	vec3 mn;
	vec4 m = tri(1.0, wpos, bw, mn);
	col = mix(col, m.rgb * vec3(0.8, 1.0, 0.7), top * moss * (1.0 - alpine));
	// snow
	float snow = clamp((smoothstep(g_snow_line - 50.0, g_snow_line + 20.0, wpos.y) + g_snow_cover) * smoothstep(0.35, 0.75, wnorm.y), 0.0, 1.0);
	col = mix(col, vec3(0.85, 0.88, 0.93), snow);
	col *= 1.0 - g_wet * 0.3 * (1.0 - snow);
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.55, snow) - g_wet * 0.35;
	vec3 wn = normalize(mix(wnorm, n, 0.75));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
