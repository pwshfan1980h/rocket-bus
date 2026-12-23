shader_type canvas_item;
render_mode unshaded;
// One parallax ridge between the painted panorama and the road. The silhouette
// comes from a strip of heights baked by backdrop.gd; the face is drawn here so it
// carries the same half-unit pixel grid and level of detail as the mural.
//
// kind: 0 mesas, 1 dunes, 2 peaks, 3 forest, 4 canopy, 5 craters
// Cells repeat every 960 units, so the ridge loops without popping.

const float LOOP = 960.0;
uniform sampler2D heights : filter_nearest, repeat_enable;  // height * 64 in R+G, one texel per 2 units
uniform int kind = 0;
uniform vec4 col : source_color;
uniform vec4 haze : source_color;
uniform vec4 cap : source_color = vec4(0.0);
uniform float peak = 40.0;    // tallest point of the ridge
uniform float base_y = 200.0; // screen y of its foot
uniform float scroll = 0.0;
uniform float fade = 1.0;      // Road Trip: rolls in from the right over the last world's hills
uniform float covered_y = 999.0; // the nearer ridge hides everything below this
uniform float sun = 1.0;      // which side the light comes from: -1 left, 1 right

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float hash2(vec2 p) {
	return hash(p.x * 12.9898 + p.y * 78.233);
}

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

float texel(float i) {
	vec2 t = texelFetch(heights, ivec2(int(mod(i, LOOP * 0.5)), 0), 0).rg;
	return (floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5)) / 64.0;
}

float height_at(float x) {
	float f = x * 0.5;
	float i = floor(f);
	return mix(texel(i), texel(i + 1.0), f - i);
}

// 1D value noise along the screen's vertical, for ragged ridge lines.
float wobble(float v) {
	float i = floor(v);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, v - i));
}

