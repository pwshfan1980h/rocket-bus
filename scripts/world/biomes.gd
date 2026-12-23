class_name Biomes
## Look, sound and life of each world. Levels pick one by name.
##
## layers: far -> near backdrop silhouettes. kind = mesas | dunes | peaks | hills |
##         forest | canopy | volcanoes | city. parallax 0..1, h = max height px.
## life:   birds, perched, lizards, bugs, flies, tumbleweeds, leaves, dust,
##         snow, embers, ash, fireflies, butterflies

const ALL := {
	"city": {
		"title": "BAY CITY",
		# Late evening downtown: deep night above, the city's own glow along the horizon.
		"sky": ["#06041a", "#0c0828", "#160c38", "#24104a", "#3a1658", "#5a1e62", "#7e2c66"],
		"sun": {"r": 12, "top": "#f4f0ff", "bottom": "#d0c8f0", "stripes": false, "x": 110, "moon": true},
		"stars": 0.35, "aurora": false,
		"modulate": Color(0.52, 0.48, 0.74),
		"layers": [  # skyline rows, far to near; dy = base offset from the horizon
			{"kind": "city", "parallax": 0.02, "color": "#2a1446", "h": 128, "dy": -8, "detail": 0,
				"windows": 0.10, "wmin": 8, "wmax": 20, "haze": "#5a1e62"},
			{"kind": "city", "parallax": 0.06, "color": "#1e0e36", "h": 108, "dy": -4, "detail": 1,
				"windows": 0.16, "wmin": 10, "wmax": 26, "haze": "#4a1a5a"},
			{"kind": "city", "parallax": 0.13, "color": "#140828", "h": 88, "dy": 0, "detail": 2,
				"windows": 0.24, "wmin": 14, "wmax": 34, "haze": "#361250"},
			{"kind": "city", "parallax": 0.24, "color": "#0c0518", "h": 54, "dy": 6, "detail": 3,
				"windows": 0.3, "wmin": 22, "wmax": 44},
		],
		"ground": {"soil": 7, "rock": "#4a3a4a", "accent": "#8a4a3a", "line": "#ffd03c", "body": ["#3e2238", "#46283e", "#3a1e34"],
			"surface": {"style": 0, "top": "#8a82a0", "road": "#3a3448", "road_d": "#2a2436", "fleck": "#5a5470",
				"bed": "#968496", "bed_d": "#6a5a6e", "road_depth": 7, "bed_depth": 4, "curb": true}},
		"decor": ["streetlight", "hydrant", "bin", "streetlight", "newsbox", "planter"], "fg": "lamppost",
		"wall": true,  # a tagged concrete sound wall behind the road
		"life": ["birds", "perched", "dust"],
		"music": "music_city_dawn", "ambience": "amb_city_loop", "friction": 1.0,
		"chatter": ["NICE VIEW!", "IS THIS MY STOP?", "SMELLS LIKE TACOS"],
	},
	"desert": {
		"title": "DESERT",
		"sky": ["#2a1a52", "#5a2a74", "#9a3a78", "#d8586a", "#f4845a", "#ffae5c", "#ffd88a"],
		"sun": {"r": 34, "top": "#fff0a0", "bottom": "#ff7a50", "stripes": true, "x": 330},
		"stars": 0.3, "aurora": false,
		"modulate": Color(0.92, 0.78, 0.74),
		"layers": [
			{"kind": "mesas", "parallax": 0.04, "color": "#a2486a", "h": 60},
			{"kind": "dunes", "parallax": 0.12, "color": "#c05a5a", "h": 30},
			{"kind": "mesas", "parallax": 0.25, "color": "#7a2e4a", "h": 46, "stripes": "#6a2640"},
		],
		"ground": {"soil": 1, "rock": "#8a5a4a", "accent": "#efe2c4", "line": "#ffe070", "body": ["#c8704a", "#b05a3e", "#d88a58", "#9a4a36"],
			"surface": {"style": 0, "top": "#a8908a", "road": "#5a4650", "road_d": "#423440", "fleck": "#7a6670",
				"bed": "#e0a060", "bed_d": "#c08048", "road_depth": 6, "bed_depth": 4}},
		"decor": ["cactus", "cactus", "rock", "skull", "post", "agave"], "fg": "cactus",
		"life": ["birds", "perched", "lizards", "tumbleweeds", "dust", "bugs", "vultures", "snakes"],
		"music": "music_desert", "ambience": "amb_desert_loop", "friction": 1.0,
		"chatter": ["IT'S SO HOT!", "ARE WE THERE YET?", "I SEE A CACTUS", "NEED... WATER...",
			"WHO BUILT THIS ROAD?"],
	},
	"jungle": {
		"title": "JUNGLE",
		"sky": ["#123a3a", "#1a5048", "#2a6a50", "#4a8a5a", "#7aa866", "#b0c47a", "#d8dc98"],
		"sun": {"r": 22, "top": "#fffce0", "bottom": "#f0f0a0", "stripes": false, "x": 120},
		"stars": 0.0, "aurora": false,
		"modulate": Color(0.72, 0.86, 0.72),
		"layers": [
			{"kind": "hills", "parallax": 0.04, "color": "#3a7a5a", "h": 50},
			{"kind": "canopy", "parallax": 0.12, "color": "#2a6246", "h": 64},
			{"kind": "canopy", "parallax": 0.28, "color": "#1a4834", "h": 80},
		],
		"ground": {"soil": 2, "rock": "#6a6058", "accent": "#86603c", "line": "", "body": ["#5a3a26", "#6a4630", "#4a2e20", "#3e2a1c"],
			"surface": {"style": 1, "top": "#a08458", "road": "#7a5e3c", "road_d": "#5e4630", "fleck": "#9a8060",
				"bed": "#4e3624", "bed_d": "#3a281a", "road_depth": 6, "bed_depth": 3}},
		"decor": ["fern", "fern", "bigtree", "rock", "post", "mushroom"], "fg": "jungle",
		"life": ["birds", "perched", "flies", "butterflies", "leaves", "dust", "lizards", "fireflies", "monkeys"],
		"music": "music_jungle", "ambience": "amb_jungle_loop", "friction": 0.95,
		"chatter": ["SO HUMID!", "SOMETHING BIT ME!", "WAS THAT A MONKEY?", "BUGS! BUGS!",
			"I LOVE NATURE"],
	},
	"mountain": {
		"title": "MOUNTAINS",
		"sky": ["#1a1e4a", "#28306a", "#3a4a8a", "#5a6aa8", "#8a90c0", "#c0aac8", "#f0c4b0"],
		"sun": {"r": 14, "top": "#ffffff", "bottom": "#d8e0ff", "stripes": false, "x": 90},
		"stars": 0.7, "aurora": false,
		"modulate": Color(0.66, 0.68, 0.86),
		"layers": [
			{"kind": "peaks", "parallax": 0.03, "color": "#4a5288", "h": 110, "cap": "#d8dcf0"},
			{"kind": "peaks", "parallax": 0.1, "color": "#363c6a", "h": 80, "cap": "#b8bce0"},
			{"kind": "forest", "parallax": 0.26, "color": "#1c2440", "h": 40},
		],
		"ground": {"soil": 0, "rock": "#7a7686", "accent": "#c8c4d4", "line": "#e8e8f0", "body": ["#5a5460", "#4a4652", "#666070", "#3e3a46"],
			"surface": {"style": 0, "top": "#8a8698", "road": "#3e3a44", "road_d": "#2e2a34", "fleck": "#5e5a68",
				"bed": "#7a7684", "bed_d": "#5a5662", "road_depth": 6, "bed_depth": 4}},
		"decor": ["pine", "pine", "rock", "guardrail", "post", "boulder"], "fg": "pine",
		"life": ["birds", "perched", "leaves", "dust", "goats"],
		"music": "music_mountain", "ambience": "amb_mountain_loop", "friction": 1.0,
		"chatter": ["MY EARS POPPED", "LOOK AT THAT VIEW!", "DON'T LOOK DOWN", "IS THAT A GOAT?"],
	},
	"snow": {
		"title": "SNOW",
		"sky": ["#060a22", "#0c1434", "#142048", "#1c2c5c", "#263c70", "#34507e", "#4a6488"],
		"sun": {"r": 16, "top": "#f4f6ff", "bottom": "#c8d0f0", "stripes": false, "x": 380, "moon": true},
		"stars": 1.0, "aurora": true,
		"modulate": Color(0.46, 0.5, 0.72),
		"layers": [
			{"kind": "peaks", "parallax": 0.03, "color": "#3a4a78", "h": 100, "cap": "#e8f0ff"},
			{"kind": "peaks", "parallax": 0.1, "color": "#2c3a64", "h": 70, "cap": "#c8d8f8"},
			{"kind": "forest", "parallax": 0.24, "color": "#16203c", "h": 42, "cap": "#8898c8"},
		],
		"ground": {"soil": 3, "rock": "#7a88a8", "accent": "#78b4f0", "line": "", "body": ["#c8d4ec", "#aab8d8", "#dce6f8", "#98a8cc"],
			"surface": {"style": 2, "top": "#ffffff", "road": "#dfe6f6", "road_d": "#8494c0", "fleck": "#ffffff",
				"bed": "#7e92c4", "bed_d": "#6a7cb0", "road_depth": 6, "bed_depth": 3}},
		"decor": ["snowpine", "snowpine", "snowman", "rock", "post", "icespike"], "fg": "snowpine",
		"life": ["birds", "perched", "snow", "dust", "penguins"],
		"music": "music_snow", "ambience": "amb_snow_loop", "friction": 0.75,
		"chatter": ["BRRR!", "I CAN'T FEEL MY TOES", "IS THE HEATER ON?", "SNOWBALL FIGHT!"],
	},
	"volcano": {
		"title": "VOLCANO",
		"sky": ["#1a0608", "#2e0a0c", "#4a1010", "#6a1a12", "#8a2a14", "#b04418", "#d86a20"],
		"sun": {"r": 0},
		"stars": 0.0, "aurora": false,
		"modulate": Color(0.7, 0.5, 0.48),
		"layers": [
			{"kind": "volcanoes", "parallax": 0.04, "color": "#3a1414", "h": 120},
			{"kind": "peaks", "parallax": 0.12, "color": "#2a0e10", "h": 60},
			{"kind": "mesas", "parallax": 0.26, "color": "#1c0a0c", "h": 40},
		],
		"ground": {"soil": 4, "rock": "#4a3a3e", "accent": "#ff7a1e", "line": "#ff8a2a", "body": ["#3a2a2e", "#2a1e22", "#4a2a26", "#221a1e"],
			"surface": {"style": 4, "top": "#6a5254", "road": "#2a2226", "road_d": "#18121a", "fleck": "#4a3a3c",
				"bed": "#3a2424", "bed_d": "#2a1818", "glow": "#ff6a2a", "road_depth": 6, "bed_depth": 4}},
		"decor": ["rock", "vent", "deadtree", "skull", "post"], "fg": "spire",
		"life": ["birds", "perched", "lizards", "embers", "ash", "bats", "vultures"],
		"music": "music_volcano", "ambience": "amb_volcano_loop", "friction": 1.0,
		"chatter": ["IS THAT LAVA?!", "IT'S GETTING HOT IN HERE", "I SMELL SMOKE", "WHY IS THE SKY RED?",
			"THIS IS FINE"],
	},
	"moon": {
		"title": "MOON",
		"sky": ["#02020a", "#04040e", "#060614", "#08081a", "#0a0a20", "#0c0c26", "#10102c"],
		"sun": {"r": 0}, "earth": true,
		"stars": 1.6, "aurora": false,
		"modulate": Color(0.82, 0.84, 0.95),
		"layers": [
			{"kind": "craters", "parallax": 0.04, "color": "#3a3a48", "h": 70},
			{"kind": "craters", "parallax": 0.12, "color": "#4c4c64", "h": 48},
			{"kind": "craters", "parallax": 0.26, "color": "#38384c", "h": 30},
		],
		"ground": {"soil": 5, "rock": "#a0a0aa", "accent": "#ffffff", "line": "", "body": ["#8a8a94", "#7a7a86", "#9a9aa4", "#6a6a76"],
			"surface": {"style": 3, "top": "#d0d0dc", "road": "#9c9ca8", "road_d": "#7a7a88", "fleck": "#bcbcc8",
				"bed": "#7e7e8a", "bed_d": "#6a6a76", "road_depth": 5, "bed_depth": 3}},
		"decor": ["moonrock", "moonrock", "flag", "lander", "dish", "solar"], "fg": "boulder",
		"life": ["dust"], "gravity": 0.4,
		"music": "music_moon", "ambience": "amb_moon_loop", "friction": 0.85,
		"chatter": ["ONE SMALL STEP...", "I'M FLOATING!", "IS THAT EARTH?", "WHY IS THE BUS FLOATY?",
			"I CAN'T BREATHE! ...OH WAIT."],
	},
	# An alien border dimension (a nod to Half-Life's): floating islands in a green void.
	"border": {
		"title": "BORDERWORLD",
		"sky": ["#040c0a", "#071811", "#0b2418", "#10321f", "#164028", "#1d5032", "#26603c"],
		"sun": {"r": 0}, "nebula": true,
		"stars": 0.9, "aurora": false,
		"modulate": Color(0.72, 0.9, 0.84),
		"layers": [
			{"kind": "islands", "parallax": 0.03, "color": "#1a3a2e", "h": 60, "float": true},
			{"kind": "islands", "parallax": 0.1, "color": "#132c24", "h": 50, "float": true},
			{"kind": "islands", "parallax": 0.22, "color": "#0c1e18", "h": 40, "float": true},
		],
		"ground": {"soil": 6, "rock": "#4a3e5e", "accent": "#7affd0", "line": "", "body": ["#3a3048", "#2e2640", "#46385a", "#261e34"],
			"surface": {"style": 5, "top": "#7ac8a0", "road": "#2c2a3c", "road_d": "#22202e", "fleck": "#4a5a6a",
				"bed": "#3a3048", "bed_d": "#2a2238", "glow": "#7affc8", "road_depth": 6, "bed_depth": 3}},
		"floating": true,
		"decor": ["alienplant", "alienplant", "crystal", "stalk"], "fg": "tendril",
		"life": ["spores", "jellies"], "gravity": 0.75,
		"music": "music_border", "ambience": "amb_border_loop", "friction": 0.9,
		"chatter": ["WHERE ARE WE?!", "THE ROCKS ARE FLOATING!", "I DON'T LIKE THIS DIMENSION",
			"IS THAT A JELLYFISH?", "TAKE ME HOME!", "WHO BROUGHT US HERE?"],
	},
}


