extends Control

const COLORS := [Color("82dbce"), Color("e7b176"), Color("acbafa"), Color("ed90b2")]
var traits := {}


func _init() -> void:
	custom_minimum_size.y = 106.


func update_curves(values: Dictionary) -> void:
	traits = values
	queue_redraw()


func _draw() -> void:
	if traits.is_empty():
		return
	var width := size.x - 22.
	var font := get_theme_default_font()
	draw_rect(Rect2(10, 1, width, 80), Color("10151d"))
	for age in [35, 45, 55, 65, 75, 85]:
		var x: float = 10. + (age - 35.) / 50. * width
		draw_string(font, Vector2(x - 8., 99.), str(age), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var current: float = 10. + (traits.age_years - 35.) / 50. * width
	if current >= 10.:
		draw_line(Vector2(current, 1.), Vector2(current, 81.), Color.WHITE)
	var lines := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for i in 101:
		var value := BTFaces.Aging.progress(traits, 35. + i * .5)
		for j in 4:
			lines[j].append(Vector2(10. + width * i / 100., 81. - 80. * value[j]))
	for j in 4:
		draw_polyline(lines[j], COLORS[j], 2., true)
