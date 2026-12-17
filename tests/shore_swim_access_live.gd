extends SceneTree

const REGIONS=["basantapur","saltwick","ironhaven"]
var game:Node3D
var coast_capture:=false

func _initialize()->void: call_deferred("run")

func capture_shallows(land:Vector2,seaward:Vector2)->void:
	var sea_y:float=game.map.sea
	var focus:=Vector3.ZERO
	var found:=false
	for i in range(-8,24):
		var xz:=land+seaward*float(i)
		var y:float=game.floor_ray(xz)
		if is_finite(y) and y>sea_y-1.5 and y<sea_y-.36:
			focus=Vector3(xz.x,sea_y,xz.y)
			found=true
			break
	if not found:return
	var camera:Camera3D=game.camera
	var water:ShaderMaterial=game.art.surface
	var waves:RefCounted=game.native_graphics.wave_preview
	var old_pose:=camera.global_transform
	var old_fov:=camera.fov
	var storm:float=water.get_shader_parameter("storminess")
	var night:float=water.get_shader_parameter("night")
	var layers:Array[CanvasLayer]=[]
	for child:Node in game.get_children():
		if child is CanvasLayer and child.visible:layers.append(child)
	for layer:CanvasLayer in layers:layer.hide()
	game.set_physics_process(false)
	camera.global_position=focus+Vector3(seaward.x*5.0,4.2,seaward.y*5.0)
	camera.look_at(focus-Vector3(seaward.x,0,seaward.y)*.8)
	camera.fov=55.0
	water.set_shader_parameter("storminess",0.0)
	water.set_shader_parameter("night",0.0)
	waves.step(focus,.01,null,null)
	for detail in [false,true]:
		water.set_shader_parameter("coastal_detail_preview",detail)
		for frame in 14:await RenderingServer.frame_post_draw
		var file:="/tmp/Tevy-Shallows-%s.jpg" % ("After" if detail else "Before")
		if root.get_texture().get_image().save_jpg(file,.95)!=OK:push_error("Cannot capture "+file)
	water.set_shader_parameter("storminess",storm)
	water.set_shader_parameter("night",night)
	for layer:CanvasLayer in layers:layer.show()
	camera.global_transform=old_pose
	camera.fov=old_fov
	game.set_physics_process(true)
	coast_capture=true
	print("COAST CAPTURE ",focus)

func test_swim(d:Dictionary,lateral:float)->bool:
	var land:=Vector2(d.start[0],d.start[1])
	var seaward:=(Vector2(d.deck[0],d.deck[1])-land).normalized()
	var side:=Vector2(-seaward.y,seaward.x)
	var near:=land+side*lateral
	var start:=near+seaward*25.0
	var exit:=near-seaward*13.0
	if not game.water_at(start) or game.water_at(exit):
		print("shore skip band ",d.id," ",lateral," wet flags ",game.water_at(start)," ",game.water_at(exit)," points ",start," ",exit)
		return false
	game.player.position=Vector3(start.x,float(game.map.sea)-.51,start.y)
	game.player.velocity=Vector3.ZERO
	game.stream.prime(game.player.position,2)
	for i in 7:await physics_frame
	var floor_y:float=game.floor_ray(exit)
	if not is_finite(floor_y) or floor_y<float(game.map.sea)+.2:
		print("shore skip floor ",d.id," ",lateral," y ",floor_y," pos ",exit)
		return false
	game.player.position=Vector3(start.x,float(game.map.sea)-.51,start.y)
	game.player.velocity=Vector3.ZERO
	game.marine.swimming=false
	if not coast_capture and "--graphics-coast-detail-qa" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await capture_shallows(near,seaward)
	var entered_swim:=false
	var success:=false
	Input.action_press("ahead")
	for i in 575:
		var now:=Vector2(game.player.position.x,game.player.position.z)
		var aim:=exit-now
		game.player_yaw=atan2(aim.x,aim.y)
		await physics_frame
		entered_swim=entered_swim or game.marine.swimming
		if entered_swim and not game.marine.swimming and game.player.is_on_floor() and not game.water_at(now):
			success=true
			break
	Input.action_release("ahead")
	print("SHORE SWIM ",d.id," offset ",lateral," status ",success," at ",game.player.position)
	return success

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	if "--graphics-coast-detail-qa" in OS.get_cmdline_user_args():
		game.settings.set_graphics_choice(2)
	game.traffic.enabled=false
	game.people.enabled=false
	var verified:=0
	for dock in game.world_data.docks:
		if dock.id not in REGIONS:continue
		game.stream.prime(Vector3(dock.start[0],0,dock.start[1]),2)
		var passed:=false
		for lateral in [-9.0,9.0,-14.0,14.0,20.0]:
			if await test_swim(dock,lateral):
				passed=true
				break
		if not passed:
			push_error("No clear no-jump beach exit at "+String(dock.id))
			quit(2)
			return
		verified+=1
	print("SHORE SWIM PASS: ",verified," beaches; standard movement only, no jumps or climb shortcuts")
	var captures_ok:=not "--graphics-coast-detail-qa" in OS.get_cmdline_user_args() or coast_capture
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(game.settings.path)
	quit(0 if verified==REGIONS.size() and captures_ok else 2)
