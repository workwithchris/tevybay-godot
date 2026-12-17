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
var body_bounds:=AABB(Vector3(-1.25,0,-2.7),Vector3(2.5,1.7,5.4))

func _local_mesh_bounds(root:Node3D,skip_rotor_blades:bool)->AABB:
	var result:=AABB()
	var found:=false
	for item in root.find_children("*","MeshInstance3D",true,false):
		var mesh:=item as MeshInstance3D
		if skip_rotor_blades:
			var label:=str(mesh.name).to_lower()
			if "rotor" in label and "blade" in label:continue
		var xf:=mesh.transform
		var parent:=mesh.get_parent()
		while parent!=null and parent!=root:
			if parent is Node3D:xf=(parent as Node3D).transform*xf
			parent=parent.get_parent()
		var box:AABB=xf*mesh.get_aabb()
		if not found:
			result=box
			found=true
		else:
			result=result.merge(box)
	return result if found else AABB()

func configure(asset:String,home:Vector3,yaw:float,height:Callable)->bool:
	terrain=height
	var scene:=load(asset) as PackedScene
	if not scene or not height.is_valid():return false
	var inst:=scene.instantiate() as Node3D
	if inst==null:return false
	var all_bounds:=_local_mesh_bounds(inst,false)
	var hull_bounds:=_local_mesh_bounds(inst,true)
	if not all_bounds.has_volume():
		all_bounds=AABB(Vector3(-1.25,0,-2.7),Vector3(2.5,1.7,5.4))
		hull_bounds=all_bounds
	if not hull_bounds.has_volume():hull_bounds=all_bounds
	var bottom:=all_bounds.position.y
	visual=inst
	visual.position.y=-bottom
	craft=CharacterBody3D.new()
	craft.name="LightHelicopter"
	craft.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	var size:=Vector3(maxf(hull_bounds.size.x,1.6),maxf(hull_bounds.size.y,1.4),maxf(hull_bounds.size.z,3.5))
	var center:=hull_bounds.get_center()+Vector3(0,-bottom,0)
	body_bounds=AABB(center-size*.5,size)
	var collider:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	collider.shape=box
	collider.position=center
	craft.add_child(collider)
	craft.add_child(visual)
	add_child(craft)
	craft.position=home
	home_height=home.y
	craft.rotation.y=yaw
	for n in visual.find_children("*","Node3D",true,false):
		var key:=str(n.name).to_lower()
		if key=="main_rotor" or key=="rotor_main":main_rotor=n
		if key=="tail_rotor" or key=="rotor_tail":tail_rotor=n
	return true

func can_board(actor:CharacterBody3D)->bool:
	if not craft or aboard or not is_instance_valid(actor):return false
	var p:=craft.to_local(actor.global_position)
	var half_x:=maxf(3.4,body_bounds.size.x*.5+2.25)
	var half_z:=maxf(3.9,body_bounds.size.z*.5+1.65)
	var max_y:=maxf(1.8,body_bounds.end.y+1.05)
	if absf(p.x)>half_x or absf(p.y)>max_y or absf(p.z)>half_z:return false
	var from:=actor.global_position+Vector3.UP*.95
	var to:=craft.to_global(Vector3(0,minf(1.15,body_bounds.get_center().y),0))
	var mask:=actor.collision_mask if actor.collision_mask!=0 else 1
	var blocked:=craft.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from,to,mask,[craft.get_rid(),actor.get_rid()]))
	return blocked.is_empty()

func interact(actor:CharacterBody3D)->bool:
	if not aboard:
		if not can_board(actor):return false
		aboard=true
		actor.hide()
		actor.collision_layer=0
		actor.collision_mask=0
		actor.global_position=craft.global_position
		actor.velocity=Vector3.ZERO
		return true
	if not grounded or absf(speed)>1.2 or absf(climb_speed)>.6:return true
	_try_exit(actor)
	return true

