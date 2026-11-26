shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float color_levels : hint_range(8.0, 64.0) = 26.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.028;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.54;
uniform float scanline_strength : hint_range(0.0, 0.35) = 0.07;
uniform float panic_glitch : hint_range(0.0, 1.0) = 0.0;
uniform float red_hurt : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_scale : hint_range(1.0, 4.0) = 2.0;

const mat4 BAYER4 = mat4(
	vec4( 0.0,  8.0,  2.0, 10.0) / 16.0,
	vec4(12.0,  4.0, 14.0,  6.0) / 16.0,
	vec4( 3.0, 11.0,  1.0,  9.0) / 16.0,
	vec4(15.0,  7.0, 13.0,  5.0) / 16.0
);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 tex_size = vec2(textureSize(screen_texture, 0));
	vec2 low_res = max(vec2(320.0, 180.0), tex_size / pixel_scale);
	vec2 uv = floor(SCREEN_UV * low_res) / low_res;

	if (panic_glitch > 0.005) {
		float line_rnd = hash12(vec2(floor(SCREEN_UV.y * 90.0), floor(TIME * 24.0)));
		uv.x += (line_rnd - 0.5) * 0.025 * panic_glitch;
	}

	vec3 col;
	if (panic_glitch > 0.02) {
		float ca = 0.004 * panic_glitch;
		col.r = texture(screen_texture, uv + vec2(ca, 0.0)).r;
		col.g = texture(screen_texture, uv).g;
		col.b = texture(screen_texture, uv - vec2(ca, 0.0)).b;
	} else {
		col = texture(screen_texture, uv).rgb;
	}

	// Branchless Bayer 4x4 PS1 dithering
	vec2 pix = floor(SCREEN_UV * low_res);
	ivec2 b = ivec2(mod(pix, 4.0));
	float d = (BAYER4[b.y][b.x] - 0.5) * (dither_strength / color_levels);
	col = floor((col + d) * color_levels + 0.5) / color_levels;

	// Subtle VHS film grain (scaled gently in pitch-black shadows so dark stays truly black!)
	float g = (hash12(pix + vec2(fract(TIME * 17.3) * 100.0, fract(TIME * 11.7) * 100.0)) - 0.5);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float dark_damp = mix(0.32, 1.0, clamp(luma * 4.5, 0.0, 1.0));
	col += g * (grain_strength * dark_damp + panic_glitch * 0.14);

	// Soft scanlines
	float scan = sin(SCREEN_UV.y * low_res.y * 3.14159) * 0.5 + 0.5;
	col *= 1.0 - scanline_strength * (1.0 - scan);

	// Deep horror vignette + Damage tint
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = dot(centered, centered) * 2.15;
	col *= clamp(1.0 - dist * vignette_strength, 0.10, 1.0);
	col = mix(col, vec3(0.55, 0.04, 0.04), clamp(red_hurt * 0.65 + dist * red_hurt * 0.6, 0.0, 0.85));

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
