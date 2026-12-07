extends CanvasLayer

signal answered(correct: bool)
signal opened
signal closed
signal stood_up

## 中央答题面板：约 60% 屏宽，四选项 2×2 大按钮。
## 答题时保留 HUD 的生存状态与道具栏，只收起小地图；威胁靠近时用屏幕边缘方向条提示，
## 不自动关闭题目，也不遮住题干。
const THREAT_RANGE := 340.0
const EDGE := 8.0

var panel: PanelContainer
var prompt_label: Label
var options_box: GridContainer
var fill_edit: LineEdit
var submit_btn: Button
var close_btn: Button
var hint_btn: Button
var info_label: Label
var danger_label: Label
var feedback_label: Label
var current_question: Dictionary = {}
var is_open := false
var _submitting := false
var _option_buttons: Array[Button] = []
var _threat_layer: Control
var _bars: Dictionary = {}
var _arrows: Dictionary = {}
var _danger_amount := 0.0

func _ready() -> void:
	layer = 20
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_threat_layer = Control.new()
	_threat_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_threat_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply(_threat_layer)
	add_child(_threat_layer)
	for side in ["left", "right", "top", "bottom"]:
		var bar := ColorRect.new()
		bar.color = Color(0.88, 0.20, 0.18, 0.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.visible = false
		_threat_layer.add_child(bar)
		_bars[side] = bar
		var arrow := Label.new()
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.add_theme_font_size_override("font_size", 26)
		arrow.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		arrow.add_theme_constant_override("outline_size", 4)
		arrow.visible = false
		_threat_layer.add_child(arrow)
		_arrows[side] = arrow

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 380)
	var panel_accent := _stage_accent()
	var panel_style := UiTheme.panel_style(panel_accent, Color(0.025, 0.034, 0.031, 0.97), 3)
	panel_style.border_width_top = 5
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vbox.add_child(head)
	var title := Label.new()
	title.text = "答题学习"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	danger_label = Label.new()
	danger_label.add_theme_font_size_override("font_size", 14)
	danger_label.add_theme_color_override("font_color", Color(0.95, 0.42, 0.34))
	danger_label.visible = false
	head.add_child(danger_label)

	info_label = Label.new()
	info_label.text = ""
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	vbox.add_child(info_label)

	# 正误短反馈：固定留一行高度，避免显示时面板跳一下
	feedback_label = Label.new()
	feedback_label.text = ""
	feedback_label.custom_minimum_size = Vector2(0, 24)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_font_size_override("font_size", 17)
	vbox.add_child(feedback_label)

	var prompt_card := PanelContainer.new()
	var prompt_style := StyleBoxFlat.new()
	prompt_style.bg_color = Color(0.07, 0.085, 0.076, 0.92)
	prompt_style.border_color = Color(panel_accent, 0.7)
	prompt_style.border_width_left = 3
	prompt_style.content_margin_left = 14
	prompt_style.content_margin_right = 12
	prompt_style.content_margin_top = 9
	prompt_style.content_margin_bottom = 9
	prompt_card.add_theme_stylebox_override("panel", prompt_style)
	vbox.add_child(prompt_card)
	prompt_label = Label.new()
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.custom_minimum_size = Vector2(0, 56)
	prompt_label.add_theme_font_size_override("font_size", 24)
	prompt_label.add_theme_color_override("font_color", UiTheme.COL_TEXT)
	prompt_card.add_child(prompt_label)

	options_box = GridContainer.new()
	options_box.columns = 2
	options_box.add_theme_constant_override("h_separation", 8)
	options_box.add_theme_constant_override("v_separation", 8)
	vbox.add_child(options_box)

	fill_edit = LineEdit.new()
	fill_edit.placeholder_text = "输入答案后回车"
	fill_edit.visible = false
	vbox.add_child(fill_edit)
	fill_edit.text_submitted.connect(func(_t): _submit_fill())

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)
	submit_btn = Button.new()
	submit_btn.text = "提交"
	submit_btn.visible = false
	submit_btn.pressed.connect(_submit_fill)
	btn_row.add_child(submit_btn)

	# G11：提示符按钮（5 张残页换 1 个，排除一个错误选项）
	hint_btn = Button.new()
	hint_btn.visible = false
	hint_btn.pressed.connect(_use_hint)
	btn_row.add_child(hint_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)

	close_btn = Button.new()
	close_btn.text = "起身离开 (ESC)"
	close_btn.pressed.connect(_stand_up)
	btn_row.add_child(close_btn)

