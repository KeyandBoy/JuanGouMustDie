extends Node2D

signal player_caught(by: Node2D)
signal noise_made(pos: Vector2, strength: float)
signal room_entered(index: int)
signal door_slam

const DOOR_SCRIPT := preload("res://scripts/door.gd")

const CELL := 20.0
## 安全屋从第 6 层开始启用；前五层是教学/基础层，不给喘息点。
const SAFE_ROOM_MIN_LEVEL := 6
const WALL_EXT := 1
const WALL_INT := 1
const DOOR_W := 2
## 第二层（地牢）区域制布局参数（设计文档 §6/§12）。
## 2×2 四区，每区 4 北 + 4 南 = 8 房（共 32 房）；每区中间一条 6 格宽走廊，
## 四个区的走廊由中央 6 格宽「主脊」串联，接口处设门（= 区间连接走廊 + 门）。
const DUNGEON_ROOMS_PER_ROW := 4
const DUNGEON_ZONES := 4
const DUNGEON_CORRIDOR_H := 6
const DUNGEON_SPINE_W := 6
const DUNGEON_ROW_GAP := 6
const DUNGEON_ROOM_W_MIN := 24
const DUNGEON_ROOM_W_MAX := 34
const DUNGEON_ROOM_D_MIN := 20
const DUNGEON_ROOM_D_MAX := 26
const SOLID := 0
const FLOOR := 1

## 房型全集（顺序 = 地砖图集的列序，别乱改；只能往后追加）。
const TYPE_ORDER := [
	"classroom", "lab", "library", "medical", "office",
	"storage", "broadcast", "toilet", "stair", "hall",
	"cell", "torture", "altar",
	# 第三层（11~15F）追加，只加不重排：图集列序靠它，重排会让旧房间错位
	"forge", "jailer", "ossuary", "bloodpool",
	"heart", "stomach", "lung", "marrow", "eye", "womb",
]
const CORRIDOR_TYPE := "corridor"
## 地板图案种类：6 个随机变体（贴图来自 tools/tilemancer_tiles.py，Tilemancer 风格光照）
const FLOOR_VARIANTS := 6
const FLOOR_ATLAS := preload("res://art/sprites/floor/tilemancer_styles.png")
## 图集行序：0 木 / 1 方砖 / 2 水泥 / 3 石块 / 4 沙 / 5 地毯
const FLOOR_STYLE_WOOD := 0
const FLOOR_STYLE_TILE := 1
const FLOOR_STYLE_CONCRETE := 2
const FLOOR_STYLE_STONE := 3
const FLOOR_STYLE_SAND := 4
const FLOOR_STYLE_CARPET := 5
const FLOOR_STYLE_CLASSROOM_WOOD := 6
## 地狱图集（第三层）：行序 0 石砌 / 1 肉褶 / 2 血管 / 3 骨板 / 4 粘膜 / 5 酸蚀。
## 和学校图集一样是**灰度**图案，运行时乘房型颜色，所以换色不需要重画贴图。
const HELL_ATLAS := preload("res://art/sprites/floor/hell_styles.png")
const HELL_STYLE_STONE := 0
const HELL_STYLE_FLESH := 1
const HELL_STYLE_VESSEL := 2
const HELL_STYLE_BONE := 3
const HELL_STYLE_MUCOSA := 4
const HELL_STYLE_ACID := 5

const CORRIDOR_COLOR := Color(0.88, 0.90, 0.86)
const CORRIDOR_WALL := Color(0.66, 0.69, 0.73)
## 第三层走廊（血管廊）：学校那套浅色在地狱里太亮，整条脊柱得压暗。
const HELL_CORRIDOR_COLOR := Color(0.34, 0.29, 0.35)
const HELL_CORRIDOR_WALL := Color(0.26, 0.22, 0.28)

## 第三层房型色板（设计 6.1：肉底/脏紫/病绿/骨白/焦黑）。
## 单开一张表而不是改 type_defs：第二层（6~10F）还在用那套颜色，改了会连带变。
## 地板 = 灰度图案 × 这个色，所以这里给的是"地板色"，比墙亮一档。
const HELL_ROOM_COLORS := {
	# —— 延续第二层的 3 种（地狱异化版）——
	"cell":      {"color": Color(0.42, 0.43, 0.46), "wall": Color(0.31, 0.32, 0.37)},
	"torture":   {"color": Color(0.40, 0.28, 0.29), "wall": Color(0.30, 0.22, 0.24)},
	"altar":     {"color": Color(0.35, 0.28, 0.41), "wall": Color(0.26, 0.21, 0.32)},
	# —— 新 4 种地牢 ——
	"forge":     {"color": Color(0.41, 0.38, 0.37), "wall": Color(0.31, 0.29, 0.29)},
	"jailer":    {"color": Color(0.45, 0.39, 0.33), "wall": Color(0.34, 0.30, 0.26)},
	"ossuary":   {"color": Color(0.55, 0.52, 0.46), "wall": Color(0.42, 0.40, 0.36)},
	"bloodpool": {"color": Color(0.45, 0.22, 0.23), "wall": Color(0.33, 0.17, 0.19)},
	# —— 器官 6 种 ——
	"heart":     {"color": Color(0.53, 0.31, 0.31), "wall": Color(0.38, 0.21, 0.23)},
	"stomach":   {"color": Color(0.50, 0.47, 0.29), "wall": Color(0.38, 0.36, 0.25)},
	"lung":      {"color": Color(0.56, 0.40, 0.41), "wall": Color(0.42, 0.30, 0.32)},
	"marrow":    {"color": Color(0.57, 0.52, 0.44), "wall": Color(0.44, 0.40, 0.35)},
	"eye":       {"color": Color(0.45, 0.39, 0.50), "wall": Color(0.33, 0.29, 0.40)},
	"womb":      {"color": Color(0.52, 0.37, 0.40), "wall": Color(0.38, 0.28, 0.32)},
	# —— 结构件（地狱里也不留学校色）——
	"hall":      {"color": Color(0.49, 0.45, 0.41), "wall": Color(0.37, 0.34, 0.32)},
	"stair":     {"color": Color(0.44, 0.45, 0.48), "wall": Color(0.33, 0.34, 0.38)},
}
const WALL_COLOR := Color(0.70, 0.73, 0.78)
const WALL_EDGE_COLOR := Color(0.27, 0.30, 0.35)
const WALL_TOP_COLOR := Color(0.94, 0.96, 0.98)
const DOOR_COLOR := Color(0.62, 0.41, 0.22)
const WINDOW_COLOR := Color(0.52, 0.80, 0.93)

var rng := RandomNumberGenerator.new()
var level_seed := 0
var _floor_atlas_img: Image = null
var _hell_floor_atlas_img: Image = null
var rooms: Array[Rect2] = []
var room_types: Array[String] = []
var room_names: Array[String] = []
var explored: Array[bool] = []
var desks: Array[Dictionary] = []
var decor_items: Array[Dictionary] = []
var wall_rects: Array[Rect2] = []
var world_rect := Rect2()
var exit_pos := Vector2.ZERO

var corridor_rect := Rect2()
var tail_corridor_rect := Rect2()
## 第二层（地牢）：一个区一条走廊。这里存所有走廊；第一层为空，仍走 corridor_rect 单走廊路径。
var corridor_rects: Array[Rect2] = []
## 第二层：每个区的包围盒 + 区名（小地图/笔记本/区域切换用）。
var zone_rects: Array[Rect2] = []
var zone_names: Array[String] = []
var is_l_shape := false

## 地图四周补的「建筑实体」实心格数：镜头把最外圈房间摆到屏幕正中时，
## 露出来的是砖墙而不是纯色空白（参考项目用的是纯色相机底色，这里用瓦片更贴合本作画风）。
const MAP_PAD := 20

## 走廊按「门到门 / 路口到路口」切段，探索按整段点亮（和房间同一套逻辑）。
var corridor_segments: Array[Rect2] = []
var corridor_explored: Array[bool] = []
## 探索状态版本号：fog / minimap 靠它判断要不要重建遮罩。
var exploration_version := 0

var grid := PackedByteArray()
var gw := 0
var gh := 0
var doors: Array[Dictionary] = []
var windows: Array[Dictionary] = []
var stair_rects: Array[Rect2] = []
var door_nodes: Array[Node2D] = []
var closed_door_rects: Array[Rect2] = []
var furniture := PackedByteArray()
var reserved := PackedByteArray()
var box_rects: Array[Rect2] = []

## 房型专属大件家具（贴图，见 art/furniture/README.md）：
##   sprite=贴图名、rect=世界矩形、room=房间下标、solid=是否挡路、decal=是否贴在墙上的装饰
var big_items: Array[Dictionary] = []
var big_rects: Array[Rect2] = []
## 厕所隔间：隔板（薄墙，带碰撞）与坐便器（纯绘制）
var stall_rects: Array[Rect2] = []
var toilets: Array[Dictionary] = []
var sinks: Array[Rect2] = []
## 学习点（答题效率来源）：{pos, eff, radius, kind}
## 空地基础效率 STUDY_BASE，越靠近点越接近该点效率（线性），负向点（<1）取 min。
var study_points: Array[Dictionary] = []
const STUDY_BASE := 1.0
var _tex_cache: Dictionary = {}

var nav_points := PackedVector2Array()
var nav_links: Array = []
var nav_is_corridor: Array[bool] = []

## 套间（里间）：在大房间里掏出来的独立小房间，只有一道 2 格开口；
## 探索/迷雾/命名都按独立房间处理，默认当宝箱房 = 隐藏奖励。
var nested_room_index := -1
var nested_rect := Rect2()
var nested_parent := -1

## 环路：同排相邻两间房之间额外开的一道 2 格通道（跑图/甩追击者用）。
var passage_rects: Array[Rect2] = []
var passage_owner: Array[int] = []
var passage_other: Array[int] = []

## 房间角色（替代「主路/支路」）：stair / hall / safe / deep / normal
## depth = 到楼梯房的距离，用来做风险梯度，不依赖「入口/出口」概念。
var room_roles: Array[String] = []
var room_depth: Array[int] = []
var safe_room_index := -1
## 第二层每层 2 间安全屋；safe_room_index 保留为「第一间」的兼容别名。
var safe_room_indices: Array[int] = []
var entry_room_index := -1
var boss_room_index := -1
var treasure_room_index := -1
var main_path_rooms: Array[int] = []

var _astar := AStarGrid2D.new()
var _astar_dirty := true
var _astar_built := false
var _room_cell := PackedInt32Array()
var _floor_layer: TileMapLayer
var _wall_layer: TileMapLayer

class WallShadow:
	extends Node2D
	var rects: Array[Rect2] = []

	func _draw() -> void:
		for r in rects:
			draw_rect(Rect2(r.position + Vector2(3.0, 4.0), r.size), Color(0.0, 0.0, 0.0, 0.13))

## 房型元数据：weight=出现权重（hall 固定占北排第一间）、w_min/w_max=房间宽度（格），
## color=地板底色、wall=墙砖底色、eff=答题效率倍率、desk=每 60 格放几张课桌的分母（0=不放）。
var type_defs: Dictionary = {
	"classroom": {"name": "普通教室", "weight": 6, "color": Color(0.93, 0.83, 0.56), "wall": Color(0.87, 0.82, 0.70), "w_min": 34, "w_max": 46, "eff": 1.35, "desk": 55.0},
	"lab":       {"name": "实验室",   "weight": 3, "color": Color(0.85, 0.90, 0.93), "wall": Color(0.79, 0.86, 0.91), "w_min": 30, "w_max": 42, "eff": 1.25, "desk": 78.0},
	"library":   {"name": "图书室",   "weight": 3, "color": Color(0.82, 0.68, 0.48), "wall": Color(0.78, 0.70, 0.58), "w_min": 30, "w_max": 40, "eff": 1.45, "desk": 72.0},
	"medical":   {"name": "医务室",   "weight": 2, "color": Color(0.85, 0.93, 0.89), "wall": Color(0.82, 0.90, 0.88), "w_min": 30, "w_max": 38, "eff": 1.15, "desk": 95.0},
	"office":    {"name": "办公室",   "weight": 3, "color": Color(0.75, 0.83, 0.87), "wall": Color(0.73, 0.80, 0.85), "w_min": 28, "w_max": 38, "eff": 1.30, "desk": 85.0},
	"storage":   {"name": "储物间",   "weight": 2, "color": Color(0.75, 0.79, 0.68), "wall": Color(0.70, 0.75, 0.68), "w_min": 26, "w_max": 34, "eff": 0.0, "desk": 110.0},
	"broadcast": {"name": "广播室",   "weight": 1, "color": Color(0.67, 0.60, 0.76), "wall": Color(0.63, 0.57, 0.72), "w_min": 26, "w_max": 34, "eff": 1.25, "desk": 120.0},
	"toilet":    {"name": "厕所",     "weight": 2, "color": Color(0.62, 0.83, 0.89), "wall": Color(0.66, 0.85, 0.91), "w_min": 24, "w_max": 30, "eff": 0.0, "desk": 999.0},
	"stair":     {"name": "楼梯间",   "weight": 1, "color": Color(0.81, 0.83, 0.86), "wall": Color(0.76, 0.79, 0.83), "w_min": 24, "w_max": 30, "eff": 0.0, "desk": 999.0},
	"hall":      {"name": "大厅楼梯", "weight": 0, "color": Color(0.95, 0.81, 0.52), "wall": Color(0.91, 0.81, 0.63), "w_min": 30, "w_max": 40, "eff": 1.05, "desk": 150.0},
	# —— 第二层（地牢）专属：weight 恒 0，只能由 _pick_dungeon_type() 选出，不会混进第一层 ——
	"cell":      {"name": "牢房",     "weight": 0, "color": Color(0.52, 0.55, 0.60), "wall": Color(0.42, 0.45, 0.50), "w_min": 24, "w_max": 32, "eff": 0.80, "desk": 90.0},
	"torture":   {"name": "刑房",     "weight": 0, "color": Color(0.45, 0.33, 0.33), "wall": Color(0.35, 0.26, 0.27), "w_min": 26, "w_max": 34, "eff": 0.50, "desk": 999.0},
	"altar":     {"name": "祭坛",     "weight": 0, "color": Color(0.38, 0.30, 0.45), "wall": Color(0.30, 0.24, 0.36), "w_min": 30, "w_max": 40, "eff": 1.60, "desk": 60.0},
	# —— 第三层（地狱 11~15F）专属：weight 恒 0，只能由 _pick_hell_type() 选出 ——
	# eff = 房型学习点效率（设计 5.6；altar 1.7 为全层最高）；desk 999 = 不摆课桌（地狱没有课桌，只有偶现那一张）
	"forge":     {"name": "刑具库",   "weight": 0, "color": Color(0.55, 0.50, 0.48), "wall": Color(0.42, 0.38, 0.38), "w_min": 28, "w_max": 36, "eff": 1.10, "desk": 999.0},
	"jailer":    {"name": "狱吏室",   "weight": 0, "color": Color(0.62, 0.54, 0.45), "wall": Color(0.48, 0.42, 0.36), "w_min": 28, "w_max": 36, "eff": 1.30, "desk": 999.0},
	"ossuary":   {"name": "骨窟",     "weight": 0, "color": Color(0.78, 0.74, 0.66), "wall": Color(0.62, 0.58, 0.52), "w_min": 28, "w_max": 36, "eff": 1.15, "desk": 999.0},
	"bloodpool": {"name": "血池",     "weight": 0, "color": Color(0.62, 0.30, 0.30), "wall": Color(0.44, 0.22, 0.24), "w_min": 30, "w_max": 38, "eff": 0.75, "desk": 999.0},
	"heart":     {"name": "心室",     "weight": 0, "color": Color(0.74, 0.44, 0.42), "wall": Color(0.52, 0.28, 0.30), "w_min": 32, "w_max": 40, "eff": 1.50, "desk": 999.0},
	"stomach":   {"name": "胃室",     "weight": 0, "color": Color(0.70, 0.66, 0.40), "wall": Color(0.52, 0.50, 0.34), "w_min": 32, "w_max": 42, "eff": 1.20, "desk": 999.0},
	"lung":      {"name": "肺室",     "weight": 0, "color": Color(0.78, 0.56, 0.56), "wall": Color(0.58, 0.40, 0.42), "w_min": 32, "w_max": 42, "eff": 1.25, "desk": 999.0},
	"marrow":    {"name": "骨髓腔",   "weight": 0, "color": Color(0.80, 0.72, 0.60), "wall": Color(0.64, 0.56, 0.48), "w_min": 30, "w_max": 38, "eff": 1.30, "desk": 999.0},
	"eye":       {"name": "眼房",     "weight": 0, "color": Color(0.60, 0.52, 0.66), "wall": Color(0.44, 0.38, 0.52), "w_min": 28, "w_max": 36, "eff": 1.40, "desk": 999.0},
	"womb":      {"name": "胎室",     "weight": 0, "color": Color(0.72, 0.50, 0.54), "wall": Color(0.52, 0.36, 0.42), "w_min": 30, "w_max": 38, "eff": 1.10, "desk": 999.0},
}

