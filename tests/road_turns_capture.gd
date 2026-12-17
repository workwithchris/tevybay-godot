extends SceneTree

## Low-angle captures of traffic mid-turn and a driven car, for checking that
## tyres sit on the road and vehicles follow the turning line.
## godot --path . --resolution 1280x720 --script res://tests/road_turns_capture.gd [-- --out /abs/dir]

var game:Node3D

func _initialize()->void:
	call_deferred("run")

func out_dir()->String:
	var args:=OS.get_cmdline_user_args()
	var i:=args.find("--out")
	return args[i+1] if i>=0 and i+1<args.size() else ProjectSettings.globalize_path("res://preview/RoadTurns")

## Progress of the sharpest bend on a route (largest heading change over 10 m).
## Route progress closest to p, searched within 10 m of the last value.
func nearest_progress(traffic,d,p:Vector2,last:float)->float:
	var best:=last
	var best_d:=INF
	for k in range(-20,41):
		var s:=last+float(k)*.25
		var q:Vector4=traffic.point_and_direction(d,s)
		var dd:=Vector2(q.x,q.y).distance_squared_to(p)
		if dd<best_d:
			best_d=dd
			best=s
	return best

func sharpest(traffic,d)->float:
	var best:=0.0
	var at:=0.0
	var s:=0.0
	while s<d.total:
		var a:Vector4=traffic.point_and_direction(d,s)
		var b:Vector4=traffic.point_and_direction(d,s+10.0)
		var turn:=absf(Vector2(a.z,a.w).angle_to(Vector2(b.z,b.w)))
		if turn>best:
			best=turn
			at=s+5.0
		s+=2.0
	return at

func shoot(name:String,eye:Vector3,target:Vector3)->void:
	game.camera.position=eye
	game.camera.look_at(target)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path:=out_dir().path_join("RoadTurns-%s.jpg" % name)
	if root.get_texture().get_image().save_jpg(path,.92)!=OK:
		push_error(path)
	print("ROAD TURNS SCREEN ",path)

func run()->void:
	DirAccess.make_dir_recursive_absolute(out_dir())
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.people.enabled=false
	game.label.get_parent().get_parent().hide()
	var traffic=game.traffic
	traffic.since_refresh=-1e9
	for d in traffic.active.duplicate():traffic.release(d)
	var wanted:={"family-sedan.glb":0,"city-bus.glb":0,"delivery-van.glb":0,"pickup-truck.glb":0}
	for d in traffic.drivers:
		var key:String=d.asset.get_file()
		if not wanted.has(key) or wanted[key]>0:continue
		var apex:=sharpest(traffic,d)
		d.progress=fposmod(apex-3.0,d.total)
		traffic.update_point(d)
		var at:=Vector3(d.current.x,0,d.current.y)
		game.stream.prime(at,1)
		game.player.position=at+Vector3.UP*30
		for i in 30:await physics_frame
		if not is_finite(traffic.dry_height(d.current)):continue
		d.body=traffic.instance_body(d)
		d.body.show()
		d.settled=false
		traffic.active.append(d)
		d.speed=4.0
		for i in 20:
			traffic.drive_agent(d,1.0/60.0,null)
			await physics_frame
		traffic.active.erase(d)
		var p:Vector3=d.body.global_position
		var side:Vector3=d.body.global_basis.x.normalized()
		var fwd:Vector3=d.body.global_basis.z.normalized()
		game.set_physics_process(false)
		await shoot(key.get_basename()+"-turn",p+side*6.5+fwd*2.5+Vector3.UP*.55,p+Vector3.UP*.4)
		game.set_physics_process(true)
		traffic.release(d)
		wanted[key]=1
	# Family sedan driven into a lane corner; shot mid-turn while still moving
	# (wheels steered and rolling), from the outside of the bend.
	var lane=traffic.drivers[0]
	var corner:float=sharpest(traffic,lane)
	var start:Vector4=traffic.point_and_direction(lane,corner-24.0)
	var where:=Vector3(start.x,0,start.y)
	game.stream.prime(where,1)
	game.player.position=where+Vector3.UP*30
	for i in 30:await physics_frame
	game.family_sedan.global_position=Vector3(start.x,traffic.dry_height(Vector2(start.x,start.y))+.2,start.y)
	game.family_sedan.rotation=Vector3(0,atan2(start.z,start.w),0)
	game.player.position=game.family_sedan.position
	game.player.hide()
	game.player.collision_layer=0
	game.player.collision_mask=0
	game.activate_car(game.family_sedan)
	game.entered=true
	# Steer toward the route a few metres ahead (pure pursuit) at a gentle
	# throttle until the car reaches the corner.
	var turn_seen:=0.0
	var s_here:=corner-24.0
	for i in 600:
		var car_now:Vector3=game.sedan.global_position
		s_here=nearest_progress(traffic,lane,Vector2(car_now.x,car_now.z),s_here)
		var aim:Vector4=traffic.point_and_direction(lane,s_here+6.0)
		var local:Vector3=game.sedan.global_transform.affine_inverse()*Vector3(aim.x,car_now.y,aim.y)
		var side:=clampf(-local.x/maxf(1.0,absf(local.z)),-1.0,1.0)
		await physics_frame
		game.drive(1.0/60.0,.45 if game.sedan.velocity.length()<6.0 else 0.0,-side,false)
		game.player.position=game.sedan.position
		turn_seen=maxf(turn_seen,absf(side))
		if s_here>corner-1.0 and turn_seen>.15:break
	var car:Vector3=game.sedan.global_position
	var cs:Vector3=game.sedan.global_basis.x.normalized()
	var fwd:Vector3=-game.sedan.global_basis.z.normalized()
	print("CAPTURE sedan %.1f m/s at %s" % [game.sedan.velocity.length(),car])
	game.set_physics_process(false)
	await shoot("sedan-driving-turn",car+cs*5.0+fwd*3.0+Vector3.UP*.8,car+Vector3.UP*.35)
	quit()
