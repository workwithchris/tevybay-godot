extends Node3D
## Local, capped road traffic following Downhill's exported survey waypoints.
## Call from the world's physics tick; height_at(x, z) must return NAN for water
## or a sector whose drivable surface has not been attached yet.

class Driver extends RefCounted:
	var points := PackedVector2Array()
	var lengths := PackedFloat32Array()
	var total := 0.0
	var progress := 0.0
	var current := Vector2.ZERO
	var fwd := Vector2(0, 1)
	var last_y := 0.0
	var cruise := 0.0
	var speed := 0.0
	var dims := Vector3.ZERO
	var asset := ""
	var id := ""
	var dwell_seconds := 0.0
	var stop_reach := 3.4
	var dwell_left := 0.0
	var stop_at := Vector2.INF
	var stop_used := false
	var body: AnimatableBody3D
	var body_yaw := 0.0
	var settled := false

@export_range(0, 12) var max_active := 8
var enabled := true
var drivers: Array[Driver] = []
var signals := PackedVector2Array()
var pedestrian_crossing:=Vector2.INF
var active: Array[Driver] = []
var reusable := {}
var assets := {}
var origin := Vector2.ZERO
var height_at: Callable
var envelope := Rect2()
var since_refresh := 1.0
var clock := 0.0
const WAKE_DISTANCE := 123.0
const SLEEP_DISTANCE := 168.0

func configure(survey_origin: Vector2, surface_height: Callable, bounds := Rect2()) -> void:
	if not drivers.is_empty():
		return
	origin = survey_origin
	height_at = surface_height
	envelope = bounds
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ambient-traffic.json"))
	if not source is Dictionary:
		push_warning("Ambient routes are unavailable")
		return
	for entry in source.vehicles:
		var d := Driver.new()
		d.asset = entry.asset
		d.id = entry.id
		d.cruise = entry.cruise
		d.dims = Vector3(entry.dimensions[0], entry.dimensions[1], entry.dimensions[2])
		for a in entry.path:
			var q := local_point(a)
			if d.points.is_empty() or d.points[-1].distance_squared_to(q) > .04:
				d.points.append(q)
		if d.points.size() < 3:
			continue
		if d.points[0].distance_squared_to(d.points[-1]) < .04:
			d.points.resize(d.points.size()-1)
		for i in d.points.size():
			d.lengths.append(d.total)
			d.total += d.points[i].distance_to(d.points[(i+1)%d.points.size()])
		if d.total < 20:
			continue
		d.progress = project_to_route(d, local_point(entry.spawn))
		if entry.stop is Dictionary:
			d.stop_at = local_point(entry.stop.position)
			d.dwell_seconds = float(entry.stop.dwell)
			d.stop_reach = clampf(float(entry.stop.get("reach",3.4)),.5,4.0)
		update_point(d)
		drivers.append(d)
	for point in source.signals:
		signals.append(local_point(point))

func local_point(p: Array) -> Vector2:
	return Vector2(p[0],p[1])-origin

func project_to_route(d: Driver, q: Vector2) -> float:
	var best := INF
	var progress := 0.0
	for i in d.points.size():
		var p := d.points[i]
		var offset := d.points[(i+1)%d.points.size()]-p
		var t := clampf((q-p).dot(offset)/maxf(.01,offset.length_squared()),0,1)
		var dist := q.distance_squared_to(p+offset*t)
		if dist < best:
			best = dist
			progress = d.lengths[i]+offset.length()*t
	return progress

func point_and_direction(d: Driver, distance: float) -> Vector4:
	var offset := fposmod(distance,d.total)
	var low := 0
	var high := d.points.size()
	while high-low > 1:
		var mid := (high+low)/2
		if d.lengths[mid] <= offset:
			low = mid
		else:
			high = mid
	var start := d.points[low]
	var q := d.points[(low+1)%d.points.size()]-start
	var direction := q.normalized()
	var p := start+direction*maxf(0,offset-d.lengths[low])
	return Vector4(p.x,p.y,direction.x,direction.y)

