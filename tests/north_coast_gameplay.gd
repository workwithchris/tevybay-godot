extends SceneTree
var game:Node3D
var failed:=false

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,msg:String)->bool:
	if not ok:
		push_error("NATIVE NCR FAIL: "+msg)
		failed=true
	return ok

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	if game.traffic:game.traffic.enabled=false
	if game.people:game.people.enabled=false
	await frames(20)
	if not check(game.coast_mission!=null,"mission module instance"):quit(2);return
	var mission:Node3D=game.coast_mission
	var start:Vector3=mission.site("start").position
	await game.visit_region(["Quarry Dispatch QA",start.x,start.z])
	await frames(28)
	if not check(game.quarry_truck!=null and game.player.is_on_floor(),"dry quarry arrival and real pickup asset"):quit(2);return
	var response:String=mission.action(game.player.position,"",false)
	if not check(not response.is_empty() and mission.stage=="pickup","normal dispatch action"):quit(2);return
	await frames(10)
	var truck:CharacterBody3D=game.quarry_truck
	var access:=truck.position+truck.basis.x*2.0
	var foot:float=game.floor_ray(Vector2(access.x,access.z))
	game.player.position=Vector3(access.x,foot+.06,access.z)
	await frames(8)
	game.toggle_seat()
	await frames(12)
	if not check(game.entered and game.sedan==truck and mission.stage=="quarry","real pickup triggers cargo loading"):quit(2);return
	var home:=truck.position
	Input.action_press("ahead")
	await frames(92)
	Input.action_release("ahead")
	Input.action_press("brake")
	await frames(55)
	Input.action_release("brake")
	if not check(truck.position.distance_to(home)>9.0 and truck.is_on_floor(),"quarry pickup drives on surveyed terrain"):quit(2);return
	print("NATIVE NCR LAND PASS: %.2f m from actual loaded pickup" % truck.position.distance_to(home))
	game.entered=false
	game.player.collision_layer=1
	game.player.collision_mask=1
	game.player.show()
	var heli:Dictionary=mission.ride("helicopter")
	var pad:Vector3=heli.local
	await game.visit_region(["Flight pad QA",pad.x+4,pad.z])
	await frames(32)
	if not check(game.flight!=null and game.courier_boat!=null,"both northern vehicles spawn on authored pad and berth"):quit(2);return
	var craft:CharacterBody3D=game.flight.craft
	var beside:=craft.position+craft.basis.x*2.45
	var floor_y:float=game.floor_ray(Vector2(beside.x,beside.z))
	game.player.position=Vector3(beside.x,floor_y+.05,beside.z)
	await frames(5)
	if not check(game.flight.interact(game.player) and game.flight.aboard,"board actual North Head helicopter"):quit(2);return
	var origin:Vector3=craft.position
	Input.action_press("brake")
	await frames(98)
	Input.action_release("brake")
	if not check(craft.position.y-origin.y>7.0 and not game.flight.grounded,"helicopter takes off on original pad"):quit(2);return
	Input.action_press("ahead")
	await frames(77)
	Input.action_release("ahead")
	if not check(Vector2(craft.position.x-origin.x,craft.position.z-origin.z).length()>5.0,"airborne forward flight"):quit(2);return
	var dir:=craft.basis.z
	Input.action_press("reverse")
	for i in 110:
		await physics_frame
		if (craft.position-origin).dot(dir)<.3:break
	Input.action_release("reverse")
	await frames(25)
	Input.action_press("descend")
	await frames(268)
	Input.action_release("descend")
	await frames(26)
	print("NATIVE LANDING STATE ",craft.position," altitude ",game.road_height(craft.position.x,craft.position.z)," grounded ",game.flight.grounded," speed ",game.flight.speed," climb ",game.flight.climb_speed)
	if not check(game.flight.grounded and game.flight.interact(game.player) and not game.flight.aboard,"land and exit wind-free on actual ground"):quit(2);return
	print("NATIVE NCR AIR PASS: boarded, took off, flew, landed, and exited")
	var courier:CharacterBody3D=game.courier_boat.boat
	var wet_entry:=courier.position+courier.basis.x*2.3
	wet_entry.y=float(game.map.sea)-.39
	game.player.position=wet_entry
	game.marine=game.courier_boat
	await frames(7)
	if not check(game.courier_boat.toggle_boat(game.player),"board original northern carrier"):quit(2);return
	var mooring:=courier.position
	Input.action_press("ahead")
	await frames(165)
	Input.action_release("ahead")
	Input.action_press("brake")
	await frames(125)
	Input.action_release("brake")
	var water_move:=courier.position.distance_to(mooring)
	if not check(water_move>12 and game.water_at(Vector2(courier.position.x,courier.position.z)),"courier speedboat respects actual northern coast"):quit(2);return
	print("NATIVE NCR MARINE PASS: %.1f m on actual northern water" % water_move)
	quit(0)

func frames(count:int)->void:
	for i in count:await physics_frame
