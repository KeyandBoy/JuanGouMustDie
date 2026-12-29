extends Node

var watch_inst = null
var watch_active := false
var watch_inside := false

func _process(_delta: float) -> void:
	if watch_active and not watch_inside and watch_inst != null:
		if watch_inst._obstacle_ahead(watch_inst.player.position):
			watch_inside = true

func _ready() -> void:
	var failures: Array[String] = []

	_check(GameState != null, "GameState autoload exists", failures)
	_check(QuestionBank != null, "QuestionBank autoload exists", failures)
	_check(SaveManager != null, "SaveManager autoload exists", failures)

	var math_count := QuestionBank.get_question_count("junior", "math")
	_check(math_count > 0, "junior math has questions (%d)" % math_count, failures)

	var q := QuestionBank.pick_question("junior", ["math"])
	_check(not q.is_empty(), "pick_question returns a question", failures)
	_check(q.has("prompt") and q.has("answer"), "question has prompt and answer", failures)

	var q2 := QuestionBank.pick_question("junior", ["math", "english"], {q.get("id", ""): true})
	_check(not q2.is_empty() and q2.get("id", "") != q.get("id", ""), "exclude works", failures)

	var r := QuestionBank.import_csv("grade,subject,type,prompt,opt1,opt2,opt3,opt4,answer\njunior,math,choice,2+2=?,1,2,3,4,3\njunior,math,fill,3+3=?,,,,,6\n")
	_check(r.get("ok", false) and r.get("added", 0) == 2, "CSV import adds 2 questions (got %d)" % r.get("added", 0), failures)

	var json_text := JSON.stringify({"questions": [{"grade": "primary", "subject": "math", "type": "fill", "prompt": "导入测试题", "answer": "42"}]})
	var rj := QuestionBank.import_json(json_text)
	_check(rj.get("ok", false) and rj.get("added", 0) == 1, "JSON import adds 1 question", failures)

	var conv_ok := true
	var conv_n := 0
	for i in 8:
		var cq: Dictionary = QuestionBank.pick_question("junior", ["math", "english", "physics"])
		if cq.is_empty():
			conv_ok = false
			continue
		var opts = cq.get("options", [])
		conv_n += 1
		if String(cq.get("type", "")) != "choice" or not (opts is Array) or opts.size() < 4:
			conv_ok = false
		elif not opts.has(String(cq.get("answer", ""))):
			conv_ok = false
	_check(conv_ok and conv_n == 8, "picked questions all choice with 4 options + answer included", failures)

	var total := QuestionBank.get_total_count()
	_check(total >= 200, "tiered bank has >=200 questions (%d)" % total, failures)
	var all_tiers := true
	for t in range(1, 8):
		if QuestionBank.get_tier_count(t) < 20:
			all_tiers = false
	_check(all_tiers, "all 7 tiers populated", failures)

	var prompts := {}
	var dup := 0
	var empty_prompt := 0
	var bad_struct := 0
	for t in QuestionBank.tiers:
		for cq2 in QuestionBank.tiers[t]:
			var p2 := String(cq2.get("prompt", "")).strip_edges()
			if p2 == "":
				empty_prompt += 1
			elif prompts.has(p2):
				dup += 1
			prompts[p2] = true
			var typ2 := String(cq2.get("type", ""))
			var ans2 := String(cq2.get("answer", "")).strip_edges()
			if ans2 == "":
				bad_struct += 1
			elif typ2 == "choice":
				var ch2: Array = cq2.get("options", [])
				if ch2.size() != 4 or not ch2.has(ans2):
					bad_struct += 1
	_check(empty_prompt == 0, "content: no empty prompts (%d)" % empty_prompt, failures)
	_check(dup == 0, "content: no duplicate prompts (%d)" % dup, failures)
	_check(bad_struct == 0, "content: choice questions have 4 options incl. answer (%d bad)" % bad_struct, failures)

	var idx_hist := [0, 0, 0, 0]
	var pos_checked := 0
	for t in QuestionBank.tiers:
		for cq4 in QuestionBank.tiers[t]:
			var o4: Array = cq4.get("options", [])
			var ai4 := o4.find(String(cq4.get("answer", "")))
			if o4.size() == 4 and ai4 >= 0:
				idx_hist[ai4] += 1
				pos_checked += 1
	var max_share := 0.0
	for n in idx_hist:
		max_share = maxf(max_share, float(n) / float(maxi(pos_checked, 1)))
	_check(pos_checked >= 200 and max_share <= 0.45, "answer positions balanced (%d checked, max %.0f%%)" % [pos_checked, max_share * 100.0], failures)

	var warmup_ok := true
	for i in 30:
		var wq: Dictionary = QuestionBank.pick_tiered(0)
		var wt := int(wq.get("tier", 0))
		if wt < 1 or wt > 2:
			warmup_ok = false
			break
	_check(warmup_ok, "first 3 answers only draw tiers 1-2", failures)

	var high := 0
	for i in 60:
		var hq: Dictionary = QuestionBank.pick_tiered(10)
		if int(hq.get("tier", 0)) >= 3:
			high += 1
	_check(high > 0, "later answers can draw tier 3+ (%d/60)" % high, failures)

	var repeat := false
	var seen_ids: Array[String] = []
	for i in 10:
		var rq: Dictionary = QuestionBank.pick_tiered(10)
		var rid := String(rq.get("id", ""))
		if seen_ids.has(rid):
			repeat = true
		seen_ids.append(rid)
	_check(not repeat, "recent questions are not repeated", failures)

	# --- 程序化随机数学题（scripts/math_gen.gd）---
	QuestionBank.reset_recent()
	var gen = QuestionBank.math_gen
	var gen_empty := 0
	var gen_bad := 0
	var gen_terms_bad := 0
	var gen_eval_bad := 0
	var gen_opt_bad := 0
	for t in range(1, 8):
		var spec: Dictionary = gen.spec_for(t)
		var want_terms := int(spec["terms"])
		var cap := int(spec["max"])
		for i in 200:
			var gq: Dictionary = gen.make(t)
			if gq.is_empty():
				gen_empty += 1
				continue
			var ans := String(gq.get("answer", ""))
			var opts: Array = gq.get("options", [])
			if not ans.is_valid_int() or int(ans) < 1 or int(ans) > cap:
				gen_bad += 1
			var prompt := String(gq.get("prompt", ""))
			if not prompt.ends_with(" = ?"):
				gen_bad += 1
			if opts.size() != 4:
				gen_opt_bad += 1
				continue
			var uniq := {}
			var opt_range_bad := false
			for o in opts:
				var os := String(o)
				uniq[os] = true
				if not os.is_valid_int() or int(os) < 0 or int(os) > cap:
					opt_range_bad = true
			if uniq.size() != 4 or not opts.has(ans) or opt_range_bad:
				gen_opt_bad += 1
			var body := prompt.trim_suffix(" = ?")
			var parts := body.split(" ", false)
			var terms: Array = []
			var ops: Array = []
			for pi in parts.size():
				if pi % 2 == 0:
					terms.append(int(parts[pi]))
				else:
					ops.append(String(parts[pi]))
			if terms.size() != want_terms or ops.size() != want_terms - 1:
				gen_terms_bad += 1
				continue
			var ev := gen.evaluate(terms, ops, cap)
			if not bool(ev.get("ok", false)) or int(ev.get("value", -1)) != int(ans):
				gen_eval_bad += 1
	_check(gen_empty == 0, "generated math: all 7 tiers generate (%d empty out of 1400)" % gen_empty, failures)
	_check(gen_bad == 0, "generated math: positive int answers within cap (%d bad)" % gen_bad, failures)
	_check(gen_terms_bad == 0, "generated math: term count matches tier spec (%d bad)" % gen_terms_bad, failures)
	_check(gen_eval_bad == 0, "generated math: eval ok, exact division, mid values within cap (%d bad)" % gen_eval_bad, failures)
	_check(gen_opt_bad == 0, "generated math: 4 unique in-range options incl. answer (%d bad)" % gen_opt_bad, failures)

	QuestionBank.reset_recent()
	var gen_hits := 0
	for i in 300:
		var sq: Dictionary = QuestionBank.pick_tiered(10)
		if bool(sq.get("generated", false)):
			gen_hits += 1
	var gen_ratio := float(gen_hits) / 300.0
	_check(gen_hits > 0 and gen_ratio >= 0.22 and gen_ratio <= 0.45, "generated math ratio ~1/3 (%d/300 = %.0f%%)" % [gen_hits, gen_ratio * 100.0], failures)
	_check(gen_hits < 300, "fixed questions still appear alongside generated (%d/300 generated)" % gen_hits, failures)

	QuestionBank.reset_recent()
	var warm_bad := 0
	for i in 120:
		var wq2: Dictionary = QuestionBank.pick_tiered(0)
		if bool(wq2.get("generated", false)):
			var wt := int(wq2.get("tier", 0))
			var wb := String(wq2.get("prompt", "")).trim_suffix(" = ?")
			if int(gen.spec_for(wt)["terms"]) != 2 or wb.split(" ", false).size() != 3:
				warm_bad += 1
	_check(warm_bad == 0, "warmup generated questions stay 2-term (%d bad)" % warm_bad, failures)

	QuestionBank.reset_recent()
	var gen_ids := {}
	var dup_gen := 0
	for i in 100:
		var dq: Dictionary = gen.make(5)
		var did := String(dq.get("id", ""))
		if did.is_empty() or gen_ids.has(did):
			dup_gen += 1
		gen_ids[did] = true
	_check(dup_gen == 0, "generated math: 100 consecutive draws are unique (%d dup)" % dup_gen, failures)

	GameState.start_run("junior", ["math"])
	_check(GameState.run_state == GameState.RunState.EXPLORING, "start_run -> EXPLORING", failures)
	_check(is_equal_approx(GameState.emptiness, 60.0), "new run starts with 60 sanity", failures)
	_check(is_equal_approx(GameState.dash_energy, GameState.dash_max_value()),
		"new run starts with full dash energy", failures)
	_check(GameState.study == 0.0, "study starts at 0", failures)

	_check(is_equal_approx(GameState.study_goal, 5.0), "level 1 goal is 5 net-correct (%.1f)" % GameState.study_goal, failures)
	GameState.answer_efficiency = 1.0
	for i in 5:
		GameState.on_correct_answer()
	_check(GameState.study >= 5.0, "5 correct answers reach level 1 goal (%.1f)" % GameState.study, failures)
	_check(GameState.run_state == GameState.RunState.CLEARED, "goal reached -> CLEARED", failures)
	_check(GameState.quiz_correct == 5, "quiz_correct tracks", failures)

	GameState.set_level(4)
	_check(is_equal_approx(GameState.study_goal, 15.0), "level 4 goal is 15 (%.1f)" % GameState.study_goal, failures)
	GameState.set_level(5)
	_check(is_equal_approx(GameState.study_goal, 20.0), "level 5 goal is 20 (%.1f)" % GameState.study_goal, failures)
	GameState.set_level(1)
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.study = 3.0
	GameState.on_wrong_answer()
	_check(is_equal_approx(GameState.study, 2.0), "wrong answer removes 1 progress (%.1f)" % GameState.study, failures)
	GameState.study = 0.0
	GameState.on_wrong_answer()
	_check(GameState.study == 0.0, "wrong answer never goes below 0 (%.1f)" % GameState.study, failures)

	GameState.start_run("junior", ["math"])
	GameState.answer_efficiency = 1.0
	var hot_seen: Array[int] = []
	var on_hot := func(lv: int) -> void: hot_seen.append(lv)
	GameState.hot_changed.connect(on_hot)
	_check(GameState.hot_level() == 0, "hot: starts at 0", failures)
	_check(is_equal_approx(GameState.hot_multiplier(), 1.0), "hot: multiplier 1.0 at start", failures)
	GameState.on_correct_answer()
	GameState.on_correct_answer()
	_check(GameState.hot_level() == 0, "hot: 2 correct stays 0 (%d)" % GameState.hot_level(), failures)
	GameState.on_correct_answer()
	_check(GameState.hot_level() == 1, "hot: 3 correct -> I (%d)" % GameState.hot_level(), failures)
	_check(is_equal_approx(GameState.hot_multiplier(), 1.1), "hot: 3 correct -> x1.1 (%.2f)" % GameState.hot_multiplier(), failures)
	for i in 3:
		GameState.on_correct_answer()
	_check(GameState.hot_level() == 2, "hot: 6 correct -> II (%d)" % GameState.hot_level(), failures)
	_check(is_equal_approx(GameState.hot_multiplier(), 1.2), "hot: 6 correct -> x1.2 (%.2f)" % GameState.hot_multiplier(), failures)
	for i in 3:
		GameState.on_correct_answer()
	_check(GameState.hot_level() == 3, "hot: 9 correct -> III (%d)" % GameState.hot_level(), failures)
	_check(is_equal_approx(GameState.hot_multiplier(), 1.3), "hot: 9 correct -> x1.3 (%.2f)" % GameState.hot_multiplier(), failures)
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.study = 0.0
	GameState.on_correct_answer()
	_check(is_equal_approx(GameState.study, 1.3), "hot: III gain x1.3 (%.2f)" % GameState.study, failures)
	GameState.on_wrong_answer()
	_check(GameState.hot_level() == 0, "hot: wrong answer breaks to 0 (%d)" % GameState.hot_level(), failures)
	_check(hot_seen.has(1) and hot_seen.has(2) and hot_seen.has(3), "hot: hot_changed emits 1/2/3 (%s)" % str(hot_seen), failures)
	GameState.hot_changed.disconnect(on_hot)
	GameState.correct_streak = 5
	GameState.break_hot()
	_check(GameState.hot_level() == 0, "hot: break_hot resets streak", failures)

	GameState.inventory.clear()
	GameState.upgrades.clear()
	GameState.stars = 99
	_check(GameState.item_capacity() == 1, "base capacity is 1 (%d)" % GameState.item_capacity(), failures)
	_check(GameState.add_item("coffee"), "add_item accepts known id", failures)
	_check(not GameState.add_item("bread"), "inventory caps at base capacity", failures)
	_check(GameState.buy_upgrade("capacity"), "buy capacity upgrade", failures)
	_check(GameState.buy_upgrade("capacity"), "buy capacity upgrade 2", failures)
	_check(GameState.item_capacity() == 3, "capacity upgrades to 3 (%d)" % GameState.item_capacity(), failures)
	GameState.add_item("bread")
	GameState.add_item("smoke")
	_check(not GameState.add_item("shoes"), "inventory caps at 3", failures)
	_check(GameState.inventory.size() == 3, "inventory holds 3 (%d)" % GameState.inventory.size(), failures)
	_check(GameState.inventory_item_id(0) == "coffee" and GameState.inventory_item_count(0) == 1, "slot api reads id/count", failures)
	var slot_hits: Array[int] = []
	var on_slot := func(i: int): slot_hits.append(i)
	GameState.inventory_slot_changed.connect(on_slot)
	_check(GameState.move_inventory_slot(0, 2) and GameState.inventory_item_id(2) == "coffee", "move_inventory_slot swaps", failures)
	GameState.inventory_slot_changed.disconnect(on_slot)
	_check(slot_hits.has(0) and slot_hits.has(2), "slot_changed emits both indices (%s)" % str(slot_hits), failures)
	_check(GameState.item_def("coffee").display_name == "咖啡" and GameState.item_def("coffee").stack_max >= 1, "item_def resource resolves", failures)
	GameState.move_inventory_slot(2, 0)
	_check(GameState.remove_item_at(0) == "coffee", "remove_item_at returns id", failures)
	_check(GameState.ability("notes") == 0, "abilities default to 0", failures)
	GameState.set_ability("notes")
	_check(GameState.ability("notes") == 1, "set_ability stores", failures)
	_check(not GameState.exam_hint, "exam hint locked by default", failures)
	_check(not GameState.get_item_def("intel").is_empty(), "intel item defined", failures)
	_check(GameState.get_item_def("judge_hammer").get("kind", "") == "active", "judge hammer is an active skill", failures)
	_check(GameState.get_item_def("mutation_stabilizer").get("kind", "") == "story" and
		not bool(GameState.get_item_def("mutation_stabilizer").get("drop_pool", true)),
		"mutation stabilizer is a story-only drop, not random loot", failures)
	_check(GameState.monster_kill_required("slime") == 1 and GameState.monster_kill_required("zombie") == 2 and GameState.monster_kill_required("impostor") == 3 and GameState.monster_kill_required("minotaur") == 4, "judge hammer monster hit tiers", failures)
	var old_kills := GameState.monsters_killed_run
	var old_bad_unlock: Variant = GameState.story_flags.get("bad_ending_unlocked", null)
	GameState.monsters_killed_run = 11
	var hammer_short_icon := UiIcons.item("judge_hammer")
	_check(GameState.judge_hammer_stage() == 0 and GameState.judge_hammer_range() == 84.0 and
		GameState.judge_hammer_hits_required("minotaur") == 4 and hammer_short_icon != null and
		hammer_short_icon.resource_path.ends_with("judge_hammer_short.png"),
		"judge hammer short form stats and icon", failures)
	GameState.monsters_killed_run = 12
	var hammer_mid_icon := UiIcons.item("judge_hammer")
	_check(GameState.judge_hammer_stage() == 1 and GameState.judge_hammer_range() == 104.0 and
		GameState.judge_hammer_cooldown_for_stage() == 14.0 and
		GameState.judge_hammer_hits_required("minotaur") == 3 and hammer_mid_icon != null and
		hammer_mid_icon.resource_path.ends_with("judge_hammer_mid.png"),
		"judge hammer grows to mid form at 12 kills and swaps icon", failures)
	GameState.monsters_killed_run = 29
	_check(GameState.judge_hammer_stage() == 1, "judge hammer remains mid form until 30 kills", failures)
	GameState.monsters_killed_run = 30
	var hammer_long_icon := UiIcons.item("judge_hammer")
	_check(GameState.judge_hammer_stage() == 2 and GameState.judge_hammer_range() == 124.0 and
		GameState.judge_hammer_cooldown_for_stage() == 16.0 and
		GameState.judge_hammer_hits_required("minotaur") == 2 and hammer_long_icon != null and
		hammer_long_icon.resource_path.ends_with("judge_hammer_long.png"),
		"judge hammer long form stats and icon at 30 kills", failures)
	GameState.monsters_killed_run = 0
	GameState.story_flags.erase("bad_ending_unlocked")
	var bad_unlock_fired := false
	for _i in GameState.MONSTER_KILLS_FOR_BAD_ENDING:
		bad_unlock_fired = GameState.record_monster_kill("slime")
	_check(GameState.bad_ending_unlocked() and bad_unlock_fired and GameState.judge_hammer_stage() == 2,
		"30 kills unlock bad ending and reach long hammer form", failures)
	GameState.monsters_killed_run = old_kills
	if old_bad_unlock == null:
		GameState.story_flags.erase("bad_ending_unlocked")
	else:
		GameState.story_flags["bad_ending_unlocked"] = old_bad_unlock
	GameState.intel_reveal_timer = 5.0
	_check(GameState.intel_reveal_timer > 0.0, "intel reveal timer settable", failures)
	GameState.intel_reveal_timer = 0.0

	GameState.warnings = 0
	GameState.emptiness = 50
	GameState.study = 0
	GameState.run_state = GameState.RunState.EXPLORING
	for i in 3:
		GameState.add_warning()
	_check(GameState.run_state == GameState.RunState.GAMEOVER, "3 warnings -> GAMEOVER", failures)

	GameState.warnings = 0
	GameState.emptiness = 1.5
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.on_wrong_answer()
	_check(GameState.run_state == GameState.RunState.EXPLORING and is_equal_approx(GameState.emptiness, 5.5),
		"wrong answer restores sanity and prevents emptiness gameover (%.1f)" % GameState.emptiness, failures)
	_check(GameState.correct_streak == 0, "wrong answer resets streak", failures)
	GameState.run_state = GameState.RunState.GAMEOVER

	var ok_save := SaveManager.save_run()
	_check(ok_save, "save_run works", failures)
	var ok_load := SaveManager.load_run()
	_check(ok_load, "load_run works", failures)

	var map_script = load("res://scripts/school_map.gd")
	var probe: Node2D = map_script.new()
	add_child(probe)
	for s in [7, 21, 99, 2024, 31337]:
		probe.generate(s, 0)
		var rc: int = probe.rooms.size()
		_check(rc >= 6 and rc <= 10, "seed %d room count %d in 6..10" % [s, rc], failures)
		_check(probe.is_connected_plan(), "seed %d plan connected" % s, failures)
		_check(probe.desks.size() > 0, "seed %d has desks (%d)" % [s, probe.desks.size()], failures)
		var astar_ok := true
		for ri in probe.rooms.size():
			var target: Vector2 = probe._walkable_center(probe.rooms[ri])
			var p: PackedVector2Array = probe.find_path(probe.exit_pos, target)
			if p.is_empty() or p[p.size() - 1].distance_to(target) > 40.0:
				astar_ok = false
				break
			var origin: Vector2 = probe.exit_pos
			for pi in p.size():
				var steps: int = maxi(1, int(origin.distance_to(p[pi]) / 3.0))
				for st in range(1, steps + 1):
					if not probe.is_walkable(origin.lerp(p[pi], float(st) / float(steps))):
						astar_ok = false
						break
				if not astar_ok:
					break
				origin = p[pi]
			if not astar_ok:
				break
		_check(astar_ok, "seed %d astar path is walkable and reaches every room" % s, failures)
		var floor_cells := 0
		var floor_expected := 0
		if probe._floor_layer != null:
			floor_cells = probe._floor_layer.get_used_cells().size()
		for v in probe.grid:
			if v == probe.FLOOR:
				floor_expected += 1
		_check(probe._floor_layer != null and probe._wall_layer != null, "seed %d tilemap layers exist" % s, failures)
		_check(floor_cells == floor_expected, "seed %d tilemap covers all floor cells (%d/%d)" % [s, floor_cells, floor_expected], failures)

	probe.generate(7, 0)
	_check(probe.door_nodes.size() == probe.rooms.size(), "one door per room (%d/%d)" % [probe.door_nodes.size(), probe.rooms.size()], failures)

	var desk_grid_ok := true
	var desk_block_ok := true
	for d in probe.desks:
		var dr: Rect2 = d["rect"]
		if not is_equal_approx(dr.size.x, 40.0) or not is_equal_approx(dr.size.y, 20.0):
			desk_grid_ok = false
		if not is_equal_approx(dr.position.x, round(dr.position.x / 20.0) * 20.0) or not is_equal_approx(dr.position.y, round(dr.position.y / 20.0) * 20.0):
			desk_grid_ok = false
		for p in [dr.position + Vector2(10.0, 10.0), dr.position + Vector2(30.0, 10.0)]:
			if probe.is_walkable(p):
				desk_block_ok = false
	_check(desk_grid_ok, "desks snapped to 2x1 grid", failures)
	_check(desk_block_ok, "desk cells block walking", failures)

	var box_block_ok: bool = probe.box_rects.size() > 0
	for br in probe.box_rects:
		if probe.is_walkable(br.get_center()):
			box_block_ok = false
	_check(box_block_ok, "box cells block walking (%d)" % probe.box_rects.size(), failures)

	var door: Node2D = probe.door_nodes[0]
	var across := 34.0
	var a: Vector2 = door.position + (Vector2(0.0, -across) if door.axis == "h" else Vector2(-across, 0.0))
	var b: Vector2 = door.position + (Vector2(0.0, across) if door.axis == "h" else Vector2(across, 0.0))
	_check(not door.is_open, "doors start closed", failures)
	_check(probe.door_blocks_point(door.position), "closed door blocks point", failures)
	_check(not probe.vision_clear(a, b), "closed door blocks sight", failures)
	_check(not probe.sound_clear(a, b), "closed door blocks sound", failures)
	door.set_open(true, false)
	_check(not probe.door_blocks_point(door.position), "open door releases point", failures)
	_check(probe.vision_clear(a, b), "open door clears sight", failures)
	_check(probe.sound_clear(a, b), "open door clears sound", failures)
	door.set_open(false, false)
	probe.queue_free()

	var scene: PackedScene = load("res://scenes/main.tscn")
	_check(scene != null, "main.tscn loads", failures)
	var inst = scene.instantiate()
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(inst.map != null and inst.map.rooms.size() > 0, "map generated (%d rooms)" % inst.map.rooms.size() if inst.map else "map null", failures)
	_check(inst.player != null, "player spawned", failures)
	_check(is_equal_approx(inst.player.DASH_CHARGE_RATE, 100.0 / 5.5),
		"dash energy fully recharges in 5.5 seconds", failures)
	_check(inst.hud != null, "hud spawned", failures)
	_check(inst.quiz != null, "quiz spawned", failures)
	_check(inst._hotbar_index_for_key(KEY_Q) == 0 and
		inst._hotbar_index_for_key(KEY_R) == -1 and inst._hotbar_index_for_key(KEY_T) == -1,
		"controls: Q is the only dedicated item key", failures)
	var clicked_hotbar: Array[int] = []
	var hotbar_click_callback := func(slot_index: int) -> void: clicked_hotbar.append(slot_index)
	inst.hud.quick_item_requested.connect(hotbar_click_callback)
	var hotbar_click := InputEventMouseButton.new()
	hotbar_click.button_index = MOUSE_BUTTON_LEFT
	hotbar_click.pressed = true
	inst.hud._on_hotbar_slot_gui_input(hotbar_click, 2)
	inst.hud.quick_item_requested.disconnect(hotbar_click_callback)
	_check(clicked_hotbar == [2], "controls: mouse click activates selected hotbar slot", failures)

	inst._start_level(3)
	await get_tree().process_frame
	_check(GameState.level == 3, "level select starts level 3 (%d)" % GameState.level, failures)
	_check(is_equal_approx(inst.fog.halo_clear, 130.0), "level 3 halo shrinks (%.0f)" % inst.fog.halo_clear, failures)
	inst._start_level(1)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(GameState.level == 1, "level select returns to level 1 (%d)" % GameState.level, failures)
	_check(is_equal_approx(inst.fog.halo_clear, 160.0), "level 1 halo full (%.0f)" % inst.fog.halo_clear, failures)
	var students := get_tree().get_nodes_in_group("students")
	_check(students.size() >= 7, "students spawned by area (%d)" % students.size(), failures)
	_check(inst.map.rooms.size() > 0, "map rooms after start (%d)" % inst.map.rooms.size(), failures)
	_check(inst.map.is_connected_plan(), "start-level plan connected", failures)
	_check(inst.player.position.distance_to(inst.map.exit_pos) > 1.0, "spawn: random room, not hall", failures)
	_check(inst._spawn_point_clear(inst.player.position), "spawn: clear of desks and boxes", failures)
	inst.hud._set_panel_side("left", false)
	_check(inst.hud._side_for_point(Vector2(20, 20)) == "left", "hud: info panel stays top-left", failures)
	_check(inst.hud._side_for_point(Vector2(640, 360)) == "left", "hud: fixed layout never flips", failures)
	var hud_rect: Rect2 = inst.hud._panel_rect()
	_check(hud_rect.position.x < 40.0 and hud_rect.position.y < 40.0, "hud: info panel anchored top-left", failures)
	inst.hud._set_panel_side("right", false)
	hud_rect = inst.hud._panel_rect()
	_check(inst.hud.panel_side == "left" and hud_rect.position.x < 40.0, "hud: legacy side switch is a no-op", failures)
	var joy_study := false
	for ev in InputMap.action_get_events("study"):
		if ev is InputEventJoypadButton:
			joy_study = true
	_check(joy_study, "input: gamepad study button bound at runtime", failures)
	var joy_move := false
	for ev in InputMap.action_get_events("move_left"):
		if ev is InputEventJoypadMotion:
			joy_move = true
	_check(joy_move, "input: gamepad left stick bound at runtime", failures)
	var t_before := GameState.play_time
	inst._show_pause_menu()
	_check(get_tree().paused, "pause: tree paused", failures)
	await get_tree().create_timer(0.25, true).timeout
	_check(is_equal_approx(GameState.play_time, t_before), "pause: play_time frozen (%.3f)" % (GameState.play_time - t_before), failures)
	var resume_btn: Button = null
	var pause_labels: Array[String] = []
	for m in get_tree().get_nodes_in_group("ui_modal"):
		for btn in m.find_children("*", "Button", true, false):
			pause_labels.append((btn as Button).text)
			if (btn as Button).text == "继续游戏":
				resume_btn = btn
	_check(pause_labels.has("设置") and pause_labels.has("操作说明") and pause_labels.has("返回主菜单"),
		"pause: compact menu has resume/settings/help/main-menu (%s)" % str(pause_labels), failures)
	if resume_btn != null:
		resume_btn.emit_signal("pressed")
	await get_tree().process_frame
	_check(not get_tree().paused, "pause: resume unpauses", failures)

	# ESC 在暂停菜单里等于继续游戏
	inst._show_pause_menu()
	await get_tree().process_frame
	var pause_menu: Node = null
	for m in get_tree().get_nodes_in_group("ui_modal"):
		if m.has_meta("pause"):
			pause_menu = m.get_child(0) if m.get_child_count() > 0 else null
	if pause_menu != null:
		var cancel_ev := InputEventAction.new()
		cancel_ev.action = "ui_cancel"
		cancel_ev.pressed = true
		pause_menu._unhandled_input(cancel_ev)
	await get_tree().process_frame
	_check(not get_tree().paused, "pause: ESC resumes", failures)
	_check(inst.modal_stack.is_empty(), "pause: ESC pops modal (%d)" % inst.modal_stack.size(), failures)
	_check(inst.world_modulate != null and inst.world_modulate.visible, "lighting: canvas modulate active", failures)
	var player_light := false
	for c in inst.player.get_children():
		if c is PointLight2D:
			player_light = true
	_check(player_light, "lighting: player torch exists", failures)
	_check(inst.player.torch != null and inst.player.torch.texture != null, "lighting: torch has cone texture", failures)
	_check(inst.level_lights != null and inst.level_lights.get_child_count() >= 1, "lighting: lamps spawned (%d)" % (inst.level_lights.get_child_count() if inst.level_lights else 0), failures)
	var light_dev := DevMode.lighting
	DevMode.lighting = false
	inst._apply_lighting_visibility()
	_check(not inst.world_modulate.visible, "lighting: dev toggle hides lights", failures)
	DevMode.lighting = true
	inst._apply_lighting_visibility()
	_check(inst.world_modulate.visible, "lighting: dev toggle restores lights", failures)
	DevMode.lighting = light_dev
	_check(inst.minimap != null and inst.minimap_script != null and inst.minimap.visible,
		"minimap: enabled and shown", failures)

	var desk_ok := true
	for d in inst.map.desks:
		if inst.map.room_index_at(d["pos"]) != d["room"]:
			desk_ok = false
	_check(desk_ok, "desks belong to their rooms", failures)

	var away_spot := Vector2.INF
	for dx in range(30, int(inst.map.corridor_rect.size.x) - 30, 15):
		var p := Vector2(inst.map.corridor_rect.position.x + float(dx), inst.map.corridor_rect.get_center().y)
		if not inst.map.is_walkable(p):
			continue
		inst.player.position = p
		if inst._nearest_desk(60.0) != null:
			continue
		away_spot = p
		break
	_check(away_spot != Vector2.INF, "off-desk study spot found", failures)
	if away_spot != Vector2.INF:
		inst.player.position = away_spot
		inst.camera.reset_smoothing()
		inst.camera.global_position = away_spot
		GameState.warnings = 0
		inst._toggle_study()
		_check(inst.quiz.is_open, "study works anywhere (off-desk)", failures)
		_check(is_equal_approx(inst.study_efficiency, 1.0), "off-desk base efficiency 1.0 (%.2f)" % inst.study_efficiency, failures)
		inst.quiz.close()
		inst._stop_study()

	GameState.warnings = 0
	GameState.emptiness = 50
	inst._on_player_caught(null)
	_check(GameState.warnings == 1, "caught adds a warning (%d)" % GameState.warnings, failures)
	_check(inst.player.position.distance_to(inst.map.exit_pos) < 1.0, "caught respawns at hall", failures)
	_check(is_equal_approx(GameState.emptiness, 44.0), "caught costs emptiness (%.1f)" % GameState.emptiness, failures)

	var qz := QuestionBank.pick_question(GameState.grade_id, GameState.subjects)
	inst.quiz.open(qz)
	await get_tree().create_timer(0.5).timeout
	_check(inst.camera.zoom.x > inst.camera_zoom_base + 0.1, "quiz zooms camera in (%.2f)" % inst.camera.zoom.x, failures)
	inst.quiz.close()
	await get_tree().create_timer(0.5).timeout
	_check(absf(inst.camera.zoom.x - inst.camera_zoom_base) < 0.05, "camera restores zoom (%.2f)" % inst.camera.zoom.x, failures)

	# 答题直接触发通关/失败时不会走 close()，也必须发 closed，避免 HUD 卡在答题态
	var close_hits := [0]
	var on_quiz_closed := func() -> void: close_hits[0] += 1
	inst.quiz.closed.connect(on_quiz_closed)
	inst.hud.set_quiz_mode(true)
	# 暂停 main 的 _process，避免 CLEARED 状态在等反馈的 0.24s 里触发整段通关流程
	inst.set_process(false)
	inst.quiz.answered.disconnect(inst._on_answered)
	inst.quiz.open(qz)
	GameState.run_state = GameState.RunState.CLEARED
	inst.quiz._submit(true)
	_check(inst.quiz.feedback_label.text.contains("正确"), "quiz: short correct feedback shown", failures)
	await get_tree().create_timer(0.35).timeout
	inst.quiz.answered.connect(inst._on_answered)
	inst.set_process(true)
	_check(close_hits[0] == 1, "quiz: clear-by-answer emits closed once (%d)" % close_hits[0], failures)
	_check(not inst.hud.quiz_mode, "quiz: hud leaves quiz mode after clear", failures)
	inst.quiz.closed.disconnect(on_quiz_closed)
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.study = 0.0
	inst._stop_study()

	var d0: Node2D = inst.map.door_nodes[0]
	d0.set_open(false)
	var nsign := Vector2(0.0, -1.0) if d0.axis == "h" else Vector2(-1.0, 0.0)
	inst.player.position = d0.position + nsign * 60.0
	_check(inst._nearest_door(inst.DOOR_INTERACT_RANGE) == d0,
		"door: interaction range reaches 72px (player at 60px)", failures)
	inst._on_player_interact()
	_check(d0.is_open, "door: opens from extended interaction range", failures)
	inst.player.position = d0.position + nsign * 10.0
	inst._on_player_interact()
	_check(not d0.is_open and d0._defer_close_collision and d0.shape.disabled,
		"door: closes while player occupies doorway and defers collision", failures)
	inst._on_player_interact()
	_check(d0.is_open, "door: reopens while player still occupies doorway", failures)
	inst._on_player_interact()
	_check(not d0.is_open and d0._defer_close_collision,
		"door: can close again while player still occupies doorway", failures)
	inst.player.position = d0.position + nsign * 32.0
	d0._process(0.016)
	_check(not d0._defer_close_collision and not d0.shape.disabled,
		"door: collision restores after player exits doorway", failures)
	inst.player.position = d0.position + nsign * 20.0
	var ok_open: bool = d0.toggle_from_player()
	_check(ok_open and d0.is_open, "door opens via player toggle", failures)
	_check(is_equal_approx(d0.dir, 1.0), "door swings away from opener (dir=%s)" % str(d0.dir), failures)

	var n1: Node2D = students[0]
	n1.position = d0.position - nsign * 20.0
	n1.stun_timer = 0.0
	var ok_close: bool = d0.toggle_from_player()
	_check(ok_close and not d0.is_open, "door closes with NPC on line (npc does not block)", failures)
	_check(n1.stun_timer > 0.0, "close slam stuns NPC on swing side (stun=%.1f)" % n1.stun_timer, failures)

	var n2: Node2D = students[1]
	n2.position = d0.position - nsign * 20.0
	n2.stun_timer = 0.0
	d0.toggle_from_player()
	_check(d0.is_open and n2.stun_timer > 0.0, "open slam stuns NPC on swing side (stun=%.1f)" % n2.stun_timer, failures)

	inst.player.position = d0.position + nsign * 10.0
	var self_block: bool = d0.toggle_from_player()
	_check(self_block and not d0.is_open, "self-block: player can close door while standing in doorway", failures)

	for s in get_tree().get_nodes_in_group("students"):
		s.state = "patrol"
		s.path = PackedVector2Array()
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.warnings = 0
	await get_tree().create_timer(0.4).timeout
	_check(AudioManager.current_key == "happy", "audio: exploring uses happy (%s)" % AudioManager.current_key, failures)
	_check(AudioManager.is_playing(), "audio: player is playing", failures)
	AudioManager.set_muted(true)
	_check(AudioManager.muted and AudioServer.is_bus_mute(0), "audio: mute toggle mutes master bus", failures)
	AudioManager.set_muted(false)
	_check(not AudioManager.muted, "audio: unmute restores flag", failures)
	GameState.warnings = 1
	await get_tree().create_timer(0.4).timeout
	_check(AudioManager.current_key == "tension", "audio: warning 1 uses tension (%s)" % AudioManager.current_key, failures)
	GameState.warnings = 2
	await get_tree().create_timer(0.4).timeout
	_check(AudioManager.current_key == "chase", "audio: warning 2 uses chase (%s)" % AudioManager.current_key, failures)
	for s2 in get_tree().get_nodes_in_group("students"):
		s2.stun(5.0)
		s2.position = inst.map.exit_pos
	GameState.run_state = GameState.RunState.QUIZ
	await get_tree().create_timer(0.4).timeout
	_check(AudioManager.current_key == "absurd", "audio: quiz uses absurd (%s)" % AudioManager.current_key, failures)
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.warnings = 0
	inst.player.stun_timer = 0.0

	inst.hud.quiz_mode = false
	inst.hud._apply_density()
	_check(inst.hud.dash_row.visible, "sprint energy bar stays visible in compact HUD", failures)
	_check(inst.hud.dash_row.get_child(0).text == "冲刺能量", "sprint bar has clear charge label", failures)
	inst.hud.quiz_mode = true
	inst.hud._apply_density()
	_check(not inst.hud.dash_row.visible, "sprint energy bar hides during quiz", failures)
	inst.hud.quiz_mode = false
	inst.hud._apply_density()

	GameState.dash_energy = 100.0
	GameState.equip_equipment("")
	inst.player.dashing = false
	inst.player.face_dir = Vector2.RIGHT
	inst.player._start_dash()
	_check(inst.player.is_dodging(), "dash: starts instantly when bar full", failures)
	_check(is_equal_approx(inst.player.dash_timer, inst.player.dash_duration),
		"dash: default burst keeps its short duration", failures)
	_check(inst.player.dash_duration * inst.player.speed_dash > 0.12 * inst.player.speed_dash,
		"dash: unequipped burst travels farther than badge burst", failures)
	_check(GameState.dash_energy <= 0.01, "dash: spends one energy segment on launch (%.1f)" % GameState.dash_energy, failures)
	_check(inst.player.velocity.x >= inst.player.speed_dash and inst.player.velocity.y == 0.0,
		"dash: launches in facing direction at burst speed (%.0f, %.0f)" % [inst.player.velocity.x, inst.player.velocity.y], failures)
	_check(Engine.time_scale < 1.0, "dash: entry hitstop is active", failures)
	inst._on_player_caught(null)
	_check(GameState.warnings == 0, "dash: immune to catch (warnings=%d)" % GameState.warnings, failures)
	await get_tree().create_timer(0.3).timeout
	_check(not inst.player.dashing, "dash: short burst ends automatically", failures)
	var mid_energy: float = GameState.dash_energy
	inst.player.dashing = false
	await get_tree().create_timer(0.3).timeout
	_check(GameState.dash_energy > mid_energy, "dash: bar recharges (%.0f)" % GameState.dash_energy, failures)
	GameState.dash_energy = 50.0
	inst.player.dashing = false
	inst.player._start_dash()
	_check(not inst.player.dashing, "dash: cannot start without full bar", failures)
	GameState.dash_energy = 0.0
	inst._on_player_caught(null)
	_check(GameState.warnings == 1, "dash over: catch applies again (%d)" % GameState.warnings, failures)
	GameState.warnings = 0
	inst.player.dashing = false
	GameState.dash_energy = 0.0

	_check(not GameState.ITEM_DEFS.has("dash_overdrive"), "equipment: prototype is not a consumable or loot item", failures)
	_check(not GameState.equip_equipment("missing_equipment"), "equipment: unknown IDs cannot be equipped", failures)
	GameState.owned_equipment.clear()
	GameState.equipped_equipment = ""
	GameState.stars = int(GameState.EQUIPMENT_DEFS["dash_overdrive"]["cost"]) - 1
	_check(not GameState.purchase_equipment("dash_overdrive"), "equipment: cannot buy without enough stars", failures)
	GameState.stars += 1
	_check(GameState.purchase_equipment("dash_overdrive"), "equipment: star purchase unlocks and equips prototype", failures)
	_check(GameState.owns_equipment("dash_overdrive") and GameState.has_equipment("dash_overdrive") and GameState.stars == 0,
		"equipment: one-time purchase deducts stars and auto-equips", failures)
	_check(not GameState.purchase_equipment("dash_overdrive"), "equipment: cannot purchase twice", failures)
	_check(is_equal_approx(inst.player.speed_walk, 240.0), "movement: player base speed is 1.5x", failures)
	GameState.dash_energy = 0.0
	inst.player._update_dash(1.0)
	_check(is_equal_approx(GameState.dash_energy, inst.player.DASH_CHARGE_RATE * 0.5),
		"equipment: half-rate badge stacks with baseline recharge (%.2f)" % GameState.dash_energy, failures)
	GameState.dash_energy = 100.0
	inst.player.face_dir = Vector2.RIGHT
	inst.player.stun_timer = 0.0
	inst.player._start_dash()
	_check(is_equal_approx(inst.player.dash_timer, 0.12), "equipment: shorter invulnerable burst starts", failures)
	_check(inst.player.is_dodging() and GameState.dash_energy <= 0.01,
		"equipment: burst grants immunity and spends one segment", failures)
	await get_tree().create_timer(0.25).timeout
	_check(not inst.player.is_dodging(), "equipment: immunity ends with the burst", failures)
	_check(inst.player.dash_boost_timer > 2.2 and is_equal_approx(inst.player._dash_boost_multiplier(), 1.35),
		"equipment: follows with 2.5s at 1.35x speed", failures)
	GameState.equip_equipment("")
	inst.player.dash_boost_timer = 0.0
	GameState.dash_energy = 0.0

	inst.fog.set_tyrant_active(true, 4)
	await get_tree().create_timer(0.4).timeout
	_check(inst.fog.ambient_target > 0.0, "tyrant activates ambient fog target (%.2f)" % inst.fog.ambient_target, failures)
	_check(inst.fog.ambient_density > 0.0, "ambient fog ramps up (%.2f)" % inst.fog.ambient_density, failures)
	inst.fog.set_tyrant_active(false, 4)

	var tyrant_probe: CharacterBody2D = load("res://scripts/tyrant.gd").new()
	add_child(tyrant_probe)
	tyrant_probe.setup(inst.map, inst.player, 4)
	tyrant_probe.position = inst.player.position
	_check(is_equal_approx(tyrant_probe.aura_factor(), 0.7), "tyrant aura -30%% in range (%.2f)" % tyrant_probe.aura_factor(), failures)
	tyrant_probe.position = inst.player.position + Vector2(600, 600)
	_check(is_equal_approx(tyrant_probe.aura_factor(), 1.0), "tyrant aura recovers when far (%.2f)" % tyrant_probe.aura_factor(), failures)
	tyrant_probe.queue_free()

	GameState.stars = 0
	GameState.level_stars.clear()
	GameState.upgrades.clear()
	SaveManager.select_slot(1)
	var base1: float = GameState.star_base_time(1)
	_check(GameState.evaluate_stars(1, base1, 0, 10, 10, 60.0) == 3, "3 stars: fast + clean + accurate", failures)
	_check(GameState.evaluate_stars(1, base1 * 1.2, 1, 10, 7, 150.0) == 2, "2 stars: ok time + 1 catch", failures)
	_check(GameState.evaluate_stars(1, base1 * 9.0, 0, 10, 6, 200.0) == 1, "1 star: quiz-time gate caps", failures)
	_check(GameState.evaluate_stars(1, base1, 0, 10, 5, 60.0) == 1, "accuracy 50%% gates to 1 star", failures)
	_check(GameState.evaluate_stars(1, base1, 0, 10, 10, 150.0) == 2, "quiz time 150s gates to 2 stars", failures)
	var rep3: Dictionary = GameState.star_report(1, base1, 0, 10, 10, 60.0)
	_check(int(rep3["stars"]) == 3 and float(rep3["score"]) >= GameState.STAR_SCORE_3, "star_report weighted >= 85 (%.1f)" % float(rep3["score"]), failures)
	_check(int(GameState.star_report(1, base1, 0, 10, 5, 60.0)["gate"]) == 1, "star_report gate caps low accuracy", failures)
	var dev_unlock: bool = DevMode.unlock_all_levels
	DevMode.unlock_all_levels = false
	GameState.max_cleared_level = 1
	_check(GameState.is_level_unlocked(1), "unlock: level 1 open", failures)
	_check(not GameState.is_level_unlocked(2), "unlock: level 2 locked", failures)
	GameState.mark_level_cleared(1)
	_check(GameState.max_cleared_level == 2 and GameState.is_level_unlocked(2), "unlock: clearing 1 opens 2 (%d)" % GameState.max_cleared_level, failures)
	GameState.mark_level_cleared(1)
	_check(GameState.max_cleared_level == 2, "unlock: replay does not over-unlock (%d)" % GameState.max_cleared_level, failures)
	GameState.max_cleared_level = 3
	_check(SaveManager.save_run(), "save: write unlock", failures)
	GameState.max_cleared_level = 1
	_check(SaveManager.load_run() and GameState.max_cleared_level == 3, "save: max_cleared_level round-trips (%d)" % GameState.max_cleared_level, failures)
	var legacy_ok: bool = SaveManager.load_json_string(JSON.stringify({"level": 1, "level_stars": {"1": 3, "2": 2}}))
	_check(legacy_ok and GameState.max_cleared_level == 3, "save: legacy stars derive unlock (%d)" % GameState.max_cleared_level, failures)
	GameState.story_flags = {"met_librarian": true, "chapter": 2}
	GameState.play_time = 123.5
	if not GameState.owns_equipment("dash_overdrive"):
		GameState.stars = maxi(GameState.stars, int(GameState.EQUIPMENT_DEFS["dash_overdrive"]["cost"]))
		_check(GameState.purchase_equipment("dash_overdrive"), "equipment: purchase before save round-trip", failures)
	_check(GameState.equip_equipment("dash_overdrive"), "equipment: hidden prototype can be equipped by API", failures)
	_check(SaveManager.save_run(), "save: write v2 fields", failures)
	var raw_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	_check(int(raw_save.get("version", 0)) == SaveManager.SAVE_VERSION, "save: version stamped (%d)" % int(raw_save.get("version", 0)), failures)
	_check(String(raw_save.get("equipped_equipment", "")) == "dash_overdrive", "save: equipped prototype is stored", failures)
	_check((raw_save.get("owned_equipment", []) as Array).has("dash_overdrive"), "save: equipment ownership is stored", failures)
	_check(is_equal_approx(float(raw_save.get("dash_energy", -1.0)), GameState.dash_energy),
		"save: dash energy is stored", failures)
	GameState.story_flags.clear()
	GameState.play_time = 0.0
	GameState.equip_equipment("")
	_check(SaveManager.load_run(), "save: reload v2 file", failures)
	_check(bool(GameState.story_flags.get("met_librarian", false)) and int(GameState.story_flags.get("chapter", 0)) == 2, "save: story_flags round-trip", failures)
	_check(is_equal_approx(GameState.play_time, 123.5), "save: play_time round-trip (%.1f)" % GameState.play_time, failures)
	_check(GameState.has_equipment("dash_overdrive"), "save: equipped prototype round-trips", failures)
	_check(GameState.owns_equipment("dash_overdrive"), "save: equipment ownership round-trips", failures)
	_check(is_equal_approx(GameState.dash_energy, float(raw_save.get("dash_energy", -1.0))),
		"save: dash energy round-trips", failures)
	var migrated: bool = SaveManager.load_json_string(JSON.stringify({"level": 2, "inventory": []}))
	_check(migrated and GameState.story_flags.is_empty() and GameState.play_time == 0.0, "save: unversioned file migrates to v2 defaults", failures)
	_check(is_equal_approx(GameState.emptiness, 60.0)
		and is_equal_approx(GameState.dash_energy, GameState.dash_max_value()),
		"save: legacy profile defaults missing sanity to 60 and dash energy to full", failures)
	_check(GameState.equipped_equipment.is_empty(), "save: legacy save defaults to no equipment", failures)
	_check(GameState.owned_equipment.is_empty(), "save: legacy save defaults to no owned equipment", failures)
	GameState.inventory.clear()
	GameState.add_item("coffee")
	GameState.add_item("bread")
	_check(SaveManager.save_run(), "save: writes slot inventory", failures)
	var raw_inv_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	var inv_raw = raw_inv_save.get("inventory", [])
	_check(inv_raw is Array and inv_raw.size() >= 1 and inv_raw[0] is Dictionary and String(inv_raw[0].get("id", "")) == "coffee", "save: inventory stored as slot dicts", failures)
	GameState.inventory.clear()
	_check(SaveManager.load_run() and GameState.inventory_item_id(0) == "coffee" and GameState.inventory_item_count(0) == 1, "save: slot inventory round-trips", failures)
	var legacy_inv_ok: bool = SaveManager.load_json_string(JSON.stringify({"version": 2, "level": 1, "inventory": ["smoke", "notes"]}))
	_check(legacy_inv_ok and GameState.inventory_item_id(0) == "smoke" and GameState.inventory.size() == 2, "save: v2 string inventory migrates to slots", failures)
	# 档案位：2 号档写入/摘要/切回/删除
	SaveManager.select_slot(2)
	_check(SaveManager.save_run(), "save: slot 2 write", failures)
	var sum2: Dictionary = SaveManager.slot_summary(2)
	_check(bool(sum2.get("exists", false)) and int(sum2.get("level", 0)) == GameState.level, "save: slot summary level (%s)" % str(sum2), failures)
	SaveManager.select_slot(1)
	_check(SaveManager.load_run(), "save: slot 1 stays readable after slot 2", failures)
	SaveManager.delete_slot(2)
	_check(not SaveManager.has_slot_save(2), "save: slot 2 deleted", failures)
	# 章节练习不推进主线
	GameState.set_level(1)
	inst.last_run_practice = true
	_check(not inst._clear_advances_mainline(), "practice: clear does not advance mainline", failures)
	inst.last_run_practice = false
	_check(inst._clear_advances_mainline(), "practice: normal clear advances mainline", failures)
	if not OS.has_feature("web"):
		var corrupt := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
		corrupt.store_string("{broken")
		corrupt.close()
		_check(SaveManager.load_run(), "save: corrupt main falls back to .bak", failures)
		_check(SaveManager.save_run() and SaveManager.load_run(), "save: rewrites after recovery", failures)
	GameState.story_flags.clear()
	GameState.play_time = 0.0
	GameState.level_stars.clear()
	GameState.stars = 0
	GameState.upgrades.clear()
	DevMode.unlock_all_levels = dev_unlock
	_check(GameState.award_stars(1, 3) == 3, "award_stars first clear grants 3", failures)
	_check(GameState.stars == 3, "stars balance after first clear (%d)" % GameState.stars, failures)
	_check(GameState.award_stars(1, 2) == 0, "no stars when replay is worse", failures)
	_check(GameState.award_stars(1, 3) == 0, "no stars when replay ties best", failures)
	_check(GameState.star_best(1) == 3, "level best capped at 3", failures)
	_check(GameState.total_stars_earned() == 3, "total earned 3", failures)

	GameState.stars = 21
	var bought_all := true
	var spend := 0
	for key in GameState.UPGRADE_DEFS:
		var def: Dictionary = GameState.UPGRADE_DEFS[key]
		for i in range(int(def["max"])):
			if not GameState.buy_upgrade(key):
				bought_all = false
			else:
				spend += int(def["cost"])
	_check(bought_all, "shop: can buy every upgrade at max stars", failures)
	_check(spend == 21, "shop: total cost 21 (got %d)" % spend, failures)
	_check(GameState.stars == 0, "shop: stars drained to 0 (%d)" % GameState.stars, failures)
	_check(not GameState.buy_upgrade("capacity"), "shop: cannot over-buy past max", failures)
	_check(GameState.max_warnings == 5, "warnings upgrade: max_warnings 5 (%d)" % GameState.max_warnings, failures)
	_check(GameState.item_capacity() == 3, "capacity upgrade: capacity 3", failures)
	_check(is_equal_approx(GameState.passive_speed_bonus(), 0.12), "speed upgrade: +12%% (%.2f)" % GameState.passive_speed_bonus(), failures)
	_check(is_equal_approx(GameState.dash_charge_bonus(), 0.5), "dash_cd upgrade: +50%% (%.2f)" % GameState.dash_charge_bonus(), failures)
	_check(GameState.dash_segments() == 2, "dash_charges upgrade: 2 segments", failures)
	_check(is_equal_approx(GameState.dash_max_value(), 200.0), "dash_max_value scales to 200 (%.0f)" % GameState.dash_max_value(), failures)
	GameState.stars = 0
	GameState.level_stars.clear()
	GameState.upgrades.clear()
	GameState._recompute_derived()

	# --- 抓人判定圈：360°，与视锥朝向无关，半径远小于视锥 ---
	var guard = get_tree().get_nodes_in_group("students")[0]
	for s in get_tree().get_nodes_in_group("students"):
		s.set_physics_process(false)
	guard.catch_radius = 30.0
	guard.vision_range = 160.0
	guard.vision_angle = 60.0
	var spot: Vector2 = inst.map.exit_pos
	if not inst.map.is_walkable(spot + Vector2(0.0, -20.0)):
		spot = inst.map.corridor_rect.get_center()
	inst.player.position = spot
	inst.player.stun_timer = 0.0
	guard.position = spot + Vector2(0.0, -20.0)
	guard.facing = Vector2.UP
	var to_p: Vector2 = inst.player.position - guard.position
	_check(not guard._can_see_player(to_p, to_p.length()), "catch: player behind guard is not seen", failures)
	_check(guard._in_catch_range(), "catch: 360° circle still catches from behind", failures)
	guard.position = spot + Vector2(0.0, -40.0)
	_check(not guard._in_catch_range(), "catch: beyond radius does not catch (40 > 30)", failures)
	guard.position = spot + Vector2(0.0, -20.0)
	guard.catch_radius = 10.0
	_check(not guard._in_catch_range(), "catch: radius is respected (20 > 10)", failures)
	guard.catch_radius = 30.0

	# --- 弹窗栈：层序 bug 回归（商店在菜单之上、不重入、可逐层返回） ---
	inst._close_all_modals()
	await get_tree().process_frame
	inst._show_menu()
	await get_tree().process_frame
	_check(inst.modal_stack.size() == 1, "modal: menu alone on stack (%d)" % inst.modal_stack.size(), failures)
	var menu_l: CanvasLayer = inst.modal_stack[0] if inst.modal_stack.size() > 0 else null
	if menu_l != null:
		var menu_texts: Array[String] = []
		for label in menu_l.find_children("*", "Label", true, false):
			menu_texts.append((label as Label).text)
		_check(menu_texts.has("卷狗\n必须死")
			and menu_texts.any(func(t: String): return t.contains("校 规 第 0 条")),
			"menu: centered title and school-rule overline exist", failures)
		var classroom_background := false
		for node in menu_l.find_children("*", "TextureRect", true, false):
			var texture_rect := node as TextureRect
			if texture_rect.texture != null and texture_rect.texture.resource_path.ends_with("intro_classroom.png"):
				classroom_background = true
		_check(classroom_background, "menu: full-screen classroom illustration is used", failures)
		var direct_buttons: Array[String] = []
		for button in menu_l.find_children("*", "Button", true, false):
			if not (button as Button).text.is_empty():
				direct_buttons.append((button as Button).text)
		_check(not direct_buttons.has("更多")
			and direct_buttons.any(func(t: String): return t.contains("章节地图"))
			and direct_buttons.any(func(t: String): return t.contains("星星商店"))
			and direct_buttons.has("背包 / 装备"),
			"menu: two primary actions and a compact utility rail are directly visible", failures)
	inst._show_inventory()
	await get_tree().process_frame
	var bag_l: CanvasLayer = inst.modal_stack.back() if not inst.modal_stack.is_empty() else null
	var bag_labels: Array[String] = []
	if bag_l != null:
		for label in bag_l.find_children("*", "Label", true, false):
			bag_labels.append((label as Label).text)
	_check(bag_labels.has("战 前 配 装") and bag_labels.has("随身背包")
		and bag_labels.has("装备仓库"),
		"loadout: modal separates equipped backpack from equipment warehouse", failures)
	var warehouse_tooltips: Array[String] = []
	var locked_shadow_count := 0
	if bag_l != null:
		for node in bag_l.find_children("*", "Control", true, false):
			var control := node as Control
			if control.has_meta("loadout_warehouse_card"):
				warehouse_tooltips.append(String(control.get_meta("loadout_tip")))
			if control.has_meta("loadout_locked_shadow"):
				locked_shadow_count += 1
	_check(warehouse_tooltips.size() == 1 and warehouse_tooltips[0].contains("疾行徽章")
		and locked_shadow_count == 2
		and not bag_labels.has("咖啡") and not bag_labels.has("面包"),
		"loadout: compact warehouse cells keep details in hover tips; run consumables hidden", failures)
	if bag_l != null:
		var warehouse_button: Button
		var tooltip_panel: Control
		for node in bag_l.find_children("*", "Control", true, false):
			var control := node as Control
			if control.has_meta("loadout_tooltip"):
				tooltip_panel = control
		for button in bag_l.find_children("*", "Button", true, false):
			if (button as Button).has_meta("loadout_warehouse_card"):
				warehouse_button = button as Button
				break
		if warehouse_button != null and tooltip_panel != null:
			warehouse_button.mouse_entered.emit()
			_check(tooltip_panel.visible,
				"loadout: hovering a warehouse cell opens the detail tooltip", failures)
			warehouse_button.mouse_exited.emit()
			_check(not tooltip_panel.visible,
				"loadout: leaving a warehouse cell hides the detail tooltip", failures)
	var loadout_buttons: Array[String] = []
	if bag_l != null:
		for button in bag_l.find_children("*", "Button", true, false):
			if not (button as Button).text.is_empty():
				loadout_buttons.append((button as Button).text)
	_check(loadout_buttons.any(func(t: String): return t.contains("升级扩容"))
		and loadout_buttons.any(func(t: String): return t.contains("疾行徽章")),
		"loadout: equipped badge and progressively locked slots are visible", failures)
	var badge_slot_button: Button
	if bag_l != null:
		for button in bag_l.find_children("*", "Button", true, false):
			if (button as Button).text.contains("疾行徽章"):
				badge_slot_button = button as Button
				break
	if badge_slot_button != null:
		badge_slot_button.pressed.emit()
		await get_tree().process_frame
		_check(not GameState.has_equipment("dash_overdrive"),
			"loadout: clicking the pack slot removes the equipped badge", failures)
		var refreshed_bag: CanvasLayer = inst.modal_stack.back() if not inst.modal_stack.is_empty() else null
		if refreshed_bag != null:
			for button in refreshed_bag.find_children("*", "Button", true, false):
				var warehouse_button := button as Button
				if (warehouse_button.has_meta("loadout_warehouse_card")
					and String(warehouse_button.get_meta("equipment_id")) == "dash_overdrive"):
					warehouse_button.pressed.emit()
					break
			await get_tree().process_frame
			_check(GameState.has_equipment("dash_overdrive"),
				"loadout: selecting owned warehouse equipment puts it in the pack", failures)
	if bag_l != null:
		var current_bag: CanvasLayer = inst.modal_stack.back() if not inst.modal_stack.is_empty() else null
		if current_bag != null and current_bag.has_meta("inventory"):
			inst._pop_modal(current_bag)
	if menu_l != null:
		inst._close_modals_above(menu_l)
	_check(inst.modal_stack.size() == 1,
		"loadout: modal stack returns to menu after editing equipment (%d)" % inst.modal_stack.size(), failures)
	inst._show_shop()
	await get_tree().process_frame
	_check(inst.modal_stack.size() == 2, "modal: shop stacks on menu (%d)" % inst.modal_stack.size(), failures)
	var shop_l: CanvasLayer = null
	for m in inst.modal_stack:
		if is_instance_valid(m) and m.has_meta("shop"):
			shop_l = m
	_check(shop_l != null, "modal: shop layer exists", failures)
	if shop_l != null and menu_l != null:
		_check(shop_l.layer > menu_l.layer, "modal: shop above opener (%d > %d)" % [shop_l.layer, menu_l.layer], failures)
		_check(shop_l.layer <= 43, "modal: shop stays below fade layer (%d <= 43)" % shop_l.layer, failures)
		_check(shop_l.layer == 41, "modal: shop uses stack depth (%d)" % shop_l.layer, failures)
		var shop_tabs: TabContainer
		var ability_row_count := 0
		var equipment_row_count := 0
		var ability_action: Button
		for node in shop_l.find_children("*", "Control", true, false):
			var control := node as Control
			if control is TabContainer:
				shop_tabs = control as TabContainer
			if control.has_meta("shop_row"):
				match String(control.get_meta("shop_category", "")):
					"abilities": ability_row_count += 1
					"equipment": equipment_row_count += 1
		for button in shop_l.find_children("*", "Button", true, false):
			var action := button as Button
			if not action.has_meta("shop_purchase_button"):
				continue
			if String(action.get_meta("shop_item_id")) == "capacity":
				ability_action = action
		_check(shop_tabs != null and shop_tabs.get_tab_count() == 2
			and shop_tabs.get_tab_title(0) == "能力升级"
			and shop_tabs.get_tab_title(1) == "常驻装备",
			"shop: only permanent upgrades and equipment sections are shown", failures)
		_check(ability_row_count == GameState.UPGRADE_DEFS.size()
			and equipment_row_count == GameState.EQUIPMENT_DEFS.size(),
			"shop: upgrade and equipment sections list their detailed entries", failures)
		_check(ability_action != null and (ability_action.text.contains("购买") or ability_action.text == "已满级"),
			"shop: ability rows retain purchase buttons; temporary loot is excluded", failures)
	inst._show_shop()
	await get_tree().process_frame
	_check(inst.modal_stack.size() == 2, "modal: shop does not duplicate (%d)" % inst.modal_stack.size(), failures)
	if shop_l != null:
		inst._pop_modal(shop_l)
	await get_tree().process_frame
	_check(inst.modal_stack.size() == 1 and is_instance_valid(menu_l), "modal: closing shop returns to menu", failures)
	inst._close_all_modals()
	await get_tree().process_frame
	_check(not inst._modal_open(), "modal: all closed", failures)
	_check(inst.modal_stack.is_empty(), "modal: stack empty (%d)" % inst.modal_stack.size(), failures)

	# --- 字体兜底：网页端没有系统字体回退，所有中文 Label 必须解析到 UiTheme 字体 ---
	inst._punish_effect(inst.player)
	await get_tree().process_frame
	var fx_root: Control = null
	for c in inst.get_children():
		if c is CanvasLayer and c.layer == inst.L_FX and c.get_child_count() > 0 and c.get_child(0) is Control:
			fx_root = c.get_child(0)
	_check(fx_root != null and fx_root.theme != null, "font: punish fx root has UiTheme", failures)
	var odd_fonts := PackedStringArray()
	var label_count := 0
	for l in _collect_labels(inst, []):
		label_count += 1
		if l.get_theme_font("font") != UiTheme.font():
			odd_fonts.append(String(l.text).substr(0, 8))
	_check(odd_fonts.is_empty(), "font: %d labels all resolve to UiTheme font (odd: %s)" % [label_count, ", ".join(odd_fonts)], failures)

	var tip2: DialogueData = DialogueDb.level_tip(2)
	_check(DialogueDb.level_tip(1) == null, "dialogue: level 1 tip removed", failures)
	_check(tip2 != null and tip2.lines.size() >= 1 and tip2.lines[0].text.length() > 0, "dialogue: level 2 tip built", failures)
	_check(DialogueDb.level_tip(6) == null, "dialogue: unknown level has no tip", failures)
	var dlg_ui: Control = load("res://scripts/dialogue_ui.gd").new()
	add_child(dlg_ui)
	var test_dlg: DialogueData = DialogueDb.make("test", [{"speaker": "测试", "text": "你好世界", "flag": "dlg_test"}])
	dlg_ui.start(test_dlg)
	_check(dlg_ui.visible and dlg_ui.typing, "dialogue: starts typing", failures)
	dlg_ui.advance()
	_check(not dlg_ui.typing and dlg_ui._text_label.text == "你好世界", "dialogue: advance completes line", failures)
	var dlg_done: Array[bool] = []
	dlg_ui.finished.connect(func(): dlg_done.append(true))
	dlg_ui.advance()
	_check(dlg_done.size() == 1 and bool(GameState.story_flags.get("dlg_test", false)), "dialogue: finishes and sets story flag", failures)
	dlg_ui.queue_free()
	var handled_dlg: Control = inst.show_dialogue(DialogueDb.make("t2", [{"speaker": "系统", "text": "自动关闭"}]), false)
	_check(handled_dlg != null and inst.get_tree().get_nodes_in_group("ui_modal").size() >= 1, "dialogue: main opens as modal", failures)
	if handled_dlg != null:
		handled_dlg.advance()
		handled_dlg.advance()
		await get_tree().process_frame
		_check(not is_instance_valid(handled_dlg) or handled_dlg.is_queued_for_deletion(), "dialogue: modal closes on finish", failures)

	var dissolve_shader: Shader = load("res://shaders/dither_dissolve.gdshader")
	_check(dissolve_shader != null and dissolve_shader.code.contains("progress"), "fx: dissolve shader loads", failures)
	var outline_shader: Shader = load("res://shaders/outline_glow.gdshader")
	_check(outline_shader != null and outline_shader.code.contains("outline_width"), "fx: outline shader loads", failures)
	var fx_node := ColorRect.new()
	add_child(fx_node)
	var dissolve_tween: Tween = DissolveFx.play(fx_node, 0.05)
	_check(fx_node.material is ShaderMaterial and dissolve_tween != null, "fx: dissolve applies material and tween", failures)
	await get_tree().create_timer(0.15).timeout
	var progress_value := float(fx_node.material.get_shader_parameter("progress")) if fx_node.material else 0.0
	_check(progress_value > 0.9, "fx: dissolve progress animates (%.2f)" % progress_value, failures)
	DissolveFx.restore(fx_node)
	_check(fx_node.material == null, "fx: dissolve restore clears material", failures)
	fx_node.queue_free()

	var drops_before := get_tree().get_nodes_in_group("pickups").size()
	inst._spawn_anti_tyrant_drops()
	await get_tree().process_frame
	var drops_after := get_tree().get_nodes_in_group("pickups").size()
	_check(drops_after >= drops_before + 2, "tyrant: spawns 2 anti-tyrant drops (%d -> %d)" % [drops_before, drops_after], failures)

	var no_icon := PackedStringArray()
	for p in get_tree().get_nodes_in_group("pickups"):
		if p.get("icon_tex") == null:
			no_icon.append(String(p.item_id))
	_check(no_icon.is_empty(), "items: pickups carry icon textures (missing: %s)" % ", ".join(no_icon), failures)
	var missing_icons := PackedStringArray()
	for id in GameState.ITEM_DEFS:
		if UiIcons.item(String(id)) == null:
			missing_icons.append(String(id))
	_check(missing_icons.is_empty(), "items: %d item icons exist (missing: %s)" % [GameState.ITEM_DEFS.size(), ", ".join(missing_icons)], failures)
	_check(inst.item_fx != null, "items: item fx node present", failures)
	if inst.item_fx != null:
		var fx_before: int = inst.item_fx._parts.size()
		inst.item_fx.burst("coffee", inst.player.position)
		_check(inst.item_fx._parts.size() > fx_before, "items: burst spawns fx parts (%d -> %d)" % [fx_before, inst.item_fx._parts.size()], failures)
		inst.item_fx.clear()
		_check(inst.item_fx._parts.is_empty(), "items: clear() empties fx parts", failures)
		var hammer_kills_before_fx := GameState.monsters_killed_run
		var hammer_attacks: Array[String] = []
		for kill_count in [0, 12, 30]:
			GameState.monsters_killed_run = kill_count
			inst.item_fx.clear()
			inst.item_fx.burst("judge_hammer", inst.player.position, inst.player.position + Vector2(40.0, 0.0))
			hammer_attacks.append(String(inst.item_fx._parts[1].get("k", "")) if inst.item_fx._parts.size() > 1 else "")
		_check(hammer_attacks == ["thrust", "slash", "chop"],
			"judge blade attacks change from thrust to one-hand slash to two-hand chop (%s)" % str(hammer_attacks), failures)
		GameState.monsters_killed_run = hammer_kills_before_fx
		inst.item_fx.clear()

	GameState.run_state = GameState.RunState.EXPLORING
	GameState.inventory.clear()
	GameState.story_flags.erase("judge_hammer_dropped_run")
	var practice_before_pyramid_test := GameState.practice_mode
	GameState.practice_mode = false
	var pickups_before_pyramid_test: Array = get_tree().get_nodes_in_group("pickups").duplicate()
	var hammer_items_before := 0
	for pickup_before in pickups_before_pyramid_test:
		if pickup_before.item_id == "judge_hammer":
			hammer_items_before += 1
	var pyramid_probe = load("res://scripts/pyramid_head.gd").new()
	inst.add_child(pyramid_probe)
	pyramid_probe.setup(inst.map, inst.player, 30.0)
	var pyramid_defeats: Array[Vector2] = []
	pyramid_probe.defeated.connect(func(pos: Vector2) -> void:
		pyramid_defeats.append(pos)
		inst.on_pyramid_head_defeated(pos)
	)
	pyramid_probe.global_position = Vector2(8000.0, 8000.0)
	pyramid_probe.defeat()
	await get_tree().process_frame
	var hammer_items_after := 0
	for pickup_after in get_tree().get_nodes_in_group("pickups"):
		if pickup_after.item_id == "judge_hammer":
			hammer_items_after += 1
	if GameState.inventory_find("judge_hammer") >= 0:
		hammer_items_after += 1
	_check(not GameState.practice_mode, "pyramid head drop test runs outside practice mode", failures)
	_check(bool(GameState.story_flags.get("judge_hammer_dropped_run", false)),
		"pyramid head defeat marks the guaranteed drop as created", failures)
	_check(hammer_items_after == hammer_items_before + 1,
		"pyramid head defeat drops the active hammer (%d -> %d)" % [hammer_items_before, hammer_items_after], failures)
	_check(pyramid_defeats.size() == 1, "pyramid head emits defeat once", failures)
	inst.on_pyramid_head_defeated(inst.player.position + Vector2(56.0, 0.0))
	await get_tree().process_frame
	var hammer_items_after_duplicate := 0
	for pickup_after in get_tree().get_nodes_in_group("pickups"):
		if pickup_after.item_id == "judge_hammer":
			hammer_items_after_duplicate += 1
	if GameState.inventory_find("judge_hammer") >= 0:
		hammer_items_after_duplicate += 1
	_check(hammer_items_after_duplicate == hammer_items_after, "pyramid head artifact drops once per run", failures)
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if not pickups_before_pyramid_test.has(pickup):
			pickup.queue_free()
	await get_tree().process_frame
	GameState.practice_mode = practice_before_pyramid_test
	GameState.inventory.clear()
	GameState.add_item("judge_hammer")
	GameState.judge_hammer_cooldown = 0.0
	var hammer_mon = inst.student_scene.new()
	hammer_mon.set_role("zombie")
	hammer_mon.collision_layer = 0
	hammer_mon.collision_mask = 0
	hammer_mon.position = inst.player.position + Vector2(28.0, 0.0)
	inst.add_child(hammer_mon)
	hammer_mon.setup(inst.map, inst.player)
	var kills_before_hammer: int = GameState.monsters_killed_run
	inst._use_item(0)
	_check(hammer_mon.weapon_hits == 1 and not hammer_mon.is_queued_for_deletion(), "hammer: first hit damages a zombie without consuming the item", failures)
	_check(GameState.judge_hammer_cooldown > 0.0 and not GameState.inventory.is_empty(), "hammer: cooldown starts and item remains carried", failures)
	GameState.judge_hammer_cooldown = 0.0
	inst._use_item(0)
	_check(hammer_mon.is_queued_for_deletion() and GameState.monsters_killed_run == kills_before_hammer + 1, "hammer: second hit kills zombie and increments run counter", failures)
	GameState.judge_hammer_cooldown = 3.4
	inst.hud._refresh_inventory()
	inst.hud._process(0.0)
	_check(not inst.hud._hammer_cooldown_overlays.is_empty() and inst.hud._hammer_cooldown_overlays[0].visible, "hammer: cooldown overlay appears over carried icon", failures)
	GameState.judge_hammer_cooldown = 0.0
	inst.hud._process(0.0)
	_check(not inst.hud._hammer_cooldown_overlays[0].visible, "hammer: cooldown overlay clears when ready", failures)
	var practice_before_stabilizer_test := GameState.practice_mode
	var stabilizer_flag_before: Variant = GameState.story_flags.get("mutation_stabilizer_dropped_run", null)
	GameState.practice_mode = false
	GameState.story_flags.erase("mutation_stabilizer_dropped_run")
	var pickups_before_stabilizer_test: Array = get_tree().get_nodes_in_group("pickups").duplicate()
	var stabilizers_before := 0
	for pickup_before in pickups_before_stabilizer_test:
		if pickup_before.item_id == "mutation_stabilizer":
			stabilizers_before += 1
	inst._drop_mutation_stabilizer(Vector2(8000.0, 8000.0))
	await get_tree().process_frame
	var stabilizers_after := 0
	for pickup_after in get_tree().get_nodes_in_group("pickups"):
		if pickup_after.item_id == "mutation_stabilizer":
			stabilizers_after += 1
	_check(stabilizers_after == stabilizers_before + 1 and
		bool(GameState.story_flags.get("mutation_stabilizer_dropped_run", false)),
		"pyramid head kill drops the mutation stabilizer", failures)
	inst._drop_mutation_stabilizer(Vector2(8000.0, 8000.0))
	await get_tree().process_frame
	var stabilizers_after_duplicate := 0
	for pickup_after in get_tree().get_nodes_in_group("pickups"):
		if pickup_after.item_id == "mutation_stabilizer":
			stabilizers_after_duplicate += 1
	_check(stabilizers_after_duplicate == stabilizers_after, "mutation stabilizer only drops once per run", failures)
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if not pickups_before_stabilizer_test.has(pickup) and pickup.item_id == "mutation_stabilizer":
			pickup.queue_free()
	await get_tree().process_frame
	GameState.practice_mode = practice_before_stabilizer_test
	if stabilizer_flag_before == null:
		GameState.story_flags.erase("mutation_stabilizer_dropped_run")
	else:
		GameState.story_flags["mutation_stabilizer_dropped_run"] = stabilizer_flag_before
	GameState.inventory.clear()
	GameState.add_item("stink")
	inst._use_item(0)
	_check(GameState.inventory.is_empty() and inst.stink_cloud_timer > 0.0, "items: stink usable without a tyrant nearby", failures)
	GameState.inventory.clear()
	GameState.add_item("smoke")
	inst._use_item(0)
	_check(GameState.inventory.is_empty() and inst.smoke_cloud_timer > 0.0, "items: smoke usable without a tyrant nearby", failures)
	GameState.inventory.clear()
	inst._use_item(0)
	_check(inst.hud.prompt_label.text == "这一格没有道具", "items: empty slot gives feedback", failures)
	GameState.correct_streak = 0
	GameState.study = 0.0
	GameState.emptiness = 40.0
	GameState.on_correct_answer(1.0)
	_check(is_equal_approx(GameState.emptiness, 52.0), "correct answer restores 12 sanity (%.1f)" % GameState.emptiness, failures)
	GameState.emptiness = 40.0
	GameState.on_wrong_answer()
	_check(is_equal_approx(GameState.emptiness, 44.0), "wrong answer restores less sanity than correct answer (%.1f)" % GameState.emptiness, failures)

	var intro_script = load("res://scripts/intro.gd")
	if intro_script != null:
		var intro = intro_script.new()
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		intro._input(enter)
		_check(intro._advance and not intro._skip, "intro: Enter advances page (not skip)", failures)
		intro._advance = false
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		intro._input(esc)
		_check(intro._skip, "intro: ESC skips all", failures)
		_check(intro._read_time(intro.SCENES[3]) >= 5.5, "intro: long final scene hold >=5.5s", failures)
		intro.free()
	else:
		_check(false, "intro: script loads", failures)

	var tyrant_script = load("res://scripts/tyrant.gd")
	if tyrant_script != null:
		var ty_probe = tyrant_script.new()
		ty_probe.setup(null, null, 4)
		_check(is_equal_approx(ty_probe.speed, 177.6), "tyrant: level 4 speed is 80%% (%.1f)" % ty_probe.speed, failures)
		ty_probe.setup(null, null, 5)
		_check(is_equal_approx(ty_probe.speed, 189.6), "tyrant: level 5 speed is 80%% (%.1f)" % ty_probe.speed, failures)
		_check(is_equal_approx(float(ty_probe.ATTACK_RECOVER), 3.0), "tyrant: attack recovery +1s", failures)
		var tyrant_walk_ok: bool = int(ty_probe.WALK_FRAMES) == 4 and ty_probe.WALK_PATHS.size() == 4
		for path in ty_probe.WALK_PATHS:
			var walk_strip: Texture2D = load(path)
			tyrant_walk_ok = tyrant_walk_ok and walk_strip != null and walk_strip.get_width() == 256 and walk_strip.get_height() == 64
		_check(tyrant_walk_ok, "tyrant: new four-direction walk strips load as 4x64px frames", failures)
		var tyrant_attack_ok: bool = int(ty_probe.ATTACK_FRAMES) == 3 and ty_probe.ATTACK_PATHS.size() == 4
		for path in ty_probe.ATTACK_PATHS:
			var attack_strip: Texture2D = load(path)
			tyrant_attack_ok = tyrant_attack_ok and attack_strip != null and attack_strip.get_width() == 192 and attack_strip.get_height() == 64
		_check(tyrant_attack_ok, "tyrant: directional 3-frame attack strips load", failures)
		ty_probe.free()
	else:
		_check(false, "tyrant: script loads", failures)

	var player_script = load("res://scripts/player.gd")
	if player_script != null:
		var player_probe = player_script.new()
		var player_walk_ok := int(player_probe.WALK_FRAMES) == 8 and int(player_probe.IDLE_FRAMES) == 1
		for dir in ["front", "back", "left", "right"]:
			var walk_tex: Texture2D = load("res://art/sprites/player/gpt_v2/walk_%s.png" % dir)
			var idle_tex: Texture2D = load("res://art/sprites/player/gpt_v2/idle_%s.png" % dir)
			player_walk_ok = player_walk_ok and walk_tex != null and walk_tex.get_width() == 512 and walk_tex.get_height() == 64
			player_walk_ok = player_walk_ok and idle_tex != null and idle_tex.get_width() == 64 and idle_tex.get_height() == 64
		var downed_tex: Texture2D = load("res://art/sprites/player/gpt_v2/down_front.png")
		player_walk_ok = player_walk_ok and downed_tex != null and downed_tex.get_width() == 96 and downed_tex.get_height() == 64
		_check(player_walk_ok, "player: new four-direction walk, idle, and downed sprites load", failures)
		player_probe.free()
	else:
		_check(false, "player: script loads", failures)
	_check(ResourceLoader.exists("res://art/portraits/player_gpt_v3.png"), "player: new dialogue portrait exists", failures)
	for path in [
		"res://art/sprites/npc/juan_walk_front.png",
		"res://art/sprites/npc/student_walk_front.png",
		"res://art/sprites/npc/teacher_walk_front.png",
		"res://art/sprites/npc/guard_walk_front.png",
		"res://art/sprites/monsters/grotesque_11_walk_front.png",
		"res://art/sprites/monsters/impostor_04_walk_front.png",
		"res://art/sprites/pyramid_head/pyramid_head_walk_front.png",
		"res://art/ui/icons/judge_hammer.png",
		"res://art/ui/icons/judge_hammer_short.png",
		"res://art/ui/icons/judge_hammer_mid.png",
		"res://art/ui/icons/judge_hammer_long.png",
		"res://art/ui/icons/mutation_stabilizer.png",
	]:
		_check(ResourceLoader.exists(path), "new model resource exists: %s" % path, failures)
	var imported_student_script = load("res://scripts/student.gd")
	_check(int(imported_student_script.ROLE_FRAMES.get("juan", 0)) == 4
		and int(imported_student_script.ROLE_FRAMES.get("impostor", 0)) == 4,
		"imported NPC and monster strips use four-frame animation", failures)
	var imported_strips_ok := true
	for role_idx in range(1, imported_student_script.MONSTER_PACK_COUNT + 1):
		imported_strips_ok = imported_strips_ok and ResourceLoader.exists(
			"res://art/sprites/monsters/grotesque_%02d_walk_front.png" % role_idx)
	for role_idx in range(1, imported_student_script.SLIME_COUNT + 1):
		imported_strips_ok = imported_strips_ok and ResourceLoader.exists(
			"res://art/sprites/monsters/slime_%02d_walk_front.png" % role_idx)
	for role_idx in range(1, 5):
		imported_strips_ok = imported_strips_ok and ResourceLoader.exists(
			"res://art/sprites/monsters/impostor_%02d_walk_front.png" % role_idx)
	_check(imported_strips_ok, "all imported monster variants have runtime strips", failures)
	_check(ResourceLoader.exists("res://art/cutscene/player_rewatch.png") and ResourceLoader.exists("res://art/cutscene/player_running.png") and ResourceLoader.exists("res://art/cutscene/player_moonlight.png"), "player: new intro illustrations exist", failures)

	var asc_a := Vector2.ZERO
	var asc_b := Vector2.ZERO
	var asc_ok := false
	for dn in get_tree().get_nodes_in_group("interactables"):
		if not (dn is Node2D):
			continue
		var offs: Array[Vector2] = [Vector2(46.0, 0.0), Vector2(-46.0, 0.0), Vector2(0.0, 46.0), Vector2(0.0, -46.0)]
		for off in offs:
			var aa: Vector2 = dn.position + off
			var bb: Vector2 = dn.position - off
			if inst.map.is_walkable(aa) and inst.map.is_walkable(bb):
				if not inst._obstacle_ahead(aa) and not inst._obstacle_ahead(bb):
					asc_a = aa
					asc_b = bb
					asc_ok = true
					break
		if asc_ok:
			break
	_check(asc_ok, "ascend: forced detour spot found", failures)
	if asc_ok:
		_check(inst._obstacle_ahead(asc_a.lerp(asc_b, 0.5)), "ascend: obstacle probe sees desk midpoint", failures)
		inst.player.position = asc_a
		watch_inst = inst
		watch_inside = false
		watch_active = true
		await inst._ascend_step_to(asc_b)
		watch_active = false
		_check(inst.player.position.distance_to(asc_b) < 6.0, "ascend: walk reaches blocked waypoint (%.1f)" % inst.player.position.distance_to(asc_b), failures)
		_check(not watch_inside, "ascend: detours around obstacle without entering", failures)
		watch_inst = null

	# 暂停 → 返回主菜单：确认后自动保存并回到主菜单
	GameState.run_state = GameState.RunState.EXPLORING
	inst._show_pause_menu()
	await get_tree().process_frame
	var back_btn: Button = null
	for m in get_tree().get_nodes_in_group("ui_modal"):
		for btn in m.find_children("*", "Button", true, false):
			if (btn as Button).text == "返回主菜单":
				back_btn = btn
	_check(back_btn != null, "pause: return-to-menu button exists", failures)
	if back_btn != null:
		back_btn.emit_signal("pressed")
		await get_tree().process_frame
		_check(get_tree().paused, "pause: confirm keeps world frozen", failures)
		var confirm_yes: Button = null
		for m in get_tree().get_nodes_in_group("ui_modal"):
			for btn in m.find_children("*", "Button", true, false):
				if (btn as Button).text == "保存并返回":
					confirm_yes = btn
		_check(confirm_yes != null, "pause: confirm dialog offers save & return", failures)
		if confirm_yes != null:
			confirm_yes.emit_signal("pressed")
			await get_tree().process_frame
			await get_tree().process_frame
			_check(GameState.run_state == GameState.RunState.MENU, "pause: confirm switches to menu state", failures)
			_check(inst.menu_layer != null and is_instance_valid(inst.menu_layer), "pause: main menu rebuilt", failures)
			_check(SaveManager.has_save(), "pause: auto-saved before returning", failures)
			_check(not get_tree().paused, "pause: unpaused after returning", failures)

	# 章节地图：楼层小图标沿教学楼螺旋路线构建，悬停/焦点可展开详细卡。
	inst._show_level_select(1)
	await get_tree().process_frame
	await get_tree().process_frame
	var floor_labels: Array[String] = []
	for m in get_tree().get_nodes_in_group("ui_modal"):
		for l in m.find_children("*", "Label", true, false):
			floor_labels.append((l as Label).text)
	_check(floor_labels.has("3F"), "chapter map: floor icon labels built (%s)" % str(floor_labels.slice(0, 8)), failures)
	var level_markers := get_tree().get_nodes_in_group("level_markers")
	_check(level_markers.size() == 5, "chapter map: five floor markers attached to spiral route (%d)" % level_markers.size(), failures)
	var markers_inside_school := true
	for marker_node in level_markers:
		var marker: Control = marker_node
		var compact: Control = marker.get_meta("compact_icon")
		var hit: Control = marker.get_meta("hit_button")
		var icon_center_x := marker.position.x + compact.position.x + compact.size.x * 0.5
		markers_inside_school = markers_inside_school and icon_center_x >= 258.0 and icon_center_x <= 413.0
		markers_inside_school = markers_inside_school and hit.get_global_rect().is_equal_approx(compact.get_global_rect())
	_check(markers_inside_school,
		"chapter map: floor hitboxes match compact icon bounds inside school facade", failures)
	if not level_markers.is_empty():
		var marker: Control = level_markers[0]
		var detail: Control = marker.get_meta("detail_panel")
		var compact: Control = marker.get_meta("compact_icon")
		var hit: Button = marker.get_meta("hit_button")
		_check(not detail.visible and compact.visible, "chapter map: marker starts compact", failures)
		hit.mouse_entered.emit()
		_check(detail.visible and not compact.visible, "chapter map: hover/focus expands floor detail", failures)
		var only_one_expanded := true
		for other in level_markers:
			if other != marker:
				only_one_expanded = only_one_expanded and not other.get_meta("detail_panel").visible
		_check(only_one_expanded, "chapter map: only one floor detail expands at a time", failures)
		hit.mouse_exited.emit()
		_check(not detail.visible and compact.visible, "chapter map: marker collapses after pointer leaves", failures)
	inst._close_all_modals()

	if failures.is_empty():
		print("FLOW_TEST: ALL PASSED")
	else:
		print("FLOW_TEST: %d FAILURES" % failures.size())
		for f in failures:
			print("  FAIL: ", f)
	get_tree().quit(1 if failures.size() > 0 else 0)

func _collect_labels(n: Node, out: Array) -> Array:
	if n is Label:
		out.append(n)
	for c in n.get_children():
		_collect_labels(c, out)
	return out

func _check(cond: bool, label: String, failures: Array[String]) -> void:
	if cond:
		print("  PASS: ", label)
	else:
		failures.append(label)
		print("  FAIL: ", label)
