extends Node

signal study_changed(value: float)
signal study_goal_changed(value: float)
signal emptiness_changed(value: float)
signal warnings_changed(count: int)
signal dash_changed(value: float)
signal inventory_changed
signal inventory_slot_changed(index: int)
signal stars_changed
signal level_changed(value: int)
signal hot_changed(level: int)
signal state_changed(key: StringName)
signal contamination_changed(value: float)

const DASH_MAX := 100.0
const HOT_THRESHOLDS: Array[int] = [3, 6, 9]
const HOT_MULTIPLIERS: Array[float] = [1.0, 1.1, 1.2, 1.3]
## 第一层 1~5F（学校）+ 第二层 6~10F（地牢）；第三层 11~15F 等后续再往上加。
## 全局最高楼层（三层合计：学校 1~5 / 地牢 6~10 / 地狱 11~15）。
## 「本世界最后一层」一律用 last_level_of_world()，别用这个判断。
const MAX_LEVEL := 15
const LEVEL_GOALS := {
	1: 5.0,
	2: 8.0,
	3: 11.0,
	4: 15.0,
	5: 20.0,
	6: 16.0,
	7: 20.0,
	8: 24.0,
	9: 28.0,
	10: 32.0,
	# 第三层（设计 §9 难度曲线）：不给这些会落到默认 5.0，答 5 题就上楼
	11: 36.0,
	12: 41.0,
	13: 46.0,
	14: 51.0,
	15: 56.0,
}
## 第三层空虚衰减基线（设计 §9，每秒）；第三层取消污染条，衰减不再看污染。
const HELL_EMPTINESS := {11: 1.28, 12: 1.39, 13: 1.52, 14: 1.65, 15: 1.76}
## 每个世界层的最后一层：1=学校(5F)，2=地牢(10F)，3=地狱(15F)
const WORLD_LAST_LEVEL := {1: 5, 2: 10, 3: 15}
const WORLD_NAMES := {1: "第一层 · 学校", 2: "第二层 · 地牢", 3: "第三层 · 地狱"}
## 旧笔记本电量（秒/层）与电池恢复量
const NOTEBOOK_FUEL_MAX := 15.0
const NOTEBOOK_BATTERY_GAIN := 5.0
## 第二层学习值硬卡：到 50% 必须找到本层钥匙才能继续
const STUDY_GATE_RATIO := 0.5
const ITEM_CAPACITY := 3
const BASE_ITEM_CAPACITY := 1
const SANITY_CORRECT_RESTORE := 12.0
const SANITY_WRONG_RESTORE := 4.0

