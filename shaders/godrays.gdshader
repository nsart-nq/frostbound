shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Screen-space crepuscular rays ("god rays") + lens flare. Sky pixels (max depth)
// are marched towards the sun's screen position and added on top of the image.
global uniform vec3 g_sun_dir;
global uniform vec3 g_sun_color;
global uniform float g_rays;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform int samples = 28;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float sky_at(vec2 uv) {
	float d = texture(depth_tex, uv).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return step(0.99999, d);
	#else
	return step(d, 0.00001);
	#endif
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec4 sp = PROJECTION_MATRIX * VIEW_MATRIX * vec4(cam + g_sun_dir * 1000.0, 1.0);
	float in_front = step(0.0, sp.w);
	vec2 sun_uv = (sp.xy / sp.w) * 0.5 + 0.5;
	vec2 uv = SCREEN_UV;
	vec2 delta = (sun_uv - uv) / float(samples) * 0.9;
	float acc = 0.0;
	float decay = 1.0;
	vec2 p = uv;
	for (int i = 0; i < samples; i++) {
		p += delta;
		if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) break;
		acc += sky_at(p) * decay;
		decay *= 0.955;
	}
	acc /= float(samples);
	float dist = length((uv - sun_uv) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0));
	float falloff = exp(-dist * 1.6);
	float up = clamp(g_sun_dir.y * 4.0 + 0.2, 0.0, 1.0);
	vec3 rays = g_sun_color * acc * falloff * 1.3 * g_rays * in_front * up;
	// lens flare ghosts along the sun-centre axis, only when the sun itself is visible
	float vis = sky_at(clamp(sun_uv, vec2(0.001), vec2(0.999))) * in_front * step(0.0, sun_uv.x) * step(sun_uv.x, 1.0) * step(0.0, sun_uv.y) * step(sun_uv.y, 1.0);
	vec2 axis = vec2(0.5) - sun_uv;
	vec3 flare = vec3(0.0);
	for (int k = 1; k <= 4; k++) {
		vec2 gp = sun_uv + axis * (float(k) * 0.55);
		float r = 0.02 + 0.025 * float(k);
		float g = smoothstep(r, r * 0.6, length((uv - gp) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0)));
		flare += g * vec3(0.4 + 0.15 * float(k), 0.35, 0.25 + 0.1 * float(k)) * 0.035;
	}
	ALBEDO = rays + flare * vis * g_rays * up * g_sun_color;
	ALPHA = 1.0;
}
