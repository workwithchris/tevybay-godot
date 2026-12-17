extends SceneTree
var failed:=false
var world:Node3D

func _initialize()->void: run.call_deferred()

func check(ok:bool,text:String)->void:
	if ok:return
	failed=true
	push_error("WET QA: "+text)

func sim(seconds:float,index:int)->void:
	world.weather.index=index
	var count:=roundi(seconds*5.0)
	for i in count:
		world.weather.bolt_timer=1000.0
		world.weather.update(.2,world.player.position)
		world.update_harbour_materials()

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	world=load("res://sunport.tscn").instantiate()
	root.add_child(world)
	while world.warming:await process_frame
	world.settings.set_graphics_choice(3)
	world.set_physics_process(false)
	check(not world.world_env.ssr_enabled and world.stream.finish_pools==0.0,"dry mode has no SSR or pools")
	sim(2.0,1)
	check(not world.world_env.ssr_enabled and world.stream.finish_pools<.15,"rain begins before water collects")
	sim(20.0,1)
	check(world.world_env.ssr_enabled and world.stream.finish_pools>.96 and world.stream.finish_rain>.96,"rain builds rippling reflected water")
	var rain:Node3D=world.native_graphics.optional_rain
	if "--graphics-rain-qa" in OS.get_cmdline_user_args():
		check(rain!=null and rain.is_raining and rain.drops.emitting and not world.weather.rain.emitting,"experimental GPU rain replaces, not duplicates, CPU rain")
		check(rain.field.resolution==GPUParticlesCollisionHeightField3D.RESOLUTION_256 and rain.drops.sub_emitter!=NodePath(""),"bounded splash setup")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	sim(14.0,0)
	check(world.stream.finish_pools>.60 and world.stream.finish_rain==0,"standing water persists but rings stop")
	sim(50.0,0)
	check(not world.world_env.ssr_enabled and world.stream.finish_pools==0,"dry surfaces release SSR")
	world.settings.set_graphics_choice(0)
	check(not world.native_graphics.wet_render and world.stream.finish_pools==0,"Performance stays on the old weather path")
	DirAccess.remove_absolute(world.settings.path)
	if not failed:print("WET QA PASS: accumulation, ripple shutoff, dry SSR off, legacy Performance")
	quit(2 if failed else 0)
