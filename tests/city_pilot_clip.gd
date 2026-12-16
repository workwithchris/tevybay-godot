extends SceneTree

var game:Node3D

func _initialize()->void:
	call_deferred("record")

func record()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.stream.prime(Vector3(64,0,-22),2)
	game.sedan.position=Vector3(64,.12,-22)
	game.sedan.rotation.y=PI
	game.entered=true
	game.player.hide()
	game.player.collision_layer=0
	game.player.collision_mask=0
	game.traffic.enabled=false
	game.close_camera=false
	game.weather.next_weather()
	game.weather.toggle_night()
	game.weather.wet=1.0
	game.label.get_parent().get_parent().hide()
	game.set_physics_process(true)
	for j in 42:await physics_frame
	Input.action_press("ahead")
	var arrived:=false
	for j in 1300:
		await physics_frame
		if game.sedan.position.z<=-211:
			arrived=true
			break
	Input.action_release("ahead")
	Input.action_press("brake")
	for j in 65:await physics_frame
	Input.action_release("brake")
	print("CITY CLIP ",game.sedan.position," reached=",arrived)
	quit(0 if arrived else 2)
