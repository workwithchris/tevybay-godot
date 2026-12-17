extends Node3D
## Existing Downhill walking routes, animated with native Godot scenes.
## The caller's height callback must return NAN on water or unloaded ground.

class Walker extends RefCounted:
	var id := ""
	var asset := ""
	var points := PackedVector2Array()
	var current := Vector2.ZERO
	var goal_index := 0
	var speed := 1.4
	var crossing := false
	var crossing_committed := false
	var pause_at := -1
	var hours := Vector2(0,24)
	var pause_left := 0.0
	var facing := 0.0
	var view: Node3D
	var anim: AnimationPlayer
	var animation := ""
	var grounded := false

@export_range(0, 16) var max_active := 10
var enabled := true
var far_crowd:Node3D

func set_crowd_preview(on:bool)->void:
	if on and far_crowd==null:
		far_crowd=preload("res://graphics_crowd.gd").new()
		add_child(far_crowd)
		far_crowd.bind(self)
	if far_crowd:far_crowd.configure(on)
var minute_of_day := 12.5*60.0
var walkers: Array[Walker] = []
var active: Array[Walker] = []
var signals := PackedVector2Array()
var origin := Vector2.ZERO
var bounds := Rect2()
var height_at: Callable
var reusable := {}
var packed := {}
var clock := 0.0
var until_refresh := 0.0
const PICK_UP := 87.0
const PUT_DOWN := 118.0

func configure(survey_origin:Vector2,surface_height:Callable,region := Rect2()) -> void:
	if not walkers.is_empty():return
	origin = survey_origin
	height_at = surface_height
	bounds = region
	var source:Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ambient-people.json"))
	if not source is Dictionary:
		push_warning("Ambient pedestrian data is unavailable")
		return
	for entry in source.people:
		var p := Walker.new()
		p.id = entry.id
		p.asset = entry.asset
		p.speed = clampf(float(entry.speed),.25,3.0)
		p.crossing = entry.crossing
		p.pause_at = int(entry.pauseAt)
		p.hours = Vector2(entry.hours[0],entry.hours[1])
		p.facing = float(entry.facing)
		for q in entry.points:
			var point := local_point(q)
			if p.points.is_empty() or p.points[-1].distance_squared_to(point)>.0025:
				p.points.append(point)
		if p.points.is_empty():continue
		if p.points.size()>1 and p.points[0].distance_squared_to(p.points[-1])<.0025:
			p.points.resize(p.points.size()-1)
		p.current=p.points[0]
		p.goal_index=1 if p.points.size()>1 else 0
		if p.goal_index==1:
			var aim := p.points[1]-p.points[0]
			p.facing = atan2(aim.x,aim.y)
		walkers.append(p)
	for q in source.signals:
		signals.append(local_point(q))

func local_point(q:Array) -> Vector2:
	return Vector2(q[0],q[1])-origin

func dry_height(point:Vector2) -> float:
	if not height_at.is_valid() or (bounds.has_area() and not bounds.has_point(point)):
		return NAN
	var result:Variant=height_at.call(point.x,point.y)
	return float(result) if result is float or result is int else NAN

func release(p:Walker) -> void:
	if p.view==null:return
	var spare:Array=reusable.get(p.asset,[])
	if spare.is_empty():
		if p.anim!=null:p.anim.stop()
		p.view.hide()
		spare.append(p.view)
		reusable[p.asset]=spare
	else:
		p.view.queue_free()
	p.view=null
	p.anim=null
	p.animation=""
	p.grounded=false
	active.erase(p)

func instance_walker(asset:String) -> Node3D:
	var spare:Array=reusable.get(asset,[])
	if not spare.is_empty():
		return spare.pop_back()
	if not packed.has(asset):
		packed[asset]=load(asset)
	var resource:PackedScene=packed[asset]
	if resource==null:return null
	var pivot:=Node3D.new()
	var model:=resource.instantiate() as Node3D
	pivot.add_child(model)
	add_child(pivot)
	if not model.find_children("*","Skeleton3D",true,false).is_empty():
		return pivot
	var floor_y:=INF
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mesh:MeshInstance3D=item
		var bb:=mesh.global_transform*mesh.get_aabb()
		floor_y=minf(floor_y,bb.position.y)
	if is_finite(floor_y):
		model.position.y=-floor_y
	return pivot

func scheduled(p:Walker) -> bool:
	var span:=p.hours.y-p.hours.x
	return span>=24.0 or fposmod(minute_of_day/60.0-p.hours.x,24.0)<fposmod(span,24.0)

func refresh(focus:Vector2) -> void:
	for p in active.duplicate():
		if not scheduled(p) or p.current.distance_squared_to(focus)>PUT_DOWN*PUT_DOWN or not is_finite(dry_height(p.current)):
			release(p)
	if active.size()>=max_active:return
	var near_walker:Walker
	var nearest:=PICK_UP*PICK_UP
	for p in walkers:
		var dist:=p.current.distance_squared_to(focus)
		if not scheduled(p) or p.view!=null or dist>=nearest or dist<4.0 or not is_finite(dry_height(p.current)):
			continue
		nearest=dist
		near_walker=p
	# The world may also be loading chunks, so start one rig per refresh.
	if near_walker!=null:
		near_walker.view=instance_walker(near_walker.asset)
		if near_walker.view!=null:
			near_walker.view.show()
			var clips:=near_walker.view.find_children("*","AnimationPlayer",true,false)
			if not clips.is_empty():
				near_walker.anim=clips[0]
			active.append(near_walker)

