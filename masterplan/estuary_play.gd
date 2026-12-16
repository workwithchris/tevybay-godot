extends "res://sunport.gd"
## Masterplan step 2: Civic → Sunport → Palm on the estuary geography, driven by
## the shipping player, sedan and ferry code. The main scene and its saves are untouched.

const Layout:=preload("res://masterplan/estuary_layout.gd")
const Blockout:=preload("res://masterplan/estuary_blockout.gd")
## Food Row and Working Quay, the two stops of the original `sunport/delivery` job.
const FOOD_ROW:=Vector2(327,452)
const WORKING_QUAY:=Vector2(345.5,477)
const SPAWN:=Vector2(284,380)
## Ship centre sits this far seaward of the berth shoreline, in metres.
const BERTH_OFFSET:=60.0

var terrain:Node3D
var town:Node3D
var activities:Node3D
var grass:Node3D

func world_xz(p:Vector2)->Vector2:
	return (p-Layout.ORIGIN)*Layout.SCALE

func _ready()->void:
	var home:=world_xz(SPAWN)
	var food:=world_xz(FOOD_ROW)
	var quay:=world_xz(WORKING_QUAY)
	map={
		"sea":0.0,"origin":[0,0],"bounds":[0,0,2,2],"step":2,"kinds":[3],"docks":[],
		"car":"res://assets/family-sedan.glb","player":"res://assets/astronaut.glb",
		"spawn":[home.x,home.y],"finish":[food.x,food.y],
		"pois":[["Food Row",food.x,food.y],["Working Quay",quay.x,quay.y]],
	}
	for pair in [["ahead",KEY_W],["reverse",KEY_S],["left",KEY_A],["right",KEY_D],["interact",KEY_F],["brake",KEY_SPACE],["reset_position",KEY_R],["change_view",KEY_V],["atlas",-1],["job",KEY_J],["weather",KEY_N],["night",KEY_T],["perf",KEY_P],["settings",KEY_G],["sprint",KEY_SHIFT],["descend",KEY_CTRL],["unlock",KEY_ESCAPE]]:
		if not InputMap.has_action(pair[0]):InputMap.add_action(pair[0])
		if pair[1]<0:continue
		var event:=InputEventKey.new()
		event.physical_keycode=pair[1]
		if not InputMap.action_has_event(pair[0],event):InputMap.action_add_event(pair[0],event)
	lighting()
	terrain=Blockout.new()
	terrain.name="EstuaryGeography"
	terrain.play_mode=true
	add_child(terrain)
	for body:StaticBody3D in terrain.find_children("*","StaticBody3D",true,false):
		body.collision_layer=3
	build_sea()
	build_building_collision()
	sedan=actor(Vector3(1.88,1.15,4.46),false)
	family_sedan=sedan
	sedan_home=Vector3(home.x,terrain.ground(SPAWN)+.35,home.y)
	sedan.position=sedan_home
	sedan.rotation.y=-PI/2
	sedan_visual=put_model(sedan,map.car)
	activate_car(sedan)
	weather=preload("res://world_weather.gd").new()
	add_child(weather)
	weather.initialize(world_env,sunlight,sedan)
	art=preload("res://masterplan/estuary_art.gd").new()
	add_child(art)
	art.setup(self,sea_view)
	town=preload("res://masterplan/estuary_town.gd").new()
	town.name="CivicSunportPalm"
	add_child(town)
	town.setup(self,terrain,art)
	build_pads()
	if not "--no-grass" in OS.get_cmdline_user_args():
		grass=preload("res://masterplan/estuary_grass.gd").new()
		grass.name="Grass"
		add_child(grass)
		grass.setup(self)
	if DisplayServer.get_name()!="headless":
		sounds=preload("res://soundscape.gd").new()
		add_child(sounds)
	player=actor(Vector3(.65,1.75,.65),true)
	player.position=sedan_home+Vector3(0,.10,-3.2)
	player.rotation.y=player_yaw
	var person:=put_model(player,map.player)
	var anims:=person.find_children("*","AnimationPlayer",true,false)
	if not anims.is_empty():clips=anims[0]
	active_marker=Label3D.new()
	active_marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	active_marker.font_size=29
	active_marker.outline_size=10
	active_marker.modulate=Color("#a5ffdd")
	active_marker.hide()
	add_child(active_marker)
	ferry=preload("res://tevy_ferry.gd").new()
	add_child(ferry)
	ferry.route_override=ferry_route()
	if not ferry.configure(Vector2.ZERO,Callable(self,"shore_height"),func(_p:Vector2)->bool:return true):
		push_error("Masterplan ferry failed to configure")
		ferry.queue_free()
		ferry=null
	camera=Camera3D.new()
	camera.fov=64
	camera.far=4200
	add_child(camera)
	update_camera(1.0)
	hud()
	var args:=OS.get_cmdline_user_args()
	var testing:="--play-qa" in args or "--play-capture" in args
	progress_path="user://tevy_masterplan_qa.cfg" if testing else "user://tevy_masterplan_progress.cfg"
	job=0 if testing else load_delivery_state()
	update_starter_panel(0.0)
	activities=preload("res://masterplan/estuary_activities.gd").new()
	activities.name="Activities"
	add_child(activities)
	activities.setup(self)
	# Pinecrest Descent on the estuary route; its own save, so main-game bests are untouched.
	descent=preload("res://pinecrest_descent.gd").new()
	descent.data_path="res://masterplan/data/pinecrest-descent.json"
	descent.save_path="" if testing else "user://masterplan_pinecrest_descent.cfg"
	add_child(descent)
	if descent.configure(Vector2.ZERO,Callable(self,"height_at"),func()->bool:return true):
		descent.notice.connect(func(message:String):atlas_notice=message)
		descent.place_at_grid.connect(place_descent_car)
	else:
		push_error("Masterplan descent failed to configure")
		descent.queue_free()
		descent=null
	if testing:
		var qa:Node=load("res://tests/masterplan_play_live.gd").new()
		add_child(qa)
		qa.run.call_deferred(self)
	elif "--fps-probe" in args:
		var probe:Node=load("res://tests/masterplan_fps.gd").new()
		add_child(probe)
		probe.run.call_deferred(self)

