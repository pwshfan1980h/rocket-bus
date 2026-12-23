shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform float saturation_cool = 0.44;
uniform float saturation_warm = 0.78;
uniform float vignette_strength = 0.24;
uniform float right_scrim = 0.0;
uniform float bottom_scrim = 0.16;

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float warmth = clamp((col.r - col.b) * 1.4, 0.0, 1.0);
	// Low-saturation moonlit twilight grade while letting headlights, fire, and cabin glow stay warm.
	col = mix(vec3(luma), col, mix(saturation_cool, saturation_warm, warmth));
	col *= vec3(0.80, 0.82, 0.90);
	vec2 d = SCREEN_UV - vec2(0.48, 0.52);
	float vig = smoothstep(0.30, 0.98, length(d));
	float scrim_r = smoothstep(0.50, 0.92, SCREEN_UV.x) * (1.0 - smoothstep(0.68, 0.96, SCREEN_UV.y)) * right_scrim;
	float scrim_b = smoothstep(0.80, 1.0, SCREEN_UV.y) * bottom_scrim;
	col *= (1.0 - vig * vignette_strength - scrim_r - scrim_b);
	COLOR = vec4(col, 1.0);
}
