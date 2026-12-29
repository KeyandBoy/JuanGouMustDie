extends Node

const SAVE_PATH := "user://save_juangou.json"
const SAVE_BAK_PATH := "user://save_juangou.bak.json"
const SAVE_TMP_PATH := "user://save_juangou.tmp.json"
const SAVE_KEY := "juangou_save"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_VERSION := 4
## 3 个档案位；1 号位沿用旧文件名，旧档自动就是 1 号档案。
const SLOT_COUNT := 3
const SLOT_PATH_FMT := "user://save_juangou_slot%d.json"
var _intro_seen := false
var active_slot := 1
var _slot_loaded := false

func _ready() -> void:
	_ensure_active_slot()

func slot_path(slot: int) -> String:
	if slot <= 1:
		return SAVE_PATH
	return SLOT_PATH_FMT % slot

func slot_bak_path(slot: int) -> String:
	return slot_path(slot).replace(".json", ".bak.json")

func slot_tmp_path(slot: int) -> String:
	return slot_path(slot).replace(".json", ".tmp.json")

func _web_key(slot: int) -> String:
	return SAVE_KEY if slot <= 1 else "%s_s%d" % [SAVE_KEY, slot]

func _ensure_active_slot() -> void:
	if _slot_loaded:
		return
	_slot_loaded = true
	var saved := int(get_setting("active_slot", 0))
	if saved >= 1 and saved <= SLOT_COUNT:
		active_slot = saved
		return
	for i in range(1, SLOT_COUNT + 1):
		if _read_slot(i) != null:
			active_slot = i
			return
	active_slot = 1

func select_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		return false
	active_slot = slot
	_slot_loaded = true
	set_setting("active_slot", slot)
	return true

## 选择最近游玩的档（按 play_time）；找不到就保持当前。
func select_latest_slot() -> int:
	var best := 0
	var best_time := -1.0
	for i in range(1, SLOT_COUNT + 1):
		var d = _read_slot(i)
		if d == null:
			continue
		var t := float(d.get("play_time", 0.0))
		if t > best_time:
			best_time = t
			best = i
	if best > 0:
		select_slot(best)
	return best

func has_any_save() -> bool:
	for i in range(1, SLOT_COUNT + 1):
		if _read_slot(i) != null:
			return true
	return false

func has_slot_save(slot: int) -> bool:
	return _read_slot(slot) != null

## 档案卡摘要（不应用到 GameState）。
func slot_summary(slot: int) -> Dictionary:
	var d = _read_slot(slot)
	if d == null:
		return {"slot": slot, "exists": false}
	var lv := int(d.get("level", 1))
	var best_here := 0
	var raw_ls = d.get("level_stars", {})
	if raw_ls is Dictionary:
		best_here = int(raw_ls.get(str(lv), raw_ls.get(lv, 0)))
	return {
		"slot": slot,
		"exists": true,
		"level": lv,
		"world": GameState.world_of_level(lv),
		"world_title": GameState.world_title(lv),
		"stars": int(d.get("stars", 0)),
		"best_stars": best_here,
		"max_cleared_level": int(d.get("max_cleared_level", 1)),
		"play_time": float(d.get("play_time", 0.0)),
		"cleared": bool(d.get("game_cleared", false)),
	}

func delete_slot(slot: int) -> void:
	if slot < 1 or slot > SLOT_COUNT:
		return
	if OS.has_feature("web"):
		var key := _web_key(slot)
		_web_set("", key)
		_web_set("", key + "_bak")
	else:
		for p in [slot_path(slot), slot_bak_path(slot), slot_tmp_path(slot)]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
	if active_slot == slot:
		_slot_loaded = false
		if select_latest_slot() == 0:
			active_slot = slot
			set_setting("active_slot", slot)

func save_run() -> bool:
	_ensure_active_slot()
	return _write(_collect())

func load_run() -> bool:
	_ensure_active_slot()
	var data = _read()
	if data == null or not (data is Dictionary):
		return false
	return _apply(data)

func has_save() -> bool:
	_ensure_active_slot()
	return _read() != null

func has_seen_intro() -> bool:
	if OS.has_feature("web"):
		return _intro_seen
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return false
	return bool(cfg.get_value("story", "intro_seen", false))

func mark_intro_seen() -> void:
	_intro_seen = true
	if OS.has_feature("web"):
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("story", "intro_seen", true)
	cfg.save(SETTINGS_PATH)

var _web_settings: Dictionary = {}

func get_setting(key: String, def: Variant) -> Variant:
	if OS.has_feature("web"):
		return _web_settings.get(key, def)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return def
	return cfg.get_value("audio", key, def)

func set_setting(key: String, value: Variant) -> void:
	if OS.has_feature("web"):
		_web_settings[key] = value
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", key, value)
	cfg.save(SETTINGS_PATH)

func save_json_string() -> String:
	var data := _collect()
	return JSON.stringify(data)

