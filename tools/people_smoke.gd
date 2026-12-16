extends SceneTree

var allow_surface := true
var dry_edge := INF
var forward := Vector2.RIGHT

func _initialize() -> void:
	call_deferred("run")

func ground(x:float,z:float) -> float:
	return .18 if allow_surface and Vector2(x,z).dot(forward)<dry_edge else NAN

func fail(why:String) -> void:
	push_error("TEVY_PEOPLE FAIL: "+why)
	quit(2)

func run() -> void:
	var people=load("res://ambient_people.gd").new()
	root.add_child(people)
	people.max_active=4
	people.configure(Vector2(-60,400),ground)
	if people.walkers.size()!=112 or people.signals.size()!=8:
		fail("source route count or signals")
		return
	var crossing:Variant
	var night:Variant
	for p in people.walkers:
		if p.id=="crossing-1":crossing=p
		if p.id=="sunport-night-queue-0":night=p
	if crossing==null or night==null or not people.signal_allows(crossing,Vector2(0,1),19.6,0) or people.signal_allows(crossing,Vector2(0,1),19.6,13):
		fail("surveyed crosswalk green/red")
		return
	if people.scheduled(night):
		fail("night route appeared in daylight")
		return
	people.minute_of_day=21*60
	if not people.scheduled(night):
		fail("night schedule did not open")
		return
	people.minute_of_day=12.5*60
	var focus:=Vector3(-12,0,4)
	for i in 140:
		people.tick(1.0/60.0,focus)
	if people.active.size()!=4:
		fail("bounded active rigs")
		return
	var walking:Variant
	for p in people.active:
		if p.animation=="walk" and p.anim!=null and p.anim.is_playing() and p.points.size()>1:
			walking=p
			break
	if walking==null:
		fail("original walk clip did not play")
		return
	var start:Vector2=walking.current
	for i in 15:
		people.tick(1.0/60.0,focus)
	var moved:float=start.distance_to(walking.current)
	if moved<.12:
		fail("walker did not move")
		return
	forward=(walking.points[walking.goal_index]-walking.current).normalized()
	var near:=Node3D.new()
	root.add_child(near)
	var stand:Vector2=walking.current+forward*.9
	near.position=Vector3(stand.x,.18,stand.y)
	var before:Vector2=walking.current
	people.walk(walking,1.0/60.0,near,null,0)
	if walking.animation!="idle" or walking.current.distance_to(before)>.00001:
		fail("walker did not stop for nearby player")
		return
	near.queue_free()
	dry_edge=walking.current.dot(forward)+.2
	for i in 75:
		people.tick(1.0/60.0,focus)
		for actor in people.active:
			if not is_finite(ground(actor.current.x,actor.current.y)):
				fail("actor appeared beyond loaded dry grid")
				return
	allow_surface=false
	for i in 20:
		people.tick(1.0/60.0,focus)
	if not people.active.is_empty():
		fail("unloaded actors remained visible")
		return
	people.enabled=false
	allow_surface=true
	dry_edge=INF
	for i in 20:
		people.tick(1.0/60.0,focus)
	if not people.active.is_empty():
		fail("disabled actor appeared")
		return
	print("TEVY_PEOPLE PASS: 112 routes, eight signals, 4-body cap, original animated steps %.2f m, pedestrian yield, night schedule and dry-sector checks"%moved)
	quit()
