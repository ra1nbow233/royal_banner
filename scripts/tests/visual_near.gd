extends SceneTree
const Trial := preload("res://scripts/battle/drill.gd")
const SAMPLE_FRAMES := 120


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var trial := preload("res://scenes/border_trial.tscn").instantiate() as Trial
	root.add_child(trial)
	current_scene = trial
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	trial.apply_scenario(2, 200, false)
	for person in trial.registry.all():
		trial.selected[person.id] = true
	trial.issue_move(Vector2i(13, 9))
	await process_frame
	var frames: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in range(SAMPLE_FRAMES):
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	var sum := 0.0
	for ms in frames:
		sum += ms
	frames.sort()
	print("NEAR %dx%d: %.1f FPS · p95 %.1f ms · %d queued" % [
		root.size.x, root.size.y, 1000.0 * SAMPLE_FRAMES / sum, frames[ceili(0.95 * SAMPLE_FRAMES) - 1], trial.navigation.pending_count()])
	quit()
