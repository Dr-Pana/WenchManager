extends RefCounted
## Modular pixel sprites. An appearance contains no gameplay state.
const UNIFORMS := ["4ab49b", "e88456", "ae90ec"]
const COATS := ["89566c","557d92","869650","a26240","8977ab","b89953"]
const HAIR := ["a74b2a","352526","e5c17f","604038","898488","282134"]
const SKIN := ["edb287","ac694c","d69668","865744","f1c594"]
const OUT := Color("241922")

static func look(index: int, staff: bool) -> Dictionary:
	return {"coat": Color(UNIFORMS[index % 3] if staff else COATS[index % 6]),
		"hair": Color(HAIR[index % 6]), "skin": Color(SKIN[int(index / 2) % 5]),
		"style": index % 3, "staff": staff}

static func paint(canvas: Control, pos: Vector2, appearance: Dictionary, clock: float, moving: bool, facing: int, cargo: String) -> void:
	var coat: Color = appearance.coat
	var hair: Color = appearance.hair
	var skin: Color = appearance.skin
	var staff: bool = appearance.staff
	var stride := sin(clock * 18.0) if moving else 0.0
	var bob := absf(stride) * 1.6 if moving else sin(clock * 2.6) * 0.55
	var scale := 2.6 if staff else 2.1
	canvas.draw_set_transform(pos, 0, Vector2(15, 4))
	canvas.draw_circle(Vector2.ZERO, 1, Color("120e1688"))
	canvas.draw_set_transform(pos.round(), 0, Vector2(scale * facing, scale))
	for side in [-1, 1]:
		canvas.draw_rect(Rect2(side * 2 - 1 + stride * side, -3, 2.6, 3 - maxf(0, stride * side)), OUT)
	canvas.draw_set_transform((pos - Vector2(0, bob)).round(), 0, Vector2(scale * facing, scale))
	canvas.draw_rect(Rect2(-4,-10,8,8), OUT)
	canvas.draw_rect(Rect2(-3,-10,6,7), coat)
	canvas.draw_rect(Rect2(-3,-10,6,1), coat.lightened(.35))
	canvas.draw_rect(Rect2(-3,-6,6,1), Color("563431"))
	if staff:
		canvas.draw_rect(Rect2(-2,-9,4,6), Color("f5ddba"))
		canvas.draw_rect(Rect2(-4,-4,8,1), coat)
	canvas.draw_rect(Rect2(-5,-9,2,4), coat.darkened(.2))
	canvas.draw_rect(Rect2(-5,-6 + stride,2,2), skin)
	canvas.draw_rect(Rect2(-4,-16,8,6), hair)
	canvas.draw_rect(Rect2(-2,-15,6,5), skin)
	canvas.draw_rect(Rect2(-3,-17,6,3), hair)
	canvas.draw_rect(Rect2(-3,-14,2,2), hair)
	canvas.draw_rect(Rect2(2,-14,1,2), OUT)
	canvas.draw_rect(Rect2(1,-11,2,1), skin.darkened(.35))
	match appearance.style:
		0: canvas.draw_rect(Rect2(-5,-18,4,4), hair)
		1:
			canvas.draw_rect(Rect2(-5,-16,10,1), coat)
			canvas.draw_rect(Rect2(-3,-18,6,2), coat.darkened(.15))
		2: canvas.draw_rect(Rect2(-5,-15,2,7), hair)
	if not staff and not moving and sin(clock * 1.9) > .66:
		canvas.draw_rect(Rect2(4,-12,3,4), Color("dda756"))
		canvas.draw_rect(Rect2(4,-12,3,1), Color("fff0ca"))
	canvas.draw_rect(Rect2(3,-8,2,2), skin)
	if cargo == "ticket":
		canvas.draw_rect(Rect2(4,-12,4,5), Color("ffebbf"))
		canvas.draw_rect(Rect2(5,-11,2,1), Color("99643e"))
	elif cargo == "refund":
		canvas.draw_circle(Vector2(6,-9),2,Color("ffcf56"))
	elif cargo == "tray":
		canvas.draw_rect(Rect2(3,-8,10,1), Color("fbd795"))
		for x in [4,9]:
			canvas.draw_rect(Rect2(x,-12,3,4), Color("d78a38"))
			canvas.draw_rect(Rect2(x,-12,3,1), Color("fff6ce"))
	canvas.draw_set_transform(Vector2.ZERO)
