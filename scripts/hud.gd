extends CanvasLayer

signal skip_pressed
signal quick_item_requested(slot_index: int)

var study_bar: ProgressBar
var study_label: Label
var emptiness_bar: ProgressBar
## 认知污染条：只有第二层（world == 2）显示，紫色细条 + 档位文字。
var contamination_bar: ProgressBar
var contamination_label: Label
var dash_bar: ProgressBar
var floor_label: Label
var phase_label: Label
var stars_label: Label
var prompt_label: Label
var prompt_chip: PanelContainer
var hot_chip: PanelContainer
var hot_label: Label
var inventory_box: HBoxContainer
var task_panel: PanelContainer
var task_label: Label
var skip_button: Button
var tutorial_mode := false
var tutorial_stars := 0
var dev_label: Label
var status_panel: PanelContainer
var panel_side := "left"
var reserve_top_right := false
## 精简 / 完整 HUD：精简只留楼层目标、生存状态、警告、污染和快捷道具。
var compact_mode := true
## 答题时收起小地图、星星等次要信息，但保留生存状态与道具栏。
var quiz_mode := false
var info_panel: PanelContainer
var status_card: PanelContainer
var goal_row: Control
var dash_row: Control
var detail_label: Label
var gamepad_label: Label
var map_legend_label: Label
var stars_value_label: Label
var contam_box: HBoxContainer
var _toast_box: VBoxContainer
var _toast_queue: Array[String] = []
var _toast_live: Array[Control] = []
var _effect_box: HBoxContainer
var _effect_chips: Dictionary = {}
var _tooltip: PanelContainer
var _tooltip_label: Label
var _hover_ctl: Control
var _hover_text: Callable
var _hover_t := 0.0
const TOOLTIP_DELAY := 0.4
const TOAST_MAX := 3
const TOAST_LIFE := 2.6
var _panel_tween: Tween
var _panel_cooldown := 0.0
var _warning_pips: Array[Panel] = []
var _hot_pips: Array[Panel] = []
var _num_root: Control
var _num_pool: Array[Label] = []
var _stars_shown := 0.0
var _stars_init := false
var _stars_force_snap := false
var _sanity_vignette: TextureRect
var _fly_layer: Control
var _slot_panels: Array[PanelContainer] = []
var _slot_items: Array[String] = []
var _hammer_cooldown_overlays: Array[Control] = []
var _fly_count := 0
const NUM_POOL_SIZE := 18
const SANITY_WARN := 35.0
## 污染条的五档配色（下标 = GameState.contamination_tier()：清醒/错视/幻听/篡改/同化）
const CONTAM_LABEL_COLORS := [
	Color(0.58, 0.60, 0.54),
	Color(0.62, 0.52, 0.74),
	Color(0.50, 0.40, 0.58),
	Color(0.66, 0.40, 0.88),
	Color(0.88, 0.78, 1.0),
]
const CONTAM_FILL_COLORS := [
	Color(0.42, 0.36, 0.46),
	Color(0.48, 0.40, 0.58),
	Color(0.56, 0.42, 0.72),
	Color(0.64, 0.40, 0.86),
	Color(0.80, 0.68, 0.96),
]
var _contam_tier_shown := -1

