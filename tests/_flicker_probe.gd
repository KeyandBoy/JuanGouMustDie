extends Node

## L5 灯光故障（危险触发临时停电）探针（非 headless）：
##   & $G --path . --resolution 960x540 --quit-after 200000 res://tests/_flicker_probe.tscn
##
## 逐帧采样视口平均亮度 + 故障状态，确认：
##   1F/8F 不触发；5F 靠近怪物时「瞬间骤黑 → 瞬间骤亮」；脱离后稳定恢复常态。

var main = null
var failures: Array[String] = []


func _ready() -> void:
	get_window().size = Vector2i(960, 540)
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	if main.menu_layer != null:
		main.menu_layer.queue_free()
	GameState.seed_value = 4242
	GameState.story_flags.erase("blackout")
	SaveManager.set_setting("light_fault", 100.0)

	# 1 关 / 8 关：对照组，任何情况下都不该出现 L5 故障停电
	await _measure(1, 3.0, "control_l1", false)
	await _measure(8, 3.0, "control_l8", false)
	# 5 关：在玩家旁边放一个冻结的暴君，制造持续预警
	await _measure(5, 6.0, "fault_l5", true)
	# 5 关：没有怪物，确认灯光稳定、故障停止
	await _measure(5, 3.0, "recover_l5", false)

	if failures.is_empty():
		print("LIGHT_FAULT_PROBE: ALL PASSED")
	else:
		for f in failures:
			print("FAIL: ", f)
		print("LIGHT_FAULT_PROBE: FAILED ", failures.size())
	get_tree().quit(0)


func _spawn_frozen_threat() -> void:
	var ty = main._spawn_tyrant(0.0, main.player.position + Vector2(260.0, 0.0))
	if ty == null:
		failures.append("could not spawn tyrant for fault probe")
		return
	ty.idle_timer = 0.0
	ty.stun_timer = 0.0
	ty.recover_timer = 0.0
	ty.fading = false
	ty.position = main.player.position + Vector2(260.0, 0.0)
	ty.set_process(false)
	ty.set_physics_process(false)


func _measure(level: int, seconds: float, tag: String, with_threat: bool) -> void:
	GameState.set_level(level)
	GameState.run_state = GameState.RunState.EXPLORING
	GameState.dark_vision = false
	main._setup_level()
	if with_threat:
		_spawn_frozen_threat()
	# 等地图生成 / 故障状态稳定
	for i in 40:
		await get_tree().process_frame

	var lums: Array[float] = []
	var flags: Array[Dictionary] = []
	var fps := 20.0
	var step := 3
	var total := int(seconds * fps)
	for i in total:
		for k in step:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img == null:
			failures.append("viewport image unavailable at " + tag)
			img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.resize(32, 18, Image.INTERPOLATE_BILINEAR)
		var data := img.get_data()
		var sum := 0.0
		var n := 0
		for b in range(0, data.size(), 4):
			sum += 0.2126 * float(data[b]) + 0.7152 * float(data[b + 1]) + 0.0722 * float(data[b + 2])
			n += 1
		lums.append(sum / float(maxi(1, n)))
		flags.append({
			"fault_on": bool(main._fault_on),
			"fault_dark": bool(main._fault_dark),
			"dark": bool(GameState.dark_vision),
			"mix": float(main._dark_mix),
			"blackout": bool(main._blackout_active),
		})

	var lo := 9999.0
	var hi := -1.0
	var total_l := 0.0
	for v in lums:
		lo = minf(lo, v)
		hi = maxf(hi, v)
		total_l += v
	var avg := total_l / float(maxi(1, lums.size()))
	var max_step := 0.0
	var worst_idx := 0
	for i in range(1, lums.size()):
		var d := absf(lums[i] - lums[i - 1])
		if d > max_step:
			max_step = d
			worst_idx = i
	var fault_frames := 0
	var dark_frames := 0
	var toggles := 0
	var prev_dark := false
	for f in flags:
		if bool(f["fault_on"]):
			fault_frames += 1
		if bool(f["fault_dark"]) or bool(f["dark"]):
			dark_frames += 1
		if bool(f["fault_dark"]) != prev_dark:
			toggles += 1
			prev_dark = bool(f["fault_dark"])
	print("LIGHT_FAULT_PROBE tag=%s level=%d samples=%d lum min=%.2f avg=%.2f max=%.2f | max_step=%.2f @%d | fault_frames=%d dark_frames=%d toggles=%d" % [
		tag, level, lums.size(), lo, avg, hi, max_step, worst_idx,
		fault_frames, dark_frames, toggles])
	# 打印变化最大的 6 个采样点，方便看硬切位置
	var order: Array[int] = []
	for i in range(1, lums.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return absf(lums[a] - lums[a - 1]) > absf(lums[b] - lums[b - 1]))
	for k in mini(6, order.size()):
		var i := order[k]
		var d := lums[i] - lums[i - 1]
		print("   step %+0.2f  lum %.2f->%.2f  fault_dark=%s->%s  dark=%s  mix=%.2f" % [
			d, lums[i - 1], lums[i], str(bool(flags[i - 1]["fault_dark"])),
			str(bool(flags[i]["fault_dark"])), str(bool(flags[i]["dark"])),
			float(flags[i]["mix"])])
	# 保存最剧烈那一帧，方便目视
	var shot := "user://light_fault_%s.png" % tag
	var img2: Image = get_viewport().get_texture().get_image()
	if img2 != null:
		img2.save_png(shot)
		print("   saved ", shot)
	# 额外保存一张「故障骤黑」帧，供目视确认黑屏补光
	if tag == "fault_l5":
		main._fault_on = true
		main._fault_dark = true
		main._fault_timer = 99.0
		main._apply_lighting_visibility(true)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var dimg: Image = get_viewport().get_texture().get_image()
		if dimg != null:
			dimg.save_png("user://light_fault_fault_l5_dark.png")
			print("   saved user://light_fault_fault_l5_dark.png")

	# 断言
	if tag.begins_with("control"):
		if fault_frames != 0 or dark_frames != 0:
			failures.append("%s: light fault must not run (fault=%d dark=%d)" % [tag, fault_frames, dark_frames])
		if max_step >= 6.0:
			failures.append("%s: unexpected brightness jump %.2f" % [tag, max_step])
	elif tag == "fault_l5":
		if fault_frames == 0:
			failures.append("fault_l5: nearby tyrant did not trigger light fault")
		if dark_frames == 0:
			failures.append("fault_l5: no dark frames while threat is near")
		if toggles < 3:
			failures.append("fault_l5: expected repeated on/off, toggles=%d" % toggles)
		if max_step < 8.0:
			failures.append("fault_l5: cut is not instant enough (max_step=%.2f)" % max_step)
	elif tag == "recover_l5":
		if dark_frames != 0:
			failures.append("recover_l5: lights did not settle (dark=%d)" % dark_frames)
		if fault_frames != 0:
			failures.append("recover_l5: fault still running (fault=%d)" % fault_frames)
