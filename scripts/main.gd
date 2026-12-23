extends Control
## Foldmark M2: 6 chapters x 15 strips, Daily Fold, undo/reset/hint, paper audio.
## Pure-draw UI at a 360x640 base so the same layout scales to iPhone and iPad.

const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Levels = preload("res://scripts/levels.gd")
const SaveData = preload("res://scripts/save.gd")
const Daily = preload("res://scripts/daily.gd")
const SoundKit = preload("res://scripts/audio.gd")

const COLOR_PAPER := Color("f4ebdd")
const COLOR_PAPER_LIGHT := Color("fff9ef")
const COLOR_PAPER_EDGE := Color("e4d6c3")
const COLOR_CREASE := Color("c9b9a3")
const COLOR_INK := Color("1c2430")
const COLOR_VERMILION := Color("d64b32")
const COLOR_INDIGO := Color("355c7d")

const X0 := 30.0
const STRIP_W := 300.0
const Y0 := 268.0
const STRIP_H := 72.0
const STRIP_CY := 304.0

enum Screen { MENU, CHAPTERS, LETTERS, PLAY }

var font_serif: Font
var font_sans: Font
var font_sans_bold: Font
var paper_tex: ImageTexture

var solver: Solver
var save_data: SaveData
var sound: Node
var levels: Array = []
var chapters: Array = []

var screen: int = Screen.MENU
var mode: String = "campaign"
var chapter_idx: int = 0
var current: Dictionary = {}

var level_idx: int = 0
var state: Array = []
var history: Array = []
var hint_move: Array = []
var is_solved: bool = false
var folds: int = 0
var undo_count: int = 0
var hint_count: int = 0

var drag_active: bool = false
var drag_k: int = -1
var drag_start: Vector2 = Vector2.ZERO
var drag_pos: Vector2 = Vector2.ZERO
var hover_k: int = -1

var toast_text: String = ""
var toast_t: float = 0.0
var anim_t: float = 0.0

var buttons: Dictionary = {}
var undo_btn: Button
var reset_btn: Button
var hint_btn: Button
var next_btn: Button

var save_path_override: String = ""
var capture_mode: bool = false
var daily_date: String = ""

var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font_serif = load("res://assets/fonts/DejaVuSerif.ttf") as Font
	font_sans = load("res://assets/fonts/DejaVuSans.ttf") as Font
	font_sans_bold = load("res://assets/fonts/DejaVuSans-Bold.ttf") as Font
	solver = Solver.new()
	levels = Levels.LEVELS
	chapters = Levels.CHAPTERS
	save_data = SaveData.new()
	if save_path_override != "":
		save_data.path = save_path_override
	save_data.load_or_new()
	sound = SoundKit.new()
	sound.set_enabled(save_data.setting("sound", true))
	add_child(sound)
	_make_paper_texture()
	_build_buttons()
	_show_menu()
	set_process(true)


