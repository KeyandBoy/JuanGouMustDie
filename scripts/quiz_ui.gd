extends CanvasLayer

signal answered(correct: bool)
signal opened
signal closed
signal stood_up

var panel: PanelContainer
var prompt_label: Label
var options_box: VBoxContainer
var fill_edit: LineEdit
var submit_btn: Button
var close_btn: Button
var hint_btn: Button
var info_label: Label
var current_question: Dictionary = {}
var is_open := false
var _option_buttons: Array[Button] = []

func _ready() -> void:
	layer = 20
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 380)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "答题学习（F 暂停 · ESC 起身）"
	title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(title)

	info_label = Label.new()
	info_label.text = ""
	info_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(info_label)

	prompt_label = Label.new()
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.custom_minimum_size = Vector2(0, 60)
	prompt_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(prompt_label)

	options_box = VBoxContainer.new()
	options_box.add_theme_constant_override("separation", 6)
	vbox.add_child(options_box)

	fill_edit = LineEdit.new()
	fill_edit.placeholder_text = "输入答案后回车"
	fill_edit.visible = false
	vbox.add_child(fill_edit)
	fill_edit.text_submitted.connect(func(_t): _submit_fill())

	var btn_row := HBoxContainer.new()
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
	GameState.run_state = GameState.RunState.QUIZ
	opened.emit()
	prompt_label.text = String(question.get("prompt", "?"))
	var qtype := String(question.get("type", "choice"))
	var options: Array = question.get("options", [])
	info_label.text = "科目：%s　题型：%s　残页 %d/%d　提示符 %d" % [
		QuestionBank.get_subject_label(question.get("grade", "junior"), question.get("subject", "math")),
		"选择" if qtype == "choice" else "填空",
		GameState.residual_pages, GameState.PAGES_PER_HINT, GameState.hint_tokens]
	for c in options_box.get_children(): c.queue_free()
	_option_buttons.clear()
	fill_edit.visible = false
	submit_btn.visible = false
	hint_btn.visible = false
	if qtype == "choice" and options.size() >= 2:
		var letters := ["A", "B", "C", "D", "E", "F"]
		var buttons: Array[Button] = []
		for i in options.size():
			var btn := Button.new()
			btn.text = "%s. %s" % [letters[i % letters.size()], String(options[i])]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
		fill_edit.visible = true
		submit_btn.visible = true
		fill_edit.grab_focus()

func _submit_choice(index: int) -> void:
	var options: Array = current_question.get("options", [])
	var answer := String(current_question.get("answer", ""))
	var correct := false
	if answer.is_empty():
		correct = false
	else:
		correct = (String(options[index]) == answer) or (answer == str(index + 1))
	_submit(correct)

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
	var answer := String(current_question.get("answer", "")).strip_edges()
	var guess := fill_edit.text.strip_edges()
	_submit(not answer.is_empty() and guess == answer)

func _submit(correct: bool) -> void:
	if correct:
		GameState.on_correct_answer()
	else:
		GameState.on_wrong_answer()
	if GameState.run_state == GameState.RunState.CLEARED or GameState.run_state == GameState.RunState.GAMEOVER:
		visible = false
		is_open = false
		current_question = {}
		answered.emit(correct)
		return
	close()
	answered.emit(correct)

func close() -> void:
	visible = false
	is_open = false
	if hint_btn != null:
		hint_btn.visible = false
	current_question = {}
	if GameState.run_state == GameState.RunState.QUIZ:
		GameState.run_state = GameState.RunState.EXPLORING
	closed.emit()

func _stand_up() -> void:
	if not is_open:
		return
	close()
	stood_up.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not is_open: return
	if event.is_action_pressed("ui_cancel"):
		_stand_up()
		get_viewport().set_input_as_handled()
