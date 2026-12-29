extends Node2D

## 层号唯一来源。改层号只改这里，别再写魔法数字。
## 10 HUD / 20 答题 / 32 抓获特效 / 40~43 弹窗栈/ 44 转场黑幕 / 48 暴君过场 / 60 开场动画
const L_HUD := 10
const L_CONTAM := 6
const L_QUIZ := 20
const L_FX := 32
const L_MODAL := 40
const L_MODAL_MAX := 43
const L_FADE := 44
const L_TYRANT_CUT := 48
const L_INTRO := 60

const ANTI_TYRANT_ITEMS: Array[String] = ["smoke", "chair", "stink"]
const GENERAL_ITEMS: Array[String] = ["coffee", "bread", "portal", "shovel", "lamp", "notes", "shoes", "stopwatch", "intel", "ears"]
const MINIMAP_ENABLED := true
const PauseMenuScript := preload("res://scripts/pause_menu.gd")
## 第一层（1~5F）是正常学校，只出人：威胁按楼层解锁（2F 卷狗、3F 老师、4F 保安、5F 全上）。
## 第二层（6~10F）由 GameState.world 自动切换，才混入怪物；怪物代码与素材一直留着。
## 每层的敌人名单（长度就是该层的基础人数；地图更大时额外补普通同学）。
const FLOOR_ROLES := {
	1: ["student", "student", "student", "student", "student"],
	2: ["student", "student", "student", "student", "juan", "juan"],
	3: ["student", "student", "student", "student", "juan", "juan", "teacher"],
	4: ["student", "student", "student", "student", "juan", "juan", "teacher", "teacher", "guard"],
	5: [
		"student", "student", "student", "student",
		"juan", "juan", "juan",
		"teacher", "teacher",
		"guard", "guard",
	],
}
## 第一层人数上限（含面积加成）
const FLOOR_POP_MAX := 14

## —— 第三层（地狱 11~15F）——
## 每层巡逻数量（设计 §9 难度曲线：11F 12 → 15F 16）。
const HELL_PATROL := {11: 12, 12: 13, 13: 14, 14: 15, 15: 16}
## 每层名单（设计 §7「主力 / 客串」按楼层递进）。
## 现在的值是第二层已有怪物角色的**临时替身**——reserve 的 11 种怪
## （骷髅 / 蜘蛛马 / 泥土怪 / 绿球怪 / 寄生猪 / 巨头婴 / 幽灵老师 / 金属史莱姆 / 团状史莱姆）
## 还没出 4 方向条带，美术那一轮只改这张表（把值换成新角色名），刷怪逻辑一行都不用动。
## 替身对应关系：骷髅→skeleton、蜘蛛马/幽灵老师→grotesque|puppet、泥土怪→zombie、
## 绿球怪/金属史莱姆/团状史莱姆→slime、寄生猪/巨头婴→grotesque。
const HELL_ROLES := {
	11: ["skeleton", "skeleton", "grotesque", "zombie"],
	12: ["skeleton", "zombie", "slime", "grotesque"],
	13: ["slime", "grotesque", "grotesque", "zombie"],
	14: ["grotesque", "puppet", "slime", "minotaur"],
	15: ["skeleton", "zombie", "puppet", "minotaur", "grotesque", "slime", "slime"],
}
const CAMERA_ROOM_MIN_ZOOM := 0.55
const CAMERA_ROOM_PADDING := Vector2(180.0, 140.0)
const CAMERA_ROOM_EXIT_MARGIN := 18.0
const DOOR_INTERACT_RANGE := 72.0
## 镜头边界就用地图矩形（四周已经补了 MAP_PAD 格实体，不会露出空白）
const CAMERA_LIMIT_MARGIN := 0.0

# B12：第 4 关随机停电。间隔 8~16s，每次 0.3~1.0s，只闪一下不常驻。
const BLACKOUT_GAP_MIN := 8.0
const BLACKOUT_GAP_MAX := 16.0
const BLACKOUT_DUR_MIN := 0.3
const BLACKOUT_DUR_MAX := 1.0
## 停电压暗色 + 淡入淡出速度：硬切会在黑/亮之间产生 ~45 级亮度跳变，很晃眼。
const DARK_COLOR := Color(0.24, 0.27, 0.34)
const DARK_FADE := 4.0

# L5 灯光故障（临时停电）：预警触发后循环「亮 → 瞬间骤黑 → 暗等 → 瞬间骤亮」。
# 危险等级越高：点亮时间越短、黑屏越久、黑屏越频繁；怪物脱离范围后恢复稳定照明。
const LIGHT_FAULT_LEVEL := 5
const FAULT_DARK_COLOR := Color(0.028, 0.032, 0.042)
const FAULT_RANGE_TYRANT := 620.0
const FAULT_RANGE_MONSTER := 420.0
const FAULT_RECOVER_DELAY := 0.35
const FAULT_SFX_OUT := "res://assets/sfx/light/light_out.wav"
const FAULT_SFX_IN := "res://assets/sfx/light/light_on.wav"

# C13：死亡界面随机小贴士（和关卡台词分开，短、可执行）
const DEATH_TIPS: Array[String] = [
	"被追时先拐进侧房再关门，直线跑只会把动静带大。",
	"咖啡的 8 秒加速够穿过一条走廊，别提前喝。",
	"答错会制造动静，连错时先停手听一听。",
	"前五层没有安全屋，理智只能靠答对和道具。",
	"暴君怕烟雾和臭气，折叠椅只能拖延两秒。",
	"深夜楼的视野很小，贴着墙走比在走廊中间安全。",
	"关门能挡住追击者，但也会挡住你自己的退路。",
]
const PLAYER_DOWNED_FRONT := preload("res://art/sprites/player/gpt_v2/down_front.png")

const TUTORIAL_QUESTIONS: Array = [
	{"grade": "junior", "subject": "math", "type": "choice", "prompt": "1 + 1 = ?", "options": ["1", "2", "3", "4"], "answer": "2", "explain": "送分题"},
	{"grade": "junior", "subject": "math", "type": "choice", "prompt": "3 × 2 = ?", "options": ["5", "6", "7", "8"], "answer": "6", "explain": "送分题"},
	{"grade": "junior", "subject": "chinese", "type": "choice", "prompt": "在本作里，「内卷」指的是什么？", "options": ["学习", "睡觉", "吃饭", "打游戏"], "answer": "学习", "explain": "送分题"},
]

var map: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _last_hot_level := 0
var world_modulate: CanvasModulate
var level_lights: Node2D
var _light_tex: Texture2D
var _light_time := 0.0
var _lights_on := true
var _world_base_color := Color(0.78, 0.82, 0.92)
var _blackout_active := false
var _blackout_left := 0.0
var _blackout_next := 1.0e9
var _blackout_toast_shown := false
var _last_dark := false
var _dark_mix := 0.0
var _dark_target := 0.0
var _dark_color := DARK_COLOR
var _fault_on := false
var _fault_dark := false
var _fault_timer := 0.0
var _fault_clear := 0.0
var _fault_danger := 0.0
var _dialogue_prev_paused := false
var quiz: CanvasLayer
var camera: Camera2D
var _shake_amp := 0.0
var _shake_left := 0.0
var _shake_tw: Tween
var minimap: Control
var map_visible := true
var menu_layer: CanvasLayer
var menu_music_label: Label
var map_script := preload("res://scripts/school_map.gd")
var minimap_script := preload("res://scripts/minimap.gd")
var student_scene := preload("res://scripts/student.gd")
var desk_scene := preload("res://scripts/interactable.gd")
var active_desk: Dictionary = {}
var studying := false
var study_paused := false
var held_question: Dictionary = {}
var study_efficiency := 1.0
var emptiness_timer := 0.0
var auto_study_timer := 0.0
var sprint_noise_timer := 0.0
var camera_zoom_base := 1.0
var zoom_tween: Tween
var _camera_room_index := -1
var _camera_mode_key := ""
var _camera_zoom_tween: Tween
var end_panel_shown := false
var study_hunt_timer := 0.0
var mark_drift_timer := 0.0
var fog: Node2D
var tyrant: Node2D = null
var tyrant_spawned := false
var pyramid_head: Node2D = null
var pyramid_head_spawned := false
var pyramid_head_script := preload("res://scripts/pyramid_head.gd")
var breath
const BreathScript := preload("res://scripts/breath.gd")
const CONTAM_DESAT_SHADER := preload("res://shaders/contam_desat.gdshader")
## 污染来源（设计 §4.2）：答对 −2 / 答错 +6 / 刑房 +2 每秒 / 祭坛 +3 每秒 / 被抓 +18。
const CONTAM_ANSWER_RIGHT := 2.0
const CONTAM_ANSWER_WRONG := 6.0
const CONTAM_CAUGHT := 18.0
const CONTAM_ROOM_RATE := {"torture": 2.0, "altar": 3.0}
var contam_layer: CanvasLayer
var contam_rect: ColorRect
var contam_mat: ShaderMaterial
var _contam_tier_shown := 0
var _contam_unison_shown := false
var clear_started := false
var transitioning := false
var cutscene_active := false
var screen_fade: ColorRect
var fade_layer: CanvasLayer
var clear_layer: CanvasLayer
var stair_pos := Vector2.ZERO
var room_heat: Array[float] = []
var room_heat_cd: Array[float] = []
var room_heat_tier: Array[int] = []
var rustle_timer := 0.0
var visited_rooms := {}
var item_spawn_script := load("res://scripts/pickup.gd")
var tyrant_script := load("res://scripts/tyrant.gd")
var portal_anchor := Vector2.INF
var stink_cloud := Vector2.INF
var stink_cloud_timer := 0.0
var smoke_cloud := Vector2.INF
var smoke_cloud_timer := 0.0
var _footstep_accum := 0.0
var _footstep_last := Vector2.INF
var lamp_timer := 0.0
var item_fx: ItemFx
var last_run_stars := 0
var last_star_gain := 0
var last_run_practice := false
var modal_stack: Array[CanvasLayer] = []
var tutorial: Node2D
var tutorial_questions: Array = []

func _ready() -> void:
	GameState.get_random_phase()
	_setup_gamepad_bindings()
	_build_world()
	item_fx = ItemFx.new()
	item_fx.player = player
	add_child(item_fx)
	if not SaveManager.has_seen_intro() and not _is_test_run():
		_play_intro(true)
	else:
		_show_menu()

func _is_test_run() -> bool:
	for a in OS.get_cmdline_args():
		if "tests/" in a:
			return true
	return false

## 手柄预绑定：不改 project.godot，运行时把标准 Xbox 布局挂到现有动作上。
## 键盘事件保持不变，手柄只是附加；断线/换手柄都不影响键鼠。
func _setup_gamepad_bindings() -> void:
	_bind_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_bind_joy_button("sprint", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_joy_button("study", JOY_BUTTON_X)
	_bind_joy_button("interact", JOY_BUTTON_A)
	_bind_joy_button("ui_cancel", JOY_BUTTON_B)
	_bind_joy_button("ui_accept", JOY_BUTTON_A)
	_bind_joy_button("ui_up", JOY_BUTTON_DPAD_UP)
	_bind_joy_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_bind_joy_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_bind_joy_button("ui_right", JOY_BUTTON_DPAD_RIGHT)

func _bind_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and int(e.button_index) == button:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

func _bind_joy_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		return
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and int(e.axis) == axis and is_equal_approx(float(e.axis_value), value):
			return
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)

func _play_intro(continue_to_tutorial := false) -> void:
	var intro_script := load("res://scripts/intro.gd")
	if intro_script == null:
		if continue_to_tutorial:
			_start_tutorial()
		else:
			_show_menu()
		return
	var intro: Node = intro_script.new()
	intro.finished.connect(func() -> void:
		SaveManager.mark_intro_seen()
		intro.queue_free()
		if continue_to_tutorial:
			_start_tutorial()
		else:
			_show_menu())
	add_child(intro)
	intro.play()

func _start_tutorial() -> void:
	GameState.start_run("junior", ["math"])
	GameState.tutorial_active = true
	GameState.tyrant_intro_seen = false
	tutorial_questions.clear()
	_setup_level(false)
	if hud != null:
		hud.set_tutorial_mode(true)
		hud.set_task("任务 1/7 · 用 WASD 走到黄色标记")
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.queue_free()
	tutorial = load("res://scripts/tutorial.gd").new()
	add_child(tutorial)
	tutorial.finished.connect(_finish_tutorial)
	tutorial.setup(self)

func _finish_tutorial(_skipped := false) -> void:
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.queue_free()
	tutorial = null
	GameState.tutorial_active = false
	GameState.story_flags["tutorial_done"] = true
	if hud != null:
		hud.set_tutorial_mode(false)
	_play_outro()

func _play_outro() -> void:
	var intro_script := load("res://scripts/intro.gd")
	if intro_script == null:
		_show_menu()
		return
	var outro: Node = intro_script.new()
	outro.finished.connect(func() -> void:
		outro.queue_free()
		_show_menu())
	add_child(outro)
	outro.play_outro()

func _on_skip_tutorial() -> void:
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.skip()

func _abort_tutorial() -> void:
	if tutorial != null and is_instance_valid(tutorial):
		tutorial.queue_free()
	tutorial = null
	GameState.tutorial_active = false
	if hud != null:
		hud.set_tutorial_mode(false)

func _build_world() -> void:
	map = map_script.new()
	add_child(map)
	map.generate(12345, 0)

	player = CharacterBody2D.new()
	player.set_script(load("res://scripts/player.gd"))
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	player.add_child(shape)
	player.collision_mask = 5
	add_child(player)
	player.position = map.exit_pos

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	add_child(camera)
	camera_zoom_base = _zoom_for_map()
	camera.zoom = Vector2(camera_zoom_base, camera_zoom_base)
	if _camera_zoom_tween != null and _camera_zoom_tween.is_valid():
		_camera_zoom_tween.kill()
	_camera_room_index = -1
	_camera_mode_key = ""
	_apply_camera_limits()
	camera.global_position = player.global_position

	fog = load("res://scripts/fog.gd").new()
	add_child(fog)
	fog.setup(map, player)
	_setup_lighting()

	hud = load("res://scripts/hud.gd").new()
	add_child(hud)
	breath = BreathScript.new()
	breath.name = "Breath"
	add_child(breath)
	hud.skip_pressed.connect(_on_skip_tutorial)
	quiz = load("res://scripts/quiz_ui.gd").new()
	add_child(quiz)

	_setup_minimap()

	fade_layer = CanvasLayer.new()
	fade_layer.layer = L_FADE
	add_child(fade_layer)
	screen_fade = ColorRect.new()
	screen_fade.color = Color(0, 0, 0, 0)
	screen_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_fade.visible = false
	fade_layer.add_child(screen_fade)

	# 第二层认知污染：全屏降饱和（CanvasLayer 6，压过雾层 4/5、位于 HUD 10 之下）
	contam_layer = CanvasLayer.new()
	contam_layer.layer = L_CONTAM
	add_child(contam_layer)
	contam_rect = ColorRect.new()
	contam_rect.color = Color.WHITE
	contam_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	contam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contam_mat = ShaderMaterial.new()
	contam_mat.shader = CONTAM_DESAT_SHADER
	contam_mat.set_shader_parameter("saturation", 1.0)
	contam_mat.set_shader_parameter("tint_amount", 0.0)
	contam_rect.material = contam_mat
	contam_rect.visible = false
	contam_layer.add_child(contam_rect)

	_spawn_students()
	_spawn_desks()

	player.interacted.connect(_on_player_interact)
	quiz.connect("answered", _on_answered)
	quiz.opened.connect(_on_quiz_opened)
	quiz.closed.connect(_on_quiz_closed)
	quiz.stood_up.connect(_on_quiz_stood_up)
	map.player_caught.connect(_on_player_caught)
	map.noise_made.connect(_on_noise_made)
	map.room_entered.connect(_on_room_entered)
	map.door_slam.connect(_on_door_slam)
	GameState.hot_changed.connect(_on_hot_changed)

func _light_texture() -> Texture2D:
	if _light_tex != null:
		return _light_tex
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var half := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / half
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_light_tex = ImageTexture.create_from_image(img)
	return _light_tex

func _setup_lighting() -> void:
	if world_modulate == null:
		world_modulate = CanvasModulate.new()
		world_modulate.name = "WorldLight"
		add_child(world_modulate)
	world_modulate.color = Color(0.95, 0.97, 1.0) if GameState.tutorial_active else Color(0.78, 0.82, 0.92)
	_world_base_color = world_modulate.color
	if level_lights != null and is_instance_valid(level_lights):
		level_lights.queue_free()
	level_lights = Node2D.new()
	level_lights.name = "LevelLights"
	add_child(level_lights)
	var cr: Rect2 = map.corridor_rect
	for f in [0.2, 0.5, 0.8]:
		var p := Vector2(cr.position.x + cr.size.x * float(f), cr.get_center().y)
		if not map.is_walkable(p):
			continue
		var lamp := PointLight2D.new()
		lamp.texture = _light_texture()
		lamp.color = Color(1.0, 0.86, 0.66)
		lamp.energy = 0.42
		lamp.texture_scale = 0.62
		lamp.position = p
		level_lights.add_child(lamp)
	_apply_lighting_visibility()

## A10：把「被追 / 搜寻 / 停电」三个来源汇总成呼吸状态。
## 音频窗口只需要读 breath.state / breath.stream_slot。
## D8：按移动距离触发脚步；具体有没有声音由 AudioManager 检查素材后决定。
func _update_footsteps() -> void:
	if player == null or GameState.run_state != GameState.RunState.EXPLORING:
		_footstep_last = Vector2.INF
		return
	if _footstep_last == Vector2.INF:
		_footstep_last = player.position
		return
	var moved := player.position.distance_to(_footstep_last)
	_footstep_last = player.position
	if moved <= 0.01:
		return
	_footstep_accum += moved
	var running := player.velocity.length() > 200.0
	var interval := 34.0 if running else 26.0
	if _footstep_accum >= interval:
		_footstep_accum = 0.0
		AudioManager.play_footstep(_floor_material_at(player.position), player.position, running)


func _floor_material_at(pos: Vector2) -> String:
	if map == null:
		return "tile"
	var i: int = map.room_index_at(pos)
	if i < 0 or i >= map.room_types.size():
		return "tile"
	# 安全屋铺地毯（安静），其余按房间类型
	if i < map.room_roles.size() and String(map.room_roles[i]) == "safe":
		return "carpet"
	match String(map.room_types[i]):
		"classroom", "office", "storage":
			return "wood"
		"stair":
			return "tile"
	return "tile"


func _update_breath() -> void:
	if breath == null:
		return
	var chased := false
	var uneasy := false
	for s in get_tree().get_nodes_in_group("students"):
		if not is_instance_valid(s):
			continue
		var st := String(s.get("state"))
		if st == "chase":
			chased = true
		elif st == "search" or st == "stalk":
			uneasy = true
	if not chased and tyrant_spawned and bool(GameState.tyrant_active):
		chased = true
	breath.set_sources(chased, uneasy, GameState.dark_vision)
	DevMode.breath_label = breath.status_text()

## B12：第 4 关随机停电；未来关卡可用 story_flags["blackout"] 做“拉电闸前一直黑”。
func _update_blackout(delta: float) -> void:
	var permanent := bool(GameState.story_flags.get("blackout", false))
	var running := GameState.run_state == GameState.RunState.EXPLORING or GameState.run_state == GameState.RunState.QUIZ
	var can_blackout := GameState.level == 4 and not permanent and running and not transitioning and not cutscene_active
	if not can_blackout:
		_blackout_active = false
		_blackout_left = 0.0
	elif _blackout_active:
		_blackout_left -= delta
		if _blackout_left <= 0.0:
			_blackout_active = false
			_blackout_next = randf_range(BLACKOUT_GAP_MIN, BLACKOUT_GAP_MAX)
	else:
		_blackout_next -= delta
		if _blackout_next <= 0.0:
			_blackout_active = true
			_blackout_left = randf_range(BLACKOUT_DUR_MIN, BLACKOUT_DUR_MAX)
			if not _blackout_toast_shown:
				_blackout_toast_shown = true
				if hud != null:
					hud.toast("啪——灯灭了。借着手电的光看清脚下")
	var dark := _blackout_active or permanent or not _lights_on
	if dark != _last_dark:
		_last_dark = dark
		_apply_lighting_visibility()


func _apply_lighting_visibility(instant := false) -> void:
	var on := true
	if DevMode.enabled and not DevMode.lighting:
		on = false
	_lights_on = on
	var dark := _blackout_active or _fault_dark or bool(GameState.story_flags.get("blackout", false))
	GameState.dark_vision = dark or not on
	_dark_color = FAULT_DARK_COLOR if _fault_dark else DARK_COLOR
	_dark_target = 1.0 if dark else 0.0
	if instant:
		_dark_mix = _dark_target
	if world_modulate != null:
		world_modulate.visible = on
		world_modulate.color = _world_base_color.lerp(_dark_color, _dark_mix)
	if level_lights != null:
		level_lights.visible = on

## 停电/恢复时把世界色温渐变过去，避免一帧内从亮到黑的硬切。
## 注意：L5 灯光故障走 instant 分支，按规格要求「瞬间骤黑/骤亮」，不走这里。
func _update_dark_mix(delta: float) -> void:
	if is_equal_approx(_dark_mix, _dark_target):
		return
	_dark_mix = move_toward(_dark_mix, _dark_target, delta * DARK_FADE)
	if world_modulate != null:
		world_modulate.color = _world_base_color.lerp(_dark_color, _dark_mix)

func _update_lights(delta: float) -> void:
	if DevMode.enabled and DevMode.lighting != _lights_on:
		_apply_lighting_visibility()
	if not _lights_on or level_lights == null:
		return
	_light_time += delta
	var i := 0
	for child in level_lights.get_children():
		if child is PointLight2D:
			# _dark_mix 把走廊灯一起淡出，停电不再是瞬间全灭
			child.energy = (0.42 + sin(_light_time * 2.1 + float(i) * 1.7) * 0.045) * (1.0 - _dark_mix)
		i += 1

# ---------------------------------------------------------------- L5 灯光故障

## 0=关闭 / 35=减弱 / 100=正常。减弱时点亮更久、黑屏更短、触发门槛更高。
func light_fault_strength() -> float:
	return clampf(float(SaveManager.get_setting("light_fault", 100.0)) / 100.0, 0.0, 1.0)

## 单次「正常亮着」的时长。危险越高上限越短。
func fault_lit_time(danger: float) -> float:
	var d := clampf(danger, 0.0, 1.0)
	var t := randf_range(0.4, lerpf(2.0, 0.9, d))
	return t * lerpf(2.0, 1.0, light_fault_strength())

## 单次「骤黑」的时长。危险越高下限越长。
func fault_dark_time(danger: float) -> float:
	var d := clampf(danger, 0.0, 1.0)
	var t := randf_range(lerpf(0.2, 0.6, d), 1.2)
	return t * lerpf(0.45, 1.0, light_fault_strength())