func generate(p_seed: int, room_count: int = 0) -> void:
	level_seed = p_seed
	rng.seed = p_seed
	_reset()

	# 第二层（地牢 6~10F）：区域制大地图，走独立布局
	if GameState.world >= 2 and room_count <= 0:
		_generate_dungeon()
		return

	var n := rng.randi_range(6, 10)
	if room_count > 0:
		n = clampi(room_count, 6, 10)

	var cw := rng.randi_range(11, 13)
	var rd_n := rng.randi_range(22, 30)
	var rd_s := rng.randi_range(22, 30)

	is_l_shape = n >= 7 and rng.randf() < 0.35
	var n_tail := 0
	var n_rest := n
	if is_l_shape:
		n_tail = 2 if n <= 8 else 3
		n_rest = n - n_tail

	var n_north := int(n_rest / 2)
	if n_rest % 2 == 1 and rng.randi() % 2 == 0:
		n_north += 1
	var n_south := n_rest - n_north

	var north_types: Array[String] = []
	for i in n_north:
		north_types.append(_pick_type())
	north_types[0] = "hall"
	var south_types: Array[String] = []
	for i in n_south:
		south_types.append(_pick_type())
	var tail_types: Array[String] = []
	for i in n_tail:
		tail_types.append(_pick_type())
	_ensure_stair(north_types, south_types, tail_types)
	# 保底房型：每层至少 1 间普通教室 + 1 间厕所（楼梯/大厅不让动）
	_ensure_floor_types(north_types, south_types, tail_types)

	var tw := 0
	if is_l_shape:
		tw = cw

	var min_n := 2 * WALL_EXT + (n_north - 1) * WALL_INT + _width_sum(north_types, true)
	var min_s := 2 * WALL_EXT + (n_south - 1) * WALL_INT + _width_sum(south_types, true)
	if is_l_shape:
		min_s += cw + 2 * WALL_INT + tw + WALL_EXT
	var L := maxi(min_n, min_s)
	var cap_n := 2 * WALL_EXT + (n_north - 1) * WALL_INT + _width_sum(north_types, false)
	var slack := maxi(0, cap_n - L)
	if slack > 0:
		L += rng.randi_range(0, mini(6, slack))
	L = maxi(L, maxi(min_n, min_s))

	var south_span := L
	var south_right := WALL_EXT
	var tail_corr0 := 0
	var tail_corr1 := 0
	var tail_x_wall := 0
	var tail_x0 := 0
	if is_l_shape:
		tail_corr1 = L - WALL_EXT
		tail_corr0 = tail_corr1 - cw
		tail_x_wall = tail_corr0 - WALL_INT
		tail_x0 = tail_x_wall - tw
		south_span = tail_x0
		south_right = WALL_INT

	var north_w := _fill_widths(north_types, L, WALL_EXT, WALL_EXT)
	var south_w := _fill_widths(south_types, south_span, WALL_EXT, south_right)

	var y_n_start := WALL_EXT
	var y_n_wall := y_n_start + rd_n
	var c_top := y_n_wall + WALL_INT
	var c_bottom := c_top + cw
	var y_s_start := c_bottom + WALL_INT
	var y_s_end := y_s_start + rd_s
	var y_end := y_s_end + WALL_EXT

	var tail_h: Array[int] = []
	var tail_end := y_s_start
	if is_l_shape:
		for i in n_tail:
			tail_h.append(rng.randi_range(20, 28))
		for i in n_tail:
			tail_end += tail_h[i]
			if i < n_tail - 1:
				tail_end += WALL_INT

	gw = L
	if is_l_shape:
		gh = maxi(y_end, tail_end + WALL_EXT)
	else:
		gh = y_end
	grid.resize(gw * gh)
	grid.fill(SOLID)
	_room_cell.resize(gw * gh)
	_room_cell.fill(-1)
	world_rect = Rect2(0, 0, gw * CELL, gh * CELL)

	corridor_rect = Rect2(WALL_EXT * CELL, c_top * CELL, (L - 2 * WALL_EXT) * CELL, cw * CELL)
	if is_l_shape:
		tail_corridor_rect = Rect2(tail_corr0 * CELL, c_bottom * CELL, cw * CELL, (tail_end - c_bottom) * CELL)

	_carve_rect(WALL_EXT, c_top, L - WALL_EXT, c_bottom)
	if is_l_shape:
		_carve_rect(tail_corr0, c_bottom, tail_corr1, tail_end)

	var cells: Array[Rect2i] = []
	var x := WALL_EXT
	for i in n_north:
		cells.append(Rect2i(x, y_n_start, north_w[i], rd_n))
		x += north_w[i] + WALL_INT
	x = WALL_EXT
	for i in n_south:
		cells.append(Rect2i(x, y_s_start, south_w[i], rd_s))
		x += south_w[i] + WALL_INT
	if is_l_shape:
		var y := y_s_start
		for i in n_tail:
			cells.append(Rect2i(tail_x0, y, tw, tail_h[i]))
			y += tail_h[i] + WALL_INT

	for i in cells.size():
		var cr: Rect2i = cells[i]
		_carve_rect(cr.position.x, cr.position.y, cr.end.x, cr.end.y)
		rooms.append(Rect2(cr.position.x * CELL, cr.position.y * CELL, cr.size.x * CELL, cr.size.y * CELL))
		var t := ""
		if i < n_north:
			t = north_types[i]
		elif i < n_north + n_south:
			t = south_types[i - n_north]
		else:
			t = tail_types[i - n_north - n_south]
		room_types.append(t)
		room_names.append(String(type_defs[t]["name"]))
		explored.append(false)
		for yy in range(cr.position.y, cr.end.y):
			for xx in range(cr.position.x, cr.end.x):
				if xx >= 0 and yy >= 0 and xx < gw and yy < gh:
					_room_cell[yy * gw + xx] = i

	for i in cells.size():
		var cr: Rect2i = cells[i]
		if i < n_north:
			var dx := rng.randi_range(cr.position.x + 2, cr.end.x - DOOR_W - 1)
			_carve_rect(dx, y_n_wall, dx + DOOR_W, y_n_wall + WALL_INT)
			doors.append({
				"pos": Vector2((dx + DOOR_W * 0.5) * CELL, (y_n_wall + 0.5) * CELL),
				"axis": "h", "dir": -1.0, "width": DOOR_W * CELL,
			})
			windows.append({"rect": Rect2((cr.position.x + 2) * CELL, 2.0, (cr.size.x - 4) * CELL, 16.0), "axis": "h"})
		elif i < n_north + n_south:
			var dx := rng.randi_range(cr.position.x + 2, cr.end.x - DOOR_W - 1)
			_carve_rect(dx, c_bottom, dx + DOOR_W, c_bottom + WALL_INT)
			doors.append({
				"pos": Vector2((dx + DOOR_W * 0.5) * CELL, (c_bottom + 0.5) * CELL),
				"axis": "h", "dir": 1.0, "width": DOOR_W * CELL,
			})
			windows.append({"rect": Rect2((cr.position.x + 2) * CELL, (y_end - WALL_EXT) * CELL + 2.0, (cr.size.x - 4) * CELL, 16.0), "axis": "h"})
		else:
			var dy := rng.randi_range(cr.position.y + 2, cr.end.y - DOOR_W - 1)
			_carve_rect(tail_x_wall, dy, tail_x_wall + WALL_INT, dy + DOOR_W)
			doors.append({
				"pos": Vector2((tail_x_wall + 0.5) * CELL, (dy + DOOR_W * 0.5) * CELL),
				"axis": "v", "dir": -1.0, "width": DOOR_W * CELL,
			})
			var wy0 := maxi(cr.position.y + 2, y_s_end + WALL_EXT)
			var wy1 := cr.end.y - 1
			if wy1 > wy0 + 2:
				windows.append({"rect": Rect2((tail_x0 - WALL_EXT) * CELL + 2.0, wy0 * CELL, 16.0, (wy1 - wy0) * CELL), "axis": "v"})

	# 套间 + 环路：必须在 _build_walls 之前开凿，墙/碰撞才会跟着重算
	_carve_nested_room()
	_carve_loop_passage()

	_finalize_layout()

## 布局 → 可玩地图：楼梯收集、补边、出生点、墙/碰撞/导航/门/地砖/角色/家具/寻路。
## 第一层（单走廊）和第二层（多区多走廊）都走这里，别再各写一份。
func _finalize_layout() -> void:
	for i in rooms.size():
		if room_types[i] == "stair":
			stair_rects.append(rooms[i])

	# 四周补一圈建筑实体（实心砖墙），这样镜头贴边时看到的是墙，而不是空白
	_pad_map(MAP_PAD)

	var hall_i := room_types.find("hall")
	if hall_i < 0:
		hall_i = 0
	exit_pos = _walkable_center(rooms[hall_i], hall_i)
	if hall_i >= 0 and hall_i < explored.size():
		explored[hall_i] = true

	_build_walls()
	_build_collision()
	_build_nav()
	_build_doors()
	_build_corridor_segments()
	_build_tiles()
	_compute_roles(true)
	_spawn_furniture()
	_build_astar()
	queue_redraw()

func generate_tutorial() -> void:
	_reset()
	level_seed = 20261025
	rng.seed = level_seed
	is_l_shape = false
	gw = 42
	gh = 21
	grid.resize(gw * gh)
	grid.fill(SOLID)
	_room_cell.resize(gw * gh)
	_room_cell.fill(-1)
	world_rect = Rect2(0, 0, gw * CELL, gh * CELL)
	corridor_rect = Rect2(1 * CELL, 9 * CELL, 40 * CELL, 3 * CELL)
	tail_corridor_rect = Rect2()
	_carve_rect(1, 9, 41, 12)
	var defs := [
		[2, 16, 2, 8, "classroom"],
		[18, 27, 2, 8, "office"],
		[29, 40, 2, 8, "stair"],
		[2, 12, 13, 19, "toilet"],
		[14, 27, 13, 19, "storage"],
	]
	for d in defs:
		var x0: int = d[0]
		var x1: int = d[1]
		var y0: int = d[2]
		var y1: int = d[3]
		var t: String = d[4]
		_carve_rect(x0, y0, x1, y1)
		rooms.append(Rect2(x0 * CELL, y0 * CELL, (x1 - x0) * CELL, (y1 - y0) * CELL))
		room_types.append(t)
		room_names.append(String(type_defs[t]["name"]))
		explored.append(true)
		for y in range(y0, y1):
			for x in range(x0, x1):
				_room_cell[y * gw + x] = rooms.size() - 1
	for i in rooms.size():
		var r: Rect2 = rooms[i]
		var cx0 := int(r.position.x / CELL)
		var cx1 := int(r.end.x / CELL)
		var dx := cx0 + maxi(2, int((cx1 - cx0) * 0.5) - 1)
		if r.position.y < corridor_rect.position.y:
			_carve_rect(dx, 8, dx + DOOR_W, 9)
			doors.append({
				"pos": Vector2((dx + DOOR_W * 0.5) * CELL, 8.5 * CELL),
				"axis": "h", "dir": -1.0, "width": DOOR_W * CELL,
			})
			windows.append({"rect": Rect2(r.position.x + 3 * CELL, CELL + 2.0, r.size.x - 6 * CELL, 16.0), "axis": "h"})
		else:
			_carve_rect(dx, 12, dx + DOOR_W, 13)
			doors.append({
				"pos": Vector2((dx + DOOR_W * 0.5) * CELL, 12.5 * CELL),
				"axis": "h", "dir": 1.0, "width": DOOR_W * CELL,
			})
			windows.append({"rect": Rect2(r.position.x + 3 * CELL, (gh - 2) * CELL + 2.0, r.size.x - 6 * CELL, 16.0), "axis": "h"})
	stair_rects.append(rooms[2])
	exit_pos = _walkable_center(rooms[0], 0)
	_build_walls()
	_build_collision()
	_build_nav()
	_build_doors()
	_build_corridor_segments()
	# 教程关整图可见：走廊段也全部点亮（否则小地图只画房间、不画走廊）
	for k in corridor_explored.size():
		corridor_explored[k] = true
	_build_tiles()
	_spawn_furniture()
	_build_astar()
	queue_redraw()

func _reset() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	rooms.clear()
	room_types.clear()
	room_names.clear()
	explored.clear()
	room_roles.clear()
	room_depth.clear()
	safe_room_index = -1
	safe_room_indices.clear()
	entry_room_index = -1
	boss_room_index = -1
	treasure_room_index = -1
	main_path_rooms.clear()
	desks.clear()
	decor_items.clear()
	big_items.clear()
	big_rects.clear()
	stall_rects.clear()
	toilets.clear()
	sinks.clear()
	study_points.clear()
	wall_rects.clear()
	doors.clear()
	windows.clear()
	stair_rects.clear()
	door_nodes.clear()
	closed_door_rects.clear()
	furniture = PackedByteArray()
	reserved = PackedByteArray()
	box_rects.clear()
	nested_room_index = -1
	nested_rect = Rect2()
	nested_parent = -1
	passage_rects.clear()
	passage_owner.clear()
	passage_other.clear()
	nav_points = PackedVector2Array()
	nav_links.clear()
	nav_is_corridor.clear()
	_room_cell = PackedInt32Array()
	_floor_layer = null
	_wall_layer = null
	_astar_dirty = true
	_astar_built = false
	grid = PackedByteArray()
	gw = 0
	gh = 0
	world_rect = Rect2()
	corridor_rect = Rect2()
	tail_corridor_rect = Rect2()
	corridor_segments.clear()
	corridor_explored.clear()
	corridor_rects.clear()
	zone_rects.clear()
	zone_names.clear()
	exploration_version += 1
	exit_pos = Vector2.ZERO
	is_l_shape = false

func _pick_type() -> String:
	var total := 0
	for k in type_defs:
		total += int(type_defs[k]["weight"])
	var roll := rng.randi_range(1, maxi(1, total))
	var acc := 0
	for k in type_defs:
		var w := int(type_defs[k]["weight"])
		if w <= 0:
			continue
		acc += w
		if roll <= acc:
			return k
	return "classroom"

## 第二层：校园变质与石砌同层共存。石砌房型占比 6F 30% → 10F 70%（设计文档 §12.2）。
func dungeon_stone_ratio() -> float:
	if GameState.world < 2:
		return 0.0
	return clampf(0.3 + 0.1 * float(GameState.level - 6), 0.3, 0.7)

## 第二层的房型抽取：先按石砌比例决定「石砌 / 校园残留」，再在各自池子里抽。
func _pick_dungeon_type() -> String:
	if rng.randf() < dungeon_stone_ratio():
		var roll := rng.randf()
		if roll < 0.15:
			return "altar"
		if roll < 0.40:
			return "torture"
		return "cell"
	var school_pool: Array[String] = [
		"classroom", "lab", "library", "office",
		"medical", "broadcast", "storage", "toilet",
	]
	return school_pool[rng.randi_range(0, school_pool.size() - 1)]

## 第三层（地狱 11~15F）：石房与器官房的比例。设计 5.1：
##   11F 7:1 -> 12F 6:2 -> 13F 1:1 -> 14F 3:5 -> 15F 1:3（石 : 器官）
func hell_stone_ratio() -> float:
	if GameState.world < 3:
		return 0.0
	return clampf(0.875 - 0.15625 * float(GameState.level - 11), 0.25, 0.875)

## 第三层的房型抽取：先按楼层比例决定「石房 / 器官房」，再在池子里等权抽。
## 石房 7 种 = cell/torture/altar/forge/jailer/ossuary/bloodpool；
## 器官房 6 种 = heart/stomach/lung/marrow/eye/womb。
func _pick_hell_type() -> String:
	var stone_pool: Array[String] = [
		"cell", "torture", "altar", "forge", "jailer", "ossuary", "bloodpool",
	]
	var organ_pool: Array[String] = [
		"heart", "stomach", "lung", "marrow", "eye", "womb",
	]
	var pool: Array[String] = organ_pool if rng.randf() >= hell_stone_ratio() else stone_pool
	return pool[rng.randi_range(0, pool.size() - 1)]

## 第二层（地牢）区域制布局。
##
## 几何（单位为格，最后再整体 pad 20 格实心墙）：
##   ┌───────────┬──┬───────────┐
##   │ 中庭 8 房 │主│ 西翼 8 房 │   ← 每区 4 北 + 4 南，中间 6 格走廊
##   ├───────────┤脊├───────────┤
##   │ 东翼 8 房 │6 │ 深处 8 房 │
##   └───────────┴──┴───────────┘
## 四个区的走廊都接到中央主脊，接口各有一道 2 格门（区间连接走廊 + 门）。
## 房间数固定 32（设计范围 28~34），区数 4，hall 在首区、stair 在末区。
func _generate_dungeon() -> void:
	is_l_shape = false

	# --- 1. 四区宽度：每区 4 间房随机 24~34 格，决定整个区宽 ---
	# 同列上下两区共用一套宽度，保证 2×2 网格对齐。
	var zone_w: Array[int] = []
	var zone_rooms_w: Array = []
	for col in 2:
		var ws: Array[int] = []
		var total := 0
		for i in DUNGEON_ROOMS_PER_ROW:
			var w := rng.randi_range(DUNGEON_ROOM_W_MIN, DUNGEON_ROOM_W_MAX)
			ws.append(w)
			total += w
			if i < DUNGEON_ROOMS_PER_ROW - 1:
				total += WALL_INT
		zone_rooms_w.append(ws)
		zone_w.append(total)

	var left_x := WALL_EXT
	var spine_x := left_x + zone_w[0] + WALL_INT
	var right_x := spine_x + DUNGEON_SPINE_W + WALL_INT
	gw = right_x + zone_w[1] + WALL_EXT
	var zone_x: Array[int] = [left_x, right_x, left_x, right_x]

	# --- 2. 上下两排的进深（同排两区对齐）---
	var row_n: Array[int] = []
	var row_s: Array[int] = []
	for r in 2:
		row_n.append(rng.randi_range(DUNGEON_ROOM_D_MIN, DUNGEON_ROOM_D_MAX))
		row_s.append(rng.randi_range(DUNGEON_ROOM_D_MIN, DUNGEON_ROOM_D_MAX))
	var row_y: Array[int] = []
	var corr_y: Array[int] = []
	var south_y: Array[int] = []
	var row_end: Array[int] = []
	var y := WALL_EXT
	for r in 2:
		row_y.append(y)
		corr_y.append(y + row_n[r] + WALL_INT)
		south_y.append(corr_y[r] + DUNGEON_CORRIDOR_H + WALL_INT)
		row_end.append(south_y[r] + row_s[r])
		y = row_end[r] + DUNGEON_ROW_GAP
	gh = row_end[1] + WALL_EXT

	grid.resize(gw * gh)
	grid.fill(SOLID)
	_room_cell.resize(gw * gh)
	_room_cell.fill(-1)
	world_rect = Rect2(0, 0, gw * CELL, gh * CELL)

	# --- 3. 区走廊 + 中央主脊 ---
	corridor_rects.clear()
	zone_rects.clear()
	zone_names.clear()
	var names := ["中庭", "西翼", "东翼", "深处"]
	for z in DUNGEON_ZONES:
		var col := z % 2
		var row := int(z / 2)
		var zx := zone_x[z]
		var wz := zone_w[col]
		_carve_rect(zx, corr_y[row], zx + wz, corr_y[row] + DUNGEON_CORRIDOR_H)
		corridor_rects.append(Rect2(zx * CELL, corr_y[row] * CELL, wz * CELL, DUNGEON_CORRIDOR_H * CELL))
		zone_rects.append(Rect2(zx * CELL, row_y[row] * CELL, wz * CELL, (row_end[row] - row_y[row]) * CELL))
		zone_names.append(names[z])

	# 主脊：从第一排走廊顶一直连到第二排走廊底（在两列区之间的 x 间隙里，不穿房间）
	var spine_y0 := corr_y[0]
	var spine_y1 := corr_y[1] + DUNGEON_CORRIDOR_H
	_carve_rect(spine_x, spine_y0, spine_x + DUNGEON_SPINE_W, spine_y1)
	corridor_rects.append(Rect2(spine_x * CELL, spine_y0 * CELL,
			DUNGEON_SPINE_W * CELL, (spine_y1 - spine_y0) * CELL))

	corridor_rect = corridor_rects[0]
	for i in range(1, corridor_rects.size()):
		corridor_rect = corridor_rect.merge(corridor_rects[i])

	# --- 4. 开凿 32 间房 + 每间一道门（doors 与 rooms 必须同长同序）---
	for z in DUNGEON_ZONES:
		var col := z % 2
		var row := int(z / 2)
		var zx := zone_x[z]
		var ws: Array = zone_rooms_w[col]
		var first_room := rooms.size()
		for side in 2:
			var ry: int = row_y[row] if side == 0 else south_y[row]
			var room_h: int = row_n[row] if side == 0 else row_s[row]
			var x := zx
			for i in DUNGEON_ROOMS_PER_ROW:
				var rw: int = ws[i]
				_carve_rect(x, ry, x + rw, ry + room_h)
				var ri := rooms.size()
				rooms.append(Rect2(x * CELL, ry * CELL, rw * CELL, room_h * CELL))
				var t := ""
				if z == 0 and ri == first_room:
					t = "hall"          # 首区（中庭）北排第一间
				elif z == 3 and ri == first_room + 1:
					t = "stair"         # 末区（深处）第二间
				else:
					t = _pick_hell_type() if GameState.world >= 3 else _pick_dungeon_type()
				room_types.append(t)
				room_names.append(String(type_defs[t]["name"]))
				explored.append(false)
				for yy in range(ry, ry + room_h):
					for xx in range(x, x + rw):
						_room_cell[yy * gw + xx] = ri

				# 门：北排开在下墙，南排开在上墙（与第一层同一套 door 语义）
				var wall_y := ry + room_h if side == 0 else ry - WALL_INT
				var dx := rng.randi_range(x + 2, x + rw - DOOR_W - 1)
				_carve_rect(dx, wall_y, dx + DOOR_W, wall_y + WALL_INT)
				doors.append({
					"pos": Vector2((dx + DOOR_W * 0.5) * CELL, (wall_y + 0.5) * CELL),
					"axis": "h",
					"dir": -1.0 if side == 0 else 1.0,
					"width": DOOR_W * CELL,
				})
				x += rw + WALL_INT

	# --- 5. 区走廊 ↔ 主脊：每区一道 2 格门（区间连接走廊 + 门）---
	for z in DUNGEON_ZONES:
		var col := z % 2
		var row := int(z / 2)
		var wall_x := 0
		if col == 0:
			wall_x = zone_x[z] + zone_w[col]        # 左区右墙 = 主脊左墙
		else:
			wall_x = spine_x + DUNGEON_SPINE_W      # 右区左墙 = 主脊右墙
		var oy := rng.randi_range(corr_y[row] + 1, corr_y[row] + DUNGEON_CORRIDOR_H - DOOR_W)
		for k in DOOR_W:
			grid[(oy + k) * gw + wall_x] = FLOOR
		doors.append({
			"pos": Vector2((wall_x + 0.5) * CELL, (oy + DOOR_W * 0.5) * CELL),
			"axis": "v",
			"dir": 1.0 if col == 0 else -1.0,
			"width": DOOR_W * CELL,
		})

	_finalize_layout()

