extends "instrument.gd"
## Common machined parts for robot assemblies. Dimensions in mm.
const COATINGS := ["299cc4", "ce8437", "d5482a", "27b59b", "716cce", "9eac62"]
const GRAPHITE := Color("242a30")
const TITANIUM := Color("778087")
const INK := Color("dfdcc9")
const ACCENT := Color("e67923")
var coating: Color


func mesh() -> ArrayMesh:
	for finish in [PAINT, METAL]:
		var batch: Batch = surfaces[finish]
		batch.material = ShaderMaterial.new()
		batch.material.shader = preload("../materials/machined.gdshader")
		batch.material.set_shader_parameter("metal", finish == METAL)
		for point in batch.points:
			batch.uv.append(Vector2(point.x + .71*point.z, point.y - .83*point.z)*1000.)
	return super.mesh()


func prepare(family: String):
	surfaces.append(Batch.new())
	coating = Color(COATINGS[choice("signal", COATINGS.size())])
	seed = seed.child(family)


# One quadrant step makes a diagonal cut. Keep the bevel narrow even on
# very large cuts so the broad sides of the casting remain flat.
func casting(p: Vector3, size: Vector3, cut: float, color: Color, axes := Basis.IDENTITY):
	# Leave a straight span between cuts on thin panels.
	cut = minf(cut, minf(size.x, size.y)*.48)
	var z := size.z * .5
	var b := minf(1.6, minf(cut * .4, z * .4))
	loft(p, axes, [Vector3(cut-b, -z, -PI/2), Vector3(cut, b-z, 0),
			Vector3(cut, z-b, 0), Vector3(cut-b, z, PI/2)],
			color, PAINT, 1, Vector2(size.x, size.y)*.5 - Vector2.ONE*cut)


# Turn a hollow retaining collar. The inside wall stays open for the optics.
func collar(p: Vector3, outer: float, inner: float, depth: float, color: Color,
		axes := Basis.IDENTITY, steps := 12):
	var b := minf(1., minf(depth * .28, (outer-inner) * .28))
	var z := depth * .5
	loft(p, axes, [Vector3(inner, z, PI), Vector3(inner, b-z, PI),
			Vector3(inner+b, -z, -PI/2), Vector3(outer-b, -z, -PI/2),
			Vector3(outer, b-z, 0), Vector3(outer, z, 0)],
			color, METAL, steps, Vector2.ZERO, false, false)


func fastener(p: Vector3, r := 2.5, axes := Basis.IDENTITY):
	# Dark seat, steel rim and a sunk drive socket.
	drum(p, r, .65, BLACK, METAL, axes, 3)
	drum(p - axes.z*.38, r*.76, .7, TITANIUM, METAL, axes, 3)
	drum(p - axes.z*.74, r*.40, .14, BLACK, PAINT, axes, 2)


func bolt_circle(p: Vector3, radius: float, count: int, size: float, axes := Basis.IDENTITY):
	for j in count:
		var a := TAU*(j+.5)/count
		fastener(p + (axes.x*cos(a) + axes.y*sin(a))*radius, size, axes)


func ticks(p: Vector3, r: float, start: float, sweep: float, count: int,
		frame := Basis.IDENTITY, maximum := INF):
	for i in count:
		var a := start + sweep*i/(count-1)
		var axes := frame * Basis(Vector3.BACK, a)
		var length := minf(r*.088, maximum) * (1. if i%5 == 0 else .5)
		plate(p + axes.x*(r-length*.5), Vector3(length, .63, .26), .2,
				ACCENT if i == 0 else INK, PAINT, axes)


func bearing(p: Vector3, r: float, side: int):
	var axes := Basis(Vector3.UP, -side*PI/2)
	var out := -axes.z
	drum(p, r, 9, SEAL, METAL, axes)
	drum(p+out*4, r*.86, 4, trim, METAL, axes)
	drum(p+out*6, r*.74, 5, GRAPHITE, METAL, axes)
	collar(p+out*8.4, r*.5, r*.36, 2, TITANIUM, axes, 6)
	drum(p+out*8, r*.25, 3, BLACK, METAL, axes, 3)
	for j in 6:
		var a := j*TAU/6
		fastener(p+out*8.5+Vector3(0, cos(a), sin(a))*r*.62, r*.086, axes)