func _ready() -> void:
	layer = 10
	compact_mode = String(SaveManager.get_setting("hud_density", "compact")) != "full"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply(root)
	add_child(root)

	# 低理智红晕：径向渐变（中心透明→边缘暗红），比整屏纯色更像"视野收缩"
	_sanity_vignette = TextureRect.new()
	_sanity_vignette.texture = _make_vignette_texture()
	_sanity_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sanity_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_sanity_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sanity_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sanity_vignette.modulate = Color(1, 1, 1, 0)
	root.add_child(_sanity_vignette)
	root.move_child(_sanity_vignette, 0)

	dev_label = Label.new()
	dev_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dev_label.offset_left = -260
	dev_label.offset_top = -94
	dev_label.offset_right = -12
	dev_label.offset_bottom = -74
	dev_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dev_label.add_theme_font_size_override("font_size", 12)
	dev_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2, 0.8))
	dev_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dev_label.visible = DevMode.enabled
	dev_label.text = DevMode.status_text()
	root.add_child(dev_label)

	# —— 左上：楼层 / 净答对目标（默认常驻） ——
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 12
	panel.offset_top = 10
	panel.custom_minimum_size = Vector2(262, 0)
	panel.self_modulate = Color(1, 1, 1, 0.94)
	var info_style := UiTheme.panel_style(_world_accent(), Color(0.025, 0.045, 0.038, 0.94), 2)
	info_style.border_width_left = 4
	info_style.content_margin_left = 10
	info_style.content_margin_right = 9
	info_style.content_margin_top = 7
	info_style.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", info_style)
	root.add_child(panel)
	status_panel = panel
	info_panel = panel

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# chip 行：楼层 + 时段 + 星星余额（完整模式）
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 8)
	vbox.add_child(chip_row)
	floor_label = _chip(chip_row)
	floor_label.text = "1F"
	phase_label = Label.new()
	phase_label.add_theme_font_size_override("font_size", 12)
	phase_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip_row.add_child(phase_label)
	stars_label = _chip(chip_row)
	stars_label.modulate = UiTheme.COL_GOLD
	stars_label.text = "★ 0"

	# 净答对目标：压成一行标签 + 细条，始终可见
	goal_row = HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 8)
	vbox.add_child(goal_row)
	study_label = Label.new()
	study_label.add_theme_font_size_override("font_size", 13)
	study_label.text = "净答对 0.0/5"
	study_label.custom_minimum_size = Vector2(96, 0)
	study_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_row.add_child(study_label)
	study_bar = ProgressBar.new()
	study_bar.min_value = 0
	study_bar.max_value = 5
	study_bar.custom_minimum_size = Vector2(120, 9)
	study_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	study_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	study_bar.show_percentage = false
	study_bar.add_theme_stylebox_override("background", _bar_bg())
	study_bar.add_theme_stylebox_override("fill", _fill(UiTheme.COL_ACCENT))
	goal_row.add_child(study_bar)

	# 冲刺能量：精简/完整模式都显示；充能与消耗由玩家移动逻辑驱动。
	detail_label = Label.new()
	detail_label.add_theme_font_size_override("font_size", 12)
	detail_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	detail_label.text = "答题 0 · 正确率 0% · 已探索 0 间 · 0:00"
	vbox.add_child(detail_label)
	dash_row = HBoxContainer.new()
	dash_row.add_theme_constant_override("separation", 8)
	vbox.add_child(dash_row)
	var dash_cap := Label.new()
	dash_cap.text = "冲刺能量"
	dash_cap.add_theme_font_size_override("font_size", 12)
	dash_cap.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	dash_cap.custom_minimum_size = Vector2(76, 0)
	dash_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dash_row.add_child(dash_cap)
	dash_bar = ProgressBar.new()
	dash_bar.min_value = 0
	dash_bar.max_value = 100
	dash_bar.custom_minimum_size = Vector2(120, 7)
	dash_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dash_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dash_bar.show_percentage = false
	dash_bar.add_theme_stylebox_override("background", _bar_bg())
	dash_bar.add_theme_stylebox_override("fill", _fill(UiTheme.COL_CYAN))
	dash_row.add_child(dash_bar)

	# 完整模式 + 已连接手柄时显示按键提示；精简模式不占地方
	gamepad_label = Label.new()
	gamepad_label.text = "手柄：X 学习 · A 互动 · B 起身 · RB 冲刺"
	gamepad_label.add_theme_font_size_override("font_size", 11)
	gamepad_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	gamepad_label.visible = false
	vbox.add_child(gamepad_label)

	# 完整模式的小地图图例（颜色与 minimap.gd 的绘制保持一致）
	map_legend_label = Label.new()
	map_legend_label.text = "图例：黄=楼梯/道具 · 蓝=你 · 红=情报敌人"
	map_legend_label.add_theme_font_size_override("font_size", 10)
	map_legend_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	map_legend_label.visible = false
	vbox.add_child(map_legend_label)

	# —— 右上：横向紧凑状态卡（理智 / 警告 / 污染 / 火热） ——
	var status_row := HBoxContainer.new()
	status_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	status_row.offset_left = 12
	status_row.offset_right = -12
	status_row.offset_top = 10
	status_row.alignment = BoxContainer.ALIGNMENT_END
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(status_row)

	var rpanel := PanelContainer.new()
	rpanel.self_modulate = Color(1, 1, 1, 0.94)
	var status_style := UiTheme.panel_style(Color(0.66, 0.35, 0.34), Color(0.035, 0.032, 0.038, 0.94), 2)
	status_style.border_width_right = 4
	status_style.content_margin_left = 10
	status_style.content_margin_right = 10
	status_style.content_margin_top = 7
	status_style.content_margin_bottom = 7
	rpanel.add_theme_stylebox_override("panel", status_style)
	status_row.add_child(rpanel)
	status_card = rpanel

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 4)
	rpanel.add_child(rvbox)
	var status_heading := Label.new()
	status_heading.text = "SURVIVAL  /  生存状态"
	status_heading.add_theme_font_size_override("font_size", 10)
	status_heading.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	rvbox.add_child(status_heading)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	rvbox.add_child(srow)
	var sanity_cap := Label.new()
	sanity_cap.text = "理智"
	sanity_cap.add_theme_font_size_override("font_size", 12)
	sanity_cap.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	sanity_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srow.add_child(sanity_cap)
	emptiness_bar = ProgressBar.new()
	emptiness_bar.min_value = 0
	emptiness_bar.max_value = 100
	emptiness_bar.custom_minimum_size = Vector2(84, 10)
	emptiness_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emptiness_bar.show_percentage = false
	emptiness_bar.add_theme_stylebox_override("background", _bar_bg())
	emptiness_bar.add_theme_stylebox_override("fill", _fill(UiTheme.COL_RED))
	srow.add_child(emptiness_bar)
	var empty_val := Label.new()
	empty_val.name = "EmptinessValue"
	empty_val.text = "100"
	empty_val.add_theme_font_size_override("font_size", 12)
	empty_val.custom_minimum_size = Vector2(26, 0)
	empty_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	empty_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srow.add_child(empty_val)

	var divider := ColorRect.new()
	divider.color = Color(0.38, 0.48, 0.42, 0.55)
	divider.custom_minimum_size = Vector2(1, 16)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(divider)

	var warn_cap := Label.new()
	warn_cap.text = "警告"
	warn_cap.add_theme_font_size_override("font_size", 12)
	warn_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srow.add_child(warn_cap)
	for i in 5:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(11, 11)
		_style_pip(pip, false)
		srow.add_child(pip)
		_warning_pips.append(pip)

	contam_box = HBoxContainer.new()
	contam_box.add_theme_constant_override("separation", 8)
	srow.add_child(contam_box)
	var contam_div := ColorRect.new()
	contam_div.color = Color(0.38, 0.48, 0.42, 0.55)
	contam_div.custom_minimum_size = Vector2(1, 16)
	contam_div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contam_box.add_child(contam_div)
	var contam_cap := Label.new()
	contam_cap.text = "污染"
	contam_cap.add_theme_font_size_override("font_size", 12)
	contam_cap.add_theme_color_override("font_color", UiTheme.COL_PURPLE)
	contam_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	contam_box.add_child(contam_cap)
	contamination_bar = ProgressBar.new()
	contamination_bar.min_value = 0
	contamination_bar.max_value = 100
	contamination_bar.custom_minimum_size = Vector2(54, 8)
	contamination_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contamination_bar.show_percentage = false
	contamination_bar.add_theme_stylebox_override("background", _bar_bg())
	contamination_bar.add_theme_stylebox_override("fill", _fill(UiTheme.COL_PURPLE))
	contam_box.add_child(contamination_bar)
	contamination_label = Label.new()
	contamination_label.add_theme_font_size_override("font_size", 12)
	contamination_label.add_theme_color_override("font_color", UiTheme.COL_PURPLE)
	contamination_label.text = "0 · 清醒"
	contamination_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	contam_box.add_child(contamination_label)
	contam_box.visible = false

	# 火热槽：连对 3/6/9 依次点亮；不热时整行隐藏
	hot_chip = PanelContainer.new()
	hot_chip.add_theme_stylebox_override("normal", _chip_bg())
	rvbox.add_child(hot_chip)
	var hot_row := HBoxContainer.new()
	hot_row.add_theme_constant_override("separation", 6)
	hot_chip.add_child(hot_row)
	hot_label = Label.new()
	hot_label.add_theme_font_size_override("font_size", 13)
	hot_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3))
	hot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hot_row.add_child(hot_label)
	var hot_gap := Control.new()
	hot_gap.custom_minimum_size = Vector2(4, 0)
	hot_row.add_child(hot_gap)
	for i in 3:
		var hp := Panel.new()
		hp.custom_minimum_size = Vector2(11, 11)
		_style_hot_pip(hp, false)
		hot_row.add_child(hp)
		_hot_pips.append(hp)
	hot_chip.visible = false

	# —— 左下：快捷道具栏 ——
	var bottom_box := VBoxContainer.new()
	bottom_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_box.offset_left = 16
	bottom_box.offset_top = -104
	bottom_box.offset_right = 760
	bottom_box.offset_bottom = -14
	bottom_box.add_theme_constant_override("separation", 6)
	root.add_child(bottom_box)

	inventory_box = HBoxContainer.new()
	inventory_box.add_theme_constant_override("separation", 6)
	bottom_box.add_child(inventory_box)

	# C4：限时道具效果条（图标 + 竖向剩余条 + 秒数）
	_effect_box = HBoxContainer.new()
	_effect_box.add_theme_constant_override("separation", 4)
	_effect_box.visible = false
	_effect_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_box.add_child(_effect_box)
	bottom_box.move_child(_effect_box, 0)

	# —— 底部中央：只显示附近的主要交互，不常驻操作说明 ——
	var prompt_row := HBoxContainer.new()
	prompt_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	prompt_row.offset_top = -54.0
	prompt_row.offset_bottom = -20.0
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_row)

	prompt_chip = PanelContainer.new()
	prompt_chip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	prompt_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_row.add_child(prompt_chip)
	prompt_label = Label.new()
	prompt_label.add_theme_font_size_override("font_size", 15)
	prompt_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	prompt_label.add_theme_color_override("font_outline_color", Color(0.025, 0.035, 0.03, 0.95))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_chip.add_child(prompt_label)
	prompt_chip.visible = false

	# C6：通知队列。最多同屏 3 条，从下往上堆叠；和底部交互提示分开，互不覆盖。
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toast_box.offset_left = 16.0
	_toast_box.offset_top = -300.0
	_toast_box.offset_right = 640.0
	_toast_box.offset_bottom = -118.0
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	_toast_box.add_theme_constant_override("separation", 4)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_box)

	# C5：悬停 0.4s 后显示的道具 Tooltip（跟随鼠标，自动贴边）
	_tooltip = PanelContainer.new()
	_tooltip.add_theme_stylebox_override("normal", UiTheme.panel_style(UiTheme.COL_PANEL_BORDER, Color(0.07, 0.09, 0.08, 0.97), 2))
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.visible = false
	_tooltip.z_index = 200
	root.add_child(_tooltip)
	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", 13)
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.custom_minimum_size = Vector2(170, 0)
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(_tooltip_label)

	task_panel = PanelContainer.new()
	task_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	task_panel.offset_left = -280.0
	task_panel.offset_right = 280.0
	task_panel.offset_top = -206.0
	task_panel.offset_bottom = -170.0
	task_panel.add_theme_stylebox_override("normal", UiTheme.panel_style(UiTheme.COL_GOLD, UiTheme.COL_PANEL_BG, 2))
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_panel.visible = false
	root.add_child(task_panel)
	task_label = Label.new()
	task_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	task_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	task_label.add_theme_font_size_override("font_size", 15)
	task_label.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	task_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_panel.add_child(task_label)

	skip_button = Button.new()
	skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -196.0
	skip_button.offset_top = -56.0
	skip_button.offset_right = -76.0
	skip_button.offset_bottom = -20.0
	skip_button.text = "跳过教学"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.add_theme_font_size_override("font_size", 13)
	skip_button.visible = false
	skip_button.pressed.connect(func(): skip_pressed.emit())
	root.add_child(skip_button)

	# —— 右下角：圆形设置按钮（iOS 设置图标那种）——
	# 游戏内随时可开设置；打开时 SettingsUi 会暂停游戏。
	var gear := GearButton.new()
	gear.name = "SettingsGear"
	gear.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gear.offset_left = -68.0
	gear.offset_top = -68.0
	gear.offset_right = -16.0
	gear.offset_bottom = -16.0
	gear.pressed.connect(func():
		var main_node := get_parent()
		if main_node != null and main_node.has_method("_push_modal"):
			SettingsUi.open(main_node))
	root.add_child(gear)

	_refresh_study()
	_refresh_floor()
	_refresh_inventory()
	_refresh_stars()
	_refresh_warnings(GameState.warnings)
	_refresh_hot(GameState.hot_level())
	_refresh_contamination(GameState.contamination)
	emptiness_bar.value = GameState.emptiness
	_update_emptiness_value(GameState.emptiness)
	dash_bar.max_value = GameState.dash_max_value()
	dash_bar.value = GameState.dash_energy
	_apply_density()

	GameState.study_changed.connect(func(_v): _refresh_study())
	GameState.study_goal_changed.connect(func(_v): _refresh_study())
	GameState.level_changed.connect(func(_v):
		_refresh_floor()
		_refresh_contamination(GameState.contamination))
	GameState.contamination_changed.connect(_refresh_contamination)
	GameState.emptiness_changed.connect(func(v):
		emptiness_bar.value = v
		_update_emptiness_value(v))
	GameState.warnings_changed.connect(_refresh_warnings)
	GameState.dash_changed.connect(func(v):
		dash_bar.max_value = GameState.dash_max_value()
		dash_bar.value = v)
	GameState.inventory_changed.connect(_refresh_inventory)
	GameState.stars_changed.connect(_refresh_stars)
	GameState.hot_changed.connect(_refresh_hot)
	_build_number_pool(root)
	_build_fly_layer(root)

