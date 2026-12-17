extends SceneTree
var failed:=false

func _initialize()->void:run.call_deferred()
func check(ok:bool,why:String)->void:
	if not ok:
		failed=true
		push_error("PROBE QA: "+why)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	if game.native_graphics==null:quit(3);return
	var args:=OS.get_cmdline_user_args()
	var sdf:bool="--graphics-sdfgi-qa" in args
	game.settings.set_graphics_choice(3 if sdf else 2)
	if game.native_graphics.probes==null:
		push_error("No probe preview")
		quit(2)
		return
	var sampler:Node3D=game.native_graphics.probes
	game.set_physics_process(false)
	var at:Vector3=game.sedan.position
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	game.camera.position=at+Vector3(3.9,1.6,4.0)
	game.camera.look_at(at+Vector3.UP*.65)
	if sdf:
		check(game.world_env.sdfgi_enabled and sampler.sdfgi_trial,"SDFGI flag active")
		sampler.step(at,.61)
		var active_meshes:Array[Node]=game.sedan.find_children("*","MeshInstance3D",true,false)
		for mesh:MeshInstance3D in active_meshes:
			check(mesh.gi_mode==GeometryInstance3D.GI_MODE_DYNAMIC,"moving car not static GI")
		for i in 35:await RenderingServer.frame_post_draw
		game.settings.set_graphics_choice(0)
		check(not game.world_env.sdfgi_enabled,"Performance fully disables SDFGI")
	else:
		sampler.configure(false,false)
		for i in 40:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-probe-before.jpg",.93)
		sampler.configure(true,false)
		var initial:int=sampler.captures
		game.entered=true
		game.speed=11.5
		sampler.step(at,.65)
		check(sampler.captures==initial,"capture deferred while moving")
		game.entered=false
		game.speed=0.0
		sampler.step(at,.65)
		check(sampler.captures==initial+1,"one capture at first update")
		for i in 45:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-probe-after.jpg",.93)
		sampler.step(at,.65)
		check(sampler.mounted.size()<=2,"pool cap")
		for probe:ReflectionProbe in sampler.mounted.values():
			check(probe.update_mode==ReflectionProbe.UPDATE_ONCE and probe.box_projection,"no continuous baking")
		var previous:int=sampler.captures
		game.weather.night=not game.weather.night
		sampler.step(at,.65)
		check(sampler.captures==previous+1,"one refresh after state change")
		for i in 12:await RenderingServer.frame_post_draw
		game.settings.set_graphics_choice(0)
		check(sampler.mounted.is_empty() and not game.world_env.sdfgi_enabled,"clear optional GI")
	DirAccess.remove_absolute(game.settings.path)
	if not failed:print("PROBE QA PASS: ",("isolated SDFGI render and restore" if sdf else "capture cap, motion guard and staggered refresh"))
	game.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	quit(2 if failed else 0)
