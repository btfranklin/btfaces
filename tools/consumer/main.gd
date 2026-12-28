extends Node3D


func _ready() -> void:
	var person := Seedpath.create(42).child("person", "captain")
	var faces := BTFaces.new()
	var edits := BTFaces.Controls.new()
	edits.age_years = 73
	edits.asymmetry = .85
	var traits := faces.get_traits(person, edits)
	if traits.age_years != 73 or traits.asymmetry != .85:
		get_tree().quit(1)
		return
	var head := faces.generate(person, edits)
	if not head:
		get_tree().quit(1)
		return
	add_child(head)
	var mesh := head.mesh
	if not mesh is ArrayMesh or mesh.get_surface_count() == 0:
		get_tree().quit(1)
		return

	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if points.is_empty() or indices.is_empty() or indices.size() % 3 != 0:
			get_tree().quit(1)
			return
		digest.update(points.to_byte_array())
		digest.update(indices.to_byte_array())
	print("BTFaces mesh ", digest.finish().hex_encode())
	get_tree().quit()