## 拾取图标飞入背包的专用层（在飘字层之上）
func _build_fly_layer(host: Control) -> void:
	_fly_layer = Control.new()
	_fly_layer.name = "FlyLayer"
	_fly_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fly_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_fly_layer)

## 飘字池：一次答对/答错/被抓都能在角色头顶飘一个数字。
## 复用 Label，避免每次 new/tween/free 造成抖动。
## 必须挂在 root（已 apply UiTheme）下：网页端没有系统字体回退，
## 挂到 CanvasLayer 上会解析到引擎默认字体，中文直接变方块。
func _build_number_pool(host: Control) -> void:
	_num_root = Control.new()
	_num_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_num_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(_num_root)
	for i in NUM_POOL_SIZE:
		var l := Label.new()
		l.visible = false
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
		l.add_theme_constant_override("outline_size", 5)
		_num_root.add_child(l)
		_num_pool.append(l)

## 径向渐变贴图：中心全透明，靠边缘逐渐变暗红
func _make_vignette_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0.50, 0.02, 0.02, 0.0))
	g.set_color(1, Color(0.50, 0.02, 0.02, 1.0))
	g.add_point(0.58, Color(0.50, 0.02, 0.02, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex

func _number_color(kind: String) -> Color:
	match kind:
		"loss", "warn":
			return Color(0.96, 0.34, 0.28)
		"crit":
			return Color(1.0, 0.83, 0.30)
		"info":
			return Color(0.74, 0.86, 0.96)
		_:
			return Color(0.62, 0.96, 0.68)

## world_pos 用世界坐标（传 player.global_position 即可），内部转屏幕坐标。
func pop_number(world_pos: Vector2, text: String, kind: String = "gain") -> void:
	if _num_root == null or _num_pool.is_empty():
		return
	var l: Label = _num_pool.pop_front()
	_num_pool.push_back(l)
	var screen: Vector2 = get_viewport().get_canvas_transform() * world_pos
	var box := Vector2(240.0, 30.0)
	l.text = text
	l.size = box
	l.pivot_offset = box * 0.5
	l.position = screen - Vector2(box.x * 0.5, 46.0) + Vector2(randf_range(-9.0, 9.0), 0.0)
	l.modulate = _number_color(kind)
	l.add_theme_font_size_override("font_size", 26 if kind == "crit" else 18)
	l.scale = Vector2(1.5, 1.5) if kind == "crit" else Vector2(1.0, 1.0)
	l.visible = true
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 44.0, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.34).set_delay(0.38)
	tw.tween_callback(func(): l.visible = false)

func _chip(parent: Control) -> Label:
	var wrap := PanelContainer.new()
	wrap.add_theme_stylebox_override("normal", _chip_bg())
	parent.add_child(wrap)
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 13)
	wrap.add_child(lbl)
	return lbl

