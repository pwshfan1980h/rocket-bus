class_name UiKit
## The one frame every panel uses: HUD plates, menus, score card and field guide.
## Call plate() inside a draw callback, or panel() to add a framed box to a scene.

const INK := Color("#1e1229")
const SHADOW := Color("#1c1027")
const METAL := Color("#68415d")
const GOLD := Color("#ffcc26")
const MINT := Color("#3cf0dc")
const PINK := Color("#ff4aa8")
const HOT := Color("#ff4c86")
const PAPER := Color("#fff0d9")


## A bevelled plate. Bigger ones earn rivets, the biggest corner brackets.
static func plate(ci: CanvasItem, r: Rect2, edge := METAL, fill := INK) -> void:
	ci.draw_rect(r.grow(2), SHADOW)
	ci.draw_rect(r.grow(1), edge)
	ci.draw_rect(r, fill)
	var lit := edge.lerp(Color("#ffd9b0"), 0.45)
	ci.draw_rect(Rect2(r.position.x, r.position.y - 1, r.size.x, 1), lit)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(0, 0, 0, 0.35))
	if r.size.y < 44:
		return
	var inset := 2.0
	for c in [Vector2(inset, inset), Vector2(r.size.x - inset - 1, inset),
			Vector2(inset, r.size.y - inset - 1), r.size - Vector2(inset + 1, inset + 1)]:
		ci.draw_rect(Rect2(r.position + c, Vector2.ONE), lit)
	if r.size.y < 100:
		return
	for k in 4:
		var right := k % 2 == 1
		var low := k > 1
		var at := Vector2(r.end.x + 1 if right else r.position.x - 1, r.end.y + 1 if low else r.position.y - 1)
		var out := Vector2(1 if right else -1, 1 if low else -1)
		ci.draw_rect(Rect2(at, Vector2(-out.x * 12, out.y * 2)).abs(), lit)
		ci.draw_rect(Rect2(at, Vector2(out.x * 2, -out.y * 12)).abs(), lit)


## A plate as a node, for screens built from Controls.
static func panel(parent: Node, r: Rect2, edge := METAL, fill := INK) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func(): plate(box, r, edge, fill))
	parent.add_child(box)
	return box