## 预警强度 0~1：暴君按距离，普通学生按 chase/search/stalk + 距离；离开范围即 0。
func threat_danger() -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	var p := player.position
	var best := 0.0
	for t in get_tree().get_nodes_in_group("tyrants"):
		if not is_instance_valid(t):
			continue
		if bool(t.get("fading")):
			continue
		var idle_v = t.get("idle_timer")
		var stun_v = t.get("stun_timer")
		var rec_v = t.get("recover_timer")
		if (idle_v != null and float(idle_v) > 0.0) \
				or (stun_v != null and float(stun_v) > 0.0) \
				or (rec_v != null and float(rec_v) > 0.0):
			continue
		var d := p.distance_to((t as Node2D).position)
		if d > FAULT_RANGE_TYRANT:
			continue
		best = maxf(best, 0.35 + 0.65 * (1.0 - d / FAULT_RANGE_TYRANT))
	for s in get_tree().get_nodes_in_group("students"):
		if not is_instance_valid(s):
			continue
		var st := String(s.get("state"))
		var factor := 0.0
		if st == "chase":
			factor = 1.0
		elif st == "search":
			factor = 0.75
		elif st == "stalk":
			factor = 0.6
		else:
			continue
		var d := p.distance_to((s as Node2D).position)
		if d > FAULT_RANGE_MONSTER:
			continue
		best = maxf(best, factor * (0.35 + 0.65 * (1.0 - d / FAULT_RANGE_MONSTER)))
	return clampf(best, 0.0, 1.0)

func _update_light_fault(delta: float) -> void:
	var running := GameState.run_state == GameState.RunState.EXPLORING \
		or GameState.run_state == GameState.RunState.QUIZ
	var strength := light_fault_strength()
	if GameState.level != LIGHT_FAULT_LEVEL or strength <= 0.001 \
			or not running or transitioning or cutscene_active:
		_stop_light_fault()
		return
	_fault_danger = threat_danger()
	var threshold := lerpf(0.55, 0.12, strength)
	if not _fault_on:
		if _fault_danger < threshold:
			return
		# 预警触发：先正常亮 0.4~2s，然后进入「骤黑/骤亮」循环
		_fault_on = true
		_fault_dark = false
		_fault_clear = 0.0
		_fault_timer = fault_lit_time(_fault_danger)
		_apply_lighting_visibility(true)
		return
	if _fault_danger <= 0.001:
		_fault_clear += delta
		if _fault_clear >= FAULT_RECOVER_DELAY:
			_stop_light_fault()
		return
	_fault_clear = 0.0
	_fault_timer -= delta
	if _fault_timer > 0.0:
		return
	# 无过渡硬切：断电 → 近全黑；恢复 → 直接跳回正常亮度
	_fault_dark = not _fault_dark
	_fault_timer = fault_dark_time(_fault_danger) if _fault_dark else fault_lit_time(_fault_danger)
	_apply_lighting_visibility(true)
	_play_light_fault_sfx(_fault_dark)

func _stop_light_fault() -> void:
	var was_dark := _fault_dark
	if not _fault_on and not was_dark:
		_fault_clear = 0.0
		return
	_fault_on = false
	_fault_dark = false
	_fault_timer = 0.0
	_fault_clear = 0.0
	_apply_lighting_visibility(true)
	if was_dark:
		_play_light_fault_sfx(false)

func _play_light_fault_sfx(dark: bool) -> void:
	if AudioManager == null:
		return
	AudioManager.play_sfx(FAULT_SFX_OUT if dark else FAULT_SFX_IN, -4.0, randf_range(0.96, 1.04))


func _setup_minimap() -> void:
	if not MINIMAP_ENABLED:
		return
	minimap = minimap_script.new()
	hud.add_child(minimap)
	minimap.setup(map, player)
	# 贴左：挂在状态卡正下方（状态卡换边时跟着换，见 _layout_minimap）
	minimap.anchor_left = 0.0
	minimap.anchor_top = 0.0
	minimap.anchor_right = 0.0
	minimap.anchor_bottom = 0.0
	minimap.offset_left = 0.0
	minimap.offset_top = 0.0
	minimap.offset_right = minimap.size.x
	minimap.offset_bottom = minimap.size.y
	minimap.position = Vector2(12.0, 96.0)
	_apply_minimap_visibility()

## 小地图挂在左上信息卡正下方；答题时临时收起，答题结束恢复玩家自己的开关。
func _layout_minimap() -> void:
	if minimap == null or not is_instance_valid(minimap) or hud == null or not is_instance_valid(hud):
		return
	var pos := Vector2(12.0, 96.0)
	var pr: Rect2 = hud._panel_rect()
	if pr.size.x > 10.0:
		pos = Vector2(pr.position.x, pr.end.y + 8.0)
	var vw: float = get_viewport().get_visible_rect().size.x
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vw - minimap.size.x - 8.0))
	minimap.position = pos

func _apply_minimap_visibility() -> void:
	if minimap == null or not is_instance_valid(minimap):
		return
	minimap.visible = map_visible and not (quiz != null and quiz.is_open)

func _toggle_minimap() -> void:
	map_visible = not map_visible
	_apply_minimap_visibility()
	if hud != null:
		hud.toast("小地图：%s（M 切换）" % ("开" if map_visible else "关"))

func _zoom_for_map() -> float:
	if GameState.tutorial_active:
		return 1.45
	# 连续大地图：固定缩放，一屏约 68 格（CELL=20 → 0.95），房间占屏幕 2/3 左右
	return 0.95

func _apply_camera_limits() -> void:
	if map.world_rect.size.x <= 0.0:
		return
	# 稍微放宽一点，避免最外圈房间被顶到屏幕边上（外面露出的是深色背景）
	var m := 20.0 * CAMERA_LIMIT_MARGIN
	camera.limit_left = int(map.world_rect.position.x - m)
	camera.limit_right = int(map.world_rect.end.x + m)
	camera.limit_top = int(map.world_rect.position.y - m)
	camera.limit_bottom = int(map.world_rect.end.y + m)

## 房间：完整取景并以房间中心为锚点；走廊：主角固定在画面中心。
## 两种模式只在空间类别变化时调整缩放，位置由 Camera2D 平滑追踪。
func _camera_follow() -> void:
	if camera == null or player == null or not is_instance_valid(player):
		return
	var p: Vector2 = player.global_position
	var t: Vector2 = p
	var room_index := -1
	if not GameState.tutorial_active and map != null and is_instance_valid(map):
		room_index = map.room_index_at(p)
		# 门槛附近保留当前房间模式一小段距离，避免跨边界时镜头反复切换。
		if room_index < 0 and _camera_room_index >= 0 and _camera_room_index < map.rooms.size():
			if map.rooms[_camera_room_index].grow(CAMERA_ROOM_EXIT_MARGIN).has_point(p):
				room_index = _camera_room_index
	if room_index >= 0:
		t = map.rooms[room_index].get_center()
	_camera_room_index = room_index

	var mode_key := "room:%d" % room_index if room_index >= 0 else "follow"
	if mode_key != _camera_mode_key:
		_camera_mode_key = mode_key
		var target_zoom := camera_zoom_base
		if room_index >= 0:
			target_zoom = _camera_fit_zoom(map.rooms[room_index])
		if _camera_zoom_tween != null and _camera_zoom_tween.is_valid():
			_camera_zoom_tween.kill()
		_camera_zoom_tween = create_tween()
		_camera_zoom_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_camera_zoom_tween.tween_property(camera, "zoom", Vector2(target_zoom, target_zoom), 0.32)
	camera.global_position = t

func _camera_fit_zoom(room: Rect2) -> float:
	var view := get_viewport().get_visible_rect().size - CAMERA_ROOM_PADDING
	var fit_x := view.x / maxf(room.size.x, 1.0)
	var fit_y := view.y / maxf(room.size.y, 1.0)
	return clampf(minf(camera_zoom_base, minf(fit_x, fit_y)), CAMERA_ROOM_MIN_ZOOM, camera_zoom_base)

func _setup_level(p_spawn_random := false) -> void:
	_close_all_modals()
	menu_layer = null
	clear_layer = null
	_stop_study()
	end_panel_shown = false
	clear_started = false
	cutscene_active = false
	study_hunt_timer = 0.0
	mark_drift_timer = 0.0
	GameState.tyrant_active = false
	GameState.cutscene_active = false
	GameState.active_effects.clear()
	GameState.wrong_questions.clear()
	GameState.residual_pages = 0
	GameState.hint_tokens = 0
	GameState.dark_vision = false
	GameState.story_flags.erase("blackout")
	_blackout_active = false
	_blackout_left = 0.0
	_blackout_next = randf_range(5.0, 10.0) if GameState.level == 4 else 1.0e9
	_blackout_toast_shown = false
	_fault_on = false
	_fault_dark = false
	_fault_timer = 0.0
	_fault_clear = 0.0
	_fault_danger = 0.0
	_last_dark = false
	_apply_lighting_visibility(true)
	_last_dark = GameState.dark_vision
	# 进层/读档时不补播旧档位的提示，只记住当前档位
	_contam_tier_shown = GameState.contamination_tier() if GameState.world == 2 and not GameState.tutorial_active else 0
	_contam_unison_shown = _contam_tier_shown >= 4
	_update_contam_visual()
	_footstep_accum = 0.0
	_footstep_last = Vector2.INF
	emptiness_timer = 0.0
	auto_study_timer = 0.0
	sprint_noise_timer = 0.0
	rustle_timer = 0.0
	lamp_timer = 0.0
	portal_anchor = Vector2.INF
	if item_fx != null:
		item_fx.clear()
	tyrant_spawned = false
	tyrant = null
	pyramid_head_spawned = false
	pyramid_head = null
	if clear_layer != null and is_instance_valid(clear_layer):
		_pop_modal(clear_layer)
		clear_layer = null
	if quiz != null and quiz.is_open:
		quiz.close()
	for n in get_tree().get_nodes_in_group("tyrants"):
		n.queue_free()
	for n in get_tree().get_nodes_in_group("pyramid_heads"):
		n.queue_free()
	for n in get_tree().get_nodes_in_group("students"):
		n.queue_free()
	for n in get_tree().get_nodes_in_group("pickups"):
		n.queue_free()
	if GameState.tutorial_active:
		map.generate_tutorial()
	else:
		map.generate(GameState.seed_value + GameState.level * 7919, 0)
	stair_pos = map.exit_pos
	if not map.stair_rects.is_empty():
		stair_pos = map._walkable_center(map.stair_rects[0])
	fog.reset_forget()
	fog.tutorial_mode = GameState.tutorial_active
	if GameState.tutorial_active:
		if fog.halo != null:
			fog.halo.visible = false
		if fog.ambient != null:
			fog.ambient.visible = false
	if fog.has_method("set_tyrant_active"):
		fog.set_tyrant_active(false, GameState.level)
	player.position = _tutorial_spawn() if GameState.tutorial_active else (_random_spawn_position() if p_spawn_random else map.exit_pos)
	player.velocity = Vector2.ZERO
	player.stun_timer = 0.0
	player.can_move = true
	player.clear_item_buffs()
	if GameState.ability("shoes") > 0:
		player.passive_speed_mult = 1.1
		player.noise_mult = 0.8
	if GameState.ability("stopwatch") > 0:
		player.dash_charge_mult = 1.2
	player.passive_speed_mult *= 1.0 + GameState.passive_speed_bonus()
	player.dash_charge_mult *= 1.0 + GameState.dash_charge_bonus()
	if screen_fade != null:
		screen_fade.color.a = 0.0
		screen_fade.visible = false
		screen_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if zoom_tween != null and zoom_tween.is_valid():
		zoom_tween.kill()
	camera_zoom_base = _zoom_for_map()
	camera.zoom = Vector2(camera_zoom_base, camera_zoom_base)
	_apply_camera_limits()
	camera.reset_smoothing()
	camera.global_position = player.global_position
	visited_rooms.clear()
	if minimap != null and minimap.has_method("reset_discovered"):
		minimap.reset_discovered()
	room_heat.clear()
	room_heat_cd.clear()
	room_heat_tier.clear()
	for i in map.rooms.size():
		room_heat.append(0.0)
		room_heat_cd.append(0.0)
		room_heat_tier.append(0)
	if GameState.tutorial_active:
		_spawn_desks()
	else:
		_spawn_students()
		_spawn_desks()
		_spawn_high_value_spots()
		_spawn_items()
	player.position = _tutorial_spawn() if GameState.tutorial_active else (_random_spawn_position() if p_spawn_random else map.exit_pos)
	player.velocity = Vector2.ZERO
	camera.reset_smoothing()
	camera.global_position = player.global_position
	_setup_lighting()
	if GameState.run_state == GameState.RunState.CLEARED:
		GameState.run_state = GameState.RunState.EXPLORING

func _start_level(p_level: int = 1, practice := false) -> void:
	var was_cleared := GameState.game_cleared
	GameState.start_run(GameState.grade_id, GameState.subjects)
	GameState.set_level(p_level)
	GameState.practice_mode = practice
	# start_run 会清结局标记；练习重玩不能改写结局记录。
	if practice:
		GameState.game_cleared = was_cleared
	GameState.get_random_phase()
	_setup_level(true)

func _random_spawn_position() -> Vector2:
	if map == null or map.rooms.is_empty():
		return map.exit_pos if map != null else Vector2.ZERO
	var candidates: Array[int] = []
	for i in map.rooms.size():
		var t: String = String(map.room_types[i])
		if t == "hall" or t == "stair":
			continue
		if i == map.entry_room_index:
			continue
		candidates.append(i)
	if candidates.is_empty():
		return map.exit_pos
	candidates.shuffle()
	var offsets: Array[Vector2] = [
		Vector2.ZERO, Vector2(36, 0), Vector2(-36, 0), Vector2(0, 32), Vector2(0, -32),
		Vector2(36, 32), Vector2(-36, 32), Vector2(36, -32), Vector2(-36, -32),
	]
	for idx in candidates:
		var center: Vector2 = map._walkable_center(map.rooms[idx], idx)
		for off in offsets:
			var p: Vector2 = center + off
			if _spawn_point_clear(p):
				return p
	return map.exit_pos

func _tutorial_spawn() -> Vector2:
	if map.rooms.is_empty():
		return map.exit_pos
	var center: Vector2 = map._walkable_center(map.rooms[0], 0)
	for off in [Vector2(-80, 0), Vector2(80, 0), Vector2(0, 60), Vector2(0, -60), Vector2(-120, 0)]:
		var p: Vector2 = center + off
		if map.is_walkable(p) and _spawn_point_clear(p):
			return p
	return center

func _spawn_point_clear(p: Vector2) -> bool:
	if map == null or not map.is_walkable(p) or map.door_blocks_point(p):
		return false
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Node2D):
			continue
		for c in n.get_children():
			if c is StaticBody2D:
				for s in c.get_children():
					if s is CollisionShape2D and s.shape is RectangleShape2D:
						if (s.get_global_transform() * s.shape.get_rect()).grow(14.0).has_point(p):
							return false
	for r in map.box_rects:
		if r.grow(14.0).has_point(p):
			return false
	return true

func _spawn_students() -> void:
	for s in get_tree().get_nodes_in_group("students"):
		s.queue_free()
	if map.rooms.is_empty(): return
	# 第三层（地狱 11~15F）：名单与数量单开一张表，一个人都不刷（设计 §1「人：一个都没有」）。
	if GameState.world >= 3:
		_spawn_bodies(_hell_roles())
		_spawn_mimics()
		return
	# 楼层构成：先用该层名单（老师/保安不会因为随机而缺席），
	# 地图比基准（约 3000 格）大就补普通同学，最多 3 个，总数上限 14。
	var lv := clampi(GameState.level, 1, 5)
	var base: Array = FLOOR_ROLES.get(lv, FLOOR_ROLES[1])
	var area_cells: int = map.gw * map.gh
	var extra: int = clampi(int((area_cells - 3000) / 1600.0), 0, 3)
	var count: int = mini(base.size() + extra, FLOOR_POP_MAX)
	var roles: Array[String] = []
	for i in count:
		roles.append(String(base[i]) if i < base.size() else "student")
	# 第二层（地牢，6F 起）才混入怪物；第一层是正常学校，一个人形之外的东西都不该有
	if GameState.world >= 2:
		var chosen: Array[String] = []
		match GameState.level:
			6:
				chosen = ["slime"]
			7:
				chosen = ["slime", "skeleton", "zombie"]
			8:
				chosen = ["slime", "skeleton", "puppet", "impostor"]
			9:
				chosen = ["slime", "zombie", "puppet", "impostor"]
			10:
				chosen = ["slime", "zombie", "minotaur", "impostor"]
			_:
				chosen = []
		for k in chosen.size():
			if k < roles.size():
				roles[k] = chosen[k]
	roles.shuffle()
	_spawn_bodies(roles)

	# 宝箱怪只属于第二层（地牢），第一层不生成
	if GameState.world >= 2:
		_spawn_mimics()

## 按名单生成巡逻单位（数量 = 名单长度）。刷怪点不够时落到出生点兜底。
func _spawn_bodies(roles: Array[String]) -> void:
	if roles.is_empty():
		return
	var spots: Array[Vector2] = map.spawn_points(roles.size(), true)
	for i in roles.size():
		var student: CharacterBody2D = student_scene.new()
		student.collision_layer = 2
		student.collision_mask = 1
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 11.0
		shape.shape = circle
		student.add_child(shape)
		student.monster_variant = randi_range(1, student_scene.MONSTER_PACK_COUNT)
		student.slime_variant = randi_range(1, student_scene.SLIME_COUNT)
		student.impostor_variant = randi_range(1, 4)
		student.set_role(roles[i])
		student.position = spots[i] if i < spots.size() else map.exit_pos
		add_child(student)
		student.setup(map, player)

## 第三层每层的巡逻名单：数量按 HELL_PATROL（12→16），全员怪物、零人类。
func _hell_roles() -> Array[String]:
	var lv := clampi(GameState.level, 11, 15)
	var n := int(HELL_PATROL.get(lv, 12))
	var pool: Array = HELL_ROLES.get(lv, HELL_ROLES[11])
	var out: Array[String] = []
	for i in n:
		out.append(String(pool[i % pool.size()]))
	out.shuffle()
	return out

## 宝箱怪：藏在储物间的箱子堆里，玩家靠近才醒（第一层不调用）。
func _spawn_mimics() -> void:
	var mimic_n := 0
	if GameState.world >= 3:
		# 第三层按设计 §7 客串列：11~12F 没有宝箱怪，13F 起才出现，15F 两只。
		# 伪装贴图仍是储物箱，「伪装骨箱」等 reserve 素材那一轮一起改。
		if GameState.level >= 13:
			mimic_n = 1
		if GameState.level >= 15:
			mimic_n = 2
	else:
		if GameState.level >= 6:
			mimic_n = 1
		if GameState.level >= 8:
			mimic_n = 2
	var mimic_spots: Array[Vector2] = []
	for br in map.box_rects:
		mimic_spots.append((br as Rect2).get_center())
	if mimic_spots.size() < mimic_n:
		for i in map.rooms.size():
			var t := String(map.room_types[i])
			if t == "hall" or t == "stair":
				continue
			mimic_spots.append(map._walkable_center(map.rooms[i], i))
	mimic_spots.shuffle()
	for k in mini(mimic_n, mimic_spots.size()):
		var mon: CharacterBody2D = student_scene.new()
		mon.collision_layer = 2
		mon.collision_mask = 1
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 11.0
		shape.shape = circle
		mon.add_child(shape)
		mon.mimic_variant = randi_range(1, student_scene.MIMIC_COUNT)
		mon.set_role("mimic")
		mon.position = mimic_spots[k]
		add_child(mon)
		mon.setup(map, player)
		mon.state = "disguise"

func _spawn_desks() -> void:
	for d in get_tree().get_nodes_in_group("interactables"):
		d.queue_free()
	for desk_data in map.desks:
		_make_desk(desk_data["pos"], desk_data["efficiency"], desk_data["room"], desk_data.get("rect", Rect2(-20.0, -10.0, 40.0, 20.0)))

func _make_desk(pos: Vector2, eff: float, room: int, rect: Rect2) -> Node2D:
	var desk: Node2D = desk_scene.new()
	desk.setup_desk(pos, eff, room)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = rect.size
	shape.shape = rs
	body.add_child(shape)
	desk.add_child(body)
	add_child(desk)
	return desk

func _spawn_high_value_spots() -> void:
	var office_rooms: Array[int] = []
	for i in map.rooms.size():
		if String(map.room_types[i]) == "office":
			office_rooms.append(i)
	office_rooms.shuffle()
	var made := 0
	for idx in office_rooms:
		if made >= 1:
			break
		var pos: Vector2 = map._walkable_center(map.rooms[idx], idx)
		if pos.distance_to(map.exit_pos) < 40.0:
			continue
		_make_desk(pos, 1.5, idx, Rect2(-20.0, -10.0, 40.0, 20.0))
		made += 1
	var room_pool: Array[int] = []
	for i in map.rooms.size():
		var t: String = String(map.room_types[i])
		if t != "hall" and t != "stair" and t != "office" and t != "toilet":
			room_pool.append(i)
	room_pool.shuffle()
	if not room_pool.is_empty():
		var idx: int = room_pool[0]
		var pos: Vector2 = map._walkable_center(map.rooms[idx], idx)
		var too_close := false
		for d in get_tree().get_nodes_in_group("interactables"):
			if d.position.distance_to(pos) < 55.0:
				too_close = true
				break
		if not too_close:
			_make_desk(pos, 1.6, idx, Rect2(-20.0, -10.0, 40.0, 20.0))

func _spawn_items() -> void:
	var pool: Array[int] = []
	for i in map.rooms.size():
		var t: String = String(map.room_types[i])
		if t != "hall" and t != "stair":
			pool.append(i)
	if pool.is_empty():
		return
	pool.shuffle()
	# E4：宝箱房优先放第一件道具
	if map.treasure_room_index >= 0 and pool.has(map.treasure_room_index):
		pool.erase(map.treasure_room_index)
		pool.push_front(map.treasure_room_index)
	var want: int = mini(4, pool.size())
	for i in want:
		var idx: int = pool[i]
		var pos: Vector2 = map._walkable_center(map.rooms[idx], idx)
		var pickup = item_spawn_script.new()
		var id: String = GameState.pick_loot()
		var def: Dictionary = GameState.get_item_def(id)
		pickup.setup(id, def.get("color", Color.WHITE))
		pickup.position = pos + Vector2(randf_range(-18, 18), randf_range(-12, 12))
		pickup.picked.connect(_on_item_picked)
		pickup.full.connect(_on_item_full)
		add_child(pickup)

	# 套间（密室）：额外放一件奖励，保证「找到里间就有收获」
	if map.nested_room_index >= 0 and map.nested_room_index < map.rooms.size():
		var npos: Vector2 = map._walkable_center(map.rooms[map.nested_room_index], map.nested_room_index)
		var taken := false
		for n in get_tree().get_nodes_in_group("pickups"):
			if (n as Node2D).position.distance_to(npos) < 44.0:
				taken = true
				break
		if not taken:
			var hidden = item_spawn_script.new()
			var hid: String = GameState.pick_loot()
			var hdef: Dictionary = GameState.get_item_def(hid)
			hidden.setup(hid, hdef.get("color", Color.WHITE))
			hidden.position = npos + Vector2(randf_range(-14, 14), randf_range(-10, 10))
			hidden.picked.connect(_on_item_picked)
			hidden.full.connect(_on_item_full)
			add_child(hidden)

