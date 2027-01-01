extends RefCounted
## Workshop props consume only neutral values and the live Marker3D frames.
const BRASS := Color("edb866")
const ENAMEL := Color("1b3542")
const AQUA := Color("45dcd2")
const AXES := [Color("f46055"), Color("9ceb70"), Color("53a9ff")]


static func display(head: Node3D, props: bool, axes: bool, colliders: bool, guides := false, cap := false) -> void:
	var fit: Dictionary = head.call("get_head_fit")
	for key in fit.anchors:
		var anchor := head.get_node(NodePath(key)) as Marker3D
		var old := anchor.get_node_or_null("Example")
		if old:
			old.free()
		var base: Transform3D = fit.anchors[key]
		var lines := SurfaceTool.new()
		lines.begin(Mesh.PRIMITIVE_TRIANGLES)
		var active := axes
		if axes:
			for i in 3:
				var v := base.basis[i]
				_tube(lines, base.origin, base.origin + .034 * v, .0014, AXES[i])
				_tube(lines, base.origin + .032 * v, base.origin + .037 * v, .0024, AXES[i])
		if props and key == "EyewearAnchor":
			_glasses(lines, fit)
			active = true
		if props and key in ["LeftEarAnchor", "RightEarAnchor"]:
			var pin := base.origin - base.basis.z * .005
			_tube(lines, base.origin + base.basis.z * .004, pin, .0023, BRASS)
			_loop(lines, pin - .011 * Vector3.UP, base.basis.x * .008, Vector3.UP * .011, .0014, BRASS)
			_tube(lines, pin - .021 * Vector3.UP, pin - .029 * Vector3.UP, .0036, AQUA)
			active = true
		if key == "HatAnchor":
			if guides or cap:
				var locks: Array = head.call("get_hair_guides")
				var overlay: Dictionary = head.call("inspect_cap") if cap else {}
				cap = cap and not overlay.has("error") and head.call("get_headwear").is_empty()
				if cap:
					for ring in overlay.rings:
						for i in ring.size():
							_tube(lines, ring[i-1], ring[i], .00064, BRASS)
					_loop(lines, overlay.opening, Vector3.RIGHT * overlay.radius, Vector3.UP * overlay.radius, .0013, AQUA)
					active = true
				for i in range(0, locks.size(), maxi(1, locks.size() / 20)):
					var path: PackedVector3Array = overlay.guides[i] if cap else locks[i].path
					for j in range(1, path.size()):
						_tube(lines, path[j-1], path[j], .0007, AQUA if cap else BRASS)
					active = true
			if colliders:
				for part in fit.colliders.values():
					for i in 3:
						_loop(lines, part.center, Basis.IDENTITY[i] * part.radii,
								Basis.IDENTITY[(i + 1) % 3] * part.radii, .00055, AQUA)
				active = true
			if axes:
				for ring in fit.crown.rings:
					for i in ring.size():
						_tube(lines, ring[i-1], ring[i], .00065, BRASS)
		if active:
			var item := MeshInstance3D.new()
			item.name = "Example"
			item.mesh = lines.commit()
			var finish := StandardMaterial3D.new()
			finish.vertex_color_use_as_albedo = true
			finish.cull_mode = BaseMaterial3D.CULL_DISABLED
			finish.roughness = .36
			finish.metallic = .32
			if axes or colliders or guides or cap:
				finish.no_depth_test = true
				finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			item.material_override = finish
			item.transform = base.inverse()
			anchor.add_child(item)


static func _glasses(mesh: SurfaceTool, fit: Dictionary) -> void:
	var glasses: Dictionary = fit.eyewear
	var half := minf(glasses.spacing * .39, (glasses.spacing - glasses.bridge_width) * .49)
	var bridge: Vector3 = fit.landmarks.bridge
	bridge.z = glasses.lens_z
	for side in ["left", "right"]:
		var eye: Vector3 = fit.landmarks[side].eye
		var across := Vector3.LEFT if side == "left" else Vector3.RIGHT
		eye.z = glasses.lens_z
		_loop(mesh, eye, across * half, Vector3.UP * half * .86, .00185, ENAMEL)
		_loop(mesh, eye, across * (half - .001), Vector3.UP * (half * .86 - .001), .0008, BRASS)
		_tube(mesh, bridge + .008 * Vector3.UP, eye - across * half + .003 * Vector3.UP, .0015, BRASS)
		var pin := eye + half * across
		for point in glasses.arms[side]:
			_tube(mesh, pin, point, .00165, ENAMEL)
			pin = point


static func _loop(mesh: SurfaceTool, center: Vector3, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var start := center + a
	for j in range(1, 37):
		var angle := TAU * j / 36.
		var next := center + a * cos(angle) + b * sin(angle)
		_tube(mesh, start, next, width, color)
		start = next


static func _tube(mesh: SurfaceTool, start: Vector3, end: Vector3, radius: float, color: Color) -> void:
	var axis := (end - start).normalized()
	if axis == Vector3.ZERO:
		return
	var normal := axis.cross(Vector3.UP if absf(axis.y) < .95 else Vector3.RIGHT).normalized()
	mesh.set_color(color)
	for i in 8:
		var next := normal.rotated(axis, PI / 4.)
		for k in [0, 1, 2, 2, 1, 3]:
			var n := normal if k < 2 else next
			mesh.set_normal(n)
			mesh.add_vertex((start if k % 2 == 0 else end) + n * radius)
		normal = next