## G5：四档稀有度（掉落权重 60/25/12/3），只影响掉落权重与展示，不叠加数值。
const RARITY_DEFS := {
	"common": {"name": "普通", "color": Color(0.78, 0.78, 0.74), "weight": 60},
	"rare": {"name": "精良", "color": Color(0.45, 0.72, 0.95), "weight": 25},
	"epic": {"name": "稀有", "color": Color(0.72, 0.50, 0.95), "weight": 12},
	"legendary": {"name": "传说", "color": Color(0.95, 0.70, 0.30), "weight": 3},
}
const ITEM_RARITY := {
	"coffee": "common", "bread": "common", "smoke": "rare", "chair": "rare",
	"stink": "common", "portal": "legendary", "shovel": "epic", "lamp": "rare",
	"notes": "epic", "shoes": "epic", "stopwatch": "rare", "intel": "epic", "ears": "rare",
	"judge_hammer": "legendary", "mutation_stabilizer": "legendary",
}
const MONSTER_KILLS_FOR_BAD_ENDING := 30
const JUDGE_HAMMER_STAGE_KILLS := [12, 30]
const JUDGE_HAMMER_RANGE := [84.0, 104.0, 124.0]
const JUDGE_HAMMER_STAGE_COOLDOWN := [12.0, 14.0, 16.0]
const STAR_BASE := 45.0
const STAR_PER_GOAL := 15.0
const MAX_STARS_PER_LEVEL := 3
const STAR_ACC_3 := 85.0
const STAR_ACC_2 := 60.0
const STAR_QUIZ_TIME_3 := 120.0
const STAR_QUIZ_TIME_2 := 180.0
const STAR_W_TIME := 0.4
const STAR_W_CAUGHT := 0.25
const STAR_W_ACC := 0.25
const STAR_W_QUIZ := 0.1
const STAR_SCORE_3 := 85.0
const STAR_SCORE_2 := 60.0
const UPGRADE_DEFS := {
	"capacity": {"name": "背包扩容", "desc": "可携带道具 +1 格", "cost": 3, "max": 2},
	"dash_cd": {"name": "冲刺冷却缩短", "desc": "冲刺能量恢复速度 +25%", "cost": 2, "max": 2},
	"dash_charges": {"name": "双重冲刺", "desc": "可连续冲刺两次", "cost": 3, "max": 1},
	"speed": {"name": "基础速度", "desc": "移动速度 +6%", "cost": 2, "max": 2},
	"warnings": {"name": "预警次数", "desc": "每关警告次数 +1", "cost": 2, "max": 2},
}
const ITEM_DEFS := {
	"coffee": {"name": "咖啡", "desc": "8 秒内移动加速", "color": Color(0.62, 0.38, 0.18)},
	"bread": {"name": "面包", "desc": "回复 25 空虚", "color": Color(0.90, 0.72, 0.38)},
	"smoke": {"name": "烟雾弹", "desc": "减速附近的暴君", "color": Color(0.58, 0.62, 0.68)},
	"chair": {"name": "折叠椅", "desc": "近身击退并眩晕暴君", "color": Color(0.55, 0.40, 0.26)},
	"stink": {"name": "臭气弹", "desc": "短时干扰暴君的嗅觉", "color": Color(0.48, 0.64, 0.28)},
	"portal": {"name": "任意门", "desc": "放下第一端，再放第二端传送", "color": Color(0.52, 0.40, 0.86)},
	"shovel": {"name": "土锹", "desc": "挖开一条临时捷径（动静很大）", "color": Color(0.58, 0.45, 0.30)},
	"lamp": {"name": "超频台灯", "desc": "10 秒学习效率翻倍，但翻书声更大", "color": Color(0.95, 0.86, 0.45)},
	"notes": {"name": "学霸笔记", "desc": "本关学习效率 +10%", "color": Color(0.40, 0.62, 0.92)},
	"shoes": {"name": "软底鞋", "desc": "本关移动稍快、噪音更小", "color": Color(0.42, 0.44, 0.48)},
	"stopwatch": {"name": "秒表", "desc": "本关冲刺能量恢复 +20%", "color": Color(0.72, 0.74, 0.78)},
	"intel": {"name": "巡查情报", "desc": "12 秒内显示巡查者位置与路线", "color": Color(0.86, 0.36, 0.62)},
	"ears": {"name": "耳塞", "desc": "本关学习/答题的翻书声更小", "color": Color(0.80, 0.82, 0.90)},
	"judge_hammer": {"name": "断罪钉刃", "desc": "主动技能：自动攻击范围内最近的怪物。短形态短刺击、中形态单手挥击、长形态双手重劈；击杀使钉刃成长，攻击距离与威力提升，但冷却变长。", "color": Color(0.72, 0.66, 0.56), "drop_pool": false, "kind": "active"},
	"mutation_stabilizer": {"name": "突变稳定器", "desc": "胸挂式剧情道具：三角头击杀暴君后掉落。", "color": Color(0.62, 0.60, 0.55), "drop_pool": false, "kind": "story"},
}
## 常驻装备与消耗品分表：装备只从星星商店购买，不进消耗品背包或关卡掉落。
const EQUIPMENT_DEFS := {
	"dash_overdrive": {
		"name": "疾行徽章",
		"desc": "冲刺先短暂无敌突进，随后加速 2.5 秒；冲刺能量恢复减半",
		"cost": 8,
		"burst_duration": 0.12,
		"boost_duration": 2.5,
		"boost_multiplier": 1.35,
		"charge_multiplier": 0.5,
	},
}

enum RunState { MENU, EXPLORING, QUIZ, CAUGHT, GAMEOVER, CLEARED, CUTSCENE }

var run_state: RunState = RunState.MENU:
	set(v):
		run_state = v
		state_changed.emit(&"run_state")

var grade_id: String = "junior":
	set(v):
		grade_id = v
		state_changed.emit(&"grade")

var subjects: Array[String] = ["math"]:
	set(v):
		subjects = v
		state_changed.emit(&"subjects")

