extends SceneTree
## Put the compiler output into a built-in resource that follows Godot exports.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Supply the directory containing shape.bin, landmarks.json and faces.txt.")
		quit(1)
		return
	var data := Resource.new()
	for key in ["shape", "landmarks", "faces"]:
		var extension := {"shape": ".bin", "landmarks": ".json", "faces": ".txt"}
		var bytes := FileAccess.get_file_as_bytes(args[0].path_join(key + extension[key]))
		if bytes.is_empty():
			quit(1)
			return
		data.set_meta(key, bytes)
	var notice := ""
	for file in ["LICENSE", "ICT-LICENSE.txt", "ICT-CREDITS.txt"]:
		notice += FileAccess.get_file_as_string("res://addons/btfaces/" + file) + "\n"
	data.set_meta("notice", notice)
	var error := ResourceSaver.save(data, "res://addons/btfaces/data/head.res", ResourceSaver.FLAG_COMPRESS)
	quit(error)
