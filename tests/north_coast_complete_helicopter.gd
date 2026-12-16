extends "res://tests/north_coast_land_drive.gd"

func check(ok:bool,message:String)->bool:
	if not ok:
		push_error("LIVE HELICOPTER DELIVERY: "+message)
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
	mission.save_path="/tmp/tevy-north-coast-helicopter-live.cfg"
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
	mission.action(game.player.position,"",false)
	if not check(mission.stage=="board" and mission.branch=="helicopter","air route not selected"):return
	var craft:CharacterBody3D=game.flight.craft
	var pad_side:=craft.position+craft.basis.x*3.15+craft.basis.z*(-2.1)
	game.cam_orbit=0.0
	var pad_path:Array[Vector2]=[Vector2(-123.5,-1900),Vector2(-126,-1907.9),Vector2(pad_side.x,pad_side.z)]
	if not check(await game.smoke_walk(pad_path),"could not walk from truck to helipad"):return
	game.flight.interact(game.player)
	if not check(game.flight.aboard,"could not board the original helicopter"):return
	var cross:Vector3=mission.site("helicopter_cross").position
	var arrive:Vector3=mission.site("helicopter_arrive").position
	if not check(await fly_toward(craft,cross,46.0,15.0),"could not pass the coastal gate"):return
	if not check(mission.stage=="arrive","coastal route did not register"):return
	if "--capture-north" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-North-Coast-Flight-Verified.jpg",.94)
	if not check(await fly_toward(craft,arrive,31.0,3.0),"could not reach Beacon landing pad"):return
	Input.action_press("descend")
	for i in range(590):
		if game.flight.grounded:break
		await physics_frame
	Input.action_release("descend")
	await frames(29)
	print("BEACON HELIPAD ",craft.position," goal ",arrive," stage ",mission.stage)
	if not check(game.flight.grounded and mission.stage=="deliver","no grounded handoff at Beacon"):return
	game.flight.interact(game.player)
	if not check(not game.flight.aboard,"could not exit Beacon helicopter"):return
	var depot:Vector3=mission.site("deliver").position
	game.cam_orbit=0.0
	var foot:=Vector2(game.player.position.x,game.player.position.z)
	var takeoff:=Vector2(craft.position.x,craft.position.z)
	var away:=foot+(foot-takeoff).normalized()*4.8
	print("BEACON EXIT ",foot," clear sidewalk approach ",away)
	var depot_path:Array[Vector2]=[away,Vector2(225,-1835),Vector2(192,-1835),Vector2(depot.x,depot.z)]
	if not check(await game.smoke_walk(depot_path),"could not walk to Beacon Depot"):return
	var verify:=ConfigFile.new()
	if not check(mission.garage_unlocked and mission.earned==1100 and verify.load(mission.save_path)==OK and bool(verify.get_value("north_coast","garage",false)) and int(verify.get_value("north_coast","earnings",0))==1100,"no verified payout and persistent unlock"):return
	if "--capture-north" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/Tevy-North-Coast-Delivery-Verified.jpg",.94)
	print("NORTH COAST HELICOPTER LIVE PASS: cargo truck, transfer walk, actual ground landing, depot handover, $1100 and saved garage")
	game.queue_free()
	await process_frame
	quit(0)

func fly_toward(craft:CharacterBody3D,to:Vector3,altitude:float,radius:float)->bool:
	for i in range(2100):
		var delta:=Vector2(to.x-craft.position.x,to.z-craft.position.z)
		var dist:=delta.length()
		var angle:=wrapf(atan2(delta.x,delta.y)-craft.rotation.y,-PI,PI)
		Input.action_release("left")
		Input.action_release("right")
		Input.action_release("ahead")
		Input.action_release("brake")
		Input.action_release("descend")
		if dist<radius and absf(game.flight.speed)<1.35 and absf(craft.position.y-altitude)<3.5:return true
		var error:=altitude-craft.position.y
		if error>.6:Input.action_press("brake",clampf(error*.16,.12,1.0))
		if error<-.6:Input.action_press("descend",clampf(-error*.17,.12,1.0))
		if absf(angle)>.018 and dist>radius*.82:
			var turn:=clampf(absf(angle)*2.2,.04,1.0)
			Input.action_press("left" if angle>0 else "right",turn)
		if absf(angle)<.46 and dist>radius*.82 and craft.position.y>18.0:
			Input.action_press("ahead",clampf((dist-radius*.75)/50.0,.09,.82))
		await physics_frame
	for key in ["left","right","ahead","brake","descend"]:Input.action_release(key)
	print("FLIGHT ENDED ",craft.position," destination ",to," mission ",game.coast_mission.stage)
	return false
