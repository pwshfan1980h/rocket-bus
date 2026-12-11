shader_type canvas_item;

uniform vec4 enamel : source_color;
uniform bool side_panels = false;
varying vec2 axis;
varying float along;

void vertex() {
	axis = normalize(MODEL_MATRIX[0].xy);
	along = MODEL_MATRIX[3].x;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a > 0.0 && base.r > 0.52 && base.g > 0.34 && base.b < base.g * 0.57 && base.r > base.g) {
		vec3 coat = mix(enamel.rgb * (base.g * 1.22), vec3(1.0), smoothstep(0.81, 1.0, base.g) * 0.69);
		if (side_panels) {
			vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
			float face = clamp(dot(axis, vec2(0.78, -0.62)), 0.0, 1.0);
			float sheen = mod(p.x + floor(p.y * 0.56) + along * 0.055 + axis.y * 36.0, 125.0);
			coat *= 0.84 + 0.21 * face;
			if (p.y < 23.0 || p.y == 40.0) coat = mix(coat, vec3(1.0, 0.96, 0.81), 0.29);
			if (p.y > 42.0) coat *= 0.79;
			if (sheen < 7.0 || (sheen > 10.0 && sheen < 12.0)) coat += 0.15 * face;
		}
		COLOR.rgb = coat;
	}
}

// Point lights from street lamps, lava, brakes and the jet catch the enamel.
void light() {
	float glint = pow(max(0.0, dot(normalize(LIGHT_DIRECTION.xy + vec2(0.0001)), vec2(axis.y, -axis.x))), 8.0);
	vec3 highlight = vec3(0.30 * glint * step(0.38, COLOR.r + COLOR.g));
	LIGHT = vec4(LIGHT_COLOR.rgb * (COLOR.rgb * 0.76 + highlight) * LIGHT_ENERGY, LIGHT_COLOR.a);
}
