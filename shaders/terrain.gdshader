shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Photo-textured terrain: 8 CC0 layers (Poly Haven) blended by height, slope,
// forest density, paths, shoreline and snow line.
// layers: 0 meadow, 1 forest floor, 2 dirt, 3 cliff rock, 4 scree, 5 snow, 6 sand, 7 gravel

global uniform float g_snow_line;
global uniform float g_wet;
global uniform float g_snow_cover;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear; // r = forest density, g = path/scar, b = grass
global uniform float g_rays;
uniform float lake_y = 30.0;
uniform vec2 lake_pos = vec2(-420.0, 170.0);
uniform float lake_r = 105.0;
uniform vec2 terrain_origin = vec2(-1024.0);
uniform float terrain_size = 2048.0;

varying vec3 wpos;
varying vec3 wnorm;

const float TILE[8] = float[](5.0, 4.0, 4.5, 9.0, 7.0, 7.0, 6.0, 4.0);
const float ROUGH[8] = float[](0.92, 0.95, 0.9, 0.82, 0.85, 0.55, 0.88, 0.86);

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Gradients are computed once outside the layer loop: sampling with implicit
// derivatives inside non-uniform branches gives broken mip selection (black seams).
// two-scale sampling to hide tiling; far scale fades in with distance
vec4 sample_layer(int l, vec2 xz, float far_t, vec2 gx, vec2 gy, out vec3 nrm) {
	float s = 1.0 / TILE[l];
	vec2 uv = xz * s;
	vec4 a = textureGrad(albedo_arr, vec3(uv, float(l)), gx * s, gy * s);
	vec3 n = textureGrad(normal_arr, vec3(uv, float(l)), gx * s, gy * s).rgb;
	if (far_t > 0.01) {
		vec2 uv2 = uv * 0.23 + vec2(0.37, 0.71);
		a = mix(a, textureGrad(albedo_arr, vec3(uv2, float(l)), gx * s * 0.23, gy * s * 0.23), far_t * 0.65);
		n = mix(n, textureGrad(normal_arr, vec3(uv2, float(l)), gx * s * 0.23, gy * s * 0.23).rgb, far_t * 0.5);
	}
	nrm = n * 2.0 - 1.0;
	return a;
}

