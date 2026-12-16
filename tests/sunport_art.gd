extends SceneTree
var game:Node3D

func _initialize()->void:
	call_deferred("capture")

func capture()->void:
	var options:=OS.get_cmdline_user_args()
	var coast:bool="--coast-shot" in options
	var night:bool="--night-shot" in options
	var label_name:="Before" if "--classic-graphics" in options else "After"
	var path:="/tmp/Tevy-Sunport-"+label_name+("-Coast" if coast else ("-Rain" if night else "-Day"))+".jpg"
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	# Same paused ferry clock and camera transform in both builds and times.
	game.traffic.enabled=false
	game.people.enabled=false
	if game.sounds:game.sounds.process_mode=Node.PROCESS_MODE_DISABLED
	game.stream.prime(Vector3(-5,1.4,3),2)
	game.player.position=Vector3(0,0,-3)
	game.player.hide()
	game.sedan.position=Vector3(-11,0.02,-4.5)
	game.sedan.rotation.y=-PI/2
	if night:
		game.weather.next_weather()
		game.weather.toggle_night()
	for i in 140:await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.camera.position=Vector3(-3.2,2.4,18.6) if coast else Vector3(4.2,3.45,5.0)
	game.camera.look_at(Vector3(4.0,.6,51.0) if coast else Vector3(-30,2.6,-5.6))
	if game.has_method("photo_mode"):game.photo_mode(true)
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im.save_jpg(path,.95)!=OK:quit(2);return
	print("ART CAPTURE ",label_name," ", "rain" if night else "day",": ",im.get_size())
	quit()
