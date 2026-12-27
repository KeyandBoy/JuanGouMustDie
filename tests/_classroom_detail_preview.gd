extends Node

func _ready() -> void:
	GameState.seed_value = 2024
	var game: Variant = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game._start_level(1)
	GameState.seed_value = 2024
	game._setup_level(false)
	await get_tree().process_frame
	var classroom_index := -1
	var classroom_area := -1.0
	for i in game.map.room_types.size():
		var room: Rect2 = game.map.rooms[i]
		var area := room.size.x * room.size.y
		if String(game.map.room_types[i]) == "classroom" and area > classroom_area:
			classroom_index = i
			classroom_area = area
	if classroom_index < 0:
		push_error("Preview seed did not generate a classroom")
		get_tree().quit(1)
		return
	game.set_process(false)
	game.set_physics_process(false)
	print("SELECTED_CLASSROOM: index=", classroom_index,
		" type=", game.map.room_types[classroom_index],
		" name=", game.map.room_names[classroom_index],
		" rect=", game.map.rooms[classroom_index])
	game.camera.global_position = game.map.rooms[classroom_index].get_center()
	game.camera.zoom = Vector2(0.82, 0.82)
	game.camera.reset_smoothing()
	game.player.visible = false
	game.hud.visible = false
	game.fog.visible = false
	game.world_modulate.color = Color.WHITE
	await get_tree().process_frame
	await get_tree().process_frame
	var output_dir := ProjectSettings.globalize_path("res://art/room_designs/iteration_02")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var output_path := output_dir.path_join("classroom_in_game.png")
	var error := get_viewport().get_texture().get_image().save_png(output_path)
	if error != OK:
		push_error("Could not save classroom preview: %s" % error_string(error))
		get_tree().quit(1)
		return
	print("CLASSROOM_PREVIEW: ", output_path, " size=", get_viewport().get_visible_rect().size,
		" camera=", game.camera.global_position, " actual=", game.camera.get_screen_center_position())
	get_tree().quit()