var level: int = 1
## 世界层（1=学校 / 2=地牢 / 3=地狱），由 level 自动推导，不要手写。
var world: int = 1
var study_goal: float = 5.0
var study: float = 0.0:
	set(v):
		study = clampf(v, 0.0, maxf(0.01, study_goal))
		study_changed.emit(study)
var answer_efficiency: float = 1.0

var emptiness: float = 60.0:
	set(v):
		emptiness = clampf(v, 0.0, 100.0)
		emptiness_changed.emit(emptiness)

## 认知污染：只有第二层（world == 2）会涨，0~100。
var contamination: float = 0.0:
	set(v):
		contamination = clampf(v, 0.0, 100.0)
		contamination_changed.emit(contamination)

## 玩家是否在第二层安全屋里。由 main 每帧/进出门时维护；
## AudioManager 用它决定 幻听静音 / 安全屋 BGM。
var in_safe_room := false
## 旧笔记本剩余电量（秒），每层重置。
var notebook_fuel: float = NOTEBOOK_FUEL_MAX

var max_warnings: int = 3
var warnings: int = 0:
	set(v):
		warnings = clampi(v, 0, max_warnings)
		warnings_changed.emit(warnings)

var correct_streak: int = 0
var dash_energy: float = DASH_MAX:
	set(v):
		dash_energy = clampf(v, 0.0, dash_max_value())
		dash_changed.emit(dash_energy)
var questions_answered: int = 0
var quiz_correct: int = 0
var caught_stun_time: float = 2.0
var phase: String = "morning"
var abilities: Dictionary = {}
var items: Dictionary = {}
var seed_value: int = 0
var stars: int = 0
var level_stars: Dictionary = {}
## C2：每层最佳成绩 level -> {"score": 冲星分, "time": 通关秒数, "acc": 正确率}
var level_best: Dictionary = {}
var upgrades: Dictionary = {}
var owned_equipment: Array[String] = []
## 唯一被动装备槽；空字符串代表未佩戴。装备购买后可跨关保留。
var equipped_equipment := ""
var max_cleared_level := 1

var inventory: Array[Dictionary] = []
var _item_def_cache: Dictionary = {}
var monsters_killed_run := 0
var judge_hammer_cooldown := 0.0
var tyrant_intro_seen := false
var tyrant_active := false
var cutscene_active := false
var game_cleared := false
var intel_reveal_timer := 0.0
## 运行时黑暗状态（停电 / 电闸未开 / 开发者关灯）。不存档，由 main 每帧汇总。
var dark_vision := false
## G11：答错攒残页，5 张换 1 个提示符（答题时排除一个错误项）。
var residual_pages := 0
var hint_tokens := 0
const PAGES_PER_HINT := 5
## C4：限时道具效果。id -> {"time": 剩余秒, "max": 总时长, "label": 显示名}
var active_effects: Dictionary = {}
## C10：本局错题（最多 5 条），死亡界面展示；重开/换层清空。
var wrong_questions: Array[Dictionary] = []
var exam_hint := false

var level_time := 0.0
var quiz_time := 0.0
var caught_count := 0
var tyrant_hits := 0
var items_collected := 0
var intel_found := 0
var explored_rooms := 0

var story_flags: Dictionary = {}
var play_time := 0.0
var tutorial_active := false
## 章节练习：重进已通关楼层。只刷新星级/最佳成绩，不推进主线、不改结局。
var practice_mode := false

func _ready() -> void:
	randomize()
	seed_value = randi()
	set_level(1)

func set_level(p_level: int) -> void:
	level = clampi(p_level, 1, MAX_LEVEL)
	world = world_of_level(level)
	study_goal = float(LEVEL_GOALS.get(level, 5.0))
	study = clampf(study, 0.0, study_goal)
	level_changed.emit(level)
	study_goal_changed.emit(study_goal)

## 楼层 → 世界层：1~5 学校，6~10 地牢，11~15 地狱。
static func world_of_level(p_level: int) -> int:
	if p_level >= 11:
		return 3
	if p_level >= 6:
		return 2
	return 1

## 该层所在世界的最后一层（第一层 5F、第二层 10F、第三层 15F）。
static func last_level_of_world(p_level: int) -> int:
	return int(WORLD_LAST_LEVEL.get(world_of_level(p_level), MAX_LEVEL))

