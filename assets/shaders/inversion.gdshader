shader_type canvas_item;
uniform sampler2D world : hint_screen_texture, filter_nearest, repeat_disable;
void fragment() {
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	COLOR = vec4(texture(world, uv).rgb * vec3(1.13,0.9,1.2), 1.0);
}