func _chip_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.048, 0.043, 0.91)
	sb.border_color = _world_accent()
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb

func _world_accent() -> Color:
	match GameState.world:
		2:
			return Color(0.56, 0.44, 0.72)
		3:
			return Color(0.78, 0.34, 0.28)
		_:
			return Color(0.48, 0.66, 0.52)

func _fill(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


## C3：进度条统一的暗底，让彩色填充的“重量”更明确。
func _bar_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.07, 0.88)
	sb.border_color = Color(0.20, 0.24, 0.22, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	return sb

func _style_pip(pip: Panel, filled: bool) -> void:
	var sb := StyleBoxFlat.new()
	if filled:
		sb.bg_color = UiTheme.COL_RED
		sb.border_color = Color(0.55, 0.15, 0.15)
	else:
		sb.bg_color = Color(0.071, 0.078, 0.114, 0.6)
		sb.border_color = UiTheme.COL_PANEL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	pip.add_theme_stylebox_override("panel", sb)

func _style_hot_pip(pip: Panel, filled: bool) -> void:
	var sb := StyleBoxFlat.new()
	if filled:
		sb.bg_color = Color(0.95, 0.45, 0.12)
		sb.border_color = Color(0.55, 0.25, 0.08)
	else:
		sb.bg_color = Color(0.071, 0.078, 0.114, 0.6)
		sb.border_color = UiTheme.COL_PANEL_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	pip.add_theme_stylebox_override("panel", sb)

func _refresh_hot(level: int) -> void:
	if hot_chip == null:
		return
	hot_chip.visible = level > 0
	var names := ["", "I", "II", "III"]
	var mults := [1.0, 1.1, 1.2, 1.3]
	if level > 0 and level < names.size():
		hot_label.text = "火热 %s ×%.1f" % [names[level], mults[level]]
	for i in _hot_pips.size():
		if is_instance_valid(_hot_pips[i]):
			_style_hot_pip(_hot_pips[i], i < level)

func _refresh_warnings(count: int) -> void:
	var mx := GameState.max_warnings
	for i in _warning_pips.size():
		if not is_instance_valid(_warning_pips[i]):
			continue
		_warning_pips[i].visible = i < mx
		_style_pip(_warning_pips[i], i < count and i < mx)

func _refresh_study() -> void:
	study_bar.max_value = maxf(0.01, GameState.study_goal)
	study_bar.value = GameState.study
	study_label.text = "净答对 %.1f/%.0f" % [GameState.study, GameState.study_goal]

func _refresh_floor() -> void:
	floor_label.text = "教学" if tutorial_mode else "%dF" % GameState.level

## 污染条：只有第二层显示（第一层/第三层都不画）。档位 0~4 换色 + 换字。
func _refresh_contamination(v: float) -> void:
	if contamination_bar == null or contamination_label == null:
		return
	var show_bar: bool = GameState.world == 2 and not tutorial_mode and not GameState.tutorial_active
	contamination_bar.visible = show_bar
	contamination_label.visible = show_bar
	if contam_box != null:
		contam_box.visible = show_bar
	if not show_bar:
		return
	contamination_bar.value = clampf(v, 0.0, 100.0)
	var tier: int = GameState.contamination_tier()
	contamination_label.text = "%d · %s" % [int(round(v)), GameState.contamination_tier_name()]
	var k: int = clampi(tier, 0, CONTAM_LABEL_COLORS.size() - 1)
	if k != _contam_tier_shown:
		_contam_tier_shown = k
		contamination_label.add_theme_color_override("font_color", CONTAM_LABEL_COLORS[k])
		contamination_bar.add_theme_stylebox_override("fill", _fill(CONTAM_FILL_COLORS[k]))

func _refresh_stars() -> void:
	var target := float(tutorial_stars if tutorial_mode else GameState.stars)
	if not _stars_init or _stars_force_snap or absf(target - _stars_shown) > 4.0:
		# 首次进入 / 大跳变（读档、切教学）直接对齐，避免数字从 0 滚过一整屏
		_stars_init = true
		_stars_force_snap = false
		_stars_shown = target
		stars_label.text = "★ %d" % int(target)
		return
	if is_equal_approx(target, _stars_shown):
		stars_label.text = "★ %d" % int(target)
		return
	var from := _stars_shown
	_stars_shown = target
	var tw := create_tween()
	tw.tween_method(func(v: float): stars_label.text = "★ %d" % int(round(v)), from, target, 0.4)
	if target > from:
		stars_label.modulate = Color(1.0, 0.94, 0.55)
		var tw2 := create_tween()
		tw2.tween_property(stars_label, "modulate", Color(1, 1, 1, 1), 0.5)

## 按设置切换精简 / 完整 HUD；切换在下次进入关卡时生效，避免游玩中布局跳动。
func _apply_density() -> void:
	if stars_label != null:
		var stars_show := not quiz_mode and (not compact_mode or tutorial_mode)
		stars_label.visible = stars_show
		if stars_label.get_parent() is Control:
			(stars_label.get_parent() as Control).visible = stars_show
	if phase_label != null:
		phase_label.visible = not quiz_mode
	if detail_label != null:
		detail_label.visible = not quiz_mode and not compact_mode
	if dash_row != null:
		dash_row.visible = not quiz_mode

## 答题状态：收起次要信息，把楼层目标压成一行；生存状态和道具栏保持。
func set_quiz_mode(on: bool) -> void:
	if quiz_mode == on:
		return
	quiz_mode = on
	_apply_density()

func _update_emptiness_value(v: float) -> void:
	if status_card == null or not is_instance_valid(status_card):
		return
	var lbl: Label = status_card.find_child("EmptinessValue", true, false) as Label
	if lbl != null:
		lbl.text = "%d" % int(round(clampf(v, 0.0, 100.0)))

func set_tutorial_mode(on: bool) -> void:
	tutorial_mode = on
	tutorial_stars = 3 if on else 0
	_stars_force_snap = true
	if task_panel != null:
		task_panel.visible = on
	if skip_button != null:
		skip_button.visible = on
	_refresh_floor()
	_refresh_stars()
	_apply_density()

func set_task(text: String) -> void:
	if task_label != null:
		task_label.text = text

func _refresh_inventory() -> void:
	for c in inventory_box.get_children():
		c.queue_free()
	_slot_panels.clear()
	_slot_items.clear()
	_hammer_cooldown_overlays.clear()
	var cap := GameState.item_capacity()
	var head := VBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 2)
	head.custom_minimum_size = Vector2(76, 0)
	inventory_box.add_child(head)
	var title := Label.new()
	title.text = "随身道具"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", UiTheme.COL_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var capacity := Label.new()
	capacity.text = "%d / %d 格" % [GameState.inventory.size(), cap]
	capacity.add_theme_font_size_override("font_size", 10)
	capacity.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	capacity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(capacity)

	for i in range(GameState.ITEM_CAPACITY):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(68, 66)
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.035, 0.048, 0.043, 0.34)
		slot_style.border_color = UiTheme.COL_PANEL_BORDER if i < cap else Color(0.32, 0.34, 0.32, 0.6)
		slot_style.set_border_width_all(2 if i < cap else 1)
		slot_style.set_corner_radius_all(0)
		slot_style.content_margin_left = 4
		slot_style.content_margin_right = 4
		slot_style.content_margin_top = 3
		slot_style.content_margin_bottom = 3
		slot.add_theme_stylebox_override("panel", slot_style)
		inventory_box.add_child(slot)
		_slot_panels.append(slot)
		_slot_items.append("")
		var contents := VBoxContainer.new()
		contents.add_theme_constant_override("separation", 1)
		slot.add_child(contents)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 2)
		contents.add_child(top)
		var key_lbl := Label.new()
		key_lbl.text = _slot_key(i) if i < cap else "·"
		key_lbl.add_theme_font_size_override("font_size", 10)
		key_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD if i < cap else UiTheme.COL_TEXT_DIM)
		top.add_child(key_lbl)
		var count_lbl := Label.new()
		count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.add_theme_font_size_override("font_size", 10)
		count_lbl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		top.add_child(count_lbl)

		var icon_center := CenterContainer.new()
		icon_center.custom_minimum_size = Vector2(0, 26)
		icon_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		contents.add_child(icon_center)

		var name_lbl := Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 10)
		name_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		name_lbl.text = "空"
		name_lbl.clip_text = true
		contents.add_child(name_lbl)

		if i >= cap:
			var lock_tex := UiIcons.lock()
			if lock_tex != null:
				var lock_rect := TextureRect.new()
				lock_rect.custom_minimum_size = Vector2(21, 21)
				lock_rect.texture = lock_tex
				lock_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				lock_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				lock_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				icon_center.add_child(lock_rect)
			else:
				var lock_lbl := Label.new()
				lock_lbl.text = "锁"
				lock_lbl.add_theme_font_size_override("font_size", 14)
				icon_center.add_child(lock_lbl)
			name_lbl.text = "未解锁"
			name_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
			_ignore_mouse_recursive(slot)
			bind_tooltip(slot, func() -> String: return "未解锁\n升级背包容量后可用")
			continue
		if i < GameState.inventory.size():
			var item_id: String = GameState.inventory_item_id(i)
			_slot_items[i] = item_id
			var def: Dictionary = GameState.get_item_def(item_id)
			var item_name := String(def.get("name", item_id))
			var icon := UiIcons.item(item_id)
			if icon != null:
				var tex_rect := TextureRect.new()
				tex_rect.custom_minimum_size = Vector2(23, 23)
				tex_rect.texture = icon
				tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				icon_center.add_child(tex_rect)
			else:
				var swatch := ColorRect.new()
				swatch.custom_minimum_size = Vector2(21, 21)
				swatch.color = def.get("color", Color.GRAY)
				icon_center.add_child(swatch)
			name_lbl.text = item_name
			var rarity := GameState.item_rarity(item_id)
			var rarity_color: Color = GameState.rarity_def(rarity).get("color", UiTheme.COL_TEXT)
			name_lbl.add_theme_color_override("font_color", rarity_color)
			if rarity != "common":
				slot_style.border_color = rarity_color
			var count := GameState.inventory_item_count(i)
			count_lbl.text = "×%d" % count if count > 1 else ""
			if item_id == "judge_hammer":
				var stage_label := Label.new()
				stage_label.text = ["短", "中", "长"][GameState.judge_hammer_stage()]
				stage_label.position = Vector2(3.0, 1.0)
				stage_label.add_theme_font_size_override("font_size", 11)
				stage_label.add_theme_color_override("font_color", UiTheme.COL_GOLD)
				stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot.add_child(stage_label)
				var cooldown_overlay := ColorRect.new()
				cooldown_overlay.color = Color(0.015, 0.02, 0.02, 0.68)
				cooldown_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
				cooldown_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cooldown_overlay.visible = GameState.judge_hammer_cooldown > 0.0
				slot.add_child(cooldown_overlay)
				var cooldown_label := Label.new()
				cooldown_label.set_anchors_preset(Control.PRESET_FULL_RECT)
				cooldown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cooldown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				cooldown_label.add_theme_font_size_override("font_size", 17)
				cooldown_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.78))
				cooldown_label.text = str(ceili(GameState.judge_hammer_cooldown))
				cooldown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cooldown_overlay.add_child(cooldown_label)
				_hammer_cooldown_overlays.append(cooldown_overlay)
		else:
			var empty_mark := Label.new()
			empty_mark.text = "+"
			empty_mark.add_theme_font_size_override("font_size", 20)
			empty_mark.add_theme_color_override("font_color", Color(UiTheme.COL_TEXT_DIM, 0.55))
			icon_center.add_child(empty_mark)

		# C5：悬停 0.4 秒后显示名称/描述；空格和未解锁格也给一句说明
		_ignore_mouse_recursive(slot)
		slot.gui_input.connect(_on_hotbar_slot_gui_input.bind(i))
		var tip_text := ""
		if _slot_items[i] != "":
			var d_tip: Dictionary = GameState.get_item_def(_slot_items[i])
			var rar := GameState.item_rarity(_slot_items[i])
			var rdef: Dictionary = GameState.rarity_def(rar)
			tip_text = "[%s] %s\n%s" % [String(rdef.get("name", "普通")), String(d_tip.get("name", _slot_items[i])), String(d_tip.get("desc", ""))]
			if _slot_items[i] == "judge_hammer":
				tip_text += "\n当前%s：攻击距离 %.0f，冷却 %.0f 秒；短刺击→单手挥击需 %d 杀，累计 %d 杀解锁双手重劈并触发坏结局。" % [
					GameState.judge_hammer_stage_name(), GameState.judge_hammer_range(),
					GameState.judge_hammer_cooldown_for_stage(), GameState.JUDGE_HAMMER_STAGE_KILLS[0],
					GameState.MONSTER_KILLS_FOR_BAD_ENDING]
			if i == 0:
				tip_text += "\n快捷键：Q（主攻击）"
		else:
			tip_text = "点击使用这个快捷栏道具"
		bind_tooltip(slot, func() -> String: return tip_text)

