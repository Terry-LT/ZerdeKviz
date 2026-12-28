shader_type canvas_item;

void fragment() {
	vec4 title = texture(TEXTURE, UV);
	float pulse = 0.5 + 0.5 * sin(TIME * 5.3);
	float warm = smoothstep(0.18, 0.46, title.r - title.b);
	title.rgb = mix(title.rgb, vec3(1.0, 0.96, 0.78), pulse * warm * 0.38);
	COLOR = title;
}