func _spawn_anti_tyrant_drops() -> void:
	var pool: Array[int] = []
	for i in map.rooms.size():
		var t := String(map.room_types[i])
		if t != "hall" and t != "stair" and t != "corridor":
			pool.append(i)
	pool.shuffle()
	var spots: Array[Vector2] = []
	for idx in pool:
		var p: Vector2 = map._walkable_center(map.rooms[idx], idx)
		var too_close := false
		for n in get_tree().get_nodes_in_group("pickups"):
			if n.position.distance_to(p) < 60.0:
				too_close = true
				break
		if too_close:
			continue
		if tyrant != null and is_instance_valid(tyrant) and p.distance_to(tyrant.position) < 120.0:
			continue
		spots.append(p)
		if spots.size() >= 2:
			break
	# 兜底：候选房间不足（附近已有掉落/暴君占位）时，放宽距离限制补满 2 个
	if spots.size() < 2:
		for idx in pool:
			var p: Vector2 = map._walkable_center(map.rooms[idx], idx)
			var dup := false
			for s in spots:
				if s.distance_to(p) < 24.0:
					dup = true
					break
			if dup:
				continue
			spots.append(p)
			if spots.size() >= 2:
				break
	for i in spots.size():
		var id: String = ANTI_TYRANT_ITEMS[i % ANTI_TYRANT_ITEMS.size()]
		if i > 0 and randf() > 0.65:
			id = GameState.pick_loot()
		var def: Dictionary = GameState.get_item_def(id)
		var pickup = item_spawn_script.new()
		pickup.setup(id, def.get("color", Color.WHITE))
		pickup.position = spots[i] + Vector2(randf_range(-18, 18), randf_range(-12, 12))
		pickup.picked.connect(_on_item_picked)
		pickup.full.connect(_on_item_full)
		add_child(pickup)

func _on_item_picked(item_id: String) -> void:
	if hud != null and player != null:
		# A8：图标从地面飞进背包槽，落位时槽位闪一下（音效由音频窗口接）
		hud.fly_item(item_id, player.global_position + Vector2(0.0, -18.0))

func _on_item_full(item_id: String) -> void:
	var def: Dictionary = GameState.get_item_def(item_id)
	hud.toast("背包已满，无法拾取 %s" % String(def.get("name", item_id)))

func _process(delta: float) -> void:
	_update_contamination(delta)
	_update_blackout(delta)
	_update_light_fault(delta)
	_update_dark_mix(delta)
	_update_lights(delta)
	_update_breath()
	_update_footsteps()
	_update_lingering_items(delta)
	if menu_music_label != null and is_instance_valid(menu_music_label):
		menu_music_label.text = _menu_info_text()
	if transitioning or cutscene_active:
		return
	_camera_follow()
	_layout_minimap()
	map.explore_room_at(player.position)

	# 第二层安全屋：进入后按秒回理智 / 降污染（设计 §8）；音频窗口也读这个字段。
	var in_safe: bool = map.is_safe_room_at(player.position)
	GameState.in_safe_room = in_safe
	if in_safe and GameState.world >= 2 and GameState.run_state == GameState.RunState.EXPLORING:
		GameState.restore_emptiness(6.0 * delta)
		GameState.restore_contamination(6.0 * delta)
	_update_audio_space(in_safe)

	var rs := GameState.run_state
	if rs == GameState.RunState.GAMEOVER:
		_on_game_over()
		return
	if rs == GameState.RunState.CLEARED:
		if quiz.is_open:
			quiz.close()
		_on_level_cleared()
		return
	if rs != GameState.RunState.EXPLORING and rs != GameState.RunState.QUIZ:
		return

	GameState.level_time += delta
	GameState.play_time += delta
	GameState.tick_effects(delta)
	GameState.judge_hammer_cooldown = maxf(0.0, GameState.judge_hammer_cooldown - delta)
	if quiz.is_open and not study_paused:
		GameState.quiz_time += delta
	if GameState.intel_reveal_timer > 0.0:
		GameState.intel_reveal_timer = maxf(0.0, GameState.intel_reveal_timer - delta)
	_update_answer_efficiency()
	_update_room_heat(delta)
	if lamp_timer > 0.0:
		lamp_timer = maxf(0.0, lamp_timer - delta)

	var active_study: bool = studying and not study_paused
	if rs == GameState.RunState.EXPLORING:
		if player.velocity.length() > 5.0 and player.is_dashing():
			sprint_noise_timer += delta
			if sprint_noise_timer >= 0.7:
				sprint_noise_timer = 0.0
				map.noise_made.emit(player.position, 12.0)
		else:
			sprint_noise_timer = 0.0
		if active_study:
			_study_noise_tick(delta)
		elif not GameState.tutorial_active and not GameState.in_safe_room:
			# 第二层：空虚衰减速度跟污染挂钩（0.4~2.0/s），第一层恒 1.0/s
			emptiness_timer += GameState.emptiness_decay_rate() * delta
			if emptiness_timer >= 1.0:
				var ticks := int(emptiness_timer)
				emptiness_timer -= float(ticks)
				GameState.damage_emptiness(float(ticks))
		_mark_drift_tick(delta)
	elif rs == GameState.RunState.QUIZ and active_study:
		_study_noise_tick(delta)

	_maybe_spawn_tyrant()

	if GameState.run_state == GameState.RunState.GAMEOVER:
		_on_game_over()
		return
	if GameState.run_state == GameState.RunState.CLEARED:
		if quiz.is_open:
			quiz.close()
		_on_level_cleared()
		return
	_update_prompt()

## 认知污染：来源结算 + 全屏降饱和 + 跨档提示。
## 视觉层每帧刷新；来源只在「探索中 + 不在安全屋」时结算（安全屋抵消污染）。
func _update_contamination(delta: float) -> void:
	if map == null or player == null or not is_instance_valid(player):
		return
	if not GameState.tutorial_active and GameState.world == 2:
		if GameState.run_state == GameState.RunState.EXPLORING and not transitioning \
				and not cutscene_active and not GameState.in_safe_room:
			var ri: int = map.room_index_at(player.position)
			if ri >= 0 and ri < map.room_types.size():
				var rate: float = float(CONTAM_ROOM_RATE.get(String(map.room_types[ri]), 0.0))
				if rate > 0.0:
					GameState.damage_contamination(rate * delta)
	_update_contam_visual()

## 设计 §4.3：污染 0~100 → 饱和度 1~0；≥50 起叠一点紫色，避免纯灰像显示器坏了。
func _update_contam_visual() -> void:
	if contam_rect == null or not is_instance_valid(contam_rect):
		return
	var active: bool = GameState.world == 2 and not GameState.tutorial_active
	var ratio: float = clampf(GameState.contamination_ratio(), 0.0, 1.0)
	if not active or ratio <= 0.001:
		contam_rect.visible = false
	else:
		contam_rect.visible = true
		contam_mat.set_shader_parameter("saturation", clampf(1.0 - ratio, 0.0, 1.0))
		contam_mat.set_shader_parameter("tint_amount", smoothstep(0.5, 1.0, ratio))
	var tier: int = GameState.contamination_tier() if active else 0
	if tier != _contam_tier_shown:
		var rising: bool = tier > _contam_tier_shown
		_contam_tier_shown = tier
		if rising:
			_announce_contam_tier(tier)
	if tier >= 4:
		if not _contam_unison_shown:
			_contam_unison_shown = true
			_on_contam_unison()
	else:
		_contam_unison_shown = false

## 跨过 25/50/75 时的一次性提示（75 的篡改症状由 quiz_ui 自己表现）。
func _announce_contam_tier(tier: int) -> void:
	var lines := [
		"",
		"污染加深：错视——小地图上的敌人标记开始骗你。",
		"污染加深：幻听——背景里有人在叫你，别回头。",
		"污染加深：篡改——答题时错误选项会闪一下。",
		"",
	]
	var k: int = clampi(tier, 0, lines.size() - 1)
	if k <= 0 or k >= 4:
		return
	if hud != null:
		hud.toast(String(lines[k]))
	Fx.flash(self, Color(0.62, 0.44, 0.86), 0.18, 0.45)

## 污染满 100：一次性的「同化」演出（不硬失败，只是画面/敌人到顶）。
func _on_contam_unison() -> void:
	if hud != null:
		hud.toast("污染满溢：同化——你已习惯这里的声音。")
	Fx.flash(self, Color(0.78, 0.60, 1.0), 0.30, 0.60)
	Fx.shake(self, 2)

func _update_answer_efficiency() -> void:
	if not studying:
		GameState.answer_efficiency = 1.0
		return
	var aura := 1.0
	if tyrant != null and is_instance_valid(tyrant) and tyrant.has_method("aura_factor"):
		aura = float(tyrant.aura_factor())
	var lamp := 2.0 if lamp_timer > 0.0 else 1.0
	var notes := 1.0 + 0.1 * float(GameState.ability("notes"))
	GameState.answer_efficiency = study_efficiency * aura * lamp * notes

func _study_noise_tick(delta: float) -> void:
	rustle_timer += delta
	var interval := 2.2
	if lamp_timer > 0.0:
		interval = 1.4
	if rustle_timer < interval:
		return
	rustle_timer = 0.0
	var strength := 18.0 if lamp_timer <= 0.0 else 28.0
	if GameState.ability("ears") > 0:
		strength *= 0.5
	strength *= player.noise_mult
	map.noise_made.emit(player.position, strength)
	if strength >= 8.0:
		_dispatch_investigators(1, 5.0, player.position)

func _update_room_heat(delta: float) -> void:
	for i in room_heat.size():
		if room_heat_cd[i] > 0.0:
			room_heat_cd[i] = maxf(0.0, room_heat_cd[i] - delta)
			continue
		if room_heat[i] > 0.0:
			room_heat[i] = maxf(0.0, room_heat[i] - delta / 12.0)
		var tier := _heat_tier(room_heat[i])
		room_heat_tier[i] = tier

func _heat_tier(value: float) -> int:
	if value >= 6.0:
		return 3
	if value >= 4.0:
		return 2
	if value >= 2.0:
		return 1
	return 0

func _add_room_heat(index: int) -> void:
	if index < 0 or index >= room_heat.size():
		return
	var old_tier := room_heat_tier[index]
	room_heat[index] += 1.0
	room_heat_cd[index] = 10.0
	var tier := _heat_tier(room_heat[index])
	room_heat_tier[index] = tier
	if tier <= old_tier or index >= map.rooms.size():
		return
	var target: Vector2 = map._walkable_center(map.rooms[index], index)
	if tier == 2:
		_dispatch_investigators(1, 20.0, target, 0.15)
		hud.toast("这间房被盯上了：巡查者正在赶来！")
	elif tier >= 3:
		_dispatch_investigators(3, 34.0, target, 0.25)
		_spawn_temp_investigator(target, 34.0, 0.25)
		hud.toast("搜查升级：多名巡查者冲向你所在的房间！")

func _mark_drift_tick(delta: float) -> void:
	var w: int = GameState.warnings
	if w < 1:
		mark_drift_timer = 0.0
		return
	mark_drift_timer += delta
	var interval := 15.0
	if w >= 2:
		interval = 10.0
	if mark_drift_timer < interval:
		return
	mark_drift_timer = 0.0
	_dispatch_investigators(1 if w == 1 else 2, 6.0, player.position)

func _dispatch_investigators(count: int, dur: float, target: Vector2, buff: float = 0.0) -> void:
	var candidates: Array = []
	for s in get_tree().get_nodes_in_group("students"):
		if s.stun_timer > 0.0:
			continue
		candidates.append(s)
	candidates.sort_custom(func(a, b): return a.position.distance_to(target) < b.position.distance_to(target))
	for i in mini(count, candidates.size()):
		candidates[i].investigate(target, dur, buff)

func _spawn_temp_investigator(target: Vector2, duration: float, buff: float = 0.0) -> void:
	if map == null or map.spawn_points(1, true).is_empty():
		return
	var spawn: Vector2 = map.spawn_points(1, true)[0]
	var student: CharacterBody2D = student_scene.new()
	student.collision_layer = 2
	student.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	student.add_child(shape)
	student.set_role("guard")
	student.position = spawn
	add_child(student)
	student.setup(map, player)
	student.investigate(target, duration, buff)
	student.set_meta("temp_investigator", true)
	get_tree().create_timer(duration + 8.0).timeout.connect(func():
		if is_instance_valid(student):
			student.queue_free()
	)

func _nearest_desk(max_dist: float) -> Node2D:
	var nearest: Node2D = null
	var best := max_dist
	for desk in get_tree().get_nodes_in_group("interactables"):
		var d: float = player.position.distance_to(desk.position)
		if d < best:
			best = d
			nearest = desk
	return nearest

func _nearest_door(max_dist: float) -> Node2D:
	var nearest: Node2D = null
	var best := max_dist
	for door in map.door_nodes:
		var d: float = player.position.distance_to(door.position)
		if d < best:
			best = d
			nearest = door
	return nearest

func _update_prompt() -> void:
	if studying and not study_paused:
		hud.set_prompt("F 暂停学习　·　ESC 起身")
		return
	if studying and study_paused:
		var pd := _nearest_door(DOOR_INTERACT_RANGE)
		if pd != null:
			hud.set_prompt("E 关门" if pd.is_open else "E 开门")
		else:
			hud.set_prompt("F 继续学习　·　ESC 起身")
		return
	var desk := _nearest_desk(40.0)
	var door := _nearest_door(DOOR_INTERACT_RANGE)
	if door != null and (desk == null or player.position.distance_to(door.position) <= player.position.distance_to(desk.position)):
		hud.set_prompt("E 关门" if door.is_open else "E 开门")
	elif desk != null:
		hud.set_prompt("F 学习　·　效率 %.1f×" % desk.efficiency)
	else:
		hud.set_prompt("")

func _on_player_interact() -> void:
	if GameState.run_state == GameState.RunState.QUIZ:
		return
	var door := _nearest_door(DOOR_INTERACT_RANGE)
	if door == null:
		return
	door.toggle_from_player()

func _stop_study() -> void:
	studying = false
	study_paused = false
	held_question = {}
	active_desk = {}
	GameState.break_hot()

func _on_quiz_stood_up() -> void:
	_stand_up()

func _stand_up() -> void:
	_stop_study()
	hud.toast("起身离开座位")

func _toggle_study() -> void:
	if GameState.run_state == GameState.RunState.QUIZ:
		if not quiz.is_open:
			return
		held_question = quiz.current_question
		study_paused = true
		quiz.close()
		hud.toast("已暂停学习（F 继续 · ESC 起身）")
		return
	if GameState.run_state != GameState.RunState.EXPLORING:
		return
	if not studying and map != null and not map.study_allowed_at(player.position):
		hud.toast("安全屋禁止答题——这里只能喘口气（回理智、存档），出去再学")
		return
	if studying:
		study_paused = false
		var q: Dictionary = held_question
		held_question = {}
		if q.is_empty():
			q = _next_question()
		if q.is_empty():
			_stop_study()
			hud.toast("题库为空！请检查题库配置！")
			return
		quiz.open(q)
		return
	var desk := _nearest_desk(40.0)
	# 效率由「位置」决定：空地 1.0，靠近课桌/工位/实验台等线性提高（负向点会更低）
	study_efficiency = 1.0
	active_desk = {}
	if map != null:
		study_efficiency = map.study_efficiency_at(player.position)
	if desk != null:
		active_desk = {"room": int(desk.room_index)}
	_update_answer_efficiency()
	auto_study_timer = 0.0
	study_hunt_timer = 0.0
	emptiness_timer = 0.0
	rustle_timer = 0.0
	var question := _next_question()
	if question.is_empty():
		active_desk = {}
		hud.toast("题库为空！请检查题库配置！")
		return
	studying = true
	study_paused = false
	_update_answer_efficiency()
	quiz.open(question)