## 是不是「本世界的最后一关」——通关面板 / 上楼按钮用它，而不是 MAX_LEVEL。
func is_last_level_of_world(p_level: int = -1) -> bool:
	var lv := level if p_level < 0 else p_level
	return lv >= last_level_of_world(lv)

## 世界层名（UI 用），如「第二层 · 地牢」。
static func world_title(p_level: int) -> String:
	return String(WORLD_NAMES.get(world_of_level(p_level), ""))

## 认知污染倍率 0~1，给黑白/低通/敌人强化用。
func contamination_ratio() -> float:
	return contamination / 100.0

## 四档症状阈值（设计 §4.3）：≥25 错视 / ≥50 幻听 / ≥75 篡改 / =100 同化。
const CONTAM_TIERS := [25.0, 50.0, 75.0, 100.0]
## 档位名（下标 = contamination_tier()，0 = 没症状）。
const CONTAM_TIER_NAMES := ["清醒", "错视", "幻听", "篡改", "同化"]

## 当前污染档位 0~4。只有第二层（world == 2）会涨，第一层恒 0。
func contamination_tier() -> int:
	var t := 0
	for i in CONTAM_TIERS.size():
		if contamination >= float(CONTAM_TIERS[i]):
			t = i + 1
	return t

## 档位名，HUD 与 toast 用。
func contamination_tier_name() -> String:
	return String(CONTAM_TIER_NAMES[contamination_tier()])

## 敌人强化（速度/视野/听觉）：1 + 0.4 × 污染/100，设计 §4.5。第一层恒 1.0。
func enemy_buff() -> float:
	if world != 2:
		return 1.0
	return 1.0 + 0.4 * contamination_ratio()

## 抓人圈强化：1 + 0.2 × 污染/100，设计 §4.5。第一层恒 1.0。
func catch_buff() -> float:
	if world != 2:
		return 1.0
	return 1.0 + 0.2 * contamination_ratio()

## 空虚每秒衰减：第一层恒定 1.0；第二层被污染驱动（0.4 → 2.0）；
## 第三层按楼层走设计 §9 的基线（11F 1.28 → 15F 1.76）——污染条已取消，
## 衰减不再读 contamination。
func emptiness_decay_rate() -> float:
	if world == 3:
		return float(HELL_EMPTINESS.get(level, 1.28))
	if world != 2:
		return 1.0
	return 0.4 + 1.6 * contamination_ratio()

func damage_contamination(amount: float) -> void:
	if tutorial_active or world != 2:
		return
	contamination = contamination + amount

func restore_contamination(amount: float) -> void:
	contamination = contamination - amount

func start_run(p_grade: String = "junior", p_subjects: Array[String] = ["math"]) -> void:
	grade_id = p_grade
	subjects = p_subjects
	practice_mode = false
	for k in story_flags.keys():
		if String(k).begins_with("dlg_lv_") or String(k) in ["judge_hammer_dropped_run", "mutation_stabilizer_dropped_run"]:
			story_flags.erase(k)
	set_level(1)
	study = 0.0
	emptiness = 60.0
	contamination = 0.0
	notebook_fuel = NOTEBOOK_FUEL_MAX
	warnings = 0
	dash_energy = dash_max_value()
	correct_streak = 0
	questions_answered = 0
	quiz_correct = 0
	seed_value = randi()
	inventory.clear()
	monsters_killed_run = 0
	judge_hammer_cooldown = 0.0
	abilities.clear()
	items.clear()
	active_effects.clear()
	wrong_questions.clear()
	residual_pages = 0
	hint_tokens = 0
	dark_vision = false
	tyrant_intro_seen = false
	tyrant_active = false
	cutscene_active = false
	game_cleared = false
	intel_reveal_timer = 0.0
	exam_hint = false
	_reset_level_stats()
	_sync_hot()
	inventory_changed.emit()
	run_state = RunState.EXPLORING

func _reset_level_stats() -> void:
	level_time = 0.0
	quiz_time = 0.0
	caught_count = 0
	tyrant_hits = 0
	items_collected = 0
	intel_found = 0
	explored_rooms = 0

