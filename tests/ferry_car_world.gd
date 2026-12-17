extends SceneTree
const Ferry := preload("res://tevy_ferry.gd")
const ORIGIN := Vector2(-60,400)
var host := Node3D.new()
var car := CharacterBody3D.new()
var ferry: Node3D
var ready_port := true

func _initialize()->void:
	_run.call_deferred()

func fail(message:String)->void:
	push_error("FAIL: " + message)
	quit(1)

func _height(p:Vector2)->float:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,220,p.y),Vector3(p.x,-20,p.y),2)
	var hit:=host.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)

func _ready(_p:Vector2)->bool:
	return ready_port

func _support(p:Vector2)->float:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,5,p.y),Vector3(p.x,-3,p.y),3,[car.get_rid()])
	var hit:=host.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)

func _load_near(p:Vector2,seen:Dictionary)->void:
	var cell:=Vector2i(floori(p.x/100.0),floori(p.y/100.0))
	for dz in range(-1,2):
		for dx in range(-1,2):
			var tile:=cell+Vector2i(dx,dz)
			if seen.has(tile): continue
			var address:="res://world/sectors/%d_%d.scn" % [tile.x,tile.y]
			if ResourceLoader.exists(address):
				seen[tile]=true
				var sector:=load(address) as PackedScene
				host.add_child(sector.instantiate())

func _drive(toward:Vector2,dist:float,pace:float)->bool:
	var start:=Vector2(car.position.x,car.position.z)
	var turn:=atan2(toward.x,toward.y)
	car.rotation.y=turn
	for tick in ceili((dist+5.0)*60.0/pace):
		var v_y:float=-1.0 if car.is_on_floor() else car.velocity.y-22.0/60.0
		car.velocity=Vector3(toward.x*pace,v_y,toward.y*pace)
		car.move_and_slide()
		var travelled:float=(Vector2(car.position.x,car.position.z)-start).dot(toward)
		if car.position.y<-.9:
			print("LOST FOOTING at ",car.position," after ",travelled," m, support ",_support(Vector2(car.position.x,car.position.z)))
			return false
		if travelled>=dist:
			print("DRIVE ",travelled," m to ",car.position," tyres on ",car.is_on_floor())
			car.velocity=Vector3.ZERO
			return car.is_on_floor()
		await physics_frame
	print("STOPPED at ",car.position," after ",(Vector2(car.position.x,car.position.z)-start).dot(toward)," m")
	for k in car.get_slide_collision_count():
		var hit:=car.get_slide_collision(k)
		print("COLLIDER ",hit.get_collider()," normal ",hit.get_normal()," position ",hit.get_position())
	return false

func _run()->void:
	root.add_child(host)
	if "--with-tidewalk" in OS.get_cmdline_user_args():
		var path:=preload("res://sunport_tidewalk.gd").new()
		host.add_child(path)
		path.setup(StandardMaterial3D.new())
	ferry=Ferry.new()
	host.add_child(ferry)
	if not ferry.configure(ORIGIN,_height,_ready): return fail("ferry config or GLB")
	if "--wave-regression" in OS.get_cmdline_user_args():
		ferry.wave_height=func(pos:Vector3)->float:return sin(pos.x*.29+pos.z*.42)*.15
	var seen:Dictionary={}
	for i in 2: _load_near(ferry.terminal(i),seen)
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1.88,1.15,4.46)
	shape.shape=box
	shape.position.y=1.15*.5+.08
	car.add_child(shape)
	host.add_child(car)
	car.floor_snap_length=.48
	car.floor_max_angle=deg_to_rad(48)
	car.collision_mask=3
	await physics_frame
	ferry.step_ferry(.02)
	await physics_frame
	for i in 2:
		for m in [-12.0,-9.0,-6.0,-4.0,0.0,10.0,13.7]:
			print("GROUND port ",i," offset ",m," y ",_height(ferry._offset(i,m))," support ",_support(ferry._offset(i,m)))
	var i:=0
	var p:Vector2=ferry._offset(i,-11.0)
	var height:=_height(p)
	if not is_finite(height): return fail("No terra firma at test start")
	car.position=Vector3(p.x,height+.03,p.y)
	await physics_frame
	for voyage in 2:
		i=voyage
		var normal:Vector2=(ferry._offset(i,1.0)-ferry._offset(i,0.0)).normalized()
		if voyage==0:
			if not await _drive(normal,44.0,5.5): return fail("could not drive from ground onto Sunport ramp and deck")
		else:
			if not await _drive(normal,48.0,5.5): return fail("could not drive onto Palm ramp and deck")
		if not ferry.try_car(car,0) or not ferry.carrying_car: return fail("properly boxed sedan cannot depart")
		if car.collision_layer!=0 or car.collision_mask!=0: return fail("car remained collidable during deck lock")
		var local:Vector3=ferry.ship.to_local(car.position)
		ready_port=false
		for tick in 400:
			ferry.step_ferry(.20)
			if not ferry.underway:break
		if not ferry.carrying_car: return fail("sedan released before shore is loaded")
		if ferry.ship.to_local(car.position).distance_to(local)>.002:return fail("sedan shifted relative to deck")
		ready_port=true
		ferry.step_ferry(.02)
		await physics_frame
		if ferry.carrying_car or car.collision_layer!=1 or car.collision_mask!=3:return fail("sedan not ready to drive")
		var berth_out:Vector2=(ferry._offset(1-i,0.0)-ferry._offset(1-i,1.0)).normalized()
		var target:Vector2=ferry._offset(1-i,-11.0)
		var travel:float=(target-Vector2(car.position.x,car.position.z)).dot(berth_out)
		if not await _drive(berth_out,travel,6.0): return fail("could not drive off at port %d" % (1-i))
		var dry:float=_height(Vector2(car.position.x,car.position.z))
		if not is_finite(dry) or absf(car.position.y-dry)>.25: return fail("final position is not grounded on the island")
	print("PASS: real Sunport and Palm sectors; same sedan drove onto, rode, and drove off the 505 m ferry in both directions.")
	quit()