func _modal_open() -> bool:
	_prune_modal_stack()
	if not modal_stack.is_empty():
		return true
	for n in get_tree().get_nodes_in_group("ui_modal"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			return true
	return false

func _prune_modal_stack() -> void:
	var kept: Array[CanvasLayer] = []
	for m in modal_stack:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			kept.append(m)
	modal_stack = kept

## 所有弹窗统一走这里：层号按栈深递增（40/41/42/43），
## 保证"后开的永远盖住先开的，且始终低于转场黑幕(44)。
func _push_modal(layer: CanvasLayer) -> CanvasLayer:
	_prune_modal_stack()
	layer.layer = mini(L_MODAL + modal_stack.size(), L_MODAL_MAX)
	layer.add_to_group("ui_modal")
	add_child(layer)
	modal_stack.append(layer)
	return layer

func _pop_modal(layer) -> void:
	if layer == null:
		return
	modal_stack.erase(layer)
	if is_instance_valid(layer) and not layer.is_queued_for_deletion():
		layer.queue_free()

## 关掉指定弹窗之上的所有弹窗（栈顶回落）
func _close_modals_above(layer: CanvasLayer) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var idx := modal_stack.find(layer)
	if idx < 0:
		return
	for i in range(modal_stack.size() - 1, idx, -1):
		var m = modal_stack[i]
		modal_stack.remove_at(i)
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			m.queue_free()

func _close_all_modals() -> void:
	var list := modal_stack.duplicate()
	modal_stack.clear()
	for m in list:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			m.queue_free()

func _on_answered(correct: bool) -> void:
	var room_i: int = map.room_index_at(player.position)
	if room_i >= 0:
		_add_room_heat(room_i)
	var anchor: Vector2 = (player.global_position + Vector2(0.0, -30.0)) if player != null else Vector2.ZERO
	if correct:
		# 反馈层：色闪 + 飘字（连对倍率由 GameState.hot_multiplier 结算，这里只负责让人看见）
		Fx.flash(self, Color(0.55, 0.95, 0.66), 0.10, 0.26)
		if GameState.world == 2 and not GameState.tutorial_active:
			GameState.restore_contamination(CONTAM_ANSWER_RIGHT)
		var gain: float = maxf(0.1, GameState.answer_efficiency * GameState.hot_multiplier())
		if hud != null:
			hud.pop_number(anchor, "+%.1f" % gain, "gain")
			hud.pop_number(anchor + Vector2(0.0, -24.0), "理智 +%.0f" % GameState.SANITY_CORRECT_RESTORE, "gain")
			hud.toast("回答正确！理智 +%.0f · 净答对 %.1f / %.0f" % [
				GameState.SANITY_CORRECT_RESTORE, GameState.study, GameState.study_goal])
	else:
		Fx.flash(self, Color(0.96, 0.30, 0.24), 0.16, 0.30)
		Fx.shake(self, 1)
		if quiz != null and not quiz.current_question.is_empty():
			GameState.record_wrong(quiz.current_question)
		var gained_hint := GameState.add_residual_page(1)
		if hud != null:
			hud.pop_number(anchor, "净答对 -1", "loss")
			hud.pop_number(anchor + Vector2(0.0, -24.0), "理智 +%.0f" % GameState.SANITY_WRONG_RESTORE, "gain")
			hud.toast("答错！净答对 -1 · 理智 +%.0f · 制造了动静" % GameState.SANITY_WRONG_RESTORE)
			if gained_hint > 0:
				hud.toast("攒满 5 张残页，换到 1 个提示符！答题时可排除一个错误项")
			elif GameState.residual_pages > 0:
				hud.toast("残页 +1（%d/%d）" % [GameState.residual_pages, GameState.PAGES_PER_HINT])
		map.noise_made.emit(player.position, 45.0)
		if GameState.world == 2 and not GameState.tutorial_active:
			GameState.damage_contamination(CONTAM_ANSWER_WRONG)
	_update_answer_efficiency()
	if GameState.run_state == GameState.RunState.CLEARED:
		_on_level_cleared()
	elif GameState.run_state == GameState.RunState.GAMEOVER:
		_on_game_over()
	elif studying:
		var question := _next_question()
		if not question.is_empty():
			quiz.open(question)
		else:
			studying = false

func _next_question() -> Dictionary:
	if GameState.tutorial_active:
		if tutorial_questions.is_empty():
			tutorial_questions = TUTORIAL_QUESTIONS.duplicate(true)
		return tutorial_questions.pop_front()
	return QuestionBank.pick_tiered(GameState.questions_answered, GameState.hot_level())

func _on_quiz_opened() -> void:
	hud.set_prompt("答题中…（F 暂停 · ESC 起身）")
	if hud.has_method("set_quiz_mode"):
		hud.set_quiz_mode(true)
	_apply_minimap_visibility()
	_tween_zoom(minf(camera_zoom_base * 1.5, 1.6))

func _on_quiz_closed() -> void:
	if hud.has_method("set_quiz_mode"):
		hud.set_quiz_mode(false)
	_apply_minimap_visibility()
	_tween_zoom(camera_zoom_base)

func _on_hot_changed(level: int) -> void:
	if hud != null and level > _last_hot_level:
		var names := ["", "I", "II", "III"]
		var mults := [1.0, 1.1, 1.2, 1.3]
		if level < names.size():
			hud.toast("火热 %s！答题收益 ×%.1f" % [names[level], mults[level]])
			if player != null:
				hud.pop_number(player.global_position + Vector2(0.0, -58.0), "连对 ×%.1f" % mults[level], "crit")
			Fx.flash(self, Color(1.0, 0.84, 0.35), 0.12, 0.28)
			Fx.shake(self, 1)
	_last_hot_level = level

func _tween_zoom(to: float) -> void:
	if camera == null:
		return
	if zoom_tween != null and zoom_tween.is_valid():
		zoom_tween.kill()
	zoom_tween = create_tween()
	zoom_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	zoom_tween.tween_property(camera, "zoom", Vector2(to, to), 0.35)

func _on_noise_made(pos: Vector2, strength: float) -> void:
	for s in get_tree().get_nodes_in_group("students"):
		s.hear_noise(pos, strength)

func _on_room_entered(index: int) -> void:
	if map == null or index < 0 or index >= map.room_names.size():
		return
	if not visited_rooms.has(index):
		visited_rooms[index] = true
		GameState.explored_rooms += 1
		GameState.intel_found += 1
		if not GameState.exam_hint and GameState.explored_rooms >= int(ceil(float(map.rooms.size()) * 0.6)):
			GameState.exam_hint = true
			hud.toast("探索度已达 60%：解锁「考试范围」，答题会排除一个错误选项")
	# 普通房间进入不弹重复通知；楼层/区域信息已在 HUD 和小地图显示。
	if map.is_safe_room_index(index):
		_enter_safe_room(index)

## 音频空间（规格第 6 节）：安全屋 = 干、走廊 = 长混响、房间 = 短混响。
## 只在「换了空间」时调一次，AudioManager 内部再做 0.4s 参数插值。
## 区域切换（规格 4.3）：zone_index_at() 变化时给一声远处门响（第一层没有区，不触发）。
var _audio_space := ""
var _audio_zone := -2

func _update_audio_space(in_safe: bool) -> void:
	if player == null or map == null or not is_instance_valid(player):
		return
	var space := "room"
	if in_safe:
		space = "safe"
	elif map.room_index_at(player.position) < 0:
		space = "corridor"
	if space != _audio_space:
		_audio_space = space
		AudioManager.set_reverb_preset(space)
	var zone: int = map.zone_index_at(player.position)
	if zone == _audio_zone:
		return
	var prev := _audio_zone
	_audio_zone = zone
	if prev >= 0 and zone >= 0 and GameState.world >= 2:
		AudioManager.play_zone_shift()

## 安全屋：第二层每层 2 间，停留时持续回理智 / 降污染（_process 里按秒结算）；
## 不能答题，怪物后续由 P7 的 AI 规则排除进入。
func _enter_safe_room(_index: int) -> void:
	hud.toast("安全屋：停留时理智 +6/秒、污染 -6/秒。这里不能答题，休息一下就走吧")
	if GameState.world >= 2:
		AudioManager.play_safe_door()
	SaveManager.save_run()

func _on_door_slam() -> void:
	hud.toast("门板砸中了！")

func _fx_flash(col: Color, peak: float, dur: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = L_FX
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(col.r, col.g, col.b, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var t := create_tween()
	t.tween_property(rect, "color:a", peak, 0.08)
	t.tween_property(rect, "color:a", 0.0, dur)
	t.tween_callback(layer.queue_free)

## 被抓时的飘字：警告与理智分开两行，避免一次刷太多层
func _pop_caught_numbers() -> void:
	if hud == null or player == null:
		return
	hud.pop_number(player.global_position + Vector2(0.0, -34.0), "警告 -1", "warn")
	hud.pop_number(player.global_position + Vector2(0.0, -62.0), "理智 -6", "loss")

func _punish_effect(by: Node2D, tyrant_impact := false) -> void:
	if breath != null and not tyrant_impact:
		breath.notify_hurt()
	if not tyrant_impact:
		AudioManager.play_caught("", by)
	if player != null:
		Fx.shake(self, 2)
		Fx.sprite_flash(player.sprite)
	Fx.hitstop(3)
	var layer := CanvasLayer.new()
	layer.layer = L_FX
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	UiTheme.apply(root)
	var shade := ColorRect.new()
	shade.color = Color(0.16, 0.018, 0.025, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -220
	card.offset_top = -74
	card.offset_right = 220
	card.offset_bottom = 74
	card.add_theme_stylebox_override(
		"panel",
		UiTheme.panel_style(Color(0.70, 0.20, 0.23), Color(0.035, 0.025, 0.035, 0.94), 2))
	card.pivot_offset = Vector2(220, 74)
	card.scale = Vector2(0.96, 0.96)
	card.modulate.a = 0.0
	root.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	card.add_child(content)
	var overline := Label.new()
	overline.text = "警 戒 记 录  /  INCIDENT"
	overline.add_theme_font_size_override("font_size", 11)
	overline.add_theme_color_override("font_color", Color(0.72, 0.48, 0.48))
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(overline)
	var headline := Label.new()
	headline.text = "被撞飞" if tyrant_impact else "被发现"
	headline.add_theme_font_size_override("font_size", 36)
	headline.add_theme_color_override("font_color", Color(0.92, 0.34, 0.34))
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(headline)
	var from_pyramid := by != null and is_instance_valid(by) and by.is_in_group("pyramid_heads")
	var source := (
		"三角头重击    ·    眩晕 1.2 秒" if from_pyramid else "暴君近身冲撞    ·    眩晕 1.5 秒"
	) if tyrant_impact else (
		"三角头锁定了你" if from_pyramid else (
			"暴君锁定了你" if by != null and is_instance_valid(by) and by.is_in_group("tyrants") else "巡查者发现了你"))
	var detail := Label.new()
	detail.text = source if tyrant_impact else "%s    ·    警告 +1    ·    理智 -6" % source
	detail.add_theme_font_size_override("font_size", 14)
	detail.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(detail)

	# 总演出约 0.78 秒：一次柔和压暗 + 信息卡收束，不用全屏红闪/尖刺遮挡。
	var tw := create_tween()
	tw.tween_property(shade, "color:a", 0.25, 0.08)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.28)
	tw.tween_property(root, "modulate:a", 0.0, 0.26)
	tw.tween_callback(layer.queue_free)

func _on_player_caught(by: Node2D) -> void:
	if player != null and player.is_dodging():
		return
	var was_quiz: bool = GameState.run_state == GameState.RunState.QUIZ
	if not was_quiz and GameState.run_state != GameState.RunState.EXPLORING:
		return
	if was_quiz:
		if quiz.is_open:
			quiz.close()
		_stop_study()
		GameState.caught_count += 1
		_punish_effect(by)
		GameState.add_warning(1)
		GameState.damage_emptiness(6.0)
		GameState.damage_contamination(CONTAM_CAUGHT)
		_pop_caught_numbers()
		player.stun(0.8)
		player.velocity = Vector2.ZERO
		if by != null and is_instance_valid(by):
			by.stun(2.5)
		if GameState.run_state == GameState.RunState.GAMEOVER:
			_on_game_over()
		elif GameState.warnings == 1:
			hud.toast("被抓！警告 %d/%d，答题中断——已被标记，巡查员会向你靠拢，快逃！" % [GameState.warnings, GameState.max_warnings])
		else:
			hud.toast("又被抓！警告 %d/%d，标记加深——他们更频繁逼近，快逃！" % [GameState.warnings, GameState.max_warnings])
		return
	GameState.caught_count += 1
	_punish_effect(by)
	GameState.add_warning(1)
	GameState.damage_emptiness(6.0)
	GameState.damage_contamination(CONTAM_CAUGHT)
	_pop_caught_numbers()
	player.stun(1.2)
	player.position = map.exit_pos
	player.velocity = Vector2.ZERO
	camera.reset_smoothing()
	camera.global_position = player.global_position
	if by != null and is_instance_valid(by):
		by.stun(2.5)
	for s in get_tree().get_nodes_in_group("students"):
		s.alert_level = 0.0
		s.state = "patrol"
	if GameState.run_state == GameState.RunState.GAMEOVER:
		_on_game_over()
	else:
		hud.toast("被卷狗抓住！警告 %d/%d，空虚值 -6" % [GameState.warnings, GameState.max_warnings])

func _maybe_spawn_tyrant() -> void:
	if GameState.world == 2:
		if GameState.level >= 8:
			_maybe_spawn_pyramid_head()
		return
	if GameState.level < 4 or tyrant_spawned or clear_started:
		return
	if GameState.study < GameState.study_goal * 0.5:
		return
	if not GameState.tyrant_intro_seen:
		if map.room_index_at(player.position) < 0:
			return
		_start_tyrant_intro()
		return
	_spawn_tyrant(1.5)
	if GameState.level == 5:
		_spawn_pyramid_head(2.4)

func _spawn_pyramid_head(idle: float = 2.0) -> Node2D:
	if pyramid_head_spawned:
		return pyramid_head
	pyramid_head_spawned = true
	var pos := _far_spawn_point(280.0)
	if map.boss_room_index >= 0 and map.boss_room_index < map.rooms.size():
		var boss_pos: Vector2 = map._walkable_center(map.rooms[map.boss_room_index], map.boss_room_index)
		if boss_pos.distance_to(player.position) >= 180.0:
			pos = boss_pos
	pyramid_head = pyramid_head_script.new()
	pyramid_head.position = pos
	add_child(pyramid_head)
	pyramid_head.setup(map, player, idle)
	AudioManager.play_lock_on()
	pyramid_head.hit_player.connect(_on_pyramid_head_hit)
	pyramid_head.defeated.connect(func(world_pos: Vector2) -> void:
		on_pyramid_head_defeated(world_pos)
	)
	GameState.tyrant_active = true
	if GameState.world == 1 and GameState.level == 5 and tyrant != null and is_instance_valid(tyrant):
		_crush_tyrant_with_pyramid_head(tyrant)
	if is_instance_valid(fog) and fog.has_method("set_tyrant_active"):
		fog.set_tyrant_active(true, GameState.level)
	return pyramid_head

func _maybe_spawn_pyramid_head() -> void:
	if pyramid_head_spawned or clear_started or GameState.study < GameState.study_goal * 0.52:
		return
	_spawn_pyramid_head(2.0)

func _crush_tyrant_with_pyramid_head(old_tyrant: Node2D) -> void:
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(old_tyrant):
		_drop_mutation_stabilizer(old_tyrant.global_position)
		old_tyrant.queue_free()
	tyrant = null
	GameState.tyrant_active = is_instance_valid(pyramid_head)
	hud.toast("三角头从黑暗中现身，击杀暴君并留下了突变稳定器！")
	Fx.shake(self, 3)

func _drop_mutation_stabilizer(world_pos: Vector2) -> void:
	if GameState.practice_mode or bool(GameState.story_flags.get("mutation_stabilizer_dropped_run", false)):
		return
	GameState.story_flags["mutation_stabilizer_dropped_run"] = true
	var def: Dictionary = GameState.get_item_def("mutation_stabilizer")
	var pickup = item_spawn_script.new()
	pickup.setup("mutation_stabilizer", def.get("color", Color.WHITE))
	pickup.position = world_pos
	pickup.picked.connect(_on_item_picked)
	pickup.full.connect(_on_item_full)
	add_child(pickup)

func _on_pyramid_head_hit() -> void:
	if breath != null:
		breath.notify_hurt()
	AudioManager.play_caught("dragged")
	if quiz.is_open:
		quiz.close()
	_stop_study()
	hud.toast("三角头逼近！眩晕 1.2 秒，快拉开距离！")
	_punish_effect(pyramid_head, true)

func _spawn_tyrant(idle: float, forced_pos := Vector2.INF) -> Node2D:
	if tyrant_spawned and tyrant != null and is_instance_valid(tyrant):
		return tyrant
	var pos: Vector2 = forced_pos
	if pos == Vector2.INF and map.boss_room_index >= 0 and map.boss_room_index < map.rooms.size():
		# E4：有 Boss 房时优先在 Boss 房登场（离玩家太近则退回远点）
		var bc: Vector2 = map._walkable_center(map.rooms[map.boss_room_index], map.boss_room_index)
		if bc.distance_to(player.position) >= 140.0:
			pos = bc
	if pos == Vector2.INF:
		pos = _far_spawn_point(340.0)
	tyrant = tyrant_script.new()
	tyrant.collision_layer = 4
	tyrant.collision_mask = 1
	tyrant.position = pos
	add_child(tyrant)
	tyrant.setup(map, player, GameState.level)
	tyrant.idle_timer = idle
	tyrant.hit_player.connect(_on_tyrant_hit)
	tyrant_spawned = true
	GameState.tyrant_active = true
	if GameState.tyrant_intro_seen:
		tyrant.roar()
		Fx.shake(self, 1)
	if fog.has_method("set_tyrant_active"):
		fog.set_tyrant_active(true, GameState.level)
	_spawn_anti_tyrant_drops()
	return tyrant

func _far_spawn_point(min_dist: float) -> Vector2:
	var points: Array[Vector2] = map.spawn_points(28, true)
	if points.is_empty():
		return map.exit_pos
	points.shuffle()
	var best: Vector2 = points[0]
	var best_d := -1.0
	for p in points:
		var d: float = p.distance_to(player.position)
		if d >= min_dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best

func _on_tyrant_hit() -> void:
	GameState.tyrant_hits += 1
	if breath != null:
		breath.notify_hurt()
	AudioManager.play_caught("dragged")
	if quiz.is_open:
		quiz.close()
	_stop_study()
	hud.toast("暴君抓住了你！眩晕 1.5 秒，赶紧拉开距离！")
	_punish_effect(tyrant, true)

func _shake_camera(amount: float, duration: float) -> void:
	if camera == null:
		return
	# 取更大者、不叠加：弱抖动不打断正在进行的强抖动
	if _shake_left > 0.0 and amount <= _shake_amp:
		return
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
	_shake_amp = amount
	_shake_left = duration
	_shake_tw = create_tween()
	_shake_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# 0.04s 量化：像素游戏里浮点 offset 会抖出半像素白缝
	var steps := maxi(1, int(round(duration / 0.04)))
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		var off := Vector2(randf_range(-amount, amount), randf_range(-amount, amount)) * k
		_shake_tw.tween_property(camera, "offset", off.round(), 0.04)
	_shake_tw.tween_property(camera, "offset", Vector2.ZERO, 0.04)
	_shake_tw.tween_callback(func() -> void: _shake_left = 0.0)

func _wait(sec: float) -> void:
	if cutscene_active and (Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		await get_tree().process_frame
		return
	await get_tree().create_timer(sec, true).timeout

func _start_tyrant_intro() -> void:
	if cutscene_active or GameState.tyrant_intro_seen:
		return
	cutscene_active = true
	tyrant_spawned = true
	GameState.cutscene_active = true
	player.can_move = false
	player.velocity = Vector2.ZERO
	get_tree().paused = true

	var room_i: int = map.room_index_at(player.position)
	var room_center: Vector2 = map._walkable_center(map.rooms[room_i], room_i)
	var door_pos: Vector2 = room_center
	if room_i >= 0 and room_i < map.doors.size():
		var dp: Vector2 = map.doors[room_i]["pos"]
		var axis: String = String(map.doors[room_i].get("axis", "h"))
		door_pos = dp
		if axis == "h":
			door_pos.y += 30.0 * signf(map.corridor_rect.get_center().y - dp.y)
		else:
			door_pos.x += 30.0 * signf(map.corridor_rect.get_center().x - dp.x)

	var layer := CanvasLayer.new()
	layer.layer = L_TYRANT_CUT
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var alarm: AudioStream = load("res://assets/sfx/alarm/alarm.mp3")
	if alarm == null:
		alarm = load("res://assets/sfx/alarm/alarm_a.wav")
	if alarm != null:
		var alarm_player := AudioStreamPlayer.new()
		alarm_player.stream = alarm
		alarm_player.bus = AudioManager.BUS_SFX
		alarm_player.volume_db = -4.0
		layer.add_child(alarm_player)
		alarm_player.play()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	UiTheme.apply(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	# 漫画分镜版式：一页一页全屏播放（页内已有分格线/对白泡泡/拟声词），底部一条字幕
	var cap_h := 38.0
	var page_h := vs.y * 0.80
	var page_w := page_h * (4.0 / 3.0)
	var max_w := vs.x * 0.92
	if page_w > max_w:
		page_w = max_w
		page_h = page_w * 0.75
	var page_x := (vs.x - page_w) * 0.5
	var page_y := (vs.y - page_h - cap_h - 16.0) * 0.5
	var texts: Array[String] = [
		"走廊尽头\n有什么在靠近",
		"整栋楼\n都在看你，",
		"它闻到了\n你的气息",
		"别回头，",
	]
	var panels: Array[Control] = []
	var panel_paths: Array[String] = [
		"res://art/cutscene/tyrant_p1.png",
		"res://art/cutscene/tyrant_p2.png",
		"res://art/cutscene/tyrant_p3.png",
		"res://art/cutscene/tyrant_p4.png",
	]
	for i in 4:
		var wrap := Control.new()
		wrap.position = Vector2(page_x, page_y)
		wrap.size = Vector2(page_w, page_h + cap_h + 10.0)
		wrap.modulate.a = 0.0
		root.add_child(wrap)
		var tex: Texture2D = load(panel_paths[i]) if ResourceLoader.exists(panel_paths[i]) else null
		if tex != null:
			var art := TextureRect.new()
			art.texture = tex
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			art.position = Vector2.ZERO
			art.size = Vector2(page_w, page_h)
			wrap.add_child(art)
		else:
			var paper := ColorRect.new()
			paper.color = Color(0.90, 0.88, 0.82)
			paper.size = Vector2(page_w, page_h)
			wrap.add_child(paper)
		var frame := Panel.new()
		frame.position = Vector2.ZERO
		frame.size = Vector2(page_w, page_h)
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0, 0, 0, 0)
		fsb.border_color = Color(0.72, 0.06, 0.06)
		fsb.set_border_width_all(2)
		fsb.set_corner_radius_all(0)
		frame.add_theme_stylebox_override("panel", fsb)
		wrap.add_child(frame)
		var caption_bg := ColorRect.new()
		caption_bg.color = Color(0.04, 0.04, 0.05)
		caption_bg.position = Vector2(0.0, page_h + 4.0)
		caption_bg.size = Vector2(page_w, cap_h)
		wrap.add_child(caption_bg)
		var label := Label.new()
		label.text = texts[i].replace("\n", " ")
		label.position = Vector2(8.0, page_h + 4.0)
		label.size = Vector2(page_w - 16.0, cap_h)
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wrap.add_child(label)
		var idx := Label.new()
		idx.text = "%d / 4" % (i + 1)
		idx.position = Vector2(page_w - 64.0, -26.0)
		idx.size = Vector2(64.0, 22.0)
		idx.add_theme_font_size_override("font_size", 15)
		idx.add_theme_color_override("font_color", Color(0.55, 0.12, 0.12))
		idx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wrap.add_child(idx)
		panels.append(wrap)

	for i in panels.size():
		var pg: Control = panels[i]
		pg.position = Vector2(page_x + 70.0, page_y)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(pg, "modulate:a", 1.0, 0.26)
		tw.parallel().tween_property(pg, "position:x", page_x, 0.32)
		await _wait(2.0)
		var out := create_tween()
		out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		out.tween_property(pg, "modulate:a", 0.0, 0.2)
		await _wait(0.22)

	await _wait(0.25)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(flash)
	var ftw := create_tween()
	ftw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ftw.tween_property(flash, "color:a", 0.0, 0.5)
	Fx.shake(self, 3)
	_spawn_tyrant(8.0, room_center)
	for i in 12:
		var debris := ColorRect.new()
		debris.color = Color(0.12, 0.10, 0.09, 0.9)
		debris.size = Vector2(randf_range(6, 24), randf_range(4, 14))
		debris.position = Vector2(vs.x * 0.5 + randf_range(-120, 120), vs.y * 0.5 + randf_range(-90, 90))
		root.add_child(debris)
	await _wait(0.5)

	player.position = door_pos
	player.velocity = Vector2.ZERO
	camera.global_position = player.position
	camera.reset_smoothing()
	await _wait(0.6)

	var blood := Label.new()
	blood.text = "快跑！"
	blood.add_theme_font_size_override("font_size", 78)
	blood.add_theme_color_override("font_color", Color(0.82, 0.03, 0.03))
	blood.add_theme_color_override("font_outline_color", Color(0.15, 0.0, 0.0))
	blood.add_theme_constant_override("outline_size", 8)
	blood.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blood.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	blood.modulate.a = 0.0
	root.add_child(blood)
	var btw := create_tween()
	btw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	btw.tween_property(blood, "modulate:a", 1.0, 0.35)
	await _wait(1.5)
	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(root, "modulate:a", 0.0, 0.5)
	await _wait(0.55)

	layer.queue_free()
	get_tree().paused = false
	GameState.cutscene_active = false
	cutscene_active = false
	GameState.tyrant_intro_seen = true
	player.can_move = true
	SaveManager.save_run()
	hud.toast("暴君登场！它甩开了你，正在环视——快跑！")
	AudioManager.kick()
	if GameState.world == 1 and GameState.level == 5:
		_spawn_pyramid_head(2.4)

func _on_level_cleared() -> void:
	if clear_started or end_panel_shown:
		return
	# 10F's clear is the encounter resolution: the player escapes the trap and
	# defeats Pyramid Head; its active weapon is the guaranteed story drop.
	if GameState.world == 2 and GameState.level == 10 and is_instance_valid(pyramid_head):
		pyramid_head.defeat()
	clear_started = true
	end_panel_shown = true
	GameState.run_state = GameState.RunState.CLEARED
	_stop_study()
	last_run_practice = GameState.practice_mode
	player.can_move = false
	player.velocity = Vector2.ZERO
	if quiz.is_open:
		quiz.close()
	hud.set_prompt("")
	hud.toast("第 %d 层目标达成！%s" % [GameState.level, "（章节练习）" if last_run_practice else ""])
	if GameState.is_last_level_of_world() and not GameState.practice_mode:
		# 只有「本世界的最后一层」才算通关：第一层 5F / 第二层 10F。
		# 第二层结尾只是走出地牢，第三层（11~15F）以后再接。
		if GameState.world >= 3:
			GameState.game_cleared = true
	var star_run: int = GameState.evaluate_stars(GameState.level, GameState.level_time, GameState.caught_count)
	last_run_stars = star_run
	last_star_gain = GameState.award_stars(GameState.level, star_run)
	var best_rep: Dictionary = GameState.star_report(GameState.level, GameState.level_time, GameState.caught_count)
	GameState.record_level_best(GameState.level, float(best_rep["score"]), GameState.level_time, float(best_rep["accuracy"]))
	GameState.mark_level_cleared(GameState.level)
	SaveManager.save_run()
	await _fade_chasers()
	_show_clear_panel()

func _fade_chasers() -> void:
	for s in get_tree().get_nodes_in_group("students"):
		if is_instance_valid(s):
			var tw := create_tween()
			tw.tween_property(s, "modulate:a", 0.0, 1.0)
	for t in get_tree().get_nodes_in_group("tyrants"):
		if is_instance_valid(t) and t.has_method("fade_out"):
			t.fade_out()
	await get_tree().create_timer(1.1).timeout

func _format_time(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	return "%02d:%02d" % [total / 60, total % 60]

## 结算页星星：逐颗点亮，带一次短弹跳。
func _light_star(sl: Label) -> void:
	if not is_instance_valid(sl):
		return
	sl.text = "★"
	sl.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	sl.pivot_offset = sl.size * 0.5
	sl.scale = Vector2(1.3, 1.3)
	var tw := create_tween()
	tw.tween_property(sl, "scale", Vector2.ONE, 0.12)

func _show_clear_panel() -> void:
	if clear_layer != null and is_instance_valid(clear_layer):
		_pop_modal(clear_layer)
	clear_layer = CanvasLayer.new()
	_push_modal(clear_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	clear_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	clear_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 360)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = ("章节练习 · %dF" % GameState.level) if last_run_practice else ("%dF 通关" % GameState.level)
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var total := int(GameState.questions_answered)
	var acc := 0.0
	if total > 0:
		acc = 100.0 * float(GameState.quiz_correct) / float(total)
	var rep: Dictionary = GameState.star_report(GameState.level, GameState.level_time, GameState.caught_count)
	var stats := Label.new()
	stats.text = "用时 %s　答题 %d 题　正确率 %.0f%%　答题耗时 %s\n被发现 %d 次　暴君击晕 %d 次\n道具 %d 件　情报 %d 处　探索 %d 间房" % [
		_format_time(GameState.level_time), total, acc, _format_time(float(rep["quiz_time"])),
		int(GameState.caught_count), int(GameState.tyrant_hits),
		int(GameState.items_collected), int(GameState.intel_found), int(GameState.explored_rooms),
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(stats)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 4)
	vbox.add_child(star_row)
	var star_labels: Array[Label] = []
	for i in 3:
		var sl := Label.new()
		sl.text = "☆"
		sl.add_theme_font_size_override("font_size", 30)
		sl.add_theme_color_override("font_color", Color(0.42, 0.38, 0.30))
		star_row.add_child(sl)
		star_labels.append(sl)
	var gain_txt := ""
	if last_star_gain > 0:
		gain_txt = "（+%d）" % last_star_gain
	var best_lbl := Label.new()
	best_lbl.text = "　历史最高 %d★　★总数 %d%s" % [
		GameState.star_best(GameState.level), GameState.stars, gain_txt]
	best_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	best_lbl.add_theme_font_size_override("font_size", 16)
	best_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_row.add_child(best_lbl)
	# 星星逐颗点亮：短、不可跳过，但也不阻塞下面的按钮
	var reveal := create_tween()
	for i in mini(last_run_stars, star_labels.size()):
		var sl2: Label = star_labels[i]
		reveal.tween_interval(0.18)
		reveal.tween_callback(_light_star.bind(sl2))
	var acc_v: float = float(rep["accuracy"])
	var qt: float = float(rep["quiz_time"])
	var caught_ok: bool = GameState.caught_count == 0
	var acc_ok: bool = acc_v >= GameState.STAR_ACC_3
	var quiz_ok: bool = qt <= GameState.STAR_QUIZ_TIME_3
	var unmet: Array[String] = []
	if int(rep["gate"]) < 3:
		if not caught_ok:
			unmet.append("被抓 %d 次（需 0 次）" % int(GameState.caught_count))
		if not acc_ok:
			unmet.append("正确率 %.0f%%（需 ≥%.0f%%）" % [acc_v, GameState.STAR_ACC_3])
		if not quiz_ok:
			unmet.append("答题耗时 %s（需 ≤%s）" % [_format_time(qt), _format_time(GameState.STAR_QUIZ_TIME_3)])
	elif int(rep["weighted"]) < 3:
		unmet.append("整体用时偏长（三星还看综合表现）")
	var detail := Label.new()
	if last_run_stars >= 3:
		detail.text = "三星条件全部达成"
		detail.modulate = Color(0.55, 0.92, 0.66)
	elif unmet.is_empty():
		detail.text = "本局表现已达当前星级"
		detail.modulate = Color(0.78, 0.8, 0.86)
	else:
		detail.text = "距三星：" + " · ".join(unmet)
		detail.modulate = Color(0.95, 0.72, 0.52)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 14)
	vbox.add_child(detail)
	if GameState.is_last_level_of_world() and not last_run_practice:
		var end_tex: Texture2D = load("res://art/cutscene/ending_placeholder.png") if ResourceLoader.exists("res://art/cutscene/ending_placeholder.png") else null
		if end_tex != null:
			var art := TextureRect.new()
			art.texture = end_tex
			art.custom_minimum_size = Vector2(0, 160)
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			vbox.add_child(art)
		var end := Label.new()
		if GameState.world >= 3:
			end.text = "全部通关 / 毕业\n（结局与制作名单占位）"
		elif GameState.world == 2:
			end.text = "第二层通关 / 走出地牢\n（第三层地狱尚未开放）"
		else:
			end.text = "第一层通关 / 放学\n第二层 · 地牢 已解锁"
		end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end.modulate = Color(1.0, 0.85, 0.6)
		vbox.add_child(end)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	if last_run_practice:
		var again := Button.new()
		again.text = "再练一次"
		again.custom_minimum_size = Vector2(140, 40)
		again.pressed.connect(_retry_practice)
		row.add_child(again)
		var practice_map := Button.new()
		practice_map.text = "返回章节地图"
		practice_map.custom_minimum_size = Vector2(150, 40)
		practice_map.pressed.connect(func(): _return_to_chapter_map(clear_layer, GameState.world))
		row.add_child(practice_map)
	elif not GameState.is_last_level_of_world():
		var next := Button.new()
		next.text = "继续下一层（上楼）"
		next.custom_minimum_size = Vector2(170, 40)
		next.pressed.connect(_begin_ascend)
		row.add_child(next)
	else:
		var chapter := Button.new()
		chapter.text = "返回章节地图"
		chapter.custom_minimum_size = Vector2(150, 40)
		chapter.pressed.connect(func(): _return_to_chapter_map(clear_layer, GameState.world))
		row.add_child(chapter)
	var shop_btn := Button.new()
	shop_btn.text = "升级商店"
	shop_btn.custom_minimum_size = Vector2(120, 40)
	shop_btn.pressed.connect(func(): _show_shop())
	row.add_child(shop_btn)
	var menu := Button.new()
	menu.text = "返回主菜单"
	menu.custom_minimum_size = Vector2(130, 40)
	menu.pressed.connect(_leave_clear_to_menu)
	row.add_child(menu)

func _retry_practice() -> void:
	var lv := GameState.level
	if clear_layer != null and is_instance_valid(clear_layer):
		_pop_modal(clear_layer)
		clear_layer = null
	GameState.warnings = 0
	GameState.study = 0.0
	GameState.emptiness = 60.0
	GameState.seed_value = randi()
	GameState.run_state = GameState.RunState.EXPLORING
	_start_level(lv, true)
	hud.toast("再练一次：第 %d 层（只刷新星级与最佳成绩）" % lv)

func _begin_ascend() -> void:
	if transitioning:
		return
	transitioning = true
	if clear_layer != null and is_instance_valid(clear_layer):
		_pop_modal(clear_layer)
		clear_layer = null
	player.can_move = false
	player.velocity = Vector2.ZERO
	hud.toast("正在前往楼梯…")
	var path: Array = map.find_path(player.position, stair_pos)
	if path.is_empty():
		path = [stair_pos]
	for point in path:
		await _ascend_step_to(point)
	await get_tree().create_timer(0.25).timeout
	await _fade_to_black(0.65)
	GameState.begin_next_level()
	_setup_level(true)
	await get_tree().create_timer(0.35).timeout
	await _fade_from_black(0.6)
	transitioning = false
	player.can_move = true
	SaveManager.save_run()

func _ascend_step_to(target: Vector2) -> void:
	var detour := 0.0
	var budget := int(target.distance_to(player.position) / 7.0) * 3 + 240
	while player.position.distance_to(target) > 4.0:
		budget -= 1
		if budget <= 0:
			player.position = target
			break
		var dir := (target - player.position).normalized()
		if not _obstacle_ahead(player.position + dir * 16.0):
			detour = 0.0
			player.position = player.position.move_toward(target, 7.0)
		else:
			if detour == 0.0:
				detour = -1.0 if _obstacle_ahead(player.position + dir.orthogonal() * 16.0) else 1.0
			var side := dir.orthogonal() * detour
			if _obstacle_ahead(player.position + side * 16.0):
				detour = -detour
				side = dir.orthogonal() * detour
			if _obstacle_ahead(player.position + side * 16.0):
				player.position = player.position.move_toward(target, 7.0)
			else:
				player.position = player.position + side * 7.0
		for door in map.door_nodes:
			if is_instance_valid(door) and player.position.distance_to(door.position) < 30.0:
				door.set_open(true, true)
		await get_tree().create_timer(0.016).timeout

func _obstacle_ahead(p: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Node2D):
			continue
		for c in n.get_children():
			if c is StaticBody2D:
				for s in c.get_children():
					if s is CollisionShape2D and s.shape is RectangleShape2D:
						var gr: Rect2 = s.get_global_transform() * s.shape.get_rect()
						if gr.has_point(p):
							return true
	for r2 in map.box_rects:
		if r2.has_point(p):
			return true
	return map.door_blocks_point(p)

func _clear_advances_mainline() -> bool:
	return not last_run_practice and not GameState.is_last_level_of_world()

func _leave_clear_to_menu() -> void:
	if transitioning:
		return
	if _clear_advances_mainline():
		GameState.set_level(GameState.level + 1)
		GameState.warnings = 0
		GameState.emptiness = maxf(40.0, GameState.emptiness)
	elif GameState.world >= 3 and not last_run_practice:
		GameState.game_cleared = true
	SaveManager.save_run()
	if clear_layer != null and is_instance_valid(clear_layer):
		_pop_modal(clear_layer)
		clear_layer = null
	GameState.run_state = GameState.RunState.MENU
	_show_menu()

## 结算页的“返回章节地图”：先回主菜单，再把指定世界的章节地图叠在上面，
## 这样章节地图的“返回”仍然弹回主菜单。
func _return_to_chapter_map(from_layer = null, p_world: int = 0) -> void:
	if from_layer != null and is_instance_valid(from_layer):
		_pop_modal(from_layer)
		if from_layer == clear_layer:
			clear_layer = null
	GameState.run_state = GameState.RunState.MENU
	SaveManager.save_run()
	_show_menu()
	var w := p_world if p_world > 0 else GameState.world
	_show_level_select(w)

func _fade_to_black(duration: float) -> void:
	if screen_fade == null:
		return
	screen_fade.visible = true
	screen_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var start_a: float = screen_fade.color.a
	var tw := create_tween()
	tw.tween_property(screen_fade, "color:a", 1.0, duration).from(start_a)
	await tw.finished

func _fade_from_black(duration: float) -> void:
	if screen_fade == null:
		return
	var tw := create_tween()
	tw.tween_property(screen_fade, "color:a", 0.0, duration)
	await tw.finished
	screen_fade.visible = false
	screen_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE

## 死亡定格：把当前画面抓成贴图铺在 FX 层（结算面板在 L_MODAL，会盖在它上面），
## 压暗 + 缓慢淡出，制造"世界被按下暂停键"的感觉。
func _freeze_frame() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.layer = L_FX
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(img)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.modulate = Color(0.52, 0.48, 0.50, 1.0)  # 压暗 + 轻微褪色
	layer.add_child(rect)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.3)
	tw.tween_property(rect, "modulate:a", 0.0, 0.55)
	tw.tween_callback(layer.queue_free)

func _on_game_over() -> void:
	if end_panel_shown:
		return
	end_panel_shown = true
	_stop_study()
	_freeze_frame()
	var reason := "空虚值归零" if GameState.emptiness <= 0.0 else "警告 %d/%d" % GameState.max_warnings
	hud.toast("失败：%s" % reason)
	_show_end_panel("失败", "%s。重开本关，保留能力，失去部分消耗品。" % reason)

func _show_end_panel(title: String, desc: String) -> void:
	var layer := CanvasLayer.new()
	_push_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 220)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 32)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(t)
	var d := Label.new()
	d.text = desc
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(d)

	# C10：失败界面补正确率 + 错题列表；C13：随机小贴士
	if title == "失败":
		var downed := TextureRect.new()
		downed.texture = PLAYER_DOWNED_FRONT
		downed.custom_minimum_size = Vector2(96.0, 64.0)
		downed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		downed.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		downed.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		downed.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(downed)
		var acc := GameState.star_accuracy()
		var lines: Array[String] = [
			"用时 %s　正确率 %.0f%%（%d/%d）" % [
				_format_time(GameState.level_time), acc, GameState.quiz_correct, GameState.questions_answered],
		]
		for q in GameState.wrong_questions.slice(0, 3):
			lines.append("错题：%s　答案 %s" % [String(q.get("prompt", "")), String(q.get("answer", ""))])
		if GameState.wrong_questions.is_empty():
			lines.append("这一局没有错题，死因是跑得不够快。")
		var stats := Label.new()
		stats.text = "\n".join(lines)
		stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats.add_theme_font_size_override("font_size", 13)
		stats.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		vbox.add_child(stats)
		var tip := Label.new()
		tip.text = "贴士：" + DEATH_TIPS.pick_random()
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.add_theme_font_size_override("font_size", 13)
		tip.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		vbox.add_child(tip)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	var retry := Button.new()
	retry.text = "立即重试"
	retry.pressed.connect(func():
		_pop_modal(layer)
		GameState.warnings = 0
		GameState.study = 0
		GameState.emptiness = 60
		GameState.dash_energy = GameState.dash_max_value()
		GameState.seed_value = randi()
		GameState.run_state = GameState.RunState.EXPLORING
		_setup_level()
		hud.toast("重开第 %d 关（换了一张新地图）" % GameState.level)
	)
	row.add_child(retry)
	var quit := Button.new()
	quit.text = "主菜单"
	quit.pressed.connect(func():
		_pop_modal(layer)
		GameState.run_state = GameState.RunState.MENU
		_show_menu()
	)
	row.add_child(quit)
	var chapter_btn := Button.new()
	chapter_btn.text = "章节地图"
	chapter_btn.pressed.connect(func(): _return_to_chapter_map(layer, GameState.world))
	row.add_child(chapter_btn)

func _nearest_tyrant(max_dist: float) -> Node2D:
	if tyrant == null or not is_instance_valid(tyrant):
		return null
	if player.position.distance_to(tyrant.position) > max_dist:
		return null
	return tyrant

func _nearest_tyrant_to(pos: Vector2, max_dist: float) -> Node2D:
	for n in get_tree().get_nodes_in_group("tyrants"):
		if not (n is Node2D):
			continue
		if pos.distance_to(n.position) <= max_dist:
			return n
	return null

func _spawn_cloud_visual(pos: Vector2, color: Color, duration: float) -> void:
	var cloud := Sprite2D.new()
	cloud.texture = _light_texture()
	cloud.modulate = color
	cloud.position = pos
	cloud.scale = Vector2(1.4, 1.4)
	cloud.z_index = 1
	add_child(cloud)
	var tw := create_tween()
	tw.tween_property(cloud, "modulate:a", 0.0, maxf(0.2, duration))
	tw.tween_callback(cloud.queue_free)

func _update_lingering_items(delta: float) -> void:
	if stink_cloud_timer > 0.0:
		stink_cloud_timer = maxf(0.0, stink_cloud_timer - delta)
		var ty := _nearest_tyrant_to(stink_cloud, 650.0)
		if ty != null and ty.lure_timer <= 0.0:
			ty.lure_to(stink_cloud, maxf(0.5, stink_cloud_timer))
		if stink_cloud_timer <= 0.0:
			stink_cloud = Vector2.INF
	if smoke_cloud_timer > 0.0:
		smoke_cloud_timer = maxf(0.0, smoke_cloud_timer - delta)
		var ty2 := _nearest_tyrant_to(smoke_cloud, 240.0)
		if ty2 != null:
			ty2.smoke_slow(1.5)
		if smoke_cloud_timer <= 0.0:
			smoke_cloud = Vector2.INF

func _use_item(index: int) -> void:
	if GameState.run_state != GameState.RunState.EXPLORING or _modal_open():
		return
	if index < 0:
		return
	if index >= GameState.inventory.size():
		hud.toast("这一格没有道具")
		return
	var id: String = GameState.inventory_item_id(index)
	var def: Dictionary = GameState.get_item_def(id)
	var fx: Vector2 = player.position
	if id == "judge_hammer":
		_use_judge_hammer(index)
		return
	match id:
		"coffee":
			player.apply_speed_buff(1.4, 8.0)
			GameState.set_effect("coffee", 8.0, "咖啡")
			GameState.remove_item_at(index)
			item_fx.burst("coffee", fx)
			_fx_flash(Color(1.0, 0.62, 0.25), 0.10, 0.35)
			hud.toast("咖啡下肚：移速 +40%，持续 8 秒")
		"bread":
			GameState.restore_emptiness(25.0)
			GameState.remove_item_at(index)
			item_fx.burst("bread", fx)
			hud.toast("面包下肚：空虚值 +25")
		"smoke":
			smoke_cloud = player.position
			smoke_cloud_timer = 6.0
			GameState.set_effect("smoke", 6.0, "烟雾")
			var s_ty := _nearest_tyrant_to(smoke_cloud, 260.0)
			if s_ty != null:
				s_ty.smoke_slow(3.0)
			GameState.remove_item_at(index)
			item_fx.burst("smoke", fx, smoke_cloud)
			_spawn_cloud_visual(smoke_cloud, Color(0.75, 0.78, 0.84, 0.55), 6.0)
			hud.toast("烟雾弹已放下：追击者进入会变慢")
		"chair":
			var t_chair := _nearest_tyrant(100.0)
			if t_chair == null:
				hud.toast("太远了，折叠椅够不到暴君")
				return
			var dir: Vector2 = (t_chair.position - player.position).normalized()
			t_chair.stun_tyrant(2.0)
			t_chair.position += dir * 46.0
			GameState.remove_item_at(index)
			item_fx.burst("chair", fx, t_chair.position)
			Fx.shake(self, 1)
			_fx_flash(Color(1.0, 0.85, 0.3), 0.12, 0.3)
			hud.toast("折叠椅命中！暴君眩晕 2 秒")
		"stink":
			stink_cloud = player.position
			stink_cloud_timer = 6.0
			GameState.set_effect("stink", 6.0, "臭气")
			var t_stink := _nearest_tyrant_to(stink_cloud, 650.0)
			if t_stink != null:
				t_stink.lure_to(stink_cloud, 6.0)
			GameState.remove_item_at(index)
			item_fx.burst("stink", fx, stink_cloud)
			_spawn_cloud_visual(stink_cloud, Color(0.55, 0.72, 0.35, 0.55), 6.0)
			hud.toast("臭气弹已放下：追击者会被气味吸引")
		"portal":
			if portal_anchor == Vector2.INF:
				portal_anchor = player.position
				item_fx.burst("portal", portal_anchor)
				hud.toast("任意门已放置。再次使用返回这里")
				return
			var back := portal_anchor
			portal_anchor = Vector2.INF
			var from_pos := player.position
			player.position = back
			GameState.remove_item_at(index)
			camera.reset_smoothing()
			camera.global_position = player.global_position
			item_fx.burst("portal", player.position, from_pos)
			hud.toast("任意门：传送回标记点")
		"shovel":
			var from_pos2 := player.position
			player.position = _random_spawn_position()
			map.noise_made.emit(player.position, 55.0)
			GameState.remove_item_at(index)
			camera.reset_smoothing()
			camera.global_position = player.global_position
			item_fx.burst("shovel", from_pos2, player.position)
			hud.toast("土锹：挖出一条捷径，但动静很大")
		"lamp":
			lamp_timer = 10.0
			GameState.set_effect("lamp", 10.0, "台灯")
			GameState.remove_item_at(index)
			item_fx.burst("lamp", fx)
			_fx_flash(Color(1.0, 0.88, 0.4), 0.14, 0.4)
			hud.toast("超频台灯：学习效率翻倍 10 秒，但翻书声更大")
		"notes":
			GameState.set_ability("notes")
			GameState.remove_item_at(index)
			item_fx.burst("notes", fx)
			hud.toast("学霸笔记：本关学习效率 +10%")
		"shoes":
			GameState.set_ability("shoes")
			player.passive_speed_mult = 1.1
			player.noise_mult = 0.8
			GameState.remove_item_at(index)
			item_fx.burst("shoes", fx)
			hud.toast("软底鞋：移速 +10%，动静更小")
		"stopwatch":
			GameState.set_ability("stopwatch")
			player.dash_charge_mult = 1.2
			GameState.remove_item_at(index)
			item_fx.burst("stopwatch", fx)
			hud.toast("秒表：闪避充能速度 +20%")
		"intel":
			GameState.intel_reveal_timer = 12.0
			GameState.set_effect("intel", 12.0, "情报")
			GameState.remove_item_at(index)
			item_fx.burst("intel", fx)
			hud.toast("巡查情报：12 秒内小地图显示巡查者位置")
		"ears":
			GameState.set_ability("ears")
			GameState.remove_item_at(index)
			item_fx.burst("ears", fx)
			hud.toast("耳塞：本关翻书声减半（土锹等杂音不受影响）")
		_:
			hud.toast("这个道具暂时用不了")

func _use_judge_hammer(_index: int) -> void:
	if GameState.judge_hammer_cooldown > 0.0:
		hud.toast("断罪钉锤还在冷却：%.1f 秒" % GameState.judge_hammer_cooldown)
		return
	var target: Node2D = null
	var nearest: float = GameState.judge_hammer_range()
	for enemy in get_tree().get_nodes_in_group("students"):
		if not is_instance_valid(enemy) or not enemy.has_method("is_monster_role") or not enemy.is_monster_role():
			continue
		var distance: float = player.global_position.distance_to(enemy.global_position)
		if distance > nearest or not map.vision_clear(player.global_position, enemy.global_position):
			continue
		nearest = distance
		target = enemy
	if target == null:
		hud.toast("附近没有能被断罪钉锤击中的怪物")
		return
	GameState.judge_hammer_cooldown = GameState.judge_hammer_cooldown_for_stage()
	item_fx.burst("judge_hammer", player.position, target.position)
	Fx.shake(self, 1)
	var killed: bool = bool(target.receive_hammer_hit())
	if killed:
		var new_stage := GameState.judge_hammer_stage()
		hud._refresh_inventory()
		if GameState.monsters_killed_run == GameState.MONSTER_KILLS_FOR_BAD_ENDING:
			SaveManager.save_run()
			hud.toast("断罪钉锤成长为长形态 · 坏结局触发")
			_show_bad_ending_recap()
		elif new_stage == 1 and GameState.monsters_killed_run == GameState.JUDGE_HAMMER_STAGE_KILLS[0]:
			hud.toast("断罪钉锤成长为中形态 · 攻击距离、伤害提升")
		else:
			hud.toast("怪物已击杀（钉锤%s · 本局 %d / %d）" % [
				GameState.judge_hammer_stage_name(), GameState.monsters_killed_run,
				GameState.MONSTER_KILLS_FOR_BAD_ENDING])
	else:
		hud.toast("断罪钉锤命中（%d / %d）" % [target.weapon_hits, target.hammer_hits_to_kill()])

## 三角头被击败时由 Boss 节点调用；本局只掉落一次，普通随机掉落不会生成该道具。
func on_pyramid_head_defeated(world_pos: Vector2) -> void:
	GameState.tyrant_active = false
	if is_instance_valid(fog) and fog.has_method("set_tyrant_active"):
		fog.set_tyrant_active(false, GameState.level)
	if GameState.practice_mode:
		return
	if bool(GameState.story_flags.get("judge_hammer_dropped_run", false)):
		return
	GameState.story_flags["judge_hammer_dropped_run"] = true
	var def: Dictionary = GameState.get_item_def("judge_hammer")
	var pickup = item_spawn_script.new()
	pickup.setup("judge_hammer", def.get("color", Color.WHITE))
	pickup.position = world_pos
	pickup.picked.connect(_on_item_picked)
	pickup.full.connect(_on_item_full)
	add_child(pickup)

func _unhandled_input(event: InputEvent) -> void:
	if transitioning or cutscene_active or GameState.cutscene_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.physical_keycode
		if kc == KEY_I:
			if not _modal_open() and quiz != null and not quiz.is_open:
				_show_inventory()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_M:
			if not _modal_open() and quiz != null and not quiz.is_open:
				_toggle_minimap()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_R:
			_use_item(0)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_T:
			_use_item(1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_Y:
			_use_item(2)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("study"):
		if _modal_open():
			return
		_toggle_study()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and GameState.run_state == GameState.RunState.EXPLORING:
		if _modal_open():
			return
		if studying:
			_stand_up()
		elif not quiz.visible:
			_show_pause_menu()

## 暂停菜单：世界冻结 + 画面暗化，只做“继续 / 设置 / 操作说明 / 返回主菜单”。
## 返回主菜单会二次确认并自动保存；答题中的 ESC 由 quiz_ui 处理为起身，不进这里。
func _show_pause_menu() -> void:
	for m in modal_stack:
		if is_instance_valid(m) and m.has_meta("pause"):
			return
	var prev_paused := get_tree().paused
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.set_meta("pause", true)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_push_modal(layer)
	var menu: PauseMenu = PauseMenuScript.new()
	menu.resume_requested.connect(func() -> void:
		get_tree().paused = prev_paused
		_pop_modal(layer))
	menu.settings_requested.connect(func() -> void: SettingsUi.open(self))
	menu.help_requested.connect(func() -> void: SettingsUi.open(self, "controls"))
	menu.dev_import_requested.connect(func() -> void:
		get_tree().paused = prev_paused
		_pop_modal(layer)
		_import_bank())
	menu.main_menu_requested.connect(func() -> void:
		# 先存档再退回主菜单；主菜单“继续游戏”会读取这份进度。
		SaveManager.save_run()
		get_tree().paused = prev_paused
		_pop_modal(layer)
		GameState.run_state = GameState.RunState.MENU
		_show_menu())
	layer.add_child(menu)

## 图鉴 / 回看：先把“重历开场”收进来；结局回看等结局记录接入后再解锁。
## 档案管理：3 个横向大卡。空档可新建，已有档可读取 / 覆盖重开 / 删除。
## 读取与新建都会直接进入关卡；覆盖和删除必须先过确认框。
func _show_archives(new_game_mode := false) -> void:
	for m in modal_stack:
		if is_instance_valid(m) and m.has_meta("archives"):
			return
	var layer := CanvasLayer.new()
	layer.set_meta("archives", true)
	_push_modal(layer)
	var close_archives := func() -> void: _pop_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.COL_PANEL_BORDER, UiTheme.COL_PANEL_BG, 3))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "新建档案" if new_game_mode else "档案管理"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var tip := Label.new()
	tip.text = "3 个档案位 · 每个档案独立记录楼层、星级、剧情与结局"
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tip)
	vbox.add_child(HSeparator.new())

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 12)
	vbox.add_child(cards)

	for slot in range(1, SaveManager.SLOT_COUNT + 1):
		var info: Dictionary = SaveManager.slot_summary(slot)
		var exists := bool(info.get("exists", false))
		var is_active := exists and slot == SaveManager.active_slot
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(230, 250)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accent := UiTheme.COL_GOLD if is_active else (UiTheme.COL_GREEN if exists else UiTheme.COL_TEXT_DIM)
		card.add_theme_stylebox_override("panel", UiTheme.panel_style(accent, Color(0.10, 0.08, 0.14, 0.98), 2))
		cards.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var name_lbl := Label.new()
		name_lbl.text = "档案 %d%s" % [slot, " · 当前" if is_active else ""]
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", accent)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(name_lbl)

		var status_lbl := Label.new()
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_lbl.custom_minimum_size = Vector2(200, 108)
		status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if exists:
			status_lbl.text = "第 %d 层 · %s\n★ %d　最高 %d★\n通关进度 %dF\n游玩 %s%s" % [
				int(info.get("level", 1)), String(info.get("world_title", "")),
				int(info.get("stars", 0)), int(info.get("best_stars", 0)),
				int(info.get("max_cleared_level", 1)),
				_format_time(float(info.get("play_time", 0.0))),
				"\n已通关" if bool(info.get("cleared", false)) else ""]
			status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT)
		else:
			status_lbl.text = "空档位\n\n新建后从 1F 开始"
			status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		status_lbl.add_theme_font_size_override("font_size", 13)
		cv.add_child(status_lbl)

		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(spacer)

		if exists:
			var load_btn := Button.new()
			load_btn.text = "读取并继续"
			load_btn.custom_minimum_size = Vector2(0, 36)
			load_btn.pressed.connect(func(): _load_slot_and_play(slot))
			cv.add_child(load_btn)

			var overwrite := Button.new()
			overwrite.text = "覆盖重开"
			overwrite.custom_minimum_size = Vector2(0, 32)
			overwrite.add_theme_font_size_override("font_size", 13)
			overwrite.pressed.connect(func(): _confirm_overwrite_slot(layer, slot, info))
			cv.add_child(overwrite)

			var del := Button.new()
			del.text = "删除"
			del.custom_minimum_size = Vector2(0, 32)
			del.add_theme_font_size_override("font_size", 13)
			del.add_theme_color_override("font_color", UiTheme.COL_RED)
			del.pressed.connect(func(): _confirm_delete_slot(layer, slot, info))
			cv.add_child(del)
		else:
			var new_btn := Button.new()
			new_btn.text = "新建档案"
			new_btn.custom_minimum_size = Vector2(0, 40)
			new_btn.add_theme_stylebox_override("normal", UiTheme.accent_button_style(UiTheme.COL_GREEN))
			new_btn.add_theme_stylebox_override("hover", UiTheme.accent_button_style(UiTheme.COL_GREEN, true))
			new_btn.pressed.connect(func(): _start_new_profile(slot))
			cv.add_child(new_btn)

	vbox.add_child(HSeparator.new())
	var back := _menu_button("返回", UiTheme.COL_CYAN, false, close_archives)
	vbox.add_child(back)

