extends RefCounted
## Optics determine the size and construction of the case around them.
const Motion := preload("articulation.gd")
enum Layout {
	GENERATED = -1, CYCLOPS, CLUSTER, SCANNER, BINOCULAR, DOME,
	HAMMERHEAD, GYROSCOPE, PERISCOPE, RESONATOR, SENTINEL,
}
const ASSEMBLIES := {
	Layout.CYCLOPS: preload("cyclops.gd"),
	Layout.CLUSTER: preload("cluster.gd"),
	Layout.SCANNER: preload("scanner.gd"),
	Layout.BINOCULAR: preload("binocular.gd"),
	Layout.DOME: preload("dome.gd"),
	Layout.HAMMERHEAD: preload("hammerhead.gd"),
	Layout.GYROSCOPE: preload("gyroscope.gd"),
	Layout.PERISCOPE: preload("periscope.gd"),
	Layout.RESONATOR: preload("resonator.gd"),
	Layout.SENTINEL: preload("sentinel.gd"),
}


static func resolve_layout(person: Seedpath.Seed, layout: Layout) -> Layout:
	if layout == Layout.GENERATED:
		layout = person.child("robot", "layout").random().below(Layout.size() - 1) as Layout
	return layout


static func build(person: Seedpath.Seed, layout: Layout) -> Motion:
	layout = resolve_layout(person, layout)
	var parts = ASSEMBLIES[layout].new()
	parts.configure(person)
	parts.assemble()
	var result: Motion = parts.head
	result.name = "Robot"
	result.mesh = parts.mesh()
	result.finish()
	result.mesh.resource_name = Layout.find_key(layout).to_pascal_case()
	return result
