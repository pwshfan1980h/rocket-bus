shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
void fragment(){
	float fade = sin(UV.x*3.14159)*sin(UV.y*3.14159);
	vec2 uv = SCREEN_UV + vec2(0.0, sin(UV.x*43.0 + TIME*32.0)*fade*0.006);
	COLOR = vec4(texture(screen,uv).rgb,fade);
}