func choose_animation(p:Walker,walking:bool) -> void:
	if p.anim==null:return
	var wish:="walk" if walking else "idle"
	if p.animation==wish:return
	for key in p.anim.get_animation_list():
		if wish==String(key).to_lower() or String(key).to_lower().ends_with("/"+wish):
			p.anim.get_animation(key).loop_mode=Animation.LOOP_LINEAR
			p.anim.play(key,.18,clampf(p.speed/1.55,.65,1.45) if walking else 1.0)
			p.animation=wish
			return

func signal_allows(p:Walker,dir:Vector2,remaining:float,signal_clock:float) -> bool:
	if not p.crossing or p.crossing_committed:return true
	var a:=p.points[posmod(p.goal_index-1,p.points.size())]
	var b:=p.points[p.goal_index]
	for cross in signals:
		if cross.distance_squared_to((a+b)*.5)>20.0*20.0:
			continue
		var phase:=fposmod(signal_clock+(13.0 if absf(dir.x)>absf(dir.y) else 0.0),26.0)
		return phase + minf(9.85,remaining/maxf(.25,p.speed)) + .35 < 10.5
	return true

func path_blocked(p:Walker,dir:Vector2,blocker:Node3D,traffic_layer:Node3D,y:float) -> bool:
	if is_instance_valid(blocker):
		var q:=blocker.global_position
		var offset:=Vector2(q.x,q.z)-p.current
		var passing:=offset.dot(dir)
		if absf(q.y-y)<1.9 and passing>0 and passing<1.7 and absf(offset.cross(dir))<.75:
			return true
	if not is_instance_valid(traffic_layer):return false
	var vehicles:Variant=traffic_layer.get("active")
	if not vehicles is Array:return false
	var next:=p.current+dir*minf(p.speed,1.8)
	for d in vehicles:
		if absf(d.last_y-y)>1.85 or d.current.distance_squared_to(p.current)>15.0*15.0:
			continue
		var offset:Vector2=next-d.current
		var ahead:float=offset.dot(d.fwd)
		if absf(offset.cross(d.fwd))<d.dims.x*.5+.85 and ahead>-d.dims.z*.55 and ahead<d.dims.z*.55+d.speed*.8:
			return true
	return false

func walk(p:Walker,dt:float,blocker:Node3D,traffic_layer:Node3D,signal_clock:float) -> void:
	var y:=dry_height(p.current)
	if not is_finite(y):
		release(p)
		return
	var moving:=false
	if p.points.size()>1:
		p.pause_left=maxf(0.0,p.pause_left-dt)
		var dest:=p.points[p.goal_index]
		var dir:=dest-p.current
		var dist:=dir.length()
		if dist<.035:
			var at:=p.goal_index
			p.goal_index=(at+1)%p.points.size()
			p.crossing_committed=false
			if at==p.pause_at:
				p.pause_left=2.4
		elif p.pause_left==0.0 and not path_blocked(p,dir/dist,blocker,traffic_layer,y) and signal_allows(p,dir/dist,dist,signal_clock):
			var next:=p.current+dir/dist*minf(dist,p.speed*dt)
			var surface:=dry_height(next)
			if is_finite(surface) and absf(y-surface)<.24:
				p.current=next
				y=surface
				var facing:=atan2(dir.x,dir.y)
				p.facing=lerp_angle(p.facing,facing,minf(dt*8.0,1.0))
				p.crossing_committed=true
				moving=true
	if p.view!=null:
		p.view.position=Vector3(p.current.x,y+.01,p.current.y)
		p.view.rotation.y=p.facing
		p.grounded=true
		choose_animation(p,moving)

func tick(dt:float,focus:Vector3,blocker:Node3D=null,traffic_layer:Node3D=null) -> void:
	if not enabled or max_active<=0:
		for p in active.duplicate():release(p)
		if far_crowd:
			for crowd:MultiMeshInstance3D in far_crowd.loaded.values():crowd.hide()
			far_crowd.visible_walkers.clear()
		return
	clock+=dt
	until_refresh-=dt
	if until_refresh<=0.0:
		until_refresh=.28
		refresh(Vector2(focus.x,focus.z))
	var signal_clock:=clock
	if is_instance_valid(traffic_layer):
		var road_clock:Variant=traffic_layer.get("clock")
		if road_clock is float:signal_clock=road_clock
	for p in active.duplicate():
		walk(p,dt,blocker,traffic_layer,signal_clock)
	if far_crowd and far_crowd.enabled:far_crowd.step(dt,focus,blocker,traffic_layer,signal_clock)
