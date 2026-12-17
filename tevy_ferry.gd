extends Node3D
## The original Sunport–Palm route with passenger and sedan transport.
## The actor's position is attached to the deck until a supported terminal
## landing is available. The player is not moved into an unloaded sector.

const ROUTE := "res://data/car-ferry.json"
const MODEL := "res://marine_assets/car-ferry.glb"
const TERMINAL_RANGE := 5.8
const RAMP_SECONDS := 1.65
const HINGES := [-44.15,35.17]
## Set before configure() to sail a different geography than the shipped route.
var route_override: Dictionary = {}
var wave_height:Callable
var apron_height := .165
const CAR_NEAR := 13.0
const CAR_BOARD_SPEED := 1.15
const SEAT := Vector3(2.4, .075, -11.0)

var ship: AnimatableBody3D
var ready_to_sail := false
var carrying := false
var carrying_car := false
var underway := false
var port := 0
var destination := 1
var trip_progress := 0.0
var distance_metres := 0.0
var phase := "moored"

var _data: Dictionary
var _origin := Vector2.ZERO
var _shore_height: Callable
var _prepare_arrival: Callable
var _player: CharacterBody3D
var _saved_layer := 1
var _saved_mask := 1
var _elapsed := 0.0
var _transition := 0.0
var _ramps: Array[Node3D] = []
var _ramp_bases: Array[Basis] = []
var _visor: Node3D
var _visor_basis := Basis.IDENTITY
var _car: CharacterBody3D
var _car_local := Transform3D.IDENTITY
var _car_layer := 1
var _car_mask := 1
var _aprons: Array[Node3D] = [null,null]
var _car_ramp: StaticBody3D
var _moving_deck: CollisionShape3D
var _car_rails: Array[CollisionShape3D] = []
var _ramp_port := -1
var _markers: Array[Label3D] = []

func configure(origin:Vector2, shore_height:Callable, prepare_arrival:Callable=Callable()) -> bool:
	_origin = origin
	_shore_height = shore_height
	_prepare_arrival = prepare_arrival
	var value:Variant = route_override if not route_override.is_empty() else JSON.parse_string(FileAccess.get_file_as_string(ROUTE))
	if not value is Dictionary or not value.has("samples") or not value.has("ports"):
		return false
	_data = value
	distance_metres = float(_data.metres)
	apron_height = float(_data.get("apron",.165))
	var model := load(MODEL) as PackedScene
	if model==null or not _shore_height.is_valid():
		return false
	ship = AnimatableBody3D.new()
	ship.name = "SunportPalmFerry"
	ship.sync_to_physics = false
	add_child(ship)
	var scene := model.instantiate() as Node3D
	scene.position.y = -float(_data.rawDeck)
	ship.add_child(scene)
	_moving_deck=_top_surface(ship,5.65,79.32,Vector3(0,0,-4.49))
	if not route_override.is_empty():
		# The estuary version needs a visible deck over the open model interior.
		var deck_surface:=MeshInstance3D.new()
		var deck_plane:=PlaneMesh.new()
		deck_plane.size=Vector2(11.30,79.32)
		var deck_material:=StandardMaterial3D.new()
		deck_material.albedo_color=Color("#616962")
		deck_material.roughness=.9
		deck_plane.material=deck_material
		deck_surface.mesh=deck_plane
		deck_surface.position=_moving_deck.position+Vector3.UP*.008
		ship.add_child(deck_surface)
	_add_box(ship, Vector3(14,2.40,80),Vector3(0,-2.30,0))
	for node_name in ["stern_ramp","bow_ramp"]:
		var hinge := scene.find_child(node_name,true,false) as Node3D
		_ramps.append(hinge)
		_ramp_bases.append(hinge.basis if hinge else Basis.IDENTITY)
	_visor=scene.find_child("bow_visor",true,false) as Node3D
	if _visor: _visor_basis=_visor.basis
	for i in 2:
		var signpost := Label3D.new()
		signpost.name = "FerryTerminal%d" % i
		signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		signpost.font_size = 28
		signpost.pixel_size = .013
		signpost.outline_size = 8
		signpost.modulate = Color("#ffd390")
		signpost.text = "%s Ferry" % _data.ports[i].name
		signpost.visible = false
		add_child(signpost)
		_markers.append(signpost)
	for side in [-1.0,1.0]:
		_add_box(ship,Vector3(.22,.66,79.0),Vector3(side*5.64,.28,-4.49))
	for hinge in HINGES:
		_car_rails.append(_add_box(ship,Vector3(11.25,1.4,.24),Vector3(0,.7,hinge)))
	ready_to_sail = true
	_update_pose(1.0)
	return true

