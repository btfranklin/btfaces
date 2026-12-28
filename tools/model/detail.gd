extends SceneTree
## Round-trip the licensed reference through compile_detail.py. No seeded
## identity, generated expression or texture is part of a detail map.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var model := BTFaces.Model.new()
	if args.size() != 2 or not model.decode(load("res://addons/btfaces/data/head.res")):
		quit(1)
		return
	if args[0] == "extract":
		var file := FileAccess.open(args[1], FileAccess.WRITE)
		var geometry := BTFaces.Surfaces.new(model, BTFaces.Lids.new(model))
		file.store_buffer(model.rest.to_byte_array())
		for rim in BTFaces.Lids.RIMS:
			file.store_buffer(PackedInt32Array(rim).to_byte_array())
		for surface in geometry.surfaces:
			for values in [surface.source, surface.indices]:
				file.store_32(values.size())
				file.store_buffer(values.to_byte_array())
		quit(file.get_error())
		return
	var file := FileAccess.open(args[1], FileAccess.READ)
	var data := Resource.new()
	data.set_meta("notice", model.notice)
	for level in range(1, 4):
		var maps := []
		for surface in 5:
			var kept := file.get_buffer(4 * file.get_32()).to_int32_array()
			var indices := file.get_buffer(4 * file.get_32()).to_int32_array()
			maps.append([kept, indices])
		data.set_meta("level_%d" % level, maps)
	quit(ResourceSaver.save(data, "res://addons/btfaces/data/detail.res", ResourceSaver.FLAG_COMPRESS))
