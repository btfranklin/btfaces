extends RefCounted
## A simple test shell. The wearable garment and its trim belong to BTHumanoids.
static func cap(head: BTFaces.Portrait, rear := .022) -> Dictionary:
	return head.headwear_block("cap", {"rear": rear, "stretch": .003})


static func apply(head: BTFaces.Portrait, items: Array, restyle: bool) -> Dictionary:
	var result := head.fit_headwear(items, restyle)
	if result.decision == "incompatible":
		return result
	var parent := head.get_node("HatAnchor") as Marker3D
	var old := parent.get_node_or_null("TestProp")
	if old:
		old.free()
	if items:
		var prop := Node3D.new()
		prop.name = "TestProp"
		parent.add_child(prop)
		for item in result.items:
			if item.slot == "crown":
				var shell := MeshInstance3D.new()
				shell.mesh = surface(item)
				shell.transform = head.get_head_fit().anchors.HatAnchor.affine_inverse() * item.frame
				prop.add_child(shell)
	return result


static func surface(item: Dictionary) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var rows: Array = item.panel.duplicate(true)
	var last: PackedVector3Array = rows[-1]
	var center := last[0].lerp(last[48], .5) + Vector3.UP * .009
	var end := PackedVector3Array()
	end.resize(last.size())
	end.fill(center)
	rows.append(end)
	for row in rows:
		for point in row:
			tool.add_vertex(point)
		var n: int = row.size()
		if count:
			for j in n:
				var a := count + j
				var b := count + (j+1)%n
				for index in [a-n,a,b,b,b-n,a-n]:
					tool.add_index(index)
		count += n
	tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("297c80")
	tool.set_material(material)
	return tool.commit()
