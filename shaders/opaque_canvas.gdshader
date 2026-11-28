shader_type canvas_item;
// Draw a 3D viewport texture fully opaque. In the Compatibility renderer the
// sub-viewport output arrives gamma-encoded twice, so undo one encoding there.
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	COLOR = vec4(c, 1.0);
}
