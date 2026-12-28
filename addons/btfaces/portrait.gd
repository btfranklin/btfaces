extends MeshInstance3D
## A head with optional, independently visible attachment meshes.

var _layers := {}
var _enabled := {}
var _grooming := true
var _skin: ShaderMaterial


func _init(head: ArrayMesh, layers: Dictionary) -> void:
	mesh = head
	_skin = head.surface_get_material(head.surface_find_by_name("Skin"))
	for key in layers:
		var layer := MeshInstance3D.new()
		layer.name = key
		layer.mesh = layers[key]
		add_child(layer)
		_layers[key] = layer
		set_layer(key, true)


## Restore each layer's own setting after inspecting the bare head.
func set_grooming(enabled: bool) -> void:
	_grooming = enabled
	for key in _layers:
		set_layer(key, _enabled[key])


func set_layer(layer: String, enabled: bool) -> void:
	if not _layers.has(layer):
		return
	_enabled[layer] = enabled
	_layers[layer].visible = _grooming and enabled
	if layer == "brows":
		_skin.set_shader_parameter("drawn_brow", .12 if _grooming and enabled else 1.0)
