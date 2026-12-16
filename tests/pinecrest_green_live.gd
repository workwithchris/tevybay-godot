extends SceneTree

var game:Node3D
func _initialize()->void:call_deferred("run")

func check(ok:bool,label:String)->bool:
	if not ok:
		push_error("RIDGE GREEN QA: "+label+" at "+str(game.player.position))
		quit(2)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	while game.warming:await process_frame
	game.traffic.enabled=false
	game.people.enabled=false
	var region:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/pinecrest-green.json"))
	var start:Vector2=Vector2(region.start[0],region.start[1])
	await game.visit_region(["Pinecrest Ridge Green path",start.x,start.y])
	for i in 10:await physics_frame
	var tile:Node3D=game.stream.active.get(Vector2i(-1,-12))
	if not check(tile and tile.has_node("pinecrest-green-path") and tile.has_node("pinecrest-green-court"),"court and public path mounted"):return
	var lodge:=tile.get_node_or_null("north-workshop-building-23")
	if not check(lodge!=null and lodge.get_child(0).scene_file_path=="res://assets/world/timber-frame-house.glb" and lodge.get_child_count()>=3,"new anchored lodge and collision"):return
	var props:=0
	for child in tile.get_children():
		if str(child.name).begins_with("RidgeGreenProp"):props+=1
	if not check(props>=5,"original plant and bench assets"):return
	var points:Array[Vector2]=[]
	for p in region.walk:points.append(Vector2(p[0],p[1]))
	points.append(Vector2(region.court[0],region.court[1]))
	if not check(await game.smoke_walk(points),"sidewalk to green without jumping"):return
	var steps:Array[Vector2]=[Vector2(-30.65,-1151.5),Vector2(-30.65,-1154.0),Vector2(-30.65,-1157.62)]
	if not check(await game.smoke_walk(steps),"walk safely up to the lodge threshold"):return
	if not check(game.player.position.y>60.38,"lodge threshold step height reached"):return
	steps.reverse()
	if not check(await game.smoke_walk(steps),"walk back down the lodge steps"):return
	if DisplayServer.get_name()!="headless" and "--green-frame" in OS.get_cmdline_user_args():
		game.set_physics_process(false)
		game.camera.position=Vector3(-36.5,60.6,-1147.3)
		game.camera.look_at(Vector3(-26.7,61.7,-1159.5))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-Pinecrest-Ridge-Green.jpg",.94)
		game.set_physics_process(true)
	points.reverse()
	if not check(await game.smoke_walk(points),"green to sidewalk without jumping"):return
	var atlas_found:=false
	for p in game.atlas.arrivals:
		if p[0]=="Pinecrest · Ridge Green":atlas_found=true
	if not check(atlas_found,"Ridge Green atlas arrival"):return
	print("RIDGE GREEN LIVE PASS: anchored lodge, ",props," Tevy assets, public walk both ways and atlas arrival")
	quit()