func _add_box(parent:CollisionObject3D,size:Vector3,center:Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	c.shape = box
	c.position = center
	parent.add_child(c)
	return c

func terminal(port_id:int) -> Vector2:
	if not ready_to_sail or port_id<0 or port_id>=2: return Vector2.INF
	var a:Array = _data.ports[port_id].arrival
	return Vector2(a[0],a[1]) - _origin

func _xz(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func _near_terminal(actor:CharacterBody3D) -> int:
	for i in 2:
		var spot := terminal(i)
		if _xz(actor.global_position).distance_to(spot) < TERMINAL_RANGE:
			return i
	return -1

func status_hint(actor:CharacterBody3D) -> String:
	if not ready_to_sail: return ""
	if carrying:
		if phase=="moored":
			if not _ready_on_shore(port): return "Ferry · Preparing the arrival area"
			return "F · Disembark at %s" % _data.ports[port].name
		return "%s · %s" % ["Ferry to "+str(_data.ports[destination].name), "Crossing" if phase=="sailing" else "Ramps "+phase]
	var near := _near_terminal(actor)
	if near < 0: return ""
	if underway: return "Ferry underway · Wait at this terminal"
	var ground := float(_shore_height.call(_xz(actor.global_position)))
	if not is_finite(ground) or absf(actor.global_position.y-ground)>1.3: return ""
	return "F · Board ferry to %s" % _data.ports[1-near].name if near==port else "F · Call the ferry"

func try_interact(actor:CharacterBody3D) -> bool:
	if not ready_to_sail: return false
	if carrying:
		if actor!=_player: return false
		if not underway: _disembark()
		return true
	if carrying_car: return false
	var near := _near_terminal(actor)
	if near<0: return false
	var floor_y := float(_shore_height.call(_xz(actor.global_position)))
	if not is_finite(floor_y) or floor_y<float(_data.sea)+.14 or absf(actor.global_position.y-floor_y)>1.3:
		return false
	if underway: return true
	if near==port:
		_player=actor
		carrying=true
		_saved_layer=actor.collision_layer
		_saved_mask=actor.collision_mask
		actor.collision_layer=0
		actor.collision_mask=0
		actor.velocity=Vector3.ZERO
		actor.show()
		_carry()
		_depart(1-port)
	else:
		# Fetch the ferry without making the player appear aboard at a distant port.
		_depart(near)
	return true

func _depart(goal:int) -> void:
	_remove_ramp()
	destination=goal
	phase="closing"
	_transition=0.0
	underway=true

func _ready_on_shore(port_id:int) -> bool:
	return not _prepare_arrival.is_valid() or bool(_prepare_arrival.call(terminal(port_id)))

func _disembark() -> bool:
	if not is_instance_valid(_player) or not _ready_on_shore(port): return false
	var center := terminal(port)
	var n:Array = _data.ports[port].normal
	var inward := Vector2(-float(n[0]),-float(n[1]))
	var side := Vector2(float(n[1]),-float(n[0]))
	var state := _player.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height=1.68
	capsule.radius=.28
	query.shape=capsule
	query.exclude=[ship.get_rid(), _player.get_rid()]
	query.collision_mask=_saved_mask
	for offset in [Vector2.ZERO,inward,inward*2.2,side*1.30,-side*1.30]:
		var point:Vector2=center+offset
		var y := float(_shore_height.call(point))
		if not is_finite(y) or y < float(_data.sea)+.22: continue
		var a := Vector3(point.x,y+2.0,point.y)
		var b := Vector3(point.x,y-1.18,point.y)
		var ray := PhysicsRayQueryParameters3D.create(a,b,_saved_mask,query.exclude)
		var ground := state.intersect_ray(ray)
		if ground.is_empty() or ground.normal.y < .66: continue
		var here:Vector3=ground.position
		if here.y<float(_data.sea)+.22 or absf(here.y-y)>.80: continue
		query.transform=Transform3D(Basis.IDENTITY,here+Vector3.UP*.91)
		if not state.intersect_shape(query,1).is_empty(): continue
		_player.global_position=here+Vector3.UP*.065
		_player.rotation.y=atan2(inward.x,inward.y)
		reset_passenger()
		return true
	return false

func reset_passenger() -> void:
	if is_instance_valid(_player):
		_player.velocity=Vector3.ZERO
		_player.collision_layer=_saved_layer
		_player.collision_mask=_saved_mask
		_player.show()
	_player=null
	carrying=false
	_release_car()

func _carry() -> void:
	if carrying and is_instance_valid(_player):
		_player.global_position=ship.to_global(SEAT)
		_player.rotation.y=ship.rotation.y
		_player.velocity=Vector3.ZERO

func step_ferry(dt:float) -> void:
	if not ready_to_sail or dt<=0.0: return
	dt=minf(dt,.25)
	_elapsed+=dt
	_transition+=dt
	var ramp:=1.0
	match phase:
		"closing":
			ramp=1.0-clampf(_transition/RAMP_SECONDS,0.0,1.0)
			if _transition>=RAMP_SECONDS: phase="sailing"
		"sailing":
			ramp=0.0
			var rate:float=(.46+minf(minf(trip_progress,1.0-trip_progress),.075)*7.2)/float(_data.seconds)
			trip_progress=clampf(trip_progress+rate*dt*(1.0 if destination else -1.0),0.0,1.0)
			if absf(trip_progress-float(destination))<.000001:
				port=destination
				phase="opening"
				_transition=0.0
		"opening":
			ramp=clampf(_transition/RAMP_SECONDS,0.0,1.0)
			if _transition>=RAMP_SECONDS:
				phase="moored"
				underway=false
	_update_pose(ramp)
	_carry()
	if phase=="moored":
		_ensure_apron(port)
		if _aprons[port] and _ramp_port!=port: _install_ramp()
	if carrying_car and is_instance_valid(_car):
		_car.global_transform=ship.global_transform*_car_local
		_car.velocity=Vector3.ZERO
		if phase=="moored" and _ramp_port==port and _ready_on_shore(port):
			_release_car()
	# Evict the previous destination hold by giving the host the new terminal.
	if (carrying or carrying_car) and phase!="closing" and (phase!="sailing" or absf(trip_progress-float(destination))<.24):
		_ready_on_shore(destination)

func _update_pose(ramp:float) -> void:
	var count:int=_data.samples.size()-1
	var k:=trip_progress*float(count)
	var idx:=mini(floori(k),count-1)
	var u:=k-float(idx)
	var a:Array=_data.samples[idx]
	var b:Array=_data.samples[idx+1]
	var y:float=_data.deck
	var sea_swell:=smoothstep(0.0,.06,trip_progress)*(1-smoothstep(.94,1.0,trip_progress))
	var pose:=Vector3(lerpf(a[0],b[0],u)-_origin.x,y,lerpf(a[1],b[1],u)-_origin.y)
	var heave:=float(wave_height.call(pose)) if wave_height.is_valid() else sin(_elapsed*1.29)*.105+cos(_elapsed*.79)*.048
	pose.y+=sea_swell*heave
	ship.global_position=pose
	ship.rotation.y=lerp_angle(a[2],b[2],u)
	var swing:=smoothstep(0.0,1.0,ramp)*float(_data.rampAngle)
	for i in _ramps.size():
		var hinge:=_ramps[i]
		if is_instance_valid(hinge):
			hinge.basis=_ramp_bases[i]*Basis(Vector3.RIGHT, swing * (-1.0 if i==0 else 1.0) if i==port else 0.0)
	if is_instance_valid(_visor):
		_visor.basis=_visor_basis*Basis(Vector3.RIGHT,-swing*.7175 if port==1 else 0.0)

func update_markers(focus:Vector3) -> void:
	for i in _markers.size():
		var spot:=terminal(i)
		var marker:=_markers[i]
		var nearby:=spot.distance_squared_to(_xz(focus))<125.0*125.0
		if not nearby:
			marker.hide()
			continue
		var y:=float(_shore_height.call(spot))
		marker.visible=is_finite(y) and y>=float(_data.sea)+.22
		if marker.visible:
			marker.global_position=Vector3(spot.x,y+2.6,spot.y)


# Host calls this before its ordinary F/exit-seat handler; speed is in m/s.
func try_car(actor:CharacterBody3D,speed:float) -> bool:
	if not ready_to_sail or carrying: return false
	if carrying_car: return actor==_car
	if _on_deck(actor):
		if phase!="moored" or absf(speed)>CAR_BOARD_SPEED or not _fits_deck(actor): return true
		_car=actor
		carrying_car=true
		_car_local=ship.global_transform.affine_inverse()*actor.global_transform
		_car_layer=actor.collision_layer
		_car_mask=actor.collision_mask
		actor.collision_layer=0
		actor.collision_mask=0
		actor.velocity=Vector3.ZERO
		_depart(1-port)
		return true
	var near:=_near_car_apron(actor)
	if near<0 or near==port: return false
	if not underway and absf(speed)<=CAR_BOARD_SPEED: _depart(near)
	return true

func car_hint(actor:CharacterBody3D,speed:float)->String:
	if not ready_to_sail: return ""
	if carrying_car:
		return "Car ferry · Preparing arrival" if phase=="moored" else "Car ferry · %s" % ("Crossing" if phase=="sailing" else "Ramps "+phase)
	if not underway and _on_deck(actor):
		return "F · Sail to %s" % _data.ports[1-port].name if _fits_deck(actor) and absf(speed)<=CAR_BOARD_SPEED else "Car ferry · Stop fully on the deck"
	var near:=_near_car_apron(actor)
	if near<0 or carrying: return ""
	if underway: return "Car ferry underway"
	if near==port and _ramp_port!=port: return "Car ferry · Preparing loading ramp"
	return "Car ferry · Drive slowly up the ramp" if near==port else "F · Call car ferry"

func _on_deck(actor:CharacterBody3D)->bool:
	var p:=ship.to_local(actor.global_position)
	return absf(p.x)<5.66 and p.z>HINGES[0]-4.5 and p.z<HINGES[1]+4.5 and absf(p.y)<1.0

func _vehicle_half_extents(actor:Node3D)->Vector2:
	# Prefer the host's surveyed model footprint so every road vehicle class
	# keeps its own width and length instead of inheriting the sedan's box.
	for key in ["vehicle_dims","dims","size"]:
		if actor.has_meta(key):
			var raw:Variant=actor.get_meta(key)
			if raw is Vector3 and raw.x>.1 and raw.z>.1:
				return Vector2(raw.x*.5,raw.z*.5)
	var size:=Vector3.ZERO
	for child in actor.find_children("*","CollisionShape3D",true,false):
		var shape:Variant=(child as CollisionShape3D).shape
		if shape is BoxShape3D:
			var box_size:Vector3=(shape as BoxShape3D).size
			size=Vector3(maxf(size.x,box_size.x),maxf(size.y,box_size.y),maxf(size.z,box_size.z))
	if size.x>.1 and size.z>.1:
		return Vector2(size.x*.5,size.z*.5)
	return Vector2(.94,2.23)

func _fits_deck(actor:CharacterBody3D)->bool:
	var p:=ship.to_local(actor.global_position)
	var relative:=actor.global_basis.z.dot(ship.global_basis.z)
	var across:=actor.global_basis.z.dot(ship.global_basis.x)
	var half_extents:=_vehicle_half_extents(actor)
	var half_x:=absf(relative)*half_extents.x+absf(across)*half_extents.y
	var half_z:=absf(relative)*half_extents.y+absf(across)*half_extents.x
	# Leave a small guard around the ramp and side rails for every footprint.
	return absf(p.y)<.50 and absf(p.x)+half_x<4.88 and p.z-half_z>=-40.0 and p.z+half_z<=31.0

func _release_car()->void:
	if is_instance_valid(_car):
		_car.collision_layer=_car_layer
		_car.collision_mask=_car_mask
		_car.velocity=Vector3.ZERO
	_car=null
	carrying_car=false

func car_terminal(port_id:int)->Vector2:
	if not ready_to_sail or port_id<0 or port_id>=2: return Vector2.INF
	return _offset(port_id,-9.0)

func _offset(i:int,along:float)->Vector2:
	var q:Dictionary=_data.ports[i]
	var normal:=Vector2(q.normal[0],q.normal[1])
	return Vector2(q.center[0],q.center[1])-_origin+normal*(along-(13.65+5.0+absf(HINGES[i])))

func _near_car_apron(actor:CharacterBody3D)->int:
	for i in 2:
		var shore_check:=_xz(actor.global_position)
		if shore_check.distance_to(_offset(i,-4.0))<CAR_NEAR or shore_check.distance_to(terminal(i))<7.0: return i
	return -1

func _point(p:Vector2,y:float)->Vector3:
	return Vector3(p.x,y,p.y)

func _ensure_apron(i:int)->void:
	if _aprons[i] or not _ready_on_shore(i): return
	var ground_point:=_offset(i,-9.0)
	var ground_y:=float(_shore_height.call(ground_point))
	if not is_finite(ground_y) or ground_y<float(_data.sea)+.2: return
	var apron:=Node3D.new()
	apron.name="CarFerryApron%d" % i
	add_child(apron)
	_surface(apron,_point(ground_point,ground_y-.035),_point(_offset(i,-4),apron_height),3.9,Color("#767776"),false)
	_surface(apron,_point(_offset(i,-4),apron_height),_point(_offset(i,13.92),apron_height),4.0,Color("#6f7370"),false)
	var axis:=(_offset(i,1.0)-_offset(i,0.0)).normalized()
	var side:=Vector2(axis.y,-axis.x)
	var lengths:=[-9.0,-4.0,13.92]
	var heights:=[ground_y-.035,apron_height,apron_height]
	var verts:=PackedVector3Array()
	for n in range(2):
		var a:=_offset(i,lengths[n])
		var b:=_offset(i,lengths[n+1])
		var al:=_point(a-side*3.9,heights[n])
		var ar:=_point(a+side*3.9,heights[n])
		var bl:=_point(b-side*3.9,heights[n+1])
		var br:=_point(b+side*3.9,heights[n+1])
		verts.append_array(PackedVector3Array([al,ar,br,al,br,bl]))
	var body:=StaticBody3D.new()
	apron.add_child(body)
	var polygon:=ConcavePolygonShape3D.new()
	polygon.set_faces(verts)
	var shape:=CollisionShape3D.new()
	shape.shape=polygon
	body.add_child(shape)
	_aprons[i]=apron

func _install_ramp()->void:
	var sign_dir:=1.0 if port else -1.0
	var hinge:float=HINGES[port]
	var apron_z:=hinge+sign_dir*5.18
	var start:=ship.to_global(Vector3(0,0,hinge))
	var end:=ship.to_global(Vector3(0,apron_height-ship.global_position.y,apron_z))
	_car_ramp=_surface(self,start,end,4.24,Color("#565b58"),false)
	var vertices:=PackedVector3Array()
	var sections:=[
		Vector3(HINGES[0] if port else apron_z,0.0 if port else apron_height-ship.global_position.y,5.65 if port else 4.24),
		Vector3(hinge if not port else 33.0,0.0,4.24 if not port else 5.65),
		Vector3(-42.0 if not port else hinge,0.0,5.65 if not port else 4.24),
		Vector3(HINGES[1] if not port else apron_z,0.0 if not port else apron_height-ship.global_position.y,5.65 if not port else 4.24),
	]
	for i in range(3):
		var e:Vector3=sections[i]
		var f:Vector3=sections[i+1]
		var a:=_car_ramp.to_local(ship.to_global(Vector3(-e.z,e.y,e.x)))
		var b:=_car_ramp.to_local(ship.to_global(Vector3(e.z,e.y,e.x)))
		var c:=_car_ramp.to_local(ship.to_global(Vector3(f.z,f.y,f.x)))
		var d:=_car_ramp.to_local(ship.to_global(Vector3(-f.z,f.y,f.x)))
		vertices.append_array(PackedVector3Array([a,b,c,a,c,d]))
	var polygon:=ConcavePolygonShape3D.new()
	polygon.set_faces(vertices)
	var shape:=CollisionShape3D.new()
	shape.shape=polygon
	_car_ramp.add_child(shape)
	_moving_deck.set_deferred("disabled",true)
	_ramp_port=port
	_car_rails[port].set_deferred("disabled",true)

func _remove_ramp()->void:
	if is_instance_valid(_car_ramp): _car_ramp.queue_free()
	if _ramp_port>=0:
		_car_rails[_ramp_port].set_deferred("disabled",false)
		_moving_deck.set_deferred("disabled",false)
	_car_ramp=null
	_ramp_port=-1

func _surface(parent:Node3D,a:Vector3,b:Vector3,half_width:float,color:Color,collidable:=true)->StaticBody3D:
	var deck:=StaticBody3D.new()
	parent.add_child(deck)
	var longitudinal:=(b-a).normalized()
	var lateral:=Vector3.UP.cross(longitudinal).normalized()
	var upward:=longitudinal.cross(lateral).normalized()
	var depth:=.16
	deck.global_transform=Transform3D(Basis(lateral,upward,longitudinal),(a+b)*.5-upward*(depth*.5))
	var size:=Vector3(2*half_width,depth,a.distance_to(b))
	if collidable: _top_surface(deck,half_width,size.z,Vector3.UP*(depth*.5))
	var surface:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	surface.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=.85
	surface.material_override=mat
	deck.add_child(surface)
	return deck

func _top_surface(body:CollisionObject3D,w:float,length:float,center:Vector3)->CollisionShape3D:
	var half:=length*.5
	var a:=Vector3(-w,0,-half)
	var b:=Vector3(w,0,-half)
	var c:=Vector3(w,0,half)
	var d:=Vector3(-w,0,half)
	var polygon:=ConcavePolygonShape3D.new()
	polygon.set_faces(PackedVector3Array([a,b,c,a,c,d]))
	var shape:=CollisionShape3D.new()
	shape.shape=polygon
	shape.position=center
	body.add_child(shape)
	return shape
