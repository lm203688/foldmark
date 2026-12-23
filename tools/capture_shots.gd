extends SceneTree
## Deterministic screenshot driver for Foldmark M2.
## Run: xvfb-run -a godot --path . --resolution 360x640 --script tools/capture_shots.gd

const Levels = preload("res://scripts/levels.gd")
const Daily = preload("res://scripts/daily.gd")

var main: Control
var out_dir := ""
var shot_count := 0
var image_fails := 0
var save_path := "/tmp/foldmark_capture_save.json"


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _image_stats(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var seen: Dictionary = {}
	var sum := 0.0
	var sum2 := 0.0
	var n := 0
	for y in range(0, h, 8):
		for x in range(0, w, 8):
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum += l
			sum2 += l * l
			n += 1
			seen["%d_%d_%d" % [int(c.r * 12.0), int(c.g * 12.0), int(c.b * 12.0)]] = true
	var mean: float = sum / float(maxi(1, n))
	var variance: float = maxf(0.0, sum2 / float(maxi(1, n)) - mean * mean)
	return {"mean": mean, "stdev": sqrt(variance), "colors": seen.size()}


func _shot(filename: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_root().get_texture().get_image()
	if img.get_width() != 360 or img.get_height() != 640:
		image_fails += 1
		print("IMAGE_FAIL %s wrong size %dx%d" % [filename, img.get_width(), img.get_height()])
	var st: Dictionary = _image_stats(img)
	if float(st["stdev"]) < 0.02 or int(st["colors"]) < 20 or float(st["mean"]) < 0.05 or float(st["mean"]) > 0.95:
		image_fails += 1
		print("IMAGE_FAIL %s looks blank/flat: %s" % [filename, str(st)])
	var path: String = out_dir.path_join(filename)
	var err: int = img.save_png(path)
	if err != OK:
		image_fails += 1
		push_error("failed to save " + path)
	else:
		shot_count += 1
		print("shot ", filename, " ", img.get_width(), "x", img.get_height(), " colors=", int(st["colors"]))


func _solve_current() -> void:
	for m in (main.current["solution"] as Array):
		if main.is_solved:
			break
		main._attempt_fold(String(m[0]), int(m[1]))


func _run() -> void:
	out_dir = OS.get_environment("FOLDMARK_SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var scene: PackedScene = load("res://scenes/Foldmark.tscn")
	main = scene.instantiate()
	main.save_path_override = save_path
	main.capture_mode = true
	root.add_child(main)
	await _frames(4)

	# A little progress so the menu and chapter list look lived-in.
	for i in [0, 1, 2, 3]:
		main._start_level(i)
		_solve_current()
	main.toast_t = 0.0

	# 01: menu
	main._show_menu()
	main.toast_t = 0.0
	await _shot("01_menu.png")

	# 02: chapter list
	main._show_chapters()
	main.toast_t = 0.0
	await _shot("02_chapters.png")

	# 03: chapter 1 letter grid
	main._show_letters(0)
	main.toast_t = 0.0
	await _shot("03_letters.png")

	# 04: first strip, untouched
	main._start_level(0)
	main.toast_t = 0.0
	await _shot("04_level01.png")

	# 05: hint on a three-fold strip
	main._start_level(30)
	main._show_hint()
	main.toast_t = 0.0
	await _shot("05_hint.png")

	# 06: mid-fold stack in chapter 4 (12 panels)
	var ch4: Array = Levels.chapter_range(3)
	main._start_level(int(ch4[7]))
	var steps: Array = (main.current["solution"] as Array)
	if steps.size() >= 2:
		main._attempt_fold(String(steps[0][0]), int(steps[0][1]))
		main._attempt_fold(String(steps[1][0]), int(steps[1][1]))
	main.toast_t = 0.0
	await _shot("06_long_strip_mid.png")

	# 07: solved with thread and stamp
	main._start_level(0)
	_solve_current()
	await _shot("07_solved.png")

	# 08: longest strip solved (14 panels, four folds)
	main._start_level(89)
	_solve_current()
	await _shot("08_longest_solved.png")

	# 09: daily fold, solved today
	main._start_daily("2026-12-23")
	_solve_current()
	await _shot("09_daily_solved.png")

	# 10: menu again with streak and progress
	main._show_menu()
	main.toast_t = 0.0
	await _shot("10_menu_progress.png")

	print("CAPTURE shots=%d image_fails=%d" % [shot_count, image_fails])
	quit(1 if image_fails > 0 else 0)