## A8 拾取反馈：图标从地面飞到它所在的背包槽，落位时槽位闪一下。
func fly_item(item_id: String, world_pos: Vector2) -> void:
	if _fly_layer == null:
		return
	var start: Vector2 = get_viewport().get_canvas_transform() * world_pos
	var icon := UiIcons.item(item_id)
	var node: Control
	if icon != null:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node = tr
	else:
		var cr := ColorRect.new()
		cr.color = GameState.get_item_def(item_id).get("color", Color(0.85, 0.85, 0.7))
		node = cr
	var box := Vector2(22.0, 22.0)
	node.size = box
	node.pivot_offset = box * 0.5
	node.position = start - box * 0.5
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fly_layer.add_child(node)
	_fly_count += 1
	# 背包槽是刚重建的，布局要等一帧才有效；先飞起来，再取真实槽位中心
	await get_tree().process_frame
	if not is_instance_valid(node):
		_fly_count -= 1
		return
	var target := _slot_center_for(item_id)
	var tw := create_tween()
	tw.tween_property(node, "position", target - box * 0.5, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "scale", Vector2(0.55, 0.55), 0.4)
	tw.parallel().tween_property(node, "modulate:a", 0.3, 0.2).set_delay(0.2)
	tw.tween_callback(func() -> void:
		_fly_count -= 1
		node.queue_free()
		_flash_slot(item_id))