func open(question: Dictionary) -> void:
	current_question = question
	is_open = true
	visible = true
	_submitting = false
	if feedback_label != null:
		feedback_label.text = ""
	if close_btn != null:
		close_btn.disabled = false
	if submit_btn != null:
		submit_btn.disabled = false
	if hint_btn != null:
		hint_btn.disabled = false
	var vw: float = get_viewport().get_visible_rect().size.x
	panel.custom_minimum_size = Vector2(clampf(vw * 0.6, 600.0, 960.0), 0)
	GameState.run_state = GameState.RunState.QUIZ
	opened.emit()
	prompt_label.text = String(question.get("prompt", "?"))
	var qtype := String(question.get("type", "choice"))
	var options: Array = question.get("options", [])
	info_label.text = "第 %d 题　科目：%s　题型：%s　残页 %d/%d　提示符 %d" % [
		int(GameState.questions_answered) + 1,
		QuestionBank.get_subject_label(question.get("grade", "junior"), question.get("subject", "math")),
		"选择" if qtype == "choice" else "填空",
		GameState.residual_pages, GameState.PAGES_PER_HINT, GameState.hint_tokens]
	for c in options_box.get_children():
		c.queue_free()
	_option_buttons.clear()
	fill_edit.visible = false
	submit_btn.visible = false
	hint_btn.visible = false
	options_box.visible = true
	if qtype == "choice" and options.size() >= 2:
		var letters := ["A", "B", "C", "D", "E", "F"]
		var buttons: Array[Button] = []
		for i in options.size():
			var btn := Button.new()
			btn.text = "%s. %s" % [letters[i % letters.size()], String(options[i])]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 58)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 18)
			_style_choice_button(btn, i)
			var idx := i
			btn.pressed.connect(func(): _submit_choice(idx))
			options_box.add_child(btn)
			buttons.append(btn)
			_option_buttons.append(btn)
		if GameState.exam_hint and options.size() >= 3:
			var answer := String(question.get("answer", ""))
			var wrong := _first_wrong_index(options, answer)
			if wrong >= 0:
				buttons[wrong].disabled = true
				buttons[wrong].text += "（已排除）"
		# 篡改档（污染 ≥75）：把一个错误选项闪 0.4 秒，骗你往错的方向选
		if GameState.world == 2 and not GameState.tutorial_active and GameState.contamination_tier() >= 3:
			var tamper_wrong := _first_wrong_index(options, String(question.get("answer", "")))
			if tamper_wrong >= 0 and tamper_wrong < buttons.size():
				_flash_option(buttons[tamper_wrong])
		_refresh_hint_button()
	else:
		options_box.visible = false
		fill_edit.visible = true
		submit_btn.visible = true
		fill_edit.grab_focus()
	_clear_threat()

func _stage_accent() -> Color:
	match GameState.world:
		2:
			return Color(0.62, 0.48, 0.78)
		3:
			return Color(0.82, 0.36, 0.30)
		_:
			return Color(0.55, 0.72, 0.57)

func _style_choice_button(btn: Button, index: int) -> void:
	var accent := _stage_accent()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.045, 0.059, 0.052, 0.96)
	normal.border_color = Color(0.27, 0.34, 0.29)
	normal.border_width_left = 3
	normal.set_border_width(SIDE_TOP, 1)
	normal.set_border_width(SIDE_RIGHT, 1)
	normal.set_border_width(SIDE_BOTTOM, 1)
	normal.content_margin_left = 14
	normal.content_margin_right = 12
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(accent, 0.22)
	hover.border_color = accent
	hover.border_width_left = 5
	hover.set_border_width_all(2)
	hover.content_margin_left = 14
	hover.content_margin_right = 12
	hover.content_margin_top = 10
	hover.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", UiTheme.COL_TEXT)
	btn.add_theme_color_override("font_hover_color", UiTheme.COL_TEXT)
	btn.add_theme_color_override("font_pressed_color", UiTheme.COL_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color(0.48, 0.49, 0.46))
	if index < 2:
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color(0.08, 0.095, 0.08, 0.98)
		focus.border_color = UiTheme.COL_GOLD
		focus.set_border_width_all(2)
		btn.add_theme_stylebox_override("focus", focus)

