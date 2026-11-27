shader_type sky;
render_mode use_quarter_res_pass;

uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 moon_dir = vec3(-0.3, -0.6, -0.2);
uniform float daylight = 1.0;  // 0 night .. 1 day
uniform float sunset = 0.0;    // 0..1 golden hour amount
uniform float clouds = 0.35;   // coverage
uniform float storm = 0.0;     // darkens
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D cloud_noise : repeat_enable, filter_linear;
uniform bool volumetric = true;

// Raymarched cloud layer (rendered at quarter resolution, composited in the main pass)
vec4 clouds3d(vec3 d, vec3 sun, float day, float sunset_k, float cover, float storm_k, float time) {
	if (d.y < 0.015) return vec4(0.0);
	float base = 1300.0; float top = 2300.0;
	float t0 = base / d.y; float t1 = min(top / d.y, t0 + 7000.0);
	const int STEPS = 18;
	float dt = (t1 - t0) / float(STEPS);
	vec3 wind = vec3(time * 6.0, 0.0, time * 2.5);
	float trans = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(d, sun);
	float phase = 0.6 + 0.9 * pow(max(mu, 0.0), 8.0) + 0.25 * pow(max(mu, 0.0), 2.0);
	vec3 sun_col = mix(vec3(1.0, 0.55, 0.3), vec3(1.0, 0.97, 0.92), smoothstep(0.02, 0.35, sun.y));
	vec3 amb = mix(vec3(0.05, 0.06, 0.09), vec3(0.55, 0.62, 0.75), day);
	float thr = 1.08 - cover * 0.78;
	for (int i = 0; i < STEPS; i++) {
		float t = t0 + dt * (float(i) + 0.5);
		vec3 p = d * t + wind;
		float hfrac = clamp((p.y - base) / (top - base), 0.0, 1.0);
		float shape = texture(cloud_noise, p * 0.00022).r;
		float detail = texture(cloud_noise, p * 0.0011 + 0.3).r;
		float dens = shape * 0.75 + detail * 0.25;
		dens = smoothstep(thr, thr + 0.2, dens) * smoothstep(0.0, 0.2, hfrac) * smoothstep(1.0, 0.55, hfrac);
		if (dens > 0.01) {
			// short light march towards the sun
			float ls = texture(cloud_noise, (p + sun * 180.0) * 0.00022).r * 0.75 + texture(cloud_noise, (p + sun * 180.0) * 0.0011 + 0.3).r * 0.25;
			float ld = smoothstep(thr, thr + 0.2, ls);
			float shadow = exp(-ld * 2.2) * (1.0 - storm_k * 0.6);
			float powder = 1.0 - exp(-dens * 3.0);
			vec3 c = sun_col * shadow * phase * powder * day * 1.6 + amb * (0.55 + hfrac * 0.45);
			c = mix(c, c * vec3(1.15, 0.75, 0.6), sunset_k * 0.5);
			float a = 1.0 - exp(-dens * dt * 0.006);
			acc += c * a * trans;
			trans *= 1.0 - a;
			if (trans < 0.03) break;
		}
	}
	float fade = smoothstep(0.015, 0.12, d.y);
	return vec4(acc, (1.0 - trans) * fade);
}

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define VOLUMETRIC_OK false
#else
#define VOLUMETRIC_OK true
#endif

