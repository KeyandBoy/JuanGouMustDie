class_name PauseMenu
extends CanvasLayer

## 游戏内暂停菜单：世界冻结、画面暗化作背景，中央紧凑纵向列表。
## 只负责界面与按键；暂停/恢复、设置、自动保存和回主菜单由 main.gd 接线。
##
## 按键：ESC = 继续游戏；若确认框开着，ESC = 取消确认。

signal resume_requested
signal settings_requested
signal help_requested
signal main_menu_requested
signal dev_import_requested

var _confirm_root: Control
var _confirm_visible := false
var _confirm_yes: Button
var _btn_continue: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	# 打开就把焦点放在“继续游戏”，键盘/手柄可直接确认
	if _btn_continue != null:
		_btn_continue.grab_focus()

func _legend() -> String:
	var world := GameState.world_title(GameState.level)
	return "第 %d 层 · %s" % [GameState.level, world]

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.COL_PANEL_BORDER, UiTheme.COL_PANEL_BG, 3))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "暂停"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = _legend()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	vbox.add_child(sub)

	vbox.add_child(HSeparator.new())

	_btn_continue = _menu_button("继续游戏", UiTheme.COL_GOLD, true, func(): resume_requested.emit())
	vbox.add_child(_btn_continue)
	vbox.add_child(_menu_button("设置", UiTheme.COL_CYAN, false, func(): settings_requested.emit()))
	vbox.add_child(_menu_button("操作说明", UiTheme.COL_CYAN, false, func(): help_requested.emit()))
	vbox.add_child(_menu_button("返回主菜单", UiTheme.COL_RED, false, func(): _open_confirm()))

	if DevMode.enabled and DevMode.import_bank:
		vbox.add_child(HSeparator.new())
		var dev_note := Label.new()
		dev_note.text = "开发者"
		dev_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dev_note.add_theme_font_size_override("font_size", 11)
		dev_note.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		vbox.add_child(dev_note)
		vbox.add_child(_menu_button("导入题库（开发）", UiTheme.COL_ORANGE, false, func(): dev_import_requested.emit()))

	var hint := Label.new()
	hint.text = "ESC 继续游戏"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	vbox.add_child(hint)

	_build_confirm()

## 返回主菜单确认：说明会自动保存，并可从“继续游戏”回到最近档案。
func _build_confirm() -> void:
	_confirm_root = Control.new()
	_confirm_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_root.visible = false
	add_child(_confirm_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.COL_RED, UiTheme.COL_PANEL_BG, 3))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "返回主菜单？"
	title.add_theme_font_size_override("font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := Label.new()
	body.text = "当前进度会自动保存，之后可从主菜单的「继续游戏」回到最近档案。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(380, 0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	vbox.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(0, 44)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)

	_confirm_yes = Button.new()
	_confirm_yes.text = "保存并返回"
	_confirm_yes.custom_minimum_size = Vector2(0, 44)
	_confirm_yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_yes.add_theme_stylebox_override("normal", UiTheme.accent_button_style(UiTheme.COL_RED))
	_confirm_yes.add_theme_stylebox_override("hover", UiTheme.accent_button_style(UiTheme.COL_RED, true))
	_confirm_yes.pressed.connect(func():
		_close_confirm()
		main_menu_requested.emit())
	row.add_child(_confirm_yes)

func _open_confirm() -> void:
	_confirm_visible = true
	_confirm_root.visible = true
	_confirm_root.move_to_front()
	if _confirm_yes != null:
		_confirm_yes.grab_focus()

func _close_confirm() -> void:
	_confirm_visible = false
	if _confirm_root != null:
		_confirm_root.visible = false
	if _btn_continue != null:
		_btn_continue.grab_focus()

func _menu_button(label: String, accent: Color, big: bool, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 56 if big else 46)
	b.add_theme_font_size_override("font_size", 22 if big else 17)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", UiTheme.accent_button_style(accent))
	b.add_theme_stylebox_override("hover", UiTheme.accent_button_style(accent, true))
	b.add_theme_stylebox_override("pressed", UiTheme.accent_button_style(accent.darkened(0.25), true))
	var focus_sb := StyleBoxFlat.new()
	focus_sb.draw_center = false
	focus_sb.border_color = UiTheme.COL_GOLD
	focus_sb.set_border_width_all(3)
	focus_sb.set_corner_radius_all(0)
	b.add_theme_stylebox_override("focus", focus_sb)
	b.add_theme_color_override("font_color", UiTheme.COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color(0.05, 0.03, 0.10))
	b.add_theme_color_override("font_pressed_color", Color(0.05, 0.03, 0.10))
	b.pressed.connect(on_press)
	return b

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm_visible:
			_close_confirm()
		else:
			resume_requested.emit()
