extends "res://tests/archipelago_smoke.gd"
## Same route for each preset, new process each run. Startup sectors are warmed
## by the game. "First" tests first traversal, not a purged OS shader/disk cache.
var measured:Array[Dictionary]=[]
var movie:=false
var sample_name:=""
var target_view:Viewport
var shadow_control:=false
var visuals_ab:=false
var fleet_ab:=false
var trace_pacing:=false
var trace_count:=0
var peak_texture_bytes:=0.0
var texture_ticks:=0
var stages_enabled:=false
var recent_ticks:Array=[]

func sample()->void:
	if sampling:
		texture_ticks+=1
		if texture_ticks%30==0:
			var memory:=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
			if memory>0.0 and memory<17179869184.0:peak_texture_bytes=maxf(peak_texture_bytes,memory)
	if fleet_ab and sampling and last_frame>0:
		var gap:=float(Time.get_ticks_usec()-last_frame)/1000.0
		if gap>50:
			print("FLEET HITCH ",JSON.stringify({"ms":gap,"x":world.sedan.position.x,"z":world.sedan.position.z,"mounts":world.fleet.mount_counts if world.fleet else {}, "sectors_waiting":world.stream.waiting.size()}))
	if stages_enabled and sampling:
		recent_ticks.append(world.trace_tick.duplicate())
		if recent_ticks.size()>5:recent_ticks.pop_front()
	if trace_pacing and sampling and last_frame>0:
		var gap:float=float(Time.get_ticks_usec()-last_frame)/1000.0
		if gap>=50.0 or (gap>22.0 and trace_count<14):
			trace_count+=1
			if stages_enabled and gap>=50.0:
				var viewport_id:=target_view.get_viewport_rid()
				print("STAGES TRACE ",JSON.stringify({"gap_ms":gap,"x":world.sedan.position.x,"z":world.sedan.position.z,"tick_ms":recent_ticks,"viewport_cpu":RenderingServer.viewport_get_measured_render_time_cpu(viewport_id),"viewport_gpu":RenderingServer.viewport_get_measured_render_time_gpu(viewport_id),"physics_profile_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0}))
			var hd:Node=world.native_graphics.model_textures
			print("PACING TRACE ",JSON.stringify({"ms":gap,"x":world.sedan.position.x,"z":world.sedan.position.z,
				"sector":str(world.stream.cell),"waiting":world.stream.waiting.size(),"staged":world.stream.staged.size(),
				"max_sector_attach_ms":world.stream.mount_peak_ms,"max_sector":str(world.stream.mount_peak_sector),
				"hd_scan_queue":hd.meshes.size(),"hd_jobs":hd.jobs.size(),
				"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"fog":world.world_env.volumetric_fog_enabled,"ssr":world.world_env.ssr_enabled}))
	super.sample()

func frame_summary(title:String)->void:
	if movie or frame_buffer.size()<2:return
	var total:=0.0
	var over_50:=0
	var over_100:=0
	for gap in frame_buffer:
		total+=gap
		if gap>50:over_50+=1
		if gap>100:over_100+=1
	frame_buffer.sort()
	var timing:Dictionary={"route":title,"frames":frame_buffer.size(),"fps":1000.0*frame_buffer.size()/total,"p99":frame_buffer[floori((frame_buffer.size()-1)*.99)],"max":frame_buffer[-1],"over50":over_50,"over100":over_100}
	timing["peak_texture_bytes"]=peak_texture_bytes if peak_texture_bytes>0.0 else null
	peak_texture_bytes=0.0
	texture_ticks=0
	measured.append(timing)
	if fleet_ab:
		timing["fleet_mounts"]=world.fleet.mount_counts.duplicate() if world.fleet else {}
		timing["fleet_resumes"]=world.fleet.resume_counts.duplicate() if world.fleet else {}
	print("PILOT PACE ",JSON.stringify(timing))

func run()->void:
	if DisplayServer.get_name()=="headless":quit(3);return
	movie="--pilot-movie" in OS.get_cmdline_user_args()
	trace_pacing="--pace-diagnostics" in OS.get_cmdline_user_args()
	stages_enabled="--pace-subsystems" in OS.get_cmdline_user_args()
	shadow_control="--street-shadow-original" in OS.get_cmdline_user_args()
	visuals_ab="--visual-cost" in OS.get_cmdline_user_args()
	fleet_ab="--fleet-pace" in OS.get_cmdline_user_args()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280,720) if movie else Vector2i(1920,1080))
	target_view=root
	if "--pilot-exact" in OS.get_cmdline_user_args():
		Engine.max_fps=60
		var view:=SubViewport.new()
		view.size=Vector2i(1920,1080)
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		view.own_world_3d=true
		root.add_child(view)
		var screen:=TextureRect.new()
		screen.texture=view.get_texture()
		screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		screen.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		root.add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		target_view=view
	if stages_enabled:RenderingServer.viewport_set_measure_render_time(target_view.get_viewport_rid(),true)
	world=load("res://sunport.tscn").instantiate()
	target_view.add_child(world)
	if not world.native_graphics:quit(3);return
	var cold_fleet:=fleet_ab and "--fleet-cold" in OS.get_cmdline_user_args()
	var staged_fleet:RefCounted=world.fleet if cold_fleet else null
	if cold_fleet:world.fleet=null # deliberately exclude the fleet from startup warming
	var selected:=1 if "--pilot-high" in OS.get_cmdline_user_args() else 2
	for option:String in OS.get_cmdline_user_args():
		if option.begins_with("--pilot-profile="):selected=clampi(int(option.trim_prefix("--pilot-profile=")),0,3)
	sample_name=["Performance","High","Ultra","Cinematic"][selected]+("-NoLocalShadow" if shadow_control else "")
	if fleet_ab:sample_name+=("-FleetCold" if cold_fleet else "-FleetOn") if (world.fleet or staged_fleet) else "-FleetOff"
	if visuals_ab:sample_name+=("-BeforeVisuals" if "--visual-pilot-original" in OS.get_cmdline_user_args() else "-AfterVisuals")
	world.settings.set_graphics_choice(selected)
	var resolve:=2
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--pilot-resolve="):resolve=int(arg.trim_prefix("--pilot-resolve="))
	world.settings.set_render_choice(resolve)
	if world.settings.render_choice!=resolve:
		push_error("Requested upscaler is not available")
		quit(3)
		return
	if "--final-visuals" in OS.get_cmdline_user_args():sample_name+="-Visual-Preview"
	if "--fleet-estate-reuse-qa" in OS.get_cmdline_user_args():sample_name+="-EstateReuse"
	if resolve!=2:sample_name+="-Resolve"+str(resolve)
	world.job=2
	world.destination=-1
	world.weather.next_weather()
	world.weather.toggle_night()
	while world.warming:await process_frame
	print("PILOT RENDER ",sample_name," physical ",target_view.get_texture().get_size()," rain, traffic on; startup warm ms ",world.warm_ms," resolve ",target_view.scaling_3d_mode," @ ",target_view.scaling_3d_scale," AA ",target_view.use_taa,"/",target_view.screen_space_aa)
	if not movie:process_frame.connect(sample)
	# At launch the quay is resident by design. Leave the route sampling free of
	# screenshots or encoders so it reflects the user's actual render loop.
	var a:=Vector2(58,-22)
	var b:=Vector2(58,-206)
	if cold_fleet:world.fleet=staged_fleet
	print("PILOT DRIVE START frame ",Engine.get_process_frames())
	if not await drive_leg(a,b,PI,"first northbound"):quit(2);return
	if movie:
		print("PILOT MOVIE END frame ",Engine.get_process_frames())
		quit()
		return
	if not visuals_ab:
		if not await drive_leg(Vector2(65.8,-210),Vector2(65.8,-27),0,"return southbound"):quit(2);return
	if not visuals_ab and not "--pilot-exact" in OS.get_cmdline_user_args():
		if not await drive_leg(a,b,PI,"warm northbound"):quit(2);return
	await RenderingServer.frame_post_draw
	target_view.get_texture().get_image().save_jpg("/tmp/Tevy-Pilot-"+sample_name+".jpg",.94)
	var resolution:=target_view.get_texture().get_size()
	var details:=FileAccess.open("/tmp/tevy-pilot-"+sample_name.to_lower()+("-1080" if "--pilot-exact" in OS.get_cmdline_user_args() else "")+".json",FileAccess.WRITE)
	if details:details.store_string(JSON.stringify({"profile":sample_name,"viewport":[resolution.x,resolution.y],"wet":world.weather.wet,"hitches":measured},"  "))
	DirAccess.remove_absolute(world.settings.path)
	quit()
