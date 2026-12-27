extends Node2D

const SCHOOL_PAPER_STACK := preload("res://art/furniture/school_paper_stack.png")
const SCHOOL_PEN_HOLDER := preload("res://art/furniture/school_pen_holder.png")

var player: Node2D
var map: Node2D
var kind := "desk"
var efficiency := 1.0
var room_index := -1
var room_type := ""
var desk_detail := 0
var occupied := false
var prompt_text := ""
var _pulse := 0.0
var _pulse_t := 0.0

func _ready() -> void:
	add_to_group("interactables")
	set_process(true)

func _process(delta: float) -> void:
	# B14：暗场可读性——课桌描边缓慢呼吸，约 10Hz 重绘
	_pulse_t += delta
	var p := 0.5 + 0.5 * sin(_pulse_t * 2.2)
	if absf(p - _pulse) > 0.06:
		_pulse = p
		queue_redraw()

func setup_desk(pos: Vector2, eff: float, room: int, p_room_type: String = "") -> void:
	kind = "desk"
	efficiency = eff
	room_index = room
	room_type = p_room_type
	var gx := int(round(pos.x / 20.0))
	var gy := int(round(pos.y / 20.0))
	desk_detail = absi(gx * 31 + gy * 17 + room * 13) % 6
	position = pos
	prompt_text = "按 F 学习（效率 %.1f）" % eff

func get_prompt() -> String:
	return prompt_text

func interact(player_node: Node2D) -> void:
	if kind == "desk":
		player_node.set_meta("studying_at", self)
		player_node.set_meta("study_efficiency", efficiency)

func _draw() -> void:
	if kind != "desk":
		return
	# B14：一圈低对比呼吸描边，暗场里也能认出是交互物
	var glow_a := 0.10 + 0.16 * _pulse
	draw_rect(Rect2(-22.0, -12.0, 44.0, 19.0), Color(1.0, 0.92, 0.62, glow_a), false, 3.0)
	draw_rect(Rect2(-21.0, -11.0, 42.0, 17.0), Color(1.0, 1.0, 0.92, glow_a * 0.45), false, 1.0)
	draw_rect(Rect2(-19.0, -7.0, 38.0, 18.0), Color(0.0, 0.0, 0.0, 0.12))
	draw_rect(Rect2(-7.0, 1.0, 14.0, 9.0), Color(0.26, 0.47, 0.74))
	draw_rect(Rect2(-7.0, 1.0, 14.0, 9.0), Color(0.15, 0.29, 0.49), false, 1.5)
	draw_rect(Rect2(-5.0, 3.0, 10.0, 4.0), Color(0.42, 0.62, 0.86))
	draw_rect(Rect2(-20.0, -10.0, 40.0, 15.0), Color(0.79, 0.56, 0.31))
	draw_rect(Rect2(-18.0, -8.0, 36.0, 11.0), Color(0.88, 0.65, 0.38))
	draw_rect(Rect2(-20.0, -10.0, 40.0, 15.0), Color(0.43, 0.28, 0.15), false, 2.0)
	if room_type == "classroom":
		_draw_classroom_desk_detail()
	else:
		draw_rect(Rect2(-14.0, -7.0, 12.0, 8.0), Color(0.97, 0.96, 0.92))
		draw_rect(Rect2(-14.0, -7.0, 12.0, 8.0), Color(0.75, 0.72, 0.66), false, 1.0)
		draw_rect(Rect2(2.0, -7.0, 8.0, 8.0), Color(0.28, 0.60, 0.40))
		draw_rect(Rect2(2.0, -7.0, 8.0, 8.0), Color(0.16, 0.38, 0.25), false, 1.0)

func _draw_classroom_desk_detail() -> void:
	# Vary only light desk-top clutter; collision/interactive footprint stays unchanged.
	match desk_detail:
		0, 3:
			draw_texture_rect(SCHOOL_PAPER_STACK, Rect2(-15.0, -8.0, 12.0, 9.0), false, Color(1.0, 1.0, 1.0, 0.96))
			if desk_detail == 3:
				draw_texture_rect(SCHOOL_PEN_HOLDER, Rect2(7.0, -8.0, 7.0, 9.0), false)
		1:
			draw_rect(Rect2(-13.0, -7.0, 11.0, 8.0), Color(0.28, 0.50, 0.68))
			draw_rect(Rect2(-13.0, -7.0, 11.0, 8.0), Color(0.15, 0.31, 0.46), false, 1.0)
			draw_texture_rect(SCHOOL_PEN_HOLDER, Rect2(7.0, -8.0, 7.0, 9.0), false)
		2:
			draw_texture_rect(SCHOOL_PAPER_STACK, Rect2(-15.0, -8.0, 12.0, 9.0), false, Color(1.0, 1.0, 1.0, 0.96))
			draw_rect(Rect2(1.0, -7.0, 9.0, 8.0), Color(0.36, 0.55, 0.37))
			draw_rect(Rect2(1.0, -7.0, 9.0, 8.0), Color(0.19, 0.36, 0.23), false, 1.0)
		4:
			draw_texture_rect(SCHOOL_PEN_HOLDER, Rect2(7.0, -8.0, 7.0, 9.0), false)
		_:
			# A few desks stay clear so the room does not look uniformly staged.
			pass