void fragment() {
	vec2 p = floor(UV * vec2(960.0, 540.0)) * 0.5;
	float x = mod(p.x + scroll, LOOP);
	float h = height_at(x);
	float depth = p.y - (base_y - h);
	if (depth < 0.0 || p.y > covered_y) discard;
	float up = base_y - p.y;                    // above the foot (negative on the plain)
	float dither = bayer4(vec2(floor(x * 2.0), p.y * 2.0));
	vec3 c = col.rgb;
	float lit = 0.0;                            // -1 shade .. 1 light, quantised below

	if (kind == 0) {
		// Mesas: strata, fluted cliffs and a talus skirt.
		float band = floor((up + sin(x * 0.03) * 2.0) / 3.5);
		lit = (hash(band + 3.0) - 0.5) * 0.9;
		float flute = hash(floor(x / 3.0));
		if (up > 3.0) lit += flute > 0.72 ? -0.55 : (flute < 0.16 ? 0.4 : 0.0);
		if (up > 0.0) lit += clamp((height_at(x - 3.0) - height_at(x + 3.0)) * 0.12 * sun, -0.7, 0.7);
		if (up > 0.0 && up < 7.0 && hash2(floor(vec2(x, p.y) / 2.0)) > 0.78) lit += 0.6;
	} else if (kind == 1) {
		// Dunes: a lit windward face, a shaded slip face and wind ripples.
		lit = clamp((height_at(x - 4.0) - height_at(x + 4.0)) * 0.22 * sun, -0.8, 0.8);
		float ripple = sin(depth * 1.15 + sin(x * 0.0523599) * 2.6 + x * 0.1309);
		if (ripple > 0.72) lit += 0.45;
		else if (ripple < -0.86) lit -= 0.3;
	} else if (kind == 2) {
		// Peaks: the light/shade boundary zigzags down from each summit.
		float j = (wobble(p.y * 0.23) - 0.5) * 11.0 + (wobble(p.y * 0.9 + 9.0) - 0.5) * 3.0;
		float slope = height_at(x + j - 3.0) - height_at(x + j + 3.0);
		lit = clamp(slope * 0.18 * sun, -0.8, 0.8);
		if (hash2(floor(vec2(x + up * 0.5 * sign(slope), p.y) / vec2(5.0, 2.0))) > 0.83) lit -= 0.4;
		if (cap.a > 0.0) {
			float snow = (h - peak * 0.5) * 0.62 + wobble(x * 0.28) * 4.0 - 1.0;
			if (h > peak * 0.5 && depth < snow) c = mix(cap.rgb, col.rgb, lit < -0.1 ? 0.45 : 0.08);
		}
	} else if (kind == 3) {
		// Forest: rows of tiered conifers walking down toward the road.
		lit = -0.35;
		for (int r = 0; r < 5; r++) {
			float fr = float(r);
			float w = 8.0 + 2.0 * floor(fr * 0.5);   // 8, 8, 10, 10, 12: all divide 960
			float foot = base_y - 6.0 + fr * 10.0;
			float sx = x + fr * w * 0.5;
			for (int k = -1; k <= 1; k++) {
				float id = floor(sx / w) + float(k);
				float seed = mod(id, LOOP / w) + fr * 131.0;
				float tall = 13.0 + fr * 2.0 + hash(seed) * 9.0;
				float dx = sx - (id + 0.3 + 0.4 * hash(seed + 7.0)) * w;
				float dy = p.y - (foot - tall);
				if (dy < 0.0 || dy > tall) continue;
				float tier = mod(dy, 4.5) / 4.5;
				float half_w = 0.7 + (dy / tall) * w * 0.46 + (tier - 0.5) * 2.6;
				if (abs(dx) > half_w) continue;
				lit = 0.25 - fr * 0.16 + (dx * sun > half_w * 0.25 ? 0.5 : (dx * sun < -half_w * 0.3 ? -0.35 : 0.0));
				if (tier > 0.8) lit -= 0.35;
				if (cap.a > 0.0 && tier < 0.34 && hash(seed + floor(dy / 4.5)) > 0.25) {
					c = mix(cap.rgb, col.rgb, 0.35 + fr * 0.08);
					lit = 0.1;
				} else {
					c = col.rgb;
				}
			}
		}
	} else if (kind == 4) {
		// Canopy: heaped crowns, each shaded as a ball of leaves.
		vec2 cell = vec2(10.0, 7.0);
		// Ragged leaf edges: nudge each 1.5-unit clump before asking which crown it's in.
		vec2 leaf = floor(vec2(x, p.y) / 1.5);
		vec2 at_leaf = vec2(x, depth) + (vec2(hash2(leaf), hash2(leaf + 3.7)) - 0.5) * 3.4;
		vec2 g = at_leaf / cell;
		float best = -1.0;
		vec2 n = vec2(0.0);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 id = floor(g) + vec2(float(i), float(j));
				vec2 seed = vec2(mod(id.x, LOOP / cell.x), id.y);
				vec2 at = (id + 0.2 + 0.6 * vec2(hash2(seed), hash2(seed + 5.3))) * cell;
				float rad = 4.5 + 4.0 * hash2(seed + 2.7);
				vec2 q = (at_leaf - at) / rad;
				float z = 1.0 - dot(q, q) + id.y * 0.05;
				if (dot(q, q) < 1.0 && z > best) {
					best = z;
					n = q;
				}
			}
		}
		lit = best < -0.5 ? -0.9 : clamp(n.x * 0.55 * sun - n.y * 1.05, -0.8, 0.95);
		lit += (hash2(leaf + 9.0) - 0.5) * 0.9;
		if (hash2(vec2(mod(floor(x / 40.0), 24.0), 3.0)) > 0.6) lit -= 0.25;  // darker stands
	} else {
		// Craters: dust plains pocked with rimmed bowls.
		vec2 cell = vec2(32.0, 13.0);
		vec2 g = vec2(x, depth + 3.0);
		vec2 id = floor(g / cell);
		vec2 seed = vec2(mod(id.x, LOOP / cell.x), id.y);
		vec2 q = g - (id + vec2(0.35 + 0.3 * hash2(seed), 0.5)) * cell;
		float rad = 3.0 + 8.0 * hash2(seed + 4.1);
		float rr = length(q * vec2(1.0, 2.6));
		if (hash2(seed + 8.8) > 0.35) {
			if (rr < rad) lit = q.x * sun > rad * 0.2 || q.y < -rad * 0.12 ? -0.75 : -0.2;
			else if (rr < rad + 1.6) lit = q.x * sun < 0.0 ? 0.8 : 0.35;
		}
		if (hash2(floor(vec2(x, p.y) / 1.5)) > 0.94) lit += 0.45;
	}

	if (up < 0.0 && kind < 3) {
		// The flat in front of the ridge: long drifts that widen toward the viewer.
		float drift = sin(sqrt(-up) * 5.2 + sin(x * 0.0261799) * 1.4 + sin(x * 0.0785398) * 0.5);
		lit = drift > 0.8 ? 0.5 : (drift < -0.72 ? -0.5 : 0.0);
	}
	// Loose stones and scrub on the open plain, larger toward the viewer.
	if (up < -4.0 && kind != 3 && kind != 4) {
		vec2 cell = vec2(20.0, 9.0);
		vec2 id = floor(vec2(x, -up) / cell);
		vec2 seed = vec2(mod(id.x, LOOP / cell.x), id.y + 50.0);
		vec2 q = vec2(x, -up) - (id + vec2(0.2 + 0.6 * hash2(seed), 0.5)) * cell;
		float r = 1.4 + 2.2 * hash2(seed + 3.0) + id.y * 0.2;
		if (hash2(seed + 6.0) > 0.5 && abs(q.x) < r && abs(q.y) < 1.2)
			lit += q.y < -0.2 ? 0.9 : -0.7;
	}

	// Four flat tones with dithered edges, a lit crest, haze at the foot.
	float tone = floor(clamp(lit * 1.5 + 1.5 + (dither - 0.5) * 0.8, 0.0, 3.0) + 0.5);
	c *= tone < 0.5 ? 0.76 : (tone < 1.5 ? 0.92 : (tone < 2.5 ? 1.08 : 1.3));
	if (depth < 1.0) c = mix(c, haze.rgb, 0.42);
	else if (depth < 2.0) c = mix(c, haze.rgb, 0.18);
	float mist = 1.0 - clamp(abs(up) / 13.0, 0.0, 1.0);
	if (kind != 3 && mist * 0.6 > dither) c = mix(c, haze.rgb, 0.13);
	float sink = clamp((-up - 14.0) / 80.0, 0.0, 1.0);
	c *= 1.0 - 0.34 * floor(sink * 5.0 + dither) / 5.0;
	COLOR = vec4(c, smoothstep(0.0, 1.0, clamp(fade * 1.7 - (1.0 - UV.x) * 0.7, 0.0, 1.0)));
}
