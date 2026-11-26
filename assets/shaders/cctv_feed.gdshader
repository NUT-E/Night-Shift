shader_type canvas_item;

uniform float static_amount : hint_range(0.0, 1.0) = 0.14;
uniform float glitch_burst : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	if (glitch_burst > 0.02) {
		float line = hash12(vec2(floor(uv.y * 40.0), floor(TIME * 30.0)));
		uv.x += (line - 0.5) * 0.16 * glitch_burst;
	}
	vec4 src = texture(TEXTURE, uv);
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	// Boost low-light night vision contrast slightly
	lum = clamp(pow(lum, 0.85) * 1.18, 0.0, 1.0);
	vec3 col = vec3(lum * 0.84, lum * 0.96, lum * 0.86);

	// Scanlines & static noise
	float scan = sin(uv.y * 240.0) * 0.5 + 0.5;
	col *= 0.84 + 0.16 * scan;

	float n = hash12(floor(uv * vec2(260.0, 180.0)) + vec2(fract(TIME * 23.0) * 100.0, fract(TIME * 19.0) * 100.0));
	col = mix(col, vec3(n), clamp(static_amount + glitch_burst * 0.65, 0.0, 0.95));

	// CRT vignette
	vec2 c = uv - vec2(0.5);
	col *= clamp(1.0 - dot(c, c) * 1.6, 0.25, 1.0);
	COLOR = vec4(col, 1.0);
}