func _slot_center_for(item_id: String) -> Vector2:
	# 从后往前找：新拾取的同名道具总是追加在背包末尾
	for i in range(_slot_items.size() - 1, -1, -1):
		if _slot_items[i] == item_id and i < _slot_panels.size():
			return _slot_panels[i].get_global_rect().get_center()
	if not _slot_panels.is_empty():
		return _slot_panels[0].get_global_rect().get_center()
	return get_viewport().get_visible_rect().size * 0.5

func _flash_slot(item_id: String) -> void:
	for i in range(_slot_items.size() - 1, -1, -1):
		if _slot_items[i] != item_id or i >= _slot_panels.size():
			continue
		var slot := _slot_panels[i]
		if not is_instance_valid(slot):
			return
		slot.modulate = Color(1.6, 1.45, 0.6, 1.0)
		var tw := create_tween()
		tw.tween_property(slot, "modulate", Color(1, 1, 1, 1), 0.35)
		return

func active_fly_count() -> int:
	return _fly_count

func _slot_key(i: int) -> String:
	return "Q" if i == 0 else "鼠标"

func _on_hotbar_slot_gui_input(event: InputEvent, slot_index: int) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
		return
	get_viewport().set_input_as_handled()
	quick_item_requested.emit(slot_index)

func set_prompt(text: String) -> void:
	if prompt_label == null or prompt_chip == null:
		return
	if prompt_label.text == text and prompt_chip.visible == (not text.is_empty()):
		return
	prompt_label.text = text
	prompt_chip.visible = not text.is_empty()
	if prompt_chip.visible:
		prompt_chip.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(prompt_chip, "modulate:a", 1.0, 0.12)

