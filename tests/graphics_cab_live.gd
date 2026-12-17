extends SceneTree
func _initialize()->void:run.call_deferred()

func press(action:StringName)->void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.settings.set_graphics_choice(2)
	var cab:RefCounted=game.cab_camera
	if not cab:quit(2);return
	game.people.enabled=false
	game.traffic.enabled=false
	var body:CharacterBody3D=game.family_sedan
	var start:Vector3=body.position
	var glass:=body.find_child("glass_windshield",true,false) as MeshInstance3D
	if not glass:quit(2);return
	var original:=glass.material_override
	var clipping:float=game.camera.near
	var player_position:=body.position+body.basis.x*1.9
	var dry_h:float=game.floor_ray(Vector2(player_position.x,player_position.z))
	if not is_finite(dry_h):quit(2);return
	game.player.position=Vector3(player_position.x,dry_h+.045,player_position.z)
	for i in 18:await physics_frame
	await press("interact")
	var ok:bool=game.entered and game.sedan==body
	await press("change_view")
	await press("change_view")
	ok=ok and cab.mounted==body and glass.material_override==cab.drop_glass
	var at:Vector3=body.to_local(game.camera.position)
	ok=ok and absf(at.x-.365)<.05 and absf(at.y-1.238)<.04 and at.z<-.35
	game.weather.index=1
	await RenderingServer.frame_post_draw
	for i in 88:await physics_frame
	var wet:float=cab.drop_glass.get_shader_parameter("wetness")
	var captured:=root.get_texture().get_image().save_jpg("/tmp/Tevy-Cab-Sedan-Rain.jpg",.94)
	ok=ok and wet>.48 and captured==OK
	Input.action_press("ahead")
	for i in 45:await physics_frame
	Input.action_release("ahead")
	var distance:=body.position.distance_to(start)
	ok=ok and distance>.75 and cab.mounted==body
	await press("change_view")
	ok=ok and not is_instance_valid(cab.mounted) and glass.material_override==original and is_equal_approx(game.camera.near,clipping)
	await press("change_view")
	await press("change_view")
	game.settings.set_graphics_choice(0)
	ok=ok and not is_instance_valid(cab.mounted) and glass.material_override==original and not cab.enabled
	DirAccess.remove_absolute(game.settings.path)
	print("CAB QA ", "PASS" if ok else "FAIL","; actual sedan cockpit, rain ",wet,"; drove ",distance," m; view/Performance restore.")
	game.queue_free()
	await process_frame
	quit(0 if ok else 2)