// triplanar for cliffs (layer 3)
vec4 sample_tri(int l, vec3 p, vec3 N, vec3 dpx, vec3 dpy, out vec3 nrm) {
	vec3 bw = pow(abs(N), vec3(6.0));
	bw /= (bw.x + bw.y + bw.z);
	float s = 1.0 / TILE[l];
	vec4 ax = textureGrad(albedo_arr, vec3(p.zy * s, float(l)), dpx.zy * s, dpy.zy * s);
	vec4 ay = textureGrad(albedo_arr, vec3(p.xz * s, float(l)), dpx.xz * s, dpy.xz * s);
	vec4 az = textureGrad(albedo_arr, vec3(p.xy * s, float(l)), dpx.xy * s, dpy.xy * s);
	vec3 nx = textureGrad(normal_arr, vec3(p.zy * s, float(l)), dpx.zy * s, dpy.zy * s).rgb * 2.0 - 1.0;
	vec3 ny = textureGrad(normal_arr, vec3(p.xz * s, float(l)), dpx.xz * s, dpy.xz * s).rgb * 2.0 - 1.0;
	vec3 nz = textureGrad(normal_arr, vec3(p.xy * s, float(l)), dpx.xy * s, dpy.xy * s).rgb * 2.0 - 1.0;
	// convert each projection's tangent normal into world space (whiteout-ish)
	vec3 wx = vec3(nx.z * sign(N.x), -nx.y, nx.x);
	vec3 wy = vec3(ny.x, ny.z * sign(N.y), -ny.y);
	vec3 wz = vec3(nz.x, -nz.y, nz.z * sign(N.z));
	nrm = normalize(wx * bw.x + wy * bw.y + wz * bw.z);
	return ax * bw.x + ay * bw.y + az * bw.z;
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float far_t = smoothstep(25.0, 140.0, dist);
	float n1 = texture(noise_tex, wpos.xz * 0.0045).r;
	float n2 = texture(noise_tex, wpos.xz * 0.031).r;
	float n3 = texture(noise_tex, wpos.xz * 0.21).r;
	vec2 muv = (wpos.xz - terrain_origin) / terrain_size;
	vec4 mask = texture(mask_tex, muv);
	float slope = 1.0 - wnorm.y;

	float w[8];
	float forest = smoothstep(0.25, 0.7, mask.r + (n2 - 0.5) * 0.35);
	w[0] = 1.0 - forest;
	w[1] = forest;
	w[2] = clamp(mask.g * 1.2 + smoothstep(0.62, 0.78, n2) * forest * 0.6, 0.0, 1.0);
	float alpine = smoothstep(g_snow_line - 130.0, g_snow_line - 40.0, wpos.y + (n1 - 0.5) * 60.0);
	w[4] = alpine;
	w[7] = smoothstep(g_snow_line - 170.0, g_snow_line - 120.0, wpos.y + (n2 - 0.5) * 40.0) * (1.0 - alpine) * 0.6;
	float rock = smoothstep(0.24, 0.40, slope + (n3 - 0.5) * 0.22);
	w[3] = rock;
	float sand = 1.0 - smoothstep(1.4, 3.8, wpos.y + (n2 - 0.5) * 2.4);
	w[6] = sand * (1.0 - rock * 0.6);
	float pebble = sand * smoothstep(0.55, 0.7, n3) * 0.8;
	w[7] = max(w[7], pebble);
	float snow_h = g_snow_line + (n1 - 0.5) * 70.0 + (n3 - 0.5) * 18.0;
	float snow = smoothstep(snow_h - 8.0, snow_h + 14.0, wpos.y);
	float snow_slope = 1.0 - smoothstep(0.42, 0.62, slope - smoothstep(g_snow_line + 120.0, g_snow_line + 260.0, wpos.y) * 0.25);
	snow = max(snow * snow_slope, g_snow_cover * (1.0 - rock) * (1.0 - sand));
	w[5] = snow;
	// layering: later layers cover earlier ones
	float keep = 1.0;
	float fw[8];
	fw[5] = w[5]; keep = 1.0 - fw[5];
	fw[3] = w[3] * keep; keep -= fw[3];
	fw[6] = w[6] * keep; keep -= fw[6];
	fw[4] = w[4] * keep; keep -= fw[4];
	fw[7] = w[7] * keep; keep -= fw[7];
	fw[2] = w[2] * keep; keep -= fw[2];
	fw[0] = w[0] * keep;
	fw[1] = w[1] * keep;

	vec3 col = vec3(0.0);
	vec3 nsum = vec3(0.0);
	float rough = 0.0;
	vec3 dpx = dFdx(wpos);
	vec3 dpy = dFdy(wpos);
	for (int l = 0; l < 8; l++) {
		if (fw[l] < 0.004) continue;
		vec3 nl;
		vec4 a;
		if (l == 3) {
			a = sample_tri(l, wpos, wnorm, dpx, dpy, nl);
			nsum += nl * fw[l];
		} else {
			a = sample_layer(l, wpos.xz, far_t, dpx.xz, dpy.xz, nl);
			// tangent space (x -> +x world, y -> -z world) around the surface normal
			nsum += normalize(vec3(nl.x, 0.0, -nl.y) + wnorm * nl.z) * fw[l];
		}
		col += a.rgb * fw[l];
		rough += ROUGH[l] * fw[l];
	}
	// snow and sand are very bright photos: keep them below clipping
	col *= 1.0 - fw[5] * 0.16 - fw[6] * 0.22;
	// macro variation breaks repetition at distance
	col *= 0.82 + 0.36 * n1 * (0.6 + 0.4 * n2);
	col = mix(col, col * vec3(1.08, 1.0, 0.86), smoothstep(0.55, 0.85, n2) * 0.35 * (fw[0] + fw[1]));
	// alpine rock is greyer and colder
	col = mix(col, vec3(dot(col, vec3(0.33))) * vec3(0.95, 0.98, 1.04), alpine * fw[3] * 0.6);
	// wet sand near the waterline
	col *= mix(1.0, 0.62, (1.0 - smoothstep(-0.2, 0.9, wpos.y)) * fw[6]);
	float wet = g_wet * (1.0 - fw[5]);
	col *= 1.0 - wet * 0.3;
	// underwater: darker, wet, with animated sun caustics in the shallows
	float wl = distance(wpos.xz, lake_pos) < lake_r * 1.5 ? lake_y : 0.0;
	float under = wl - wpos.y;
	float uw = clamp(under * 2.0, 0.0, 1.0);
	col *= mix(1.0, 0.55, uw);
	// snow glitter: tiny sparkles catching the sun
	float glit = step(0.985, texture(noise_tex, wpos.xz * 3.1 + floor(CAMERA_POSITION_WORLD.xz * 0.5) * 0.01).r) * fw[5];
	ALBEDO = col;
	EMISSION = vec3(glit * 1.2) * clamp(g_rays, 0.0, 1.0) * (1.0 - smoothstep(10.0, 40.0, dist));
	if (uw > 0.0) {
		float ca = texture(noise_tex, wpos.xz * 0.35 + TIME * vec2(0.05, 0.03)).r;
		float cb = texture(noise_tex, wpos.xz * 0.29 - TIME * vec2(0.03, 0.045) + 0.5).r;
		float caust = pow(clamp(1.0 - abs(ca - cb) * 3.0, 0.0, 1.0), 5.0);
		EMISSION += col * caust * uw * (1.0 - smoothstep(1.5, 7.0, under)) * clamp(g_rays, 0.0, 1.0) * 1.6;
	}
	ROUGHNESS = clamp(rough - wet * 0.35 - uw * 0.4, 0.05, 1.0);
	SPECULAR = mix(0.35, 0.5, fw[5]);
	vec3 wn = normalize(mix(wnorm, normalize(nsum + wnorm * 0.001), 0.85));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
