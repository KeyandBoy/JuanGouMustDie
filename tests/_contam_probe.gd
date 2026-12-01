extends Node

## 第二层认知污染探针（P2）。
## 验证：四档阈值 / 敌人与抓人圈倍率 / 空虚衰减 / 污染来源（答对答错、刑房祭坛、被抓）/
## HUD 紫条显隐 / 全屏降饱和参数 / 小地图假标记 / 答题篡改高亮。
## 运行：& $G --headless --path . --quit-after 120000 res://tests/_contam_probe.tscn

const SEED := 424242

var failures: Array[String] = []

func _check(ok: bool, label: String) -> void:
	if ok:
		print("  PASS: ", label)
	else:
		failures.append(label)
		print("  FAIL: ", label)

func _ready() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var inst = scene.instantiate()
	add_child(inst)
	for i in 4:
		await get_tree().process_frame
	if inst.menu_layer != null:
		inst.menu_layer.queue_free()
	GameState.tutorial_active = false
	GameState.start_run("junior", ["math"])
	GameState.seed_value = SEED

	# ---------- 1. 四档阈值 ----------
	var cases := [
		[0.0, 0], [24.9, 0], [25.0, 1], [49.9, 1], [50.0, 2],
		[74.9, 2], [75.0, 3], [99.9, 3], [100.0, 4],
	]
	GameState.set_level(6)
	for c in cases:
		GameState.contamination = float(c[0])
		_check(GameState.contamination_tier() == int(c[1]),
			"污染 %.1f 档位 = %d（实测 %d）" % [float(c[0]), int(c[1]), GameState.contamination_tier()])
	_check(GameState.contamination_tier_name() == "同化", "100 档位名 = 同化")

	# ---------- 2. 敌人 / 抓人圈 / 空虚衰减 ----------
	GameState.set_level(1)
	GameState.contamination = 100.0
	_check(is_equal_approx(GameState.enemy_buff(), 1.0), "第一层 enemy_buff 恒 1.0")
	_check(is_equal_approx(GameState.catch_buff(), 1.0), "第一层 catch_buff 恒 1.0")
	_check(is_equal_approx(GameState.emptiness_decay_rate(), 1.0), "第一层空虚衰减恒 1.0")

	GameState.set_level(6)
	GameState.contamination = 0.0
	_check(is_equal_approx(GameState.enemy_buff(), 1.0), "2层 0 污染 enemy_buff = 1.0")
	_check(is_equal_approx(GameState.catch_buff(), 1.0), "2层 0 污染 catch_buff = 1.0")
	_check(is_equal_approx(GameState.emptiness_decay_rate(), 0.4), "2层 0 污染空虚衰减 = 0.4")
	GameState.contamination = 50.0
	_check(is_equal_approx(GameState.enemy_buff(), 1.2), "2层 50 污染 enemy_buff = 1.2")
	_check(is_equal_approx(GameState.catch_buff(), 1.1), "2层 50 污染 catch_buff = 1.1")
	_check(is_equal_approx(GameState.emptiness_decay_rate(), 1.2), "2层 50 污染空虚衰减 = 1.2")
	GameState.contamination = 100.0
	_check(is_equal_approx(GameState.enemy_buff(), 1.4), "2层 100 污染 enemy_buff = 1.4")
	_check(is_equal_approx(GameState.catch_buff(), 1.2), "2层 100 污染 catch_buff = 1.2")
	_check(is_equal_approx(GameState.emptiness_decay_rate(), 2.0), "2层 100 污染空虚衰减 = 2.0")

	# ---------- 3. 进入 6F，测污染来源 ----------
	GameState.set_level(6)
	GameState.contamination = 50.0
	inst._setup_level()
	await get_tree().process_frame
	var map = inst.map
	_check(GameState.world == 2, "6F world = 2")

	# 答对 −2 / 答错 +6
	GameState.contamination = 50.0
	inst._on_answered(true)
	_check(absf(GameState.contamination - 48.0) < 0.01,
		"答对污染 −2（实测 %.2f）" % GameState.contamination)
	inst._on_answered(false)
	_check(absf(GameState.contamination - 54.0) < 0.01,
		"答错污染 +6（实测 %.2f）" % GameState.contamination)

	# 刑房 +2/s、祭坛 +3/s（直接放到该房型里跑一帧）
	var torture_i: int = map.room_types.find("torture")
	var altar_i: int = map.room_types.find("altar")
	if torture_i >= 0:
		inst.player.position = map.rooms[torture_i].get_center()
		GameState.contamination = 40.0
		inst._update_contamination(1.0)
		_check(absf(GameState.contamination - 42.0) < 0.01,
			"刑房每秒 +2（实测 %.2f）" % GameState.contamination)
	else:
		_check(false, "本层存在刑房（torture）")
	if altar_i >= 0:
		inst.player.position = map.rooms[altar_i].get_center()
		GameState.contamination = 40.0
		inst._update_contamination(1.0)
		_check(absf(GameState.contamination - 43.0) < 0.01,
			"祭坛每秒 +3（实测 %.2f）" % GameState.contamination)
	else:
		_check(false, "本层存在祭坛（altar）")

	# 安全屋不涨污染
	var safe_i: int = map.safe_room_indices[0] if not map.safe_room_indices.is_empty() else -1
	if safe_i >= 0:
		inst.player.position = map.rooms[safe_i].get_center()
		GameState.in_safe_room = true
		GameState.contamination = 40.0
		inst._update_contamination(1.0)
		_check(absf(GameState.contamination - 40.0) < 0.01,
			"安全屋内不结算污染（实测 %.2f）" % GameState.contamination)
		GameState.in_safe_room = false
	else:
		_check(false, "6F 有安全屋")

	# 被抓 +18（走探索分支，需要玩家不在答题中）
	GameState.contamination = 20.0
	GameState.run_state = GameState.RunState.EXPLORING
	inst._on_player_caught(null)
	_check(absf(GameState.contamination - 38.0) < 0.01,
		"被抓污染 +18（实测 %.2f）" % GameState.contamination)

	# ---------- 4. HUD 紫条 & 全屏降饱和 ----------
	GameState.contamination = 40.0
	inst.hud._refresh_contamination(GameState.contamination)
	_check(inst.hud.contamination_bar.visible and inst.hud.contamination_label.visible,
		"第二层 HUD 污染条显示")
	_check(inst.hud.contamination_label.text.contains("错视"),
		"HUD 档位文字 = 错视（%s）" % inst.hud.contamination_label.text)
	inst._update_contam_visual()
	_check(inst.contam_rect.visible, "第二层开启全屏降饱和层")
	var sat: float = float(inst.contam_mat.get_shader_parameter("saturation"))
	_check(absf(sat - 0.6) < 0.01, "40 污染饱和度 = 0.6（实测 %.2f）" % sat)
	GameState.contamination = 100.0
	inst._update_contam_visual()
	sat = float(inst.contam_mat.get_shader_parameter("saturation"))
	_check(absf(sat) < 0.01, "100 污染饱和度 = 0（实测 %.2f）" % sat)
	_check(bool(inst._contam_unison_shown), "100 污染触发一次同化演出")

	GameState.set_level(1)
	inst.hud._refresh_contamination(GameState.contamination)
	_check(not inst.hud.contamination_bar.visible, "第一层 HUD 污染条隐藏")
	inst._update_contam_visual()
	_check(not inst.contam_rect.visible, "第一层关闭全屏降饱和层")

	# ---------- 5. 小地图假标记（错视档 ≥25） ----------
	GameState.set_level(6)
	inst._setup_level()
	await get_tree().process_frame
	map = inst.map
	GameState.in_safe_room = false
	inst.player.position = map._walkable_center(map.rooms[map.entry_room_index], map.entry_room_index)
	GameState.contamination = 30.0
	inst.minimap._fake_timer = 0.0
	inst.minimap._update_fake_blips(0.01)
	_check(inst.minimap._fake_blips.size() >= 2 and inst.minimap._fake_blips.size() <= 4,
		"错视档刷 2~4 个假标记（实测 %d）" % inst.minimap._fake_blips.size())
	var zi: int = map.zone_index_at(inst.player.position)
	var inside := true
	if zi >= 0:
		for b in inst.minimap._fake_blips:
			if not map.zone_rects[zi].has_point(Vector2(b["pos"])):
				inside = false
	_check(inside, "假标记都落在当前区域内")
	GameState.contamination = 10.0
	inst.minimap._update_fake_blips(0.1)
	_check(inst.minimap._fake_blips.is_empty(), "清醒档不刷假标记")

	# ---------- 6. 答题篡改（≥75 闪错误项 0.4s） ----------
	GameState.contamination = 80.0
	var q := {"type": "choice", "prompt": "1+1=?", "options": ["2", "3", "4"], "answer": "2"}
	inst.quiz.open(q)
	await get_tree().process_frame
	var flashed := 0
	for b in inst.quiz._option_buttons:
		if is_instance_valid(b) and b.has_theme_color_override("font_color"):
			flashed += 1
	_check(flashed == 1, "篡改档恰好闪 1 个错误选项（实测 %d）" % flashed)
	await get_tree().create_timer(0.55).timeout
	var still := 0
	for b in inst.quiz._option_buttons:
		if is_instance_valid(b) and b.has_theme_color_override("font_color"):
			still += 1
	_check(still == 0, "0.4 秒后高亮恢复（残留 %d）" % still)
	if inst.quiz.is_open:
		inst.quiz.close()
	GameState.contamination = 0.0

	print("")
	if failures.is_empty():
		print("CONTAM_PROBE: ALL PASSED")
	else:
		print("CONTAM_PROBE: %d FAILED" % failures.size())
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