func _confirm_overwrite_slot(archive_layer: CanvasLayer, slot: int, info: Dictionary) -> void:
	var body := "在档案 %d 新建游戏会清空该档的楼层、星级、商店升级与剧情进度。\n\n当前：第 %d 层 · ★ %d\n此操作不可撤销。" % [
		slot, int(info.get("level", 1)), int(info.get("stars", 0))]
	_confirm("覆盖档案 %d？" % slot, body, "覆盖并重开", func():
		_pop_modal(archive_layer)
		_start_new_profile(slot))

func _confirm_delete_slot(archive_layer: CanvasLayer, slot: int, info: Dictionary) -> void:
	var body := "确定删除档案 %d？\n\n第 %d 层 · ★ %d · 通关进度 %dF\n删除后无法恢复。" % [
		slot, int(info.get("level", 1)), int(info.get("stars", 0)), int(info.get("max_cleared_level", 1))]
	_confirm("删除档案 %d？" % slot, body, "删除", func():
		SaveManager.delete_slot(slot)
		if SaveManager.active_slot == slot:
			SaveManager.select_latest_slot()
		_pop_modal(archive_layer)
		_show_archives(false))

## 通用确认框：叠在当前弹窗上，确认后先关自己再执行回调。
func _confirm(title_text: String, body_text: String, yes_text: String, on_yes: Callable) -> void:
	var layer := CanvasLayer.new()
	_push_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.COL_RED, UiTheme.COL_PANEL_BG, 3))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(390, 0)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(0, 42)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func(): _pop_modal(layer))
	row.add_child(cancel)
	var yes := Button.new()
	yes.text = yes_text
	yes.custom_minimum_size = Vector2(0, 42)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.add_theme_stylebox_override("normal", UiTheme.accent_button_style(UiTheme.COL_RED))
	yes.add_theme_stylebox_override("hover", UiTheme.accent_button_style(UiTheme.COL_RED, true))
	yes.pressed.connect(func():
		_pop_modal(layer)
		on_yes.call())
	row.add_child(yes)

