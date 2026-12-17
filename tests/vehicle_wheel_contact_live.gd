extends SceneTree

## Tyre-on-road and turning audit for every land vehicle class.
##  A. Route geometry: no traffic route may snap its heading at a corner.
##  B. Ambient traffic: every tyre of every class touches the road at sampled
##     points along the real routes (flat, grades, crossfall and junctions).
##  C. Drivable vehicles: the same check for each class while the player drives.
## Run: godot --headless --path . --script res://tests/vehicle_wheel_contact_live.gd
## Add `-- --report` to print every measurement instead of failing on the first.

const FLOAT_LIMIT:=.03
const SINK_LIMIT:=-.05
const SNAP_DEG:=20.0
const G:=preload("res://vehicle_ground.gd")
## Steepest route stretches from
## `godot --headless --path . --script res://tools/audit_traffic_roads.gd -- --steep`
## (grade/crossfall from baked terrain, before bridges and decks).
const HILLS:=[
	["neighborhood-life-eastside-resident-car", 276.0],
	["neighborhood-life-eastside-van", 178.0],
	["north-traffic-2", 1030.0],
	["north-traffic-0", 1820.0],
	["neighborhood-life-pinecrest-service-pickup", 86.0],
	["north-traffic-1", 1756.0],
	["regional-scenic-traffic", 270.0],
	["trf_1667", 2400.0],
]
## Sunport civic curb pilot: 10.5 cm lips at these road edges (x), z runs.
const CURB_X:=52.02
const CURB_Z:=Vector2(-84.0,-29.0)

var game:Node3D
var report:=false
var failures:=0

func _initialize()->void:
	report="--report" in OS.get_cmdline_user_args()
	run.call_deferred()

func fail(why:String)->void:
	failures+=1
	push_error("WHEEL CONTACT: "+why)

