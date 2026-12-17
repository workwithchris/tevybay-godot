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
	var hijacked := false
	var corner_speed := PackedFloat32Array()
	var spin := 0.0
	var tilt := Basis.IDENTITY
	var fit_at := Vector3.INF
	var fit_y := 0.0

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
## Survey corners are filleted into arcs of this radius (metres) unless the
## road audit (tools/audit_traffic_roads.gd) recorded a tighter safe radius.
const CORNER_RADIUS := 9.0
const ARC_STEP := .9
## Comfortable lateral acceleration for corner speed, m/s^2.
const CORNER_GRIP := 3.4
const CORNER_DECEL := 3.0
## Tyre contact rays are cast only for traffic this close to the camera.
var contact_distance := 75.0
const VehicleGround := preload("res://vehicle_ground.gd")
var focus_point := Vector2.ZERO
var route_tuning := {}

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
	if FileAccess.file_exists("res://data/traffic-route-tuning.json"):
		var tuning:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic-route-tuning.json"))
		if tuning is Dictionary:route_tuning=tuning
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
		var tune:Dictionary=route_tuning.get(d.id,{})
		d.points = shift_lanes(d.points,tune.get("shift",[]))
		d.points = smooth_route(d.points,tune.get("radii",[]))
		d.corner_speed = route_corner_speeds(d.points)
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

## Sideways lane corrections from the road audit: vertex i moves shift[i]
## metres along its corner normal so the lane stays on the asphalt.
static func shift_lanes(points: PackedVector2Array, shift: Array) -> PackedVector2Array:
	if shift.size() != points.size():
		return points
	var n := points.size()
	var out := points.duplicate()
	for i in n:
		if absf(float(shift[i])) > .001:
			out[i] = points[i]+vertex_normal(points[(i-1+n)%n],points[i],points[(i+1)%n])*float(shift[i])
	return out

