extends CharacterBody2D

signal hit_player
signal defeated(world_pos: Vector2)

const WALK_PATHS := [
	"res://art/sprites/pyramid_head/pyramid_head_walk_front.png",
	"res://art/sprites/pyramid_head/pyramid_head_walk_back.png",
	"res://art/sprites/pyramid_head/pyramid_head_walk_left.png",
	"res://art/sprites/pyramid_head/pyramid_head_walk_right.png",
]
const WALK_FPS := 5.0
const ATTACK_RANGE := 34.0

var map: Node2D
var player: Node2D
var sprite: Sprite2D
var textures: Array[Texture2D] = []
var facing := Vector2.DOWN
var frame := 0
var anim_timer := 0.0
var repath_timer := 0.0
var attack_timer := 0.0
var idle_timer := 2.0
var speed := 104.0
var path := PackedVector2Array()
var path_index := 0
var announced := false

func _ready() -> void:
	add_to_group("pyramid_heads")
	add_to_group("tyrants")
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 17.0
	shape.shape = circle
	add_child(shape)
	for path_name in WALK_PATHS:
		textures.append(load(path_name) as Texture2D)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = 4
	sprite.texture = textures[0]
	sprite.scale = Vector2(0.55, 0.55)
	sprite.position.y = -20.0
	sprite.z_index = 2
	add_child(sprite)

func setup(p_map: Node2D, p_player: Node2D, p_idle: float = 2.0) -> void:
	map = p_map
	player = p_player
	idle_timer = p_idle

func _physics_process(delta: float) -> void:
	if map == null or player == null or GameState.cutscene_active:
		velocity = Vector2.ZERO
		return
	if GameState.run_state != GameState.RunState.EXPLORING and GameState.run_state != GameState.RunState.QUIZ:
		velocity = Vector2.ZERO
		return
	if idle_timer > 0.0:
		idle_timer = maxf(0.0, idle_timer - delta)
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	var distance := global_position.distance_to(player.global_position)
	if distance <= ATTACK_RANGE and attack_timer <= 0.0 and not _player_dodging():
		attack_timer = 2.8
		AudioManager.play_slash(global_position)
		if player.has_method("stun"):
			player.stun(1.2)
		player.velocity = Vector2.ZERO
		hit_player.emit()
		velocity = Vector2.ZERO
		move_and_slide()
		return
	repath_timer -= delta
	if repath_timer <= 0.0:
		repath_timer = 0.5
		path = map.find_path(position, player.position)
		path_index = 0
	_follow_path()
	move_and_slide()

func _process(delta: float) -> void:
	anim_timer += delta
	if anim_timer >= 1.0 / WALK_FPS:
		anim_timer = 0.0
		frame = (frame + 1) % 4
	var idx := _facing_index()
	if idx >= 0 and idx < textures.size() and textures[idx] != null:
		sprite.texture = textures[idx]
	sprite.frame = frame if velocity.length() > 4.0 else 0

func _follow_path() -> void:
	if path.is_empty():
		velocity = Vector2.ZERO
		return
	while path_index < path.size() and position.distance_to(path[path_index]) < 14.0:
		path_index += 1
	if path_index >= path.size():
		velocity = Vector2.ZERO
		return
	var direction := (path[path_index] - position).normalized()
	velocity = direction * speed
	facing = direction

func _facing_index() -> int:
	if absf(facing.x) > absf(facing.y):
		return 2 if facing.x < 0.0 else 3
	return 1 if facing.y < 0.0 else 0

func _player_dodging() -> bool:
	var dodging = player.get("dashing")
	return dodging != null and bool(dodging)

## Environment/story hazards may defeat the boss. The regular hammer intentionally
## does not call this method, keeping bosses immune to the ordinary active item.
func defeat() -> void:
	if is_queued_for_deletion():
		return
	defeated.emit(global_position)
	queue_free()