## 计算房间的「纵深」并分配角色。
##
## 关键：深度必须与布局无关。这里用导航图（nav_points / nav_links）做多源 BFS，
## 而不是"房间中心到楼梯房的直线距离"——以后地图换成多走廊/环形/房间套房间/
## 多层结构时，这套算法不需要改。
##
## allow_safe=false 用于教学关：教学图小且需要确定性，不放安全屋。
func _compute_roles(allow_safe := true) -> void:
	room_roles.clear()
	room_depth.clear()
	room_roles.resize(rooms.size())
	room_roles.fill("normal")
	room_depth.resize(rooms.size())
	room_depth.fill(-1)
	safe_room_index = -1
	safe_room_indices.clear()
	entry_room_index = -1
	boss_room_index = -1
	treasure_room_index = -1
	main_path_rooms.clear()
	if rooms.is_empty() or nav_points.is_empty():
		return

	# 起点：楼梯间（真正上楼的位置），没有就用大厅
	var anchor := room_types.find("stair")
	if anchor < 0:
		anchor = room_types.find("hall")
	if anchor < 0:
		anchor = 0

	# 多源 BFS：以"落在楼梯房内的所有导航点"为源
	var n := nav_points.size()
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var queue: PackedInt32Array = PackedInt32Array()
	for i in n:
		if room_index_at(nav_points[i]) == anchor:
			dist[i] = 0
			queue.append(i)
	if queue.is_empty():
		# 兜底：房内没有导航点时取最近的一个，避免整层没有深度
		var best := -1
		var bd := INF
		var ac := _walkable_center(rooms[anchor], anchor)
		for i in n:
			var d := nav_points[i].distance_to(ac)
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			dist[best] = 0
			queue.append(best)

	var head := 0
	while head < queue.size():
		var pi := queue[head]
		head += 1
		for nb in nav_links[pi]:
			if nb >= 0 and nb < n and dist[nb] < 0:
				dist[nb] = dist[pi] + 1
				queue.append(nb)

	# 房间深度 = 房内导航点的最小 BFS 步数
	for i in n:
		var ri := room_index_at(nav_points[i])
		if ri < 0 or ri >= room_depth.size() or dist[i] < 0:
			continue
		if room_depth[ri] < 0 or dist[i] < room_depth[ri]:
			room_depth[ri] = dist[i]

	var maxd := 0
	for d in room_depth:
		maxd = maxi(maxd, d)
	if maxd <= 0:
		return

	for i in rooms.size():
		if room_types[i] == "stair":
			room_roles[i] = "stair"
		elif room_types[i] == "hall":
			room_roles[i] = "hall"
		elif room_depth[i] >= 0 and float(room_depth[i]) >= float(maxd) * 0.68:
			room_roles[i] = "deep"

	# E2：入口选离楼梯最远的房间，保证一局必须走完整张图
	var entry_i := -1
	var entry_d := -1
	for i in rooms.size():
		if room_roles[i] == "stair" or room_roles[i] == "hall":
			continue
		if room_depth[i] > entry_d:
			entry_d = room_depth[i]
			entry_i = i
	if entry_i >= 0:
		entry_room_index = entry_i
		if entry_i < explored.size():
			explored[entry_i] = true
		exit_pos = _walkable_center(rooms[entry_i], entry_i)

	# E3：沿导航图从入口往楼梯走下坡，记录主路房间（其余是支路）
	main_path_rooms = _trace_main_path(entry_i, n, dist)

	# E4：L4+ 的 Boss 房 = 除入口/楼梯/大厅/安全屋外最深的房间
	if GameState.level >= 4:
		var boss_i := -1
		var boss_d := -1
		for i in rooms.size():
			if room_roles[i] == "stair" or room_roles[i] == "hall" or i == entry_room_index:
				continue
			if i == nested_room_index:
				continue
			if room_depth[i] > boss_d:
				boss_d = room_depth[i]
				boss_i = i
		if boss_i >= 0:
			boss_room_index = boss_i
			room_roles[boss_i] = "boss"
			room_names[boss_i] = "Boss 房"

	if not allow_safe:
		return

	# 安全屋：从第 6 层起才启用；前五层不出现，保持基础关卡的压迫感。
	# 第二层每层 2 间（设计 §8），固定远离主路径；第一层保持原来的 1 间。
	if GameState.level >= SAFE_ROOM_MIN_LEVEL:
		var want := 2 if GameState.world >= 2 else 1
		var strict_main := GameState.world >= 2
		var picked: Array[int] = []
		while picked.size() < want:
			var best := -1
			var best_score := 1.0e9
			for i in rooms.size():
				if room_roles[i] == "stair" or room_roles[i] == "hall" or room_roles[i] == "boss":
					continue
				if i == entry_room_index or i == nested_room_index or picked.has(i):
					continue
				if room_depth[i] <= 0:
					continue
				if strict_main and main_path_rooms.has(i):
					continue
				var r := float(room_depth[i]) / float(maxd)
				var score := absf(r - 0.47)
				if picked.is_empty():
					# 第一间：沿用第一层的中段偏好（0.33~0.62），范围外重罚而不直接排除
					if r < 0.33 or r > 0.62:
						score += 5.0
				else:
					# 第二间：放宽到 0.26~0.74，并尽量与第一间拉开距离
					if r < 0.26 or r > 0.74:
						score += 5.0
					for s in picked:
						var d := rooms[i].get_center().distance_to(rooms[s].get_center())
						if d < CELL * 26.0:
							score += 3.0 * (1.0 - d / (CELL * 26.0))
				if score < best_score:
					best_score = score
					best = i
			if best < 0:
				# 极端图（主路占满/房间太少）：放宽「远离主路」再试一次
				if strict_main:
					strict_main = false
					continue
				break
			picked.append(best)
			room_roles[best] = "safe"
			room_names[best] = "安全屋（禁止答题）"
		for i in picked:
			safe_room_indices.append(i)
		if not picked.is_empty():
			safe_room_index = picked[0]

	# 套间（里间）= 隐藏奖励：直接当宝箱房，不再按主路/深度挑
	if nested_room_index >= 0 and nested_room_index < rooms.size():
		treasure_room_index = nested_room_index
		room_roles[nested_room_index] = "treasure"
		room_names[nested_room_index] = "密室（宝箱）"
		return

	# E4：宝箱房 = 不在主路上的最深支路房
	var tre_i := -1
	var tre_d := -1
	for i in rooms.size():
		if room_roles[i] == "stair" or room_roles[i] == "hall" or i == entry_room_index or room_roles[i] == "safe" or room_roles[i] == "boss":
			continue
		if main_path_rooms.has(i):
			continue
		if room_depth[i] > tre_d:
			tre_d = room_depth[i]
			tre_i = i
	if tre_i < 0:
		for i in rooms.size():
			if room_roles[i] == "stair" or room_roles[i] == "hall" or i == entry_room_index or room_roles[i] == "safe" or room_roles[i] == "boss":
				continue
			tre_i = i
			break
	if tre_i >= 0:
		treasure_room_index = tre_i
		room_roles[tre_i] = "treasure"
		room_names[tre_i] = "宝箱房"

## E3：从入口房间的导航点出发，每次走 dist-1 的邻居，直到楼梯（dist=0）。
func _trace_main_path(start_room: int, n: int, dist: PackedInt32Array) -> Array[int]:
	var out: Array[int] = []
	if start_room < 0 or n <= 0:
		return out
	var cur := -1
	var cur_d := -1
	for pi in n:
		if room_index_at(nav_points[pi]) == start_room and dist[pi] > cur_d:
			cur_d = dist[pi]
			cur = pi
	var guard := 0
	while cur >= 0 and guard < n + 4:
		guard += 1
		var ri := room_index_at(nav_points[cur])
		if ri >= 0 and not out.has(ri):
			out.append(ri)
		if dist[cur] <= 0:
			break
		var next := -1
		for nb in nav_links[cur]:
			if nb >= 0 and nb < n and dist[nb] == dist[cur] - 1:
				next = nb
				break
		cur = next
	return out

## 房间出入口数量。现在每个房间只有 1 个门，所以都是 1；
## 以后做"房间互通门 / 环形地图"时，这个函数直接可用（>=2 表示可绕圈）。
func room_door_count(i: int) -> int:
	if i < 0 or i >= rooms.size():
		return 0
	var near := rooms[i].grow(CELL * 1.5)
	var count := 0
	for d in doors:
		var p: Vector2 = d["pos"]
		if near.has_point(p) and not rooms[i].has_point(p):
			count += 1
	return count

func room_role_at(pos: Vector2) -> String:
	var i := room_index_at(pos)
	if i < 0 or i >= room_roles.size():
		return ""
	return room_roles[i]

## E3：该房间是否在入口→楼梯的主路上。
func is_main_path(i: int) -> bool:
	return main_path_rooms.has(i)

func is_safe_room_at(pos: Vector2) -> bool:
	return is_safe_room_index(room_index_at(pos))

## 第二层每层 2 间安全屋：判定某个房间下标是否安全屋。
func is_safe_room_index(i: int) -> bool:
	if i < 0:
		return false
	if safe_room_indices.has(i):
		return true
	return safe_room_index >= 0 and i == safe_room_index

## 安全屋不能做题：给学生一个"喘息点"，但代价是不能刷题
func study_allowed_at(pos: Vector2) -> bool:
	return not is_safe_room_at(pos)

## 记一个学习点：eff 是「贴着它」的效率，radius 是线性回落到 1.0 的半径（格）。
func _add_study_point(pos: Vector2, eff: float, radius_cells: float, kind := "") -> void:
	study_points.append({
		"pos": pos,
		"eff": eff,
		"radius": maxf(4.0, radius_cells * CELL),
		"kind": kind,
	})

## 当前位置的答题效率：空地 = 1.0，越靠近学习点越接近该点效率（线性）；
## 负向点（<1，比如厕所隔间）越近越差，取 min。
func study_efficiency_at(pos: Vector2) -> float:
	var eff := STUDY_BASE
	for p in study_points:
		var radius: float = p["radius"]
		if radius <= 0.0:
			continue
		var d := pos.distance_to(p["pos"])
		if d >= radius:
			continue
		var t := 1.0 - d / radius
		var target: float = float(p["eff"])
		var v: float = lerpf(STUDY_BASE, target, t)
		if target >= STUDY_BASE:
			eff = maxf(eff, v)
		else:
			eff = minf(eff, v)
	return eff

## 离玩家最近、且已经进入半径的学习点（用于 HUD 提示文案）。
func nearest_study_kind(pos: Vector2) -> String:
	var best := ""
	var bd := INF
	for p in study_points:
		var d := pos.distance_to(p["pos"])
		if d < bd and d < float(p["radius"]):
			bd = d
			best = String(p["kind"])
	return best

func _ensure_stair(north: Array[String], south: Array[String], tail: Array[String]) -> void:
	if north.has("stair") or south.has("stair") or tail.has("stair"):
		return
	var groups: Array = []
	for g in [north, south, tail]:
		if g.size() > 0:
			groups.append(g)
	if groups.is_empty():
		return
	var g: Array = groups[rng.randi_range(0, groups.size() - 1)]
	var idx := rng.randi_range(0, g.size() - 1)
	if g[idx] == "hall":
		idx = (idx + 1) % g.size()
	g[idx] = "stair"

## 保底房型：每层至少各 1 间。hall / stair 是骨架，不许被顶掉。
func _ensure_floor_types(north: Array[String], south: Array[String], tail: Array[String]) -> void:
	_ensure_one_of(north, south, tail, "classroom")
	_ensure_one_of(north, south, tail, "toilet")

func _ensure_one_of(north: Array[String], south: Array[String], tail: Array[String], want: String) -> void:
	var groups: Array = [north, south, tail]
	for g in groups:
		if g.has(want):
			return
	var slots: Array = []
	for g in groups:
		for j in g.size():
			var cur: String = String(g[j])
			if cur != "hall" and cur != "stair":
				slots.append([g, j])
	if slots.is_empty():
		return
	var s: Array = slots[rng.randi_range(0, slots.size() - 1)]
	s[0][s[1]] = want

func _width_sum(types: Array[String], use_min: bool) -> int:
	var s := 0
	for t in types:
		var d: Dictionary = type_defs[t]
		s += int(d["w_min"]) if use_min else int(d["w_max"])
	return s

func _fill_widths(types: Array[String], span: int, left_w: int, right_w: int) -> Array[int]:
	var out: Array[int] = []
	var k := types.size()
	if k == 0:
		return out
	var avail := span - left_w - right_w - (k - 1) * WALL_INT
	var used := 0
	for t in types:
		var mn := int(type_defs[t]["w_min"])
		out.append(mn)
		used += mn
	var extra := avail - used
	var guard := 0
	while extra > 0 and guard < k * 40:
		var j := guard % k
		var mx := int(type_defs[types[j]]["w_max"])
		if out[j] < mx:
			out[j] += 1
			extra -= 1
		guard += 1
	if extra > 0:
		out[k - 1] += extra
	return out