static func vertex_normal(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var d := (b-a).normalized()+(c-b).normalized()
	if d.length_squared() < .0001:
		d = c-b
	d = d.normalized()
	return Vector2(-d.y,d.x)

## Replaces every corner of a closed route with a circular arc so vehicles
## follow a turning line instead of pivoting on the survey point. The arc's
## tangent length is capped at 45% of either adjoining leg, so consecutive
## corners never overlap. `radii[i]`, when given, overrides the radius used
## at corner i (from the road-surface audit; 0 keeps the sharp point).
static func smooth_route(points: PackedVector2Array, radii: Array = [], radius := CORNER_RADIUS) -> PackedVector2Array:
	var n := points.size()
	if n < 3:
		return points
	var out := PackedVector2Array()
	for i in n:
		var a := points[(i-1+n)%n]
		var b := points[i]
		var c := points[(i+1)%n]
		var din := (b-a).normalized()
		var dout := (c-b).normalized()
		var turn := absf(din.angle_to(dout))
		var r := float(radii[i]) if i < radii.size() else radius
		if turn < deg_to_rad(2.0) or r <= .01 or turn > deg_to_rad(175.0):
			out.append(b)
			continue
		var half := tan(turn*.5)
		var t := minf(r*half,minf(a.distance_to(b),b.distance_to(c))*.45)
		r = t/half
		var side := signf(din.cross(dout))
		var start := b-din*t
		var center := start+Vector2(-din.y,din.x)*side*r
		var from := (start-center).angle()
		var steps := maxi(2,ceili(r*turn/ARC_STEP))
		for k in steps+1:
			var ang := from+side*turn*float(k)/float(steps)
			out.append(center+Vector2(cos(ang),sin(ang))*r)
	# Corners squeezed between short legs get only a tiny arc; cut what is
	# still sharp until no vertex turns more than 8 degrees.
	for round in 8:
		out = dedupe_loop(out)
		var cut := PackedVector2Array()
		var m := out.size()
		var changed := false
		for i in m:
			var a := out[(i-1+m)%m]
			var b := out[i]
			var c := out[(i+1)%m]
			var turn := absf((b-a).angle_to(c-b))
			if turn <= deg_to_rad(8.0) or turn > deg_to_rad(175.0):
				cut.append(b)
				continue
			var t := minf(a.distance_to(b),b.distance_to(c))*.3
			cut.append(b+(a-b).normalized()*t)
			cut.append(b+(c-b).normalized()*t)
			changed = true
		out = cut
		if not changed:
			break
	return dedupe_loop(out)

static func dedupe_loop(points: PackedVector2Array) -> PackedVector2Array:
	var clean := PackedVector2Array()
	for q in points:
		if clean.is_empty() or clean[-1].distance_squared_to(q) > .01:
			clean.append(q)
	if clean.size() > 2 and clean[0].distance_squared_to(clean[-1]) < .01:
		clean.resize(clean.size()-1)
	return clean

## Safe speed at each route point from the local turning radius.
static func route_corner_speeds(points: PackedVector2Array) -> PackedFloat32Array:
	var n := points.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var a := points[(i-1+n)%n]
		var b := points[i]
		var c := points[(i+1)%n]
		var turn := absf((b-a).angle_to(c-b))
		var arc := (a.distance_to(b)+b.distance_to(c))*.5
		out[i] = INF if turn < .005 else sqrt(CORNER_GRIP*maxf(1.5,arc/turn))
	return out

## Lowest speed allowed by the corners within braking distance ahead.
func corner_limit(d: Driver) -> float:
	if d.corner_speed.is_empty():
		return d.cruise
	var n := d.points.size()
	var offset := fposmod(d.progress,d.total)
	var i := d.lengths.bsearch(offset,true)-1
	i = clampi(i,0,n-1)
	var limit := d.cruise
	var ahead := 0.0
	var reach := d.cruise*d.cruise/(2.0*CORNER_DECEL)+6.0
	var k := 0
	while ahead < reach and k < n:
		var j := (i+1+k)%n
		ahead = fposmod(d.lengths[j]-offset,d.total)
		var v := d.corner_speed[j]
		if is_finite(v):
			limit = minf(limit,sqrt(v*v+2.0*CORNER_DECEL*maxf(0.0,ahead-d.dims.z*.25)))
		k += 1
	return maxf(limit,2.5)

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
	# Seat the model on its tyres, not on whichever mesh hangs lowest.
	var r := VehicleGround.rig(model)
	if not r.is_empty():
		model.position.y = -float(r.bottom)
		var patches := PackedVector3Array()
		for p in r.patches:
			patches.append(Vector3(p.x,0,p.z))
		body.set_meta("wheel_rig",r)
		body.set_meta("tyre_patches",patches)
	else:
		var floor_y := INF
		for child in model.find_children("*","MeshInstance3D",true,false):
			var mesh:MeshInstance3D = child
			var bb := mesh.global_transform*mesh.get_aabb()
			floor_y = minf(floor_y,bb.position.y)
		if is_finite(floor_y):
			model.position.y = -floor_y
	return body

## Hands an active traffic vehicle to the player as a drivable body. The route
## actor is retired so the identical car is not duplicated or driven by AI.
func hijack(d: Driver) -> Dictionary:
	if d == null or d.hijacked or not is_instance_valid(d.body):
		return {}
	var pose := d.body.global_transform
	var out := {"id":d.id,"asset":d.asset,"dims":d.dims,"transform":pose,"driver":d}
	d.hijacked = true
	d.body.hide()
	d.body.collision_layer = 0
	d.body.collision_mask = 0
	d.body.queue_free()
	d.body = null
	d.settled = false
	d.speed = 0.0
	active.erase(d)
	return out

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
		if d.hijacked:
			continue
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

func crossing_limit(d:Driver,walker:Vector2,motion:=Vector2.INF)->float:
	if not pedestrian_crossing.is_finite() or absf(d.fwd.x)<.87:return INF
	var offset:=walker-pedestrian_crossing
	if absf(offset.x)>2.9 or absf(offset.y)>9.9:return INF
	# Hold both travel lanes while a walker occupies the crossing. In the
	# sidewalk buffer, yield only to a walker approaching the carriageway.
	# A person standing off the road or walking parallel must not hold a queue.
	if absf(offset.y)>7.6 and motion.is_finite():
		var toward:=Vector2(0.0,-signf(offset.y))
		if motion.dot(toward)<.23 or absf(motion.x)>absf(motion.y)*1.4:return INF
	return leader_limit(d,Vector2(pedestrian_crossing.x,d.current.y),2.45,1.10) if absf(d.current.y-pedestrian_crossing.y)<8.0 else INF

func leader_limit(d: Driver, point: Vector2, half_length: float, obstacle_width: float) -> float:
	var offset := point-d.current
	var front := offset.dot(d.fwd)
	if front <= 0.0 or front > 29.0 or absf(offset.cross(d.fwd)) > obstacle_width+d.dims.x*.45:
		return INF
	var gap := maxf(0.0,front-d.dims.z*.5-half_length-2.1)
	return sqrt(8.0*gap)

func pose(d: Driver,y:float,dt:float) -> void:
	# Heading follows the chord between the axles on the route, as a real
	# car's rear axle trails its front axle through a turn.
	var r: Dictionary = d.body.get_meta("wheel_rig",{})
	var wheelbase := float(r.get("wheelbase",d.dims.z*.6))
	var front := point_and_direction(d,d.progress+wheelbase*.5)
	var rear := point_and_direction(d,d.progress-wheelbase*.5)
	var chord := Vector2(front.x-rear.x,front.y-rear.y)
	var yaw := atan2(chord.x,chord.y) if chord.length_squared() > .01 else atan2(d.fwd.x,d.fwd.y)
	d.body_yaw = lerp_angle(d.body_yaw,yaw,minf(1.0,dt*20.0)) if d.settled else yaw
	var place := Vector3(d.current.x,y,d.current.y)
	var tilt := Basis.IDENTITY
	var residual := PackedFloat32Array()
	var in_range := not r.is_empty() and d.current.distance_squared_to(focus_point) < contact_distance*contact_distance and is_inside_tree()
	if in_range and d.settled and d.fit_at.distance_squared_to(Vector3(d.current.x,d.body_yaw,d.current.y)) < 1e-6:
		# Stopped (signal, queue, dwell): the last fit still holds, skip rays.
		place.y = d.fit_y
		tilt = d.tilt
	elif in_range:
		var hit := VehicleGround.fit(get_world_3d().direct_space_state,place,d.body_yaw,d.body.get_meta("tyre_patches"),[d.body.get_rid()],VehicleGround.GROUND_MASK,d.tilt if d.settled else Basis.IDENTITY)
		if not hit.is_empty() and absf(float(hit.y)-y) < .8:
			place.y = hit.y
			tilt = hit.basis
			residual = hit.residual
		d.fit_at = Vector3(d.current.x,d.body_yaw,d.current.y)
		d.fit_y = place.y
		var ahead := point_and_direction(d,d.progress+wheelbase*.5+1.0)
		# Ackermann-style steer angle from route curvature at the front axle;
		# negative turns left, matching the player car's convention.
		var curvature := angle_difference(atan2(front.z,front.w),atan2(ahead.z,ahead.w))
		var steer := clampf(-atan(wheelbase*curvature),-.5,.5)
		d.spin = fposmod(d.spin+d.speed*dt/maxf(.15,float(r.radius)),TAU)
		VehicleGround.pose_wheels(r,residual,d.spin,steer)
	d.tilt = tilt
	d.body.transform = Transform3D(Basis(Vector3.UP,d.body_yaw)*d.tilt,place)
	d.last_y = y
	d.settled = true

func drive_agent(d: Driver, dt: float, blocker: Node3D, on_foot:=false) -> void:
	var y := dry_height(d.current)
	if not is_finite(y):
		release(d)
		return
	var limit := corner_limit(d)
	limit = minf(limit,signal_limit(d))
	for other in active:
		if other!=d and absf(y-other.last_y)<2.2:
			limit = minf(limit,leader_limit(d,other.current,other.dims.z*.5,other.dims.x*.52))
	if is_instance_valid(blocker) and absf(blocker.global_position.y-y)<2.2:
		# Directional braking for a vehicle or pedestrian in the travel lane.
		var at:=Vector2(blocker.global_position.x,blocker.global_position.z)
		limit = minf(limit,leader_limit(d,at,2.45,1.10))
		if on_foot:
			var velocity:Vector3=blocker.velocity if blocker is CharacterBody3D else Vector3.ZERO
			limit=minf(limit,crossing_limit(d,at,Vector2(velocity.x,velocity.z)))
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
	focus_point = Vector2(focus.x,focus.z)
	since_refresh += dt
	if since_refresh >= .24:
		since_refresh = 0.0
		refresh(Vector2(focus.x,focus.z),blocker)
	for d in active.duplicate():
		drive_agent(d,dt,blocker,on_foot)
