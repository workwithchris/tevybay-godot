extends SceneTree

var world:Node3D
var failed:=false
var evidence:bool="--render-evidence" in OS.get_cmdline_user_args()
var frame_buffer:Array[float]=[]
var last_frame:int=0
var sampling:=false

func sample()->void:
	var now:=Time.get_ticks_usec()
	if sampling and last_frame>0:
		var gap:=float(now-last_frame)/1000
		frame_buffer.append(gap)
		if gap>=55 and "--profile-sunport" in OS.get_cmdline_user_args():
			print("HITCH ",JSON.stringify({"ms":gap,"t":Time.get_unix_time_from_system(),"x":world.sedan.position.x,"z":world.sedan.position.z,"sectors":world.stream.active.size(),"pending":world.stream.waiting.size(),"attach_max":world.stream.mount_peak_ms,"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000}))
	last_frame=now

func frame_summary(title:String)->void:
	if not evidence or frame_buffer.size()<2:return
	var total:=0.0
	for ms in frame_buffer:total+=ms
	frame_buffer.sort()
	print("PACE %s: %.2f fps, p99 %.2f ms, worst %.2f ms" % [title,1000*frame_buffer.size()/total,frame_buffer[floori((frame_buffer.size()-1)*.99)],frame_buffer[-1]])

func _initialize()->void:
	call_deferred("run")

func require(ok:bool,msg:String)->bool:
	if not ok:
		push_error("ARCHIPELAGO FAIL: "+msg)
		failed=true
	return ok

func run()->void:
	world=load("res://sunport.tscn").instantiate()
	root.add_child(world)
	while world.warming:await process_frame
	if evidence:process_frame.connect(sample)
	for i in 50:await physics_frame
	if not require(world.streamed and world.stream.active.size()>=5,"sectors loaded"):quit(2);return
	if not require(world.marine!=null and world.marine.marine_ready,"live Working Quay speedboat"):quit(2);return
	if not require(world.traffic!=null and world.traffic.drivers.size()==41 and world.traffic.active.size()>0,"traffic mounted in real world"):quit(2);return
	print("LIVE TRAFFIC: ",world.traffic.active.size()," vehicles")
	if not require(world.nav.graph.get_point_count()>3000,"road graph loaded"):quit(2);return
	world.nav.update(2.0,Vector2(64,-22),Vector2(64,-206))
	if not require(world.nav.distance>145 and world.nav.path.size()>12,"road route Civic to Sunport"):quit(2);return
	print("ROAD NAV: %.1f m" % world.nav.distance)
	world.weather.next_weather()
	world.weather.toggle_night()
	if not require(world.weather.index==1 and world.weather.rain.emitting and world.weather.headlamps[0].visible,"rain and night headlights"):quit(2);return
	for i in 3:world.weather.next_weather()
	world.weather.toggle_night()
	if evidence:
		world.weather.next_weather()
		world.weather.toggle_night()
		for i in 65:await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Godot-Sunport-Rain.jpg",.91)
		for i in 3:world.weather.next_weather()
		world.weather.toggle_night()
	if "--benchmark-rain-night" in OS.get_cmdline_user_args():
		world.weather.next_weather()
		world.weather.toggle_night()
		for i in 140:await physics_frame
	world.traffic.enabled="--keep-traffic" in OS.get_cmdline_user_args()
	if "--no-shadow-control" in OS.get_cmdline_user_args():world.sunlight.shadow_enabled=false
	print("PROFILE_ROUTE_READY %.3f" % Time.get_unix_time_from_system())
	for i in 3:await physics_frame
	var north_x:=58.0 if world.traffic.enabled else 64.0
	if not ("--south-only" in OS.get_cmdline_user_args() or "--bridge-only" in OS.get_cmdline_user_args()):
		if not await drive_leg(Vector2(north_x,-22),Vector2(north_x,-206),PI,"Sunport to Civic"):quit(2);return
	var south_x:=65.8 if world.traffic.enabled else 64.0
	if not "--bridge-only" in OS.get_cmdline_user_args() and not await drive_leg(Vector2(south_x,-210),Vector2(south_x,-27),0.0,"Civic to Sunport"):quit(2);return
	if "--city-traffic-qa" in OS.get_cmdline_user_args():
		quit(0)
		return
	if "--sunport-evidence" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Godot-Archipelago-Drive.jpg",.91)
		print("STREAM PEAK %.1f ms attach at %s" % [world.stream.mount_peak_ms,world.stream.mount_peak_sector])
		quit(0)
		return
	world.entered=false
	world.player.show()
	world.player.collision_layer=1
	world.player.collision_mask=1
	for b in world.world_data.bridges:
		var west:=Vector2(b.x0+7,b.z-2.2)
		var east:=Vector2(b.x3-7,b.z-2.2)
		if not await drive_leg(west,east,PI/2,"bridge eastbound at z=%s" % b.z):quit(2);return
		var return_offset:=Vector2(0,4.4)
		if not await drive_leg(east+return_offset,west+return_offset,-PI/2,"bridge westbound at z=%s" % b.z):quit(2);return
	if "--bridge-only" in OS.get_cmdline_user_args():
		print("BRIDGE PASS: both road bridges both directions")
		quit(0)
		return
	world.entered=false
	world.player.show()
	world.player.collision_layer=1
	world.player.collision_mask=1
	for name in ["Downtown","Palm Village","Lighthouse Village","Saltwick Island","Ironhaven Island"]:
		var p:Array=[]
		for a in world.world_data.pois:
			if a[0]==name:p=a;break
		await world.visit_region(p)
		for i in 5:await physics_frame
		if not require(world.atlas_notice==name and world.player.is_on_floor(),name+" safe arrival"):quit(2);return
		print("DRY ARRIVAL: ",name," at ",world.player.position)
	await world.visit_region(["Basantapur",770,-469])
	for i in 5:await physics_frame
	if not require(world.atlas_notice=="Basantapur" and world.player.is_on_floor(),"Basantapur safe arrival"):quit(2);return
	print("DRY ARRIVAL: Basantapur at ",world.player.position)
	await world.visit_region(["Working Quay",0,16])
	var deck_p:=Vector2(1,23)
	var deck_y:float=world.floor_ray(deck_p)
	if not require(deck_y>-.6,"dock surface present"):quit(2);return
	world.player.position=Vector3(deck_p.x,deck_y+.065,deck_p.y)
	for i in 7:await physics_frame
	if not require(world.marine.toggle_boat(world.player) and world.marine.aboard,"board from original Working Quay dock"):quit(2);return
	var boat_start:Vector3=world.marine.boat.position
	Input.action_press("ahead")
	for i in 200:await physics_frame
	Input.action_release("ahead")
	Input.action_press("brake")
	for i in 110:await physics_frame
	Input.action_release("brake")
	var displacement:float=world.marine.boat.position.distance_to(boat_start)
	if not require(displacement>12 and world.water_at(Vector2(world.marine.boat.position.x,world.marine.boat.position.z)),"playable Working Quay lake departure"):quit(2);return
	world.marine.toggle_boat(world.player)
	if not require(not world.marine.aboard and world.marine.swimming,"real ocean swim state"):quit(2);return
	if evidence:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Godot-Working-Quay-Swim.jpg",.91)
	if not require(world.ferry!=null and world.ferry.ready_to_sail,"real ferry loaded"):quit(2);return
	world.reset_run()
	for port in [0,1]:
		var terminal:Vector2=world.ferry.terminal(port)
		await world.visit_region(["Verified ferry terminal",terminal.x,terminal.y])
		for i in 8:await physics_frame
		if not require(world.ferry.try_interact(world.player) and world.ferry.carrying,"board original ferry terminal %d" % port):quit(2);return
		for i in range(3800):
			await physics_frame
			if not world.ferry.underway:break
		if not require(not world.ferry.underway and world.ferry.port==1-port,"original ferry reaches opposite port"):quit(2);return
		for i in 30:await physics_frame
		world.ferry.try_interact(world.player)
		if not require(not world.ferry.carrying and world.player.collision_layer==1,"dry disembark at actual ferry terminal"):quit(2);return
		print("FERRY PASS: terminal %d to %d, %.1f m" % [port,1-port,world.ferry.distance_metres])
	print("ARCHIPELAGO PASS: six dry arrivals; both bridges both directions; Working Quay boat %.1f m and swim; mounted %d, retired %d, peak %d" % [displacement,world.stream.good_count,world.stream.retired,world.stream.peak])
	print("STREAM PEAK %.1f ms attach at %s" % [world.stream.mount_peak_ms,world.stream.mount_peak_sector])
	quit(0)

func drive_leg(a:Vector2,b:Vector2,yaw:float,title:String)->bool:
	world.stream.prime(Vector3(a.x,0,a.y),2)
	for i in 5:await physics_frame
	var floor_y:float=world.floor_ray(a)
	if not require(is_finite(floor_y),title+" road start support"):return false
	world.sedan.position=Vector3(a.x,floor_y+.13,a.y)
	world.sedan.rotation.y=yaw
	world.sedan.velocity=Vector3.ZERO
	world.speed=0
	world.planar=Vector3.ZERO
	world.steering=0
	world.entered=true
	world.player.hide()
	world.player.collision_layer=0
	world.player.collision_mask=0
	var longest:=0.0
	var reached:=false
	frame_buffer.clear()
	sampling=true
	Input.action_press("ahead")
	for i in range(1800):
		await physics_frame
		var current:=Vector2(world.sedan.position.x,world.sedan.position.z)
		var along:float=(current-a).dot((b-a).normalized())
		longest=maxf(along,longest)
		var approach_radius:=4.0 if world.traffic.enabled else 2.5
		if current.distance_to(b)<approach_radius:
			reached=true;break
		if world.sedan.position.y<-4.0:break
	Input.action_release("ahead")
	sampling=false
	frame_summary(title)
	Input.action_press("brake")
	for i in 29:await physics_frame
	Input.action_release("brake")
	if not reached and world.traffic.enabled:
		for i in world.sedan.get_slide_collision_count():
			var hit:KinematicCollision3D=world.sedan.get_slide_collision(i)
			var body:Node=hit.get_collider()
			print("TRAFFIC BLOCKER: ",body.get_path() if is_instance_valid(body) else "unknown"," at ",hit.get_position())
		for d in world.traffic.active:
			if d.body and d.body.position.distance_to(world.sedan.position)<12:
				print("TRAFFIC NEAR: ",d.id," ",d.body.position," speed ",d.speed)
	if not require(reached and world.sedan.is_on_floor(),title+" progress %.1f m, ended at %s" % [longest,world.sedan.position]):return false
	print("DRIVE PASS: ",title," %.1f m, current tile " % longest,world.stream.cell)
	return true