func _carve_rect(x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(maxi(0, y0), mini(gh, y1)):
		for x in range(maxi(0, x0), mini(gw, x1)):
			grid[y * gw + x] = FLOOR

## 套间（里间）：挑一间够大的南北向房间，在里面掏一个独立小房间，
## 只留一道 2 格宽的开口；里间会作为独立房间追加到 rooms/doors 末尾
## （两个数组必须等长且同序，_build_nav 按索引取 doors[i]）。
func _carve_nested_room() -> void:
	if rooms.size() < 7:
		return
	if rng.randf() > 0.65:
		return
	var best := -1
	var best_area := 0
	for i in rooms.size():
		var t: String = room_types[i]
		if t == "hall" or t == "stair":
			continue
		if i >= doors.size() or String(doors[i].get("axis", "h")) != "h":
			continue
		var rr: Rect2 = rooms[i]
		var cw0 := int(round(rr.size.x / CELL))
		var ch0 := int(round(rr.size.y / CELL))
		if cw0 < 22 or ch0 < 16:
			continue
		var area := cw0 * ch0
		if area > best_area:
			best_area = area
			best = i
	if best < 0:
		return

	var r: Rect2 = rooms[best]
	var rx := int(round(r.position.x / CELL))
	var ry := int(round(r.position.y / CELL))
	var cw := int(round(r.size.x / CELL))
	var ch := int(round(r.size.y / CELL))
	var wi := clampi(int(round(cw / 3.0)), 8, 14)
	var hi := clampi(int(round(ch / 2.0)), 6, 11)
	wi = mini(wi, cw - 4)
	hi = mini(hi, ch - 5)
	if wi < 7 or hi < 5:
		return

	var ix := rx + int((cw - wi) / 2)
	var door_dir := float(doors[best].get("dir", -1.0))
	# 门在房间下墙（dir=-1）→ 里间贴上部；门在上墙（dir=1）→ 里间贴下部
	var iy := ry + 1
	var open_below := true
	if door_dir > 0.0:
		iy = ry + ch - 1 - hi
		open_below = false
	if ix - 1 < 0 or iy - 1 < 0 or ix + wi >= gw or iy + hi >= gh:
		return

	# 先把里间连外墙一起填实心，再掏里间地板 + 开口
	for y in range(iy - 1, iy + hi + 1):
		for x in range(ix - 1, ix + wi + 1):
			grid[y * gw + x] = SOLID
			_room_cell[y * gw + x] = -1
	for y in range(iy, iy + hi):
		for x in range(ix, ix + wi):
			grid[y * gw + x] = FLOOR
	var ox := ix + 1 + rng.randi_range(0, maxi(0, wi - 3))
	var oy := iy + hi if open_below else iy - 1
	for k in DOOR_W:
		grid[oy * gw + ox + k] = FLOOR
		_room_cell[oy * gw + ox + k] = -1

	var idx := rooms.size()
	var inner := Rect2(ix * CELL, iy * CELL, wi * CELL, hi * CELL)
	rooms.append(inner)
	var itype := _pick_nested_type()
	room_types.append(itype)
	room_names.append(String(type_defs[itype]["name"]))
	explored.append(false)
	for y in range(iy, iy + hi):
		for x in range(ix, ix + wi):
			_room_cell[y * gw + x] = idx
	nested_room_index = idx
	nested_rect = inner
	nested_parent = best
	doors.append({
		"pos": Vector2((ox + DOOR_W * 0.5) * CELL, (oy + 0.5) * CELL),
		"axis": "h",
		"dir": -1.0 if open_below else 1.0,
		"width": DOOR_W * CELL,
	})

func _pick_nested_type() -> String:
	var pool: Array[String] = ["storage", "library", "office", "lab", "medical", "broadcast", "classroom"]
	return pool[rng.randi_range(0, pool.size() - 1)]

## 环路：同排相邻两间房之间多开一道 2 格通道（不新增房间，只多一条逃生路线）。
func _carve_loop_passage() -> void:
	if rooms.size() < 8:
		return
	if rng.randf() > 0.5:
		return
	var pairs: Array = []
	for i in rooms.size():
		if room_types[i] == "hall" or i == nested_room_index:
			continue
		for j in range(i + 1, rooms.size()):
			if room_types[j] == "hall" or j == nested_room_index:
				continue
			var a: Rect2 = rooms[i]
			var b: Rect2 = rooms[j]
			if absf(a.position.y - b.position.y) > 1.0 or absf(a.size.y - b.size.y) > 1.0:
				continue
			var gap := b.position.x - a.end.x
			if gap < CELL - 1.0 or gap > CELL + 1.0:
				continue
			if a.size.x < CELL * 12.0 or b.size.x < CELL * 12.0:
				continue
			pairs.append([i, j])
	if pairs.is_empty():
		return
	var pair: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
	var ia := int(pair[0])
	var ib := int(pair[1])
	var ra: Rect2 = rooms[ia]
	var wall_x := int(round(ra.end.x / CELL))
	var y0 := int(round(ra.position.y / CELL)) + 2
	var y1 := int(round(ra.end.y / CELL)) - 3
	if y1 - y0 < 4:
		return
	var gy := rng.randi_range(y0, y1)
	for k in DOOR_W + 2:
		var cy := gy - 1 + k
		if wall_x < 0 or cy < 0 or wall_x >= gw or cy >= gh:
			return
		if grid[cy * gw + wall_x] == FLOOR:
			return
	for k in DOOR_W:
		var cy2 := gy + k
		grid[cy2 * gw + wall_x] = FLOOR
		# 门洞地面跟着 A 房的地板图案走，不像走廊
		_room_cell[cy2 * gw + wall_x] = ia
	passage_rects.append(Rect2(wall_x * CELL, gy * CELL, CELL, DOOR_W * CELL))
	passage_owner.append(ia)
	passage_other.append(ib)

## 把整张图整体平移到右下 pad 格，并在四周补满实心（建筑实体）。
## 参考项目 PixelGame 的做法是「相机底色 = 纯色，地图外什么都不画」；
## 本作因为房间要居中、镜头会贴到地图边，所以把「外面」补成实心砖墙，视觉上更像教学楼内部。
func _pad_map(pad: int) -> void:
	if pad <= 0 or gw <= 0:
		return
	var off := Vector2(pad * CELL, pad * CELL)
	var ngw := gw + pad * 2
	var ngh := gh + pad * 2
	var ngrid := PackedByteArray()
	ngrid.resize(ngw * ngh)
	ngrid.fill(SOLID)
	var nroom := PackedInt32Array()
	nroom.resize(ngw * ngh)
	nroom.fill(-1)
	for y in gh:
		for x in gw:
			ngrid[(y + pad) * ngw + (x + pad)] = grid[y * gw + x]
			nroom[(y + pad) * ngw + (x + pad)] = _room_cell[y * gw + x]
	grid = ngrid
	_room_cell = nroom
	gw = ngw
	gh = ngh
	world_rect = Rect2(0, 0, gw * CELL, gh * CELL)
	for i in rooms.size():
		rooms[i] = Rect2(rooms[i].position + off, rooms[i].size)
	corridor_rect = Rect2(corridor_rect.position + off, corridor_rect.size)
	tail_corridor_rect = Rect2(tail_corridor_rect.position + off, tail_corridor_rect.size)
	for i in corridor_rects.size():
		corridor_rects[i] = Rect2(corridor_rects[i].position + off, corridor_rects[i].size)
	for i in zone_rects.size():
		zone_rects[i] = Rect2(zone_rects[i].position + off, zone_rects[i].size)
	for i in doors.size():
		doors[i]["pos"] = Vector2(doors[i]["pos"]) + off
	for i in windows.size():
		var wr: Rect2 = windows[i]["rect"]
		windows[i]["rect"] = Rect2(wr.position + off, wr.size)
	for i in stair_rects.size():
		stair_rects[i] = Rect2(stair_rects[i].position + off, stair_rects[i].size)
	for i in passage_rects.size():
		passage_rects[i] = Rect2(passage_rects[i].position + off, passage_rects[i].size)
	if nested_rect.size.x > 0.0:
		nested_rect = Rect2(nested_rect.position + off, nested_rect.size)
	exit_pos += off

## 实际内容（房间 + 走廊段）的包围盒：小地图用它，避免把四周补的实体留白算进去。
func content_rect() -> Rect2:
	var r := Rect2()
	var first := true
	for room in rooms:
		r = room if first else r.merge(room)
		first = false
	for seg in corridor_segments:
		r = seg if first else r.merge(seg)
		first = false
	if first:
		return world_rect
	return r

func _build_walls() -> void:
	var near := PackedByteArray()
	near.resize(grid.size())
	near.fill(0)
	for y in gh:
		for x in gw:
			var i := y * gw + x
			if grid[i] != SOLID:
				continue
			var adj := false
			if x > 0 and grid[i - 1] == FLOOR:
				adj = true
			elif x < gw - 1 and grid[i + 1] == FLOOR:
				adj = true
			elif y > 0 and grid[i - gw] == FLOOR:
				adj = true
			elif y < gh - 1 and grid[i + gw] == FLOOR:
				adj = true
			if adj:
				near[i] = 1

	var used := PackedByteArray()
	used.resize(grid.size())
	used.fill(0)
	for y in gh:
		for x in gw:
			var i := y * gw + x
			if near[i] == 0 or used[i] == 1:
				continue
			var w := 1
			while x + w < gw and near[i + w] == 1 and used[i + w] == 0:
				w += 1
			var h := 1
			while y + h < gh:
				var ok := true
				for xx in w:
					var j := (y + h) * gw + x + xx
					if near[j] == 0 or used[j] == 1:
						ok = false
						break
				if not ok:
					break
				h += 1
			for yy in h:
				for xx in w:
					used[(y + yy) * gw + x + xx] = 1
			wall_rects.append(Rect2(x * CELL, y * CELL, w * CELL, h * CELL))

func _build_tiles() -> void:
	var c := int(CELL)
	var slots := TYPE_ORDER.size() + 1  # +走廊
	var cols := maxi(slots * FLOOR_VARIANTS, slots * 16) + 1  # +1 列纯黑实心砖
	var solid_col := cols - 1
	var img := Image.create(cols * c, c * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.12, 0.13, 0.16))
	# 第三层：走廊与地图外实体整体压暗压紫，别用学校那套浅色
	var corr_color: Color = HELL_CORRIDOR_COLOR if GameState.world >= 3 else CORRIDOR_COLOR
	var corr_wall: Color = HELL_CORRIDOR_WALL if GameState.world >= 3 else CORRIDOR_WALL

	# 第 0 行：地板（每个房型 FLOOR_VARIANTS 种图案）
	for i in TYPE_ORDER.size():
		var tname := String(TYPE_ORDER[i])
		var base: Color = _hell_color(tname, "color") if GameState.world >= 3 \
			else type_defs[tname]["color"]
		var style := _floor_style(tname)
		for v in FLOOR_VARIANTS:
			_paint_floor_tile(img, i * FLOOR_VARIANTS + v, 0, base, v, level_seed + i * 977 + v * 31, style)
	for v in FLOOR_VARIANTS:
		_paint_floor_tile(img, TYPE_ORDER.size() * FLOOR_VARIANTS + v, 0, corr_color,
				v, level_seed + 4242 + v * 31, _floor_style(CORRIDOR_TYPE))
	# 走廊没被选中的图案位也填上走廊色，避免取到黑格
	for cx in range(TYPE_ORDER.size() * FLOOR_VARIANTS + FLOOR_VARIANTS, cols):
		img.fill_rect(Rect2i(cx * c, 0, c, c), corr_color)

	# 第 1 行：墙砖（每个房型 16 种邻接遮罩）
	for i in slots:
		var wb: Color
		if i < TYPE_ORDER.size():
			var tname := String(TYPE_ORDER[i])
			wb = _hell_color(tname, "wall") if GameState.world >= 3 else type_defs[tname]["wall"]
		else:
			wb = corr_wall
		for mask in 16:
			_paint_wall_tile(img, i * 16 + mask, 1, wb, mask)
	# 最后一列：地图外的「建筑实体」深色砖纹（不是纯黑，避免看着像一块黑幕）
	_paint_solid_tile(img, solid_col, 1, Color(0.145, 0.155, 0.185))

	var ts := TileSet.new()
	ts.tile_size = Vector2i(c, c)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(c, c)
	for row in 2:
		for cx in range(cols):
			src.create_tile(Vector2i(cx, row))
	ts.add_source(src, 0)

	var holder := Node2D.new()
	holder.name = "Tiles"
	holder.z_index = -8
	add_child(holder)

	_floor_layer = TileMapLayer.new()
	_floor_layer.name = "FloorLayer"
	_floor_layer.tile_set = ts
	_floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor_layer.z_index = 0
	holder.add_child(_floor_layer)

	var shadow := WallShadow.new()
	shadow.name = "WallShadow"
	shadow.rects = wall_rects
	shadow.z_index = 1
	holder.add_child(shadow)
	shadow.queue_redraw()

	_wall_layer = TileMapLayer.new()
	_wall_layer.name = "WallLayer"
	_wall_layer.tile_set = ts
	_wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wall_layer.z_index = 2
	holder.add_child(_wall_layer)

	var type_index := {}
	for i in TYPE_ORDER.size():
		type_index[TYPE_ORDER[i]] = i
	var corridor_slot := TYPE_ORDER.size()
	for y in gh:
		for x in gw:
			var i := y * gw + x
			var cell := Vector2i(x, y)
			if grid[i] != FLOOR:
				_wall_layer.set_cell(cell, 0, Vector2i(solid_col, 1))
				continue
			var ri := _room_cell[i]
			var slot := corridor_slot
			if ri >= 0:
				slot = int(type_index[room_types[ri]])
			var pat := _floor_pat(TYPE_ORDER[slot] if slot < TYPE_ORDER.size() else CORRIDOR_TYPE)
			var h := (x * 73856093) ^ (y * 19349663) ^ (level_seed * 83492791) ^ (slot * 668265263)
			h = h & 0x7fffffff
			var v: int = int(pat[h % pat.size()])
			_floor_layer.set_cell(cell, 0, Vector2i(slot * FLOOR_VARIANTS + v, 0))
	for r in wall_rects:
		for y in range(int(r.position.y / CELL), int(r.end.y / CELL)):
			for x in range(int(r.position.x / CELL), int(r.end.x / CELL)):
				var mask := 0
				if y > 0 and grid[(y - 1) * gw + x] != FLOOR:
					mask |= 1
				if x < gw - 1 and grid[y * gw + x + 1] != FLOOR:
					mask |= 2
				if y < gh - 1 and grid[(y + 1) * gw + x] != FLOOR:
					mask |= 4
				if x > 0 and grid[y * gw + x - 1] != FLOOR:
					mask |= 8
				var wslot := _wall_slot_at(x, y, type_index, corridor_slot)
				_wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(wslot * 16 + mask, 1))

## 每种房型允许的地板图案（见 FLOOR_VARIANTS 注释）。
func _floor_pat(t: String) -> Array:
	if GameState.world >= 3:
		return _hell_floor_pat(t)
	match t:
		"classroom", "library":
			return [2, 2, 3, 4, 5]
		"lab", "medical", "office", "toilet":
			return [0, 0, 1, 3, 4]
		"storage", "broadcast":
			return [1, 3, 4, 5]
		"stair":
			return [1, 3, 5]
		"hall":
			return [0, 2, 3, 4]
		"cell", "torture":
			return [1, 3, 5]
		"altar":
			return [3, 3, 4, 5]
	return [0, 1, 3, 4]

## 房间类型 -> Tilemancer 图集行（木/方砖/水泥/石块/沙/地毯）
func _floor_style(t: String) -> int:
	# 第三层：整层换地狱图集（灰度行 0 石砌 / 1 肉褶 / 2 血管 / 3 骨板 / 4 粘膜 / 5 酸蚀）。
	# hall/stair/corridor 是结构件不是「学校房间」，地狱里同样换皮，不留学校残片。
	if GameState.world >= 3:
		return _hell_floor_style(t)
	match t:
		"classroom":
			return FLOOR_STYLE_CLASSROOM_WOOD
		"library":
			return FLOOR_STYLE_WOOD
		"lab", "medical", "toilet", "broadcast":
			return FLOOR_STYLE_TILE
		"office", "storage", "stair":
			return FLOOR_STYLE_CONCRETE
		"hall":
			return FLOOR_STYLE_CARPET
		"corridor":
			return FLOOR_STYLE_TILE
		"cell", "torture", "altar":
			return FLOOR_STYLE_STONE
	return FLOOR_STYLE_CONCRETE

## 第三层房型色：从 HELL_ROOM_COLORS 取，取不到就退回第二层的 type_defs（比如 corridor）。
func _hell_color(t: String, key: String) -> Color:
	if HELL_ROOM_COLORS.has(t) and (HELL_ROOM_COLORS[t] as Dictionary).has(key):
		return (HELL_ROOM_COLORS[t] as Dictionary)[key]
	return type_defs[t][key] if type_defs.has(t) and type_defs[t].has(key) else Color.WHITE

## 第三层房型 -> 地狱图集行。
## 石房（牢房/刑房/祭坛/刑具库/狱吏室）用石砌；器官房按器官走肉/血管/骨/粘膜/酸蚀。
func _hell_floor_style(t: String) -> int:
	match t:
		"cell", "torture", "altar", "forge", "jailer":
			return HELL_STYLE_STONE
		"ossuary", "marrow":
			return HELL_STYLE_BONE
		"bloodpool", "heart":
			return HELL_STYLE_VESSEL
		"stomach":
			return HELL_STYLE_ACID
		"lung", "womb":
			return HELL_STYLE_FLESH
		"eye":
			return HELL_STYLE_MUCOSA
		"hall", "stair":
			return HELL_STYLE_STONE
		"corridor":
			# 走廊 11F 起混入血管廊，15F 基本全是（设计 5.4）
			return HELL_STYLE_VESSEL if GameState.level >= 13 else HELL_STYLE_STONE
	return HELL_STYLE_STONE

## 第三层地板图案变体：每种房型固定一组，保证同一间房地面是同一种材质。
func _hell_floor_pat(t: String) -> Array:
	match t:
		"cell", "torture", "forge", "jailer", "hall", "stair", "corridor":
			return [0, 1, 2, 3, 4, 5]
		"altar":
			return [2, 2, 3, 4, 5]
		"ossuary", "marrow":
			return [1, 2, 3, 4, 5]
		"bloodpool", "heart":
			return [0, 1, 2, 4, 5]
		"stomach":
			return [1, 2, 3, 4, 5]
		"lung", "womb":
			return [0, 1, 3, 4, 5]
		"eye":
			return [1, 2, 3, 5]
	return [0, 1, 2, 3, 4, 5]

## 从 Tilemancer 风格图集取一块地砖，按房间基色着色后贴进目标图。
func _paint_floor_tile(img: Image, col: int, row: int, base: Color, variant: int, _seed_v: int, style: int = FLOOR_STYLE_TILE) -> void:
	var c := int(CELL)
	if style == FLOOR_STYLE_CLASSROOM_WOOD:
		_paint_classroom_wood_tile(img, col, row, variant)
		return
	# 第三层整层换地狱图集（灰度行见 HELL_STYLE_*）；两张图集都是 6 行 x 6 变体，尺寸一致。
	# 两个缓存分开存，跨层切换（5F -> 11F）时不会拿到上一层的图。
	var atlas_img: Image
	if GameState.world >= 3:
		if _hell_floor_atlas_img == null:
			_hell_floor_atlas_img = HELL_ATLAS.get_image()
		atlas_img = _hell_floor_atlas_img
	else:
		if _floor_atlas_img == null:
			_floor_atlas_img = FLOOR_ATLAS.get_image()
		atlas_img = _floor_atlas_img
	var src := atlas_img.get_region(Rect2i((variant % FLOOR_VARIANTS) * c, style * c, c, c))
	if src.get_width() != c or src.get_height() != c:
		src.resize(c, c, Image.INTERPOLATE_NEAREST)
	for y in c:
		for x in c:
			var p := src.get_pixel(x, y)
			src.set_pixel(x, y, Color(base.r * p.r, base.g * p.g, base.b * p.b, 1.0))
	img.blit_rect(src, Rect2i(0, 0, c, c), Vector2i(col * c, row * c))

## 普通教室使用明亮暖橡木色短拼板，不再把灰褐图集染成发暗的方砖感。
func _paint_classroom_wood_tile(img: Image, col: int, row: int, variant: int) -> void:
	var c := int(CELL)
	var ox := col * c
	var oy := row * c
	var board_h := 10
	var tone := 1.0 + float(variant % 3 - 1) * 0.035
	var oak := Color(0.78, 0.54, 0.35) * tone
	var dark_grain := Color(0.55, 0.34, 0.21)
	var light_grain := Color(0.90, 0.68, 0.47)
	for board in range(ceili(float(c) / float(board_h))):
		var by := board * board_h
		var bh := mini(board_h, c - by)
		var board_tone := 1.0 + (0.035 if board % 2 == 0 else -0.035)
		var plank_color := oak * board_tone
		img.fill_rect(Rect2i(ox, oy + by, c, bh), plank_color)
		img.fill_rect(Rect2i(ox, oy + by, c, 1), light_grain)
		img.fill_rect(Rect2i(ox, oy + by + bh - 1, c, 1), dark_grain)
		var grain_x := (variant * 7 + board * 11) % (c - 7)
		var grain_y := by + 2 + variant % 3
		img.fill_rect(Rect2i(ox + grain_x, oy + grain_y, 5 + variant % 3, 1), dark_grain)
		img.fill_rect(Rect2i(ox + grain_x + 2, oy + grain_y + 1, 3, 1), light_grain)
		if variant % 3 == 0 and board == 1:
			img.fill_rect(Rect2i(ox + (grain_x + 4) % (c - 2), oy + by + 5, 2, 1), dark_grain)

func _paint_wall_tile(img: Image, col: int, row: int, base: Color, mask: int) -> void:
	var c := int(CELL)
	var ox := col * c
	var oy := row * c
	img.fill_rect(Rect2i(ox, oy, c, c), base)
	var mortar := base.darkened(0.17)
	var bh := c / 4
	for k in range(1, 4):
		img.fill_rect(Rect2i(ox, oy + k * bh - 1, c, 1), mortar)
	for k in 4:
		var off := 0 if k % 2 == 0 else c / 2
		var sx := ox + off + c / 2
		if sx < ox + c:
			img.fill_rect(Rect2i(sx, oy + k * bh, 1, bh), mortar)
	if mask & 1 == 0:
		img.fill_rect(Rect2i(ox, oy, c, 1), WALL_EDGE_COLOR)
		img.fill_rect(Rect2i(ox + 1, oy + 1, c - 2, 2), WALL_TOP_COLOR)
	if mask & 2 == 0:
		img.fill_rect(Rect2i(ox + c - 1, oy, 1, c), WALL_EDGE_COLOR)
	if mask & 4 == 0:
		img.fill_rect(Rect2i(ox, oy + c - 1, c, 1), WALL_EDGE_COLOR)
	if mask & 8 == 0:
		img.fill_rect(Rect2i(ox, oy, 1, c), WALL_EDGE_COLOR)

## 地图外的建筑实体砖纹：比墙砖暗、比纯黑亮一点，能看出是「墙体」而不是黑幕。
func _paint_solid_tile(img: Image, col: int, row: int, base: Color) -> void:
	var c := int(CELL)
	var ox := col * c
	var oy := row * c
	img.fill_rect(Rect2i(ox, oy, c, c), base)
	var mortar := base.darkened(0.25)
	var bh := c / 4
	for k in range(1, 4):
		img.fill_rect(Rect2i(ox, oy + k * bh - 1, c, 1), mortar)
	for k in 4:
		var off := 0 if k % 2 == 0 else c / 2
		var sx := ox + off + c / 2
		if sx < ox + c:
			img.fill_rect(Rect2i(sx, oy + k * bh, 1, bh), mortar)

