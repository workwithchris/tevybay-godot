extends Node3D
## Opt-in imported ride pilot. Controls: F mount/dismount, W pedal/throttle,
## S service brake then walking reverse, A/D steer, Space stronger braking.
## Place/release over surveyed collision, not just the nominal terrain.

const ASSETS := "res://assets/twowheel/"
const GROUND := preload("res://vehicle_ground.gd")
const RIDER := preload("res://twowheel_rider.gd")
# World X/Z, heading, max speed, acceleration, braking, off-road grip, seat center,
# horizontal grip midpoint, and approximate grip half-width.
const SPECS := {
	"city-bicycle": {"name":"City bicycle • Basantapur", "p":Vector2(775,-478.5), "yaw":.5, "top":7.1, "accel":3.3, "brake":7.0, "grip":.72, "seat":Vector3(0,.90,-.27), "grip_at":Vector3(0,1.07,.41), "bar":.27},
	"mountain-bicycle": {"name":"Mountain bicycle • Pinecrest", "p":Vector2(-42.5,-1137.1), "yaw":4.57079632, "top":9.4, "accel":4.0, "brake":8.2, "grip":.88, "seat":Vector3(0,.91,-.29), "grip_at":Vector3(0,1.03,.44), "bar":.33},
	"motor-scooter": {"name":"Motor scooter • Sunport", "p":Vector2(-52.3,-18.4), "yaw":.1, "top":13.5, "accel":5.7, "brake":9.0, "grip":.77, "seat":Vector3(0,.93,-.29), "grip_at":Vector3(0,1.11,.36), "bar":.27},
	"dirt-bike": {"name":"Dirt bike • Pinecrest", "p":Vector2(-67.4,-784.6), "yaw":2.0, "top":17.5, "accel":7.9, "brake":10.8, "grip":.94, "seat":Vector3(0,1.01,-.26), "grip_at":Vector3(0,1.19,.40), "bar":.33},
}
const LOAD_RADIUS:=85.0
const PRESENT_RADIUS:=55.0
const RETIRE_RADIUS:=115.0

var game:Node3D
var rides:Dictionary={}
var jobs:Dictionary={}
var packs:Dictionary={}
var age:=0.0
var ride:CharacterBody3D
var aboard:=false
var speed:=0.0
var steering:=0.0
var roll:=0.0
var spin:=0.0
var pedal_phase:=0.0
var pose_driver:=RIDER.new()

func configure(world:Node3D)->void:
	game=world

func refresh(focus:Vector3,dt:float)->void:
	age+=dt
	if age<.20:return
	age=0.0
	var here:=Vector2(focus.x,focus.z)
	for slug:String in jobs.keys():
		var path:=ASSETS+slug+".glb"
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_LOADED:
				var packed:=ResourceLoader.load_threaded_get(path) as PackedScene
				if packed:packs[slug]=packed
				jobs.erase(slug)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				jobs.erase(slug)
	for slug:String in SPECS:
		var spec:Dictionary=SPECS[slug]
		var distance:float=here.distance_to(spec.p)
		if rides.has(slug):
			var old:CharacterBody3D=rides[slug].body
			var from_old:=here.distance_to(Vector2(old.global_position.x,old.global_position.z))
			if old!=ride and from_old>RETIRE_RADIUS:
				rides.erase(slug)
				packs.erase(slug)
				old.queue_free()
			continue
		if distance>LOAD_RADIUS:
			packs.erase(slug)
			continue
		if not packs.has(slug) and not jobs.has(slug):
			var path:=ASSETS+slug+".glb"
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
				jobs[slug]=true
		if distance>PRESENT_RADIUS or not packs.has(slug):continue
		var home:=Vector3(spec.p.x,0,spec.p.y)
		if not game.stream.ready_at(home) or game.water_at(spec.p):continue
		var h:float=game.floor_ray(spec.p)
		if not is_finite(h) or h<float(game.map.sea)+.11:continue
		home.y=h+.02
		if _mount_model(slug,packs[slug],home):return # one attachment per tick

