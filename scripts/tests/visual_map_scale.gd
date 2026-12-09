extends SceneTree

const Trial := preload("res://scripts/battle/drill.gd")
const SAMPLE_FRAMES := 180


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var trial := preload("res://scenes/border_trial.tscn").instantiate() as Trial
	root.add_child(trial)
	current_scene = trial
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var output := "build/map-scale-%dx%d" % [root.size.x, root.size.y]
	var deployed := trial.apply_scenario(2, 200, true)
	if not deployed:
		quit(1)
		return
	_overview()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture.save_png(output + "-large.png") != OK:
		quit(1)
		return

	await process_frame
	trial.apply_scenario(3, 200, false)
	_overview()
	for person in trial.registry.all():
		trial.selected[person.id] = true
	trial.issue_move(trial.layout.muster.get_center())
	await process_frame
	var frames: Array[float] = []
	var last := Time.get_ticks_usec()
	for frame in range(SAMPLE_FRAMES):
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	var total := 0.0
	for milliseconds in frames:
		total += milliseconds
	frames.sort()
	var p95 := frames[ceili(0.95 * SAMPLE_FRAMES) - 1]
	print("XL %dx%d: %d units, %d frames, %.1f FPS, p95 %.1f ms, %d pending" %
		[root.size.x, root.size.y, trial.registry.count(), frames.size(),
		1000.0 * frames.size() / total, p95, trial.navigation.pending_count()])
	await RenderingServer.frame_post_draw
	capture = root.get_texture().get_image()
	quit(0 if capture.save_png(output + "-xl.png") == OK else 1)


func _overview() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	root.push_input(key, true)
