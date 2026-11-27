shader_type canvas_item;
uniform float damage = 0.0;
uniform float cold = 0.0;
uniform float wet = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv * vec2(1.4, 1.0));
	float v = smoothstep(0.35, 0.85, r);
	vec4 c = vec4(0.0);
	c += vec4(0.55, 0.0, 0.0, 1.0) * v * damage;
	float frost = smoothstep(0.25, 0.8, r + sin(uv.x * 40.0) * 0.01 + cos(uv.y * 37.0) * 0.01);
	c += vec4(0.75, 0.88, 1.0, 1.0) * frost * cold * 0.65;
	c += vec4(0.2, 0.3, 0.45, 1.0) * v * wet * 0.4;
	c.a = clamp(c.a, 0.0, 0.85);
	COLOR = c;
}
