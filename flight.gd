extends Node3D

var craft:CharacterBody3D
var aboard:=false
var grounded:=true
var speed:=0.0
var climb_speed:=0.0
var terrain:Callable
var visual:Node3D
var main_rotor:Node3D
var tail_rotor:Node3D
var rotor_step:=0.0
var home_height:=0.0

func configure(asset:String,home:Vector3,yaw:float,height:Callable)->bool:
	terrain=height
	var scene:=load(asset) as PackedScene
	if not scene:return false
	craft=CharacterBody3D.new()
	craft.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	var c:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(2.5,1.70,5.40)
	c.position.y=1.02
	c.shape=box
	craft.add_child(c)
	add_child(craft)
	craft.position=home
	home_height=home.y
	craft.rotation.y=yaw
	visual=scene.instantiate() as Node3D
	craft.add_child(visual)
	var bottom:=INF
	for n in visual.find_children("*","MeshInstance3D",true,false):
		var mesh:=n as MeshInstance3D
		var a: AABB=(visual.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
		bottom=minf(bottom,a.position.y)
	if is_finite(bottom):visual.position.y=-bottom
	for n in visual.find_children("*","Node3D",true,false):
		var k:=str(n.name).to_lower()
		if k=="main_rotor" or k=="rotor_main":main_rotor=n
		if k=="tail_rotor" or k=="rotor_tail":tail_rotor=n
	return true

func can_board(actor:CharacterBody3D)->bool:
	if not craft or aboard:return false
	var p:=craft.to_local(actor.position)
	return absf(p.x)<3.4 and absf(p.y)<1.8 and absf(p.z)<3.9

func interact(actor:CharacterBody3D)->bool:
	if not aboard:
		if not can_board(actor):return false
		aboard=true
		actor.hide()
		actor.collision_layer=0
		actor.collision_mask=0
		actor.position=craft.position
		actor.velocity=Vector3.ZERO
		return true
	if not grounded or absf(speed)>1.2 or absf(climb_speed)>.6:return true
	for to_side in [1.0,-1.0]:
		var p:Vector3=craft.position+craft.basis.x*(2.9*to_side)
		var y:float=terrain.call(p.x,p.z)
		if not is_finite(y) or absf(y-craft.position.y)>.82:continue
		var q:=PhysicsShapeQueryParameters3D.new()
		q.shape=(actor.get_child(0) as CollisionShape3D).shape
		q.exclude=[craft.get_rid(),actor.get_rid()]
		q.transform=Transform3D(Basis.IDENTITY,Vector3(p.x,y+.93,p.z))
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
		actor.position=Vector3(p.x,y+.05,p.z)
		release(actor)
		break
	return true

func release(actor:CharacterBody3D)->void:
	aboard=false
	climb_speed=0
	speed=0
	actor.velocity=Vector3.ZERO
	actor.collision_layer=1
	actor.collision_mask=1
	actor.show()

func tick(actor:CharacterBody3D,dt:float,tilt:float,yaw:float,lift:float)->void:
	if not aboard:return
	var p:=craft.position
	var fl:float=terrain.call(p.x,p.z)
	grounded=lift<=0 and ((is_finite(fl) and p.y<=fl+.14) or supported())
	climb_speed=move_toward(climb_speed,lift*(8.0 if lift>0 else 5.0),dt*12.0)
	if grounded:climb_speed=0.0
	speed=move_toward(speed,0.0 if grounded else tilt*(29.0 if tilt>0 else 8.0),dt*10.0)
	craft.rotate_y(-yaw*dt*1.05)
	var f:=craft.basis.z
	var travel:=Vector3(f.x*speed,climb_speed,f.z*speed)*dt
	if craft.position.y>230 and travel.y>0:travel.y=0
	var q:=p+travel
	var destination_floor:float=terrain.call(q.x,q.z)
	var obstacle_floor:=destination_floor if is_finite(destination_floor) else -1.4
	travel.y=maxf(travel.y,obstacle_floor+.075-p.y)
	if craft.move_and_collide(travel)!=null:
		speed*=.6
		climb_speed*=.45
	var landed_at:float=terrain.call(craft.position.x,craft.position.z)
	grounded=lift<=0 and ((is_finite(landed_at) and craft.position.y<landed_at+.16) or supported())
	visual.rotation.x=lerpf(visual.rotation.x,-tilt*.09,dt*5)
	visual.rotation.z=lerpf(visual.rotation.z,yaw*.12,dt*5)
	rotor_step=fposmod(rotor_step+dt*42,TAU)
	if main_rotor:main_rotor.rotate_y(dt*42)
	if tail_rotor:tail_rotor.rotate_x(dt*57)
	actor.position=craft.position


func supported()->bool:
	var hit:=KinematicCollision3D.new()
	return craft.test_move(craft.global_transform, Vector3.DOWN*.11, hit) and hit.get_normal().y>.65