func _load_slot_and_play(slot: int) -> void:
	SaveManager.select_slot(slot)
	if not SaveManager.load_run():
		hud.toast("档案 %d 读取失败" % slot)
		return
	_close_all_modals()
	menu_layer = null
	GameState.run_state = GameState.RunState.EXPLORING
	_setup_level()
	hud.toast("已读取档案 %d · 第 %d 层" % [slot, GameState.level])

func _start_new_profile(slot: int) -> void:
	SaveManager.select_slot(slot)
	GameState.reset_profile()
	SaveManager.save_run()
	_close_all_modals()
	menu_layer = null
	_start_level(1, false)
	hud.toast("档案 %d：从 1F 重新开始" % slot)

func _show_archive_menu() -> void:
	for m in modal_stack:
		if is_instance_valid(m) and m.has_meta("archive"):
			return
	var layer := CanvasLayer.new()
	layer.set_meta("archive", true)
	_push_modal(layer)
	var close_archive := func() -> void: _pop_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "图鉴 / 回看"
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var intro_btn := _menu_button("重历开场", UiTheme.COL_CYAN, false, func():
		_pop_modal(layer)
		if menu_layer != null and is_instance_valid(menu_layer):
			_pop_modal(menu_layer)
			menu_layer = null
		_play_intro(true))
	vbox.add_child(intro_btn)
	var bad_ending_ready := GameState.bad_ending_unlocked()
	var ending_btn := _menu_button("结局回看", UiTheme.COL_ORANGE, false, func() -> void:
		if bad_ending_ready:
			_show_bad_ending_recap()
	)
	ending_btn.disabled = not bad_ending_ready
	ending_btn.text = "坏结局：怪物猎手" if bad_ending_ready else "坏结局（击杀 30 只怪物解锁）"
	vbox.add_child(ending_btn)
	var close_btn := _menu_button("关闭", UiTheme.COL_CYAN, false, close_archive)
	vbox.add_child(close_btn)

func _show_bad_ending_recap() -> void:
	var layer := CanvasLayer.new()
	layer.set_meta("bad_ending_recap", true)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_push_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "坏结局 · 怪物猎手"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiTheme.COL_ORANGE)
	box.add_child(title)
	var body := Label.new()
	body.text = "你用断罪钉锤猎杀了太多怪物。\n走廊终于安静下来，门后的东西却开始模仿你的脚步。"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body)
	var close := _menu_button("返回", UiTheme.COL_CYAN, false, func() -> void: _pop_modal(layer))
	box.add_child(close)

func _show_shop() -> void:
	for m in modal_stack:
		if is_instance_valid(m) and m.has_meta("shop"):
			return
	var layer := CanvasLayer.new()
	layer.set_meta("shop", true)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_push_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 610)
	center.add_child(panel)
	var shop_box := VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 7)
	panel.add_child(shop_box)
	var title := Label.new()
	title.text = "星星商店"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	shop_box.add_child(title)
	var star_label := Label.new()
	star_label.add_theme_font_size_override("font_size", 20)
	star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_label.modulate = Color(1.0, 0.85, 0.4)
	star_label.text = "★ %d" % GameState.stars
	shop_box.add_child(star_label)
	var hint := Label.new()
	hint.text = "按类别浏览　·　每项说明与购买操作分开展示"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 12)
	shop_box.add_child(hint)
	shop_box.add_child(HSeparator.new())

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_box.add_child(tabs)
	var ability_page := ScrollContainer.new()
	ability_page.name = "能力升级"
	ability_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ability_rows := VBoxContainer.new()
	ability_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_rows.add_theme_constant_override("separation", 6)
	ability_page.add_child(ability_rows)
	tabs.add_child(ability_page)
	var equipment_page := ScrollContainer.new()
	equipment_page.name = "常驻装备"
	equipment_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equipment_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var equipment_rows := VBoxContainer.new()
	equipment_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equipment_rows.add_theme_constant_override("separation", 6)
	equipment_page.add_child(equipment_rows)
	tabs.add_child(equipment_page)

	var ability_entries: Array[Dictionary] = []
	var equipment_entries: Array[Dictionary] = []
	var add_shop_row := func(parent: Control, item_id: String, title_text: String,
			description_text: String, status_text: String, action_text: String,
			action_disabled: bool, callback: Callable) -> Dictionary:
		var row := PanelContainer.new()
		row.set_meta("shop_row", true)
		row.set_meta("shop_item_id", item_id)
		row.custom_minimum_size = Vector2(0, 70)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_stylebox_override("panel",
			UiTheme.panel_style(UiTheme.COL_PANEL_BORDER, Color(0.055, 0.075, 0.07, 0.95), 1))
		parent.add_child(row)
		var line := HBoxContainer.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_theme_constant_override("separation", 12)
		row.add_child(line)
		var text_column := VBoxContainer.new()
		text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_column.add_theme_constant_override("separation", 2)
		line.add_child(text_column)
		var item_title := Label.new()
		item_title.text = title_text
		item_title.add_theme_font_size_override("font_size", 15)
		item_title.add_theme_color_override("font_color", UiTheme.COL_TEXT)
		text_column.add_child(item_title)
		var item_description := Label.new()
		item_description.text = description_text
		item_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_description.add_theme_font_size_override("font_size", 12)
		item_description.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		text_column.add_child(item_description)
		var item_status := Label.new()
		item_status.text = status_text
		item_status.custom_minimum_size.x = 110
		item_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		item_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item_status.add_theme_font_size_override("font_size", 11)
		item_status.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		line.add_child(item_status)
		var action := Button.new()
		action.set_meta("shop_purchase_button", true)
		action.set_meta("shop_item_id", item_id)
		action.text = action_text
		action.custom_minimum_size = Vector2(128, 42)
		action.disabled = action_disabled
		action.pressed.connect(callback)
		line.add_child(action)
		return {"row": row, "title": item_title, "description": item_description,
			"status": item_status, "button": action}

	for upgrade_key_variant in GameState.UPGRADE_DEFS:
		var upgrade_key := String(upgrade_key_variant)
		var upgrade_def: Dictionary = GameState.UPGRADE_DEFS[upgrade_key]
		var upgrade_name := String(upgrade_def.get("name", upgrade_key))
		var upgrade_row: Dictionary = add_shop_row.call(
			ability_rows, upgrade_key, upgrade_name, String(upgrade_def.get("desc", "")),
			"", "", false, func() -> void: pass)
		upgrade_row["row"].set_meta("shop_category", "abilities")
		ability_entries.append({"id": upgrade_key, "def": upgrade_def, "row": upgrade_row})
		upgrade_row["button"].pressed.connect(func():
			var current_def: Dictionary = GameState.UPGRADE_DEFS[upgrade_key]
			if GameState.upgrade_level(upgrade_key) >= int(current_def["max"]):
				hud.toast("%s已满级" % String(current_def["name"]))
			elif GameState.buy_upgrade(upgrade_key):
				hud.toast("已升级：%s" % String(current_def["name"]))
				SaveManager.save_run()
			else:
				hud.toast("星星不足，无法升级：%s" % String(current_def["name"]))
			_refresh_shop_rows(ability_entries, equipment_entries, star_label))

	for equipment_key_variant in GameState.EQUIPMENT_DEFS:
		var equipment_id := String(equipment_key_variant)
		var equipment_def: Dictionary = GameState.EQUIPMENT_DEFS[equipment_id]
		var equipment_name := String(equipment_def.get("name", equipment_id))
		var equipment_row: Dictionary = add_shop_row.call(
			equipment_rows, equipment_id, equipment_name,
			"%s（常驻装备）" % String(equipment_def.get("desc", "")),
			"", "", false, func() -> void: pass)
		equipment_row["row"].set_meta("shop_category", "equipment")
		equipment_entries.append({"id": equipment_id, "def": equipment_def, "row": equipment_row})
		equipment_row["button"].pressed.connect(func():
			if GameState.owns_equipment(equipment_id):
				if GameState.has_equipment(equipment_id):
					hud.toast("已装入战前背包：%s" % equipment_name)
				else:
					GameState.equip_equipment(equipment_id)
					hud.toast("已装入战前背包：%s" % equipment_name)
					SaveManager.save_run()
			elif GameState.purchase_equipment(equipment_id):
				hud.toast("已购买并佩戴：%s" % equipment_name)
				SaveManager.save_run()
			else:
				hud.toast("星星不足，无法兑换该装备")
			_refresh_shop_rows(ability_entries, equipment_entries, star_label))

	_refresh_shop_rows(ability_entries, equipment_entries, star_label)
	var close := Button.new()
	close.text = "返回"
	close.custom_minimum_size = Vector2(0, 44)
	close.pressed.connect(func():
		SaveManager.save_run()
		_pop_modal(layer))
	shop_box.add_child(close)

func _refresh_shop_rows(ability_entries: Array[Dictionary],
		equipment_entries: Array[Dictionary], star_label: Label) -> void:
	star_label.text = "★ %d" % GameState.stars
	for entry in ability_entries:
		var upgrade_id := String(entry["id"])
		var def: Dictionary = entry["def"]
		var row: Dictionary = entry["row"]
		var level_now := GameState.upgrade_level(upgrade_id)
		var level_max := int(def["max"])
		var button: Button = row["button"]
		var status: Label = row["status"]
		status.text = "等级 %d / %d" % [level_now, level_max]
		if level_now >= level_max:
			button.text = "已满级"
			button.disabled = true
			status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
		else:
			button.text = "购买 %d★" % int(def["cost"])
			button.disabled = not GameState.can_buy(upgrade_id)
			status.add_theme_color_override("font_color",
				UiTheme.COL_GOLD if GameState.can_buy(upgrade_id) else UiTheme.COL_TEXT_DIM)
	for entry in equipment_entries:
		var equipment_id := String(entry["id"])
		var def: Dictionary = entry["def"]
		var row: Dictionary = entry["row"]
		var button: Button = row["button"]
		var status: Label = row["status"]
		if GameState.has_equipment(equipment_id):
			button.text = "已装入"
			button.disabled = true
			status.text = "已拥有 · 已装入本局背包"
			status.add_theme_color_override("font_color", UiTheme.COL_GREEN)
		elif GameState.owns_equipment(equipment_id):
			button.text = "装入背包"
			button.disabled = false
			status.text = "已拥有"
			status.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		else:
			button.text = "购买 %d★" % int(def.get("cost", 0))
			button.disabled = GameState.stars < int(def.get("cost", 0))
			status.text = "永久装备"
			status.add_theme_color_override("font_color", UiTheme.COL_GOLD)

func _volume_settings_box() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	for row_def in [
		["主音量", AudioManager.master_volume, AudioManager.set_master_volume],
		["音乐音量", AudioManager.music_volume, AudioManager.set_music_volume],
		["音效音量", AudioManager.sfx_volume, AudioManager.set_sfx_volume],
	]:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = row_def[0]
		lbl.custom_minimum_size = Vector2(78, 0)
		row.add_child(lbl)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.value = row_def[1]
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var setter: Callable = row_def[2]
		slider.value_changed.connect(func(v: float): setter.call(v))
		row.add_child(slider)
		var val := Label.new()
		val.text = "%d%%" % int(row_def[1])
		val.custom_minimum_size = Vector2(48, 0)
		slider.value_changed.connect(func(v: float): val.text = "%d%%" % int(v))
		row.add_child(val)
		box.add_child(row)
	var mute_row := HBoxContainer.new()
	var mute_lbl := Label.new()
	mute_lbl.text = "静音"
	mute_lbl.custom_minimum_size = Vector2(78, 0)
	mute_row.add_child(mute_lbl)
	var mute_btn := Button.new()
	mute_btn.toggle_mode = true
	mute_btn.button_pressed = AudioManager.muted
	mute_btn.text = "已静音（点击恢复）" if AudioManager.muted else "声音开启（点击静音）"
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_btn.toggled.connect(func(on: bool):
		AudioManager.set_muted(on)
		mute_btn.text = "已静音（点击恢复）" if on else "声音开启（点击静音）")
	mute_row.add_child(mute_btn)
	box.add_child(mute_row)
	return box

func _import_bank() -> void:
	if OS.has_feature("web"):
		hud.toast("网页版请用本地文件导入面板。")
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.json ; JSON 题库", "*.csv ; CSV 题库", "*.txt ; 文本"])
	dialog.file_selected.connect(func(path: String):
		var text := FileAccess.get_file_as_string(path)
		var result := QuestionBank.import_text(text, path.get_file())
		if result.get("ok", false):
			hud.toast("导入成功：%d 条" % result.get("added", 0))
		else:
			hud.toast("导入失败：%s" % result.get("error", "未知错误"))
		dialog.queue_free()
	)
	dialog.canceled.connect(func(): dialog.queue_free())
	dialog.close_requested.connect(func(): dialog.queue_free())
	dialog.add_to_group("ui_modal")
	add_child(dialog)
	dialog.popup_centered()

func _ensure_active_profile() -> bool:
	if not SaveManager.has_any_save():
		return false
	if not SaveManager.has_save():
		SaveManager.select_latest_slot()
	return SaveManager.has_save()