func _submit_choice(index: int) -> void:
	var options: Array = current_question.get("options", [])
	var answer := String(current_question.get("answer", ""))
	var correct := false
	if answer.is_empty():
		correct = false
	else:
		correct = (String(options[index]) == answer) or (answer == str(index + 1))
	_submit(correct, index)

func _first_wrong_index(options: Array, answer: String) -> int:
	for i in options.size():
		var is_ans := (String(options[i]) == answer) or (answer == str(i + 1))
		if not is_ans and String(options[i]) != answer:
			return i
	return -1

## 篡改档（污染 ≥75）的视觉症状：错误选项亮 0.4 秒再恢复。
func _flash_option(btn: Button) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.add_theme_color_override("font_color", Color(0.94, 0.62, 1.0))
	btn.modulate = Color(1.30, 1.05, 1.35)
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_callback(func() -> void:
		if is_instance_valid(btn):
			btn.modulate = Color.WHITE
			btn.remove_theme_color_override("font_color"))


## G11：消耗 1 个提示符，排除一个还没被排除的错误选项。
func _use_hint() -> void:
	if GameState.hint_tokens <= 0 or current_question.is_empty():
		return
	var options: Array = current_question.get("options", [])
	var answer := String(current_question.get("answer", ""))
	for i in _option_buttons.size():
		if i >= options.size():
			break
		var btn: Button = _option_buttons[i]
		var is_ans := (String(options[i]) == answer) or (answer == str(i + 1))
		if is_ans or btn.disabled:
			continue
		GameState.hint_tokens -= 1
		btn.disabled = true
		btn.text += "（已排除）"
		_refresh_hint_button()
		return


func _refresh_hint_button() -> void:
	if hint_btn == null:
		return
	var qtype := String(current_question.get("type", "choice"))
	hint_btn.visible = is_open and qtype == "choice" and GameState.hint_tokens > 0
	hint_btn.text = "提示符 ×%d（排除一个错项）" % GameState.hint_tokens

func _submit_fill() -> void:
	if _submitting:
		return
	var answer := String(current_question.get("answer", "")).strip_edges()
	var guess := fill_edit.text.strip_edges()
	_submit(not answer.is_empty() and guess == answer)

## 选择后先停 0.24 秒显示正误，再结算并切下一题。
## 这段时间世界继续流动；若被抓住/主动离开，答案作废（is_open 已变 false）。
func _submit(correct: bool, picked: int = -1) -> void:
	if _submitting or not is_open:
		return
	_submitting = true
	_show_feedback(correct, picked)
	await get_tree().create_timer(0.24).timeout
	_submitting = false
	if not is_open:
		return
	if correct:
		GameState.on_correct_answer()
	else:
		GameState.on_wrong_answer()
	if GameState.run_state == GameState.RunState.CLEARED or GameState.run_state == GameState.RunState.GAMEOVER:
		var was_open := is_open
		visible = false
		is_open = false
		current_question = {}
		_clear_threat()
		if was_open:
			closed.emit()
		answered.emit(correct)
		return
	close()
	answered.emit(correct)

func _show_feedback(correct: bool, picked: int) -> void:
	if feedback_label != null:
		feedback_label.text = "✓ 回答正确" if correct else "✗ 回答错误"
		feedback_label.add_theme_color_override("font_color",
			Color(0.55, 0.92, 0.66) if correct else Color(0.96, 0.42, 0.34))
	if picked >= 0 and picked < _option_buttons.size():
		var btn: Button = _option_buttons[picked]
		if is_instance_valid(btn):
			btn.modulate = Color(1.2, 1.25, 1.2) if correct else Color(1.3, 0.9, 0.9)
	for b in _option_buttons:
		if is_instance_valid(b):
			b.disabled = true
	if hint_btn != null:
		hint_btn.disabled = true
	if submit_btn != null:
		submit_btn.disabled = true
	if close_btn != null:
		close_btn.disabled = true

