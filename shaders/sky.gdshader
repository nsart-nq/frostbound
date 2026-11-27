shader_type sky;
render_mode use_quarter_res_pass;

uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 moon_dir = vec3(-0.3, -0.6, -0.2);
uniform float daylight = 1.0;  // 0 night .. 1 day
uniform float sunset = 0.0;    // 0..1 golden hour amount
uniform float clouds = 0.35;   // coverage
uniform float storm = 0.0;     // darkens
uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 day_top = vec3(0.20, 0.38, 0.66);
	vec3 day_hor = vec3(0.66, 0.76, 0.86);
	vec3 night_top = vec3(0.004, 0.008, 0.02);
	vec3 night_hor = vec3(0.02, 0.035, 0.06);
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
	// clouds
	if (up > 0.0) {
		vec2 cuv = d.xz / (up + 0.12) * 0.35 + TIME * vec2(0.0015, 0.0008);
		float c = texture(cloud_tex, cuv).r * 0.65 + texture(cloud_tex, cuv * 2.7 + 0.3).r * 0.35;
		float cov = smoothstep(1.0 - clouds - 0.15, 1.0 - clouds + 0.25, c);
		vec3 ccol = mix(vec3(0.05, 0.06, 0.08), vec3(0.95, 0.96, 1.0), daylight);
		ccol = mix(ccol, vec3(1.0, 0.62, 0.42), sunset * 0.6);
		ccol *= 1.0 - storm * 0.6;
		ccol += vec3(1.0, 0.8, 0.6) * pow(sd, 8.0) * 0.6 * daylight * (1.0 - cov * 0.5);
		col = mix(col, ccol * (0.75 + 0.25 * c), cov * smoothstep(0.0, 0.15, up) * 0.95);
	}
	col = mix(col, mix(vec3(0.25, 0.27, 0.3), vec3(0.01), night) * (0.8 + 0.2 * daylight), storm * 0.65);
	COLOR = col;
}
