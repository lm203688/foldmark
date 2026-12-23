extends SceneTree
## End-to-end UI smoke test for Foldmark M2 (menu -> chapters -> play -> daily).
## Run under xvfb: xvfb-run -a godot --path . --resolution 360x640 --script tests/smoke_ui.gd

const Rules = preload("res://scripts/rules.gd")
const Levels = preload("res://scripts/levels.gd")

var main: Control
var checks := 0
var fails := 0
var save_path := "/tmp/foldmark_smoke_save.json"


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _press(id: String) -> void:
	_check(main.buttons.has(id), "button present: " + id)
	main._handle_button(id)


func _mouse(pos: Vector2, down: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = pos
	return ev


func _drag_crease(k: int, dx: float) -> void:
	var y: float = main.Y0 + main.STRIP_H * 0.5
	var x: float = main._crease_x(k)
	main._gui_input(_mouse(Vector2(x, y), true))
	var move := InputEventMouseMotion.new()
	move.position = Vector2(x + dx, y)
	main._gui_input(move)
	main._gui_input(_mouse(Vector2(x + dx, y), false))


func _solve_current() -> int:
	var steps: Array = (main.current["solution"] as Array)
	for m in steps:
		if main.is_solved:
			break
		main._attempt_fold(String(m[0]), int(m[1]))
	return steps.size()


func _click(pos: Vector2) -> void:
	main._gui_input(_mouse(pos, true))
	main._gui_input(_mouse(pos, false))


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var scene: PackedScene = load("res://scenes/Foldmark.tscn")
	main = scene.instantiate()
	main.save_path_override = save_path
	main.capture_mode = true
	root.add_child(main)
	await _frames(4)

	# 1. boot into the menu
	_check(main.screen == main.Screen.MENU, "boots into the menu")
	_check((main.buttons["continue"] as Button).visible, "continue card is tappable")
	_check((main.buttons["daily"] as Button).visible, "daily card is tappable")
	_check((main.buttons["letters"] as Button).visible, "letters card is tappable")
	_check((main.buttons["sound"] as Button).visible, "sound toggle present")
	_check(main._continue_label().find("First Letters") >= 0, "continue points at chapter 1")
	_check(main.sound.has_sound("fold") and main.sound.has_sound("stamp"), "paper sounds loaded")

	# 2. continue -> level 1
	_press("continue")
	await _frames(2)
	_check(main.screen == main.Screen.PLAY, "continue opens the play screen")
	_check(main.level_idx == 0, "continue opens level 1")
	_check(main.state.size() == 4, "level 1 starts with 4 cells")
	_check(main.buttons.has("undo") and main.buttons.has("reset") and main.buttons.has("hint"), "play buttons exist")
	_check(not main.next_btn.visible, "next button hidden before solve")
	_check(main.undo_btn.disabled, "undo disabled at start")

	# 3. real mouse drag folds the shorter side and solves level 1
	_drag_crease(1, 30.0)
	await _frames(2)
	_check(main.is_solved, "dragging crease 1 solves level 1")
	_check(main.folds == 1, "level 1 takes one fold")
	_check(main.next_btn.visible, "next button appears after solve")
	_check(main.save_data.is_solved(String(Levels.level(0)["id"])), "level 1 saved as solved")

	# 4. next -> level 2, hint and reset
	_press("next")
	await _frames(2)
	_check(main.level_idx == 1, "next moves to level 2")
	_check(not main.is_solved, "level 2 starts unsolved")
	_press("hint")
	_check(main.hint_move.size() == 2, "hint picks a crease")
	_check(main.hint_count == 1, "hint counter increments")
	var hinted_k: int = int(main.hint_move[1])
	_check(int(main.hint_move[1]) >= 1 and hinted_k < int(main.current["n"]), "hint crease is inside the strip")
	_press("reset")
	_check(main.hint_move.is_empty(), "reset clears the hint")
	_check(main.folds == 0, "reset clears folds")

	# 5. level 2 through the stored shortest path
	_solve_current()
	_check(main.is_solved, "level 2 solves through its shortest path")
	_check(main.folds == int(main.current["par"]), "level 2 folds equal par")

	# 6. undo restores the unsolved state (L at crease 1 is always legal)
	main._start_level(2)
	var before: String = str(main.state)
	_drag_crease(1, 30.0)
	_check(main.history.size() == 1, "a legal fold was recorded")
	_check(not main.is_solved or main.folds == 1, "fold applied on level 3")
	_press("undo")
	_check(str(main.state) == before, "undo restores the exact previous state")
	_check(main.folds == 0, "undo decrements the fold count")

	# 7. an over-long side is refused with a message
	main._start_level(0)
	main._attempt_fold("R", 1)
	_check(main.toast_text.find("too long") >= 0, "over-long fold explains itself")
	_check(main.folds == 0, "illegal fold does not count")

	# 8. mid-campaign level (chapter 4, four folds, 12 panels)
	var ch4_ids: Array = Levels.chapter_range(3)
	main._start_level(int(ch4_ids[7]))
	_check(main.state.size() == int(main.current["n"]), "mid level builds its strip")
	_check(main.state.size() >= 10, "chapter 4 strips are ten panels or longer")
	_solve_current()
	_check(main.is_solved, "chapter 4 level solves")
	_check(main.folds == 4, "chapter 4 level needs four folds")

	# 9. last level (14 panels) solves and stays readable
	main._start_level(89)
	_check(main.state.size() == 14, "last level has 14 panels")
	_check(main._panel_w() < 25.0, "14 panels still fit the 300pt strip")
	_press("hint")
	_check(main.hint_move.size() == 2, "hint works on the longest strip")
	main.hint_move = []
	_solve_current()
	_check(main.is_solved, "last level solves")
	_check(main.save_data.is_solved(String(Levels.level(89)["id"])), "last level saved")

	# 10. chapters screen: locked chapters refuse, unlocked ones open
	main._show_chapters()
	_check(main.screen == main.Screen.CHAPTERS, "chapters screen opens")
	_check(main._chapter_unlocked(0), "chapter 1 unlocked")
	_check(not main._chapter_unlocked(3), "chapter 4 stays locked with few solves")
	var rows: Array = main._chapter_rows()
	_click((rows[3] as Rect2).get_center())
	_check(main.screen == main.Screen.CHAPTERS, "tapping a locked chapter does not open it")
	_check(main.toast_text.find("Fold 10 letters") >= 0, "locked chapter explains the gate")
	_click((rows[0] as Rect2).get_center())
	await _frames(2)
	_check(main.screen == main.Screen.LETTERS, "tapping chapter 1 opens its letters")
	_check(main._level_unlocked(0), "letter 1 unlocked")
	_check(main._level_unlocked(2), "letter 3 unlocked after the first two")
	_check(not main._level_unlocked(4), "letter 5 still locked")
	var tiles: Array = main._letter_tiles(0)
	_click((tiles[0] as Rect2).get_center())
	await _frames(2)
	_check(main.screen == main.Screen.PLAY, "tapping a letter tile starts the level")
	_check(main.level_idx == 0, "letter tile 1 opens level 1")

	# 11. daily fold: deterministic strip, streak and save
	main._start_daily("2026-12-23")
	await _frames(2)
	_check(main.mode == "daily", "daily mode active")
	_check(String(main.current["id"]) == "daily-2026-12-23", "daily strip id carries the date")
	_check(not main.next_btn.visible, "daily has no next button")
	_check(not main.save_data.daily_done("2026-12-23"), "daily not marked before folding")
	_solve_current()
	_check(main.is_solved, "daily strip solves")
	_check(main.save_data.daily_done("2026-12-23"), "daily marked as folded")
	_check(main.save_data.daily_streak() == 1, "first daily sets streak 1")
	_check(main.toast_text.find("Daily folded") >= 0, "daily toast reports the streak")
	main._handle_button("play_back")
	_check(main.screen == main.Screen.MENU, "daily back returns to the menu")

	# 12. sound toggle persists
	var was_on: bool = main.save_data.setting("sound", true)
	_press("sound")
	_check(main.save_data.setting("sound", true) != was_on, "sound toggle flips the setting")
	_check(main.sound.enabled == main.save_data.setting("sound", true), "audio follows the setting")
	_press("sound")
	_check(main.save_data.setting("sound", true) == was_on, "sound toggle flips back")

	# 13. save file shape
	var f: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	_check(f != null, "save file written")
	if f != null:
		var txt: String = f.get_as_text()
		f.close()
		var parsed: Variant = JSON.parse_string(txt)
		_check(typeof(parsed) == TYPE_DICTIONARY, "save file is valid JSON")
		if typeof(parsed) == TYPE_DICTIONARY:
			var d: Dictionary = parsed
			_check(int(d.get("version", 0)) == 2, "save version is 2")
			_check((d.get("solved", {}) as Dictionary).size() >= 4, "several letters saved as folded")
			_check((d.get("daily", {}) as Dictionary).has("streak"), "daily block present")

	# 14. reset restores a solved level to its start
	main._start_level(0)
	_drag_crease(1, 30.0)
	_check(main.is_solved, "level 1 solves again")
	_press("reset")
	_check(not main.is_solved, "reset clears the solved flag")
	_check(main.folds == 0, "reset clears the fold count")

	print("SMOKE checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)