func load_json_string(text: String) -> bool:
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return false
	return _apply(data)

func _collect() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"grade": GameState.grade_id,
		"subjects": GameState.subjects,
		"level": GameState.level,
		"world": GameState.world,
		"study": GameState.study,
		"emptiness": GameState.emptiness,
		"dash_energy": GameState.dash_energy,
		"contamination": GameState.contamination,
		"notebook_fuel": GameState.notebook_fuel,
		"warnings": GameState.warnings,
		"stars": GameState.stars,
		"level_stars": GameState.level_stars,
		"level_best": GameState.level_best,
		"max_cleared_level": GameState.max_cleared_level,
		"upgrades": GameState.upgrades,
		"owned_equipment": GameState.owned_equipment,
		"equipped_equipment": GameState.equipped_equipment,
		"items": GameState.items,
		"abilities": GameState.abilities,
		"questions_answered": GameState.questions_answered,
		"quiz_correct": GameState.quiz_correct,
		"tyrant_intro_seen": GameState.tyrant_intro_seen,
		"inventory": GameState.inventory,
		"game_cleared": GameState.game_cleared,
		"explored_rooms": GameState.explored_rooms,
		"intel_found": GameState.intel_found,
		"story_flags": GameState.story_flags,
		"monsters_killed_run": GameState.monsters_killed_run,
		"judge_hammer_cooldown": GameState.judge_hammer_cooldown,
		"play_time": GameState.play_time,
	}

func _migrate(d: Dictionary) -> Dictionary:
	var version := int(d.get("version", 1))
	if version < 2:
		if not (d.get("story_flags") is Dictionary):
			d["story_flags"] = {}
		if not d.has("play_time"):
			d["play_time"] = 0.0
	if version < 3:
		var raw = d.get("inventory", [])
		var slots: Array = []
		if raw is Array:
			for entry in raw:
				if entry is Dictionary:
					var eid := String(entry.get("id", ""))
					if eid != "":
						slots.append({"id": eid, "count": maxi(1, int(entry.get("count", 1)))})
				else:
					var sid := String(entry)
					if sid != "":
						slots.append({"id": sid, "count": 1})
		d["inventory"] = slots
		d["version"] = 3
	if version < 4:
		# v4：世界层 + 认知污染 + 笔记本电量（旧档默认第一层、无污染、满电）
		if not d.has("contamination"):
			d["contamination"] = 0.0
		if not d.has("notebook_fuel"):
			d["notebook_fuel"] = GameState.NOTEBOOK_FUEL_MAX
		d["version"] = 4
	return d

