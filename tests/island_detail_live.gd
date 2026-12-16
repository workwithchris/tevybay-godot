extends SceneTree

var world:Node3D
var frames_ms:Array[float]=[]
var sample_clock:=0
var profiling:=false

func sample()->void:
	var now:=Time.get_ticks_usec()
	if profiling and sample_clock>0:frames_ms.append((now-sample_clock)/1000.0)
	sample_clock=now

func _initialize()->void: call_deferred("run")

func ok(test:bool,reason:String)->bool:
	if not test:
		push_error("ISLAND QA: "+reason)
		quit(2)
	return test

func walk(name:String,points:Array[Vector2])->bool:
	var start:=points[0]
	await world.visit_region([name,start.x,start.y])
	for i in 12: await physics_frame
	frames_ms.clear()
	profiling=DisplayServer.get_name()!="headless"
	var complete:bool=await world.smoke_walk(points.slice(1))
	profiling=false
	if frames_ms.size()>1:
		var total:=0.0
		for ms in frames_ms:total+=ms
		frames_ms.sort()
		print("ISLAND PACE %s %.1f FPS p99 %.1f ms worst %.1f ms" % [name,1000.0*frames_ms.size()/total,frames_ms[floori((frames_ms.size()-1)*.99)],frames_ms[-1]])
	return complete

func run()->void:
	world=load("res://sunport.tscn").instantiate()
	root.add_child(world)
	while world.warming: await process_frame
	world.traffic.enabled=false
	world.people.enabled=false
	process_frame.connect(sample)
	if not ok(await walk("Saltwick Old Main Road",[Vector2(-242,376),Vector2(-242,386),Vector2(-242,395)]),"Saltwick landing-side road walk"):return
	if not ok(world.island_name(world.player.position).begins_with("SALTWICK"),"Saltwick regional heading"):return
	var salt:Node3D=world.stream.active.get(Vector2i(-3,3))
	var shelter:Node3D=salt.get_node_or_null("saltwick-main-dressing-turnout-shelter")
	if not ok(shelter!=null and shelter.get_child_count()>1,"old turnout shelter model and static collider remain"):return
	if not ok(await walk("Ironhaven Freight Yard",[Vector2(219,418),Vector2(224,419),Vector2(227,424)]),"Ironhaven freight approach walk"):return
	if not ok(world.island_name(world.player.position).begins_with("IRONHAVEN"),"Ironhaven regional heading"):return
	if not ok(await walk("Basantapur Landing",[Vector2(770,-469),Vector2(775,-478.5),Vector2(777,-478.5),Vector2(783,-467.5),Vector2(792,-463.5),Vector2(809,-463.5)]),"Basantapur stone approach walk"):return
	if not ok(world.island_name(world.player.position).begins_with("BASANTAPUR"),"Basantapur regional heading"):return
	world.stream.prime(Vector3(845,3,-520),2)
	for i in 8:await physics_frame
	var landmark_names:Dictionary={}
	var trails:=0
	var tevy_models:=0
	for sector in world.stream.active.values():
		if sector.has_node("BasantapurTrailSurface"):trails+=1
		for actor in sector.get_children():
			if str(actor.name).begins_with("heritage_"):landmark_names[str(actor.name)]=actor
			if actor.get_child_count()>0 and actor.get_child(0).scene_file_path.begins_with("res://assets/heritage/tevy-"):tevy_models+=1
	for key in ["heritage_kumari-ghar","heritage_taleju","heritage_kal-bhairav","heritage_hanuman-dhoka"]:
		var found:Node3D=landmark_names.get(key)
		if not ok(found!=null and found.get_child_count()>1,key+" art + original footprint"):return
	if not ok(landmark_names.size()==12 and trails>=5 and tevy_models>=10,"heritage inventory and terrain-following trails"):return
	print("ISLAND DETAIL PASS: Saltwick shelter and road walk; Ironhaven approach; Basantapur ",landmark_names.size()," heritage assets and ",trails," trail sectors")
	quit()
