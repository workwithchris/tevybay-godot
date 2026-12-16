extends SceneTree

var allow_surface := true
var dry_edge := INF
var direction := Vector2.RIGHT

func _initialize() -> void:
	call_deferred("run")

func ground(x:float,z:float) -> float:
	return .22 if allow_surface and Vector2(x,z).dot(direction)<dry_edge else NAN

func fail(why:String) -> void:
	push_error("TEVY_TRAFFIC FAIL: "+why)
	quit(2)

func run() -> void:
	var traffic=load("res://ambient_traffic.gd").new()
	root.add_child(traffic)
	traffic.max_active=4
	traffic.configure(Vector2(-60,400),ground)
	if traffic.drivers.size()!=41 or traffic.signals.size()!=8:
		fail("source route and signal count")
		return
	var sample=traffic.drivers[0]
	var stem:Vector2=traffic.signals[0]-Vector2(0,16)
	sample.current=stem
	sample.fwd=Vector2(0,1)
	traffic.clock=0
	if is_finite(traffic.signal_limit(sample)):
		fail("not green at time 0")
		return
	traffic.clock=13
	if traffic.signal_limit(sample)>8:
		fail("no brake before a red light")
		return
	if traffic.leader_limit(sample,stem+Vector2(0,3),1.0,1.0)!=0:
		fail("no yielding to stopped vehicle")
		return
	traffic.update_point(sample)

	var focus:=Vector3(-46,0,-3)
	for i in 180:
		traffic.tick(1.0/60.0,focus)
	if traffic.active.is_empty() or traffic.active.size()>4:
		fail("visible route pool")
		return
	var d=traffic.active[0]
	var p:Vector2=d.current
	for i in 90:
		traffic.tick(1.0/60.0,focus)
	if p.distance_to(d.current)<5 or d.body==null or d.body.collision_layer!=1:
		fail("car did not move with a collider")
		return
	var moved:float=p.distance_to(d.current)
	direction=d.fwd
	dry_edge=d.current.dot(direction)+4.0
	for i in 80:
		traffic.tick(1.0/60.0,focus)
		for visible in traffic.active:
			if not is_finite(ground(visible.current.x,visible.current.y)):
				fail("visible actor crossed missing ground")
				return
	if d.current.dot(direction)>=dry_edge:
		fail("vehicle traversed missing ground")
		return
	allow_surface=false
	for i in 20:
		traffic.tick(1.0/60.0,focus)
	if not traffic.active.is_empty():
		fail("car rendered outside ready ground")
		return
	allow_surface=true
	dry_edge=INF
	traffic.enabled=false
	for i in 50:
		traffic.tick(1.0/60.0,focus)
	if not traffic.active.is_empty():
		fail("traffic spawned with layer disabled")
		return
	print("TEVY_TRAFFIC PASS: 41 routes, 8 signals, %.2f m physically rendered advance; red/headway/missing-sector checks and 4-body cap" % moved)
	quit()
