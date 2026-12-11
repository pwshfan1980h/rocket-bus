shader_type canvas_item;
// The lugs turn with the wheel. The chrome continues to reflect sky above and ground below.
varying vec2 radial;

void vertex() {
	radial = mat2(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy) * VERTEX;
}

void fragment() {
	float r = length(radial);
	if (r > 3.4 && r < 5.0) {
		COLOR.rgb = radial.y < -0.6 ? vec3(0.90, 0.98, 1.0) : vec3(0.32, 0.29, 0.46);
	} else if (r > 6.6 && r < 7.6 && radial.y < -1.0) {
		COLOR.rgb += vec3(0.18, 0.13, 0.21);
	}
}