func _mount_model(slug:String,packed:PackedScene,home:Vector3)->bool:
	var spec:Dictionary=SPECS[slug]
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	var front:=visual.find_child("wheel_F",true,false) as Node3D
	var rear:=visual.find_child("wheel_R",true,false) as Node3D
	var bar:=visual.find_child("handlebar",true,false) as Node3D
	if not bar:bar=visual.find_child("fork",true,false) as Node3D
	if not front or not rear or not bar:
		visual.free()
		return false
	var raw_f:=GROUND.relative_xform(front,visual).origin
	var raw_r:=GROUND.relative_xform(rear,visual).origin
	var rad_f:=_wheel_radius(front,visual,raw_f)
	var rad_r:=_wheel_radius(rear,visual,raw_r)
	var baseline:=minf(raw_f.y-rad_f,raw_r.y-rad_r)
	var body:=CharacterBody3D.new()
	body.name=slug.to_pascal_case()+"Ride"
	body.set_meta("vehicle_id","fleet-"+slug)
	body.set_meta("vehicle_name",spec.name)
	body.floor_snap_length=.46
	body.floor_max_angle=deg_to_rad(47)
	body.collision_layer=1
	body.collision_mask=3
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(.56,1.15,clampf(raw_f.z-raw_r.z+.40,1.36,1.68))
	collision.shape=box
	collision.position=Vector3(0,box.size.y/2+.065,(raw_f.z+raw_r.z)*.5)
	body.add_child(collision)
	var rack:=Node3D.new()
	rack.name="ContactAndLean"
	body.add_child(rack)
	rack.add_child(visual)
	visual.position.y=-baseline
	var space:=get_world_3d().direct_space_state
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=box
	q.transform=Transform3D(Basis(Vector3.UP,spec.yaw),home+Basis(Vector3.UP,spec.yaw)*collision.position)
	q.collision_mask=1
	if not space.intersect_shape(q,1).is_empty():
		body.free()
		return false
	add_child(body)
	body.global_position=home
	body.rotation.y=spec.yaw
	var crank:=visual.find_child("cranks",true,false) as Node3D
	var pedals:Array[Dictionary]=[]
	for label in ["pedal_L","pedal_R"]:
		var pedal:=visual.find_child(label,true,false) as Node3D
		if pedal:pedals.append({"node":pedal,"base":pedal.basis,"side":1 if pedal.position.x>0 else -1})
	rides[slug]={"body":body,"rack":rack,"visual":visual,"front":front,"front_basis":front.basis,"rear":rear,"rear_basis":rear.basis,
		"bar":bar,"bar_basis":bar.basis,"crank":crank,"crank_basis":crank.basis if crank else Basis.IDENTITY,"pedals":pedals,
		"rad_f":rad_f,"rad_r":rad_r,"patch_f":raw_f-Vector3.UP*(baseline+rad_f),"patch_r":raw_r-Vector3.UP*(baseline+rad_r)}
	_contact(rides[slug],0.,1.)
	return true

func _wheel_radius(root:Node3D,model:Node3D,center:Vector3)->float:
	var radius:=.17
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		var aabb:=GROUND.relative_xform(mesh,model)*mesh.get_aabb()
		radius=maxf(radius,center.y-aabb.position.y)
	return clampf(radius,.12,.50)

func active_actor()->Node3D:
	return ride if aboard else null

func ride_state()->Dictionary:
	if not is_instance_valid(ride):return {}
	return {"id":ride.get_meta("vehicle_id"),"name":ride.get_meta("vehicle_name"),"kind":"two-wheel","speed":absf(speed),"grounded":ride.is_on_floor()}

func _nearest(player:CharacterBody3D)->String:
	if aboard or not player.is_on_floor():return ""
	var found:=""
	var best:=2.25
	for slug:String in rides:
		var body:CharacterBody3D=rides[slug].body
		var p:=body.global_position
		var d:=player.global_position.distance_to(p)
		if d>=best:continue
		var q:=PhysicsRayQueryParameters3D.create(player.global_position+.8*Vector3.UP,p+.72*Vector3.UP,1,[body.get_rid(),player.get_rid()])
		if not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty():continue
		best=d
		found=slug
	return found

func hud_hint(player:CharacterBody3D)->String:
	if aboard:return "[F] Dismount when stopped"
	var slug:=_nearest(player)
	return "" if slug.is_empty() else "[F] Ride %s" % String(SPECS[slug].name).get_slice(" • ",0)