func _apply(d: Dictionary) -> bool:
	d = _migrate(d.duplicate(true))
	GameState.grade_id = d.get("grade", "junior")
	var typed: Array[String] = []
	for s in d.get("subjects", ["math"]): typed.append(String(s))
	GameState.subjects = typed
	GameState.set_level(int(d.get("level", 1)))
	GameState.study = float(d.get("study", 0.0))
	GameState.emptiness = float(d.get("emptiness", 60.0))
	GameState.contamination = float(d.get("contamination", 0.0))
	GameState.notebook_fuel = float(d.get("notebook_fuel", GameState.NOTEBOOK_FUEL_MAX))
	GameState.warnings = int(d.get("warnings", 0))
	GameState.stars = int(d.get("stars", 0))
	var star_map := {}
	var raw_stars = d.get("level_stars", {})
	if raw_stars is Dictionary:
		for k in raw_stars:
			star_map[int(String(k))] = int(raw_stars[k])
	GameState.level_stars = star_map
	var best_map := {}
	var raw_best = d.get("level_best", {})
	if raw_best is Dictionary:
		for k in raw_best:
			var v = raw_best[k]
			if v is Dictionary:
				best_map[int(String(k))] = {
					"score": float(v.get("score", 0.0)),
					"time": float(v.get("time", 0.0)),
					"acc": float(v.get("acc", 0.0)),
				}
	GameState.level_best = best_map
	if d.has("max_cleared_level"):
		GameState.max_cleared_level = clampi(int(d.get("max_cleared_level", 1)), 1, GameState.MAX_LEVEL)
	else:
		var derived := 1
		for k in star_map:
			if int(star_map[k]) > 0:
				derived = maxi(derived, mini(int(k) + 1, GameState.MAX_LEVEL))
		GameState.max_cleared_level = derived
	var up_map := {}
	var raw_up = d.get("upgrades", {})
	if raw_up is Dictionary:
		for k in raw_up:
			var key := String(k)
			if GameState.UPGRADE_DEFS.has(key):
				up_map[key] = int(raw_up[k])
	GameState.upgrades = up_map
	GameState.dash_energy = float(d.get("dash_energy", GameState.dash_max_value()))
	GameState.owned_equipment.clear()
	var raw_equipment = d.get("owned_equipment", [])
	if raw_equipment is Array:
		for entry in raw_equipment:
			var equipment_id := String(entry)
			if GameState.EQUIPMENT_DEFS.has(equipment_id) and not GameState.owned_equipment.has(equipment_id):
				GameState.owned_equipment.append(equipment_id)
	var equipped := String(d.get("equipped_equipment", ""))
	# 兼容短暂存在过的装备 API 原型档：只有 equipped 字段的合法装备也视为已拥有。
	if GameState.EQUIPMENT_DEFS.has(equipped) and not GameState.owned_equipment.has(equipped):
		GameState.owned_equipment.append(equipped)
	GameState.equipped_equipment = equipped if GameState.owned_equipment.has(equipped) else ""
	GameState._recompute_derived()
	GameState.items = d.get("items", {})
	GameState.abilities = d.get("abilities", {})
	GameState.questions_answered = int(d.get("questions_answered", 0))
	GameState.quiz_correct = int(d.get("quiz_correct", 0))
	GameState.tyrant_intro_seen = bool(d.get("tyrant_intro_seen", false))
	GameState.game_cleared = bool(d.get("game_cleared", false))
	GameState.explored_rooms = int(d.get("explored_rooms", 0))
	GameState.intel_found = int(d.get("intel_found", 0))
	GameState.monsters_killed_run = maxi(0, int(d.get("monsters_killed_run", 0)))
	GameState.judge_hammer_cooldown = maxf(0.0, float(d.get("judge_hammer_cooldown", 0.0)))
	GameState.inventory.clear()
	var raw_inv = d.get("inventory", [])
	if raw_inv is Array:
		for entry in raw_inv:
			if entry is Dictionary:
				var iid := String(entry.get("id", ""))
				if GameState.ITEM_DEFS.has(iid):
					GameState.inventory.append({"id": iid, "count": maxi(1, int(entry.get("count", 1)))})
			else:
				var sid := String(entry)
				if GameState.ITEM_DEFS.has(sid):
					GameState.inventory.append({"id": sid, "count": 1})
	GameState.story_flags.clear()
	var raw_flags = d.get("story_flags", {})
	if raw_flags is Dictionary:
		for k in raw_flags:
			GameState.story_flags[String(k)] = raw_flags[k]
	GameState.play_time = maxf(0.0, float(d.get("play_time", 0.0)))
	GameState.tyrant_active = false
	GameState.cutscene_active = false
	GameState.practice_mode = false
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.inventory_changed.emit()
	return true

func _write(data: Dictionary) -> bool:
	var text := JSON.stringify(data)
	_ensure_active_slot()
	if OS.has_feature("web"):
		return _web_set(text, _web_key(active_slot))
	var save_path := slot_path(active_slot)
	var bak_path := slot_bak_path(active_slot)
	var tmp_path := slot_tmp_path(active_slot)
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.file_exists(save_path) and _read_file(save_path) is Dictionary:
		DirAccess.copy_absolute(save_path, bak_path)
	if DirAccess.rename_absolute(tmp_path, save_path) == OK:
		return true
	DirAccess.remove_absolute(save_path)
	if DirAccess.rename_absolute(tmp_path, save_path) == OK:
		return true
	var fallback := FileAccess.open(save_path, FileAccess.WRITE)
	if fallback == null:
		return false
	fallback.store_string(text)
	fallback.close()
	return true

func _parse_save_text(text: String):
	if text.is_empty():
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	if json.data is Dictionary:
		return json.data
	return null

func _read_file(path: String):
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	return _parse_save_text(file.get_as_text())

func _read():
	_ensure_active_slot()
	return _read_slot(active_slot)

func _read_slot(slot: int):
	if OS.has_feature("web"):
		var key := _web_key(slot)
		var data = _parse_save_text(_web_get(key))
		if data is Dictionary:
			return data
		return _parse_save_text(_web_get(key + "_bak"))
	var data = _read_file(slot_path(slot))
	if data is Dictionary and (data.has("level") or data.has("grade")):
		return data
	var bak = _read_file(slot_bak_path(slot))
	if bak is Dictionary and (bak.has("level") or bak.has("grade")):
		return bak
	return null

func _web_set(text: String, key: String = SAVE_KEY) -> bool:
	if not OS.has_feature("web"): return false
	JavaScriptBridge.eval("try{(function(){var k='%s';var old=localStorage.getItem(k);if(old!==null)localStorage.setItem(k+'_bak',old);localStorage.setItem(k,'%s');})();}catch(e){}" % [key, _escape_js(text)])
	return true

func _web_get(key: String = SAVE_KEY) -> String:
	if not OS.has_feature("web"): return ""
	var r = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||'';}catch(e){return '';}})()" % key)
	return String(r)

func _escape_js(s: String) -> String:
	return s.replace("\\", "\\\\").replace("'", "\\'").replace("\n", "\\n")