func _make_paper_texture() -> void:
	var img: Image = Image.create(360, 640, false, Image.FORMAT_RGB8)
	img.fill(COLOR_PAPER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cols: Array = [Color("e8ddcc"), Color("eee4d4"), Color("faf4ea"), Color("e4d8c6")]
	for i in range(2200):
		var x: int = rng.randi_range(0, 359)
		var y: int = rng.randi_range(0, 639)
		var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
		img.set_pixel(x, y, c)
	paper_tex = ImageTexture.create_from_image(img)


func _make_style(fill: Color, border: Color, radius: int, border_w: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _make_button(id: String, label: String, rect: Rect2, primary: bool, small: bool = false) -> Button:
	var b := Button.new()
	b.text = label
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_override("font", font_sans_bold)
	b.add_theme_font_size_override("font_size", 11 if small else 12)
	var radius: int = int(rect.size.y / 2)
	if primary:
		b.add_theme_stylebox_override("normal", _make_style(COLOR_INK, COLOR_INK, radius, 1))
		b.add_theme_stylebox_override("hover", _make_style(Color("2a3443"), COLOR_INK, radius, 1))
		b.add_theme_stylebox_override("pressed", _make_style(COLOR_VERMILION, COLOR_VERMILION, radius, 1))
		b.add_theme_stylebox_override("focus", _make_style(COLOR_INK, COLOR_INK, radius, 1))
		b.add_theme_stylebox_override("disabled", _make_style(Color("8c96a1"), Color("8c96a1"), radius, 1))
		b.add_theme_color_override("font_color", COLOR_PAPER_LIGHT)
		b.add_theme_color_override("font_hover_color", COLOR_PAPER_LIGHT)
		b.add_theme_color_override("font_pressed_color", COLOR_PAPER_LIGHT)
		b.add_theme_color_override("font_focus_color", COLOR_PAPER_LIGHT)
		b.add_theme_color_override("font_disabled_color", COLOR_PAPER)
	else:
		b.add_theme_stylebox_override("normal", _make_style(Color(1, 0.976, 0.937, 0.86), COLOR_INK, radius, 1))
		b.add_theme_stylebox_override("hover", _make_style(Color(1, 0.976, 0.937, 1.0), COLOR_VERMILION, radius, 1))
		b.add_theme_stylebox_override("pressed", _make_style(Color(0.93, 0.89, 0.83, 1.0), COLOR_VERMILION, radius, 1))
		b.add_theme_stylebox_override("focus", _make_style(Color(1, 0.976, 0.937, 0.9), COLOR_INK, radius, 1))
		b.add_theme_stylebox_override("disabled", _make_style(Color(0.93, 0.89, 0.83, 0.45), COLOR_CREASE, radius, 1))
		b.add_theme_color_override("font_color", COLOR_INK)
		b.add_theme_color_override("font_hover_color", COLOR_VERMILION)
		b.add_theme_color_override("font_pressed_color", COLOR_VERMILION)
		b.add_theme_color_override("font_focus_color", COLOR_INK)
		b.add_theme_color_override("font_disabled_color", Color(0.4, 0.42, 0.45, 0.6))
	add_child(b)
	b.pressed.connect(func() -> void: _handle_button(id))
	buttons[id] = b
	return b


func _build_buttons() -> void:
	undo_btn = _make_button("undo", "Undo", Rect2(20, 556, 96, 40), false, true)
	reset_btn = _make_button("reset", "Reset", Rect2(124, 556, 80, 40), false, true)
	hint_btn = _make_button("hint", "Hint", Rect2(212, 556, 128, 40), true, true)
	next_btn = _make_button("next", "Next Fold", Rect2(96, 484, 168, 44), true, false)
	next_btn.visible = false
	# Menu cards are drawn by hand; the buttons are transparent 44pt+ hit areas.
	var continue_btn := _make_button("continue", "", Rect2(20, 190, 320, 74), false, false)
	var daily_btn := _make_button("daily", "", Rect2(20, 276, 320, 86), false, false)
	var letters_btn := _make_button("letters", "", Rect2(20, 374, 320, 64), false, false)
	for b in [continue_btn, daily_btn, letters_btn]:
		(b as Button).flat = true
		(b as Button).add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		(b as Button).add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		(b as Button).add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		(b as Button).add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_make_button("sound", "Sound on", Rect2(20, 584, 120, 32), false, true)
	_make_button("back", "Back", Rect2(20, 20, 72, 30), false, true)
	_make_button("play_back", "Letters", Rect2(20, 598, 100, 30), false, true)


func _visible_buttons(ids: Array) -> void:
	for key in buttons.keys():
		(buttons[key] as Button).visible = ids.has(key)


func _show_menu() -> void:
	screen = Screen.MENU
	_visible_buttons(["continue", "daily", "letters", "sound"])
	var sb: Button = buttons["sound"]
	sb.text = "Sound on" if save_data.setting("sound", true) else "Sound off"
	sb.add_theme_font_size_override("font_size", 11)
	sb.add_theme_stylebox_override("normal", _make_style(Color(1, 0.976, 0.937, 0.86), COLOR_INK, 16, 1))
	sb.add_theme_stylebox_override("hover", _make_style(Color(1, 0.976, 0.937, 1.0), COLOR_VERMILION, 16, 1))
	sb.add_theme_stylebox_override("pressed", _make_style(Color(0.93, 0.89, 0.83, 1.0), COLOR_VERMILION, 16, 1))
	queue_redraw()


func _show_chapters() -> void:
	screen = Screen.CHAPTERS
	_visible_buttons(["back"])
	queue_redraw()


func _show_letters(ch_idx: int) -> void:
	chapter_idx = clampi(ch_idx, 0, chapters.size() - 1)
	screen = Screen.LETTERS
	_visible_buttons(["back"])
	queue_redraw()


func _next_unsolved_index() -> int:
	for i in range(levels.size()):
		if not save_data.is_solved(String(levels[i]["id"])) and _level_unlocked(i):
			return i
	return clampi(int(save_data.data.get("last_level", 0)), 0, levels.size() - 1)


func _chapter_levels(ch_idx: int) -> Array:
	return Levels.chapter_range(ch_idx)


func _chapter_solved(ch_idx: int) -> int:
	var n := 0
	for idx in _chapter_levels(ch_idx):
		if save_data.is_solved(String(levels[int(idx)]["id"])):
			n += 1
	return n


func _chapter_unlocked(ch_idx: int) -> bool:
	if ch_idx <= 0:
		return true
	return _chapter_solved(ch_idx - 1) >= 10


func _level_unlocked(idx: int) -> bool:
	var ch: int = Levels.chapter_index_of(idx)
	if not _chapter_unlocked(ch):
		return false
	var ids: Array = _chapter_levels(ch)
	if ids.is_empty():
		return false
	if idx == int(ids[0]):
		return true
	if save_data.is_solved(String(levels[idx]["id"])):
		return true
	var pos: int = ids.find(idx)
	if pos <= 0:
		return true
	return save_data.is_solved(String(levels[int(ids[pos - 1])]["id"]))


func _continue_label() -> String:
	var idx: int = _next_unsolved_index()
	var ch: int = Levels.chapter_index_of(idx)
	var ids: Array = _chapter_levels(ch)
	var pos: int = ids.find(idx)
	return "%s · Letter %d" % [String(chapters[ch]["name"]), pos + 1]


func _start_level(idx: int, new_mode: String = "campaign") -> void:
	mode = new_mode
	level_idx = clampi(idx, 0, levels.size() - 1)
	current = levels[level_idx]
	daily_date = ""
	_load_current()
	chapter_idx = Levels.chapter_index_of(level_idx)
	screen = Screen.PLAY
	_visible_buttons(["undo", "reset", "hint", "play_back"])
	(buttons["play_back"] as Button).text = "Letters"
	next_btn.visible = false
	save_data.data["last_level"] = level_idx
	save_data.data["last_chapter"] = chapter_idx
	save_data.save()
	queue_redraw()


func _start_daily(date_iso: String = "") -> void:
	daily_date = date_iso if date_iso != "" else Daily.today()
	mode = "daily"
	current = Daily.level_for_date(daily_date)
	_load_current()
	screen = Screen.PLAY
	_visible_buttons(["undo", "reset", "hint", "play_back"])
	(buttons["play_back"] as Button).text = "Menu"
	next_btn.visible = false
	queue_redraw()


func _load_current() -> void:
	state = Rules.start_state(int(current["n"]))
	history = []
	hint_move = []
	is_solved = false
	folds = 0
	undo_count = 0
	hint_count = 0
	drag_active = false
	drag_k = -1
	hover_k = -1
	toast_text = ""
	toast_t = 0.0
	anim_t = 0.0
	if next_btn != null:
		next_btn.visible = false
	_update_buttons()
	queue_redraw()


func _holes() -> Array:
	return current["holes"]


func _update_buttons() -> void:
	if undo_btn == null:
		return
	undo_btn.disabled = history.is_empty()
	reset_btn.disabled = history.is_empty() and folds == 0 and not is_solved
	hint_btn.disabled = is_solved
	next_btn.visible = is_solved and mode == "campaign"


func _handle_button(id: String) -> void:
	match id:
		"undo":
			_undo()
		"reset":
			_reset_level()
		"hint":
			_show_hint()
		"next":
			_next_level()
		"continue":
			_start_level(_next_unsolved_index())
		"daily":
			_start_daily()
		"letters":
			_show_chapters()
		"sound":
			var on: bool = not save_data.setting("sound", true)
			save_data.set_setting("sound", on)
			sound.set_enabled(on)
			(buttons["sound"] as Button).text = "Sound on" if on else "Sound off"
			queue_redraw()
		"back":
			if screen == Screen.LETTERS:
				_show_chapters()
			else:
				_show_menu()
		"play_back":
			if mode == "daily":
				_show_menu()
			else:
				_show_letters(chapter_idx)


func _toast(text: String, duration: float = 1.6) -> void:
	toast_text = text
	toast_t = duration
	queue_redraw()


func _attempt_fold(side: String, k: int) -> bool:
	if is_solved:
		return false
	var nxt: Array = Rules.fold(state, side, k)
	if nxt.is_empty():
		_toast("That side is too long to fold.")
		return false
	history.append(Rules.copy_state(state))
	state = nxt
	folds += 1
	hint_move = []
	hover_k = -1
	drag_active = false
	sound.play("fold")
	_play_fold_anim()
	if Rules.solved(state, _holes()):
		_on_solved()
	else:
		_update_buttons()
		toast_text = ""
		toast_t = 0.0
		queue_redraw()
	return true


func _on_solved() -> void:
	is_solved = true
	var clean: bool = undo_count == 0 and hint_count == 0
	if mode == "daily":
		save_data.mark_daily(daily_date, folds, clean)
		_toast("Daily folded · %d day streak" % max(1, save_data.daily_streak()), 2.2)
	else:
		save_data.mark_solved(String(current["id"]), folds, clean)
		save_data.data["last_level"] = level_idx
		save_data.save()
		_toast("Aligned!", 1.8)
	sound.play("stamp")
	sound.play("thread")
	_update_buttons()
	queue_redraw()


func _undo() -> void:
	if history.is_empty():
		return
	state = history.pop_back()
	is_solved = false
	folds = max(0, folds - 1)
	undo_count += 1
	hint_move = []
	hover_k = -1
	save_data.data["undos"] = int(save_data.data.get("undos", 0)) + 1
	save_data.save()
	sound.play("place")
	_update_buttons()
	_toast("Unfolded.", 1.0)


func _reset_level() -> void:
	_load_current()
	sound.play("place")
	_toast("Reset.", 1.0)


func _show_hint() -> void:
	if is_solved:
		return
	var m: Array = solver.best_move(state, _holes())
	if m.size() == 2:
		hint_move = [String(m[0]), int(m[1])]
		hint_count += 1
		save_data.data["hints"] = int(save_data.data.get("hints", 0)) + 1
		save_data.save()
		_toast("Tap the glowing crease.", 1.5)
		queue_redraw()


func _next_level() -> void:
	if not is_solved or mode != "campaign":
		return
	if level_idx < levels.size() - 1 and _level_unlocked(level_idx + 1):
		_start_level(level_idx + 1)
	else:
		_show_letters(chapter_idx)


func _play_fold_anim() -> void:
	if capture_mode or not save_data.setting("motion", true):
		anim_t = 0.0
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	anim_t = 0.001
	_tween = create_tween()
	_tween.tween_method(_set_anim_t, 0.0, 1.0, 0.18)
	_tween.tween_callback(func() -> void:
		anim_t = 0.0
		queue_redraw()
	)


func _set_anim_t(v: float) -> void:
	anim_t = v
	queue_redraw()


func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t = max(0.0, toast_t - delta)
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_Z:
			if screen == Screen.PLAY:
				_undo()
		KEY_R:
			if screen == Screen.PLAY:
				_reset_level()
		KEY_H:
			if screen == Screen.PLAY:
				_show_hint()
		KEY_N:
			if screen == Screen.PLAY:
				_next_level()
		KEY_ESCAPE:
			if screen == Screen.PLAY:
				_handle_button("play_back")
			elif screen == Screen.LETTERS:
				_show_chapters()
			else:
				_show_menu()


func _panel_w() -> float:
	# The paper gets shorter as it folds, but panels widen a little on the way
	# down so the last few cells stay readable on a 360pt screen.
	var n: float = float(maxi(1, int(current["n"])))
	var cells: float = float(maxi(1, _strip_cells()))
	return (STRIP_W * pow(cells / n, 0.45)) / cells


func _strip_cells() -> int:
	return state.size() if not state.is_empty() else int(current["n"])


func _strip_w() -> float:
	return _panel_w() * float(maxi(1, _strip_cells()))


func _strip_x0() -> float:
	return (360.0 - _strip_w()) * 0.5


func _crease_x(k: int) -> float:
	return _strip_x0() + _panel_w() * float(k)


func _nearest_crease(pos: Vector2) -> int:
	if pos.y < Y0 - 26.0 or pos.y > Y0 + STRIP_H + 40.0:
		return -1
	var n: int = state.size() if not state.is_empty() else int(current["n"])
	var best := -1
	var best_d: float = maxf(12.0, _panel_w() * 0.55)
	for k in range(1, n):
		var d: float = abs(pos.x - _crease_x(k))
		if d <= best_d:
			best_d = d
			best = k
	return best


func _chapter_rows() -> Array:
	var out: Array = []
	for i in range(chapters.size()):
		out.append(Rect2(20, 170 + i * 72, 320, 64))
	return out


func _letter_tiles(ch_idx: int) -> Array:
	var out: Array = []
	var ids: Array = _chapter_levels(ch_idx)
	for i in range(ids.size()):
		var col: int = i % 5
		var row: int = i / 5
		out.append(Rect2(20 + col * 66, 176 + row * 64, 56, 52))
	return out


func _gui_input(event: InputEvent) -> void:
	if screen == Screen.MENU:
		return
	if screen == Screen.CHAPTERS or screen == Screen.LETTERS:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var pos: Vector2 = event.position
			if screen == Screen.CHAPTERS:
				var rows: Array = _chapter_rows()
				for i in range(rows.size()):
					if (rows[i] as Rect2).has_point(pos):
						if _chapter_unlocked(i):
							_show_letters(i)
						else:
							_toast("Fold 10 letters to open this chapter.", 1.6)
						return
			else:
				var ids: Array = _chapter_levels(chapter_idx)
				var tiles: Array = _letter_tiles(chapter_idx)
				for i in range(tiles.size()):
					if (tiles[i] as Rect2).has_point(pos):
						var idx: int = int(ids[i])
						if _level_unlocked(idx):
							_start_level(idx)
						else:
							_toast("Fold the letter before it first.", 1.5)
						return
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if is_solved:
					return
				var k: int = _nearest_crease(event.position)
				if k >= 0:
					drag_active = true
					drag_k = k
					drag_start = event.position
					drag_pos = event.position
					hover_k = k
					queue_redraw()
			elif drag_active:
				drag_pos = event.position
				_finish_drag()
	elif event is InputEventMouseMotion and drag_active:
		drag_pos = event.position
		queue_redraw()


func _finish_drag() -> void:
	var k: int = drag_k
	var start: Vector2 = drag_start
	var end: Vector2 = drag_pos
	drag_active = false
	drag_k = -1
	hover_k = -1
	if k < 0:
		queue_redraw()
		return
	var sides: Array = Rules.legal_sides_at(state, k)
	if sides.is_empty():
		queue_redraw()
		return
	var dx: float = end.x - start.x
	var side := ""
	if abs(dx) >= 16.0:
		var preferred: String = "L" if dx > 0.0 else "R"
		if sides.has(preferred):
			side = preferred
		else:
			_toast("That side is too long to fold.")
			queue_redraw()
			return
	else:
		if sides.size() == 1:
			side = String(sides[0])
		else:
			side = "L" if start.x < _crease_x(k) else "R"
	if side != "":
		_attempt_fold(side, k)
	queue_redraw()


func _draw() -> void:
	if paper_tex != null:
		draw_texture_rect(paper_tex, Rect2(0, 0, 360, 640), false)
	match screen:
		Screen.MENU:
			_draw_menu()
		Screen.CHAPTERS:
			_draw_chapters()
		Screen.LETTERS:
			_draw_letters()
		Screen.PLAY:
			_draw_play()
	_draw_toast()


func _draw_tracked(text: String, pos: Vector2, fnt: Font, size: int, color: Color, tracking: float) -> void:
	var x: float = pos.x
	for i in range(text.length()):
		var ch: String = text.substr(i, 1)
		draw_string(fnt, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		x += fnt.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + tracking


func _draw_pill(rect: Rect2, fill: Color, border: Color, radius: int) -> void:
	draw_style_box(_make_style(fill, border, radius, 1), rect)


func _draw_card(rect: Rect2, highlight: bool = false) -> void:
	draw_rect(Rect2(rect.position + Vector2(2, 3), rect.size), Color(0.11, 0.14, 0.19, 0.08))
	_draw_pill(rect, COLOR_PAPER_LIGHT, COLOR_VERMILION if highlight else COLOR_PAPER_EDGE, 10)


func _text_center(text: String, y: float, fnt: Font, size: int, color: Color) -> void:
	var tw: float = fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(fnt, Vector2((360.0 - tw) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_right(text: String, right_x: float, y: float, fnt: Font, size: int, color: Color) -> void:
	var tw: float = fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(fnt, Vector2(right_x - tw, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_menu() -> void:
	_draw_tracked("FOLDMARK", Vector2(26, 38), font_sans_bold, 10, COLOR_INK, 2.2)
	draw_string(font_serif, Vector2(26, 120), "Fold the strip.", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, COLOR_INK)
	draw_string(font_serif, Vector2(26, 148), "Line up every hole.", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, COLOR_INDIGO)
	draw_line(Vector2(26, 168), Vector2(86, 168), COLOR_VERMILION, 3.0)

	_draw_card(Rect2(20, 190, 320, 74), true)
	_draw_tracked("CONTINUE", Vector2(36, 214), font_sans_bold, 9, COLOR_VERMILION, 1.4)
	draw_string(font_serif, Vector2(36, 240), _continue_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, COLOR_INK)
	draw_string(font_sans, Vector2(36, 257), "%d of %d letters folded" % [save_data.solved_count(), levels.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.6))

	_draw_card(Rect2(20, 276, 320, 86))
	_draw_tracked("DAILY FOLD", Vector2(36, 300), font_sans_bold, 9, COLOR_VERMILION, 1.4)
	draw_string(font_serif, Vector2(36, 324), "One strip a day.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLOR_INK)
	var today: String = Daily.today()
	var sub: String = Daily.countdown_text(Daily.seconds_until_next_day())
	if save_data.daily_done(today):
		sub = "Folded today · " + Daily.pretty_date(today)
	draw_string(font_sans, Vector2(36, 344), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.6))
	var streak: int = save_data.daily_streak()
	draw_arc(Vector2(300, 318), 24.0, 0.0, TAU, 32, Color(COLOR_VERMILION.r, COLOR_VERMILION.g, COLOR_VERMILION.b, 0.9), 1.5, true)
	var streak_txt: String = str(streak)
	var sw: float = font_sans_bold.get_string_size(streak_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font_sans_bold, Vector2(300 - sw * 0.5, 316), streak_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLOR_VERMILION)
	var days_txt: String = "DAY" if streak == 1 else "DAYS"
	var dw: float = font_sans.get_string_size(days_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	draw_string(font_sans, Vector2(300 - dw * 0.5, 328), days_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COLOR_INDIGO)

	_draw_card(Rect2(20, 374, 320, 64))
	_draw_tracked("THE LETTERS", Vector2(36, 398), font_sans_bold, 9, COLOR_INDIGO, 1.4)
	draw_string(font_serif, Vector2(36, 422), "%d chapters · %d strips" % [chapters.size(), levels.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COLOR_INK)
	var done: float = float(save_data.solved_count()) / float(maxi(1, levels.size()))
	draw_rect(Rect2(36, 430, 288, 3), Color(0.11, 0.14, 0.19, 0.12))
	draw_rect(Rect2(36, 430, 288 * done, 3), COLOR_VERMILION)

	_draw_tracked("HOW A LETTER WORKS", Vector2(20, 470), font_sans_bold, 8, COLOR_INDIGO, 1.2)
	draw_string(font_sans, Vector2(20, 488), "1  Tap a crease to fold the shorter side.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.7))
	draw_string(font_sans, Vector2(20, 505), "2  Every hole must end in one cell.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.7))
	draw_string(font_sans, Vector2(20, 522), "3  Undo is always free. Nothing is timed.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.7))
	_text_center("No ads · No accounts · Plays offline", 552, font_sans, 9, Color(0.11, 0.14, 0.19, 0.5))
	var best: int = int((save_data.data["daily"] as Dictionary).get("best", 0))
	_text_center("Best daily streak %d" % best, 564, font_sans, 9, Color(0.11, 0.14, 0.19, 0.35))


func _draw_chapters() -> void:
	draw_string(font_serif, Vector2(26, 110), "The Letters", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_INK)
	draw_string(font_sans, Vector2(26, 132), "Six envelopes from the sewing box.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COLOR_INDIGO)
	draw_line(Vector2(26, 148), Vector2(86, 148), COLOR_VERMILION, 3.0)
	var rows: Array = _chapter_rows()
	for i in range(chapters.size()):
		var rect: Rect2 = rows[i]
		var unlocked: bool = _chapter_unlocked(i)
		_draw_card(rect, false)
		var ch: Dictionary = chapters[i]
		var solved: int = _chapter_solved(i)
		draw_string(font_serif, Vector2(rect.position.x + 14, rect.position.y + 26), String(ch["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLOR_INK if unlocked else Color(0.11, 0.14, 0.19, 0.35))
		var blurb: String = String(ch["blurb"]) if unlocked else "Fold 10 letters in the chapter before."
		draw_string(font_sans, Vector2(rect.position.x + 14, rect.position.y + 44), blurb, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.11, 0.14, 0.19, 0.55))
		var label: String = "%d/15" % solved if unlocked else "LOCKED"
		_text_right(label, rect.position.x + rect.size.x - 14, rect.position.y + 30, font_sans_bold, 10, COLOR_VERMILION if unlocked else Color(0.11, 0.14, 0.19, 0.3))
		var ratio: float = float(solved) / 15.0
		draw_rect(Rect2(rect.position.x + 14, rect.position.y + rect.size.y - 10, rect.size.x - 28, 3), Color(0.11, 0.14, 0.19, 0.1))
		draw_rect(Rect2(rect.position.x + 14, rect.position.y + rect.size.y - 10, (rect.size.x - 28) * ratio, 3), COLOR_INDIGO)


func _draw_letters() -> void:
	var ch: Dictionary = chapters[chapter_idx]
	draw_string(font_serif, Vector2(26, 110), String(ch["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_INK)
	var solved_here: int = _chapter_solved(chapter_idx)
	draw_string(font_sans, Vector2(26, 132), String(ch["blurb"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COLOR_INDIGO)
	_text_right("%d / 15 folded" % solved_here, 334, 132, font_sans_bold, 10, COLOR_VERMILION)
	draw_line(Vector2(26, 148), Vector2(86, 148), COLOR_VERMILION, 3.0)
	var ids: Array = _chapter_levels(chapter_idx)
	var tiles: Array = _letter_tiles(chapter_idx)
	for i in range(tiles.size()):
		var rect: Rect2 = tiles[i]
		var idx: int = int(ids[i])
		var lv: Dictionary = levels[idx]
		var solved: bool = save_data.is_solved(String(lv["id"]))
		var unlocked: bool = _level_unlocked(idx)
		var fill: Color = COLOR_PAPER_LIGHT if unlocked else Color(0.94, 0.9, 0.85, 0.55)
		var border: Color = COLOR_VERMILION if unlocked and not solved else COLOR_PAPER_EDGE
		_draw_pill(rect, fill, border, 8)
		var num: String = "%02d" % (i + 1)
		var nw: float = font_sans_bold.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font_sans_bold, Vector2(rect.position.x + (rect.size.x - nw) * 0.5, rect.position.y + 24), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLOR_INK if unlocked else Color(0.11, 0.14, 0.19, 0.3))
		var meta: String = "PAR %d" % int(lv["par"]) if unlocked else "—"
		var mw: float = font_sans.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(font_sans, Vector2(rect.position.x + (rect.size.x - mw) * 0.5, rect.position.y + 42), meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COLOR_INDIGO if unlocked else Color(0.11, 0.14, 0.19, 0.25))
		if solved:
			draw_circle(Vector2(rect.position.x + rect.size.x - 9, rect.position.y + 9), 4.0, COLOR_VERMILION)
	_text_center("Every strip is solvable. Nothing is timed.", 470, font_sans, 9, Color(0.11, 0.14, 0.19, 0.5))


func _draw_play() -> void:
	var pill := ""
	if mode == "daily":
		pill = "DAILY · " + Daily.pretty_date(daily_date)
	else:
		var ids: Array = _chapter_levels(chapter_idx)
		pill = "CH %d · %02d/%02d" % [chapter_idx + 1, ids.find(level_idx) + 1, ids.size()]
	_draw_tracked("FOLDMARK", Vector2(26, 38), font_sans_bold, 9, COLOR_INK, 2.0)
	var pw: float = font_sans.get_string_size(pill, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var prect := Rect2(334.0 - pw - 18.0, 22.0, pw + 18.0, 22.0)
	_draw_pill(prect, Color(1, 0.976, 0.937, 190.0 / 255.0), COLOR_CREASE, 11)
	draw_string(font_sans, Vector2(prect.position.x + 9, 37), pill, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COLOR_INDIGO)
	var chapter_name: String = "DAILY FOLD" if mode == "daily" else String(chapters[chapter_idx]["name"]).to_upper()
	_draw_tracked(chapter_name, Vector2(26, 88), font_sans_bold, 9, COLOR_INDIGO, 1.4)
	draw_string(font_serif, Vector2(26, 118), "Fold the strip.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_INK)
	draw_string(font_serif, Vector2(26, 140), "Line up every hole.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLOR_INDIGO)
	draw_line(Vector2(26, 156), Vector2(86, 156), COLOR_VERMILION, 3.0)
	if mode == "daily":
		draw_string(font_sans, Vector2(26, 176), "%d holes · %d folds is enough" % [(current["holes"] as Array).size(), int(current["par"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.55))

	var sy: float = 1.0 - 0.10 * sin(anim_t * PI)
	draw_set_transform(Vector2(0, STRIP_CY * (1.0 - sy)), 0.0, Vector2(1.0, sy))
	_draw_strip()
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1, 1))
	if is_solved:
		_draw_solved_mark()


func _draw_strip() -> void:
	var cells: int = _strip_cells()
	var cell_w: float = _panel_w()
	var x0: float = _strip_x0()
	var total_w: float = _strip_w()
	draw_rect(Rect2(x0 + 3, Y0 + 5, total_w, STRIP_H), Color(0.11, 0.14, 0.19, 0.14))
	draw_rect(Rect2(x0 + 1, Y0 + 2, total_w, STRIP_H), Color(0.11, 0.14, 0.19, 0.10))
	draw_rect(Rect2(x0, Y0, total_w, STRIP_H), COLOR_PAPER_LIGHT)
	draw_line(Vector2(x0, Y0), Vector2(x0 + total_w, Y0), COLOR_PAPER_EDGE, 1.0)
	draw_line(Vector2(x0, Y0 + STRIP_H), Vector2(x0 + total_w, Y0 + STRIP_H), COLOR_PAPER_EDGE, 3.0)
	# stacked sheets: one offset edge per extra layer, so depth is visible
	for i in range(state.size()):
		var layers: int = (state[i] as Array).size()
		if layers > 1:
			var shown: int = mini(layers - 1, 4)
			for l in range(shown):
				var lift: float = float(l + 1) * 2.5
				draw_rect(Rect2(x0 + cell_w * i + 1.5, Y0 - lift, cell_w - 3.0, STRIP_H), Color(1, 0.976, 0.937, 0.9))
				draw_line(Vector2(x0 + cell_w * i + 1.5, Y0 - lift), Vector2(x0 + cell_w * (i + 1) - 1.5, Y0 - lift), COLOR_CREASE, 1.0)
	draw_rect(Rect2(x0, Y0, total_w, STRIP_H), COLOR_INK, false, 1.2)
	for k in range(1, cells):
		var cx: float = x0 + cell_w * float(k)
		var active: bool = (hover_k == k)
		var hinted: bool = (not hint_move.is_empty() and int(hint_move[1]) == k)
		var col: Color = COLOR_VERMILION if (active or hinted) else COLOR_CREASE
		var w: float = 2.0 if (active or hinted) else 1.0
		draw_dashed_line(Vector2(cx, Y0 + 4), Vector2(cx, Y0 + STRIP_H - 4), col, w, 5.0, true)
		if active or hinted:
			draw_line(Vector2(cx, Y0 - 7), Vector2(cx, Y0 + STRIP_H + 7), Color(col.r, col.g, col.b, 0.35), 4.0)
	var holes: Array = current["holes"]
	var cy: float = Y0 + STRIP_H * 0.5
	var hole_r: float = clampf(cell_w * 0.26, 3.5, 8.0)
	for i in range(state.size()):
		var count: int = Rules.holes_in_cell(state[i], holes)
		if count <= 0:
			continue
		var hx: float = x0 + cell_w * (float(i) + 0.5)
		var r: float = hole_r + (1.5 if is_solved else 0.0)
		draw_circle(Vector2(hx, cy), r, COLOR_VERMILION)
		draw_circle(Vector2(hx, cy), maxf(1.2, r - maxf(2.0, r * 0.45)), COLOR_PAPER_LIGHT)
		if count > 1:
			draw_circle(Vector2(hx, cy), maxf(1.0, r * 0.32), COLOR_VERMILION)
	var show_k: int = -1
	var show_side := ""
	if not hint_move.is_empty():
		show_k = int(hint_move[1])
		show_side = String(hint_move[0])
	elif drag_active:
		show_k = drag_k
		var sides: Array = Rules.legal_sides_at(state, drag_k)
		if sides.size() == 1:
			show_side = String(sides[0])
		elif sides.size() == 2:
			var dx: float = drag_pos.x - drag_start.x
			if abs(dx) >= 16.0:
				show_side = "L" if dx > 0.0 else "R"
			else:
				show_side = "L" if drag_start.x < _crease_x(drag_k) else "R"
	if show_k >= 0 and show_side != "":
		_draw_fold_arrow(_crease_x(show_k), show_side)
		_draw_fold_badge(_crease_x(show_k))
	if not is_solved:
		if not (show_k >= 0 and show_side != ""):
			var tip := "Tap a crease to fold the shorter side."
			var tw: float = font_sans.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font_sans, Vector2((360.0 - tw) * 0.5, 404), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.11, 0.14, 0.19, 0.55))
		if mode == "campaign":
			_text_center("%d holes · par %d" % [(current["holes"] as Array).size(), int(current["par"])], 424, font_sans, 9, Color(0.11, 0.14, 0.19, 0.4))
	else:
		var folds_word: String = "fold" if folds == 1 else "folds"
		_text_center("Par %d  ·  %d %s" % [int(current["par"]), folds, folds_word], 404, font_sans, 11, COLOR_INDIGO)
		if mode == "daily":
			_text_center("%d day streak" % max(1, save_data.daily_streak()), 424, font_sans, 10, COLOR_VERMILION)


func _draw_fold_arrow(cx: float, side: String) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var steps := 14
	var half := 24.0
	var base_y: float = Y0 + STRIP_H + 12.0
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var x: float = cx - half + 2.0 * half * t
		if side == "R":
			x = cx + half - 2.0 * half * t
		var y: float = base_y + 11.0 * sin(t * PI)
		pts.append(Vector2(x, y))
	draw_polyline(pts, COLOR_VERMILION, 2.0, true)
	var tip: Vector2 = pts[pts.size() - 1]
	var prev: Vector2 = pts[pts.size() - 2]
	var dir: Vector2 = (tip - prev).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([
		tip + dir * 2.0,
		tip - dir * 8.0 + perp * 4.5,
		tip - dir * 8.0 - perp * 4.5,
	])
	draw_colored_polygon(head, COLOR_VERMILION)


func _draw_fold_badge(cx: float) -> void:
	var label := "TAP TO FOLD"
	var fsize := 10
	var tw: float = font_sans_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var rect := Rect2(clampf(cx - tw * 0.5 - 9.0, 6.0, 354.0 - tw - 18.0), Y0 + STRIP_H + 42.0, tw + 18.0, 22.0)
	_draw_pill(rect, COLOR_VERMILION, COLOR_VERMILION, 11)
	draw_string(font_sans_bold, Vector2(rect.position.x + 9, rect.position.y + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, COLOR_PAPER_LIGHT)


func _draw_solved_mark() -> void:
	var hole_cell := -1
	for i in range(state.size()):
		if Rules.holes_in_cell(state[i], current["holes"]) > 0:
			hole_cell = i
			break
	if hole_cell >= 0:
		var hx: float = _strip_x0() + _panel_w() * (float(hole_cell) + 0.5)
		var hy: float = Y0 + STRIP_H * 0.5
		draw_line(Vector2(hx, hy), Vector2(hx + 26, hy - 38), COLOR_VERMILION, 2.2, true)
		draw_arc(Vector2(hx + 29, hy - 44), 7.0, 0.0, TAU, 20, COLOR_VERMILION, 2.0, true)
	var center := Vector2(282, 122)
	draw_arc(center, 31.0, 0.0, TAU, 40, Color(COLOR_VERMILION.r, COLOR_VERMILION.g, COLOR_VERMILION.b, 0.85), 2.0, true)
	draw_arc(center, 26.0, 0.0, TAU, 40, Color(COLOR_VERMILION.r, COLOR_VERMILION.g, COLOR_VERMILION.b, 0.35), 1.0, true)
	var txt := "ALIGNED"
	var tw: float = font_sans_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(font_sans_bold, Vector2(center.x - tw * 0.5, center.y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COLOR_VERMILION)
	var sub: String = "DAILY" if mode == "daily" else ("1 FOLD" if folds == 1 else "%d FOLDS" % folds)
	var tw2: float = font_sans.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	draw_string(font_sans, Vector2(center.x - tw2 * 0.5, center.y + 13), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COLOR_INDIGO)


func _draw_toast() -> void:
	if toast_t <= 0.0 or toast_text == "":
		return
	var alpha: float = clampf(toast_t / 0.35, 0.0, 1.0)
	var col := Color(0.11, 0.14, 0.19, alpha)
	var tw: float = font_sans_bold.get_string_size(toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var ty: float = 466.0 if (screen == Screen.PLAY and is_solved) else 522.0
	draw_string(font_sans_bold, Vector2((360.0 - tw) * 0.5, ty), toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)