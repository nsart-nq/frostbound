shader_type canvas_item;
// Unexplored parts of the map stay blank paper, with a soft inked edge.
uniform sampler2D explored : filter_linear;
uniform vec3 paper = vec3(0.86, 0.80, 0.64);
void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float e = texture(explored, UV).r;
	float edge = smoothstep(0.15, 0.55, e);
	float rim = smoothstep(0.1, 0.3, e) * (1.0 - smoothstep(0.3, 0.55, e));
	vec3 col = mix(paper, m.rgb, edge);
	col = mix(col, col * 0.75, rim * 0.6);
	COLOR = vec4(col, 1.0);
}
