extends SceneTree
const Fleet:=preload("res://fleet_pilot.gd")
const Ground:=preload("res://vehicle_ground.gd")
var game:Node3D

func _initialize()->void:run.call_deferred()

func verify(ok:bool,reason:String)->bool:
	if not ok:
		push_error("FLEET PILOT: "+reason)
		quit(2)
	return ok

func ticks(n:int)->void:
	for i in n:await physics_frame

func pulse()->void:
	var event:=InputEventAction.new()
	event.action="interact"
	event.pressed=true
	Input.parse_input_event(event)
	await ticks(2)
	event=InputEventAction.new()
	event.action="interact"
	Input.parse_input_event(event)
	await ticks(2)

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	game.traffic.enabled=false
	if not verify(game.fleet!=null and game.fleet.bodies.is_empty(),"assets mounted during boot"):return
	if not verify(game.family_sedan.get_meta("vehicle_id")=="sunport-sedan","starter save ID changed"):return
	for slug:String in Fleet.SITES:
		var site:Array=Fleet.SITES[slug]
		var p:=Vector3(site[0],0.0,site[1])
		game.stream.prime(p,1)
		await ticks(3)
		var side:=Basis(Vector3.UP,site[2]).x
		var q:=p+side*2.3
		var y:float=game.floor_ray(Vector2(q.x,q.z))
		if not verify(is_finite(y),slug+" no dry approach"):return
		game.player.position=Vector3(q.x,y+.10,q.z)
		game.player.velocity=Vector3.ZERO
		for i in 200:
			if game.fleet.bodies.has(slug):break
			await ticks(1)
		await ticks(18)
		var ride:CharacterBody3D=game.fleet.bodies.get(slug)
		if not verify(ride!=null,slug+" did not stream into its bay"):return
		var rig:Dictionary=game.wheel_rig(ride)
		if not verify(rig.get("wheels",[]).size()==4 and float(rig.wheelbase)>1.5,slug+" incomplete wheel rig"):return
		var max_gap:=0.0
		for gap:float in Ground.tyre_gaps(rig,ride.get_world_3d().direct_space_state,[ride.get_rid()]):
			if not verify(is_finite(gap) and absf(gap)<.10,slug+" ungrounded tyre: "+str(gap)):return
			max_gap=maxf(max_gap,absf(gap))
		await pulse()
		if not verify(game.entered and game.sedan==ride and game.car_model()==slug,slug+" could not board via F"):return
		var begin:=ride.position
		var heading:=ride.rotation.y
		Input.action_press("ahead")
		await ticks(45)
		Input.action_press("left")
		await ticks(9)
		Input.action_release("left")
		Input.action_release("ahead")
		if not verify(ride.position.distance_to(begin)>2.5 and game.speed>2.0 and absf(angle_difference(heading,ride.rotation.y))>.02,slug+" did not drive and steer"):return
		Input.action_press("brake")
		await ticks(66)
		Input.action_release("brake")
		if not verify(absf(game.speed)<.4 and game.car_condition()==100.0,slug+" did not stop cleanly"):return
		await pulse()
		await ticks(8)
		if not verify(not game.entered and game.player.is_on_floor() and game.player.visible,slug+" did not exit on dry ground"):return
		print("FLEET PASS ",slug,"  distance %.2f m  parked tyre gap %.3f m" % [ride.position.distance_to(begin),max_gap])
	game.queue_free()
	await process_frame
	print("FLEET PILOT PASS")
	quit()
