shader_type canvas_item;

// The glass sprite already masks every pane including the folding door.
// Sample the visible sky and skyline before the HUD is drawn.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
varying vec2 tilt;
varying float along;

void vertex() {
	tilt = normalize(MODEL_MATRIX[0].xy);
	along = MODEL_MATRIX[3].x;
}

void fragment() {
	float mask = texture(TEXTURE, UV).a;
	if (mask < 0.01) discard;
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	float v = (p.y - 24.0) / 11.0;
	vec2 ray = vec2(0.84 - p.x * 0.008 + 0.05 * tilt.y,
	                0.22 + 0.29 * v + 0.23 * tilt.y + (p.x - 40.0) * tilt.y * 0.004);
	vec3 reflected = texture(scene, clamp(ray, vec2(0.02), vec2(0.97))).rgb;
	float band = mod(p.x + floor(p.y * 0.52) + along * 0.047 + tilt.y * 17.0, 51.0);
	float shine = (band < 3.0 || (band > 5.0 && band < 6.0)) ? 1.0 : 0.0;
	float edge = 1.0 - smoothstep(0.0, 0.32, v);
	vec3 glass = mix(vec3(0.04, 0.26, 0.44), reflected, 0.79);
	glass += vec3(0.31, 0.43, 0.47) * (shine + edge * 0.6);
	COLOR = vec4(glass, 0.19 + 0.24 * edge + 0.19 * shine + 0.12 * step(0.5, mask));
}
