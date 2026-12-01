extends Node

## 第二层认知污染截图探针：60 污染（半黑白 + 紫条）/ 100 污染（全灰）/ 篡改档答题。
## 运行（不要加 --headless）：& $G --path . res://tests/_contam_shot.tscn

func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	RenderingServer.set_default_clear_color(Color(0.2, 0.25, 0.3))
	var scene: PackedScene = load("res://scenes/main.tscn")
	var inst = scene.instantiate()
	add_child(inst)
	for i in 4:
		await get_tree().process_frame
	if inst.menu_layer != null:
		inst.menu_layer.queue_free()
	GameState.seed_value = 20261115
	inst._start_level(6)
	for i in 20:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout

	GameState.contamination = 60.0
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/shot_contam_60.png")
	print("SHOT_CONTAM_60 sat=", inst.contam_mat.get_shader_parameter("saturation"),
		" rect=", inst.contam_rect.visible)

	GameState.contamination = 100.0
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	img = get_viewport().get_texture().get_image()
	img.save_png("res://tests/shot_contam_100.png")
	print("SHOT_CONTAM_100 sat=", inst.contam_mat.get_shader_parameter("saturation"))

	GameState.contamination = 80.0
	var q := {"type": "choice", "prompt": "1+1=?", "options": ["2", "3", "4"], "answer": "2"}
	inst.quiz.open(q)
	await get_tree().process_frame
	await get_tree().create_timer(0.12).timeout
	img = get_viewport().get_texture().get_image()
	img.save_png("res://tests/shot_contam_quiz.png")
	print("SHOT_CONTAM_QUIZ")
	get_tree().quit()
