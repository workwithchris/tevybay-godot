extends SceneTree

## CPU cost of tyre grounding per physics tick, in the live game with a full
## traffic pool near the player. Compares the traffic tick with tyre contact
## on and off, and times the drivable car's visual grounding.
## godot --headless --path . --script res://tests/vehicle_ground_cost.gd

const TICKS := 600

var game:Node3D

func _initialize()->void:
	run.call_deferred()

func traffic_us(contact:bool)->float:
	var traffic=game.traffic
	traffic.contact_distance=75.0 if contact else 0.0
	var focus:Vector3=game.player.position
	var total:=0
	for i in TICKS:
		var start:=Time.get_ticks_usec()
		traffic.tick(1.0/60.0,focus,game.player,true)
		total+=Time.get_ticks_usec()-start
		await physics_frame
	return float(total)/TICKS

func run()->void:
	game=load("res://sunport.tscn").instantiate()
	root.add_child(game)
	game.people.enabled=false
	while game.warming:await process_frame
	game.set_physics_process(false)
	var traffic=game.traffic
	traffic.max_active=8
	# Fill the pool at the busiest spot (most route cars within wake range)
	# and keep it for every run.
	var best:=0
	var spot:=Vector3.ZERO
	for d in traffic.drivers:
		var count:=0
		for other in traffic.drivers:
			if other.current.distance_to(d.current)<100.0:count+=1
		if count>best:
			best=count
			spot=Vector3(d.current.x,0,d.current.y)
	game.player.position=spot+Vector3.UP*2
	game.stream.prime(spot,2)
	for i in 360:
		traffic.tick(1.0/60.0,game.player.position,null,false)
		await physics_frame
	traffic.since_refresh=-1e9
	var cars:int=traffic.active.size()
	var near:=0
	for d in traffic.active:
		if d.current.distance_to(Vector2(spot.x,spot.z))<75.0:near+=1
	var with_contact:=await traffic_us(true)
	var without:=await traffic_us(false)
	var again:=await traffic_us(true)
	# Drivable car: time ground_vehicle_visual alone.
	var car:CharacterBody3D=game.family_sedan
	game.activate_car(car)
	var start:=Time.get_ticks_usec()
	for i in TICKS:
		game.ground_vehicle_visual(car,1.0/60.0,0.0,0.0,0.0)
	var drivable:=float(Time.get_ticks_usec()-start)/TICKS
	var extra:=(with_contact+again)*.5-without
	print("GROUND COST: %d active cars (%d within contact range)" % [cars,near])
	print("  traffic tick: %.1f us with tyre contact, %.1f us without (+%.1f us, %.1f us per car)" % [(with_contact+again)*.5,without,extra,extra/maxf(1,near)])
	print("  drivable car visual: %.1f us per tick" % drivable)
	# The rest of the traffic tick: curve speed limits (new) vs everything.
	var corner_total:=0
	for i in TICKS:
		var t0:=Time.get_ticks_usec()
		for d in traffic.active:traffic.corner_limit(d)
		corner_total+=Time.get_ticks_usec()-t0
	print("  curve speed limits: %.1f us per tick for all cars" % (float(corner_total)/TICKS))
	print("  total added per tick: %.3f ms of a 16.7 ms frame" % ((extra+drivable)/1000.0))
	if cars<4:
		push_error("GROUND COST: too few active cars to measure (%d)" % cars)
		quit(2)
		return
	quit()
