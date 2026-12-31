extends SceneTree
## Paired samples for triangle, cross-section and landmark measurements.
func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0].path_join("tissue")
	assert(DirAccess.make_dir_recursive_absolute(out) == OK)
	var people := Seedpath.create(2857927792).child("person")
	var faces := BTFaces.new()
	for i in 125:
		var key := "port/%02d" % i if i < 25 else "check/%03d" % (i - 25)
		var person := people.child(key)
		var file := FileAccess.open(out.path_join(key.replace("/", "-") + ".bin"), FileAccess.WRITE)
		# Adult reference, matched off/on, then full progression with zero,
		# negative, positive and mixed weights at the same age.
		for k in 7:
			var edits := BTFaces.Controls.new()
			edits.age_years = 35. if k == 0 else 85.
			if k >= 3:
				for name in BTFaces.AGING_REGIONS:
					edits.set(name + "_onset", 35.)
					edits.set(name + "_duration", 25.)
					edits.set(name + "_strength", 1.)
			if k != 2:
				for j in BTFaces.VOLUME_REGIONS.size():
					var region: String = BTFaces.VOLUME_REGIONS[j]
					var mixed := 1. if (i + 1) & (1 << (j % 7)) else -1.
					edits.set(region, [0., 0., 0., 0., -1., 1., mixed][k])
			var points := faces.generate_vertices(person, edits)
			file.store_buffer(points.slice(0, 17039).to_byte_array())
		file.close()
		print(key)
	quit()
