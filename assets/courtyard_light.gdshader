shader_type canvas_item;

uniform vec4 illumination : source_color = vec4(1.0);
uniform float daylight = 0.0;
uniform float night = 0.0;
uniform float weather_haze = 0.0;
uniform vec4 protected_header = vec4(0.0);
uniform vec4 protected_dialog = vec4(0.0);

float inside(vec2 uv, vec4 bounds) {
	vec2 edges = step(bounds.xy, uv) * (1.0 - step(bounds.zw, uv));
	return edges.x * edges.y;
}

void fragment() {
	vec3 original = texture(TEXTURE, UV).rgb;
	vec3 color = original;
	float magenta = smoothstep(0.01, 0.55, original.r - original.g) *
		smoothstep(-0.02, 0.15, original.b - original.g);
	vec3 daylight_fill = vec3(original.r * 0.63, original.g * 0.86 + original.r * 0.37, original.b);
	color = mix(color, daylight_fill, magenta * daylight);
	color *= illumination.rgb;
	float lamp = smoothstep(0.46, 0.82, original.g) *
		smoothstep(0.06, 0.26, original.r - original.b) *
		smoothstep(0.25, 0.55, UV.y);
	color = mix(color, original * vec3(1.0, 0.86, 0.62), lamp * night * 0.74);
	color = mix(color, vec3(0.06, 0.09, 0.20), weather_haze);
	float hold = max(1.0 - step(0.048, UV.y), max(inside(UV, protected_header), inside(UV, protected_dialog)));
	COLOR = vec4(mix(color, original, hold), 1.0);
}