func toast(text: String) -> void:
	if text.is_empty():
		return
	# 连续重复的同一句不排队（比如连按空格提示“这一格没有道具”）
	if not _toast_queue.is_empty() and _toast_queue[-1] == text:
		return
	for chip in _toast_live:
		if is_instance_valid(chip) and String(chip.get_meta("text", "")) == text:
			return
	_toast_queue.append(text)
	# 兼容旧断言/旧调用：prompt_label 仍保存最后一条通知文本，但通知本身走独立队列
	prompt_label.text = text
	_pump_toasts()


func _pump_toasts() -> void:
	while _toast_live.size() < TOAST_MAX and not _toast_queue.is_empty():
		var text: String = _toast_queue.pop_front()
		_spawn_toast(text)


func _spawn_toast(text: String) -> void:
	if _toast_box == null or not is_instance_valid(_toast_box):
		return
	var notice := Label.new()
	notice.text = text
	notice.add_theme_font_size_override("font_size", 13)
	notice.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
	notice.add_theme_color_override("font_outline_color", Color(0.025, 0.035, 0.03, 0.96))
	notice.add_theme_constant_override("outline_size", 4)
	notice.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	notice.add_theme_constant_override("shadow_offset_x", 2)
	notice.add_theme_constant_override("shadow_offset_y", 2)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	notice.set_meta("text", text)
	notice.modulate.a = 0.0
	_toast_box.add_child(notice)
	_toast_live.append(notice)
	var tin := create_tween()
	tin.tween_property(notice, "modulate:a", 1.0, 0.16)
	# ignore_time_scale：顿帧/慢放时通知也照常计时
	get_tree().create_timer(TOAST_LIFE, true, false, true).timeout.connect(
		func() -> void: _expire_toast(notice))


func _expire_toast(chip: Control) -> void:
	if not is_instance_valid(chip):
		return
	_toast_live.erase(chip)
	var tout := create_tween()
	tout.tween_property(chip, "modulate:a", 0.0, 0.22)
	tout.tween_callback(chip.queue_free)
	_pump_toasts()


# ---------------------------------------------------------------- C4 效果条

func _sync_effects() -> void:
	if _effect_box == null or not is_instance_valid(_effect_box):
		return
	var ids: Array = GameState.active_effects.keys()
	for key in _effect_chips.keys():
		if not GameState.active_effects.has(key):
			var dead = _effect_chips[key]
			if is_instance_valid(dead):
				dead.queue_free()
			_effect_chips.erase(key)
	for key in ids:
		if not _effect_chips.has(key):
			_effect_chips[key] = _make_effect_chip(String(key))
	for key in ids:
		var chip = _effect_chips.get(key)
		if chip == null or not is_instance_valid(chip):
			continue
		var e: Dictionary = GameState.active_effects[key]
		var ratio := clampf(float(e.get("time", 0.0)) / maxf(0.01, float(e.get("max", 1.0))), 0.0, 1.0)
		var bar: ProgressBar = chip.get_meta("bar")
		var sec: Label = chip.get_meta("sec")
		if bar != null and is_instance_valid(bar):
			bar.value = ratio * 100.0
		if sec != null and is_instance_valid(sec):
			sec.text = "%ds" % maxi(0, ceili(float(e.get("time", 0.0))))
	_effect_box.visible = not ids.is_empty()