func _show_inventory() -> void:
	var layer := CanvasLayer.new()
	layer.set_meta("inventory", true)
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_push_modal(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.84)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1010, 520)
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)
	var title := Label.new()
	title.text = "战 前 配 装"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", UiTheme.COL_GREEN)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "挑选已拥有的装备，装入本局背包"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	root.add_child(subtitle)
	root.add_child(HSeparator.new())

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(columns)

	# 左侧背包：用背包外形承载逐步解锁的 3 个战前携带位。
	var pack_panel := PanelContainer.new()
	pack_panel.custom_minimum_size = Vector2(365, 0)
	pack_panel.add_theme_stylebox_override("panel",
		UiTheme.panel_style(UiTheme.COL_GREEN, Color(0.07, 0.10, 0.08, 0.96), 2))
	columns.add_child(pack_panel)
	var pack_box := VBoxContainer.new()
	pack_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pack_box.add_theme_constant_override("separation", 8)
	pack_panel.add_child(pack_box)
	var pack_heading := Label.new()
	pack_heading.text = "随身背包"
	pack_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pack_heading.add_theme_font_size_override("font_size", 19)
	pack_heading.add_theme_color_override("font_color", UiTheme.COL_GREEN)
	pack_box.add_child(pack_heading)
	var pack_note := Label.new()
	pack_note.text = "已解锁 %d / %d 格" % [GameState.item_capacity(), GameState.ITEM_CAPACITY]
	pack_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pack_note.add_theme_font_size_override("font_size", 12)
	pack_note.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	pack_box.add_child(pack_note)

	# 像素背包造型：肩带、包身、翻盖与正面槽位。
	var straps := HBoxContainer.new()
	straps.alignment = BoxContainer.ALIGNMENT_CENTER
	straps.add_theme_constant_override("separation", 74)
	pack_box.add_child(straps)
	for _i in 2:
		var strap := ColorRect.new()
		strap.color = Color(0.30, 0.22, 0.16, 1.0)
		strap.custom_minimum_size = Vector2(30, 20)
		straps.add_child(strap)
	var bag_body := PanelContainer.new()
	bag_body.custom_minimum_size = Vector2(320, 235)
	var bag_style := StyleBoxFlat.new()
	bag_style.bg_color = Color(0.18, 0.25, 0.19, 1.0)
	bag_style.border_color = Color(0.62, 0.50, 0.31, 1.0)
	bag_style.set_border_width_all(4)
	bag_style.set_corner_radius_all(0)
	bag_style.content_margin_left = 10
	bag_style.content_margin_right = 10
	bag_style.content_margin_top = 10
	bag_style.content_margin_bottom = 10
	bag_body.add_theme_stylebox_override("panel", bag_style)
	pack_box.add_child(bag_body)
	var bag_front := VBoxContainer.new()
	bag_front.add_theme_constant_override("separation", 8)
	bag_body.add_child(bag_front)
	var flap := PanelContainer.new()
	flap.custom_minimum_size = Vector2(0, 42)
	flap.add_theme_stylebox_override("panel",
		UiTheme.panel_style(Color(0.72, 0.57, 0.33), Color(0.31, 0.23, 0.16), 2))
	bag_front.add_child(flap)
	var flap_label := Label.new()
	flap_label.text = "JUANGOU　·　装备袋"
	flap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flap_label.add_theme_font_size_override("font_size", 13)
	flap_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.58))
	flap.add_child(flap_label)
	var slot_row := HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 7)
	bag_front.add_child(slot_row)
	for i in GameState.ITEM_CAPACITY:
		var slot_button := Button.new()
		slot_button.custom_minimum_size = Vector2(88, 116)
		slot_button.focus_mode = Control.FOCUS_ALL
		slot_button.add_theme_font_size_override("font_size", 11)
		var slot_unlocked := i < GameState.item_capacity()
		var selected_id := GameState.equipped_equipment if i == 0 else ""
		var slot_bg := StyleBoxFlat.new()
		slot_bg.bg_color = Color(0.07, 0.10, 0.09, 0.94) if slot_unlocked else Color(0.035, 0.04, 0.04, 0.94)
		slot_bg.border_color = UiTheme.COL_GOLD if not selected_id.is_empty() else (UiTheme.COL_PANEL_BORDER if slot_unlocked else Color(0.26, 0.28, 0.27))
		slot_bg.set_border_width_all(2 if slot_unlocked else 1)
		slot_bg.set_corner_radius_all(0)
		slot_button.add_theme_stylebox_override("normal", slot_bg)
		slot_button.add_theme_stylebox_override("hover", slot_bg)
		slot_button.add_theme_stylebox_override("pressed", slot_bg)
		if not slot_unlocked:
			slot_button.text = "锁定\n\n升级扩容\n解锁"
			slot_button.add_theme_color_override("font_color", Color(0.42, 0.44, 0.43))
			slot_button.disabled = true
		elif not selected_id.is_empty() and GameState.EQUIPMENT_DEFS.has(selected_id):
			slot_button.text = "★\n疾行徽章\n\n点击取下"
			slot_button.add_theme_color_override("font_color", UiTheme.COL_GOLD)
			slot_button.pressed.connect(func():
				GameState.equip_equipment("")
				SaveManager.save_run()
				_pop_modal(layer)
				_show_inventory())
		else:
			slot_button.text = "%d\n\n＋\n空槽" % (i + 1)
			slot_button.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		slot_row.add_child(slot_button)
	var pack_footer := Label.new()
	pack_footer.text = "已装入的装备会随角色进入本局"
	pack_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pack_footer.add_theme_font_size_override("font_size", 11)
	pack_footer.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	pack_box.add_child(pack_footer)

	# 右侧仓库：装备仅在拥有后可装入；未购买的徽章以灰影显示。
	var warehouse_panel := PanelContainer.new()
	warehouse_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warehouse_panel.add_theme_stylebox_override("panel",
		UiTheme.panel_style(UiTheme.COL_PANEL_BORDER, Color(0.06, 0.08, 0.08, 0.96), 2))
	columns.add_child(warehouse_panel)
	var warehouse_box := VBoxContainer.new()
	warehouse_box.add_theme_constant_override("separation", 8)
	warehouse_panel.add_child(warehouse_box)
	var warehouse_heading := Label.new()
	warehouse_heading.text = "装备仓库"
	warehouse_heading.add_theme_font_size_override("font_size", 19)
	warehouse_heading.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	warehouse_box.add_child(warehouse_heading)
	var warehouse_hint := Label.new()
	warehouse_hint.text = "点击已拥有的装备，放入左侧空槽"
	warehouse_hint.add_theme_font_size_override("font_size", 12)
	warehouse_hint.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	warehouse_box.add_child(warehouse_hint)
	var warehouse_rule := HSeparator.new()
	warehouse_box.add_child(warehouse_rule)
	var equipment_grid := GridContainer.new()
	equipment_grid.columns = 6
	equipment_grid.add_theme_constant_override("h_separation", 7)
	equipment_grid.add_theme_constant_override("v_separation", 7)
	warehouse_box.add_child(equipment_grid)
	var warehouse_tooltip := PanelContainer.new()
	warehouse_tooltip.set_meta("loadout_tooltip", true)
	warehouse_tooltip.visible = false
	warehouse_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warehouse_tooltip.z_index = 200
	warehouse_tooltip.add_theme_stylebox_override("panel",
		UiTheme.panel_style(UiTheme.COL_GOLD, Color(0.035, 0.05, 0.045, 0.98), 2))
	var warehouse_tooltip_label := Label.new()
	warehouse_tooltip_label.custom_minimum_size = Vector2(210, 0)
	warehouse_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warehouse_tooltip_label.add_theme_font_size_override("font_size", 12)
	warehouse_tooltip_label.add_theme_color_override("font_color", UiTheme.COL_TEXT)
	warehouse_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warehouse_tooltip.add_child(warehouse_tooltip_label)
	var show_warehouse_tooltip := func(target: Control, tip_text: String) -> void:
		warehouse_tooltip_label.text = tip_text
		warehouse_tooltip.visible = true
		warehouse_tooltip.reset_size()
		var viewport_size := get_viewport().get_visible_rect().size
		var target_rect := target.get_global_rect()
		var tip_pos := target_rect.position + Vector2(target_rect.size.x + 8.0, 0.0)
		if tip_pos.x + warehouse_tooltip.size.x > viewport_size.x - 8.0:
			tip_pos.x = target_rect.position.x - warehouse_tooltip.size.x - 8.0
		tip_pos.x = clampf(tip_pos.x, 8.0, maxf(8.0, viewport_size.x - warehouse_tooltip.size.x - 8.0))
		tip_pos.y = clampf(tip_pos.y, 8.0, maxf(8.0, viewport_size.y - warehouse_tooltip.size.y - 8.0))
		warehouse_tooltip.position = tip_pos
	for equipment_key in GameState.EQUIPMENT_DEFS:
		var equipment_id := String(equipment_key)
		var equipment: Dictionary = GameState.EQUIPMENT_DEFS[equipment_id]
		var owns := GameState.owns_equipment(equipment_id)
		var is_selected := GameState.equipped_equipment == equipment_id
		var equipment_card := Button.new()
		equipment_card.custom_minimum_size = Vector2(66, 66)
		equipment_card.focus_mode = Control.FOCUS_ALL
		equipment_card.text = ""
		equipment_card.set_meta("loadout_warehouse_card", true)
		equipment_card.set_meta("equipment_id", equipment_id)
		equipment_card.set_meta("loadout_tip", "%s\n%s\n%s" % [
			String(equipment.get("name", equipment_id)) if owns else "未解锁装备",
			String(equipment.get("desc", "")) if owns else "在星星商店兑换后可携带",
			"已装入本局背包" if is_selected else ("点击装入背包" if owns else "需要 %d★" % int(equipment.get("cost", 0)))])
		equipment_card.mouse_entered.connect(func():
			show_warehouse_tooltip.call(equipment_card, String(equipment_card.get_meta("loadout_tip"))))
		equipment_card.mouse_exited.connect(func(): warehouse_tooltip.visible = false)
		equipment_card.focus_entered.connect(func():
			show_warehouse_tooltip.call(equipment_card, String(equipment_card.get_meta("loadout_tip"))))
		equipment_card.focus_exited.connect(func(): warehouse_tooltip.visible = false)
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.09, 0.12, 0.11, 0.96) if owns else Color(0.035, 0.045, 0.045, 0.96)
		card_style.border_color = UiTheme.COL_GOLD if is_selected else (UiTheme.COL_CYAN if owns else Color(0.27, 0.29, 0.29))
		card_style.set_border_width_all(2 if owns else 1)
		card_style.set_corner_radius_all(0)
		equipment_card.add_theme_stylebox_override("normal", card_style)
		equipment_card.add_theme_stylebox_override("hover", card_style)
		equipment_card.add_theme_stylebox_override("pressed", card_style)
		var emblem := CenterContainer.new()
		emblem.set_anchors_preset(Control.PRESET_FULL_RECT)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		equipment_card.add_child(emblem)
		var emblem_disc := PanelContainer.new()
		emblem_disc.custom_minimum_size = Vector2(40, 40)
		var disc_style := StyleBoxFlat.new()
		disc_style.bg_color = Color(0.30, 0.22, 0.08, 1.0) if owns else Color(0.12, 0.13, 0.13, 1.0)
		disc_style.border_color = UiTheme.COL_GOLD if owns else Color(0.31, 0.33, 0.33)
		disc_style.set_border_width_all(2)
		disc_style.set_corner_radius_all(20)
		emblem_disc.add_theme_stylebox_override("panel", disc_style)
		emblem.add_child(emblem_disc)
		var emblem_mark := Label.new()
		emblem_mark.text = "★" if owns else "?"
		emblem_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emblem_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emblem_mark.add_theme_font_size_override("font_size", 21)
		emblem_mark.add_theme_color_override("font_color", UiTheme.COL_GOLD if owns else Color(0.30, 0.32, 0.32))
		emblem_disc.add_child(emblem_mark)
		equipment_card.pressed.connect(func():
			if owns:
				GameState.equip_equipment("" if is_selected else equipment_id)
				SaveManager.save_run()
				_pop_modal(layer)
				_show_inventory()
			else:
				_pop_modal(layer)
				_show_shop())
		equipment_grid.add_child(equipment_card)
	for _i in 2:
		var shadow_card := PanelContainer.new()
		shadow_card.custom_minimum_size = Vector2(66, 66)
		shadow_card.set_meta("loadout_tip", "未解锁装备\n后续可在仓库中查看详情")
		shadow_card.set_meta("loadout_locked_shadow", true)
		shadow_card.mouse_filter = Control.MOUSE_FILTER_STOP
		shadow_card.mouse_entered.connect(func():
			show_warehouse_tooltip.call(shadow_card, String(shadow_card.get_meta("loadout_tip"))))
		shadow_card.mouse_exited.connect(func(): warehouse_tooltip.visible = false)
		var shadow_style := StyleBoxFlat.new()
		shadow_style.bg_color = Color(0.035, 0.045, 0.045, 0.96)
		shadow_style.border_color = Color(0.24, 0.27, 0.27)
		shadow_style.set_border_width_all(1)
		shadow_style.set_corner_radius_all(0)
		shadow_card.add_theme_stylebox_override("panel", shadow_style)
		equipment_grid.add_child(shadow_card)
		var shadow_content := CenterContainer.new()
		shadow_content.set_anchors_preset(Control.PRESET_FULL_RECT)
		shadow_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow_card.add_child(shadow_content)
		var shadow_mark := Label.new()
		shadow_mark.text = "◆"
		shadow_mark.add_theme_font_size_override("font_size", 29)
		shadow_mark.add_theme_color_override("font_color", Color(0.20, 0.23, 0.23, 0.72))
		shadow_content.add_child(shadow_mark)
	var empty_warehouse := Control.new()
	empty_warehouse.size_flags_vertical = Control.SIZE_EXPAND_FILL
	warehouse_box.add_child(empty_warehouse)
	var warehouse_footer := Label.new()
	warehouse_footer.text = "消耗道具仍在关卡内拾取；悬停装备格查看详情"
	warehouse_footer.add_theme_font_size_override("font_size", 11)
	warehouse_footer.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	warehouse_box.add_child(warehouse_footer)

	root.add_child(_menu_button("关闭", UiTheme.COL_CYAN, false, func(): _pop_modal(layer)))
	layer.add_child(warehouse_tooltip)

func _show_menu() -> void:
	# 主菜单展示最近档案；读取仅用于刷新界面，不改变存档。
	if SaveManager.has_any_save():
		if not SaveManager.has_save():
			SaveManager.select_latest_slot()
		if SaveManager.load_run():
			GameState.run_state = GameState.RunState.MENU
	if GameState.tutorial_active:
		_abort_tutorial()
	if menu_layer != null and is_instance_valid(menu_layer):
		_pop_modal(menu_layer)
	menu_layer = CanvasLayer.new()
	_push_modal(menu_layer)
	_build_menu_background(menu_layer, true)

	var gear := GearButton.new()
	gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -72.0
	gear.offset_top = 20.0
	gear.offset_right = -20.0
	gear.offset_bottom = 72.0
	gear.pressed.connect(func(): SettingsUi.open(self))
	menu_layer.add_child(gear)

	var title_zone := VBoxContainer.new()
	title_zone.anchor_left = 0.5
	title_zone.anchor_right = 0.5
	title_zone.anchor_top = 0.37
	title_zone.anchor_bottom = 0.37
	title_zone.offset_left = -430.0
	title_zone.offset_right = 430.0
	title_zone.offset_top = -125.0
	title_zone.offset_bottom = 125.0
	title_zone.alignment = BoxContainer.ALIGNMENT_CENTER
	title_zone.add_theme_constant_override("separation", 5)
	title_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(title_zone)

	var overline := Label.new()
	overline.text = "夜 间 教 学 楼　·　校 规 第 0 条"
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overline.add_theme_font_size_override("font_size", 14)
	overline.add_theme_color_override("font_color", Color(0.66, 0.76, 0.66))
	title_zone.add_child(overline)

	var title := Label.new()
	title.text = "卷狗\n必须死"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(0.96, 0.93, 0.83))
	title.add_theme_color_override("font_outline_color", Color(0.035, 0.045, 0.035, 0.95))
	title.add_theme_constant_override("outline_size", 7)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.78))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 6)
	title.add_theme_constant_override("line_spacing", -10)
	title_zone.add_child(title)

	var motto := Label.new()
	motto.text = "躲开视线　·　找到座位　·　完成学习"
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	motto.add_theme_font_size_override("font_size", 17)
	motto.add_theme_color_override("font_color", Color(0.82, 0.82, 0.74))
	title_zone.add_child(motto)

	var has_save := SaveManager.has_any_save()
	var action_dock := VBoxContainer.new()
	action_dock.anchor_left = 0.5
	action_dock.anchor_right = 0.5
	action_dock.anchor_top = 1.0
	action_dock.anchor_bottom = 1.0
	action_dock.offset_left = -470.0
	action_dock.offset_right = 470.0
	action_dock.offset_top = -154.0
	action_dock.offset_bottom = -14.0
	action_dock.alignment = BoxContainer.ALIGNMENT_END
	action_dock.add_theme_constant_override("separation", 8)
	menu_layer.add_child(action_dock)

	var primary_center := CenterContainer.new()
	primary_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_dock.add_child(primary_center)
	var primary_row := HBoxContainer.new()
	primary_row.custom_minimum_size.x = 680.0
	primary_row.add_theme_constant_override("separation", 16)
	primary_center.add_child(primary_row)

	var primary_buttons: Array[Button] = []
	if has_save:
		var continue_btn := _menu_button("继续游戏", UiTheme.COL_GOLD, true, func():
			if _ensure_active_profile() and SaveManager.load_run():
				_pop_modal(menu_layer)
				menu_layer = null
				GameState.run_state = GameState.RunState.EXPLORING
				_setup_level()
				hud.toast("已读取档案 %d · 第 %d 层" % [SaveManager.active_slot, GameState.level]))
		continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		continue_btn.custom_minimum_size.y = 68.0
		continue_btn.add_theme_font_size_override("font_size", 22)
		primary_row.add_child(continue_btn)
		primary_buttons.append(continue_btn)
	else:
		var start_btn := _menu_button("开始游戏", UiTheme.COL_GOLD, true, func(): _show_archives(true))
		start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start_btn.custom_minimum_size.y = 68.0
		start_btn.add_theme_font_size_override("font_size", 22)
		primary_row.add_child(start_btn)
		primary_buttons.append(start_btn)

	var chapter_btn := _menu_button("章节地图", UiTheme.COL_CYAN, false, func():
		if not _ensure_active_profile():
			hud.toast("先建立一份档案")
			_show_archives(true)
			return
		_show_level_select())
	chapter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_btn.custom_minimum_size.y = 68.0
	chapter_btn.add_theme_font_size_override("font_size", 21)
	primary_row.add_child(chapter_btn)
	primary_buttons.append(chapter_btn)

	var utility_row := HBoxContainer.new()
	utility_row.alignment = BoxContainer.ALIGNMENT_CENTER
	utility_row.add_theme_constant_override("separation", 3)
	action_dock.add_child(utility_row)
	utility_row.add_child(_menu_link_button("星星商店", func():
		if not _ensure_active_profile():
			hud.toast("先建立一份档案")
			_show_archives(true)
			return
		_show_shop()))
	utility_row.add_child(_menu_link_button("背包 / 装备", func(): _show_inventory()))
	utility_row.add_child(_menu_link_button("档案管理", func(): _show_archives(false)))
	utility_row.add_child(_menu_link_button("图鉴回看", func(): _show_archive_menu()))
	if DevMode.enabled and DevMode.import_bank:
		utility_row.add_child(_menu_link_button("导入题库", func(): _import_bank()))
	utility_row.add_child(_menu_link_button("退出", func(): get_tree().quit(), Color(0.70, 0.43, 0.40)))

	# 片名先落下，随后主操作轻微浮现；不在文字/按钮上播放闪电。
	title_zone.modulate.a = 0.0
	var title_tween := create_tween()
	title_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	title_tween.tween_property(title_zone, "modulate:a", 1.0, 0.55)
	title.scale = Vector2(0.94, 0.94)
	title.pivot_offset = Vector2(430.0, 95.0)
	title_tween.parallel().tween_property(title, "scale", Vector2.ONE, 0.5)
	for i in primary_buttons.size():
		var button: Button = primary_buttons[i]
		button.modulate.a = 0.0
		var bt := create_tween()
		bt.tween_interval(0.16 + 0.10 * i)
		bt.tween_property(button, "modulate:a", 1.0, 0.2)

	menu_music_label = Label.new()
	menu_music_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	menu_music_label.offset_left = 20.0
	menu_music_label.offset_top = -28.0
	menu_music_label.offset_right = 500.0
	menu_music_label.offset_bottom = -8.0
	menu_music_label.add_theme_font_size_override("font_size", 11)
	menu_music_label.add_theme_color_override("font_color", Color(0.68, 0.72, 0.66, 0.78))
	menu_music_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_music_label.text = _menu_info_text()
	menu_layer.add_child(menu_music_label)


## C1/C8：菜单左下角信息条 = 版本号 + 正在播放的 BGM。
func _menu_info_text() -> String:
	var ver := String(ProjectSettings.get_setting("application/config/version", "0.9.0"))
	var out := "v" + ver
	var credit := AudioManager.current_track_credit()
	if not credit.is_empty():
		out += "　　" + credit
	return out

