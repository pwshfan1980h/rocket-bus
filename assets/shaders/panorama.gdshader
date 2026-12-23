shader_type canvas_item;
render_mode unshaded;

// The horizon travels through a single wide mural over the whole course.
// Keep the sampler several source pixels inside each row, even at extreme zoom.
uniform int region;
uniform int light;
uniform float distance_along;
uniform float lift;
uniform float storm;
uniform float fade = 1.0; // Road Trip: rolls in from the right over the last world's mural
uniform vec4 valley : source_color;

void fragment() {
	vec2 p = floor(UV * vec2(960.0, 540.0)) * 0.5;
	float height = 203.0;
	float y = (p.y - (10.0 + lift)) / height;
	float width = height * 4.0;
	float x = (p.x + distance_along * (width - 480.0)) / width;
	if (region == 5 || region == 7) x = 1.0 - x;
	float v = clamp(y, 0.0, 1.0);
	if (region == 1 && v > 0.84) {
		x += sin(p.y * 2.1 + TIME * 2.0) * 0.0015;
	}
	vec3 col = texture(TEXTURE, vec2(x, (mod(float(region), 4.0) + 0.015 + v * 0.97) * 0.25)).rgb;
	float luma = dot(col, vec3(0.27, 0.61, 0.12));
	if (light == 1) {
		// Warm lower clouds, cooler shadow planes at sunrise.
		col = mix(col, vec3(1.08, 0.64, 0.5) * luma + vec3(0.12, 0.025, 0.1), 0.43);
	} else if (light == 2) {
		float sky = 1.0 - smoothstep(0.23, 0.68, v);
		vec3 daylight = mix(vec3(0.08, 0.31, 0.76), vec3(0.96, 1.0, 1.0), clamp(luma * 1.15, 0.0, 1.0));
		col = mix(col * vec3(1.03, 1.14, 1.12), daylight, sky * 0.88);
	} else if (light == 3) {
		float bulbs = (region == 1 || region == 5) ? smoothstep(0.59, 0.85, luma) : 0.0;
		col = mix(col * vec3(0.26, 0.39, 0.63) + vec3(0.025, 0.012, 0.085), col, bulbs);
	} else if (light == 4) {
		// Moonlit midnight twilight: muted slate-indigo sky and pale lunar silhouette.
		float moon = smoothstep(0.66, 0.90, luma) * (1.0 - smoothstep(0.55, 0.82, v));
		vec3 night_base = mix(vec3(luma), col, 0.45) * vec3(0.24, 0.31, 0.46) + vec3(0.02, 0.022, 0.052);
		vec3 lunar = mix(vec3(0.32, 0.42, 0.50), vec3(0.52, 0.59, 0.64), clamp(luma, 0.0, 1.0));
		col = mix(night_base, lunar, moon * 0.72);
	}
	if (region == 4 && v < 0.48) {
		float aurora = max(0.0, col.g - col.r);
		col += vec3(0.02, 0.22, 0.11) * aurora * sin(x * 39.0 + TIME * 1.6 + v * 6.0);
	}
	if (region == 5 || region == 7) {
		float gleam = region == 5 ? col.r - col.b : col.g - col.r;
		col += max(gleam, 0.0) * (0.1 + 0.11 * sin(TIME * 2.5 + x * 23.0 + v * 15.0));
	}
	col = mix(col, vec3(luma * 0.62, luma * 0.73, luma * 0.86), storm);
	// A little aerial perspective under the driving line keeps the vehicle distinct.
	col = mix(col, valley.rgb, 0.08 + 0.44 * smoothstep(0.48, 1.0, v) + 0.48 * smoothstep(0.95, 1.0, v));
	col *= 1.0 - 0.48 * smoothstep(1.0, 1.38, y);
	COLOR = vec4(col, smoothstep(0.0, 1.0, clamp(fade * 1.7 - (1.0 - UV.x) * 0.7, 0.0, 1.0)));
}
