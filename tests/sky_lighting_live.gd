extends SceneTree
## Forward+ visual check of the sky and light cycle: day, dusk, night, moonlit view and a storm flash.
## godot --path . --resolution 1280x720 --script tests/sky_lighting_live.gd -- --qa-graphics
## Captures go to /tmp/Tevy-Sky-*.jpg
var game:Node3D
var failed:=false

func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->void:
	if ok:return
	push_error("SKY QA: "+label)
	failed=true

func advance(seconds:float)->void:
	var frames:=int(seconds*30.0)
	for i in frames:
		game.weather.update(1.0/30.0,game.player.position)
		game.art.step(1.0/30.0)
		await process_frame

func capture(label:String)->void:
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg("/tmp/Tevy-Sky-"+label+".jpg",.92)==OK,"capture "+label)

func aim(from:Vector3,to:Vector3)->void:
	game.camera.position=from
	game.camera.look_at(to)

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+45000
	while game.warming and Time.get_ticks_msec()<deadline:await process_frame
	if game.warming or not game.art:quit(3);return
	await game.visit_region(["Tidewalk",46.0,19.20])
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280,720))
	if game.native_graphics:game.settings.set_graphics_choice(2)
	game.set_physics_process(false)
	game.set_process(false)
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var weather:Node3D=game.weather
	var sun_yaw:float=game.sunlight.rotation.y
	var toward_sun:=Vector3(-sin(sun_yaw),0,-cos(sun_yaw))*-1.0
	var base:=Vector3(39.0,2.4,28.5)
	aim(base,base+Vector3(27,.6,6.6))
	await advance(.5)
	await capture("Day")
	aim(base,base+toward_sun*30.0+Vector3(0,4,0))
	await capture("Day-Sun")
	weather.toggle_night()
	await advance(.75)
	check(weather.night_blend>.2 and weather.night_blend<.5,"dusk is a blend, not a cut")
	await capture("Dusk")
	await advance(2.0)
	check(weather.night_blend>.99,"night completes")
	aim(base,base+Vector3(27,.6,6.6))
	await capture("Night")
	var moon:Vector3=game.art.sky.get_shader_parameter("moon_vector")
	aim(base,base+moon*30.0)
	await capture("Night-Moon")
	aim(base,base+Vector3(4,30,2))
	await capture("Night-Stars")
	weather.next_weather()
	await advance(3.0)
	weather.bolt_timer=0.0
	await advance(1.0/30.0)
	check(weather.flash>.5,"lightning flash")
	aim(base,base+Vector3(27,4,6.6))
	await capture("Storm-Flash")
	await advance(2.0)
	check(weather.flash<.05,"flash decays")
	weather.next_weather();weather.next_weather();weather.next_weather()
	weather.toggle_night()
	await advance(4.0)
	aim(base,base+Vector3(27,.6,6.6))
	await capture("Day-Return")
	if "--qa-graphics" in OS.get_cmdline_user_args() and game.settings:DirAccess.remove_absolute(game.settings.path)
	if not failed:print("SKY LIVE PASS: dusk blend, night, moon, stars, lightning")
	quit(2 if failed else 0)
