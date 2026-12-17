extends SceneTree
## Real scene A/B: use --visual-pilot-original for the before images.
var w:Node3D
var bad:=false
var before:bool
var signal_puffs:=0
func _initialize()->void:call_deferred("run")
func need(ok:bool,why:String)->void:
	if ok:return
	bad=true
	push_error("VISUAL PILOT "+why)
func settle(n:int)->void:
	for i in n:await process_frame
func capture(name:String)->void:
	await settle(18)
	await RenderingServer.frame_post_draw
	var name_path:="/tmp/Tevy-Visual-"+name+("-Before" if before else "-After")+".jpg"
	need(root.get_texture().get_image().save_jpg(name_path,.95)==OK,"capture "+name)
func set_weather(pick:int)->void:
	for i in 4:
		if w.weather.index==pick:break
		w.weather.next_weather()
	for i in 88:
		w.weather.update(1.0/30.0,w.player.position)
		w.art.step(1.0/30.0)
		w.update_harbour_materials()
		await process_frame
func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	before="--visual-pilot-original" in OS.get_cmdline_user_args()
	w=load("res://sunport.tscn").instantiate()
	print("VISUAL QA: adding main scene")
	root.add_child(w)
	print("VISUAL QA: waiting for warmup")
	while w.warming:await process_frame
	print("VISUAL QA: warm scene mounted")
	w.settings.set_graphics_choice(2)
	w.settings.set_render_choice(2)
	w.traffic.enabled=false
	w.people.enabled=false
	w.job=2
	w.destination=-1
	print("VISUAL QA: visiting Civic")
	await w.visit_region(["Civic visual pass",70.95,-126.5])
	print("VISUAL QA: Civic mounted")
	var sector:Node3D=w.stream.active.get(Vector2i(0,-2))
	need(sector.has_node("CivicShopAwningAndReveals")!=before,"trim geometry toggle")
	await settle(32)
	w.set_physics_process(false)
	for n:Node in w.get_children():
		if n is CanvasLayer:n.hide()
	w.camera.position=Vector3(67.2,2.20,-119.5)
	w.camera.look_at(Vector3(72,1.55,-161))
	await set_weather(0)
	if not before:
		need(w.world_env.fog_mode==Environment.FOG_MODE_DEPTH and w.world_env.fog_depth_begin>48,"clear air near camera")
		need(not w.civic_water.patch_view.visible and not w.civic_water.is_wet_tyre(Vector3(66.67,.07,-128.3)),"dry road has no pools or spray")
	await capture("Clear")
	w.camera.position=Vector3(72.4,2.25,-127.0)
	w.camera.look_at(Vector3(79.2,2.2,-136.85))
	await capture("Storefront")
	await set_weather(1)
	w.camera.position=Vector3(67.9,1.8,-123.0)
	w.camera.look_at(Vector3(68.2,.35,-135.0))
	await capture("Rain")
	if not before:
		need(w.civic_water.patch_view.visible and w.civic_water.is_wet_tyre(Vector3(66.67,.07,-128.3)),"gutter has a standing pool")
		need(not w.civic_water.is_wet_tyre(Vector3(60,.07,-128.3)),"road center has no standing pool")
		w.sedan.position=Vector3(65.9,.07,-118.0)
		w.sedan.rotation.y=PI
		w.sedan.velocity=Vector3.ZERO
		w.entered=true
		w.player.hide()
		w.player.collision_layer=0
		w.player.collision_mask=0
		w.speed=0
		w.planar=Vector3.ZERO
		w.set_physics_process(true)
		Input.action_press("ahead",.45)
		var here:Vector3
		for i in 235:
			await physics_frame
			here=w.sedan.position
			if w.civic_water.spray.any(func(p):return p.emitting):
				signal_puffs+=1
		Input.action_release("ahead")
		need(signal_puffs>0,"real car motion passed through standing water")
		need(here.z<-135.0 and w.sedan.is_on_floor(),"street remains drivable")
		need(w.civic_water.spray.all(func(p):return not p.emitting),"spray stops off the marked pools")
		print("VISUAL PILOT: ",signal_puffs," active spray ticks, car end ",here)
	if "--qa-graphics" in OS.get_cmdline_user_args():DirAccess.remove_absolute(w.settings.path)
	if not bad:print("VISUAL PILOT PASS: paired clear, storefront, rain frames and conditional spray")
	quit(2 if bad else 0)