## Skies a level can override its world's default with: "biome@time", e.g. "desert@noon".
const TIMES := {
	"dawn": {"sky": ["#2a2a5a", "#4a3a7a", "#7a4a8a", "#c06a8a", "#f09a8a", "#ffc8a0", "#ffe8c0"],
		"mix": 0.55, "tint": Color(0.86, 0.8, 0.86), "stars": 0.4, "hills": [Color("#4a2a4a"), 0.15],
		"sun": {"r": 26, "top": "#fff4c0", "bottom": "#ff9a70", "stripes": true, "x": 90}},
	"noon": {"sky": ["#2a5ab8", "#3a6ac8", "#4a7ad0", "#5a8ad8", "#7aa2e0", "#9ab8e8", "#c0d8f4"],
		"mix": 0.7, "tint": Color(1.0, 1.0, 1.0), "stars": 0.0, "hills": [Color("#6a8ad0"), 0.12],
		"sun": {"r": 14, "top": "#ffffff", "bottom": "#fff8d0", "stripes": false, "x": 250}},
	"night": {"sky": ["#04040e", "#080a1a", "#0c1026", "#101632", "#141c3c", "#1a2446", "#202c50"],
		"mix": 0.8, "tint": Color(0.36, 0.4, 0.62), "stars": 1.3, "hills": [Color("#0a0e20"), 0.6],
		"sun": {"r": 13, "top": "#f4f6ff", "bottom": "#c8d0f0", "stripes": false, "x": 380, "moon": true}},
	"midnight": {"sky": ["#05060f", "#0a0c1a", "#101324", "#161a30", "#1c213a", "#222842", "#29304c"],
		"mix": 0.88, "tint": Color(0.46, 0.49, 0.64), "stars": 1.15, "hills": [Color("#121524"), 0.72],
		"sun": {"r": 14, "top": "#e6eaf4", "bottom": "#b4bed0", "stripes": false, "x": 380, "moon": true},
		"grade": true},
}

