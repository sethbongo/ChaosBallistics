shader_type canvas_item;
// Palette effects for pixel-art fighters. Works per pixel on the sprite sheet,
// so the art stays crisp (no filtering).
//   mode 0 normal | 1 gold skin | 2 shadow skin | 3 neon skin | 4 locked silhouette
//   flash 0..1 blends to white (hit flash / impact frame)
uniform int mode = 0;
uniform float flash = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (mode == 1) {
		c.rgb = mix(vec3(0.28, 0.12, 0.02), vec3(1.0, 0.88, 0.45), l * 1.15);
	} else if (mode == 2) {
		c.rgb = mix(vec3(0.03, 0.01, 0.07), vec3(0.62, 0.42, 0.95), l * 1.1);
	} else if (mode == 3) {
		c.rgb = clamp(vec3(c.r * 0.6 + 0.1, c.g * 1.25 + 0.05, c.b * 1.4 + 0.15) * 1.15, 0.0, 1.0);
	} else if (mode == 4) {
		c.rgb = vec3(0.13, 0.12, 0.2) + vec3(0.06, 0.05, 0.1) * step(0.55, l);
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c;
}