## 新档案：清空所有元进度（星级、解锁、商店升级、剧情旗标、结局记录）。
## 只重置 GameState；调用方随后走 _start_level(1)。
func reset_profile() -> void:
	stars = 0
	level_stars.clear()
	level_best.clear()
	max_cleared_level = 1
	upgrades.clear()
	owned_equipment.clear()
	equipped_equipment = ""
	story_flags.clear()
	play_time = 0.0
	game_cleared = false
	tyrant_intro_seen = false
	questions_answered = 0
	quiz_correct = 0
	inventory.clear()
	monsters_killed_run = 0
	judge_hammer_cooldown = 0.0
	items.clear()
	abilities.clear()
	active_effects.clear()
	wrong_questions.clear()
	residual_pages = 0
	hint_tokens = 0
	warnings = 0
	emptiness = 60.0
	contamination = 0.0
	notebook_fuel = NOTEBOOK_FUEL_MAX
	dash_energy = dash_max_value()
	study = 0.0
	practice_mode = false
	_reset_level_stats()
	set_level(1)
	run_state = RunState.MENU
	stars_changed.emit()
	inventory_changed.emit()

func begin_next_level() -> void:
	if level >= MAX_LEVEL:
		return
	set_level(level + 1)
	study = 0.0
	contamination = maxf(0.0, contamination - 15.0)
	notebook_fuel = NOTEBOOK_FUEL_MAX
	warnings = 0
	dash_energy = 0.0
	correct_streak = 0
	questions_answered = 0
	quiz_correct = 0
	var carried_hammer := inventory_find("judge_hammer") >= 0
	inventory.clear()
	if carried_hammer:
		inventory.append({"id": "judge_hammer", "count": 1})
	abilities.clear()
	items.clear()
	active_effects.clear()
	wrong_questions.clear()
	residual_pages = 0
	hint_tokens = 0
	dark_vision = false
	tyrant_active = false
	cutscene_active = false
	intel_reveal_timer = 0.0
	exam_hint = false
	_reset_level_stats()
	_sync_hot()
	inventory_changed.emit()
	run_state = RunState.EXPLORING

func add_study(amount: float) -> void:
	if run_state == RunState.CLEARED or run_state == RunState.GAMEOVER:
		return
	study += amount
	if study >= study_goal and not tutorial_active:
		run_state = RunState.CLEARED

func damage_emptiness(amount: float) -> void:
	emptiness -= amount
	if tutorial_active:
		emptiness = maxf(emptiness, 10.0)
	if emptiness <= 0.0:
		run_state = RunState.GAMEOVER

func restore_emptiness(amount: float) -> void:
	emptiness += amount

func add_warning(count: int = 1) -> void:
	warnings += count
	if tutorial_active:
		warnings = mini(warnings, max_warnings)
		return
	if warnings >= max_warnings:
		run_state = RunState.GAMEOVER

func clear_warnings() -> void:
	warnings = 0

func on_correct_answer(efficiency: float = -1.0) -> void:
	quiz_correct += 1
	questions_answered += 1
	correct_streak += 1
	var gain := answer_efficiency if efficiency < 0.0 else efficiency
	add_study(maxf(0.1, gain * hot_multiplier()))
	restore_emptiness(SANITY_CORRECT_RESTORE)
	if correct_streak % 3 == 0:
		restore_emptiness(10.0)
	_sync_hot()

func on_wrong_answer() -> void:
	correct_streak = 0
	questions_answered += 1
	study = maxf(0.0, study - 1.0)
	restore_emptiness(SANITY_WRONG_RESTORE)
	_sync_hot()

func hot_level() -> int:
	var lvl := 0
	for i in HOT_THRESHOLDS.size():
		if correct_streak >= HOT_THRESHOLDS[i]:
			lvl = i + 1
	return lvl

func hot_multiplier() -> float:
	return HOT_MULTIPLIERS[hot_level()]

func break_hot() -> void:
	correct_streak = 0
	_sync_hot()

func _sync_hot() -> void:
	hot_changed.emit(hot_level())

func add_item(item_id: String) -> bool:
	if not ITEM_DEFS.has(item_id):
		return false
	var def := item_def(item_id)
	var max_stack := maxi(1, def.stack_max)
	if max_stack > 1:
		for i in inventory.size():
			var slot: Dictionary = inventory[i]
			if String(slot.get("id", "")) == item_id and int(slot.get("count", 1)) < max_stack:
				slot["count"] = int(slot.get("count", 1)) + 1
				items_collected += 1
				inventory_slot_changed.emit(i)
				inventory_changed.emit()
				return true
	if inventory.size() >= item_capacity():
		return false
	inventory.append({"id": item_id, "count": 1})
	items_collected += 1
	inventory_slot_changed.emit(inventory.size() - 1)
	inventory_changed.emit()
	return true

