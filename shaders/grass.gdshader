shader_type spatial;
render_mode diffuse_burley, cull_disabled;

global uniform float g_snow_line;
global uniform float g_wind;
global uniform vec3 g_player_pos;
uniform sampler2D height_tex : filter_nearest;
uniform sampler2D mask_tex : filter_linear; // b = grass density
uniform vec2 terrain_origin = vec2(-1024.0);
uniform float terrain_size = 2048.0;
uniform float terrain_res = 513.0;
uniform float patch_size = 96.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 base_col = vec3(0.13, 0.23, 0.07);
uniform vec3 tip_col = vec3(0.40, 0.50, 0.19);

varying float v_t;
varying float v_fade;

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

void vertex() {
	// instance origin is a fixed offset inside the patch; wrap around the camera
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 cam = g_player_pos.xz;
	vec2 rel = mod(o.xz - cam + patch_size * 0.5, patch_size) - patch_size * 0.5;
	vec2 world = cam + rel;
	float gh = terrain_h(world);
	vec2 muv = (world - terrain_origin) / terrain_size;
	float dens = texture(mask_tex, muv).b;
	float dist = length(rel);
	v_fade = 1.0 - smoothstep(patch_size * 0.32, patch_size * 0.48, dist);
	float hide = step(dens, fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453));
	float alpine = 1.0 - smoothstep(g_snow_line - 120.0, g_snow_line - 60.0, gh);
	float s = v_fade * (1.0 - hide) * alpine * smoothstep(3.6, 5.0, gh);
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz * s;
	float t = VERTEX.y;
	v_t = t;
	float ph = world.x * 0.21 + world.y * 0.17;
	float w = sin(TIME * 1.8 + ph) * 0.6 + sin(TIME * 3.7 + ph * 2.3) * 0.25;
	v.x += w * g_wind * 0.12 * t * t;
	v.z += w * g_wind * 0.07 * t * t;
	vec2 away = world - g_player_pos.xz;
	float pd = length(away);
	if (pd < 1.2 && pd > 0.001) { v.xz += normalize(away) * (1.2 - pd) * 0.6 * t; v.y *= 0.6 + pd * 0.33; }
	vec3 wp = vec3(world.x, gh - 0.05, world.y) + v;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec4 tx = texture(albedo_tex, UV);
	vec3 c = tx.rgb * mix(vec3(0.7), vec3(1.0), v_t);
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.8) * vec3(0.95, 0.95, 0.82);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALBEDO = c * (0.75 + 0.35 * COLOR.r);
	BACKLIGHT = c * 0.5 * v_t;
	ROUGHNESS = 0.9;
	SPECULAR = 0.08;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	AO = 1.0;
	AO_LIGHT_AFFECT = 0.0;
}
