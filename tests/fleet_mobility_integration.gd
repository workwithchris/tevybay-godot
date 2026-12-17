extends SceneTree
## QA-only integration: verifies the actual Sunport world and normal input
## dispatch. Each mode's dedicated test covers its longer route and physics.
var game:Node3D
var capture:=false

func _initialize()->void:run.call_deferred()

func verify(ok:bool,reason:String)->bool:
	if not ok:
		push_error("MOBILITY INTEGRATION: "+reason)
		quit(2)
	return ok

func frames(n:int)->void:
	for i in n:await physics_frame

func pulse(action:String)->void:
	var event:=InputEventAction.new()
	event.action=action
	event.pressed=true
	Input.parse_input_event(event)
	await frames(2)
	event=InputEventAction.new()
	event.action=action
	Input.parse_input_event(event)
	await frames(3)

func place_player(point:Vector3)->void:
	game.player.global_position=point
	game.player.velocity=Vector3.ZERO
	await frames(8)

func approach(spot:Vector2)->void:
	game.stream.prime(Vector3(spot.x,0,spot.y),1)
	await frames(3)
	var height:float=game.floor_ray(spot)
	await place_player(Vector3(spot.x,height+.08 if is_finite(height) else float(game.map.sea)+.5,spot.y))

func wait_for(get_ride:Callable)->Node3D:
	for i in 190:
		var ride:Node3D=get_ride.call()
		if is_instance_valid(ride):return ride
		await physics_frame
	return null

func photo(ride:Node3D,id:String)->void:
	if not capture:return
	game.set_physics_process(false)
	var saved:Transform3D=game.camera.global_transform
	var look:=ride.global_position+Vector3.UP*.64
	var offset:=Vector3(-2.8,1.45,4.1)
	if id=="light-aircraft":offset=Vector3(-6.5,3.6,9.0)
	if id in ["flat-bottom-boat","personal-watercraft"]:offset=Vector3(4.0,2.7,3.8)
	var view:=look+ride.global_basis.orthonormalized()*offset
	var omit:Array[RID]=[game.player.get_rid()]
	if ride is CollisionObject3D:omit.append(ride.get_rid())
	var hit:=ride.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(look,view,1,omit))
	if not hit.is_empty():view=hit.position+(.25*(look-hit.position).normalized())
	game.camera.position=view
	if view.distance_to(look)>.15:game.camera.look_at(look)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/tmp/Tevy-mobility-"+id+".jpg",.93)
	game.camera.global_transform=saved
	game.set_physics_process(true)

func finish_on_foot(id:String)->bool:
	await pulse("reset_position")
	for i in 65:
		if game.player.is_on_floor():break
		await physics_frame
	return verify(game.current_focus()==game.player and not game.entered and game.player.visible and game.player.collision_layer==1 and game.player.is_on_floor(),id+" did not release and reset via normal R")

func run()->void:
	capture="--mobility-photos" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	game.traffic.enabled=false
	while game.warming:await process_frame
	var args:=OS.get_cmdline_user_args()
	if "--fleet-mobility-qa" not in args:
		if not verify(game.mobility_bikes==null and game.mobility_water==null and game.mobility_plane==null,"optional controllers loaded without QA flag"):return
		print("MOBILITY DEFAULT PASS: all optional modes disabled")
		game.queue_free()
		await process_frame
		quit()
		return
	if not verify(game.mobility_bikes!=null and game.mobility_water!=null and game.mobility_plane!=null,"one or more QA modules failed to load"):return
	if "--mobility-atlas-only" in args:
		var checked:=0
		for point:Array in game.atlas.arrivals:
			if not String(point[0]).begins_with("QA ·"):continue
			await game.visit_region(point)
			await frames(24)
			if not verify(game.atlas_notice==point[0] and game.on_dry_foot(),String(point[0])+" has no usable Atlas arrival"):return
			checked+=1
		if not verify(checked==7,"expected seven QA Atlas arrivals"):return
		print("MOBILITY ATLAS PASS: seven dry QA arrivals")
		game.queue_free()
		await process_frame
		quit()
		return
	var bike_specs:Dictionary=game.mobility_bikes.get_script().get_script_constant_map()["SPECS"]
	var only_plane:bool="--mobility-plane-only" in args
	var only_water:bool="--mobility-water-only" in args
	for id:String in ([] if only_plane or only_water else bike_specs.keys()):
		var spot:Vector2=bike_specs[id].p
		await approach(spot+Vector2(3.0,0))
		var bike:Node3D=await wait_for(func():return game.mobility_bikes.rides.get(id,{}).get("body"))
		if not verify(bike!=null,id+" did not stream in"):return
		var side:=bike.global_basis.x
		var q:=bike.global_position+side*1.35
		var y:float=game.floor_ray(Vector2(q.x,q.z))
		await place_player(Vector3(q.x,y+.07,q.z))
		if String(game.mobility_bikes.hud_hint(game.player)).is_empty():
			q=bike.global_position-side*1.35
			y=game.floor_ray(Vector2(q.x,q.z))
			await place_player(Vector3(q.x,y+.07,q.z))
		await photo(bike,id)
		await pulse("interact")
		if not verify(game.current_focus()==bike and not game.on_dry_foot(),id+" failed normal F dispatch"):return
		await frames(25)
		await pulse("interact")
		await frames(5)
		if not verify(game.current_focus()==game.player and game.player.visible,id+" failed stopped dismount"):return
		print("MOBILITY BICYCLE/BIKE PASS: ",id)
		if not await finish_on_foot(id):return
	for id:String in ([] if only_plane else game.mobility_water.sites.keys()):
		var site:Dictionary=game.mobility_water.sites[id]
		var board:Vector3=site.board
		await approach(Vector2(board.x,board.z))
		var ride:Node3D=await wait_for(func():return game.mobility_water.rides.get(id))
		if not verify(ride!=null,id+" did not stream in"):return
		await place_player(board)
		await photo(ride.boat,id)
		await pulse("interact")
		if not verify(game.marine==ride and game.current_focus()==ride.boat and game.vehicle_state().id==id,id+" failed F dispatch or current ride state"):return
		if not await finish_on_foot(id):return
		print("MOBILITY BOAT PASS: ",id)
	if only_water:
		game.queue_free()
		await process_frame
		quit()
		return
	var plane_home:Vector2=game.mobility_plane.get_script().get_script_constant_map()["HOME"]
	await game.visit_region(["QA · Palm Light Aircraft",plane_home.x+3.0,plane_home.y+.4])
	await frames(12)
	var craft:Node3D=await wait_for(func():return game.mobility_plane.craft)
	if not verify(craft!=null,"Palm aircraft never streamed in; player %s, near-surface %s, loading %s, failed %s" % [game.player.position,game.mobility_plane.surface(plane_home),game.mobility_plane.loading,game.mobility_plane.load_failed]):return
	await photo(craft,"light-aircraft")
	await pulse("interact")
	if not verify(game.current_focus()==craft and game.vehicle_state().kind=="aircraft","Palm aircraft failed normal F dispatch"):return
	await pulse("interact")
	if not verify(game.current_focus()==game.player and game.player.visible,"Palm aircraft failed stopped exit"):return
	print("MOBILITY AIRCRAFT INPUT PASS" if only_plane else "MOBILITY INTEGRATION PASS: 4 two-wheelers, 2 small boats, and 1 light aircraft")
	game.queue_free()
	await process_frame
	quit()