func item_capacity() -> int:
	return mini(ITEM_CAPACITY, BASE_ITEM_CAPACITY + int(upgrades.get("capacity", 0)))

func passive_speed_bonus() -> float:
	return float(upgrades.get("speed", 0)) * 0.06

func dash_charge_bonus() -> float:
	return float(upgrades.get("dash_cd", 0)) * 0.25

func dash_segments() -> int:
	return 1 + int(upgrades.get("dash_charges", 0))

func dash_max_value() -> float:
	return DASH_MAX * float(dash_segments())

func equip_equipment(item_id: String) -> bool:
	if not item_id.is_empty() and (not EQUIPMENT_DEFS.has(item_id) or not owned_equipment.has(item_id)):
		return false
	equipped_equipment = item_id
	state_changed.emit(&"equipment")
	return true

func purchase_equipment(item_id: String) -> bool:
	if not EQUIPMENT_DEFS.has(item_id) or owned_equipment.has(item_id):
		return false
	var cost := int(EQUIPMENT_DEFS[item_id].get("cost", 0))
	if stars < cost:
		return false
	stars -= cost
	owned_equipment.append(item_id)
	equipped_equipment = item_id
	stars_changed.emit()
	state_changed.emit(&"equipment")
	return true

func owns_equipment(item_id: String) -> bool:
	return owned_equipment.has(item_id) and EQUIPMENT_DEFS.has(item_id)

func has_equipment(item_id: String) -> bool:
	return equipped_equipment == item_id and owns_equipment(item_id)

func star_base_time(p_level: int) -> float:
	return STAR_BASE + STAR_PER_GOAL * float(LEVEL_GOALS.get(p_level, 5.0))

func star_accuracy() -> float:
	if questions_answered <= 0:
		return 0.0
	return 100.0 * float(quiz_correct) / float(questions_answered)

func star_gate(p_level: int, clear_time: float, caught: int, acc: float, p_quiz_time: float) -> int:
	if caught == 0 and acc >= STAR_ACC_3 and p_quiz_time <= STAR_QUIZ_TIME_3:
		return MAX_STARS_PER_LEVEL
	if caught <= 1 and acc >= STAR_ACC_2 and p_quiz_time <= STAR_QUIZ_TIME_2:
		return 2
	return 1

func star_score(p_level: int, clear_time: float, caught: int, acc: float, p_quiz_time: float) -> float:
	var base := star_base_time(p_level)
	var time_part := clampf(100.0 * base / maxf(clear_time, 0.1), 0.0, 100.0)
	var caught_part := clampf(100.0 - 50.0 * float(caught), 0.0, 100.0)
	var quiz_part := clampf(100.0 * 90.0 / maxf(p_quiz_time, 1.0), 0.0, 100.0)
	return time_part * STAR_W_TIME + caught_part * STAR_W_CAUGHT + acc * STAR_W_ACC + quiz_part * STAR_W_QUIZ

func star_report(p_level: int, clear_time: float, caught: int, p_questions: int = -1, p_correct: int = -1, p_quiz_time: float = -1.0) -> Dictionary:
	var acc := star_accuracy() if p_questions < 0 else 100.0 * float(p_correct) / float(maxi(1, p_questions))
	var qt := quiz_time if p_quiz_time < 0.0 else p_quiz_time
	var gate := star_gate(p_level, clear_time, caught, acc, qt)
	var score := star_score(p_level, clear_time, caught, acc, qt)
	var weighted := MAX_STARS_PER_LEVEL if score >= STAR_SCORE_3 else (2 if score >= STAR_SCORE_2 else 1)
	return {
		"accuracy": acc,
		"quiz_time": qt,
		"gate": gate,
		"score": score,
		"weighted": weighted,
		"stars": mini(gate, weighted),
		"time_ok": clear_time <= star_base_time(p_level),
	}

func evaluate_stars(p_level: int, clear_time: float, caught: int, p_questions: int = -1, p_correct: int = -1, p_quiz_time: float = -1.0) -> int:
	return int(star_report(p_level, clear_time, caught, p_questions, p_correct, p_quiz_time)["stars"])

func is_level_unlocked(p_level: int) -> bool:
	if DevMode.enabled and DevMode.unlock_all_levels:
		return true
	return p_level <= max_cleared_level

