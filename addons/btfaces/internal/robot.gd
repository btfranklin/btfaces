extends "instrument.gd"
## Optics determine the size and construction of the case around them.
enum Layout {
	GENERATED = -1, CYCLOPS, CLUSTER, SCANNER, BINOCULAR, DOME,
	HAMMERHEAD, GYROSCOPE, PERISCOPE, RESONATOR, SENTINEL,
}
const ASSEMBLIES := {
	Layout.CYCLOPS: preload("cyclops.gd"),
	Layout.CLUSTER: preload("cluster.gd"),
	Layout.DOME: preload("dome.gd"),
	Layout.HAMMERHEAD: preload("hammerhead.gd"),
	Layout.GYROSCOPE: preload("gyroscope.gd"),
	Layout.PERISCOPE: preload("periscope.gd"),
	Layout.RESONATOR: preload("resonator.gd"),
	Layout.SENTINEL: preload("sentinel.gd"),
}
var width: float
var height: float
var depth: float
var corner: float


static func build(person: Seedpath.Seed, layout: Layout) -> Motion:
	if layout == Layout.GENERATED:
		layout = person.child("robot", "layout").random().below(Layout.size() - 1) as Layout
	var parts = ASSEMBLIES[layout].new() if ASSEMBLIES.has(layout) else new()
	parts.configure(person)
	if ASSEMBLIES.has(layout):
		parts.assemble()
	else:
		parts.assemble_case(layout)
	var result: Motion = parts.head
	result.name = "Robot"
	result.mesh = parts.mesh()
	result.finish()
	result.mesh.resource_name = Layout.find_key(layout).to_pascal_case()
	return result


func assemble_case(layout: Layout) -> void:
	width = 166 + choice("span", 25)
	height = 110 + choice("height", 26)
	depth = 108 + choice("depth", 31)
	corner = 12 + choice("corners", 30)
	if layout == Layout.SCANNER:
		width += 12
		height -= 19
	else:
		height -= 10
	chassis()
	if layout == Layout.SCANNER:
		scanner()
	else:
		var r := minf(height*.38, width*.229)
		for side in [-1, 1]:
			objective("Left" if side < 0 else "Right", Vector3(side*width*.234, 0, 1), r, side)
	receivers()


func chassis():
	# A two-piece cast shell with a gasket and a separate back service hatch.
	plate(Vector3(0, 0, depth*.61), Vector3(width-6, height-6, depth*.8), corner, enamel.darkened(.12))
	plate(Vector3(0, 0, 31), Vector3(width-2, height-2, 18), corner, SEAL, METAL)
	plate(Vector3(0, 0, 14), Vector3(width, height, 32), corner, enamel)
	plate(Vector3(0, 0, 0), Vector3(width-11, height-11, 7), corner*.87, IRON, METAL)
	plate(Vector3(0, 0, -3), Vector3(width-17, height-17, 5), corner*.79, SEAL)
	plate(Vector3(0, 0, depth+3), Vector3(width*.72, height*.7, 10), 12, IRON, METAL)
	for i in 6:
		plate(Vector3(0, (i-2.5)*height*.086, depth+8), Vector3(width*.52, 4, 4), 2, BLACK)
	# A raised brow protects recessed scanners. Some cases use a separate
	# perforated lower grille, others have radial side heat sinks.
	var vents := choice("exhaust", 3)
	if width > 185 and height < 120:
		plate(Vector3(0, height*.43, 5), Vector3(width*.87, 10, 49), 4, enamel)
		plate(Vector3(0, height*.43-5, -10), Vector3(width*.79, 2, 14), 1, SEAL)
	var bottom := -.5*height
	drum(Vector3(0, bottom+2, 66), 42, 18, SEAL, METAL, UP)
	drum(Vector3(0, bottom-7, 66), 38, 7, trim, METAL, UP)
	if vents == 1:
		plate(Vector3(0, bottom+1, 24), Vector3(width*.48, 28, 53), 9, IRON, METAL)
		for i in 9:
			plate(Vector3((i-4)*width*.04, bottom-4, -3), Vector3(3.5, 13, 3), 1.6, BLACK)
	for side in [-1, 1]:
		var ear := Vector3(side * (width*.5-3), 0, depth*.58)
		var axis: Vector3 = Vector3.RIGHT * side
		var r := height * .292
		drum(ear, r, 14, SEAL, METAL, SIDE)
		drum(ear + axis*8, r*.91, 9, enamel, PAINT, SIDE)
		drum(ear + axis*13, r*.66, 5, IRON, METAL, SIDE)
		for j in 5:
			var phase := j * TAU/5
			var bolt := ear + axis*16 + Vector3(0, cos(phase), sin(phase))*r*.48
			drum(bolt, 2.4, 3, STEEL, METAL, SIDE, 2)
		drum(ear+axis*16, r*.26, 6, trim, METAL, SIDE)
		drum(ear+axis*19, r*.12, 2, lamp, LIGHT, SIDE)
		if vents == 2:
			for j in 5:
				var a := j*.39 - .78
				var dir := Vector3(0, sin(a), cos(a))
				plate(ear + axis*6 + dir*(r+10), Vector3(8, 5, 24), 2, trim,
						METAL, Basis(Vector3.RIGHT, -a))
	# Cooling slots on the crown.
	for i in 7:
		plate(Vector3((i-3)*9, height*.5-3, depth*.65), Vector3(5, 36, 3), 2, SEAL, METAL, UP)