func _make_effect_chip(effect_id: String) -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("normal", _chip_bg())
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var icon := UiIcons.item(effect_id)
	if icon != null:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(14, 14)
		tr.texture = icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	var lbl := Label.new()
	var e: Dictionary = GameState.active_effects.get(effect_id, {})
	lbl.text = String(e.get("label", effect_id))
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(4, 16)
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	bar.add_theme_stylebox_override("background", _chip_bg())
	bar.add_theme_stylebox_override("fill", _fill(UiTheme.COL_GOLD))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var sec := Label.new()
	sec.add_theme_font_size_override("font_size", 11)
	sec.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	sec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sec)
	chip.set_meta("bar", bar)
	chip.set_meta("sec", sec)
	_effect_box.add_child(chip)
	return chip


# ---------------------------------------------------------------- C5 Tooltip

func bind_tooltip(ctl: Control, text_provider: Callable) -> void:
	if ctl == null or not is_instance_valid(ctl):
		return
	ctl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctl.mouse_entered.connect(func() -> void: _begin_hover(ctl, text_provider))
	ctl.mouse_exited.connect(func() -> void: _end_hover(ctl))


func _begin_hover(ctl: Control, text_provider: Callable) -> void:
	_hover_ctl = ctl
	_hover_text = text_provider
	_hover_t = 0.0
	if _tooltip != null:
		_tooltip.visible = false


func _end_hover(ctl: Control) -> void:
	if _hover_ctl == ctl:
		_hover_ctl = null
		_hover_text = Callable()
		if _tooltip != null:
			_tooltip.visible = false


func _sync_tooltip(delta: float) -> void:
	if _tooltip == null or _tooltip_label == null:
		return
	if _hover_ctl == null or not is_instance_valid(_hover_ctl) or not _hover_ctl.is_visible_in_tree():
		_hover_ctl = null
		_tooltip.visible = false
		return
	_hover_t += delta
	if _hover_t < TOOLTIP_DELAY:
		return
	var txt := ""
	if _hover_text.is_valid():
		txt = String(_hover_text.call())
	if txt.is_empty():
		_tooltip.visible = false
		return
	_tooltip_label.text = txt
	_tooltip.visible = true
	_tooltip.reset_size()
	var vp := get_viewport().get_visible_rect().size
	var mp := get_viewport().get_mouse_position()
	var pos := mp + Vector2(16.0, 14.0)
	pos.x = clampf(pos.x, 6.0, maxf(6.0, vp.x - _tooltip.size.x - 6.0))
	pos.y = clampf(pos.y, 6.0, maxf(6.0, vp.y - _tooltip.size.y - 6.0))
	_tooltip.position = pos


## 让槽位内部的文字/图标不再吃鼠标事件，hover 才会落在槽位本身。
func _ignore_mouse_recursive(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_recursive(c)

func _process(delta: float) -> void:
	phase_label.text = GameState.get_phase_label()
	for overlay in _hammer_cooldown_overlays:
		if not is_instance_valid(overlay):
			continue
		var cooling := GameState.judge_hammer_cooldown > 0.0
		overlay.visible = cooling
		var cooldown_label := overlay.get_child(0) as Label
		if cooling and cooldown_label.text != str(ceili(GameState.judge_hammer_cooldown)):
			cooldown_label.text = str(ceili(GameState.judge_hammer_cooldown))
	_sync_effects()
	_sync_tooltip(delta)
	if dev_label != null:
		dev_label.text = DevMode.status_text()
		dev_label.visible = DevMode.enabled
	if detail_label != null and detail_label.visible:
		var total := int(GameState.questions_answered)
		var acc := 0.0
		if total > 0:
			acc = 100.0 * float(GameState.quiz_correct) / float(total)
		detail_label.text = "答题 %d · 正确率 %.0f%% · 已探索 %d 间 · %s" % [
			total, acc, int(GameState.explored_rooms), _fmt_time_short(GameState.level_time)]
	if gamepad_label != null:
		gamepad_label.visible = not compact_mode and not quiz_mode and Input.get_connected_joypads().size() > 0
	if map_legend_label != null:
		map_legend_label.visible = not compact_mode and not quiz_mode
	# 低理智：红晕随数值加深，但不做脉冲/闪烁，避免和恐怖演出抢注意力。
	if _sanity_vignette != null:
		var low := clampf((SANITY_WARN - GameState.emptiness) / SANITY_WARN, 0.0, 1.0)
		_sanity_vignette.modulate.a = lerpf(_sanity_vignette.modulate.a, low * 0.85, clampf(delta * 5.0, 0.0, 1.0))

func _fmt_time_short(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	return "%d:%02d" % [s / 60, s % 60]

func _panel_rect() -> Rect2:
	if status_panel == null or not is_instance_valid(status_panel):
		return Rect2()
	return Rect2(status_panel.position, status_panel.size)

## 信息区固定在左上，不再跟随玩家换边；保留接口给旧测试/脚本。
func _side_for_point(_p: Vector2) -> String:
	return "left"

func _set_panel_side(_side: String, _animate := true) -> void:
	panel_side = "left"
	if status_panel != null and is_instance_valid(status_panel):
		status_panel.position = Vector2(12.0, 10.0)

func _update_panel_side(_delta: float) -> void:
	pass