func mark_level_cleared(p_level: int) -> void:
	max_cleared_level = maxi(max_cleared_level, mini(p_level + 1, MAX_LEVEL))

func star_best(p_level: int) -> int:
	return int(level_stars.get(p_level, 0))

## C2：只在冲星分更高时覆盖，避免“重开一把更差”把最佳成绩洗掉。
func record_level_best(p_level: int, score: float, clear_time: float, acc: float) -> void:
	var key := int(p_level)
	var prev: Dictionary = level_best.get(key, {})
	if prev.is_empty() or score > float(prev.get("score", -1.0)):
		level_best[key] = {"score": score, "time": clear_time, "acc": acc}

func level_best_of(p_level: int) -> Dictionary:
	return level_best.get(int(p_level), {})

func award_stars(p_level: int, gained: int) -> int:
	var s := clampi(gained, 0, MAX_STARS_PER_LEVEL)
	var best := star_best(p_level)
	if s <= best:
		return 0
	var gain := s - best
	level_stars[p_level] = s
	stars += gain
	stars_changed.emit()
	return gain

func total_stars_earned() -> int:
	var total := 0
	for k in level_stars:
		total += int(level_stars[k])
	return total

func upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))

func upgrade_max(key: String) -> int:
	return int(UPGRADE_DEFS.get(key, {}).get("max", 0))

func upgrade_cost(key: String) -> int:
	return int(UPGRADE_DEFS.get(key, {}).get("cost", 0))

func can_buy(key: String) -> bool:
	if not UPGRADE_DEFS.has(key):
		return false
	if upgrade_level(key) >= upgrade_max(key):
		return false
	return stars >= upgrade_cost(key)

func buy_upgrade(key: String) -> bool:
	if not can_buy(key):
		return false
	stars -= upgrade_cost(key)
	upgrades[key] = upgrade_level(key) + 1
	_recompute_derived()
	return true

func _recompute_derived() -> void:
	max_warnings = 3 + upgrade_level("warnings")
	warnings = clampi(warnings, 0, max_warnings)
	inventory_changed.emit()

func remove_item_at(index: int) -> String:
	if index < 0 or index >= inventory.size():
		return ""
	var slot: Dictionary = inventory[index]
	var item_id := String(slot.get("id", ""))
	var left := int(slot.get("count", 1)) - 1
	if left > 0:
		slot["count"] = left
		inventory_slot_changed.emit(index)
	else:
		inventory.remove_at(index)
	inventory_changed.emit()
	return item_id

func inventory_item_id(index: int) -> String:
	if index < 0 or index >= inventory.size():
		return ""
	return String(inventory[index].get("id", ""))

func inventory_item_count(index: int) -> int:
	if index < 0 or index >= inventory.size():
		return 0
	return int(inventory[index].get("count", 1))

func inventory_find(item_id: String) -> int:
	for i in inventory.size():
		if String(inventory[i].get("id", "")) == item_id:
			return i
	return -1

func move_inventory_slot(from_index: int, to_index: int) -> bool:
	if from_index == to_index:
		return false
	if from_index < 0 or to_index < 0:
		return false
	if from_index >= inventory.size() or to_index >= inventory.size():
		return false
	var tmp: Dictionary = inventory[from_index]
	inventory[from_index] = inventory[to_index]
	inventory[to_index] = tmp
	inventory_slot_changed.emit(from_index)
	inventory_slot_changed.emit(to_index)
	inventory_changed.emit()
	return true

func item_def(item_id: String) -> ItemDef:
	if _item_def_cache.has(item_id):
		return _item_def_cache[item_id]
	var def := ItemDef.from_dict(item_id, ITEM_DEFS.get(item_id, {}))
	_item_def_cache[item_id] = def
	return def

func get_item_def(item_id: String) -> Dictionary:
	return ITEM_DEFS.get(item_id, {})


## G5：道具稀有度与加权掉落。
func item_rarity(item_id: String) -> String:
	return String(ITEM_RARITY.get(item_id, "common"))

func rarity_def(rarity: String) -> Dictionary:
	return RARITY_DEFS.get(rarity, RARITY_DEFS["common"])

