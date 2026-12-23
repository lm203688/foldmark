extends RefCounted
## Local-only save for Foldmark M2. No account, network, or tracking.
## v1 saves are migrated in place; every field is re-validated on load.

var path: String = "user://foldmark_save.json"
var data: Dictionary = {}

const VERSION := 2


func _default_data() -> Dictionary:
	return {
		"version": VERSION,
		"last_level": 0,
		"last_chapter": 0,
		"solved": {},
		"daily": {"last": "", "streak": 0, "best": 0, "dates": {}},
		"settings": {"sound": true, "motion": true},
		"hints": 0,
		"undos": 0,
	}


func _normalise(raw: Dictionary) -> Dictionary:
	var out: Dictionary = _default_data()
	out["last_level"] = clampi(int(raw.get("last_level", 0)), 0, 89)
	out["last_chapter"] = clampi(int(raw.get("last_chapter", 0)), 0, 5)

	var solved: Dictionary = {}
	var raw_solved: Variant = raw.get("solved", {})
	if typeof(raw_solved) == TYPE_DICTIONARY:
		for key in (raw_solved as Dictionary).keys():
			var entry: Variant = (raw_solved as Dictionary)[key]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var folds: int = clampi(int((entry as Dictionary).get("best_folds", 0)), 1, 32)
			solved[String(key)] = {
				"best_folds": folds,
				"clean": bool((entry as Dictionary).get("clean", false)),
			}
	out["solved"] = solved

	var daily: Dictionary = {"last": "", "streak": 0, "best": 0, "dates": {}}
	var raw_daily: Variant = raw.get("daily", {})
	if typeof(raw_daily) == TYPE_DICTIONARY:
		var last: Variant = (raw_daily as Dictionary).get("last", "")
		if typeof(last) == TYPE_STRING and (last as String).length() == 10:
			daily["last"] = String(last)
		daily["streak"] = clampi(int((raw_daily as Dictionary).get("streak", 0)), 0, 9999)
		daily["best"] = clampi(int((raw_daily as Dictionary).get("best", 0)), 0, 9999)
		var dates: Variant = (raw_daily as Dictionary).get("dates", {})
		if typeof(dates) == TYPE_DICTIONARY:
			var kept: Dictionary = {}
			for key in (dates as Dictionary).keys():
				var k: String = String(key)
				if k.length() != 10:
					continue
				var v: Variant = (dates as Dictionary)[k]
				if typeof(v) == TYPE_DICTIONARY:
					kept[k] = {"folds": clampi(int((v as Dictionary).get("folds", 0)), 1, 32)}
			daily["dates"] = kept
	out["daily"] = daily

	var settings: Dictionary = {"sound": true, "motion": true}
	var raw_settings: Variant = raw.get("settings", {})
	if typeof(raw_settings) == TYPE_DICTIONARY:
		settings["sound"] = bool((raw_settings as Dictionary).get("sound", true))
		settings["motion"] = bool((raw_settings as Dictionary).get("motion", true))
	out["settings"] = settings

	out["hints"] = max(0, int(raw.get("hints", 0)))
	out["undos"] = max(0, int(raw.get("undos", 0)))
	return out


func load_or_new() -> void:
	data = _default_data()
	if not FileAccess.file_exists(path):
		return
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	data = _normalise(parsed)


func save() -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true


func is_solved(id: String) -> bool:
	return (data["solved"] as Dictionary).has(id)


func best_folds(id: String) -> int:
	var entry: Dictionary = (data["solved"] as Dictionary).get(id, {})
	return int(entry.get("best_folds", 0))


func mark_solved(id: String, folds: int, clean: bool) -> void:
	var solved: Dictionary = data["solved"]
	var prev: Dictionary = solved.get(id, {})
	var prev_best: int = int(prev.get("best_folds", 999))
	solved[id] = {
		"best_folds": mini(prev_best, folds),
		"clean": bool(prev.get("clean", false)) or clean,
	}
	data["solved"] = solved
	save()


func solved_count() -> int:
	return (data["solved"] as Dictionary).size()


func setting(key: String, fallback: bool = true) -> bool:
	var s: Dictionary = data.get("settings", {})
	return bool(s.get(key, fallback))


func set_setting(key: String, value: bool) -> void:
	var s: Dictionary = data.get("settings", {})
	s[key] = value
	data["settings"] = s
	save()


func daily_last() -> String:
	return String((data["daily"] as Dictionary).get("last", ""))


func daily_streak() -> int:
	return int((data["daily"] as Dictionary).get("streak", 0))


func daily_done(date_iso: String) -> bool:
	var dates: Dictionary = (data["daily"] as Dictionary).get("dates", {})
	return dates.has(date_iso)


## Records a folded daily strip. Streak counts consecutive local dates.
func mark_daily(date_iso: String, folds: int, clean: bool) -> void:
	var daily: Dictionary = data["daily"]
	var dates: Dictionary = daily.get("dates", {})
	if dates.has(date_iso):
		daily["dates"] = dates
		data["daily"] = daily
		return
	dates[date_iso] = {"folds": folds}
	daily["dates"] = dates
	var prev: String = String(daily.get("last", ""))
	var streak := 1
	if prev != "":
		var gap: int = int(Time.get_unix_time_from_datetime_string(date_iso + "T12:00:00")) - int(Time.get_unix_time_from_datetime_string(prev + "T12:00:00"))
		if gap == 86400:
			streak = int(daily.get("streak", 0)) + 1
		elif gap == 0:
			streak = max(1, int(daily.get("streak", 0)))
	daily["last"] = date_iso
	daily["streak"] = mini(streak, 9999)
	daily["best"] = maxi(int(daily.get("best", 0)), streak)
	daily["clean_last"] = clean
	data["daily"] = daily
	save()