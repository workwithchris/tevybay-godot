extends "res://tests/north_coast_land_drive.gd"

func check(ok:bool,message:String)->bool:
	if not ok:
		push_error("LIVE BOAT DELIVERY: "+message)
		quit(2)
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	game.traffic.enabled=false
	while game.warming:await process_frame
	await frames(10)
	var mission:Node3D=game.coast_mission
	mission.save_path="/tmp/tevy-north-coast-boat-live.cfg"
	mission.garage_unlocked=false
	mission.earned=0
	mission.best_time=INF
	var dispatch:Vector3=mission.site("start").position
	await game.visit_region(["Quarry Dispatch QA",dispatch.x,dispatch.z])
	await frames(24)
	mission.action(game.player.position,"",false)
	var truck:CharacterBody3D=game.quarry_truck
	if not check(truck!=null,"original cargo truck missing"):return
	var p:=truck.position+truck.basis.x*2.1
	var h:float=game.floor_ray(Vector2(p.x,p.z))
	game.player.position=Vector3(p.x,h+.05,p.z)
	await frames(12)
	game.toggle_seat()
	await frames(4)
	if not check(game.entered and mission.stage=="quarry","could not board original pickup"):return
	for stage in ["quarry","pine","transfer"]:
		if mission.stage!=stage:continue
		var target:Vector3=mission.site(stage).position
		if not check(await follow_road(truck,target,stage),"truck could not clear "+stage):return
	if not check(mission.stage=="choose","transfer bay not reached"):return
	await stop()
	game.toggle_seat()
	if not check(not game.entered,"truck exit failed at transfer"):return
	mission.action(game.player.position,"",true)
	if not check(mission.stage=="board" and mission.branch=="boat","water route not selected"):return
	var boat:CharacterBody3D=game.courier_boat.boat
	var pier_path:Array[Vector2]=[Vector2(-123.5,-1900),Vector2(-123.5,-1924),Vector2(-128.402,-1931.745),Vector2(-127.376,-1936.024),Vector2(-123.8,-1951.6)]
	game.cam_orbit=0.0
	if not check(await game.smoke_walk(pier_path),"could not walk along the transfer pier"):return
	if not game.courier_boat.toggle_boat(game.player):
		var reach:=Vector2(boat.position.x,boat.position.z)
		for i in 300:
			if game.courier_boat.toggle_boat(game.player):break
			var d:=reach-Vector2(game.player.position.x,game.player.position.z)
			game.player_yaw=atan2(d.x,d.y)
			Input.action_press("ahead",.65)
			await physics_frame
		Input.action_release("ahead")
	if not check(game.courier_boat.aboard,"could not board the original courier boat"):return
	if not check(await sail(boat,Vector2(-117,-1970),4.0,8.0),"could not pull away from the transfer pier"):return
	if not check(await sail(boat,Vector2(-103,-2026),7.0,11.0),"could not round the western headland"):return
	if not check(await sail(boat,Vector2(73,-2026),8.0,15.0),"could not pass north of the headland"):return
	var cross:Vector3=mission.site("boat_cross").position
	var arrive:Vector3=mission.site("boat_arrive").position
	if not check(await sail(boat,Vector2(cross.x,cross.z),9.0,14.0),"could not clear the offshore buoy"):return
	if not check(mission.stage=="arrive","crossing didn't register"):return
	if not check(await sail(boat,Vector2(218,-1890),7.0,10.0),"could not reach the Beacon approach"):return
	if not check(await sail(boat,Vector2(226,-1870),3.0,6.0),"could not align the courier with the pier"):return
	if not check(await sail(boat,Vector2(220.7,-1860.0),.82,4.4),"could not stop alongside Beacon Pier"):return
	print("BEACON BOAT STOP ",boat.position," yaw ",boat.rotation.y)
	if not check(mission.stage=="deliver","pier stop didn't register"):return
	game.courier_boat.toggle_boat(game.player)
	if not check(not game.courier_boat.aboard,"could not step off the courier boat"):return
	print("BEACON BOAT EXIT ",game.player.position," swimming=",game.courier_boat.swimming)
	if game.courier_boat.swimming:
		var ashore:=Vector2(220.8,-1840.5)
		for i in range(600):
			if not game.courier_boat.swimming and game.player.is_on_floor():break
			var offset:=ashore-Vector2(game.player.position.x,game.player.position.z)
			game.player_yaw=atan2(offset.x,offset.y)
			Input.action_press("ahead",.79)
			Input.action_press("brake")
			await physics_frame
		Input.action_release("ahead")
		Input.action_release("brake")
	if not check(not game.courier_boat.swimming and game.player.is_on_floor(),"could not reach dry ground"):return
	var depot:Vector3=mission.site("deliver").position
	var depot_path:Array[Vector2]=[]
	if game.player.position.z< -1846 and absf(game.player.position.x-216)<12:
		depot_path.assign([Vector2(217,-1860.9),Vector2(212.1,-1853.9),Vector2(206.8,-1847),Vector2(204.2,-1843.4)])
	depot_path.append(Vector2(195,-1837))
	depot_path.append(Vector2(depot.x,depot.z))
	if not check(await game.smoke_walk(depot_path),"could not walk to Beacon Depot from the pier"):return
	var verify:=ConfigFile.new()
	if not check(mission.garage_unlocked and mission.earned==1250 and verify.load(mission.save_path)==OK and bool(verify.get_value("north_coast","garage",false)) and int(verify.get_value("north_coast","earnings",0))==1250,"no verified payout and persistent unlock"):return
	print("NORTH COAST BOAT LIVE PASS: cargo truck, transfer pier, real boat crossing, depot handover, $1250 and saved garage")
	game.queue_free()
	await process_frame
	quit(0)

func sail(boat:CharacterBody3D,goal:Vector2,radius:float,top:float)->bool:
	for i in range(3900):
		var delta:=goal-Vector2(boat.position.x,boat.position.z)
		var dist:=delta.length()
		var angle:=wrapf(atan2(delta.x,delta.y)-boat.rotation.y,-PI,PI)
		for key in ["ahead","left","right","brake"]:Input.action_release(key)
		if dist<radius and absf(game.courier_boat.boat_speed)<1.05:return true
		if absf(angle)>.020:
			Input.action_press("left" if angle>0 else "right",clampf(absf(angle)*1.9,.07,1.0))
		if absf(angle)<.65 and dist>radius*.71:
			Input.action_press("ahead",clampf(minf(top,(dist-radius*.65)*.64)/21.0,.14,.74))
		elif absf(game.courier_boat.boat_speed)>1:
			Input.action_press("brake",.43)
		await physics_frame
	for key in ["ahead","left","right","brake"]:Input.action_release(key)
	print("BOAT ENDED ",boat.position," destination ",goal," mission ",game.coast_mission.stage)
	return false
