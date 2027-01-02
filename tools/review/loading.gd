extends SceneTree
## Compare a fixed loading batch, including staged main-thread work and
## the optional background geometry worker. Timings are observational.

var people := Seedpath.create(2857927792).child("person")
var faces: BTFaces


func _initialize() -> void:
	var start := Time.get_ticks_usec()
	faces = BTFaces.new()
	if "--levels" in OS.get_cmdline_user_args():
		_levels()
		quit()
		return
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


# The discarded first row warms shared tables for this level. Include a
# mixture of shaved and bearded faces and a new cache for every subject.
func _levels() -> void:
	const CUTS := ["straight", "crew", "wavy", "braid", "bob", "curly",
			"half_up", "locs", "crop", "high_tail", "layered", "twists"]
	print("level,subject,cut,elapsed_us,main_us,longest_call_us,hit_us,pose_us,air_us,second_level_us")
	for level in [2, 0, 1, 3]:
		for i in range(-1, CUTS.size()):
			var edits := BTFaces.Controls.new()
			var cut: String = CUTS[i]
			edits.hair_style = cut
			edits.hair_length = BTFaces.Hairstyles.LENGTH[cut] + .07
			edits.beard_style = "full" if i % 2 else "clean"
			edits.beard_density = .75
			var identity := faces.resolve(people.child("port/%02d" % (i + 1)), edits)
			var cache := BTFaces.PortraitCache.new(2)
			var start := Time.get_ticks_usec()
			var job := faces.prepare_resolved(cache, identity, level)
			var worst := Time.get_ticks_usec() - start
			var main := worst
			while true:
				var tick := Time.get_ticks_usec()
				var done := job.advance()
				var dt := Time.get_ticks_usec() - tick
				main += dt
				worst = maxi(worst, dt)
				if done:
					break
				OS.delay_usec(250)
			var elapsed := Time.get_ticks_usec() - start
			start = Time.get_ticks_usec()
			var portrait := faces.generate_resolved(identity, level, cache) as BTFaces.Portrait
			var hit := Time.get_ticks_usec() - start
			portrait.sample_at(.2)
			start = Time.get_ticks_usec()
			for j in 300:
				portrait.sample_at(j / 60.)
			var motion := (Time.get_ticks_usec() - start) / 300.
			start = Time.get_ticks_usec()
			for j in 300:
				portrait.sample_hair_motion({"wind": Vector3(1, 1, 2), "time": j / 60.})
			var wind := (Time.get_ticks_usec() - start) / 300.
			portrait.free()
			start = Time.get_ticks_usec()
			faces.prewarm_resolved(cache, identity, 3 if level != 3 else 2)
			var cross := Time.get_ticks_usec() - start
			if i >= 0:
				print("%d,%d,%s,%d,%d,%d,%d,%.3f,%.3f,%d" % [
						level, i, cut, elapsed, main, worst, hit, motion, wind, cross])