func mount(bottom: float):
	var p := Vector3(0, bottom, 65)
	drum(p, 38, 15, GRAPHITE, METAL, UP)
	drum(p+Vector3.DOWN*6, 35, 6, trim, METAL, UP)
	drum(p+Vector3.DOWN*10, 31, 7, SEAL, METAL, UP)


# p is the rear face. A separate joint turns the focus ring with the
# objective while the ball remains free to pan and tilt in its socket.
func camera(p: Vector3, r: float, tint: Color, aperture: float, indexed := false,
		frame := Basis.IDENTITY):
	var steps := 16 if r > 27 else 8
	var front := p - frame.z*r*.52
	drum(p-frame.z*r*.14, r*.97, r*.32, GRAPHITE, METAL, frame, steps)
	collar(front+frame.z*r*.21, r, r*.77, r*.12, trim, frame, steps)
	collar(front+frame.z*r*.06, r*.99, r*aperture, r*.22, GRAPHITE, frame, steps)
	collar(front, r*(aperture+.048), r*aperture, r*.12, TITANIUM, frame, steps)
	collar(front+frame.z*r*.043, r*aperture, r*(aperture-.063), r*.17, BLACK, frame, steps)
	if indexed:
		# Fluted grip and an engraved witness line on the moving bezel.
		collar(front+frame.z*r*.072, r*1.012, r*.982, r*.125, SEAL, frame, steps)
		for i in 56:
			var axes := frame * Basis(Vector3.BACK, TAU*i/56)
			var flute := front + axes.x*r*1.012 + frame.z*r*.072
			plate(flute, Vector3(.032, .048, .118)*r, .45, GRAPHITE, METAL, axes)
		collar(front-frame.z*r*.05, r*.813, r*.798, .55, SEAL, frame, steps)
		var face := front - frame.z*r*.052
		ticks(face, r*.932, .39, 1.78, 26, frame)
		for i in 8:
			var a := 2.45 + i*.505
			fastener(face + frame * Vector3(cos(a), sin(a), 0)*r*.87, r*.051)
	var radius := r*(aperture-.055)
	var profile: Array[Vector3] = []
	for i in 9:
		var a := .67*(i+.05)/8.05
		profile.append(Vector3(radius * sin(a)/sin(.67), radius*(.94-cos(a))/sin(.67), a-PI/2))
	var batch: Batch = surfaces[LENS]
	var start := batch.points.size()
	loft(front, frame, profile, tint, LENS, steps, Vector2.ZERO, true, false)
	for i in range(start, batch.points.size()):
		var delta := (batch.points[i]*1000.-front)/radius
		batch.uv.append(Vector2(delta.dot(frame.x), delta.dot(frame.y)))


func gimbal(label: String, p: Vector3, r: float, side := 0):
	drum(p+Vector3.BACK*4, r*1.15, 13, BLACK, METAL, Basis.IDENTITY, 16)
	collar(p, r*1.14, r*1.045, 8, trim)
	var sleeve := slide(label+"Focus", Vector3.FORWARD*r*.19, Drive.FOCUS)
	drum(p+Vector3.BACK*4, r*1.04, 20, SEAL, METAL, Basis.IDENTITY, 16)
	collar(p+Vector3.BACK*2, r*1.048, r, 2, TITANIUM)
	var pan := hinge(label+"Pan", p, Vector3.UP, .31, Drive.YAW, sleeve)
	if side:
		pan = hinge(label+"Convergence", p, Vector3.UP, side*.105, Drive.FOCUS, pan)
	var tilt := hinge(label+"Tilt", p, Vector3.RIGHT, .23, Drive.PITCH, pan)
	if not side:
		hinge(label+"Bezel", p, Vector3.BACK, .92, Drive.FOCUS, tilt)
	camera(p+Vector3.FORWARD*4, r, coating, .55 + choice("glass", 15)*.01, true)
	select_joint(0)