func interact(player:CharacterBody3D)->bool:
	if aboard:
		if absf(speed)<=.8 and (ride.is_on_floor() or absf(ride.velocity.y)<2.5):_try_dismount(player)
		return true
	var slug:=_nearest(player)
	if slug.is_empty():return false
	ride=rides[slug].body
	ride.set_meta("twowheel_slug",slug)
	aboard=true
	speed=0.0
	steering=0.0
	roll=0.0
	spin=0.0
	pedal_phase=0.0
	ride.velocity=Vector3.ZERO
	player.collision_layer=0
	player.collision_mask=0
	player.velocity=Vector3.ZERO
	var avatar:Node3D=game.human_preview.get_ride_visual() if game.human_preview else null
	pose_driver.begin(player,avatar)
	if not pose_driver.available():player.hide()
	return true

func _try_dismount(player:CharacterBody3D)->bool:
	var capsule:=player.get_child(0) as CollisionShape3D
	if capsule==null:return false
	var world_space:=get_world_3d().direct_space_state
	var ignore:Array[RID]=[player.get_rid(),ride.get_rid()]
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=capsule.shape
	q.collision_mask=3
	q.exclude=ignore
	for offset:Vector3 in [Vector3(1.05,0,0),Vector3(-1.05,0,0),Vector3(1.20,0,-.35),Vector3(-1.20,0,-.35)]:
		var pos:=ride.to_global(offset)
		if game.water_at(Vector2(pos.x,pos.z)):continue
		var floor_q:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.2,pos-Vector3.UP*.8,3,ignore)
		var hit:=world_space.intersect_ray(floor_q)
		if hit.is_empty() or hit.normal.y<.70 or absf(float(hit.position.y)-ride.global_position.y)>.48:continue
		var standing:Vector3=hit.position+Vector3.UP*.05
		q.transform=Transform3D(Basis.IDENTITY,standing+capsule.position)
		if not world_space.intersect_shape(q,1).is_empty():continue
		if not world_space.intersect_ray(PhysicsRayQueryParameters3D.create(ride.global_position+Vector3.UP*.78,standing+Vector3.UP*.78,1,ignore)).is_empty():continue
		player.global_position=standing
		release(player)
		return true
	return false

func release(player:CharacterBody3D)->void:
	if not aboard:return
	if is_instance_valid(ride):
		var slug:String=ride.get_meta("twowheel_slug")
		if rides.has(slug):
			roll=0.0
			_contact(rides[slug],0.,1.)
		player.rotation=Vector3(0,ride.rotation.y,0)
		ride.velocity=Vector3.ZERO
	aboard=false
	speed=0.0
	ride=null
	pose_driver.end()
	player.velocity=Vector3.ZERO
	player.collision_layer=1
	player.collision_mask=1
	player.show()