func roll_rarity(rng: RandomNumberGenerator = null) -> String:
	var roll: int = rng.randi_range(1, 100) if rng != null else randi_range(1, 100)
	var acc := 0
	for key in ["common", "rare", "epic", "legendary"]:
		acc += int(RARITY_DEFS[key]["weight"])
		if roll <= acc:
			return String(key)
	return "common"

func pick_loot(rng: RandomNumberGenerator = null) -> String:
	var rarity := roll_rarity(rng)
	var pool: Array[String] = []
	for id in ITEM_RARITY.keys():
		if String(ITEM_RARITY[id]) == rarity and ITEM_DEFS.has(id) and bool(ITEM_DEFS[id].get("drop_pool", true)):
			pool.append(String(id))
	if pool.is_empty():
		pool.append("coffee")
	var idx: int = rng.randi_range(0, pool.size() - 1) if rng != null else randi_range(0, pool.size() - 1)
	return pool[idx]

func monster_kill_required(role_name: String) -> int:
	match role_name:
		"slime", "mimic":
			return 1
		"skeleton", "zombie":
			return 2
		"puppet", "grotesque", "impostor":
			return 3
		"minotaur":
			return 4
	return 0

func judge_hammer_stage() -> int:
	if monsters_killed_run >= JUDGE_HAMMER_STAGE_KILLS[1]:
		return 2
	if monsters_killed_run >= JUDGE_HAMMER_STAGE_KILLS[0]:
		return 1
	return 0

func judge_hammer_stage_name() -> String:
	return ["短形态", "中形态", "长形态"][judge_hammer_stage()]

func judge_hammer_range() -> float:
	return JUDGE_HAMMER_RANGE[judge_hammer_stage()]

func judge_hammer_cooldown_for_stage() -> float:
	return JUDGE_HAMMER_STAGE_COOLDOWN[judge_hammer_stage()]

func judge_hammer_effect_color() -> Color:
	return [
		Color(0.82, 0.72, 0.55),
		Color(0.91, 0.43, 0.23),
		Color(0.92, 0.12, 0.20),
	][judge_hammer_stage()]

func judge_hammer_hits_required(role_name: String) -> int:
	return maxi(1, monster_kill_required(role_name) - judge_hammer_stage())

func record_monster_kill(_role_name: String) -> bool:
	if practice_mode:
		return false
	monsters_killed_run += 1
	if monsters_killed_run >= MONSTER_KILLS_FOR_BAD_ENDING and not bool(story_flags.get("bad_ending_unlocked", false)):
		story_flags["bad_ending_unlocked"] = true
		return true
	return false

func bad_ending_unlocked() -> bool:
	return bool(story_flags.get("bad_ending_unlocked", false))


## G11：加残页；每满 5 张自动换 1 个提示符，返回本次换到的提示符数量。
func add_residual_page(count: int = 1) -> int:
	residual_pages += maxi(0, count)
	var gained := 0
	while residual_pages >= PAGES_PER_HINT:
		residual_pages -= PAGES_PER_HINT
		hint_tokens += 1
		gained += 1
	return gained

## C4：登记一个限时效果，HUD 会显示竖向剩余时间 + 秒数。
func set_effect(effect_id: String, duration: float, label: String) -> void:
	active_effects[effect_id] = {"time": maxf(0.05, duration), "max": maxf(0.05, duration), "label": label}

func tick_effects(delta: float) -> void:
	if active_effects.is_empty():
		return
	for key in active_effects.keys():
		var e: Dictionary = active_effects[key]
		e["time"] = float(e["time"]) - delta
		if float(e["time"]) <= 0.0:
			active_effects.erase(key)

## C10：记录一道错题（题干 + 正确答案），最多留 5 条。
func record_wrong(q: Dictionary) -> void:
	if q.is_empty():
		return
	if wrong_questions.size() >= 5:
		wrong_questions.pop_front()
	wrong_questions.append({
		"prompt": String(q.get("prompt", "")),
		"answer": String(q.get("answer", "")),
	})

func set_ability(key: String, value: int = 1) -> void:
	abilities[key] = value

func ability(key: String) -> int:
	return int(abilities.get(key, 0))

func get_phase_label() -> String:
	match phase:
		"morning": return "上午"
		"noon": return "中午"
		"afternoon": return "下午"
		"evening": return "傍晚"
	return "白天"

func get_random_phase() -> void:
	var phases: Array[String] = ["morning", "noon", "afternoon", "evening"]
	phase = phases.pick_random()