## 墙格属于哪一侧：优先取相邻地板所属房型，否则用走廊色。
func _wall_slot_at(x: int, y: int, tindex: Dictionary, corr_slot: int) -> int:
	var offs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for o in offs:
		var nx: int = x + o.x
		var ny: int = y + o.y
		if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
			continue
		var i := ny * gw + nx
		if grid[i] != FLOOR:
			continue
		var ri := _room_cell[i]
		if ri >= 0 and tindex.has(room_types[ri]):
			return int(tindex[room_types[ri]])
		return corr_slot
	return corr_slot

func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	for r in wall_rects:
		var shape := CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = r.size
		shape.shape = rect_shape
		shape.position = r.get_center()
		body.add_child(shape)

func _build_nav() -> void:
	# 房间门节点 + 房中心。doors 与 rooms 同长同序（第一层/第二层都成立）。
	var door_nav: Array[int] = []
	var door_axis: Array[String] = []
	for i in rooms.size():
		var d: Vector2 = doors[i]["pos"]
		var di := _add_nav_point(d, true)
		var c := _walkable_center(rooms[i], i)
		var ci := _add_nav_point(c, false)
		_link(di, ci)
		door_nav.append(di)
		door_axis.append(String(doors[i].get("axis", "h")))
	# 第二层：区走廊→主脊的额外门不占房间索引，但同样要有门节点，
	# 否则两条走廊的导航链会各自断开（深度 BFS / 刷怪点都会失效）。
	for i in range(rooms.size(), doors.size()):
		var di := _add_nav_point(Vector2(doors[i]["pos"]), true)
		door_nav.append(di)
		door_axis.append(String(doors[i].get("axis", "h")))

	# 走廊导航链：第二层逐条 corridor_rects；第一层退回单走廊 + L 形尾巴。
	if not corridor_rects.is_empty():
		for r in corridor_rects:
			_nav_chain_for_rect(r)
	else:
		var main_chain := _nav_chain_for_rect(corridor_rect)
		if is_l_shape and tail_corridor_rect.size.y > CELL:
			var tail_chain := _nav_chain_for_rect(tail_corridor_rect)
			if not tail_chain.is_empty():
				var first := tail_chain[0]
				var best := -1
				var bd := INF
				for ci in main_chain:
					var d := nav_points[first].distance_to(nav_points[ci])
					if d < bd and line_clear(nav_points[first], nav_points[ci]):
						bd = d
						best = ci
				if best < 0 and not main_chain.is_empty():
					best = main_chain[main_chain.size() - 1]
				if best >= 0:
					_link(first, best)

	# 每道门往「门两侧」各连一个最近走廊节点：
	# 房间门只有一侧是走廊（另一侧靠房中心连线），区间门两侧都是走廊。
	for k in door_nav.size():
		var di := door_nav[k]
		var axis := door_axis[k]
		var p := nav_points[di]
		var a := _nearest_nav_side(p, true, di, axis, -1)
		var b := _nearest_nav_side(p, true, di, axis, 1)
		if a >= 0:
			_link(di, a)
		if b >= 0 and b != a:
			_link(di, b)
		if a < 0 and b < 0:
			var j := _nearest_nav(p, true, di)
			if j >= 0:
				_link(di, j)

## 沿一条走廊的中心线铺导航点（每 3 格一个），并把相邻点连起来。
## 横走廊取 y 中心、竖走廊取 x 中心；返回这条链的节点下标。
func _nav_chain_for_rect(r: Rect2) -> Array[int]:
	var out: Array[int] = []
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return out
	if r.size.x >= r.size.y:
		var cy := (r.position.y + r.end.y) * 0.5
		var x := r.position.x + CELL
		while x < r.end.x - CELL * 0.5:
			var p := Vector2(x, cy)
			if is_walkable(p):
				var idx := _add_nav_point(p, true)
				if not out.is_empty():
					_link(out[out.size() - 1], idx)
				out.append(idx)
			x += CELL * 3.0
	else:
		var cx := (r.position.x + r.end.x) * 0.5
		var y := r.position.y + CELL
		while y < r.end.y - CELL * 0.5:
			var p := Vector2(cx, y)
			if is_walkable(p):
				var idx := _add_nav_point(p, true)
				if not out.is_empty():
					_link(out[out.size() - 1], idx)
				out.append(idx)
			y += CELL * 3.0
	return out

## 门节点专用：只在门轴的一侧找走廊节点（side = -1 / +1）。
func _nearest_nav_side(p: Vector2, corridor_only: bool, exclude: int, axis: String, side: int) -> int:
	var best := -1
	var bd := INF
	for i in nav_points.size():
		if i == exclude:
			continue
		if corridor_only and not nav_is_corridor[i]:
			continue
		var q := nav_points[i]
		var off := (q.y - p.y) if axis == "h" else (q.x - p.x)
		if off * side < 0.0:
			continue
		if p.distance_to(q) <= CELL * 0.6:
			continue
		var d := p.distance_to(q)
		if d < bd and line_clear(p, q):
			bd = d
			best = i
	if best >= 0:
		return best
	# 兜底：忽略视线，避免个别门（贴墙/门洞）没有导航连线
	for i in nav_points.size():
		if i == exclude:
			continue
		if corridor_only and not nav_is_corridor[i]:
			continue
		var q := nav_points[i]
		var off := (q.y - p.y) if axis == "h" else (q.x - p.x)
		if off * side < 0.0:
			continue
		var d := p.distance_to(q)
		if d < bd:
			bd = d
			best = i
	return best

func _add_nav_point(p: Vector2, is_corr: bool) -> int:
	nav_points.append(p)
	nav_links.append([])
	nav_is_corridor.append(is_corr)
	return nav_points.size() - 1

func _link(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0:
		return
	if not nav_links[a].has(b):
		nav_links[a].append(b)
	if not nav_links[b].has(a):
		nav_links[b].append(a)

func _nearest_nav(p: Vector2, corridor_only: bool, exclude: int) -> int:
	var best := -1
	var bd := INF
	for i in nav_points.size():
		if i == exclude:
			continue
		if corridor_only and not nav_is_corridor[i]:
			continue
		var d := p.distance_to(nav_points[i])
		if d < bd and line_clear(p, nav_points[i]):
			bd = d
			best = i
	if best < 0:
		for i in nav_points.size():
			if i == exclude:
				continue
			if corridor_only and not nav_is_corridor[i]:
				continue
			var d := p.distance_to(nav_points[i])
			if d < bd:
				bd = d
				best = i
	return best

func _build_doors() -> void:
	for d in doors:
		var door: Node2D = DOOR_SCRIPT.new()
		add_child(door)
		door.setup(self, d["pos"], d["axis"], d["dir"], d["width"])
		door_nodes.append(door)
	refresh_door_blockers()

func refresh_door_blockers() -> void:
	closed_door_rects.clear()
	for d in door_nodes:
		if is_instance_valid(d) and d.is_closed():
			closed_door_rects.append(d.door_rect_world())

func door_blocks_point(p: Vector2) -> bool:
	for r in closed_door_rects:
		if r.has_point(p):
			return true
	return false

func _spawn_furniture() -> void:
	desks.clear()
	box_rects.clear()
	stall_rects.clear()
	toilets.clear()
	furniture.resize(grid.size())
	furniture.fill(0)
	reserved.resize(grid.size())
	reserved.fill(0)
	for p in nav_points:
		_reserve_cells(p, 1)
	for d in doors:
		_reserve_cells(d["pos"], 2)
	_reserve_cells(exit_pos, 2)

	# 大件优先占位（挡路的先定），课桌/箱子再绕开它们
	big_items.clear()
	big_rects.clear()
	_spawn_big_items()

	for i in rooms.size():
		var t := room_types[i]
		var eff: float = type_defs[t]["eff"]
		var role: String = room_roles[i] if i < room_roles.size() else "normal"
		# 风险梯度：越深收益越高、大厅更安全、安全屋不摆课桌
		match role:
			"deep":
				eff *= 1.35
			"hall":
				eff *= 0.8
			"safe":
				eff = 0.0
		if role == "safe":
			continue
		match t:
			"classroom", "office", "lab":
				# 课桌/工位/实验台都按整行整列摆
				_place_desk_grid(i, eff)
			"library":
				# 阅读桌只占中间几排，四周留给书架
				_place_desk_grid(i, eff, false, 3)
			"toilet":
				# 厕所只有隔间 + 坐便器，不摆课桌
				_place_toilet_stalls(i)
			"stair":
				_add_study_point(rooms[i].get_center(), 0.90, 1.8, "台阶")
			"storage":
				for j in rng.randi_range(3, 6):
					var br := _pick_box_rect(i)
					if br.size.x <= 0.0:
						break
					_mark_furniture(br)
					box_rects.append(br)
			"cell":
				# 牢房：低效学习点（0.8）+ 箱子（宝箱怪会藏在这里）
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.2, "牢房")
				for j in rng.randi_range(1, 3):
					var cbr := _pick_box_rect(i)
					if cbr.size.x <= 0.0:
						break
					_mark_furniture(cbr)
					box_rects.append(cbr)
			"torture":
				# 刑房：负向学习点（0.5），靠得越近越写不下去
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.4, "刑具")
			"altar":
				# 祭坛：全层最高效（1.6），代价是污染（main 按房型加）
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "祭坛")
				_place_desk_grid(i, eff, false, 2)
			"forge":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "铁砧")
			"jailer":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "账本桌")
			"ossuary":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.1, "骨桌")
			"bloodpool":
				# 负向点：池沿湿滑，eff 只有 0.75，站上去不划算
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.4, "池沿")
			"heart":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.2, "瓣膜石台")
			"stomach":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "胃壁凹台")
			"lung":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "支气管平台")
			"marrow":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "骨梁桌")
			"eye":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.0, "视神经台")
			"womb":
				_add_study_point(_walkable_center(rooms[i], i), eff, 2.1, "胎盘床")
			_:
				pass
	_build_box_collision()
	_spawn_decor()

## 课桌按「整行整列」摆：四周留边，列距 5 格、行距 4 格，列数够时中间留一条竖向过道。
## 同一个房间的桌子全部对齐到同一套列/行网格上，所以看起来是排排列列的。
func _place_desk_grid(room_i: int, eff: float, sparse := false, max_rows := 7) -> void:
	var r: Rect2 = rooms[room_i]
	var x0 := int(round(r.position.x / CELL)) + 2
	var y0 := int(round(r.position.y / CELL)) + 2
	var x1 := int(round(r.end.x / CELL)) - 3
	var y1 := int(round(r.end.y / CELL)) - 3
	var dw := 2
	var dh := 1
	var step_x := 6
	var step_y := 5
	if sparse:
		step_x = 7
		step_y = 6
	if x1 - x0 + 1 < dw or y1 - y0 + 1 < dh:
		return
	var cols := maxi(1, int(float(x1 - x0 + 1 - dw) / step_x) + 1)
	var rows := maxi(1, int(float(y1 - y0 + 1 - dh) / step_y) + 1)
	cols = mini(cols, 10)
	rows = mini(rows, max_rows)
	var total_w := (cols - 1) * step_x + dw
	var total_h := (rows - 1) * step_y + dh
	var sx := x0 + maxi(0, int(((x1 - x0 + 1) - total_w) / 2.0))
	var sy := y0 + maxi(0, int(((y1 - y0 + 1) - total_h) / 2.0))
	# 列数够多时，中间那一列空出来当纵向过道
	var aisle := int(cols / 2) if cols >= 5 else -1
	var kind := "课桌"
	match String(room_types[room_i]):
		"office":
			kind = "工位"
		"lab":
			kind = "实验台"
		"library":
			kind = "阅读桌"
	var placed := 0
	for ry in rows:
		for cx in cols:
			if cx == aisle:
				continue
			var gx := sx + cx * step_x
			var gy := sy + ry * step_y
			if not _cells_free(gx, gy, dw, dh, room_i):
				continue
			var rect := Rect2(gx * CELL, gy * CELL, dw * CELL, dh * CELL)
			var blocked := false
			for d in desks:
				if rect.grow(CELL * 0.25).intersects(Rect2(d["rect"])):
					blocked = true
					break
			if blocked:
				continue
			_mark_furniture(rect)
			desks.append({
				"pos": rect.get_center(), "rect": rect, "room": room_i,
				"efficiency": eff, "occupied": false,
			})
			_add_study_point(rect.get_center(), eff, 2.5, kind)
			placed += 1
			if placed >= 30:
				return

## 厕所：沿北墙排一排隔间（每间 3 格宽 × 4 格深），每间一个坐便器。
func _place_toilet_stalls(room_i: int) -> void:
	var r: Rect2 = rooms[room_i]
	var x0 := int(round(r.position.x / CELL)) + 2
	var x1 := int(round(r.end.x / CELL)) - 2
	var y0 := int(round(r.position.y / CELL)) + 2
	var y1 := int(round(r.end.y / CELL)) - 2
	var stall_w := 3
	var stall_d := 4
	if y1 - y0 + 1 < stall_d or x1 - x0 + 1 < stall_w * 2:
		return
	var cols := mini(6, int(float(x1 - x0 + 1) / stall_w))
	if cols <= 0:
		return
	var total_w := cols * stall_w
	var sx0 := x0 + maxi(0, int(((x1 - x0 + 1) - total_w) / 2.0))
	for k in cols:
		var sx := sx0 + k * stall_w
		# 门/导航点附近不放隔间（否则会把厕所门堵死）
		if not _cells_free(sx, y0, stall_w, stall_d, room_i):
			continue
		# 隔板：不放在最左（贴墙），每间右边界一块
		var px := (sx + stall_w) * CELL - CELL * 0.18
		var pr := Rect2(px, y0 * CELL, CELL * 0.18, stall_d * CELL)
		stall_rects.append(pr)
		# 坐便器：贴在隔间后部（靠北墙）
		var bowl := Rect2(
			(sx + 0.35) * CELL, y0 * CELL + CELL * 0.35,
			(stall_w - 0.7) * CELL, CELL * 1.25)
		toilets.append({"rect": bowl, "room": room_i})
		# 隔间里被熏得心烦：越靠近便器效率越低
		_add_study_point(bowl.get_center(), 0.60, 1.8, "隔间")
	# 门口洗手台：稍微好一点，但也别指望能学进去
	var sink := Vector2(r.get_center().x, (y0 + stall_d + 1.2) * CELL)
	sinks.append(Rect2(sink.x - CELL * 1.1, sink.y - CELL * 0.45, CELL * 2.2, CELL * 0.9))
	_add_study_point(sink, 0.80, 1.6, "洗手台")

## 房型专属大件（贴图家具）：靠墙摆放，solid 的挡路并参与碰撞。
## 同一面墙上有多件时，按「均分槽位」摆（贴墙的一排，不是随机东一个西一个）。
func _spawn_big_items() -> void:
	for i in rooms.size():
		var t := String(room_types[i])
		var role: String = room_roles[i] if i < room_roles.size() else "normal"
		if role == "safe" or t == "stair":
			continue
		var r: Rect2 = rooms[i]
		var cells_w := int(round(r.size.x / CELL))
		var cells_h := int(round(r.size.y / CELL))
		for def in _big_plan(t):
			var wc := int(def.get("w", 2))
			var hc := int(def.get("h", 2))
			if bool(def.get("decal", false)):
				hc = 1
			if cells_w < wc + 2 or cells_h < hc + 2:
				continue
			var count := int(def.get("count", 1))
			for k in count:
				var ok := false
				if _place_big_slot(i, def, k, count):
					ok = true
				else:
					for attempt in 6:
						if _place_big(i, def):
							ok = true
							break
				# 部分家具有学习价值（讲台/诊台/病床/机器/货架…）
				if ok and def.has("study"):
					var last: Dictionary = big_items[big_items.size() - 1]
					_add_study_point(
						(last["rect"] as Rect2).get_center(),
						float(def["study"]),
						float(def.get("study_r", 2.0)),
						String(last.get("sprite", "")))
	# 第三层：每层恰好一张「没塌的课桌」（设计 5.6）
	if GameState.world >= 3:
		_place_intact_desk()

## 偶现课桌：全层唯一还像学校的东西。抽一个非安全屋房间，放**原版**课桌（不腐化），
## 效率 1.55、半径 1.6——全层第二高效，仅次于祭坛。
func _place_intact_desk() -> void:
	var cand: Array[int] = []
	for i in rooms.size():
		var role: String = room_roles[i] if i < room_roles.size() else "normal"
		if role == "safe" or role == "stair" or role == "hall":
			continue
		if String(room_types[i]) == "stair":
			continue
		if rooms[i].size.x < CELL * 10 or rooms[i].size.y < CELL * 7:
			continue
		cand.append(i)
	if cand.is_empty():
		return
	var ri := cand[rng.randi_range(0, cand.size() - 1)]
	var rect := _pick_desk_rect(ri, true)
	if rect.size.x <= 0.0:
		return
	big_items.append({
		"sprite": "desk_small",
		"rect": rect,
		"room": ri,
		"solid": true,
		"decal": false,
		"floor": false,
		"raw": true,   # 走原图，不吃 hell/ 腐化版
	})
	big_rects.append(rect)
	_mark_furniture(rect)
	_add_study_point(rect.get_center(), 1.55, 1.6, "课桌")

## 第 slot/total 件沿墙均分的位置（同一侧的多件排成一排）。
func _place_big_slot(room_i: int, def: Dictionary, slot: int, total: int) -> bool:
	if bool(def.get("decal", false)) or bool(def.get("floor", false)):
		return false
	var side := String(def.get("side", "n"))
	if side == "c":
		return false
	var r: Rect2 = rooms[room_i]
	var wc := int(def.get("w", 2))
	var hc := int(def.get("h", 2))
	var x0 := int(round(r.position.x / CELL))
	var y0 := int(round(r.position.y / CELL))
	var cw := int(round(r.size.x / CELL))
	var ch := int(round(r.size.y / CELL))
	var cx := x0
	var cy := y0
	var wall_off := int(def.get("wall_off", 0))
	if side == "n" or side == "s":
		var span := cw - wc
		var px := x0
		if total <= 1:
			px = x0 + int(span / 2.0)
		else:
			px = x0 + int(round(float(span) * float(slot) / float(total - 1)))
		cx = px
		cy = y0 if side == "n" else y0 + maxi(0, ch - hc)
		if side == "n":
			cy += wall_off
		else:
			cy -= wall_off
	else:
		var span2 := ch - hc
		var py := y0
		if total <= 1:
			py = y0 + int(span2 / 2.0)
		else:
			py = y0 + int(round(float(span2) * float(slot) / float(total - 1)))
		cy = py
		cx = x0 if side == "w" else x0 + maxi(0, cw - wc)
		if side == "w":
			cx += wall_off
		else:
			cx -= wall_off
	return _place_big(room_i, def, Vector2i(cx, cy))

