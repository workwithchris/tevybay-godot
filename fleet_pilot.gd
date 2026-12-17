extends RefCounted
## One authored ride per lot, requested only when approaching that lot.
const SITES:={
	"estate-car":[74.5,-33.333,0.0,"sedan","Civic Boulevard south"],
	"kei-van":[-54.5,-20.8335,0.0,"kei","Sunport west of Food Row"],
	"offroad-4x4":[-69.017,-790.951,2.014883,"suv","Pinecrest lower approach"],
	"classic-coupe":[137.835,-271.253,-.897275,"coupe","Downtown"],
}
const LOAD_DISTANCE:=105.0
const MOUNT_DISTANCE:=78.0
const RETIRE_DISTANCE:=155.0

var specs:Dictionary={}
var bodies:Dictionary={}
var pending:Dictionary={}
var age:float=0.0
var mount_counts:Dictionary={}
var resume_counts:Dictionary={}
var sleepers:Dictionary={}
var reuse_estate:bool="--fleet-estate-reuse-qa" in OS.get_cmdline_user_args()

func sleep(slug:String,body:CharacterBody3D)->void:
	sleepers[slug]=[body,body.collision_layer,body.collision_mask]
	body.hide()
	body.collision_layer=0
	body.collision_mask=0
	body.velocity=Vector3.ZERO

func reappear(game:Node3D,slug:String,pose:Vector3)->bool:
	if not sleepers.has(slug):return false
	var row:Array=sleepers[slug]
	var body:CharacterBody3D=row[0]
	sleepers.erase(slug)
	if not is_instance_valid(body):return false
	body.collision_layer=row[1]
	body.collision_mask=row[2]
	body.show()
	bodies[slug]=body
	if not game.land_vehicles.has(body):game.land_vehicles.append(body)
	if game.native_graphics and game.native_graphics.vehicle_finish:game.native_graphics.vehicle_finish.attach_vehicle(body)
	resume_counts[slug]=int(resume_counts.get(slug,0))+1
	if absf(body.position.y-pose.y)>.38:
		body.position.y=pose.y-.078
		game.ground_vehicle_visual(body,1.0)
	return true

func setup()->void:
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/fleet-pilot-assets.json"))
	if raw is Dictionary:specs=raw.get("vehicles",{})

func tick(game:Node3D,focus:Vector3,dt:float)->void:
	age+=dt
	if age<.20:return
	age=0.0
	var here:=Vector2(focus.x,focus.z)
	for slug:String in SITES:
		if not specs.has(slug):continue
		var site:Array=SITES[slug]
		var ground:=Vector2(site[0],site[1])
		var metres:=here.distance_to(ground)
		var existing:CharacterBody3D=bodies.get(slug)
		if is_instance_valid(existing):
			# Do not remove a car the player moved or is still using.
			if metres>RETIRE_DISTANCE and existing!=game.sedan and not existing.get_meta("fleet_taken",false):
				game.land_vehicles.erase(existing)
				bodies.erase(slug)
				if reuse_estate and slug=="estate-car":sleep(slug,existing)
				else:existing.queue_free()
			continue
		var cached:=sleepers.has(slug)
		var asset:="res://assets/fleet/"+slug+".glb"
		if not cached and metres<LOAD_DISTANCE and not pending.has(slug):
			pending[slug]=ResourceLoader.load_threaded_request(asset,"PackedScene")==OK
		if not cached:
			if not pending.get(slug,false):continue
			var status:=ResourceLoader.load_threaded_get_status(asset)
			if status==ResourceLoader.THREAD_LOAD_FAILED:
				pending[slug]=false
				continue
			if status!=ResourceLoader.THREAD_LOAD_LOADED:continue
		var spec:Dictionary=specs[slug]
		var size:Array=spec.dims
		var dims:=Vector3(size[0],size[1],size[2])
		var pose:=Vector3(ground.x,0,ground.y)
		# A request finished after the player left. Drain it instead of
		# keeping a distant scene resource alive through the request.
		if metres>=MOUNT_DISTANCE:
			if metres>=LOAD_DISTANCE and not cached:
				ResourceLoader.load_threaded_get(asset)
				pending.erase(slug)
			continue
		if not game.stream.ready_at(pose):continue
		pose.y=game.floor_ray(ground)
		if not pose.is_finite() or pose.y<float(game.map.sea)+.30 or game.water_at(ground):continue
		var shape:=BoxShape3D.new()
		shape.size=dims+Vector3(.55,.10,.55)
		var check:=PhysicsShapeQueryParameters3D.new()
		check.shape=shape
		check.transform=Transform3D(Basis(Vector3.UP,site[2]),pose+Vector3.UP*(dims.y*.5+.16))
		check.collision_mask=1
		if not game.get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():continue
		if cached and reappear(game,slug,pose):return
		if cached:continue
		var packed:=ResourceLoader.load_threaded_get(asset) as PackedScene
		pending.erase(slug)
		if packed==null:
			pending[slug]=false
			continue
		var body:CharacterBody3D=game.spawn_land_vehicle("fleet-"+slug,asset,dims,site[3],packed)
		body.position=pose-Vector3.UP*.078
		body.rotation.y=site[2]
		body.set_meta("garage_model",slug)
		body.set_meta("fleet_name",spec.name)
		bodies[slug]=body
		mount_counts[slug]=int(mount_counts.get(slug,0))+1
		game.ground_vehicle_visual(body,1.0)
		return

func boarding_name(game:Node3D)->String:
	for ride:CharacterBody3D in bodies.values():
		if not is_instance_valid(ride):continue
		if game.player.position.distance_squared_to(ride.position)<4.2*4.2 and game.can_enter_land_car(ride):
			return str(ride.get_meta("fleet_name"))
	return ""

func waiting_for_nearby(focus:Vector3)->bool:
	var here:=Vector2(focus.x,focus.z)
	for slug:String in SITES:
		var site:Array=SITES[slug]
		if specs.has(slug) and not bodies.has(slug) and pending.get(slug,true):
			if here.distance_to(Vector2(site[0],site[1]))<MOUNT_DISTANCE:return true
	return false