func ticks(n:int)->void:
	for i in n:await physics_frame

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	while game.warming:await process_frame
	await ticks(6)
	# The test seats itself in cars by setting `entered`; do what toggle_seat
	# does to the walker so its capsule never shoves the car being measured.
	game.player.hide()
	game.player.collision_layer=0
	game.player.collision_mask=0
	var traffic=game.traffic
	traffic.since_refresh=-1e9
	for d in traffic.active.duplicate():traffic.release(d)

	# A. Route geometry ---------------------------------------------------
	var worst_snap:=0.0
	var snaps:=0
	var tightest:=INF
	for d in traffic.drivers:
		var step:=.5
		var prev:Vector4=traffic.point_and_direction(d,0.0)
		var s:=step
		while s<d.total:
			var v:Vector4=traffic.point_and_direction(d,s)
			var turn:=absf(Vector2(prev.z,prev.w).angle_to(Vector2(v.z,v.w)))
			if turn>.001:tightest=minf(tightest,step/turn)
			if rad_to_deg(turn)>SNAP_DEG:
				snaps+=1
				worst_snap=maxf(worst_snap,rad_to_deg(turn))
			prev=v
			s+=step
	print("ROUTES: %d heading snaps > %d deg per 0.5 m (worst %.0f deg), tightest radius %.1f m" % [snaps,SNAP_DEG,worst_snap,tightest])
	if snaps>0:fail("%d route corners snap heading (worst %.0f deg)" % [snaps,worst_snap])

	# B. Ambient traffic --------------------------------------------------
	var per_class:={}
	for d in traffic.drivers:
		var list:Array=per_class.get(d.asset,[])
		if list.size()<3:list.append(d)
		per_class[d.asset]=list
	var traffic_worst:=0.0
	var traffic_samples:=0
	for asset in per_class:
		var class_worst:=0.0
		for d in per_class[asset]:
			for k in 6:
				d.progress=fposmod(d.total*float(k)/6.0+7.0,d.total)
				traffic.update_point(d)
				var at:=Vector3(d.current.x,0,d.current.y)
				game.player.position=at+Vector3.UP*40
				game.stream.prime(at,1)
				await ticks(2)
				if not is_finite(traffic.dry_height(d.current)):continue
				if d.body==null:d.body=traffic.instance_body(d)
				d.body.show()
				d.settled=false
				d.speed=0.0
				traffic.drive_agent(d,0.0,null)
				if d.body==null:continue
				await ticks(1)
				var r:Dictionary=d.body.get_meta("wheel_rig",{})
				if r.is_empty():
					fail("no wheel rig on "+asset)
					break
				var gaps:=G.tyre_gaps(r,game.get_world_3d().direct_space_state,[d.body.get_rid()])
				for g in gaps:
					if not is_finite(g):continue
					traffic_samples+=1
					class_worst=g if absf(g)>absf(class_worst) else class_worst
					if g>FLOAT_LIMIT or g<SINK_LIMIT:
						if report:print("  traffic %s %s at %s gap %.3f" % [asset.get_file(),d.id,d.current,g])
			if d.body!=null:traffic.release(d)
		print("TRAFFIC %-18s worst tyre gap %+.3f m" % [asset.get_file().get_basename(),class_worst])
		if class_worst>FLOAT_LIMIT or class_worst<SINK_LIMIT:
			fail("traffic %s tyre gap %.3f m" % [asset.get_file(),class_worst])
		traffic_worst=class_worst if absf(class_worst)>absf(traffic_worst) else traffic_worst
	if traffic_samples<40:fail("too few traffic tyre samples: %d" % traffic_samples)

	# C. Drivable vehicles ------------------------------------------------
	for asset in per_class:
		var dims:Vector3=per_class[asset][0].dims
		var body:CharacterBody3D=game.spawn_land_vehicle("wheel-audit-"+asset.get_file().get_basename(),asset,dims)
		game.activate_car(body)
		game.entered=true
		var class_worst:=0.0
		var d=per_class[asset][0]
		for k in 5:
			var p:Vector4=traffic.point_and_direction(d,fposmod(d.total*float(k)/5.0+19.0,d.total))
			var at:=Vector3(p.x,0,p.y)
			game.stream.prime(at,1)
			await ticks(2)
			var y:float=traffic.dry_height(Vector2(p.x,p.y))
			if not is_finite(y):continue
			body.velocity=Vector3.ZERO
			game.speed=0.0
			game.planar=Vector3.ZERO
			body.global_position=Vector3(p.x,y+.3,p.y)
			body.rotation=Vector3(0,atan2(p.z,p.w),0)
			game.player.position=body.position
			for j in 24:
				await physics_frame
				game.drive(1.0/60.0,.35 if j<12 else 0.0,0.0,j>=12)
			var r:Dictionary=game.wheel_rig(body)
			if r.is_empty():
				fail("no wheel rig on drivable "+asset)
				break
			var gaps:=G.tyre_gaps(r,game.get_world_3d().direct_space_state,[body.get_rid(),game.player.get_rid()],G.SOLID_MASK)
			for g in gaps:
				if not is_finite(g):continue
				class_worst=g if absf(g)>absf(class_worst) else class_worst
				if report and (g>FLOAT_LIMIT or g<SINK_LIMIT):print("  drivable %s at %s gap %.3f" % [asset.get_file(),at,g])
		print("DRIVABLE %-17s worst tyre gap %+.3f m" % [asset.get_file().get_basename(),class_worst])
		if class_worst>FLOAT_LIMIT or class_worst<SINK_LIMIT:
			fail("drivable %s tyre gap %.3f m" % [asset.get_file(),class_worst])
		game.entered=false
		game.land_vehicles.erase(body)
		body.queue_free()
		game.activate_car(game.family_sedan)
	# D. Hills: traffic on, and the player driving through, the steepest stretches.
	var hill_worst:=0.0
	var hill_tilt:=0.0
	var hill_samples:=0
	for fixture in HILLS:
		var d=null
		for candidate in traffic.drivers:
			if candidate.id==fixture[0]:d=candidate
		if d==null:
			fail("hill fixture route missing: "+str(fixture[0]))
			continue
		for offset in [-6.0,0.0,6.0]:
			d.progress=fposmod(float(fixture[1])+offset,d.total)
			traffic.update_point(d)
			var at:=Vector3(d.current.x,0,d.current.y)
			game.player.position=at+Vector3.UP*40
			game.stream.prime(at,1)
			await ticks(2)
			if not is_finite(traffic.dry_height(d.current)):continue
			if d.body==null:d.body=traffic.instance_body(d)
			d.body.show()
			d.settled=false
			d.speed=0.0
			traffic.drive_agent(d,0.0,null)
			if d.body==null:continue
			await ticks(1)
			var r:Dictionary=d.body.get_meta("wheel_rig",{})
			hill_tilt=maxf(hill_tilt,rad_to_deg(d.body.global_basis.y.angle_to(Vector3.UP)))
			for g in G.tyre_gaps(r,game.get_world_3d().direct_space_state,[d.body.get_rid()]):
				if not is_finite(g):continue
				hill_samples+=1
				hill_worst=g if absf(g)>absf(hill_worst) else hill_worst
				if report and (g>FLOAT_LIMIT or g<SINK_LIMIT):print("  hill traffic %s at %s gap %.3f" % [d.id,d.current,g])
		if d.body!=null:traffic.release(d)
	print("HILLS traffic: %d tyre samples, worst gap %+.3f m, max body tilt %.1f deg" % [hill_samples,hill_worst,hill_tilt])
	if hill_samples<40:fail("too few hill samples: %d" % hill_samples)
	if hill_worst>FLOAT_LIMIT or hill_worst<SINK_LIMIT:fail("hill traffic tyre gap %.3f m" % hill_worst)
	var climb_worst:=0.0
	var pickup:CharacterBody3D=game.spawn_land_vehicle("wheel-audit-hill","res://assets/traffic/pickup-truck.glb",Vector3(2.2,1.8,5.3))
	game.activate_car(pickup)
	game.entered=true
	for fixture in HILLS:
		var d=null
		for candidate in traffic.drivers:
			if candidate.id==fixture[0]:d=candidate
		if d==null:continue
		# Seat the truck in the lane every 3 m along the steep stretch, let it
		# settle on the brake, then crawl 1-2 m along the (locally straight) lane.
		for step in range(-4,5):
			var p:Vector4=traffic.point_and_direction(d,float(fixture[1])+step*3.0)
			var at:=Vector3(p.x,0,p.y)
			game.stream.prime(at,1)
			await ticks(2)
			var y:float=traffic.dry_height(Vector2(p.x,p.y))
			if not is_finite(y):continue
			pickup.velocity=Vector3.ZERO
			game.speed=0.0
			game.planar=Vector3.ZERO
			pickup.global_position=Vector3(p.x,y+.25,p.y)
			pickup.rotation=Vector3(0,atan2(p.z,p.w),0)
			game.player.position=pickup.position
			for j in 36:
				await physics_frame
				game.drive(1.0/60.0,.3 if j>=18 else 0.0,0.0,j<18)
				game.player.position=pickup.position
				# Only tyre contact on the ground counts; airborne tyres float.
				if j<12 or j%3!=0 or not pickup.is_on_floor():continue
				for g in G.tyre_gaps(game.wheel_rig(pickup),game.get_world_3d().direct_space_state,[pickup.get_rid(),game.player.get_rid()],G.SOLID_MASK):
					if not is_finite(g):continue
					climb_worst=g if absf(g)>absf(climb_worst) else climb_worst
					if report and (g>FLOAT_LIMIT or g<SINK_LIMIT):print("  hill drive %s at %s gap %.3f" % [fixture[0],pickup.global_position,g])
	print("HILLS driven pickup: worst tyre gap %+.3f m" % climb_worst)
	if climb_worst>FLOAT_LIMIT or climb_worst<SINK_LIMIT:fail("driven hill tyre gap %.3f m" % climb_worst)

	# E. Curbs: straddle the civic curb lip, then mount it at an angle.
	var curb_worst:=0.0
	var curb_lift:=0.0
	var curb_roll:=0.0
	game.activate_car(game.family_sedan)
	var sedan:CharacterBody3D=game.family_sedan
	var start:=Vector3(CURB_X+.35,0,CURB_Z.x)
	game.stream.prime(start,1)
	await ticks(4)
	for run in [[Vector3(CURB_X+.35,0,CURB_Z.x),0.0,0.0],[Vector3(CURB_X+3.2,0,CURB_Z.x+6.0),-.35,.0]]:
		var from:Vector3=run[0]
		var y:float=traffic.dry_height(Vector2(from.x,from.z))
		if not is_finite(y):
			fail("curb corridor not loaded")
			break
		sedan.velocity=Vector3.ZERO
		game.speed=0.0
		game.planar=Vector3.ZERO
		sedan.global_position=Vector3(from.x,y+.2,from.z)
		sedan.rotation=Vector3(0,float(run[1]),0)
		game.activate_car(sedan)
		game.entered=true
		for j in 150:
			await physics_frame
			game.drive(1.0/60.0,.25,float(run[2]),false)
			game.player.position=sedan.position
			if j<15 or j%3!=0:continue
			var r:Dictionary=game.wheel_rig(sedan)
			var model_up:Vector3=game.sedan_visual.global_basis.y.normalized()
			curb_roll=maxf(curb_roll,rad_to_deg(absf(asin(clampf(model_up.dot(sedan.global_basis.x.normalized()),-1.0,1.0)))))
			for i in r.wheels.size():curb_lift=maxf(curb_lift,absf((r.wheels[i] as Node3D).position.y-(r.rests[i] as Vector3).y))
			for g in G.tyre_gaps(r,game.get_world_3d().direct_space_state,[sedan.get_rid(),game.player.get_rid()],G.SOLID_MASK):
				if not is_finite(g):continue
				curb_worst=g if absf(g)>absf(curb_worst) else curb_worst
				if report and (g>FLOAT_LIMIT or g<SINK_LIMIT):print("  curb at %s gap %.3f" % [sedan.global_position,g])
	print("CURBS sedan: worst tyre gap %+.3f m, max wheel travel %.3f m, max roll %.1f deg" % [curb_worst,curb_lift,curb_roll])
	if curb_worst>FLOAT_LIMIT or curb_worst<SINK_LIMIT:fail("curb tyre gap %.3f m" % curb_worst)
	# A 10.5 cm lip under one side of a 1.6 m track rolls the body ~3.8 deg.
	if curb_roll<2.0:fail("curb run never put a tyre on the lip (roll %.1f deg)" % curb_roll)
	game.entered=false

	if failures==0:
		print("WHEEL CONTACT PASS: %d traffic + %d hill tyre samples within %+.2f/%+.2f m, %d classes, hills, curbs, no heading snaps" % [traffic_samples,hill_samples,FLOAT_LIMIT,SINK_LIMIT,per_class.size()])
		quit()
	else:
		print("WHEEL CONTACT FAIL: %d problems" % failures)
		quit(2)
