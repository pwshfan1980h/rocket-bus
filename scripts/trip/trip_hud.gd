class_name TripHud
extends Control
## Road Trip's few extras: a ribbon of the whole journey under the minimap, where you are
## in words, and the name of each world as you cross into it.

const RIBBON := Rect2(156, 36, 200, 4)
const COLORS := {
	"city": "#8a5ad8", "desert": "#f08a4a", "jungle": "#4aa84a", "mountain": "#8a90c8", "snow": "#c8e4ff",
	"moon": "#8c8ca0", "border": "#3cd8a0", "volcano": "#ff4a1e",
}
const NAMES := {
	"city": "BAY CITY", "desert": "THE DESERT", "jungle": "THE JUNGLE", "mountain": "THE MOUNTAINS", "snow": "THE ICE",
	"moon": "THE MOON", "border": "THE BORDERWORLD", "volcano": "THE VOLCANO",
}

var trip: Node
var _bands: Array = []  # [colour, from 0..1, to 0..1]
var _here := "city"
var _title_time := 0.0
var _clock := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var t: Terrain = trip.world.terrain
	for l in t.looks:
		var region := Biomes.base_name(l.biome)
		var at := clampf((l.x + l.x1) * 0.5 / t.finish_x, 0.0, 1.0) if l.i > 0 else 0.0
		if _bands.is_empty() or _bands[-1][3] != region:
			if not _bands.is_empty():
				_bands[-1][2] = at
			_bands.append([Color(COLORS[region]), at, 1.0, region])


func _process(delta: float) -> void:
	_clock += delta
	_title_time += delta
	var look: Dictionary = trip.world.terrain.look_at_x(trip.x)
	var region := Biomes.base_name(look.to.biome if look.t > 0.45 else look.from.biome)
	if region != _here:
		_here = region
		_title_time = 0.0
	queue_redraw()


func _draw() -> void:
	var font := PixelFont.get_font()
	draw_rect(RIBBON.grow(2), UiKit.SHADOW)
	for b in _bands:
		var x0 := RIBBON.position.x + roundf(RIBBON.size.x * b[1])
		var x1 := RIBBON.position.x + roundf(RIBBON.size.x * b[2])
		var ahead: bool = b[1] > trip.progress()
		draw_rect(Rect2(x0, RIBBON.position.y, x1 - x0 - 1, RIBBON.size.y), (b[0] as Color).darkened(0.55 if ahead else 0.0))
	var mx := roundf(RIBBON.position.x + RIBBON.size.x * trip.progress())
	draw_rect(Rect2(mx - 3, RIBBON.position.y - 2, 7, 7), UiKit.SHADOW)
	draw_rect(Rect2(mx - 2, RIBBON.position.y - 1, 5, 5), UiKit.GOLD)
	draw_string_outline(font, Vector2(8, 18), NAMES[_here], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 4, UiKit.SHADOW)
	draw_string(font, Vector2(8, 18), NAMES[_here], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.GOLD)
	var km := "%.1f KM" % (maxf(0.0, trip.x) / 5000.0)
	draw_string_outline(font, Vector2(8, 30), km, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 4, UiKit.SHADOW)
	draw_string(font, Vector2(8, 30), km, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.PAPER)
	if _title_time < 5.0:
		var a := minf(1.0, _title_time * 1.5) * clampf((5.0 - _title_time) / 1.2, 0.0, 1.0)
		var wide := smoothstep(0.0, 1.4, _title_time) * 90.0
		draw_string_outline(font, Vector2(0, 98), NAMES[_here], HORIZONTAL_ALIGNMENT_CENTER, 480, 24, 6, Color(UiKit.SHADOW, a))
		draw_string(font, Vector2(0, 98), NAMES[_here], HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(UiKit.PAPER, a))
		draw_rect(Rect2(240 - wide, 106, wide * 2, 2), Color(COLORS[_here], a))
