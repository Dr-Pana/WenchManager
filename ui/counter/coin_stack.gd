extends Button

const METAL := {1: Color("e19360"), 2: Color("c5d6e4"), 5: Color("ffce58")}
const NAMES := {1:"Copper",2:"Silver",5:"Gold"}
var value := 1
var count := 0

func update_stack(amount: int) -> void:
	count = amount
	tooltip_text = "%s · worth %d · %d available" % [NAMES[value],value,count]
	queue_redraw()

func _draw() -> void:
	var tint: Color = METAL[value]
	var font := ThemeDB.fallback_font
	var center := Vector2(size.x/2, 46)
	var height := mini(count, 10)
	if count > 0:
		for i in height:
			draw_set_transform(center - Vector2(0,i*2),0,Vector2(1,.60))
			draw_circle(Vector2(0,3),19,tint.darkened(.54))
			draw_circle(Vector2.ZERO,19,tint.darkened(.18))
		draw_circle(Vector2.ZERO,18,tint)
		draw_arc(Vector2.ZERO,15,0,TAU,32,tint.darkened(.28),1.6)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_arc(center,14,0,TAU,24,tint.darkened(.45),1)
	draw_string(font,center+Vector2(-5,6-maxi(0,height-1)*2),str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("32251c") if count else tint)
	draw_string(font,Vector2(0,76),"%s · %d" % [NAMES[value],count],HORIZONTAL_ALIGNMENT_CENTER,size.x,13,tint)

func stack_center() -> Vector2:
	return global_position + Vector2(size.x/2,46 - 2*clampi(count-1,0,9))