static var _variants := {}


static func get_biome(name: String) -> Dictionary:
	if not "@" in name:
		return ALL.get(name, ALL.desert)
	if not _variants.has(name):
		_variants[name] = _at_time(ALL.get(name.get_slice("@", 0), ALL.desert), name.get_slice("@", 1))
	return _variants[name]


## Base biome name without a time-of-day suffix.
static func base_name(name: String) -> String:
	return name.get_slice("@", 0)


static func _at_time(base: Dictionary, time: String) -> Dictionary:
	if not TIMES.has(time):
		return base
	var t: Dictionary = TIMES[time]
	var b := base.duplicate(true)
	var sky: Array = []
	for i in b.sky.size():
		sky.append(Color(b.sky[i]).lerp(Color(t.sky[i % t.sky.size()]), t.mix).to_html(false))
	b.sky = sky
	b.modulate = (b.modulate as Color).lerp(t.tint, 0.7)
	b.stars = t.stars
	b.sun = t.sun.duplicate()
	b.grade = t.get("grade", false)
	for layer in b.layers:  # backdrop silhouettes take the light too (they sit outside the world tint)
		layer.color = Color(layer.color).lerp(t.hills[0], t.hills[1]).to_html(false)
		if layer.has("cap"):
			layer.cap = Color(layer.cap).lerp(t.hills[0], t.hills[1] * 0.7).to_html(false)
	if time == "midnight":
		var g: Dictionary = b.ground
		for i in g.body.size():
			g.body[i] = Color(g.body[i]).lerp(Color("#1e2030"), 0.45).to_html(false)
		g.rock = Color(g.rock).lerp(Color("#2a2d40"), 0.45).to_html(false)
		var s: Dictionary = g.surface
		s.top = Color(s.top).lerp(Color("#5a6278"), 0.45).to_html(false)
		s.road = Color(s.road).lerp(Color("#262938"), 0.45).to_html(false)
		s.road_d = Color(s.road_d).lerp(Color("#191b28"), 0.45).to_html(false)
		s.bed = Color(s.bed).lerp(Color("#363548"), 0.45).to_html(false)
		s.bed_d = Color(s.bed_d).lerp(Color("#242434"), 0.45).to_html(false)
	if time not in ["night", "midnight"]:
		b.aurora = false
	return b


static func color(c) -> Color:
	return c if c is Color else Color(c)