func tick_ride(player:CharacterBody3D,dt:float,throttle:float,steer:float,brake:bool,_lift:float)->void:
	if not is_instance_valid(ride):return
	var slug:String=ride.get_meta("twowheel_slug")
	var data:Dictionary=rides[slug]
	var spec:Dictionary=SPECS[slug]
	var forward:=ride.global_basis.z.normalized()
	var home:=ride.global_position
	var length:float=maxf(.75,data.patch_f.z-data.patch_r.z)
	var terrain:=get_world_3d().direct_space_state
	var front_at:=home+forward*length*.5
	var rear_at:=home-forward*length*.5
	var ignore:Array[RID]=[ride.get_rid(),player.get_rid()]
	var hf:=GROUND.probe(terrain,front_at.x,front_at.z,home.y,ignore,.65,1.4,3)
	var hr:=GROUND.probe(terrain,rear_at.x,rear_at.z,home.y,ignore,.65,1.4,3)
	var grade:=clampf((hf-hr)/length,-.6,.6) if is_finite(hf) and is_finite(hr) else 0.0
	if brake or throttle<-.01 and speed>.35:
		speed=move_toward(speed,0.0,float(spec.brake)*dt)
	elif throttle>.01:
		speed=move_toward(speed,throttle*float(spec.top),maxf(.5,float(spec.accel)-grade*6.0)*dt)
	elif throttle<-.01:
		speed=move_toward(speed,-1.2,2.0*dt)
	else:
		var coast:float=.62+absf(speed)*.044
		speed=move_toward(speed,0.,coast*dt)
		if speed>.35 and ride.is_on_floor():speed=clampf(speed-grade*4.6*dt,0.,float(spec.top)*1.10)
	if brake:speed=move_toward(speed,0.0,float(spec.brake)*dt)
	var traction:float=spec.grip
	if game.weather:traction*=lerpf(1.,.76,clampf(game.weather.wet,0.,1.))
	var lock:=lerpf(.57,.19,smoothstep(1.5,14.,absf(speed)))
	steering=move_toward(steering,-steer*lock,3.4*dt)
	ride.rotate_y(speed*tan(steering)*traction/length*dt)
	forward=ride.global_basis.z.normalized()
	var next:=home+forward*speed*dt
	var wet_next:bool=game.water_at(Vector2(next.x,next.z))
	if wet_next:
		# Coast polygons do not describe dry bridge decks. The real collider
		# can override the polygon if it sits above the waterline.
		var deck:=GROUND.probe(terrain,next.x,next.z,home.y,ignore,.60,.55,2)
		wet_next=not is_finite(deck) or deck<float(game.map.sea)+.14
	var missing:bool=not game.stream.ready_at(next)
	if wet_next or missing:
		speed=0.0
		next=home
	ride.velocity.x=forward.x*speed
	ride.velocity.z=forward.z*speed
	ride.velocity.y=-.9 if ride.is_on_floor() else maxf(-23.,ride.velocity.y-18.*dt)
	ride.move_and_slide()
	var moved:=ride.global_position-home
	var progress:=Vector2(moved.x,moved.z).length()
	if ride.is_on_wall() and progress<absf(speed)*dt*.46:speed=move_toward(speed,0.0,23.0*dt)
	roll=lerpf(roll,clampf(steering*speed*speed*.085,-.32,.32)*signf(speed),1.-exp(-7.*dt))
	spin=wrapf(spin+progress*signf(speed),-100.,100.)
	if throttle>.01 and data.crank:pedal_phase=fposmod(pedal_phase+progress*1.72,TAU)
	_contact(data,steering,1.-exp(-17.*dt))
	var frame:Transform3D=data.rack.global_transform
	var pedals:Array[Dictionary]=data.pedals
	var foot_points:Dictionary={}
	for pedal in pedals:
		var pn:Node3D=pedal.node
		foot_points[pedal.side]=pn.global_position+frame.basis*Vector3(float(pedal.side)*.060,.055,0)
	pose_driver.pose(player,frame,spec,foot_points,steering)

func _contact(data:Dictionary,turn:float,weight:float)->void:
	var body:CharacterBody3D=data.body
	var rack:Node3D=data.rack
	var f:Vector3=data.patch_f
	var r:Vector3=data.patch_r
	var basis:=body.global_basis
	var point:=body.global_position
	var space:=body.get_world_3d().direct_space_state
	var wf:=point+basis*Vector3(0,0,f.z)
	var wr:=point+basis*Vector3(0,0,r.z)
	var excludes:Array[RID]=[body.get_rid()]
	var yf:=GROUND.probe(space,wf.x,wf.z,point.y,excludes,.7,1.5,3)
	var yr:=GROUND.probe(space,wr.x,wr.z,point.y,excludes,.7,1.5,3)
	var pitch:=0.0
	var y:=0.0
	if is_finite(yf) and is_finite(yr) and absf(yf-yr)<1.2 and maxf(yf,yr)-point.y<.44:
		pitch=atan2(yr-yf,maxf(.7,f.z-r.z))
		y=lerpf(yr,yf,clampf(-r.z/(f.z-r.z),0.,1.))-point.y
		y-=(f.y+r.y)*.5
	rack.position.y=lerpf(rack.position.y,clampf(y,-.31,.29),weight)
	rack.rotation.x=lerp_angle(rack.rotation.x,pitch,weight)
	rack.rotation.z=lerp_angle(rack.rotation.z,roll if body==ride else 0.0,weight)
	var fork:Node3D=data.bar
	var front:Node3D=data.front
	var rear:Node3D=data.rear
	fork.basis=Basis(Vector3.UP,turn)*data.bar_basis
	front.basis=data.front_basis*Basis(Vector3.RIGHT,spin/data.rad_f)
	rear.basis=data.rear_basis*Basis(Vector3.RIGHT,spin/data.rad_r)
	var crank:Node3D=data.crank
	if crank:
		crank.basis=data.crank_basis*Basis(Vector3.RIGHT,pedal_phase)
		for pedal in data.pedals:
			var n:Node3D=pedal.node
			n.basis=Basis(Vector3.RIGHT,-pedal_phase)*pedal.base