func update_point(d: Driver) -> void:
	var v := point_and_direction(d,d.progress)
	d.current = Vector2(v.x,v.y)
	d.fwd = Vector2(v.z,v.w)

func dry_height(p:Vector2) -> float:
	if not height_at.is_valid() or (envelope.has_area() and not envelope.has_point(p)):
		return NAN
	var result:Variant = height_at.call(p.x,p.y)
	return float(result) if result is float or result is int else NAN

func release(d: Driver) -> void:
	if not is_instance_valid(d.body):
		return
	var idle: Array = reusable.get(d.asset, [])
	if idle.size() < 1:
		d.body.hide()
		d.body.collision_layer = 0
		d.body.position.y = -200.0
		idle.append(d.body)
		reusable[d.asset] = idle
	else:
		d.body.collision_layer = 0
		d.body.queue_free()
	d.body = null
	d.settled = false
	d.speed = 0.0
	active.erase(d)

func instance_body(d: Driver) -> AnimatableBody3D:
	var idle:Array = reusable.get(d.asset, [])
	if not idle.is_empty():
		return idle.pop_back()
	if not assets.has(d.asset):
		assets[d.asset] = load(d.asset)
	var scene: PackedScene = assets[d.asset]
	if scene == null:
		return null
	var body := AnimatableBody3D.new()
	body.name = "Traffic_"+d.id
	body.sync_to_physics = false
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(d.dims.x*.89,maxf(.3,d.dims.y*.9),d.dims.z*.94)
	shape.shape = box
	shape.position.y = box.size.y*.5+.04
	body.add_child(shape)
	var model := scene.instantiate() as Node3D
	body.add_child(model)
	add_child(body)
	var floor_y := INF
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D = child
		var bb := mesh.global_transform*mesh.get_aabb()
		floor_y = minf(floor_y,bb.position.y)
	if is_finite(floor_y):
		model.position.y = -floor_y
	return body

func refresh(focus: Vector2, blocker: Node3D) -> void:
	for d in active.duplicate():
		if d.current.distance_squared_to(focus)>SLEEP_DISTANCE*SLEEP_DISTANCE or not is_finite(dry_height(d.current)):
			release(d)
	if active.size() >= max_active:
		return
	var closest: Driver
	var nearest := WAKE_DISTANCE*WAKE_DISTANCE
	var blocker_point := focus
	if is_instance_valid(blocker):
		blocker_point = Vector2(blocker.global_position.x,blocker.global_position.z)
	for d in drivers:
		var dist := d.current.distance_squared_to(focus)
		if d.body!=null or dist>=nearest or d.current.distance_squared_to(blocker_point)<11.0*11.0:
			continue
		if not is_finite(dry_height(d.current)):
			continue
		var overlaps := false
		for other in active:
			if d.current.distance_squared_to(other.current) < pow((d.dims.z+other.dims.z)*.5+2,2):
				overlaps = true
				break
		if overlaps:
			continue
		nearest = dist
		closest = d
	# Only attach one view per refresh, even on a new arrival.
	if closest != null:
		closest.body = instance_body(closest)
		if closest.body != null:
			closest.body.collision_layer = 1
			closest.body.show()
			active.append(closest)

func signal_limit(d: Driver) -> float:
	var phase := fposmod(clock+(13.0 if absf(d.fwd.x)>absf(d.fwd.y) else 0.0),26.0)
	if phase < 10.5:
		return INF
	var limit := INF
	for cross in signals:
		var offset := cross-d.current
		var front := offset.dot(d.fwd)
		var side := absf(offset.cross(d.fwd))
		# Ignore signals already cleared or on a nearby parallel street.
		if front < 7.0 or front > 28.0 or side > 7.5:
			continue
		var gap := maxf(0.0,front-9.0-d.dims.z*.5)
		limit = minf(limit,sqrt(9.0*gap))
	return limit

