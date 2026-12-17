extends RefCounted
## Fixed render review matrix. Normal saves are never used by this runner.
const SHOTS:=[
	["sunport-quay",Vector2(3.0,11.0),Vector3(0.96,-.12,.22),2.8],
	["civic-boulevard",Vector2(64,-94),Vector3(.18,-.09,-1.0),2.8],
	["food-row",Vector2(-18,-11),Vector3(-.93,-.10,.36),2.65],
	["saltwick",Vector2(-242,376),Vector3(-.1,-.10,1.0),2.5],
	["pinecrest",Vector2(-36.1,-1137.0),Vector3(.04,-.12,-1.0),3.0],
	["harbour-grazing",Vector2(39,28.5),Vector3(27.0,-2.0,6.6),2.05,true],
	["ironhaven",Vector2(219,418),Vector3(.73,-.11,.67),2.75],
	["palm-bridge",Vector2(-420,-200),Vector3(-1.0,-.10,.12),3.3],
]
# label, weather index, exact day-night blend
const STATES:=[["clear-day",0,0.0],["dusk",0,.34],["rain-night",1,1.0],["fog",2,0.0]]
const PRESETS:=["performance","high","ultra","cinematic"]
const PIXELS:=Vector2i(1920,1080)

func string_arg(default:String,key:String)->String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(key+"="):return arg.trim_prefix(key+"=")
	return default

func run(tree:SceneTree)->int:
	var profiles:=string_arg("performance,high,ultra","--golden-presets").split(",")
	var out:=string_arg(ProjectSettings.globalize_path("res://preview/Golden/baseline"),"--capture-dir")
	var selected:=string_arg("","--golden-pose")
	var state_only:=string_arg("","--golden-state")
	var settle:=clampi(int(string_arg("90","--golden-settle")),20,240)
	DirAccess.make_dir_recursive_absolute(out)
	var fd:=FileAccess.open(out+"/timings.jsonl",FileAccess.WRITE)
	if fd==null:return 2
	DisplayServer.window_set_size(Vector2i(1280,720))
	var view:=SubViewport.new()
	view.size=PIXELS
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	tree.root.add_child(view)
	# The native render is exact 1080p, regardless of desktop backing scale.
	var screen:=TextureRect.new()
	screen.texture=view.get_texture()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tree.root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var game:Node3D=load("res://sunport.tscn").instantiate()
	view.add_child(game)
	while game.warming:await tree.process_frame
	if game.native_graphics==null:return 3
	game.settings.set_render_choice(int(string_arg("2","--golden-resolve")))
	game.job=2
	game.destination=-1
	# Freeze movement for repeatable art comparisons, not for FPS claims.
	game.set_physics_process(false)
	game.people.enabled=false
	game.traffic.enabled=false
	for child:Node in game.get_children():
		if child is CanvasLayer:child.hide()
	var id:=view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id,true)
	var count:=0
	var failures:=0
	for shot:Array in SHOTS:
		var pose:String=shot[0]
		if not selected.is_empty() and selected!=pose:continue
		var at:Vector2=shot[1]
		game.stream.prime(Vector3(at.x,0,at.y),1)
		for i in 4:await tree.physics_frame
		var sea_pose:bool=shot.size()>4 and shot[4]
		var y:float=float(game.map.sea) if sea_pose else game.floor_ray(at)
		if not is_finite(y):
			push_error("No golden camera ground for "+pose)
			failures+=1
			continue
		var focus:=Vector3(at.x,y,at.y)
		game.player.position=focus
		var camera_at:=Vector3(at.x,float(shot[3]),at.y) if sea_pose else focus+Vector3.UP*float(shot[3])
		game.camera.position=camera_at
		game.camera.look_at(camera_at+Vector3(shot[2]))
		for state:Array in STATES:
			if not state_only.is_empty() and state[0]!=state_only:continue
			for profile_name:String in profiles:
				var profile:=PRESETS.find(profile_name)
				if profile<0:continue
				game.settings.set_graphics_choice(profile)
				set_weather(game,state,focus,1.0)
				var gpu:Array[float]=[]
				var gaps:Array[float]=[]
				var cpu:Array[float]=[]
				var before:=Time.get_ticks_usec()
				for i in settle+12:
					game.stream.update(focus)
					set_weather(game,state,focus,1.0/60.0)
					await RenderingServer.frame_post_draw
					var now:=Time.get_ticks_usec()
					if i>=settle:
						var gpu_ms:=RenderingServer.viewport_get_measured_render_time_gpu(id)
						if gpu_ms>0:gpu.append(gpu_ms)
						cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(id))
						gaps.append((now-before)/1000.0)
					before=now
				gpu.sort()
				gaps.sort()
				cpu.sort()
				var name:="%s-%s-%s" % [pose,state[0],profile_name]
				var img:=view.get_texture().get_image()
				if img.get_size()!=PIXELS or img.save_png(out+"/"+name+".png")!=OK:
					push_error("Could not save exact-size image "+name)
					failures+=1
					continue
				var texture_bytes:=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
				var row:={"shot":name,"resolution":[img.get_width(),img.get_height()],"gpu_median_ms":null if gpu.is_empty() else gpu[gpu.size()/2],"gpu_max_ms":null if gpu.is_empty() else gpu[-1],"render_cpu_median_ms":cpu[cpu.size()/2],"present_median_ms":gaps[gaps.size()/2],"present_max_ms":gaps[-1],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"texture_bytes":texture_bytes if texture_bytes>0.0 and texture_bytes<=17179869184.0 else null}
				fd.store_line(JSON.stringify(row))
				fd.flush()
				print("GOLDEN ",JSON.stringify(row))
				count+=1
	RenderingServer.viewport_set_measure_render_time(id,false)
	DirAccess.remove_absolute(game.settings.path)
	print("GOLDEN SUMMARY ",count," captures, ",failures," failures")
	return 0 if failures==0 and count>0 else 2

func set_weather(game:Node3D,state:Array,focus:Vector3,dt:float)->void:
	var weather:Node3D=game.weather
	weather.index=state[1]
	weather.night=float(state[2])>.5
	weather.night_blend=state[2]
	weather.wet=1.0 if weather.index==1 else 0.0
	weather.pooled_wet=weather.wet
	weather.ripple_wet=weather.wet
	weather.cold=0.0
	weather.bolt_timer=1000.0
	weather.rain.emitting=weather.index==1
	weather.snow.emitting=false
	for lamp:SpotLight3D in weather.headlamps:lamp.visible=false
	weather.update(dt,focus)
	game.art.step(dt)
	game.update_harbour_materials()