func ferry_route()->Dictionary:
	var ports:Array=[]
	var centers:Array[Vector2]=[]
	var normals:Array[Vector2]=[]
	for berth in Layout.BERTHS:
		var shore:=world_xz(berth[1])
		var normal:Vector2=(berth[2] as Vector2).normalized()
		var center:=shore+normal*BERTH_OFFSET
		var arrival:=shore-normal*15.0
		centers.append(center)
		normals.append(normal)
		ports.append({"name":berth[0],"arrival":[arrival.x,arrival.y],"center":[center.x,center.y],"normal":[normal.x,normal.y]})
	var reach:=centers[0].distance_to(centers[1])*.38
	var a:=centers[0]
	var b:=centers[0]+normals[0]*reach
	var c:=centers[1]+normals[1]*reach
	var d:=centers[1]
	var samples:Array=[]
	var metres:=0.0
	var previous:=a
	for i in 257:
		var t:=float(i)/256.0
		var p:=a.bezier_interpolate(b,c,d,t)
		var heading:=a.bezier_derivative(b,c,d,t)
		samples.append([p.x,p.y,atan2(heading.x,heading.y)])
		metres+=p.distance_to(previous)
		previous=p
	return {"ports":ports,"samples":samples,"sea":0.0,"metres":metres,"seconds":42.0,"deck":2.6,"rawDeck":2.6,"apron":1.765,"rampAngle":1.77}

func build_sea()->void:
	sea_view=MeshInstance3D.new()
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(9000,9000)
	sea_view.mesh=mesh
	var surface:=ShaderMaterial.new()
	surface.shader=preload("res://tide.gdshader")
	sea_view.material_override=surface
	sea_view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea_view)