## 每种房型的大件清单：sprite=贴图名、w/h=占格数、side=靠哪面墙(n/s/w/e/c=居中)、
## count=数量、decal=贴墙装饰(不挡路)、floor=贴地件(地毯，画在最底层)。
## 贴图真实图案（见 art/furniture/README.md）：
##   shelf_*=书架、cab_*=双门衣柜/柜、locker=木梯、stool_*=小木桌、desk_office2=素面木桌、
##   chair_*=桌子、desk_small=小桌、crate_stack=点唱机/机器、wardrobe=布帘隔间、
##   plant_*/barrel/canister/box_*=盆栽、poster_c=风景画、poster_d/fence/clock=空画框、
##   rug_*=地毯、bed_*=病床、bed_head=床头板。
func _big_plan(t: String) -> Array:
	# 第三层：家具整套换地狱版（贴图取 art/furniture/hell/，见设计 5.6）。
	# 单开分支而不是改现有条目，免得影响第二层地牢。
	if GameState.world >= 3:
		return _hell_big_plan(t)
	match t:
		"classroom":
			# 讲台 + 后墙书柜 + 黑板画（课桌由网格生成）
			return [
				{"sprite": "desk_office2", "w": 3, "h": 2, "side": "n", "count": 1, "wall_off": 2, "study": 1.10, "study_r": 2.0},
				{"sprite": "shelf_tall", "w": 2, "h": 3, "side": "w", "count": 1},
				{"sprite": "shelf_wide", "w": 3, "h": 2, "side": "e", "count": 1},
				{"sprite": "poster_c", "w": 2, "h": 1, "side": "s", "decal": true, "solid": false},
			]
		"lab":
			# 试剂柜（气味，效率反而低）+ 器材架 + 水槽 + 凳子（实验台由网格生成）
			return [
				{"sprite": "cab_mid", "w": 2, "h": 2, "side": "n", "count": 1, "study": 0.85, "study_r": 1.6},
				{"sprite": "locker", "w": 2, "h": 3, "side": "e", "count": 1, "study": 0.85, "study_r": 1.6},
				{"sprite": "desk_small", "w": 2, "h": 1, "side": "w", "count": 1},
				{"sprite": "stool_a", "w": 1, "h": 1, "side": "s", "count": 2, "study": 1.10, "study_r": 1.5},
				{"sprite": "poster_c", "w": 2, "h": 1, "side": "s", "decal": true, "solid": false},
			]
		"library":
			# 四面书架 + 地毯（阅读桌由网格生成，最多 3 排）
			return [
				{"sprite": "shelf_tall", "w": 2, "h": 3, "side": "w", "count": 1},
				{"sprite": "shelf_tall", "w": 2, "h": 3, "side": "e", "count": 1},
				{"sprite": "shelf_wide", "w": 3, "h": 2, "side": "n", "count": 1},
				{"sprite": "shelf_wide", "w": 3, "h": 2, "side": "s", "count": 1},
				{"sprite": "rug_b", "w": 4, "h": 3, "side": "c", "floor": true, "solid": false},
				{"sprite": "poster_d", "w": 1, "h": 2, "side": "s", "decal": true, "solid": false},
			]
		"medical":
			# 一列病床（效率低）+ 帘子 + 药柜（0.85）+ 诊台（1.15）
			return [
				{"sprite": "bed_a", "w": 2, "h": 2, "side": "w", "count": 3, "study": 0.90, "study_r": 1.6},
				{"sprite": "wardrobe", "w": 2, "h": 2, "side": "s", "count": 2},
				{"sprite": "cab_mid", "w": 2, "h": 2, "side": "e", "count": 1, "study": 0.85, "study_r": 1.6},
				{"sprite": "desk_office2", "w": 3, "h": 2, "side": "s", "count": 1, "study": 1.15, "study_r": 2.0},
				{"sprite": "fence", "w": 1, "h": 1, "side": "n", "decal": true, "solid": false},
			]
		"office":
			# 工位由网格生成；文件柜/饮水机/绿植靠墙
			return [
				{"sprite": "cab_tall", "w": 2, "h": 3, "side": "n", "count": 1},
				{"sprite": "cab_mid", "w": 2, "h": 2, "side": "w", "count": 1},
				{"sprite": "plant_pot", "w": 1, "h": 1, "side": "e", "count": 1},
				{"sprite": "canister", "w": 1, "h": 1, "side": "e", "count": 1},
				{"sprite": "poster_c", "w": 2, "h": 1, "side": "s", "decal": true, "solid": false},
			]
		"storage":
			# 货架 + 旧柜子 + 堆着的旧凳子（0.90），没有课桌
			return [
				{"sprite": "cab_mid", "w": 2, "h": 2, "side": "w", "count": 1},
				{"sprite": "cab_short", "w": 2, "h": 2, "side": "e", "count": 1},
				{"sprite": "locker", "w": 2, "h": 3, "side": "n", "count": 1},
				{"sprite": "shelf_tall", "w": 2, "h": 3, "side": "s", "count": 1},
				{"sprite": "stool_a", "w": 1, "h": 1, "side": "s", "count": 2, "study": 0.90, "study_r": 1.5},
				{"sprite": "rug_d", "w": 3, "h": 2, "side": "c", "floor": true, "solid": false},
				{"sprite": "fence", "w": 1, "h": 1, "side": "n", "decal": true, "solid": false},
			]
		"broadcast":
			# 主播台（1.25，隔音好）+ 机柜（0.85，噪音）+ 磁带架
			return [
				{"sprite": "desk_office2", "w": 3, "h": 2, "side": "n", "count": 1, "study": 1.25, "study_r": 2.2},
				{"sprite": "crate_stack", "w": 1, "h": 2, "side": "e", "count": 1, "study": 0.85, "study_r": 1.6},
				{"sprite": "shelf_tall", "w": 2, "h": 3, "side": "w", "count": 1},
				{"sprite": "clock", "w": 1, "h": 1, "side": "s", "decal": true, "solid": false},
			]
		"toilet":
			# 隔间由 _place_toilet_stalls 生成，这里只放门口绿植和画框
			return [
				{"sprite": "plant_pot", "w": 1, "h": 1, "side": "s", "count": 1},
				{"sprite": "poster_d", "w": 1, "h": 1, "side": "s", "decal": true, "solid": false},
			]
		"hall":
			return [
				{"sprite": "plant_pot", "w": 1, "h": 1, "side": "e", "count": 2},
				{"sprite": "plant_pot2", "w": 1, "h": 1, "side": "w", "count": 1},
				{"sprite": "poster_d", "w": 1, "h": 2, "side": "s", "decal": true, "solid": false},
				{"sprite": "rug_a", "w": 4, "h": 3, "side": "c", "floor": true, "solid": false},
			]
	return []

## 第三层（11~15F）的家具清单，格式同 `_big_plan`（见设计 5.6）。
## 贴图取 `art/furniture/hell/<sprite>.png`（_big_texture 在 world>=3 时自动改路径）。
## 学习点不在这里给：_spawn_furniture 已按房型 eff 统一加，避免一房两点。
func _hell_big_plan(t: String) -> Array:
	match t:
		"cell":
			# 牢房：铁栅贴北墙、稻草床靠西、便桶靠东、铁链挂墙上
			return [
				{"sprite": "bars", "w": 2, "h": 2, "side": "n", "count": 4, "decal": true, "solid": false},
				{"sprite": "straw_bed", "w": 2, "h": 1, "side": "w", "count": 2},
				{"sprite": "bucket", "w": 1, "h": 1, "side": "e", "count": 2},
				{"sprite": "chain", "w": 1, "h": 2, "side": "s", "count": 2, "decal": true, "solid": false},
			]
		"torture":
			# 刑室：刑架 + 铁处女 + 炭盆，吊钩挂顶，血池贴地
			return [
				{"sprite": "rack", "w": 3, "h": 2, "side": "n", "count": 1},
				{"sprite": "iron_maiden", "w": 2, "h": 2, "side": "e", "count": 1},
				{"sprite": "brazier", "w": 1, "h": 1, "side": "s", "count": 2},
				{"sprite": "hook", "w": 1, "h": 2, "side": "n", "count": 2, "decal": true, "solid": false},
				{"sprite": "blood_pool", "w": 4, "h": 3, "side": "c", "floor": true, "solid": false},
			]
		"altar":
			# 祭坛居中（全层最高效），四角烛台、骨堆压两侧
			return [
				{"sprite": "altar", "w": 3, "h": 2, "side": "c", "count": 1},
				{"sprite": "candle_stand", "w": 1, "h": 1, "side": "n", "count": 4},
				{"sprite": "bone_pile", "w": 2, "h": 1, "side": "s", "count": 2},
			]
		"forge":
			# 刑具库：熔炉靠北、铁砧两座、武器架分列东西、木桶补角
			return [
				{"sprite": "furnace", "w": 2, "h": 2, "side": "n", "count": 1},
				{"sprite": "anvil", "w": 2, "h": 1, "side": "s", "count": 2},
				{"sprite": "weapon_rack", "w": 2, "h": 2, "side": "w", "count": 2},
				{"sprite": "barrel", "w": 1, "h": 1, "side": "e", "count": 2},
			]
		"jailer":
			# 狱吏室：唯一有"办公室"感的房——账本桌、衣柜、烛台、头骨架
			return [
				{"sprite": "desk_office2", "w": 3, "h": 2, "side": "n", "count": 1, "wall_off": 2},
				{"sprite": "straw_bed", "w": 2, "h": 1, "side": "w", "count": 1},
				{"sprite": "cab_tall", "w": 2, "h": 3, "side": "e", "count": 1},
				{"sprite": "candle_stand", "w": 1, "h": 1, "side": "s", "count": 2},
				{"sprite": "skull_rack", "w": 2, "h": 1, "side": "s", "count": 1, "decal": true, "solid": false},
			]
		"ossuary":
			# 骨窟：四面骨墙贴墙 + 骨堆/头骨架填中间，骨梁横梁
			return [
				{"sprite": "bone_wall", "w": 3, "h": 2, "side": "n", "count": 2, "decal": true, "solid": false},
				{"sprite": "bone_wall", "w": 3, "h": 2, "side": "s", "count": 2, "decal": true, "solid": false},
				{"sprite": "bone_pile", "w": 2, "h": 1, "side": "w", "count": 4},
				{"sprite": "skull_rack", "w": 2, "h": 1, "side": "e", "count": 2},
				{"sprite": "bone_beam", "w": 4, "h": 1, "side": "c", "floor": true, "solid": false},
			]
		"bloodpool":
			# 血池：大片贴地液体 + 管道爬墙 + 吊钩
			return [
				{"sprite": "blood_pool", "w": 4, "h": 3, "side": "c", "floor": true, "solid": false},
				{"sprite": "pipe", "w": 2, "h": 1, "side": "n", "count": 4, "decal": true, "solid": false},
				{"sprite": "hook", "w": 1, "h": 2, "side": "e", "count": 2, "decal": true, "solid": false},
			]
		"heart":
			# 心室：主动脉贴地、瓣膜门挡路、肺叶压角
			return [
				{"sprite": "aorta", "w": 4, "h": 1, "side": "c", "floor": true, "solid": false},
				{"sprite": "valve", "w": 2, "h": 2, "side": "w", "count": 2},
				{"sprite": "lung_lobe", "w": 3, "h": 2, "side": "n", "count": 1},
				{"sprite": "candle_stand", "w": 1, "h": 1, "side": "s", "count": 2},
			]
		"stomach":
			# 胃室：酸池三滩贴地、牙列横在中间、管道沿墙
			return [
				{"sprite": "acid_pool", "w": 3, "h": 2, "side": "c", "floor": true, "solid": false},
				{"sprite": "teeth_row", "w": 3, "h": 1, "side": "s", "count": 2},
				{"sprite": "pipe", "w": 2, "h": 1, "side": "n", "count": 2, "decal": true, "solid": false},
			]
		"lung":
			# 肺室：大块肺叶当遮挡（要绕），管道贴墙
			return [
				{"sprite": "lung_lobe", "w": 3, "h": 2, "side": "w", "count": 2},
				{"sprite": "lung_lobe", "w": 3, "h": 2, "side": "e", "count": 2},
				{"sprite": "pipe", "w": 2, "h": 1, "side": "n", "count": 2, "decal": true, "solid": false},
			]
		"marrow":
			# 骨髓腔：骨梁横贯 + 骨髓池贴地
			return [
				{"sprite": "bone_beam", "w": 4, "h": 1, "side": "n", "count": 4},
				{"sprite": "marrow_pool", "w": 3, "h": 2, "side": "c", "floor": true, "solid": false},
				{"sprite": "bone_pile", "w": 2, "h": 1, "side": "s", "count": 2},
			]
		"eye":
			# 眼房：正中一只大眼，视神经铺在地上
			return [
				{"sprite": "eye", "w": 3, "h": 2, "side": "c", "count": 1},
				{"sprite": "optic_nerve", "w": 3, "h": 1, "side": "c", "floor": true, "solid": false},
				{"sprite": "candle_stand", "w": 1, "h": 1, "side": "n", "count": 3},
			]
		"womb":
			# 胎室：胎盘床居中、脐带挂墙、角落一滩酸液
			return [
				{"sprite": "placenta", "w": 3, "h": 2, "side": "c", "count": 1},
				{"sprite": "umbilical", "w": 2, "h": 2, "side": "n", "count": 3, "decal": true, "solid": false},
				{"sprite": "acid_pool", "w": 3, "h": 2, "side": "c", "floor": true, "solid": false},
			]
		"stair":
			return [
				{"sprite": "bars", "w": 2, "h": 2, "side": "n", "count": 2, "decal": true, "solid": false},
				{"sprite": "candle_stand", "w": 1, "h": 1, "side": "s", "count": 2},
			]
		"hall":
			return [
				{"sprite": "altar", "w": 3, "h": 2, "side": "c", "count": 1},
				{"sprite": "bone_pile", "w": 2, "h": 1, "side": "w", "count": 2},
				{"sprite": "bone_pile", "w": 2, "h": 1, "side": "e", "count": 2},
			]
	return []

func _place_big(room_idx: int, def: Dictionary, forced := Vector2i(-1, -1)) -> bool:
	var r: Rect2 = rooms[room_idx]
	var wc := int(def.get("w", 2))
	var hc := int(def.get("h", 2))
	var side := String(def.get("side", "n"))
	var decal := bool(def.get("decal", false))
	var floor_item := bool(def.get("floor", false))
	var solid := bool(def.get("solid", not (decal or floor_item))) and not decal and not floor_item
	var x0 := int(round(r.position.x / CELL))
	var y0 := int(round(r.position.y / CELL))
	var cw := int(round(r.size.x / CELL))
	var ch := int(round(r.size.y / CELL))
	var rect := Rect2()
	if decal:
		# 墙饰优先放指定那面墙，被门/窗挡了就换面，实在没地方就放弃
		var sides := [side, "n", "s", "w", "e"]
		var ok := false
		for s in sides:
			rect = _decal_rect(r, String(s), wc, hc)
			if _decal_ok(rect):
				ok = true
				break
		if not ok:
			return false
	else:
		var cx := x0
		var cy := y0
		if forced.x >= 0:
			cx = forced.x
			cy = forced.y
			if decal or floor_item:
				return false
			if not _cells_free(cx, cy, wc, hc, room_idx):
				return false
		elif floor_item or side == "c":
			cx = x0 + int((cw - wc) / 2.0)
			cy = y0 + int((ch - hc) / 2.0)
			# 贴地件（地毯）不挡路：只要格子是地板、没被实心家具占了就行，
			# 导航点/门的预留格可以压过去（导航点只是 AI 路点，不影响画面）。
			if not _cells_free_floor(cx, cy, wc, hc, room_idx):
				return false
		else:
			match side:
				"n":
					cy = y0
					cx = x0 + rng.randi_range(0, maxi(0, cw - wc))
				"s":
					cy = y0 + maxi(0, ch - hc)
					cx = x0 + rng.randi_range(0, maxi(0, cw - wc))
				"w":
					cx = x0
					cy = y0 + rng.randi_range(0, maxi(0, ch - hc))
				"e":
					cx = x0 + maxi(0, cw - wc)
					cy = y0 + rng.randi_range(0, maxi(0, ch - hc))
			if not _cells_free(cx, cy, wc, hc, room_idx):
				return false
		rect = Rect2(cx * CELL, cy * CELL, wc * CELL, hc * CELL)
	big_items.append({
		"sprite": String(def.get("sprite", "")),
		"rect": rect,
		"room": room_idx,
		"solid": solid,
		"decal": decal,
		"floor": floor_item,
	})
	if solid:
		big_rects.append(rect)
		_mark_furniture(rect)
	return true

## 贴墙装饰的矩形：压在墙那一侧，不占可行走格。
func _decal_rect(r: Rect2, side: String, wc: int, hc: int) -> Rect2:
	var w := wc * CELL
	match side:
		"s":
			return Rect2(r.position.x + (r.size.x - w) * 0.5, r.end.y - CELL * 0.62, w, CELL * 1.25)
		"w":
			return Rect2(r.position.x - CELL * 0.62, r.position.y + (r.size.y - hc * CELL) * 0.5, CELL * 1.25, hc * CELL)
		"e":
			return Rect2(r.end.x - CELL * 0.63, r.position.y + (r.size.y - hc * CELL) * 0.5, CELL * 1.25, hc * CELL)
	return Rect2(r.position.x + (r.size.x - w) * 0.5, r.position.y - CELL * 0.62, w, CELL * 1.25)

## 装饰不能压到门和窗。
func _decal_ok(rect: Rect2) -> bool:
	for d in doors:
		if rect.grow(CELL * 0.8).has_point(d["pos"]):
			return false
	for w in windows:
		if rect.grow(2.0).intersects(w["rect"]):
			return false
	return true

func _big_texture(name: String, use_hell := true) -> Texture2D:
	var key := name if not use_hell else name + "#h"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	# 第三层优先取腐化版；use_hell=false（"raw": true 的件，如那张没塌的课桌）走原图。
	var path := "res://art/furniture/%s.png" % name
	if use_hell and GameState.world >= 3:
		var hp := "res://art/furniture/hell/%s.png" % name
		if ResourceLoader.exists(hp):
			path = hp
	if ResourceLoader.exists(path):
		tex = load(path)
	_tex_cache[key] = tex
	return tex

## 贴地件（地毯）：画在最底层，压在地板上、被所有东西盖住。
func _draw_big_floor() -> void:
	for it in big_items:
		if not bool(it.get("floor", false)):
			continue
		_draw_big_one(it, Color(0.94, 0.95, 1.0, 0.92))

## 实体大件 + 贴墙装饰。
func _draw_big() -> void:
	var tint := Color(0.90, 0.93, 1.0, 1.0)
	for it in big_items:
		if bool(it.get("floor", false)) or bool(it.get("decal", false)):
			continue
		var rect: Rect2 = it["rect"]
		draw_rect(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.14))
		_draw_big_one(it, tint)
	for it in big_items:
		if bool(it.get("decal", false)):
			_draw_big_one(it, Color(0.96, 0.97, 1.0, 0.95))

