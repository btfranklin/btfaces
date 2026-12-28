extends "instrument.gd"
## Optics determine the size and construction of the case around them.
enum Layout {
	GENERATED = -1, CYCLOPS, CLUSTER, SCANNER, BINOCULAR, DOME,
	HAMMERHEAD, GYROSCOPE, PERISCOPE, RESONATOR, SENTINEL,
}
const ASSEMBLIES := {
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
	if layout == Layout.DOME:
		dome()
	else:
		if layout == Layout.CYCLOPS:
			width -= 24
			height = width * .97
			corner = width * .46
		elif layout == Layout.SCANNER:
			width += 12
			height -= 19
		elif layout == Layout.BINOCULAR:
			height -= 10
		chassis()
		match layout:
			Layout.CYCLOPS:
				objective("Eye", Vector3(0, 0, 2), height * .425)
			Layout.CLUSTER:
				cluster()
			Layout.SCANNER:
				scanner()
			Layout.BINOCULAR:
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
func objective(label: String, center: Vector3, r: float, side := 0):
	drum(center, r * 1.03, 18, SEAL)
	var sleeve := slide(label + "Focus", Vector3.FORWARD * r * .18, Drive.FOCUS)
	drum(center, r * .94, 21, trim)
	var pan := hinge(label + "Pan", center, Vector3.UP, .31, Drive.YAW, sleeve)
	if side:
		pan = hinge(label + "Convergence", center, Vector3.UP, side * .105, Drive.FOCUS, pan)
	var tilt := hinge(label + "Tilt", center, Vector3.RIGHT, .23, Drive.PITCH, pan)
	if not side:
		hinge(label + "Bezel", center, Vector3.BACK, .92, Drive.FOCUS, tilt)
	lens(center, r, lamp)
	select_joint(0)


func cluster():
	var side := 1 if choice("handedness", 2) else -1
	var span := width - 22
	var major := minf(span*.273, (height-16)*.46)
	objective("Primary", Vector3(-side*span*.198, 0, 1), major)
	var origin := Vector3(side * span*.284, 0, -1)
	var count := 2 + choice("rangefinders", 3)
	var secondary := Color("ff6240") if lamp.r < .85 else Color("68eaff")
	# Arrange the smaller barrels on a line, triangle or square. Leave
	# clearance for both the main barrel and the outer edge of the mask.
	var phase := 0.
	var spacing := 1.24
	if count == 2:
		phase = PI/2
		spacing = 1.15
	elif count == 4:
		phase = PI/4
		spacing = 1.51
	var radius := minf(span*.091, height*.139) if count != 2 else minf(height*.18, span*.16)
	var distance := radius * spacing
	# A carrier rotates the colored rangefinder into the measuring position.
	hinge("Rangefinder", origin, Vector3.BACK, side * TAU/count, Drive.FOCUS)
	drum(origin, distance + radius, 10, IRON)
	for i in count:
		var angle := TAU*i/count + phase
		var delta := Vector3(cos(angle)*side, sin(angle), 0)
		lens(origin + delta * distance, radius, secondary if i == 0 else lamp)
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


func dome():
	var c := Vector3(0, 0, 59)
	var r := width*.482
	var rise := 8. + choice("canopy_rise", 21)
	var banks := 3 + choice("coils", 5)
	var twin := choice("dome_eyes", 2) == 0
	# Horizontal base, internal optical carriage, illuminated power banks.
	drum(c + Vector3.DOWN*51, r*.79, 30, IRON, METAL, UP)
	drum(c + Vector3.DOWN*42, r*1.04, 22, enamel, PAINT, UP)
	drum(c + Vector3.DOWN*30, r, 7, trim, METAL, UP)
	drum(c + Vector3.DOWN*27, r*.93, 6, SEAL, METAL, UP)
	drum(c, 26, 74, SEAL, METAL, UP)
	drum(c+Vector3.UP*37, 24, 6, enamel, PAINT, UP)
	drum(c+Vector3.UP*55, 5, 40, IRON, METAL, UP)
	for i in 5:
		drum(c+Vector3.UP*(45+7*i), 14-i*1.6, 4, lamp if i%2 else trim, LIGHT if i%2 else METAL, UP)
	for side in [-1, 1]:
		var p := c + Vector3(side*r*.61, 0, 20)
		drum(p, 12, 60, STEEL, METAL, UP)
		for j in banks:
			var level := lerpf(-17., 26., float(j)/(banks-1))
			drum(p+Vector3.UP*level, 13, 4, lamp, LIGHT, UP)
		rod(p+Vector3.UP*28, c+Vector3.UP*18, 4, trim)
	# Turn the carriage on the central post inside the stationary canopy.
	var bearing := hinge("Turret", c, Vector3.UP, .55 if not twin else .34, Drive.YAW)
	hinge("Trunnion", Vector3(0, 13, 33), Vector3.RIGHT, .23, Drive.PITCH, bearing)
	if not twin:
		drum(Vector3(0, 13, 37), 20, 24, IRON)
		lens(Vector3(0, 13, 30), 26 + choice("aperture", 5), lamp)
	else:
		plate(c+Vector3(0, 13, -20), Vector3(98, 51, 32), 18, enamel)
		for i in [-1, 1]:
			lens(Vector3(24*i, 13, 25), 23, lamp)
	select_joint(0)
	var profile: Array[Vector3] = []
	for k in 19:
		var angle := k * PI/38.
		profile.append(Vector3(r*sin(angle), -r*cos(angle)-rise, angle-PI/2))
	profile[0].x = 1.
	profile.append(Vector3(r, 28, 0))
	loft(c, UP, profile, Color.WHITE, GLASS, 16, Vector2.ZERO, true, false)
