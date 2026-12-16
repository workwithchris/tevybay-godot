extends SceneTree

func _initialize()->void:
	call_deferred("run")

func ensure(ok:bool,message:String)->bool:
	if not ok:
		push_error("PALM QA: "+message)
		quit(2)
	return ok

func run()->void:
	var game:Node3D=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var ridge:bool="--ridge" in OS.get_cmdline_user_args()
	var lighthouse:bool="--lighthouse" in OS.get_cmdline_user_args()
	var district:="LIGHTHOUSE" if lighthouse else ("RIDGE" if ridge else "PALM")
	if "--saltwick" in OS.get_cmdline_user_args():district="SALTWICK"
	if "--ironhaven" in OS.get_cmdline_user_args():district="IRONHAVEN"
	var report:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-%s-foundation-report.json" % district.to_lower()))
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
	var checked:=0
	var hits:=0
	var sectors:Dictionary={}
	var walks:=0
	for row in report.kept:
		var id:String=row[0]
		var key:String=row[1]
		var lot:Array=data[key][id]
		var focus:=Vector3(lot[2],lot[3],lot[4])
		game.stream.prime(focus,1)
		game.player.position=focus+Vector3(18,5,18)
		for i in 3:await physics_frame
		var sector:Node3D=game.stream.active.get(game.stream.tile(focus))
		var site:Node3D=sector.get_node_or_null(id.validate_node_name())
		if not ensure(site!=null and site.global_position.distance_to(focus)<.004,id+" original position"):return
		if not ensure(site.get_child(0).scene_file_path==lot[1],id+" original teardown"):return
		var batch:=sector.get_node_or_null("SurveyedFootingBatch")
		if not ensure(batch!=null and batch.mesh.get_surface_count()==1,id+" one local render batch"):return
		sectors[key]=true
		var bodies:=site.get_children().filter(func(child):return child is StaticBody3D)
		if not ensure(bodies.size()==2,id+" no independent footing collider"):return
		var body:StaticBody3D=bodies[1]
		var shape:CollisionShape3D=body.get_child(0)
		var f:Dictionary=lot[9]
		if not ensure(absf(shape.shape.size.y-f.depth)<.001 and body.position.y<0,id+" bad support thickness"):return
		var check:=PhysicsShapeQueryParameters3D.new()
		check.shape=SphereShape3D.new()
		check.shape.radius=.04
		check.transform=Transform3D(Basis.IDENTITY,body.global_position)
		var overlap:=game.get_world_3d().direct_space_state.intersect_shape(check,32)
		if not ensure(overlap.any(func(e):return e.collider==body),id+" no world physics support"):return
		for u in [-.44,0.0,.44]:
			for v in [-.44,0.0,.44]:
				var from:=site.to_global(Vector3(f.x+u*f.width,f.top+.20,f.z+v*f.length))
				var ray:=PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*(f.depth+.5),1)
				var hit:=game.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty() and hit.collider==body:hits+=1
		if f.has("approach"):
			var path:Array[Vector2]=[]
			for j in range(0,f.approach.points.size(),3):
				var dot:Array=f.approach.points[j]
				path.push_front(Vector2(dot[0],dot[2]))
			var last:Array=f.approach.points.back()
			game.player.position=Vector3(last[0],last[1]+.08,last[2])
			game.player.velocity=Vector3.ZERO
			game.cam_orbit=0.0
			for i in 7:await physics_frame
			if not ensure(await game.smoke_walk(path),id+" sidewalk to frontage walk failed"):return
			path.reverse()
			path.append(Vector2(last[0],last[2]))
			if not ensure(await game.smoke_walk(path),id+" frontage to sidewalk walk failed"):return
			walks+=1
			print("PALM WALK PASS ",id)
		checked+=1
	if district=="PALM" and not ensure(walks==3,"three bidirectional frontage walks required"):return
	if not ensure(checked>0 and hits>0,"district has no verified supports"):return
	print(district," FOUNDATION PASS ",checked," preserved parcels, ",sectors.size()," material batches, ",hits," exposed ray hits")
	game.queue_free()
	await process_frame
	quit(0)