func _draw_big_one(it: Dictionary, tint: Color) -> void:
	# "raw": true = 不要腐化版（那张没塌的课桌），走原图
	var tex := _big_texture(String(it.get("sprite", "")), not bool(it.get("raw", false)))
	var rect: Rect2 = it["rect"]
	if tex != null:
		draw_texture_rect(tex, rect, false, tint)
	else:
		draw_rect(rect, Color(0.62, 0.66, 0.74, 0.9))
		draw_rect(rect, Color(0.36, 0.40, 0.48), false, 1.5)

func _pick_desk_rect(room_i: int, avoid_center: bool) -> Rect2:
	var r: Rect2 = rooms[room_i]
	var x0 := int(round(r.position.x / CELL)) + 1
	var x1 := int(round(r.end.x / CELL)) - 1
	var y0 := int(round(r.position.y / CELL)) + 1
	var y1 := int(round(r.end.y / CELL)) - 1
	if x1 - x0 < 2 or y1 - y0 < 1:
		return Rect2()
	for attempt in 160:
		var cx := rng.randi_range(x0, x1 - 2)
		var cy := rng.randi_range(y0, y1 - 1)
		if not _cells_free(cx, cy, 2, 1, room_i):
			continue
		var rect := Rect2(cx * CELL, cy * CELL, 2.0 * CELL, CELL)
		if avoid_center and rect.get_center().distance_to(exit_pos) < CELL * 3.0:
			continue
		var ok := true
		for d in desks:
			if rect.grow(CELL * 0.5).intersects(d["rect"]):
				ok = false
				break
		if ok:
			for br in box_rects:
				if rect.grow(CELL * 0.5).intersects(br):
					ok = false
					break
		if ok:
			for br in big_rects:
				if rect.grow(CELL * 0.5).intersects(br):
					ok = false
					break
		if ok:
			return rect
	return Rect2()

func _pick_box_rect(room_i: int) -> Rect2:
	var r: Rect2 = rooms[room_i]
	var x0 := int(round(r.position.x / CELL)) + 1
	var x1 := int(round(r.end.x / CELL)) - 1
	var y0 := int(round(r.position.y / CELL)) + 1
	var y1 := int(round(r.end.y / CELL)) - 1
	if x1 - x0 < 1 or y1 - y0 < 1:
		return Rect2()
	for attempt in 60:
		var cx := rng.randi_range(x0, x1 - 1)
		var cy := rng.randi_range(y0, y1 - 1)
		if not _cells_free(cx, cy, 1, 1, room_i):
			continue
		var rect := Rect2(cx * CELL, cy * CELL, CELL, CELL)
		var ok := true
		for d in desks:
			if rect.grow(CELL * 0.5).intersects(d["rect"]):
				ok = false
				break
		if ok:
			for br in box_rects:
				if rect.grow(CELL * 0.25).intersects(br):
					ok = false
					break
		if ok:
			for br in big_rects:
				if rect.grow(CELL * 0.25).intersects(br):
					ok = false
					break
		if ok:
			return rect
	return Rect2()

## B11：每房 6~10 个纯装饰（不参与碰撞），靠墙优先，避开课桌/门/导航点/房间名。
## 位置在生成期用确定性 rng 选好，存进 decor_items，_draw 只负责画。
func _spawn_decor() -> void:
	decor_items.clear()
	for i in rooms.size():
		var r: Rect2 = rooms[i]
		var t: String = room_types[i]
		if t == "stair":
			continue
		if r.size.x < 50.0 or r.size.y < 40.0:
			continue
		var target := _decor_target(t, r)
		if target <= 0:
			continue
		var x0 := int(round(r.position.x / CELL)) + 1
		var x1 := int(round(r.end.x / CELL)) - 1
		var y0 := int(round(r.position.y / CELL)) + 1
		var y1 := int(round(r.end.y / CELL)) - 1
		if x1 - x0 < 2 or y1 - y0 < 1:
			continue
		var kinds: Array[String] = _decor_kinds(t)
		var placed := 0
		var attempts := 0
		while placed < target and attempts < 320:
			attempts += 1
			var cx := rng.randi_range(x0, x1 - 1)
			var cy := rng.randi_range(y0, y1 - 1)
			var edge := cx <= x0 + 1 or cx >= x1 - 2 or cy <= y0 + 1 or cy >= y1 - 2
			if not edge:
				continue
			if not _cells_free(cx, cy, 1, 1):
				continue
			var center := Vector2((float(cx) + 0.5) * CELL, (float(cy) + 0.5) * CELL)
			# 房间名在左上角，避开一块 120x64 的标签区
			if center.x < r.position.x + 120.0 and center.y < r.position.y + 64.0:
				continue
			# 教室黑板在顶部中央，别把海报压上去
			if center.y < r.position.y + 30.0 and absf(center.x - r.get_center().x) < r.size.x * 0.32:
				continue
			var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var jitter := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
			decor_items.append({
				"kind": kind,
				"pos": center + jitter,
				"room": i,
				"flip": rng.randf() < 0.5,
			})
			placed += 1
	queue_redraw()

func _decor_target(t: String, r: Rect2) -> int:
	var base := 8
	match t:
		"classroom":
			base = 10
		"lab", "library", "medical", "office":
			base = 9
		"storage", "hall":
			base = 8
		"toilet", "broadcast":
			base = 6
	var area := r.size.x * r.size.y
	if area > 30000.0:
		base += 2
	elif area < 8000.0:
		base -= 2
	return clampi(base, 4, 12)

func _decor_kinds(t: String) -> Array[String]:
	match t:
		"classroom":
			return ["poster", "bin", "books", "paper", "chair", "chalk"]
		"lab":
			return ["poster", "bin", "paper", "puddle", "books"]
		"library":
			return ["books", "paper", "chair", "poster"]
		"medical":
			return ["paper", "bin", "poster", "puddle"]
		"office":
			return ["poster", "bin", "books", "paper"]
		"storage":
			return ["bin", "books", "paper", "chair"]
		"broadcast":
			return ["paper", "bin", "books"]
		"hall":
			return ["poster", "bin", "chair", "paper"]
		"toilet":
			return ["bin", "paper", "puddle"]
		"cell":
			return ["paper", "bin", "puddle", "chair"]
		"torture":
			return ["puddle", "paper", "chair"]
		"altar":
			return ["paper", "books", "puddle"]
	return ["paper"]

func _draw_decor() -> void:
	for d in decor_items:
		var p: Vector2 = d["pos"]
		var flip: bool = d["flip"]
		var f := -1.0 if flip else 1.0
		match String(d["kind"]):
			"poster":
				_decor_poster(p, f)
			"bin":
				_decor_bin(p)
			"books":
				_decor_books(p, f)
			"paper":
				_decor_paper(p, f)
			"chair":
				_decor_chair(p, f)
			"puddle":
				_decor_puddle(p)
			"chalk":
				_decor_chalk(p, f)

## 粉笔灰/碎粉笔头：纯地面小件，不挡路
func _decor_chalk(p: Vector2, f: float) -> void:
	for k in 3:
		var off := Vector2(-5.0 * f + float(k) * 4.0 * f, float(k) * 1.6 - 1.0)
		var w := 4.0 - float(k) * 0.6
		draw_rect(Rect2(p + off, Vector2(w, 1.6)), Color(0.96, 0.96, 0.93, 0.9))
	draw_circle(p + Vector2(3.0 * f, 2.0), 3.0, Color(0.93, 0.93, 0.90, 0.28))

func _decor_poster(p: Vector2, f: float) -> void:
	var w := 10.0
	var h := 14.0
	var r := Rect2(p - Vector2(w * 0.5, h), Vector2(w, h))
	draw_rect(Rect2(r.position + Vector2(1.0, 1.5), r.size), Color(0.0, 0.0, 0.0, 0.12))
	draw_rect(r, Color(0.90, 0.86, 0.70))
	draw_rect(r, Color(0.35, 0.28, 0.20), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(2.0, 3.0), Vector2(w - 4.0, 2.0)), Color(0.62, 0.32, 0.28))
	draw_rect(Rect2(r.position + Vector2(2.0, 7.0), Vector2(w - 4.0, 1.0)), Color(0.40, 0.38, 0.34, 0.8))
	draw_rect(Rect2(r.position + Vector2(2.0, 10.0), Vector2(w - 6.0, 1.0)), Color(0.40, 0.38, 0.34, 0.6))
	draw_circle(r.position + Vector2(w * 0.5, 1.5), 1.2, Color(0.72, 0.28, 0.24))

func _decor_bin(p: Vector2) -> void:
	var r := Rect2(p - Vector2(5.0, 12.0), Vector2(10.0, 12.0))
	draw_rect(Rect2(r.position + Vector2(1.0, 1.0), r.size), Color(0.0, 0.0, 0.0, 0.12))
	draw_rect(r, Color(0.45, 0.50, 0.48))
	draw_rect(r, Color(0.22, 0.26, 0.25), false, 1.0)
	draw_rect(Rect2(r.position + Vector2(-1.0, -2.0), Vector2(12.0, 3.0)), Color(0.55, 0.60, 0.57))
	draw_line(r.position + Vector2(3.0, 3.0), r.position + Vector2(3.0, 9.0), Color(0.75, 0.78, 0.74, 0.5), 1.0)
	draw_line(r.position + Vector2(7.0, 3.0), r.position + Vector2(7.0, 9.0), Color(0.28, 0.31, 0.29, 0.6), 1.0)

func _decor_books(p: Vector2, f: float) -> void:
	var cols := [Color(0.62, 0.30, 0.28), Color(0.28, 0.44, 0.60), Color(0.56, 0.50, 0.28)]
	for k in 3:
		var w := 12.0 - float(k) * 2.0
		var r := Rect2(p + Vector2(-w * 0.5 + f * float(k), -3.0 - float(k) * 3.0), Vector2(w, 3.0))
		draw_rect(r, cols[k])
		draw_rect(r, Color(0.18, 0.16, 0.14, 0.7), false, 1.0)

func _decor_paper(p: Vector2, f: float) -> void:
	var a := Vector2(-6.0 * f, 1.0)
	var b := Vector2(5.0 * f, -2.0)
	var c := Vector2(6.0 * f, 2.0)
	var d := Vector2(-5.0 * f, 4.0)
	var pts := PackedVector2Array([p + a, p + b, p + c, p + d])
	draw_colored_polygon(pts, Color(0.94, 0.92, 0.84, 0.95))
	draw_polyline(PackedVector2Array([p + a, p + b, p + c, p + d, p + a]), Color(0.52, 0.50, 0.44, 0.8), 1.0)
	draw_line(p + Vector2(-3.0 * f, 0.5), p + Vector2(3.0 * f, -0.5), Color(0.45, 0.42, 0.38, 0.6), 1.0)

func _decor_chair(p: Vector2, f: float) -> void:
	var seat := Rect2(p + Vector2(-6.0, -6.0), Vector2(12.0, 4.0))
	draw_rect(Rect2(seat.position + Vector2(1.0, 1.5), seat.size), Color(0.0, 0.0, 0.0, 0.12))
	draw_rect(seat, Color(0.70, 0.48, 0.28))
	draw_rect(seat, Color(0.40, 0.25, 0.14), false, 1.0)
	draw_rect(Rect2(p + Vector2(-6.0 * f, -12.0), Vector2(3.0, 7.0)), Color(0.70, 0.48, 0.28))
	draw_rect(Rect2(p + Vector2(-6.0 * f, -12.0), Vector2(3.0, 7.0)), Color(0.40, 0.25, 0.14), false, 1.0)
	draw_line(p + Vector2(-5.0, -2.0), p + Vector2(-5.0, 2.0), Color(0.36, 0.24, 0.14), 1.5)
	draw_line(p + Vector2(5.0, -2.0), p + Vector2(5.0, 2.0), Color(0.36, 0.24, 0.14), 1.5)

func _decor_puddle(p: Vector2) -> void:
	draw_set_transform(p, 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 7.0, Color(0.30, 0.42, 0.52, 0.22))
	draw_circle(Vector2(-1.0, -1.0), 3.0, Color(0.62, 0.80, 0.90, 0.16))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _cells_free(cx: int, cy: int, w: int, h: int, room_i := -1) -> bool:
	for y in range(cy, cy + h):
		for x in range(cx, cx + w):
			if x < 0 or y < 0 or x >= gw or y >= gh:
				return false
			var i := y * gw + x
			if grid[i] != FLOOR or reserved[i] == 1 or furniture[i] == 1:
				return false
			if room_i >= 0 and _room_cell[i] != room_i:
				return false
	return true

## 松一点的版本：只看地板和实心家具（给贴地件用，预留格可以压）。
func _cells_free_floor(cx: int, cy: int, w: int, h: int, room_i := -1) -> bool:
	for y in range(cy, cy + h):
		for x in range(cx, cx + w):
			if x < 0 or y < 0 or x >= gw or y >= gh:
				return false
			var i := y * gw + x
			if grid[i] != FLOOR or furniture[i] == 1:
				return false
			if room_i >= 0 and _room_cell[i] != room_i:
				return false
	return true

func _mark_furniture(rect: Rect2) -> void:
	_astar_dirty = true
	var cx0 := int(round(rect.position.x / CELL))
	var cy0 := int(round(rect.position.y / CELL))
	var w := int(round(rect.size.x / CELL))
	var h := int(round(rect.size.y / CELL))
	for y in range(cy0, cy0 + h):
		for x in range(cx0, cx0 + w):
			if x >= 0 and y >= 0 and x < gw and y < gh:
				furniture[y * gw + x] = 1

func _reserve_cells(p: Vector2, radius: int) -> void:
	var cx := int(p.x / CELL)
	var cy := int(p.y / CELL)
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			if x >= 0 and y >= 0 and x < gw and y < gh:
				reserved[y * gw + x] = 1

func _build_box_collision() -> void:
	var rects: Array[Rect2] = []
	rects.append_array(box_rects)
	rects.append_array(stall_rects)
	for it in big_items:
		if bool(it.get("solid", false)):
			rects.append(it["rect"])
	if rects.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "Furniture"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for r in rects:
		var shape := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		shape.shape = rs
		shape.position = r.get_center()
		body.add_child(shape)

## 房间中心（可走格）。room_idx >= 0 时只在「本房间自己的格子」里找，
## 避免套间的里间抢走母房的中心点。
func _walkable_center(r: Rect2, room_idx := -1) -> Vector2:
	var c := r.get_center()
	if is_walkable(c) and (room_idx < 0 or _cell_room(c) == room_idx):
		return c
	var best := c
	var bd := INF
	for gy in range(int(r.position.y / CELL) + 1, int(r.end.y / CELL)):
		for gx in range(int(r.position.x / CELL) + 1, int(r.end.x / CELL)):
			var p := Vector2((gx + 0.5) * CELL, (gy + 0.5) * CELL)
			if not is_walkable(p):
				continue
			if room_idx >= 0 and _cell_room(p) != room_idx:
				continue
			var d := p.distance_to(c)
			if d < bd:
				bd = d
				best = p
	return best

func _cell_room(p: Vector2) -> int:
	if p.x < 0.0 or p.y < 0.0:
		return -1
	var cx := int(p.x / CELL)
	var cy := int(p.y / CELL)
	if cx >= gw or cy >= gh or _room_cell.is_empty():
		return -1
	return _room_cell[cy * gw + cx]

func is_walkable(pos: Vector2) -> bool:
	if pos.x < 0.0 or pos.y < 0.0:
		return false
	var cx := int(pos.x / CELL)
	var cy := int(pos.y / CELL)
	if cx >= gw or cy >= gh:
		return false
	var i := cy * gw + cx
	if grid[i] != FLOOR:
		return false
	return furniture.is_empty() or furniture[i] == 0

func _is_floor_cell(pos: Vector2) -> bool:
	if pos.x < 0.0 or pos.y < 0.0:
		return false
	var cx := int(pos.x / CELL)
	var cy := int(pos.y / CELL)
	if cx >= gw or cy >= gh:
		return false
	return grid[cy * gw + cx] == FLOOR

func _cell_walkable(cx: int, cy: int) -> bool:
	if cx < 0 or cy < 0 or cx >= gw or cy >= gh:
		return false
	var i := cy * gw + cx
	if grid[i] != FLOOR:
		return false
	return furniture.is_empty() or furniture[i] == 0

func line_clear(a: Vector2, b: Vector2) -> bool:
	if not _cell_walkable(int(a.x / CELL), int(a.y / CELL)):
		return false
	if not _cell_walkable(int(b.x / CELL), int(b.y / CELL)):
		return false
	var cx := int(a.x / CELL)
	var cy := int(a.y / CELL)
	var cx1 := int(b.x / CELL)
	var cy1 := int(b.y / CELL)
	var dx := b.x - a.x
	var dy := b.y - a.y
	var step_x := 1 if dx > 0.0 else -1
	var step_y := 1 if dy > 0.0 else -1
	var t_max_x := INF
	var t_max_y := INF
	var t_delta_x := INF
	var t_delta_y := INF
	if not is_zero_approx(dx):
		var next_x := float(cx + (1 if dx > 0.0 else 0)) * CELL
		t_max_x = absf(next_x - a.x) / absf(dx)
		t_delta_x = CELL / absf(dx)
	if not is_zero_approx(dy):
		var next_y := float(cy + (1 if dy > 0.0 else 0)) * CELL
		t_max_y = absf(next_y - a.y) / absf(dy)
		t_delta_y = CELL / absf(dy)
	var guard := 0
	while (cx != cx1 or cy != cy1) and guard < 512:
		guard += 1
		if t_max_x < t_max_y:
			cx += step_x
			t_max_x += t_delta_x
		elif t_max_y < t_max_x:
			cy += step_y
			t_max_y += t_delta_y
		else:
			cx += step_x
			cy += step_y
			t_max_x += t_delta_x
			t_max_y += t_delta_y
		if not _cell_walkable(cx, cy):
			return false
	return true

func vision_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / (CELL * 0.25)) + 1
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		if not is_walkable(p):
			return false
		if door_blocks_point(p):
			return false
	return true

func sound_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / (CELL * 0.4)) + 1
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		if not _is_floor_cell(p):
			return false
		if door_blocks_point(p):
			return false
	return true

func cast_vision(origin: Vector2, dir: Vector2, half_angle: float, dist: float, rays: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(origin)
	if dir.length_squared() < 0.0001:
		dir = Vector2.DOWN
	var base := dir.angle()
	var step := 5.0
	for i in rays + 1:
		var a := base - half_angle + (2.0 * half_angle) * float(i) / float(rays)
		var d := Vector2(cos(a), sin(a))
		var t := 2.0
		var last := origin
		while t <= dist:
			var p := origin + d * t
			if not is_walkable(p) or door_blocks_point(p):
				break
			last = p
			t += step
		if t > dist:
			last = origin + d * dist
		pts.append(last)
	return pts

func _nearest_visible(p: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in nav_points.size():
		var d := p.distance_to(nav_points[i])
		if d < bd and line_clear(p, nav_points[i]):
			bd = d
			best = i
	if best < 0:
		for i in nav_points.size():
			var d := p.distance_to(nav_points[i])
			if d < bd:
				bd = d
				best = i
	return best

func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if nav_points.is_empty():
		return out
	if line_clear(from, to):
		out.append(to)
		return out
	var pts := _astar_path(from, to)
	if pts.is_empty():
		return _find_path_nav(from, to)
	out.append(from)
	var origin := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not line_clear(origin, pts[j]):
			j -= 1
		origin = pts[j]
		out.append(origin)
		i = j + 1
	if out[out.size() - 1].distance_to(to) > 1.0:
		out.append(to)
	return out

func _astar_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if gw <= 0 or gh <= 0:
		return out
	if _astar_dirty or not _astar_built:
		_build_astar()
	var a := _nearest_open_cell(_to_cell(from))
	var b := _nearest_open_cell(_to_cell(to))
	if a.x < 0 or b.x < 0:
		return out
	var ids := _astar.get_id_path(a, b)
	if ids.size() < 2:
		return out
	for id in ids:
		out.append(Vector2((id.x + 0.5) * CELL, (id.y + 0.5) * CELL))
	return out

func _to_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, gw - 1), clampi(int(p.y / CELL), 0, gh - 1))

