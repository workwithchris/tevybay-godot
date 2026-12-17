extends SceneTree
var failed:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	if ok:return
	failed=true
	push_error("WAVE QA: "+what)

func run()->void:
	if DisplayServer.get_name()=="headless" or not "--qa-graphics" in OS.get_cmdline_user_args():quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming:quit(3);return
	game.settings.set_graphics_choice(2)
	var waves:RefCounted=game.native_graphics.wave_preview
	if waves==null or not waves.active:quit(3);return
	game.set_physics_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var boat:CharacterBody3D=game.marine.boat
	var water:ShaderMaterial=game.art.surface
	var coast:= "--graphics-coast-detail-qa" in OS.get_cmdline_user_args()
	if coast:check(water.get_shader_parameter("coastal_detail_preview") and water.get_shader_parameter("shore_pattern")!=null,"coastal material active")
	var departure:Vector3=boat.global_position
	var sea_y:float=game.sea_view.position.y
	var camera:Camera3D=game.camera
	var forward:=Vector3(boat.global_basis.z.x,0,boat.global_basis.z.z).normalized()
	var right:=Vector3(forward.z,0,-forward.x)
	check(waves.patch.surface_get_array_len(0)<10000,"bounded near grid")
	waves.step(departure,1.7,game.marine,game.ferry)
	var now:float=waves.sample(departure)
	waves.step(departure,.31,game.marine,game.ferry)
	check(absf(waves.sample(departure)-now)>.001 and absf(waves.sample(departure))<.2,"shared wave changes over time within safe amplitude")
	check(waves.sample(departure+Vector3.RIGHT*97.0)==0.0 and game.sea_view.position.y==sea_y,"flat horizon and unchanged sea level")
	game.player.global_position=departure+right*1.05
	check(game.marine.toggle_boat(game.player),"board actual speedboat")
	game.marine.wave_height=Callable(waves,"sample")
	var movie:bool="--waves-movie" in OS.get_cmdline_user_args()
	var moved:=0.0
	for i in (240 if movie else 145):
		await physics_frame
		game.marine.step_boat(game.player,1.0/60.0,.8,0.0,false)
		var at:=boat.global_position
		moved=at.distance_to(departure)
		waves.step(at,1.0/60.0,game.marine,game.ferry)
		var offset:=right*5.4+Vector3.UP*2.5-forward*9.5
		camera.global_position=at+offset
		camera.look_at(at-forward*3.2+Vector3.UP*.28)
	check(moved>3.0,"real boat advanced")
	var wake:Vector4=water.get_shader_parameter("wake_boat")
	check(Vector2(wake.z,wake.w).length()>.1,"visible active stern wake")
	await RenderingServer.frame_post_draw
	if not movie:root.get_texture().get_image().save_jpg("/tmp/Tevy-Wave-Preview.jpg",.94)
	if coast:
		for detail in [false,true]:
			water.set_shader_parameter("coastal_detail_preview",detail)
			for i in 16:await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/tmp/Tevy-Coast-%s.jpg" % ("After" if detail else "Before"),.94)
	var current:Vector3=game.ferry.ship.global_position
	game.ferry.trip_progress=.45
	game.ferry.phase="sailing"
	game.ferry.destination=1
	game.ferry._update_pose(0.0)
	waves.step(game.ferry.ship.global_position,1.0/60.0,null,game.ferry)
	game.ferry._update_pose(0.0)
	var ferrystate:Vector4=water.get_shader_parameter("wake_ferry")
	check(Vector2(ferrystate.z,ferrystate.w).length()>.1 and game.ferry.ship.global_position.distance_to(current)>30.0,"underway ferry wake and routed pose")
	game.ferry.trip_progress=0.0
	game.ferry._update_pose(1.0)
	check(absf(game.ferry.ship.global_position.y-float(game.ferry._data.deck))<.001,"ramp deck does not bob at berth")
	game.settings.set_graphics_choice(0)
	check(not waves.active and game.sea_view.mesh==waves.original and not game.ferry.wave_height.is_valid(),"Performance restores original plane and ferry")
	if coast:check(not water.get_shader_parameter("coastal_detail_preview"),"Performance restores existing coastal shader behavior")
	DirAccess.remove_absolute(game.settings.path)
	if not failed:print("WAVE QA PASS: real speedboat ",moved," m, ferry phase, matched heave/flat perimeter, and Performance restore")
	quit(2 if failed else 0)
