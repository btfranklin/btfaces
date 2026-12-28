extends SceneTree
## Compare a fixed loading batch, including staged main-thread work and
## the optional private vertex worker. Timings are observational.

var people := Seedpath.create(2857927792).child("person")
var faces: BTFaces


func _initialize() -> void:
	var start := Time.get_ticks_usec()
	faces = BTFaces.new()
	var person := people.child("port/00")
	var init := Time.get_ticks_usec() - start
	var cache := BTFaces.PortraitCache.new(4)
	start = Time.get_ticks_usec()
	var head := faces.generate_portrait(person, null, 2, cache)
	print("Init %.3f ms, cold low %.3f ms" % [init / 1000., (Time.get_ticks_usec() - start) / 1000.])
	head.free()
	for background in [false, true]:
		_batch(background)
	var hits := []
	var misses := []
	for i in 12:
		var other := people.child("port/%02d" % i)
		start = Time.get_ticks_usec()
		head = faces.generate_portrait(other, null, 1, cache)
		misses.append(Time.get_ticks_usec() - start)
		head.free()
		start = Time.get_ticks_usec()
		head = faces.generate_portrait(other, null, 1, cache)
		hits.append(Time.get_ticks_usec() - start)
		head.free()
	misses.sort()
	hits.sort()
	print("Median medium miss %.3f ms, hit %.3f ms, cache size %d" % [
			(misses[5] + misses[6]) / 2000., (hits[5] + hits[6]) / 2000., cache.size()])
	for cycle in 3:
		for i in range(8, 12):
			head = faces.generate_portrait(people.child("port/%02d" % i), null, 1, cache)
			head.sample_at(cycle + i * .2)
			head.free()
		print("Warm batch ", cycle, " static bytes ", OS.get_static_memory_usage())
	cache.clear()
	print("After clearing ", OS.get_static_memory_usage(), " peak ", OS.get_static_memory_peak_usage())
	quit()


func _batch(background: bool) -> void:
	var cache := BTFaces.PortraitCache.new(4)
	var start := Time.get_ticks_usec()
	var worst := 0
	var jobs := []
	for i in 4:
		jobs.append(faces.prepare(cache, people.child("port/%02d" % i), null, 2, background))
	while jobs:
		var progressed := false
		for job in jobs.duplicate():
			var tick := Time.get_ticks_usec()
			var phase: int = job._stage
			if job.advance():
				jobs.erase(job)
			worst = maxi(worst, Time.get_ticks_usec() - tick)
			progressed = progressed or phase != job._stage
		if not progressed:
			OS.delay_msec(1)
	print("Four low portraits, worker %s, %.3f ms total, %.3f ms worst stage" % [
			background, (Time.get_ticks_usec() - start) / 1000., worst / 1000.])
