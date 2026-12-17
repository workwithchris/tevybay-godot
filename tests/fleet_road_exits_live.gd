extends SceneTree
const Fleet:=preload("res://fleet_pilot.gd")
const Ground:=preload("res://vehicle_ground.gd")
var game:Node3D
# Surveyed targets along adjacent travel lanes. Keep enough lead along
# the lot to turn the four-wheel chassis without dropping it onto a road.
const GOALS:={
	"estate-car":Vector2(64,-13),
	"kei-van":Vector2(-44,-8),
	"offroad-4x4":Vector2(-51,-783),
	"classic-coupe":Vector2(120,-270),
}

func steer_out(body:CharacterBody3D,goal:Vector2)->bool:
	var origin:=Vector2(body.position.x,body.position.z)
	var last_pos:=origin
	var stalled:=0
	for t in 700:
		var p:=Vector2(body.position.x,body.position.z)
		var to:=goal-p
		if to.length()<1.40:return true
		var err:=angle_difference(body.rotation.y,atan2(to.x,to.y))
		var steer:=clampf(-err*2.6,-1.0,1.0)
		Input.action_press("right",maxf(steer,.001)) if steer>0 else Input.action_release("right")
		Input.action_press("left",maxf(-steer,.001)) if steer<0 else Input.action_release("left")
		Input.action_press("ahead",.28 if to.length()>4.8 else .17)
		await physics_frame
		if p.distance_to(last_pos)>.15:
			last_pos=p
			stalled=0
		else:stalled+=1
		if stalled>130:
			for i in body.get_slide_collision_count():
				var hit:=body.get_slide_collision(i)
				var collider:Node=hit.get_collider()
				if collider:print("FLEET EXIT BLOCKER ",body.name," ",collider.get_path()," normal ",hit.get_normal())
			break
	print("FLEET EXIT MISS ",body.name," start ",origin," last ",body.position," goal ",goal," yaw ",body.rotation.y)
	return false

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
	if not verify(game.fleet!=null and game.fleet.bodies.is_empty(),"assets mounted before startup warming"):return
	while game.warming:await process_frame
	if not verify(not game.fleet.bodies.has("offroad-4x4") and not game.fleet.bodies.has("classic-coupe"),"distant cars mounted during startup warming"):return
	if not verify(game.family_sedan.get_meta("vehicle_id")=="sunport-sedan","starter save ID changed"):return
	for slug:String in Fleet.SITES:
		if "--estate-photo-only" in OS.get_cmdline_user_args() and slug!="estate-car":continue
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
		if "--fleet-photos" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
			game.set_physics_process(false)
			var saved:Transform3D=game.camera.global_transform
			var target:=ride.position+Vector3.UP*.9
			game.camera.position=target+ride.basis*Vector3(-4.8 if slug=="estate-car" else 4.8,1.9,5.8)
			game.camera.look_at(target)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/tmp/tevy-fleet-photo-"+slug+".jpg",.94)
			game.camera.global_transform=saved
			game.set_physics_process(true)
		await pulse()
		if not verify(game.entered and game.sedan==ride and game.car_model()==slug,slug+" could not board via F"):return
		var begin:=ride.position
		var arrived:=await steer_out(ride,GOALS[slug])
		for action in ["ahead","left","right"]:Input.action_release(action)
		if not verify(arrived and ride.is_on_floor(),slug+" could not reach the adjacent lane"):return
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
	print("FLEET ROAD EXITS PASS")
	quit()