func crossing_limit(d:Driver,walker:Vector2)->float:
	if not pedestrian_crossing.is_finite() or absf(d.fwd.x)<.87:return INF
	var offset:=walker-pedestrian_crossing
	if absf(offset.x)>2.9 or absf(offset.y)>9.9:return INF
	return leader_limit(d,Vector2(pedestrian_crossing.x,d.current.y),2.45,1.10) if absf(d.current.y-pedestrian_crossing.y)<8.0 else INF

func leader_limit(d: Driver, point: Vector2, half_length: float, obstacle_width: float) -> float:
	var offset := point-d.current
	var front := offset.dot(d.fwd)
	if front <= 0.0 or front > 29.0 or absf(offset.cross(d.fwd)) > obstacle_width+d.dims.x*.45:
		return INF
	var gap := maxf(0.0,front-d.dims.z*.5-half_length-2.1)
	return sqrt(8.0*gap)

func pose(d: Driver,y:float,dt:float) -> void:
	var yaw := atan2(d.fwd.x,d.fwd.y)
	d.body_yaw = lerp_angle(d.body_yaw,yaw,minf(1.0,dt*12.0)) if d.settled else yaw
	d.body.rotation.y = d.body_yaw
	d.body.position = Vector3(d.current.x,y+.04,d.current.y)
	d.last_y = y
	d.settled = true

func drive_agent(d: Driver, dt: float, blocker: Node3D, on_foot:=false) -> void:
	var y := dry_height(d.current)
	if not is_finite(y):
		release(d)
		return
	var look := point_and_direction(d,d.progress+maxf(4.0,d.speed*.48))
	var corner := clampf(d.fwd.dot(Vector2(look.z,look.w)),0.0,1.0)
	var limit := lerpf(4.5,d.cruise,corner)
	limit = minf(limit,signal_limit(d))
	for other in active:
		if other!=d and absf(y-other.last_y)<2.2:
			limit = minf(limit,leader_limit(d,other.current,other.dims.z*.5,other.dims.x*.52))
	if is_instance_valid(blocker) and absf(blocker.global_position.y-y)<2.2:
		# Directional braking for a vehicle or pedestrian in the travel lane.
		var at:=Vector2(blocker.global_position.x,blocker.global_position.z)
		limit = minf(limit,leader_limit(d,at,2.45,1.10))
		if on_foot:limit=minf(limit,crossing_limit(d,at))
	if d.dwell_left > 0.0:
		d.dwell_left = maxf(0.0,d.dwell_left-dt)
		limit = 0.0
	elif d.dwell_seconds > 0.0:
		var dist := d.current.distance_to(d.stop_at)
		if dist < d.stop_reach and not d.stop_used:
			d.dwell_left = d.dwell_seconds
			d.stop_used = true
			limit = 0.0
		elif dist > 15.0:
			d.stop_used = false
	d.speed = move_toward(d.speed,limit,(8.0 if limit<d.speed else 3.2)*dt)
	var next_progress := fposmod(d.progress+d.speed*dt,d.total)
	var next := point_and_direction(d,next_progress)
	var next_point := Vector2(next.x,next.y)
	var next_height := dry_height(next_point)
	if is_finite(next_height):
		d.progress = next_progress
		d.current = next_point
		d.fwd = Vector2(next.z,next.w)
		y = next_height
	else:
		d.speed = 0.0
	pose(d,y,dt)

func tick(dt:float,focus:Vector3,blocker:Node3D=null,on_foot:=false) -> void:
	if not enabled or max_active <= 0:
		for d in active.duplicate():
			release(d)
		return
	clock += dt
	since_refresh += dt
	if since_refresh >= .24:
		since_refresh = 0.0
		refresh(Vector2(focus.x,focus.z),blocker)
	for d in active.duplicate():
		drive_agent(d,dt,blocker,on_foot)