func build_pads()->void:
	for pad in Layout.PADS:
		var disc:=CylinderMesh.new()
		disc.top_radius=float(pad[2])*Layout.SCALE
		disc.bottom_radius=disc.top_radius
		disc.height=.30
		disc.radial_segments=48
		var square:bool=pad[0] in ["Civic square","Palm turning circle","Basantapur court","North Ridge lookout"]
		if square:
			var finish:=(load("res://world/sidewalk.tres") as StandardMaterial3D).duplicate() as StandardMaterial3D
			finish.uv1_triplanar=true
			finish.uv1_world_triplanar=true
			finish.uv1_scale=Vector3.ONE*.5
			disc.material=finish
		else:
			var tarmac:=ShaderMaterial.new()
			tarmac.shader=preload("res://masterplan/estuary_road.gdshader")
			tarmac.set_shader_parameter("albedo_tex",preload("res://assets/hd/asphalt-color.png"))
			tarmac.set_shader_parameter("normal_tex",preload("res://assets/hd/asphalt-normal.png"))
			tarmac.set_shader_parameter("orm_tex",preload("res://assets/hd/asphalt-orm.png"))
			tarmac.set_shader_parameter("world_space",true)
			disc.material=tarmac
		# Visual only: the terrain underneath is already level and carries the collision.
		var body:=Node3D.new()
		body.name=String(pad[0]).to_pascal_case()
		var at:=world_xz(pad[1])
		body.position=Vector3(at.x,float(pad[3])-.04,at.y)
		var view_mesh:=MeshInstance3D.new()
		view_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view_mesh.mesh=disc
		body.add_child(view_mesh)
		# A low stone kerb round the edge.
		var kerb:=MeshInstance3D.new()
		var ring:=TorusMesh.new()
		ring.inner_radius=disc.top_radius-.05
		ring.outer_radius=disc.top_radius+.35
		ring.rings=96
		ring.ring_segments=8
		kerb.mesh=ring
		kerb.scale=Vector3(1,.45,1)
		kerb.position.y=.08
		kerb.material_override=town.stone if town else null
		body.add_child(kerb)
		add_child(body)

func build_building_collision()->void:
	for item:MeshInstance3D in terrain.find_children("*","MeshInstance3D",true,false):
		if item.get_parent()==terrain or not item.is_visible_in_tree():continue
		var ancestor:Node=item
		while ancestor.get_parent()!=terrain:ancestor=ancestor.get_parent()
		if ancestor==terrain.markers:continue
		item.create_trimesh_collision()

func height_at(x:float,z:float)->float:
	var hit:=floor_ray(Vector2(x,z))
	return hit if is_finite(hit) else 0.0

func shore_height(p:Vector2)->float:
	var hit:=floor_ray(p)
	return -2.0 if not is_finite(hit) else hit

# Old-geography activities have no sites here yet (masterplan step 4).
func can_use_last_light()->bool:
	return false

func on_dry_foot()->bool:
	return false

func water_at(p:Vector2)->bool:
	return terrain.ground(p/Layout.SCALE+Layout.ORIGIN)<0.0

func island_name(where:Vector3)->String:
	var p:=Vector2(where.x,where.z)/Layout.SCALE+Layout.ORIGIN
	var best:="ESTUARY"
	var nearest:=INF
	for place in Layout.PLACES:
		var d:float=p.distance_to(place[1])
		if d<nearest:
			nearest=d
			best=String(place[0]).to_upper()
	return "TEVY BAY   /   "+best

func place_descent_car(p:Vector3,yaw:float)->void:
	if not entered:return
	sedan.position=p+Vector3.UP*.09
	sedan.rotation.y=yaw
	sedan.velocity=Vector3.ZERO
	speed=0
	planar=Vector3.ZERO
	steering=0
