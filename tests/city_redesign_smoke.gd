extends SceneTree

var game:Node3D
var total_foundations:=0

func _initialize()->void:
	call_deferred("run")

func require(condition:bool,problem:String)->bool:
	if not condition:
		push_error("CITY QA FAIL: "+problem)
		quit(2)
	return condition

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
	var checked:=0
	for key in data:
		var original_sector:=load("res://world/sectors/"+key+".scn") as PackedScene
		var original:=original_sector.instantiate()
		for id in data[key]:
			var p:Array=data[key][id]
			if p[9] is Dictionary and p[9].get("batch",false):continue
			var focus:=Vector3(p[2],p[3],p[4])
			game.stream.prime(focus,1)
			game.player.position=focus+Vector3(0,3,16)
			for i in 4:await physics_frame
			var tile:Vector2i=game.stream.tile(focus)
			var sector:Node=game.stream.active.get(tile)
			if not require(sector!=null and sector.scene_file_path.ends_with("city_sectors/"+String(key)+".scn"),"candidate tile not mounted "+key):return
			var site:Node3D=sector.get_node_or_null(String(id).validate_node_name())
			var prior:Node=original.get_node_or_null(String(id).validate_node_name())
			if not require(site!=null and prior!=null and site.global_position.distance_to(focus)<.005,"placement ID or coordinates changed unexpectedly "+id):return
			if not require(site.get_child(0).scene_file_path==p[1],"substitute model mismatch "+id):return
			if not require(not site.find_children("*","CollisionShape3D",true,false).is_empty(),"model collision missing "+id):return
			if p[9] is Dictionary:
				var found:MeshInstance3D=site.get_node_or_null("SurveyedStoneFoundation")
				if not require(found!=null and site.get_children().filter(func(n):return n is StaticBody3D).size()==2,"footing collider or mesh missing "+id):return
				var f:Dictionary=p[9]
				var cast_from:=site.to_global(Vector3(f.x,f.top+f.depth*.33,f.z))
				var cast_to:=site.to_global(Vector3(f.x,-f.depth*.18,f.z))
				var cast:=PhysicsRayQueryParameters3D.create(cast_from,cast_to,1)
				var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(cast)
				if not require(not hit.is_empty() and hit.collider.get_parent()==site,"support surface ray failed "+id):return
				total_foundations+=1
			checked+=1
			print("CITY PROPERTY PASS ",id)
		original.free()
	if not require(checked==14 and total_foundations==10,"unexpected edited properties"):return
	print("CITY PILOT PASS: 14 original lot IDs; 10 grounded collision foundations")
	game.entered=false
	game.cam_orbit=0.0
	game.player.position=Vector3(70.95,.1,-22.5)
	game.stream.prime(game.player.position,2)
	for i in 10:await physics_frame
	var path:Array[Vector2]=[]
	for z in [-51,-80,-109,-138,-167,-196,-220]:
		path.append(Vector2(70.95,z))
	if not require(await game.smoke_walk(path),"could not walk Sunport to Civic"):return
	print("CITY WALK PASS: Sunport to Civic")
	path.reverse()
	path.append(Vector2(70.95,-22.5))
	if not require(await game.smoke_walk(path),"could not return to Sunport on foot"):return
	print("CITY WALK PASS: Civic to Sunport")
	game.queue_free()
	await process_frame
	quit(0)