func _show_level_select(p_world: int = 0) -> void:
	# 世界分页：第一层 1~5F（学校） / 第二层 6~10F（地牢）。
	# p_world = 0 表示自动（第二层已解锁就直接显示第二层）。
	var world: int = p_world
	if world <= 0:
		world = 3 if _world_unlocked(3) else (2 if _world_unlocked(2) else 1)
	world = clampi(world, 1, 3)
	var lv_first: int = 1
	if world == 2:
		lv_first = 6
	elif world == 3:
		lv_first = 11
	var lv_last: int = GameState.last_level_of_world(lv_first)

	var layer := CanvasLayer.new()
	_push_modal(layer)
	_build_menu_background(layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply(center)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(
		UiTheme.get_button_color(world - 1), Color(0.035, 0.035, 0.048, 0.97), 3))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "章节地图"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	title.add_theme_color_override("font_outline_color", Color(0.36, 0.08, 0.22, 1.0))
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# 世界页签：第一层 / 第二层。未解锁的第二层显示灰色，点了给提示。
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	vbox.add_child(tabs)
	for w in [1, 2, 3]:
		var open: bool = _world_unlocked(w)
		var accent := UiTheme.get_button_color(0 if w == 1 else (2 if w == 2 else 5))
		var first_lv: int = 1 if w == 1 else (6 if w == 2 else 11)
		var last_lv: int = GameState.last_level_of_world(first_lv)
		var cleared_count := 0
		var world_stars := 0
		for lv in range(first_lv, last_lv + 1):
			var b: int = GameState.star_best(lv)
			world_stars += b
			if b > 0 or lv < GameState.max_cleared_level:
				cleared_count += 1

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(214, 88)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := UiTheme.panel_style(accent if open else Color(0.35, 0.33, 0.42), Color(0.10, 0.08, 0.14, 0.98), 2)
		if w == world and open:
			sb.border_width_bottom = 5
			sb.shadow_size = 3
		card.add_theme_stylebox_override("panel", sb)
		tabs.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)

		var name_lbl := Label.new()
		name_lbl.text = String(GameState.WORLD_NAMES.get(w, "第 %d 层" % w))
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", accent if open else UiTheme.COL_TEXT_DIM)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(name_lbl)

		var status_lbl := Label.new()
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_lbl.add_theme_font_size_override("font_size", 12)
		if open:
			status_lbl.text = "%d/%d 层已通关 · ★%d%s" % [
				cleared_count, last_lv - first_lv + 1, world_stars,
				" · 当前" if w == world else ""]
			status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		else:
			status_lbl.text = "锁 · 未解锁\n通关第 %d 层后开放" % (first_lv - 1)
			status_lbl.add_theme_color_override("font_color", Color(0.62, 0.50, 0.44))
		cv.add_child(status_lbl)

		var hit := Button.new()
		hit.flat = true
		hit.text = ""
		hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.pressed.connect(func():
			if w == world:
				return
			AudioManager.kick()
			if not _world_unlocked(w):
				hud.toast("通关第 %d 层的最后一层后解锁下一层" % (w - 1))
				return
			_pop_modal(layer)
			_show_level_select(w))
		card.add_child(hit)

	var tip := Label.new()
	tip.text = "通关第 n 层永久解锁第 n+1 层"
	if DevMode.enabled and DevMode.unlock_all_levels:
		tip.text += "（开发者版全开）"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
	tip.add_theme_font_size_override("font_size", 12)
	vbox.add_child(tip)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 370)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	var building := PanelContainer.new()
	building.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var building_style := UiTheme.panel_style(
		UiTheme.get_button_color(world - 1), Color(0.025, 0.032, 0.038, 0.96), 3)
	building_style.content_margin_left = 10
	building_style.content_margin_right = 10
	building_style.content_margin_top = 10
	building_style.content_margin_bottom = 10
	building.add_theme_stylebox_override("panel", building_style)
	scroll.add_child(building)
	var building_column := VBoxContainer.new()
	building_column.add_theme_constant_override("separation", 7)
	building.add_child(building_column)
	var building_sign := Label.new()
	building_sign.text = "▰  %s  /  楼层剖面  ▰" % String(GameState.WORLD_NAMES.get(world, "教学楼"))
	building_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	building_sign.add_theme_font_size_override("font_size", 13)
	building_sign.add_theme_color_override("font_color", UiTheme.get_button_color(world - 1))
	building_column.add_child(building_sign)
	var floors := Control.new()
	floors.custom_minimum_size = Vector2(700, 340)
	floors.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	building_column.add_child(floors)
	# 教学楼剖面：屋檐、楼层横梁、教室窗格和首层入口，让路径围绕校园建筑盘旋。
	var building_shadow := ColorRect.new()
	building_shadow.color = Color(0.0, 0.0, 0.0, 0.48)
	building_shadow.position = Vector2(265, 23)
	building_shadow.size = Vector2(155, 312)
	building_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(building_shadow)
	var school_facade := ColorRect.new()
	school_facade.color = Color(0.23, 0.29, 0.25, 0.98)
	school_facade.position = Vector2(258, 16)
	school_facade.size = Vector2(155, 318)
	school_facade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(school_facade)
	var roof := ColorRect.new()
	roof.color = Color(0.43, 0.35, 0.27, 1.0)
	roof.position = Vector2(246, 10)
	roof.size = Vector2(179, 12)
	roof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(roof)
	var roof_edge := ColorRect.new()
	roof_edge.color = UiTheme.get_button_color(world - 1)
	roof_edge.position = Vector2(246, 20)
	roof_edge.size = Vector2(179, 3)
	roof_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(roof_edge)
	var facade_sign := Label.new()
	facade_sign.text = "教  学  楼"
	facade_sign.position = Vector2(285, 25)
	facade_sign.size = Vector2(100, 22)
	facade_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	facade_sign.add_theme_font_size_override("font_size", 12)
	facade_sign.add_theme_color_override("font_color", Color(0.86, 0.78, 0.56))
	facade_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(facade_sign)
	var floor_count := lv_last - lv_first + 1
	for floor_index in floor_count:
		var beam := ColorRect.new()
		beam.color = Color(0.54, 0.56, 0.45, 0.72)
		beam.position = Vector2(258, 54 + float(floor_index) * 58)
		beam.size = Vector2(155, 4)
		beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		floors.add_child(beam)
		for window_x in [270.0, 365.0]:
			var window_frame := ColorRect.new()
			window_frame.color = Color(0.12, 0.17, 0.17, 1.0)
			window_frame.position = Vector2(window_x, 64 + float(floor_index) * 58)
			window_frame.size = Vector2(38, 25)
			window_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			floors.add_child(window_frame)
			var window_light := ColorRect.new()
			window_light.color = Color(0.66, 0.65, 0.43, 0.62) if floor_index % 2 == 0 else Color(0.31, 0.42, 0.40, 0.8)
			window_light.position = window_frame.position + Vector2(3, 3)
			window_light.size = Vector2(32, 19)
			window_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
			floors.add_child(window_light)
	var entrance := ColorRect.new()
	entrance.color = Color(0.10, 0.15, 0.15, 1.0)
	entrance.position = Vector2(316, 276)
	entrance.size = Vector2(42, 58)
	entrance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(entrance)
	var entrance_light := ColorRect.new()
	entrance_light.color = Color(0.68, 0.57, 0.31, 0.65)
	entrance_light.position = Vector2(321, 281)
	entrance_light.size = Vector2(32, 24)
	entrance_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floors.add_child(entrance_light)

	# 螺旋楼梯围绕教学楼外墙盘旋上升。
	var spiral_points := PackedVector2Array()
	for step in range(floor_count - 1):
		for sample in 8:
			var progress := float(sample) / 8.0
			var turn := float(step) + progress
			var angle := -PI * 0.5 + turn * PI * 0.5
			spiral_points.append(Vector2(
				340.0 + cos(angle) * 155.0,
				52.0 + turn * 58.0))
	var last_angle := -PI * 0.5 + float(floor_count - 1) * PI * 0.5
	spiral_points.append(Vector2(
		340.0 + cos(last_angle) * 155.0,
		52.0 + float(floor_count - 1) * 58.0))
	if spiral_points.size() >= 2:
		var stair := Line2D.new()
		stair.points = spiral_points
		stair.width = 7.0
		stair.default_color = Color(0.60, 0.68, 0.61, 0.72)
		floors.add_child(stair)
		var stair_highlight := Line2D.new()
		stair_highlight.points = spiral_points
		stair_highlight.width = 2.0
		stair_highlight.default_color = UiTheme.get_button_color(world - 1).lightened(0.12)
		floors.add_child(stair_highlight)
	var card_nodes: Array[Control] = []
	var focus_row: Control = null
	var focus_btn: Button = null
	var main_lv: int = clampi(GameState.max_cleared_level, lv_first, lv_last)

	# 小楼层牌放在教学楼立面内并与楼层横梁对齐，外侧路线负责表现螺旋爬升。
	for lv in range(lv_last, lv_first - 1, -1):
		var floor_step := lv_last - lv
		var row_center_x := 315.0 if floor_step % 2 == 0 else 365.0
		var row_center_y := 52.0 + float(floor_step) * 58.0
		var accent := UiTheme.get_button_color(lv - 1)
		var unlocked: bool = GameState.is_level_unlocked(lv)
		var best: int = GameState.star_best(lv)
		var cleared: bool = best > 0 or lv < GameState.max_cleared_level

		var row := Control.new()
		row.custom_minimum_size = Vector2(350, 64)
		row.size = Vector2(350, 64)
		row.position = Vector2(row_center_x - 175.0, row_center_y - 32.0)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_to_group("level_markers")
		row.set_meta("level", lv)
		floors.add_child(row)

		var compact := PanelContainer.new()
		compact.position = Vector2(145, 6)
		compact.size = Vector2(60, 52)
		compact.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var compact_sb := UiTheme.panel_style(
			accent if unlocked else Color(0.35, 0.33, 0.42),
			Color(0.11, 0.08, 0.19, 0.98), 2)
		if lv == main_lv and unlocked:
			compact_sb.border_width_left = 5
		compact.add_theme_stylebox_override("panel", compact_sb)
		row.add_child(compact)
		var compact_content := VBoxContainer.new()
		compact_content.alignment = BoxContainer.ALIGNMENT_CENTER
		compact_content.add_theme_constant_override("separation", 0)
		compact_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		compact.add_child(compact_content)
		var compact_floor := Label.new()
		compact_floor.text = "%dF" % lv
		compact_floor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		compact_floor.add_theme_font_size_override("font_size", 18)
		compact_floor.add_theme_color_override("font_color", accent if unlocked else UiTheme.COL_TEXT_DIM)
		compact_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		compact_content.add_child(compact_floor)
		var compact_stars := Label.new()
		compact_stars.text = "★".repeat(best) if unlocked else "锁"
		compact_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		compact_stars.add_theme_font_size_override("font_size", 10)
		compact_stars.add_theme_color_override("font_color", UiTheme.COL_GOLD if unlocked else UiTheme.COL_TEXT_DIM)
		compact_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		compact_content.add_child(compact_stars)

		var detail := PanelContainer.new()
		detail.size = Vector2(350, 64)
		detail.visible = false
		row.set_meta("detail_panel", detail)
		row.set_meta("compact_icon", compact)
		var row_sb := UiTheme.panel_style(accent if unlocked else Color(0.35, 0.33, 0.42), Color(0.11, 0.08, 0.19, 0.98), 2)
		row_sb.content_margin_left = 12
		row_sb.content_margin_right = 12
		row_sb.content_margin_top = 8
		row_sb.content_margin_bottom = 8
		if lv == main_lv and unlocked:
			row_sb.border_width_left = 6
		detail.add_theme_stylebox_override("panel", row_sb)
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(detail)
		card_nodes.append(row)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		detail.add_child(h)

		var lv_label := Label.new()
		lv_label.text = "%dF" % lv
		lv_label.custom_minimum_size = Vector2(54, 0)
		lv_label.add_theme_font_size_override("font_size", 24)
		lv_label.add_theme_color_override("font_color", accent if unlocked else UiTheme.COL_TEXT_DIM)
		lv_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lv_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(lv_label)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(info)

		var status_text := "未解锁"
		var status_col := UiTheme.COL_TEXT_DIM
		if unlocked:
			if lv == main_lv:
				status_text = "主线 · " + ("已通关" if cleared else "当前楼层")
				status_col = accent
			elif cleared:
				status_text = "已通关"
				status_col = UiTheme.COL_GREEN
			else:
				status_text = "待通关"
				status_col = UiTheme.COL_TEXT
		var status := Label.new()
		status.text = status_text
		status.add_theme_font_size_override("font_size", 15)
		status.add_theme_color_override("font_color", status_col)
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(status)

		var best_info: Dictionary = GameState.level_best_of(lv)
		var best_text := "尚无成绩"
		if not best_info.is_empty():
			best_text = "最佳 %s · %.0f 分" % [
				_format_time(float(best_info.get("time", 0.0))), float(best_info.get("score", 0.0))]
		elif not unlocked:
			best_text = "通关上一层后开放"
		var best_label := Label.new()
		best_label.text = best_text
		best_label.add_theme_font_size_override("font_size", 11)
		best_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		best_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(best_label)

		var star_label := Label.new()
		if unlocked:
			star_label.text = "★".repeat(best) + "☆".repeat(3 - best)
			star_label.add_theme_color_override("font_color", UiTheme.COL_GOLD)
		else:
			star_label.text = "锁"
			star_label.add_theme_color_override("font_color", UiTheme.COL_TEXT_DIM)
		star_label.add_theme_font_size_override("font_size", 18)
		star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		star_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(star_label)

		var hit := Button.new()
		hit.flat = true
		hit.text = ""
		hit.position = compact.position
		hit.custom_minimum_size = Vector2(compact.size.x, compact.get_combined_minimum_size().y)
		hit.size = hit.custom_minimum_size
		hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.focus_mode = Control.FOCUS_ALL
		row.set_meta("hit_button", hit)
		hit.pressed.connect(func():
			if unlocked:
				_on_level_card_pressed(lv)
			else:
				hud.toast("通关上一层后解锁这一层")
		)
		hit.focus_entered.connect(func(): _expand_level_marker(row, detail, compact))
		hit.focus_exited.connect(func():
			if not hit.get_global_rect().has_point(get_global_mouse_position()):
				_collapse_level_marker(row, detail, compact)
		)
		hit.mouse_entered.connect(func(): _expand_level_marker(row, detail, compact))
		hit.mouse_exited.connect(func():
			if not hit.has_focus():
				_collapse_level_marker(row, detail, compact)
		)
		row.add_child(hit)
		if not unlocked:
			row.modulate = Color(0.72, 0.70, 0.80, 0.85)
		if lv == main_lv and unlocked:
			focus_row = row
			focus_btn = hit

	vbox.add_child(HSeparator.new())
	var back := _menu_button("返回", UiTheme.COL_CYAN, false, func(): _pop_modal(layer))
	vbox.add_child(back)

	panel.modulate.a = 0.0
	var pt := create_tween()
	pt.tween_property(panel, "modulate:a", 1.0, 0.22)
	for i in card_nodes.size():
		var c: Control = card_nodes[i]
		c.modulate.a = 0.0
		var ct := create_tween()
		ct.tween_interval(0.03 * i)
		ct.tween_property(c, "modulate:a", 1.0, 0.14)
	if focus_row != null:
		scroll.call_deferred("ensure_control_visible", focus_row)
	if focus_btn != null:
		focus_btn.call_deferred("grab_focus")

	_spawn_menu_lightning(layer)

func _expand_level_marker(marker: Control, detail: Control, compact: Control) -> void:
	if not is_instance_valid(marker) or not is_instance_valid(detail) or not is_instance_valid(compact):
		return
	for other in get_tree().get_nodes_in_group("level_markers"):
		if other == marker or not is_instance_valid(other):
			continue
		if other.has_meta("detail_panel") and other.has_meta("compact_icon"):
			_collapse_level_marker(other, other.get_meta("detail_panel"), other.get_meta("compact_icon"))
	compact.visible = false
	detail.visible = true
	detail.pivot_offset = detail.size * 0.5
	detail.scale = Vector2(0.82, 0.82)
	detail.modulate.a = 0.0
	var tw := marker.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(detail, "scale", Vector2.ONE, 0.16)
	tw.parallel().tween_property(detail, "modulate:a", 1.0, 0.12)

func _collapse_level_marker(marker: Control, detail: Control, compact: Control) -> void:
	if not is_instance_valid(marker) or not is_instance_valid(detail) or not is_instance_valid(compact):
		return
	detail.visible = false
	detail.scale = Vector2.ONE
	detail.modulate.a = 1.0
	compact.visible = true

## 世界层是否已解锁：第一层永远开；第二层要 5F 通关（max_cleared_level >= 6）或开发者版全开。
func _world_unlocked(p_world: int) -> bool:
	if p_world <= 1:
		return true
	if DevMode.enabled and DevMode.unlock_all_levels:
		return true
	var first: int = 6 if p_world == 2 else 11
	return GameState.max_cleared_level >= first

func _on_level_card_pressed(lv: int) -> void:
	AudioManager.kick()
	var practice: bool = lv < GameState.max_cleared_level or GameState.star_best(lv) > 0
	_close_all_modals()
	menu_layer = null
	_start_level(lv, practice)
	# 关卡里不再弹任何「系统/广播」弹窗（操作说明只在新手关，剧情提示也不打断节奏）
	# 文本仍在 scripts/dialogue_db.gd，想改成 toast 随时可以接回来

func show_dialogue(data: DialogueData, pause_game := true) -> Control:
	if data == null or data.lines.is_empty():
		return null
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_push_modal(layer)
	var ui: Control = load("res://scripts/dialogue_ui.gd").new()
	layer.add_child(ui)
	if pause_game:
		_dialogue_prev_paused = get_tree().paused
		get_tree().paused = true
	ui.finished.connect(func():
		if pause_game:
			get_tree().paused = _dialogue_prev_paused
		_pop_modal(layer)
	)
	ui.start(data)
	return ui

func _maybe_show_level_dialogue(level: int) -> void:
	## 关卡剧情提示：正式关现在已经不自动调用（见 _on_level_card_pressed）。
	## 文本仍保留在 DialogueDb.level_tip()，以后想改成 toast / 图鉴可以接回来。
	var key := "dlg_lv_%d" % level
	if bool(GameState.story_flags.get(key, false)):
		return
	var data := DialogueDb.level_tip(level)
	if data == null:
		return
	GameState.story_flags[key] = true
	show_dialogue(data)

func _build_menu_background(layer: CanvasLayer, immersive := false) -> void:
	if immersive:
		var scene_bg := TextureRect.new()
		scene_bg.texture = load("res://art/cutscene/intro_classroom.png")
		scene_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scene_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		scene_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		scene_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		scene_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(scene_bg)

		var tint := ColorRect.new()
		tint.color = Color(0.025, 0.055, 0.043, 0.58)
		if GameState.world == 2:
			tint.color = Color(0.045, 0.035, 0.075, 0.64)
		elif GameState.world == 3:
			tint.color = Color(0.085, 0.025, 0.022, 0.66)
		tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(tint)

		var bottom_gradient := Gradient.new()
		bottom_gradient.colors = PackedColorArray([
			Color(0.01, 0.018, 0.016, 0.0),
			Color(0.008, 0.014, 0.012, 0.86),
		])
		bottom_gradient.offsets = PackedFloat32Array([0.0, 1.0])
		var gradient_texture := GradientTexture2D.new()
		gradient_texture.gradient = bottom_gradient
		gradient_texture.fill_from = Vector2(0.5, 0.0)
		gradient_texture.fill_to = Vector2(0.5, 1.0)
		var lower_shade := TextureRect.new()
		lower_shade.texture = gradient_texture
		lower_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lower_shade.stretch_mode = TextureRect.STRETCH_SCALE
		lower_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lower_shade.offset_top = -250.0
		lower_shade.offset_bottom = 0.0
		lower_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(lower_shade)
		return

	# 主菜单背景跟随最近档案的世界：学校灰绿 / 地牢紫蓝 / 地狱红橙。
	var bg_col := UiTheme.COL_BG
	var horror_colors = [
		UiTheme.COL_ACCENT,   # 灰绿
		UiTheme.COL_PURPLE,   # 暗紫
		UiTheme.COL_ORANGE,   # 昏黄
		UiTheme.COL_GREEN,    # 病态绿
		UiTheme.COL_BLUE,     # 暗冷蓝
	]
	match GameState.world:
		2:
			bg_col = Color(0.10, 0.08, 0.13)
			horror_colors = [UiTheme.COL_PURPLE, UiTheme.COL_BLUE, UiTheme.COL_RED, UiTheme.COL_GREEN]
		3:
			bg_col = Color(0.14, 0.07, 0.06)
			horror_colors = [UiTheme.COL_RED, UiTheme.COL_ORANGE, UiTheme.COL_PURPLE, UiTheme.COL_GOLD]
	var bg := ColorRect.new()
	bg.color = bg_col
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)

	var vs: Vector2 = get_viewport().get_visible_rect().size
	
	# 诡异的漂浮雾气
	for i in 7:
		var blob := ColorRect.new()
		var col = horror_colors[i % horror_colors.size()]
		blob.color = Color(col, 0.075)  # 淡但可辨，营造诡异气氛
		blob.size = Vector2(randf_range(150, 350), randf_range(100, 220))
		blob.position = Vector2(randf_range(-80, vs.x), randf_range(-80, vs.y))
		blob.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(blob)
		var start := blob.position
		var tw := blob.create_tween().set_loops()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(blob, "position", start + Vector2(randf_range(-30, 30), randf_range(-20, 20)), randf_range(5, 9))
		tw.tween_property(blob, "position", start, randf_range(5, 9))

	# 偶发的诡异粒子（像素雪/尘埃）
	for i in 25:
		var px := ColorRect.new()
		var col = horror_colors[i % horror_colors.size()]
		col.a = randf_range(0.2, 0.6)  # 很淡的粒子
		px.color = col
		px.size = Vector2.ONE * randf_range(2, 5)
		px.position = Vector2(randf_range(0, vs.x), randf_range(0, vs.y))
		px.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(px)
		var start := px.position
		var dur := randf_range(6, 14)
		var tw := px.create_tween().set_loops()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(px, "position", start + Vector2(randf_range(-24, 24), -randf_range(100, 280)), dur)
		tw.tween_property(px, "position", start, 0.01)

	# 电视雪花效果（诡异感）
	var y := 0
	while y < int(vs.y):
		var line := ColorRect.new()
		line.color = Color(0.0, 0.0, 0.0, 0.08)
		line.position = Vector2(0, y)
		line.size = Vector2(vs.x, 1)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(line)
		y += 8

func _spawn_menu_lightning(parent: Node) -> void:
	var fx := Control.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fx)
	if parent is Node:
		parent.set_meta("lightning_fx", fx)
	_spawn_random_lightning(fx, get_viewport().get_visible_rect().size)

func _spawn_random_lightning(layer: Node, viewport_size: Vector2) -> void:
	var lightning_loop = func() -> void:
		while is_instance_valid(layer):
			await get_tree().create_timer(randf_range(1.2, 3.0)).timeout
			if not is_instance_valid(layer):
				return
			_draw_branching_lightning(layer, viewport_size)

	create_tween().tween_callback(lightning_loop)

func _draw_branching_lightning(layer: Node, viewport_size: Vector2) -> void:
	if not is_instance_valid(layer):
		return
	var made: Array[Node] = []
	# 闪电起点（顶部随机）
	var start_x = randf_range(viewport_size.x * 0.15, viewport_size.x * 0.85)
	var start_y = -50.0
	var end_y = randf_range(viewport_size.y * 0.45, viewport_size.y * 0.95)
	
	# 全屏白闪（只做轻微曝光，不洗白 UI）
	var flash := ColorRect.new()
	flash.color = Color(0.80, 0.90, 1.0, 0.11)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	made.append(flash)
	
	# 绘制主闪电路径（曲折）
	var segments: Array[Vector2] = []
	_generate_lightning_path(Vector2(start_x, start_y), Vector2(start_x + randf_range(-70, 70), end_y), segments, 0, 7)
	
	# 画主闪电
	for i in range(segments.size() - 1):
		# 外光晕
		var glow := Line2D.new()
		glow.add_point(segments[i])
		glow.add_point(segments[i + 1])
		glow.width = 14.0
		glow.default_color = Color(0.42, 0.60, 1.0, 0.16)
		layer.add_child(glow)
		made.append(glow)

		var line := Line2D.new()
		line.add_point(segments[i])
		line.add_point(segments[i + 1])
		line.width = 4.5
		line.default_color = Color(0.78, 0.90, 1.0, 0.96)
		layer.add_child(line)
		made.append(line)

		# 纯白内核
		var core := Line2D.new()
		core.add_point(segments[i])
		core.add_point(segments[i + 1])
		core.width = 2.2
		core.default_color = Color(1.0, 1.0, 1.0, 1.0)
		layer.add_child(core)
		made.append(core)
	
	# 随机分叉（4-6条，每条再带小分叉）
	var branch_count = randi_range(4, 6)
	for b in range(branch_count):
		var branch_start_idx = randi_range(0, maxi(0, segments.size() - 2))
		var branch_start = segments[branch_start_idx]
		var branch_angle = randf_range(-0.85, 0.85)
		var branch_direction = (segments[branch_start_idx + 1] - branch_start).normalized()
		var rotated = branch_direction.rotated(branch_angle)
		var branch_end = branch_start + rotated * randf_range(60.0, 200.0)
		
		var branch_segments: Array[Vector2] = []
		_generate_lightning_path(branch_start, branch_end, branch_segments, 0, 3)
		
		for i in range(branch_segments.size() - 1):
			var line := Line2D.new()
			line.add_point(branch_segments[i])
			line.add_point(branch_segments[i + 1])
			line.width = 2.2
			line.default_color = Color(0.72, 0.86, 1.0, 0.75)
			layer.add_child(line)
			made.append(line)

		# 二级小分叉
		if randf() < 0.6 and branch_segments.size() > 2:
			var si = randi_range(0, branch_segments.size() - 2)
			var s0 = branch_segments[si]
			var dir = (branch_segments[si + 1] - s0).normalized().rotated(randf_range(-0.9, 0.9))
			var sub_end = s0 + dir * randf_range(25.0, 70.0)
			var sub_seg: Array[Vector2] = []
			_generate_lightning_path(s0, sub_end, sub_seg, 0, 2)
			for i in range(sub_seg.size() - 1):
				var sub := Line2D.new()
				sub.add_point(sub_seg[i])
				sub.add_point(sub_seg[i + 1])
				sub.width = 1.4
				sub.default_color = Color(0.65, 0.8, 1.0, 0.55)
				layer.add_child(sub)
				made.append(sub)
	
	# 真实闪电式的多次闪烁
	flash.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(0.06)
	tween.tween_callback(func(): _flash_alpha(flash, 0.0))
	tween.tween_interval(0.04)
	tween.tween_callback(func(): _flash_alpha(flash, 0.75))
	tween.tween_interval(0.05)
	tween.tween_callback(func(): _flash_alpha(flash, 0.0))
	tween.tween_interval(0.06)
	tween.tween_callback(func(): _flash_alpha(flash, 0.45))
	tween.tween_interval(0.04)
	tween.tween_callback(func(): _flash_alpha(flash, 0.0))
	tween.tween_interval(0.5)
	await tween.finished
	for n in made:
		if is_instance_valid(n):
			n.queue_free()

func _flash_alpha(rect: ColorRect, a: float) -> void:
	if is_instance_valid(rect):
		rect.modulate.a = a

func _generate_lightning_path(start: Vector2, end: Vector2, segments: Array[Vector2], depth: int, max_depth: int) -> void:
	if depth > max_depth:
		segments.append(end)
		return
	
	segments.append(start)
	
	# 中点加随机偏移（曲折感）
	var mid = (start + end) * 0.5
	var offset_distance = (end - start).length() * 0.22
	var random_offset = Vector2(randf_range(-offset_distance, offset_distance), randf_range(-offset_distance * 0.45, offset_distance * 0.45))
	var mid_point = mid + random_offset
	
	_generate_lightning_path(start, mid_point, segments, depth + 1, max_depth)
	_generate_lightning_path(mid_point, end, segments, depth + 1, max_depth)

func _menu_button(label: String, accent: Color, big: bool, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 60 if big else 50)
	b.add_theme_font_size_override("font_size", 24)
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
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func():
		b.text = "▶  " + label
		var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.12))
	b.mouse_exited.connect(func():
		b.text = label
		var tw := b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12))
	return b

func _menu_link_button(label: String, on_press: Callable, color: Color = UiTheme.COL_TEXT_DIM) -> Button:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", UiTheme.COL_GOLD)
	b.add_theme_color_override("font_pressed_color", UiTheme.COL_TEXT)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(on_press)
	return b
