extends RefCounted
## Daily Fold (G5-5): one deterministic strip per local date.
## The pick is a SHA-256 hash of the date seed, so two devices with the same
## date show the same strip without any network or account.

const Levels = preload("res://scripts/levels.gd")


static func seed_for_date(date_iso: String) -> int:
	return int(date_iso.replace("-", ""))


static func index_for_seed(seed: int) -> int:
	var pool: Array = Levels.DAILY_POOL
	if pool.is_empty():
		return 0
	var digest: String = str(seed).sha256_text()
	return ("0x" + digest.substr(0, 12)).hex_to_int() % pool.size()


static func level_for_date(date_iso: String) -> Dictionary:
	var pool: Array = Levels.DAILY_POOL
	var entry: Dictionary = pool[index_for_seed(seed_for_date(date_iso))]
	var lv: Dictionary = {
		"id": "daily-" + date_iso,
		"chapter": "daily",
		"n": int(entry["n"]),
		"holes": (entry["holes"] as Array).duplicate(),
		"par": int(entry["par"]),
		"ways": 0,
		"solution": (entry["solution"] as Array).duplicate(true),
	}
	return lv


static func today() -> String:
	var t: Dictionary = Time.get_datetime_dict_from_system(false)
	return "%04d-%02d-%02d" % [int(t["year"]), int(t["month"]), int(t["day"])]


static func date_shift(date_iso: String, days: int) -> String:
	var unix: int = int(Time.get_unix_time_from_datetime_string(date_iso + "T12:00:00"))
	var t: Dictionary = Time.get_datetime_dict_from_unix_time(unix + days * 86400)
	return "%04d-%02d-%02d" % [int(t["year"]), int(t["month"]), int(t["day"])]


static func pretty_date(date_iso: String) -> String:
	var t: Dictionary = Time.get_datetime_dict_from_datetime_string(date_iso + "T12:00:00", false)
	const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
	return "%d %s" % [int(t["day"]), MONTHS[int(t["month"]) - 1]]


static func seconds_until_next_day() -> int:
	var t: Dictionary = Time.get_time_dict_from_system(false)
	var elapsed: int = int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"])
	return 86400 - elapsed


static func countdown_text(seconds: int) -> String:
	var h: int = seconds / 3600
	var m: int = (seconds % 3600) / 60
	return "Next daily in %02dh %02dm" % [h, m]