func close() -> void:
	var was_open := is_open
	visible = false
	is_open = false
	_submitting = false
	if hint_btn != null:
		hint_btn.visible = false
		hint_btn.disabled = false
	if submit_btn != null:
		submit_btn.disabled = false
	if close_btn != null:
		close_btn.disabled = false
	if feedback_label != null:
		feedback_label.text = ""
	current_question = {}
	_clear_threat()
	if GameState.run_state == GameState.RunState.QUIZ:
		GameState.run_state = GameState.RunState.EXPLORING
	if was_open:
		closed.emit()

func _stand_up() -> void:
	if not is_open or _submitting:
		return
	close()
	stood_up.emit()

## 威胁方向：只在答题时更新；方向用屏幕四边的色条和箭头表示，数量只影响颜色深浅。
func _process(_delta: float) -> void:
	if not is_open:
		return
	_update_threat()

func _update_threat() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not (player is Node2D):
		_clear_threat()
		return
	var pp: Vector2 = (player as Node2D).global_position
	var best: Node2D = null
	var best_d := 1.0e9
	for group in ["tyrants", "students"]:
		for n in get_tree().get_nodes_in_group(group):
			if not (n is Node2D):
				continue
			var d: float = pp.distance_to((n as Node2D).global_position)
			if d < best_d:
				best_d = d
				best = n as Node2D
	if best == null or best_d > THREAT_RANGE:
		_clear_threat()
		return
	var amount: float = clampf(1.0 - best_d / THREAT_RANGE, 0.0, 1.0)
	_danger_amount = amount
	var delta := best.global_position - pp
	var side := "left"
	if absf(delta.x) >= absf(delta.y):
		side = "right" if delta.x > 0.0 else "left"
	else:
		side = "bottom" if delta.y > 0.0 else "top"
	_show_edge(side, amount)
	danger_label.visible = true
	danger_label.text = "⚠ 附近有东西" if amount < 0.6 else "⚠ 威胁逼近"

func _show_edge(side: String, amount: float) -> void:
	_clear_threat()
	var col := Color(0.95, 0.30 + 0.28 * (1.0 - amount), 0.22, 0.22 + 0.62 * amount)
	var bar: ColorRect = _bars[side]
	bar.visible = true
	bar.color = col
	var arrow: Label = _arrows[side]
	arrow.visible = true
	arrow.add_theme_color_override("font_color", col)
	match side:
		"left":
			arrow.text = "◀"
		"right":
			arrow.text = "▶"
		"top":
			arrow.text = "▲"
		"bottom":
			arrow.text = "▼"
	_place_edges()

func _place_edges() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	for side in _bars.keys():
		var bar: ColorRect = _bars[side]
		var arrow: Label = _arrows[side]
		var w: float = EDGE
		var h: float = EDGE
		match side:
			"left":
				bar.position = Vector2.ZERO
				bar.size = Vector2(w, vp.y)
				arrow.position = Vector2(10.0, vp.y * 0.5 - 20.0)
			"right":
				bar.position = Vector2(vp.x - w, 0.0)
				bar.size = Vector2(w, vp.y)
				arrow.position = Vector2(vp.x - 38.0, vp.y * 0.5 - 20.0)
			"top":
				bar.position = Vector2.ZERO
				bar.size = Vector2(vp.x, h)
				arrow.position = Vector2(vp.x * 0.5 - 12.0, 8.0)
			"bottom":
				bar.position = Vector2(0.0, vp.y - h)
				bar.size = Vector2(vp.x, h)
				arrow.position = Vector2(vp.x * 0.5 - 12.0, vp.y - 40.0)

func _clear_threat() -> void:
	_danger_amount = 0.0
	if danger_label != null:
		danger_label.visible = false
	for side in _bars.keys():
		var bar: ColorRect = _bars[side]
		if is_instance_valid(bar):
			bar.visible = false
	for side in _arrows.keys():
		var arrow: Label = _arrows[side]
		if is_instance_valid(arrow):
			arrow.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		_stand_up()
		get_viewport().set_input_as_handled()