func receivers():
	var mask := choice("aerials", 4)
	for side in [-1, 1]:
		if mask == 0 or (mask == 1 and side < 0) or (mask == 2 and side > 0):
			continue
		var base := Vector3(side*(width*.5+3), height*.20, depth*.6)
		var tip := base + Vector3(side*choice("splay", 24), 47+choice("mast%d"%side, 46), 12)
		rod(base, tip, 2, STEEL)
		rod(base, base.lerp(tip, .37), 5, SEAL)
		rod(base.lerp(tip, .25), base.lerp(tip, .32), 5.4, trim)
		drum(tip, 5, 10, IRON, METAL, UP)
		drum(tip+Vector3.UP*6, 4, 6, lamp, LIGHT, UP)


# The fixed socket overlaps a sliding sleeve. The optics sit on a two-axis
# bearing inside it. Binocular focus also toes both barrels inward.
func objective(label: String, center: Vector3, r: float, side: int):
	drum(center, r * 1.03, 18, SEAL)
	var sleeve := slide(label + "Focus", Vector3.FORWARD * r * .18, Drive.FOCUS)
	drum(center, r * .94, 21, trim)
	var pan := hinge(label + "Pan", center, Vector3.UP, .31, Drive.YAW, sleeve)
	pan = hinge(label + "Convergence", center, Vector3.UP, side * .105, Drive.FOCUS, pan)
	hinge(label + "Tilt", center, Vector3.RIGHT, .23, Drive.PITCH, pan)
	lens(center, r, lamp)
	select_joint(0)


func scanner():
	var width_bar := width*.875
	var band := 18 + choice("band", 14)
	plate(Vector3(0, 3, -5), Vector3(width_bar, band+17, 14), 12, trim, METAL)
	plate(Vector3(0, 3, -11), Vector3(width_bar-5, band+12, 7), 9, BLACK)
	plate(Vector3(0, 3, -15), Vector3(width_bar-11, band, 4), 8, lamp.darkened(.82), LIGHT)
	var count := 23 + 2*choice("pixels", 7)
	var offset := choice("hotspot", 5) - 2
	var step := (width_bar-21)/count
	for j in count:
		var tint := lamp * .33
		var x := (j-.5*(count-1))*step
		plate(Vector3(x, 3, -17), Vector3(step*.8, (band-6)*.66, 2), 1, tint, LIGHT)
	plate(Vector3(0, 3, -18), Vector3(width_bar-23, 1.8, 1), .6, lamp, LIGHT)
	# The illuminated read head rides a rail just in front of the cells.
	slide("Sweep", Vector3.LEFT * (width_bar*.5 - 12 - step * (2.5 + absf(offset))), Drive.YAW)
	for i in range(-2, 3):
		var glow := exp(-i*i*.46)
		var pos := Vector3((i + offset)*step, 3, -19.4)
		plate(pos, Vector3(step*.92, (band-3)*(.58+.42*glow), 1.5), .6,
				lamp.lerp(Color.WHITE, .9*glow) * (.42+.58*glow), LIGHT)
	select_joint(0)
	for j in 9:
		plate(Vector3(7*(j-4), -height*.323, -6), Vector3(3, 9, 3), 1, IRON, METAL)