func _try_exit(actor:CharacterBody3D)->bool:
	var min_x:=body_bounds.position.x
	var max_x:=body_bounds.end.x
	var min_z:=body_bounds.position.z
	var max_z:=body_bounds.end.z
	var side_x:=maxf(2.9,maxf(absf(min_x),absf(max_x))+1.15)
	var z_front:=clampf(0.0,min_z+.8,max_z-.8)
	var z_mid:=body_bounds.get_center().z
	var candidates:Array[Vector3]=[
		Vector3(side_x,0,z_front),Vector3(-side_x,0,z_front),
		Vector3(side_x,0,z_mid),Vector3(-side_x,0,z_mid),
		Vector3(0,0,max_z+1.35),Vector3(0,0,min_z-1.35),
		Vector3(side_x,0,max_z-.8),Vector3(-side_x,0,max_z-.8),
		Vector3(side_x,0,min_z+.8),Vector3(-side_x,0,min_z+.8),
	]
	var space:=craft.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=(actor.get_child(0) as CollisionShape3D).shape
	query.exclude=[craft.get_rid(),actor.get_rid()]
	query.collision_mask=3
	for local_point in candidates:
		var p:=craft.to_global(local_point)
		var terrain_y:float=float(terrain.call(p.x,p.z))
		if not is_finite(terrain_y):continue
		if absf(terrain_y-craft.global_position.y)>1.05:continue
		var stand_y:=terrain_y
		var ground_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.x,terrain_y+2.2,p.z),Vector3(p.x,terrain_y-1.2,p.z),3,[craft.get_rid(),actor.get_rid()]))
		if not ground_hit.is_empty():
			if ground_hit.normal.y<.65:continue
			if absf(ground_hit.position.y-terrain_y)>.55:continue
			stand_y=float(ground_hit.position.y)
		query.transform=Transform3D(Basis.IDENTITY,Vector3(p.x,stand_y+.92,p.z))
		if not space.intersect_shape(query,1).is_empty():continue
		actor.global_position=Vector3(p.x,stand_y+.05,p.z)
		actor.rotation.y=craft.global_rotation.y
		release(actor)
		return true
	return false

func release(actor:CharacterBody3D)->void:
	aboard=false
	climb_speed=0.0
	speed=0.0
	actor.velocity=Vector3.ZERO
	actor.collision_layer=1
	actor.collision_mask=1
	actor.show()

func tick(actor:CharacterBody3D,dt:float,tilt:float,yaw:float,lift:float)->void:
	if not aboard:return
	var p:=craft.global_position
	var fl:float=float(terrain.call(p.x,p.z))
	grounded=lift<=0 and ((is_finite(fl) and p.y<=fl+.16) or supported())
	climb_speed=move_toward(climb_speed,lift*(8.0 if lift>0 else 5.0),dt*12.0)
	if grounded:climb_speed=0.0
	speed=move_toward(speed,0.0 if grounded else tilt*(29.0 if tilt>0 else 8.0),dt*10.0)
	craft.rotate_y(-yaw*dt*1.05)
	var f:=craft.global_basis.z
	var travel:=Vector3(f.x*speed,climb_speed,f.z*speed)*dt
	if p.y>230.0 and travel.y>0.0:travel.y=0.0
	var q:=p+travel
	var destination_floor:float=float(terrain.call(q.x,q.z))
	if is_finite(destination_floor) and q.y<destination_floor+.075:
		travel.y=destination_floor+.075-p.y
		if climb_speed<0.0:climb_speed=0.0
	var collision:=craft.move_and_collide(travel)
	if collision!=null:
		var normal:=collision.get_normal()
		if normal.length_squared()>.001:
			normal=normal.normalized()
			var horiz:=Vector3(f.x*speed,0,f.z*speed)
			var flat_n:=Vector3(normal.x,0,normal.z)
			if horiz.length_squared()>.01 and flat_n.length_squared()>.01:
				var into:=maxf(0.0,-horiz.normalized().dot(flat_n.normalized()))
				if into>.05:speed*=clampf(1.0-into*.56,.22,.92)
			if climb_speed>0.0 and normal.y<-.25:climb_speed=0.0
			if climb_speed<0.0 and normal.y>.25:climb_speed=0.0
			var slide:=collision.get_remainder().slide(normal)
			if slide.length_squared()>.000001:
				var slide_floor:float=float(terrain.call(craft.global_position.x+slide.x,craft.global_position.z+slide.z))
				if is_finite(slide_floor) and craft.global_position.y+slide.y<slide_floor+.075:
					slide.y=slide_floor+.075-craft.global_position.y
				craft.move_and_collide(slide)
	var landed_at:float=float(terrain.call(craft.global_position.x,craft.global_position.z))
	grounded=lift<=0 and ((is_finite(landed_at) and craft.global_position.y<=landed_at+.16) or supported())
	if grounded and lift<=0:climb_speed=0.0
	visual.rotation.x=lerpf(visual.rotation.x,-tilt*.09,dt*5)
	visual.rotation.z=lerpf(visual.rotation.z,yaw*.12,dt*5)
	rotor_step=fposmod(rotor_step+dt*42,TAU)
	if main_rotor:main_rotor.rotate_y(dt*42)
	if tail_rotor:tail_rotor.rotate_x(dt*57)
	actor.global_position=craft.global_position

func supported()->bool:
	var hit:=KinematicCollision3D.new()
	return craft.test_move(craft.global_transform,Vector3.DOWN*.11,hit) and hit.get_normal().y>.65