func _nearest_open_cell(c: Vector2i) -> Vector2i:
	if c.x < 0 or c.y < 0:
		return Vector2i(-1, -1)
	if not _astar.is_point_solid(c):
		return c
	for r in range(1, 7):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh:
					continue
				if _astar.is_point_solid(n):
					continue
				var d := Vector2(dx, dy).length_squared()
				if d < bd:
					bd = d
					best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

func _build_astar() -> void:
	_astar.region = Rect2i(0, 0, gw, gh)
	_astar.cell_size = Vector2(CELL, CELL)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.jumping_enabled = false
	_astar.update()
	_astar.fill_solid_region(_astar.region, false)
	for y in range(gh):
		for x in range(gw):
			var i := y * gw + x
			var solid := grid[i] != FLOOR
			if not solid and not furniture.is_empty() and furniture[i] != 0:
				solid = true
			if solid:
				_astar.set_point_solid(Vector2i(x, y), true)
	_astar_dirty = false
	_astar_built = true

func rebuild_astar() -> void:
	if gw > 0 and gh > 0:
		_build_astar()

func _find_path_nav(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var start := _nearest_visible(from)
	var goal := _nearest_visible(to)
	if start < 0 or goal < 0:
		return out
	var prev := PackedInt32Array()
	prev.resize(nav_points.size())
	prev.fill(-2)
	prev[start] = -1
	var queue: Array[int] = [start]
	var head := 0
	var found := false
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == goal:
			found = true
			break
		for nxt in nav_links[cur]:
			if prev[nxt] == -2:
				prev[nxt] = cur
				queue.append(nxt)
	if not found:
		return out

	var chain: Array[int] = []
	var c := goal
	while c != -1:
		chain.append(c)
		c = prev[c]
	chain.reverse()

	out.append(from)
	var origin := from
	var i := 0
	while i < chain.size():
		var j := chain.size() - 1
		while j > i and not line_clear(origin, nav_points[chain[j]]):
			j -= 1
		origin = nav_points[chain[j]]
		out.append(origin)
		i = j + 1
	if out[out.size() - 1].distance_to(to) > 1.0:
		out.append(to)
	return out

func random_nav_point(corridor_only: bool = false) -> Vector2:
	var pool: Array[int] = []
	for i in nav_points.size():
		if corridor_only and not nav_is_corridor[i]:
			continue
		pool.append(i)
	if pool.is_empty():
		return exit_pos
	return nav_points[pool[rng.randi_range(0, pool.size() - 1)]]

func random_room_center(allow_hall: bool = true) -> Vector2:
	if rooms.is_empty():
		return exit_pos
	var idx := rng.randi_range(0, rooms.size() - 1)
	var guard := 0
	while not allow_hall and room_types[idx] == "hall" and guard < 12:
		idx = rng.randi_range(0, rooms.size() - 1)
		guard += 1
	return _walkable_center(rooms[idx], idx)

func spawn_points(count: int, corridor_only: bool = true) -> Array[Vector2]:
	var pool: Array[int] = []
	for i in nav_points.size():
		if corridor_only and not nav_is_corridor[i]:
			continue
		pool.append(i)
	if pool.size() < count:
		for i in nav_points.size():
			if not pool.has(i):
				pool.append(i)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out: Array[Vector2] = []
	for i in pool.size():
		out.append(nav_points[pool[i]])
		if out.size() >= count:
			break
	return out

func is_connected_plan() -> bool:
	if rooms.is_empty() or nav_points.is_empty():
		return false
	for i in rooms.size():
		var p := _walkable_center(rooms[i], i)
		var path := find_path(exit_pos, p)
		if path.is_empty():
			return false
		if path[path.size() - 1].distance_to(p) > CELL * 2.0:
			return false
	return true

## 把走廊切成「门到门 / 路口到路口」的段落，探索按整段点亮。
## 第二层有多条走廊（corridor_rects），逐条切；第一层仍是单走廊 + L 形尾巴。
func _build_corridor_segments() -> void:
	corridor_segments.clear()
	corridor_explored.clear()
	if not corridor_rects.is_empty():
		for r in corridor_rects:
			_append_corridor_segments(r)
	else:
		_append_corridor_segments(corridor_rect)
		if tail_corridor_rect.size.y > CELL and tail_corridor_rect.size.x > 0.0:
			_append_corridor_segments(tail_corridor_rect)
	exploration_version += 1

## 单条走廊按门的位置切段：横走廊按 x 切、竖走廊按 y 切。
func _append_corridor_segments(r: Rect2) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if r.size.x >= r.size.y:
		var xs: Array[float] = []
		for d in doors:
			var p: Vector2 = d["pos"]
			if p.y < r.position.y - CELL or p.y > r.end.y + CELL:
				continue
			if p.x < r.position.x - CELL or p.x > r.end.x + CELL * 2.0:
				continue
			xs.append(p.x)
		xs.sort()
		var splits: Array[float] = [r.position.x]
		for i in range(1, xs.size()):
			var m: float = (xs[i - 1] + xs[i]) * 0.5
			if m - splits[splits.size() - 1] > CELL * 0.8 and m < r.end.x - 1.0:
				splits.append(m)
		if r.end.x - splits[splits.size() - 1] > 1.0:
			splits.append(r.end.x)
		for i in range(splits.size() - 1):
			var w: float = splits[i + 1] - splits[i]
			if w < 4.0:
				continue
			corridor_segments.append(Rect2(splits[i], r.position.y, w, r.size.y))
			corridor_explored.append(false)
	else:
		var ys: Array[float] = []
		for d in doors:
			var p: Vector2 = d["pos"]
			if p.x < r.position.x - CELL or p.x > r.end.x + CELL:
				continue
			if p.y < r.position.y - CELL or p.y > r.end.y + CELL * 2.0:
				continue
			ys.append(p.y)
		ys.sort()
		var ysplits: Array[float] = [r.position.y]
		for i in range(1, ys.size()):
			var m: float = (ys[i - 1] + ys[i]) * 0.5
			if m - ysplits[ysplits.size() - 1] > CELL * 0.8 and m < r.end.y - 1.0:
				ysplits.append(m)
		if r.end.y - ysplits[ysplits.size() - 1] > 1.0:
			ysplits.append(r.end.y)
		for i in range(ysplits.size() - 1):
			var h: float = ysplits[i + 1] - ysplits[i]
			if h < 4.0:
				continue
			corridor_segments.append(Rect2(r.position.x, ysplits[i], r.size.x, h))
			corridor_explored.append(false)

## 走廊整段点亮：站在哪一段就把那一段永久揭开。
func explore_corridor_at(pos: Vector2) -> bool:
	for i in corridor_segments.size():
		if corridor_segments[i].has_point(pos):
			if not corridor_explored[i]:
				corridor_explored[i] = true
				exploration_version += 1
				return true
			return false
	return false

func explore_room_at(pos: Vector2) -> int:
	explore_corridor_at(pos)
	# 倒序遍历：套间的里间矩形套在母房矩形内部，必须优先命中里间
	for i in range(rooms.size() - 1, -1, -1):
		if rooms[i].has_point(pos):
			if not explored[i]:
				explored[i] = true
				exploration_version += 1
				room_entered.emit(i)
			return i
	# 环路门洞不算任何一间房（不然隔着门洞就能点亮对面）
	return -1

## 该点所在的环路门洞下标（-1 = 不在门洞里）。
func passage_index_at(pos: Vector2) -> int:
	for i in passage_rects.size():
		if passage_rects[i].has_point(pos):
			return i
	return -1

## 环路门洞两侧任意一间房探索过，这段门洞就算见过。
func passage_seen(index: int) -> bool:
	if index < 0 or index >= passage_owner.size():
		return true
	for k in [passage_owner[index], passage_other[index]]:
		var ri := int(k)
		if ri >= 0 and ri < explored.size() and explored[ri]:
			return true
	return false

## 该点所在区域是否已点亮（房间、里间、门洞或走廊段）。
func is_explored_at(pos: Vector2) -> bool:
	for i in range(rooms.size() - 1, -1, -1):
		if rooms[i].has_point(pos):
			return explored[i]
	var pi := passage_index_at(pos)
	if pi >= 0:
		return passage_seen(pi)
	for i in corridor_segments.size():
		if corridor_segments[i].has_point(pos):
			return corridor_explored[i]
	return true

## 当前区域的中心（镜头「房间居中」用）：房间 / 里间 / 环路门洞 / 走廊段。
func zone_center_at(pos: Vector2) -> Vector2:
	for i in range(rooms.size() - 1, -1, -1):
		if rooms[i].has_point(pos):
			return rooms[i].get_center()
	var pi := passage_index_at(pos)
	if pi >= 0:
		return passage_rects[pi].get_center()
	for i in corridor_segments.size():
		if corridor_segments[i].has_point(pos):
			return corridor_segments[i].get_center()
	return Vector2.INF

## 当前所在区域的标识（用于判断「当前房间/当前段」）。
func current_zone_at(pos: Vector2) -> String:
	for i in range(rooms.size() - 1, -1, -1):
		if rooms[i].has_point(pos):
			return "r%d" % i
	var pi := passage_index_at(pos)
	if pi >= 0:
		return "p%d" % pi
	for i in corridor_segments.size():
		if corridor_segments[i].has_point(pos):
			return "c%d" % i
	return ""

func room_index_at(pos: Vector2) -> int:
	# 倒序：套间的里间矩形在母房内部，必须先命中里间
	for i in range(rooms.size() - 1, -1, -1):
		if rooms[i].has_point(pos):
			return i
	return -1

## 该点属于第二层的哪个区（-1 = 不在任何区 / 第一层）。
## 区矩形含房间 + 区走廊；主脊不属于任何区（返回 -1）。
func zone_index_at(pos: Vector2) -> int:
	for i in zone_rects.size():
		if zone_rects[i].has_point(pos):
			return i
	return -1

func zone_name_at(pos: Vector2) -> String:
	var zi := zone_index_at(pos)
	if zi < 0 or zi >= zone_names.size():
		return ""
	return zone_names[zi]

func _draw() -> void:
	if gw <= 0:
		return
	_draw_big_floor()
	for i in rooms.size():
		_room_decor(i)
	_draw_decor()
	_draw_big()

	for w in windows:
		_window(w)
	for s in stair_rects:
		_stair_lines(s)
	_draw_boxes()
	_draw_stalls()

	var font := UiTheme.font()
	for i in rooms.size():
		var r: Rect2 = rooms[i]
		# 低对比墙沿提示：随探索雾一起变暗，不改变灯光/迷雾覆盖范围。
		draw_rect(r, Color(0.25, 0.28, 0.30, 0.22), false, 2.0)
		if r.size.x < 90.0:
			continue
		var lp := Vector2(r.position.x + 9.0, r.position.y + 42.0)
		draw_string_outline(font, lp, room_names[i], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 15, 4, Color(1.0, 1.0, 1.0, 0.8))
		draw_string(font, lp, room_names[i], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 15, Color(0.23, 0.19, 0.13, 0.92))
	var cp := corridor_rect.position + Vector2(10.0, 24.0)
	draw_string_outline(font, cp, "走廊", HORIZONTAL_ALIGNMENT_LEFT, corridor_rect.size.x - 20.0, 14, 4, Color(1.0, 1.0, 1.0, 0.65))
	draw_string(font, cp, "走廊", HORIZONTAL_ALIGNMENT_LEFT, corridor_rect.size.x - 20.0, 14, Color(0.33, 0.35, 0.32, 0.85))

func _room_decor(i: int) -> void:
	var r: Rect2 = rooms[i]
	if r.size.x < 50.0 or r.size.y < 40.0:
		return
	match room_types[i]:
		"classroom":
			_chalkboard(r)
		"office":
			_plant(Vector2(r.end.x - 18.0, r.position.y + 22.0))
			_plant(Vector2(r.end.x - 18.0, r.end.y - 18.0))
		"hall":
			var m := Rect2(exit_pos - Vector2(18.0, 11.0), Vector2(36.0, 22.0))
			if r.encloses(m):
				draw_rect(m, Color(0.82, 0.32, 0.28))
				draw_rect(m, Color(0.60, 0.18, 0.16), false, 2.0)
				draw_rect(m.grow(-3.0), Color(0.93, 0.52, 0.34), false, 1.5)

func _chalkboard(r: Rect2) -> void:
	var bw := minf(r.size.x * 0.55, 150.0)
	var bx := r.position.x + (r.size.x - bw) * 0.5
	var by := r.position.y + 5.0
	draw_rect(Rect2(bx - 4.0, by - 2.0, bw + 8.0, 18.0), Color(0.62, 0.43, 0.25))
	draw_rect(Rect2(bx - 4.0, by - 2.0, bw + 8.0, 18.0), Color(0.36, 0.23, 0.12), false, 1.5)
	draw_rect(Rect2(bx, by, bw, 12.0), Color(0.20, 0.47, 0.31))
	draw_line(Vector2(bx + 8.0, by + 4.0), Vector2(bx + bw * 0.55, by + 4.0), Color(0.86, 0.95, 0.89, 0.85), 1.5)
	draw_line(Vector2(bx + 8.0, by + 8.0), Vector2(bx + bw * 0.36, by + 8.0), Color(0.86, 0.95, 0.89, 0.6), 1.5)

func _plant(p: Vector2) -> void:
	draw_circle(p + Vector2(1.5, 4.0), 8.0, Color(0.0, 0.0, 0.0, 0.10))
	draw_rect(Rect2(p + Vector2(-6.0, 3.0), Vector2(12.0, 10.0)), Color(0.74, 0.46, 0.27))
	draw_rect(Rect2(p + Vector2(-6.0, 3.0), Vector2(12.0, 10.0)), Color(0.45, 0.27, 0.14), false, 1.5)
	draw_circle(p, 8.0, Color(0.27, 0.62, 0.34))
	draw_circle(p + Vector2(-4.0, -3.0), 5.5, Color(0.36, 0.73, 0.42))
	draw_circle(p + Vector2(4.0, -2.0), 5.0, Color(0.31, 0.67, 0.38))

## 厕所隔间：薄隔板 + 坐便器（素材库里没有马桶，这里程序画）
func _draw_stalls() -> void:
	if stall_rects.is_empty() and toilets.is_empty():
		return
	for r in stall_rects:
		draw_rect(r, Color(0.78, 0.82, 0.85))
		draw_rect(r, Color(0.52, 0.57, 0.62), false, 1.0)
	for t in toilets:
		var b: Rect2 = t["rect"]
		# 水箱
		var tank := Rect2(b.position.x + b.size.x * 0.14, b.position.y, b.size.x * 0.72, b.size.y * 0.34)
		draw_rect(tank, Color(0.88, 0.91, 0.93))
		draw_rect(tank, Color(0.55, 0.62, 0.68), false, 1.0)
		# 便座
		var seat := Vector2(b.get_center().x, b.position.y + b.size.y * 0.66)
		var rad := minf(b.size.x, b.size.y) * 0.30
		draw_circle(seat + Vector2(1.0, 2.0), rad, Color(0.0, 0.0, 0.0, 0.12))
		draw_circle(seat, rad, Color(0.93, 0.95, 0.96))
		draw_circle(seat, rad, Color(0.60, 0.66, 0.72), false, 1.2)
		draw_circle(seat, rad * 0.46, Color(0.58, 0.64, 0.70))
	# 洗手台
	for s in sinks:
		draw_rect(s, Color(0.86, 0.89, 0.91))
		draw_rect(s, Color(0.55, 0.62, 0.68), false, 1.0)
		var c := s.get_center()
		draw_circle(c, minf(s.size.x, s.size.y) * 0.30, Color(0.70, 0.78, 0.82))
		draw_circle(c, minf(s.size.x, s.size.y) * 0.30, Color(0.52, 0.60, 0.66), false, 1.0)

func _draw_boxes() -> void:
	for r in box_rects:
		var box := r.grow(-2.0)
		draw_rect(Rect2(box.position + Vector2(1.5, 2.0), box.size), Color(0.0, 0.0, 0.0, 0.12))
		draw_rect(box, Color(0.82, 0.63, 0.38))
		draw_rect(box, Color(0.52, 0.37, 0.20), false, 1.5)
		var c := box.get_center()
		draw_line(Vector2(box.position.x, c.y), Vector2(box.end.x, c.y), Color(0.58, 0.42, 0.24), 1.0)
		draw_line(Vector2(c.x, box.position.y), Vector2(c.x, box.end.y), Color(0.92, 0.78, 0.52), 1.5)

func _window(w: Dictionary) -> void:
	var wr: Rect2 = w["rect"]
	draw_rect(wr.grow(1.0), Color(0.92, 0.95, 0.98))
	draw_rect(wr, WINDOW_COLOR)
	draw_rect(wr, Color(0.33, 0.54, 0.68), false, 1.5)
	var c := wr.get_center()
	if w["axis"] == "h":
		draw_line(Vector2(wr.position.x, c.y), Vector2(wr.end.x, c.y), Color(0.93, 0.97, 1.0), 1.5)
		draw_line(Vector2(c.x, wr.position.y), Vector2(c.x, wr.end.y), Color(0.93, 0.97, 1.0), 1.5)
	else:
		draw_line(Vector2(c.x, wr.position.y), Vector2(c.x, wr.end.y), Color(0.93, 0.97, 1.0), 1.5)
		draw_line(Vector2(wr.position.x, c.y), Vector2(wr.end.x, c.y), Color(0.93, 0.97, 1.0), 1.5)

func _stair_lines(r: Rect2) -> void:
	var n := 8
	var h := r.size.y / float(n)
	for k in n:
		if k % 2 == 0:
			draw_rect(Rect2(r.position.x + 12.0, r.position.y + h * k, r.size.x - 24.0, h), Color(1.0, 1.0, 1.0, 0.14))
	var col := Color(0.52, 0.55, 0.60)
	for k in range(1, n):
		var y := r.position.y + h * k
		draw_line(Vector2(r.position.x + 12.0, y), Vector2(r.end.x - 12.0, y), col, 1.5)
	var c := r.get_center()
	var arrow := Color(0.35, 0.42, 0.55)
	draw_line(c + Vector2(0.0, 10.0), c + Vector2(0.0, -10.0), arrow, 2.0)
	draw_line(c + Vector2(0.0, -10.0), c + Vector2(-5.0, -4.0), arrow, 2.0)
	draw_line(c + Vector2(0.0, -10.0), c + Vector2(5.0, -4.0), arrow, 2.0)

