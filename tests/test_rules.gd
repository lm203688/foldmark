extends SceneTree
## Rules, campaign, daily and save tests for Foldmark M2.
## Run: godot --headless --path . --script tests/test_rules.gd

const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Levels = preload("res://scripts/levels.gd")
const Daily = preload("res://scripts/daily.gd")
const SaveData = preload("res://scripts/save.gd")

var checks := 0
var fails := 0


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _initialize() -> void:
	_test_rules_basics()
	_test_campaign()
	_test_solver_sample()
	_test_daily()
	_test_save_migration()
	print("RULES checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _test_rules_basics() -> void:
	var s: Array = Rules.start_state(4)
	_check(s.size() == 4, "start state has 4 cells")
	_check(str(s[0]) == "[0]" and str(s[3]) == "[3]", "start stacks are single panels")
	var l1: Array = Rules.fold(s, "L", 1)
	_check(l1.size() == 3, "L1 shortens strip 4 -> 3")
	_check(str(l1[0]) == "[1, 0]", "L1 puts reversed panel 0 on top of 1, got %s" % str(l1[0]))
	_check(Rules.fold(s, "L", 3).is_empty(), "L at k=3 is illegal (left too long)")
	_check(Rules.fold(s, "R", 1).is_empty(), "R at k=1 is illegal (right too long)")
	_check(Rules.fold(s, "X", 2).is_empty(), "unknown side is illegal")
	var sides: Array = Rules.legal_sides_at(s, 2)
	_check(sides.has("L") and sides.has("R"), "equal halves allow both directions")
	var r2: Array = Rules.fold(s, "R", 2)
	_check(r2.size() == 2 and str(r2[1]) == "[1, 2]", "R2 puts reversed panel 2 on top of 1, got %s" % str(r2[1]))
	var holes: Array = [0, 1]
	_check(not Rules.solved(s, holes), "start is not solved")
	_check(Rules.solved(l1, holes), "L1 solves holes [0,1]")
	_check(Rules.cells_with_holes(l1, holes) == 1, "holes share one cell after solve")
	_check(Rules.holes_in_cell(l1[0], holes) == 2, "solved cell has both holes")
	var applied: Array = Rules.apply_moves(s, [["L", 1]])
	_check(str(applied) == str(l1), "apply_moves matches fold")
	_check(Rules.apply_moves(s, [["L", 3]]).is_empty(), "apply_moves fails on illegal move")


func _test_campaign() -> void:
	_check(Levels.count() == 90, "90 campaign levels, got %d" % Levels.count())
	_check(Levels.CHAPTERS.size() == 6, "6 chapters")
	_check(Levels.DAILY_POOL.size() == 366, "daily pool has 366 strips")
	var seen_ids: Dictionary = {}
	var seen_strips: Dictionary = {}
	var par_hist: Dictionary = {}
	var total_par := 0
	for i in range(Levels.count()):
		var lv: Dictionary = Levels.level(i)
		var id: String = String(lv["id"])
		_check(not seen_ids.has(id), "unique level id " + id)
		seen_ids[id] = true
		var strip_key: String = "%d|%s" % [int(lv["n"]), str(lv["holes"])]
		_check(not seen_strips.has(strip_key), "unique strip %s" % strip_key)
		seen_strips[strip_key] = true
		var n: int = int(lv["n"])
		var holes: Array = lv["holes"]
		_check(n >= 4 and n <= 14, "strip length 4..14 " + id)
		_check(holes.size() >= 2, "at least two holes " + id)
		_check(holes.size() < n, "holes fewer than panels " + id)
		var start: Array = Rules.start_state(n)
		_check(not Rules.solved(start, holes), "level starts unsolved " + id)
		var sol: Array = lv["solution"]
		_check(sol.size() == int(lv["par"]), "solution length equals par " + id)
		var end_state: Array = Rules.apply_moves(start, sol)
		_check(not end_state.is_empty(), "sample solution legal " + id)
		_check(Rules.solved(end_state, holes), "sample solution solves " + id)
		par_hist[int(lv["par"])] = int(par_hist.get(int(lv["par"]), 0)) + 1
		total_par += int(lv["par"])
	_check(total_par == 285, "campaign total par is 285, got %d" % total_par)
	_check(int(par_hist.get(1, 0)) == 2, "two one-fold levels")
	_check(int(par_hist.get(2, 0)) == 19, "19 two-fold levels")
	_check(int(par_hist.get(3, 0)) == 31, "31 three-fold levels")
	_check(int(par_hist.get(4, 0)) == 38, "38 four-fold levels")
	for c in range(Levels.CHAPTERS.size()):
		var ids: Array = Levels.chapter_range(c)
		_check(ids.size() == 15, "chapter %d has 15 levels" % (c + 1))
		var min_par := 99
		var max_par := 0
		for idx in ids:
			var lv: Dictionary = Levels.level(int(idx))
			_check(Levels.chapter_index_of(int(idx)) == c, "chapter index matches for %s" % lv["id"])
			min_par = mini(min_par, int(lv["par"]))
			max_par = maxi(max_par, int(lv["par"]))
		if c <= 1:
			_check(min_par <= 1 + c, "early chapters start at one or two folds")
		_check(max_par <= 4, "no level needs more than four folds")
		_check(min_par >= 1, "every chapter has at least one fold")
	_check(int(Levels.level(0)["par"]) == 1 and int(Levels.level(0)["n"]) == 4, "level 1 is the 4-panel single fold")
	_check(int(Levels.level(1)["par"]) == 2, "level 2 needs two folds")
	for i in range(Levels.DAILY_POOL.size()):
		var d: Dictionary = Levels.DAILY_POOL[i]
		var start: Array = Rules.start_state(int(d["n"]))
		var end_state: Array = Rules.apply_moves(start, d["solution"])
		_check(Rules.solved(end_state, d["holes"]), "daily pool entry %d solves" % i)
		_check((d["solution"] as Array).size() == int(d["par"]), "daily pool par matches %d" % i)


func _test_solver_sample() -> void:
	var solver = Solver.new()
	for idx in [0, 12, 30, 45, 60, 74, 89]:
		var lv: Dictionary = Levels.level(idx)
		var holes: Array = lv["holes"]
		var start: Array = Rules.start_state(int(lv["n"]))
		var res: Dictionary = solver.min_steps(start, holes)
		_check(int(res["steps"]) == int(lv["par"]), "solver par matches %s (got %d)" % [lv["id"], int(res["steps"])])
		_check(int(res["ways"]) >= 1, "solver counts shortest ways " + String(lv["id"]))
		var hint: Array = solver.best_move(start, holes)
		_check(hint.size() == 2, "hint exists " + String(lv["id"]))
		if hint.size() == 2:
			var sides: Array = Rules.legal_sides_at(start, int(hint[1]))
			_check(sides.has(String(hint[0])), "hint is legal " + String(lv["id"]))
			var nxt: Array = Rules.fold(start, String(hint[0]), int(hint[1]))
			var sub: Dictionary = solver.min_steps(nxt, holes)
			_check(int(sub["steps"]) + 1 == int(lv["par"]), "hint stays on a shortest path " + String(lv["id"]))
	solver.clear_cache()
	var r0: Dictionary = solver.min_steps(Rules.start_state(8), [0, 4, 5, 7])
	_check(int(r0["steps"]) == 3, "cache clear keeps n=8 result correct, got %d" % int(r0["steps"]))


func _test_daily() -> void:
	_check(Daily.seed_for_date("2026-12-23") == 20261223, "date seed is YYYYMMDD")
	var i1: int = Daily.index_for_seed(20261223)
	var i2: int = Daily.index_for_seed(20261223)
	_check(i1 == i2, "same seed picks the same strip")
	_check(i1 >= 0 and i1 < Levels.DAILY_POOL.size(), "daily index inside the pool")
	var lv: Dictionary = Daily.level_for_date("2026-12-23")
	_check(String(lv["id"]) == "daily-2026-12-23", "daily id carries the date")
	_check(int(lv["par"]) >= 2 and int(lv["par"]) <= 3, "daily stays in the 2-3 fold band")
	var end_state: Array = Rules.apply_moves(Rules.start_state(int(lv["n"])), lv["solution"])
	_check(Rules.solved(end_state, lv["holes"]), "today's daily strip solves")
	_check(Daily.date_shift("2026-12-31", 1) == "2027-01-01", "date shift crosses the year")
	_check(Daily.pretty_date("2026-12-23") == "23 DEC", "pretty date formatting")
	_check(Daily.countdown_text(3600 * 7 + 60 * 12) == "Next daily in 07h 12m", "countdown wording")
	var windows: Array = [[0, 99], [9000, 9099]]
	var dists: Array = []
	for w in windows:
		var counts: Dictionary = {}
		var total := 0
		for seed in range(int(w[0]), int(w[1]) + 1):
			var pick: Dictionary = Levels.DAILY_POOL[Daily.index_for_seed(seed)]
			var p: int = int(pick["par"])
			counts[p] = int(counts.get(p, 0)) + 1
			total += 1
		var pct: Dictionary = {}
		for key in counts.keys():
			pct[int(key)] = 100.0 * float(counts[key]) / float(total)
		dists.append(pct)
	var worst := 0.0
	for par in [2, 3]:
		var a: float = float((dists[0] as Dictionary).get(par, 0.0))
		var b: float = float((dists[1] as Dictionary).get(par, 0.0))
		worst = maxf(worst, absf(a - b))
	_check(worst <= 8.0, "dual seed window par gap <= 8pp, got %.1f" % worst)


func _test_save_migration() -> void:
	var path := "/tmp/foldmark_rules_save.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"version": 1,
		"last_level": 7,
		"solved": {"m0-01": {"best_folds": 1, "clean": true}},
		"hints": 3,
		"undos": 2,
		"settings": "not a dictionary",
	}))
	f.close()
	var save = SaveData.new()
	save.path = path
	save.load_or_new()
	_check(int(save.data["version"]) == 2, "v1 save migrates to version 2")
	_check(int(save.data["last_level"]) == 7, "migrated last_level kept")
	_check(save.is_solved("m0-01"), "migrated solved level kept")
	_check(save.best_folds("m0-01") == 1, "migrated best folds kept")
	_check(save.setting("sound", false), "settings fall back to defaults")
	_check(save.daily_streak() == 0, "fresh daily streak is zero")
	_check(not save.daily_done("2026-12-23"), "today is not folded yet")
	save.mark_daily("2026-12-22", 3, true)
	_check(save.daily_streak() == 1, "first daily starts a streak")
	save.mark_daily("2026-12-23", 2, true)
	_check(save.daily_streak() == 2, "consecutive daily extends the streak")
	save.mark_daily("2026-12-23", 4, false)
	_check(save.daily_streak() == 2, "replaying the same day keeps the streak")
	save.mark_daily("2026-12-26", 3, true)
	_check(save.daily_streak() == 1, "a missed day resets the streak")
	_check(save.daily_done("2026-12-26"), "daily date recorded")
	var reload = SaveData.new()
	reload.path = path
	reload.load_or_new()
	_check(reload.daily_streak() == 1, "streak survives reload")
	_check(reload.is_solved("m0-01"), "solved map survives reload")
	var bad_path := "/tmp/foldmark_rules_save_bad.json"
	var bf: FileAccess = FileAccess.open(bad_path, FileAccess.WRITE)
	bf.store_string("{not json")
	bf.close()
	var broken = SaveData.new()
	broken.path = bad_path
	broken.load_or_new()
	_check(int(broken.data["last_level"]) == 0, "corrupt save falls back to defaults")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(bad_path)