void sky() {
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (volumetric && AT_QUARTER_RES_PASS) {
		vec4 cl = clouds3d(EYEDIR, normalize(sun_dir), daylight + (1.0 - daylight) * 0.08, sunset, clouds, storm, TIME);
		COLOR = cl.rgb; ALPHA = cl.a;
	} else {
	#else
	{
	#endif
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 day_top = vec3(0.13, 0.30, 0.64);
	vec3 day_hor = vec3(0.70, 0.78, 0.86);
	vec3 night_top = vec3(0.008, 0.014, 0.035);
	vec3 night_hor = vec3(0.04, 0.06, 0.1);
	vec3 top = mix(night_top, day_top, daylight);
	vec3 hor = mix(night_hor, day_hor, daylight);
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	vec3 sunset_col = vec3(1.0, 0.45, 0.18);
	hor = mix(hor, sunset_col, sunset * pow(sd, 3.0) * 0.9 + sunset * 0.25);
	vec3 col = mix(hor, top, pow(clamp(up, 0.0, 1.0), 0.45));
	if (up < 0.0) { col = mix(hor, hor * 0.55, clamp(-up * 3.0, 0.0, 1.0)); }
	// sun
	float sun = smoothstep(0.9993, 0.9996, sd);
	col += vec3(1.0, 0.92, 0.8) * sun * 18.0 * (1.0 - storm);
	col += vec3(1.0, 0.7, 0.4) * pow(sd, 64.0) * (0.6 + sunset) * (1.0 - storm * 0.8) * daylight;
	col += vec3(1.0, 0.85, 0.6) * pow(sd, 6.0) * 0.12 * daylight;
	// moon & stars
	float md = max(dot(d, normalize(moon_dir)), 0.0);
	float night = 1.0 - daylight;
	col += vec3(0.8, 0.85, 1.0) * smoothstep(0.9990, 0.9993, md) * 3.0 * night;
	col += vec3(0.3, 0.4, 0.6) * pow(md, 40.0) * 0.25 * night;
	if (up > 0.0) {
		vec3 sp = floor(d * 380.0);
		float st = hash(sp);
		float tw = 0.6 + 0.4 * sin(TIME * 2.0 + st * 60.0);
		col += vec3(0.9, 0.95, 1.0) * step(0.9975, st) * night * tw * smoothstep(0.0, 0.25, up) * (1.0 - clouds) * 1.4;
		// aurora (northern lights)
		float ax = d.x * 1.6 + sin(d.z * 3.0 + TIME * 0.05) * 0.6;
		float aurora = smoothstep(0.1, 0.5, up) * (1.0 - smoothstep(0.5, 0.9, up));
		float band = pow(0.5 + 0.5 * sin(ax * 6.0 + TIME * 0.11 + sin(d.z * 7.0 + TIME * 0.07) * 1.5), 6.0);
		col += vec3(0.1, 0.9, 0.5) * aurora * band * night * night * 0.35 * (1.0 - clouds) * step(d.z, 0.1);
	}
	// volumetric clouds come from the quarter-res pass; the radiance cubemap uses the cheap 2D layer
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (volumetric && !AT_CUBEMAP_PASS) {
		col = mix(col, QUARTER_RES_COLOR.rgb / max(QUARTER_RES_COLOR.a, 0.001), QUARTER_RES_COLOR.a);
	} else
	#endif
	if (up > 0.0) {
		vec2 base_uv = d.xz / (up + 0.08);
		vec2 cuv = base_uv * 0.22 + TIME * vec2(0.0012, 0.0006);
		float c1 = texture(cloud_tex, cuv).r;
		float c2 = texture(cloud_tex, cuv * 2.3 + vec2(0.31, 0.17) + TIME * 0.0008).r;
		float c3 = texture(cloud_tex, cuv * 5.7 + vec2(0.7, 0.4)).r;
		float c = c1 * 0.55 + c2 * 0.3 + c3 * 0.15;
		float cov = smoothstep(1.0 - clouds - 0.12, 1.0 - clouds + 0.22, c);
		// fake self-shadowing: sample towards the sun
		vec2 sun_off = normalize(sun_dir.xz + vec2(0.0001)) * 0.025;
		float cs = texture(cloud_tex, cuv + sun_off).r * 0.55 + texture(cloud_tex, (cuv + sun_off) * 2.3 + vec2(0.31, 0.17) + TIME * 0.0008).r * 0.3 + c3 * 0.15;
		float shade = clamp((c - cs) * 4.0 + 0.55, 0.0, 1.0);
		vec3 lit = mix(vec3(0.05, 0.06, 0.08), vec3(1.0, 0.99, 0.97), daylight);
		vec3 dark = mix(vec3(0.02, 0.025, 0.035), vec3(0.52, 0.56, 0.64), daylight);
		vec3 ccol = mix(dark, lit, shade);
		ccol = mix(ccol, vec3(1.0, 0.58, 0.38) * (0.6 + shade * 0.6), sunset * 0.65);
		ccol *= 1.0 - storm * 0.55;
		ccol += vec3(1.0, 0.85, 0.65) * pow(sd, 10.0) * 0.8 * daylight * (1.0 - cov * 0.4); // silver lining
		float fade = smoothstep(0.0, 0.18, up);
		col = mix(col, ccol, cov * fade * 0.97);
	}
	col = mix(col, mix(vec3(0.25, 0.27, 0.3), vec3(0.01), night) * (0.8 + 0.2 * daylight), storm * 0.65);
	COLOR = col;
}
}
