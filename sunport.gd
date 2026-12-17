extends Node3D

var map: Dictionary
var world_data:Dictionary={}
var streamed:=false
var stream:Node3D
var coast:Array[PackedVector2Array]=[]
var marine:Node3D
var harbour_boat:Node3D
var courier_boat:Node3D
var flight:Node3D
var coast_mission:Node3D
var last_light=preload("res://saltwick_last_light.gd").new()
var iron_recovery=preload("res://ironhaven_recovery.gd").new()
var iron_cargo:Node3D
var iron_pallet:Node3D
var iron_delivered:Node3D
var iron_carried:Node3D
var garage=preload("res://pinecrest_garage.gd").new()
var garage_pin:=Vector2(INF,INF)
var descent:Node3D
var active_marker:Label3D
var descent_weather_saved:=-1
var descent_hour_saved:=-1.0
var descent_night_saved:=false
var quarry_truck:CharacterBody3D
var family_sedan:CharacterBody3D
var north_specs:Dictionary={}
var courier_failed:=false
var ferry:Node3D
var fleet:RefCounted
var mobility_qa:=false
var mobility_bikes:Node3D
var mobility_water:Node3D
var mobility_plane:Node3D
var traffic:Node3D
var people:Node3D
var weather:Node3D
var art:Node
var sea_view:MeshInstance3D
var coastal_graphics:=false
var civic_water:Node3D
var dock_wood:Material
var harbour_material_wet:=-1.0
var sunport_tidewalk:Node3D
var marina_forecourt:Node3D
var sounds:Node
var stamina:=1.0
var surge:=false
var world_env:Environment
var sunlight:DirectionalLight3D
var travelling:=false
var warming:=false
var warm_ms:=0.0
var atlas_notice:=""
var nav:RefCounted
var nav_extra:Array=[]
var player: CharacterBody3D
var sedan: CharacterBody3D
var sedan_home: Vector3
var camera: Camera3D
var label: Label
var perf:Label
var show_perf:=false
var fps_age:=0.0
var hint: Label
var entered := false
var parked := false
var speed := 0.0
var steering := 0.0
var planar := Vector3.ZERO
var sedan_visual: Node3D
var atlas: Control
var game_hud:Control
var pause_menu:Control
var hud_map:Control
var destination := -1
var job := 0
const VehicleGround:=preload("res://vehicle_ground.gd")
var wheel_spin := 0.0
var parked_settle_age:=0.0
var land_vehicles: Array[CharacterBody3D]=[]
var collision_cooldown:=0.0

const LAND_HANDLING := {
	"sedan":{"max_speed":19.0,"reverse":5.0,"accel":15.5,"brake":28.0,"coast":5.4,"max_steer":.47,"fast_steer":.21,"steer_rate":2.7,"wheelbase":2.7,"grip":8.5,"brake_grip":13.0},
	"pickup":{"max_speed":19.0,"reverse":5.0,"accel":15.5,"brake":28.0,"coast":5.4,"max_steer":.47,"fast_steer":.23,"steer_rate":2.7,"wheelbase":2.9,"grip":8.2,"brake_grip":12.5},
	"hatchback":{"max_speed":18.5,"reverse":5.0,"accel":16.0,"brake":29.0,"coast":5.5,"max_steer":.50,"fast_steer":.23,"steer_rate":2.9,"wheelbase":2.45,"grip":8.8,"brake_grip":13.5},
	"taxi":{"max_speed":18.5,"reverse":5.0,"accel":15.0,"brake":28.0,"coast":5.4,"max_steer":.48,"fast_steer":.22,"steer_rate":2.8,"wheelbase":2.75,"grip":8.5,"brake_grip":13.0},
	"van":{"max_speed":15.5,"reverse":4.2,"accel":12.0,"brake":25.0,"coast":4.8,"max_steer":.49,"fast_steer":.24,"steer_rate":2.3,"wheelbase":3.35,"grip":7.8,"brake_grip":11.5},
	"suv":{"max_speed":18.0,"reverse":4.8,"accel":14.5,"brake":27.0,"coast":5.2,"max_steer":.47,"fast_steer":.22,"steer_rate":2.6,"wheelbase":2.8,"grip":8.3,"brake_grip":12.2},
	"kei":{"max_speed":15.3,"reverse":4.2,"accel":12.0,"brake":25.0,"coast":5.0,"max_steer":.49,"fast_steer":.21,"steer_rate":2.7,"wheelbase":2.37,"grip":8.1,"brake_grip":12.0},
	"coupe":{"max_speed":20.0,"reverse":4.8,"accel":17.0,"brake":28.0,"coast":5.2,"max_steer":.45,"fast_steer":.20,"steer_rate":2.6,"wheelbase":2.74,"grip":8.2,"brake_grip":12.6},
	"bus":{"max_speed":13.5,"reverse":3.6,"accel":9.0,"brake":23.0,"coast":4.2,"max_steer":.54,"fast_steer":.26,"steer_rate":2.0,"wheelbase":4.1,"grip":7.0,"brake_grip":10.5},
}
var progress_path := "user://tevy_godot_progress.cfg"
var settings:PanelContainer
var native_graphics:RefCounted
var photo_mode:Node
var cab_camera:RefCounted
var human_preview:RefCounted
var trace_tick:Dictionary={}
var trace_start_usec:=0
var trace_mark_usec:=0
var trace_subsystems:bool="--pace-subsystems" in OS.get_cmdline_user_args()

func pace_mark(key:String)->void:
	if not trace_subsystems:return
	var mark:=Time.get_ticks_usec()
	trace_tick[key]=float(mark-trace_mark_usec)/1000.0
	trace_mark_usec=mark
var starter_panel:PanelContainer
var starter_heading:Label
var starter_detail:Label
var starter_complete_seconds:=0.0
var player_yaw := -PI / 2.0
var cam_orbit := 0.0
var close_camera := false
var total_models := 0
var clips: AnimationPlayer

func _ready() -> void:
	var boot_args:=OS.get_cmdline_user_args()
	mobility_qa=("--fleet-mobility-qa" in boot_args or "--qa-twowheel" in boot_args or "--qa-fleet-plane" in boot_args or "--qa-fleet-water" in boot_args)
	iron_recovery.configure("/tmp/tevy-ironhaven-%d.cfg" % OS.get_process_id() if (mobility_qa or "--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://ironhaven_freight_recovery.cfg")
	last_light.configure("/tmp/tevy-last-light-%d.cfg" % OS.get_process_id() if (mobility_qa or "--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://saltwick_last_light.cfg")
	garage.load_profile("/tmp/tevy-garage-%d.cfg" % OS.get_process_id() if (mobility_qa or "--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://pinecrest_garage.cfg")
	map = JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport.json"))
	streamed=not ("--pilot" in OS.get_cmdline_user_args()) and ResourceLoader.exists("res://world/sectors/0_-1.scn")
	if streamed:
		world_data=JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
		for row in world_data.shores:
			var poly:=PackedVector2Array()
			for p in row[1]:
				poly.append(Vector2(p[0],p[1]))
			coast.append(poly)
	for pair in [["ahead",KEY_W],["reverse",KEY_S],["left",KEY_A],["right",KEY_D],["interact",KEY_F],["brake",KEY_SPACE],["reset_position",KEY_R],["change_view",KEY_V],["atlas",KEY_M],["job",KEY_J],["weather",KEY_N],["night",KEY_T],["perf",KEY_P],["settings",KEY_G],["sprint",KEY_SHIFT],["descend",KEY_CTRL],["unlock",KEY_ESCAPE]]:
		var event := InputEventKey.new()
		event.physical_keycode = pair[1]
		if not InputMap.has_action(pair[0]):InputMap.add_action(pair[0])
		if not InputMap.action_has_event(pair[0],event):InputMap.action_add_event(pair[0],event)
	lighting()
	if streamed:
		stream=preload("res://world_stream.gd").new()
		add_child(stream)
		stream.configure(world_data,float(map.sea))
		stream.prime(Vector3(map.spawn[0],0,map.spawn[1]))
		nav=preload("res://road_nav.gd").new()
		nav.setup()
		build_bridges()
		build_saltwick_deck()
		var options:=OS.get_cmdline_user_args()
		if not ("--corridor-original" in options or "--city-original" in options):
			var sidewalk:=preload("res://sunport_civic_curbs.gd").new()
			sidewalk.name="SunportCivicCurbs"
			add_child(sidewalk)
			sidewalk.setup()
	else:
		ground()
		for p in map.placements:
			prop(p)
	var graphics_args:=OS.get_cmdline_user_args()
	coastal_graphics=streamed and not ("--classic-graphics" in graphics_args) and ("--art-candidate" in graphics_args or RenderingServer.get_current_rendering_method() in ["mobile","forward_plus"])
	harbour()
	sedan = actor(Vector3(1.88,1.15,4.46),false)
	family_sedan=sedan
	sedan_home = Vector3(map.spawn[0],height_at(map.spawn[0],map.spawn[1])+.1,map.spawn[1])
	sedan.position = sedan_home
	sedan.rotation.y = -PI/2
	sedan_visual=put_model(sedan,map.car)
	register_land_vehicle(sedan,"sunport-sedan",map.car,Vector3(2.1,1.445,4.906),"sedan")
	activate_car(sedan)
	weather=preload("res://world_weather.gd").new()
	add_child(weather)
	weather.initialize(world_env,sunlight,sedan)
	if coastal_graphics and RenderingServer.get_current_rendering_method()=="forward_plus" and not "--visual-pilot-original" in graphics_args:
		civic_water=preload("res://civic_street_water.gd").new()
		civic_water.name="CivicStreetWater"
		add_child(civic_water)
		civic_water.setup()
	if coastal_graphics:
		art=preload("res://visual_direction.gd").new()
		add_child(art)
		art.setup(self,sea_view)
		if RenderingServer.get_current_rendering_method()=="forward_plus":
			native_graphics=preload("res://native_graphics.gd").new()
			native_graphics.setup(self)
	if DisplayServer.get_name()!="headless" and not ("--smoke" in OS.get_cmdline_user_args()):
		sounds=preload("res://soundscape.gd").new()
		add_child(sounds)
	player = actor(Vector3(.65,1.75,.65),true)
	player.position = sedan_home + Vector3(0,.10,-3.2)
	player.rotation.y = player_yaw
	var person := put_model(player,map.player)
	if "--qa-graphics" in graphics_args and "--graphics-human-qa" in graphics_args:
		human_preview=preload("res://graphics_human_preview.gd").new()
		if not human_preview.configure(player,person):human_preview=null
	if streamed and ResourceLoader.exists("res://marine.gd"):
		var layer:Script=load("res://marine.gd")
		marine=layer.new()
		add_child(marine)
		var start:=Vector3(3.10,float(map.sea),23.0)
		if not marine.configure(float(map.sea),Callable(self,"water_at"),Callable(self,"shore_height"),start,0.0):
			marine.queue_free()
			marine=null
		if marine and streamed and not "--shore-original" in boot_args:
			build_quay_ladder()

		elif marine.has_method("set_swimmer_visual"):
			marine.set_swimmer_visual(person)
		harbour_boat=marine
	if streamed and ResourceLoader.exists("res://north_coast_run.gd"):
		var mission:Script=load("res://north_coast_run.gd")
		if mission and mission.can_instantiate():
			coast_mission=mission.new()
			add_child(coast_mission)
			if mobility_qa or "--smoke" in boot_args or "--profile-sunport" in boot_args or "--qa-north" in boot_args:coast_mission.save_path=""
			coast_mission.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"height_at"),["boat","helicopter"])
			var bay:Dictionary=coast_mission.site("garage")
			if bay.has("position"):garage_pin=Vector2(bay.position.x,bay.position.z)
			for key in ["land","boat","helicopter"]:north_specs[key]=coast_mission.ride(key)
			coast_mission.notice.connect(func(message:String):atlas_notice=message)
			coast_mission.reset_ride.connect(reset_mission_ride)
			coast_mission.paid.connect(func(award:int, unlock:bool):atlas_notice="Delivered · $%d%s" % [award," · Pinecrest Garage unlocked" if unlock else ""])
	if streamed and ResourceLoader.exists("res://pinecrest_descent.gd"):
		var challenge:Script=load("res://pinecrest_descent.gd")
		if challenge and challenge.can_instantiate():
			descent=challenge.new()
			add_child(descent)
			if mobility_qa or "--smoke" in boot_args or "--qa-north" in boot_args or "--profile-sunport" in boot_args:descent.save_path=""
			descent.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"height_at"),func()->bool:return coast_mission!=null and coast_mission.garage_unlocked)
			descent.notice.connect(func(message:String):atlas_notice=message)
			descent.place_at_grid.connect(place_descent_car)
	active_marker=Label3D.new()
	active_marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	active_marker.pixel_size=.013
	active_marker.font_size=29
	active_marker.outline_size=10
	active_marker.modulate=Color("#a5ffdd")
	active_marker.hide()
	add_child(active_marker)
	if streamed and ResourceLoader.exists("res://tevy_ferry.gd"):
		var ferry_script:Script=load("res://tevy_ferry.gd")
		if ferry_script and ferry_script.can_instantiate():
			ferry=ferry_script.new()
			add_child(ferry)
			if not ferry.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"shore_height"),Callable(self,"ferry_arrival_ready")):
				ferry.queue_free()
				ferry=null
	if streamed and ResourceLoader.exists("res://ambient_traffic.gd") and not ("--smoke" in OS.get_cmdline_user_args()):
		var script:Script=load("res://ambient_traffic.gd")
		traffic=script.new()
		add_child(traffic)
		traffic.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"road_height"))
		# A/B switch for performance runs: no tyre-contact rays anywhere.
		if "--wheel-contact-off" in OS.get_cmdline_user_args():traffic.contact_distance=0.0
		if marina_forecourt:traffic.pedestrian_crossing=marina_forecourt.CROSSING
	if streamed and ResourceLoader.exists("res://ambient_people.gd") and not ("--smoke" in OS.get_cmdline_user_args()):
		var script:Script=load("res://ambient_people.gd")
		if script and script.can_instantiate():
			people=script.new()
			add_child(people)
			people.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"road_height"))


	if streamed and not "--fleet-disabled" in boot_args:
		fleet=preload("res://fleet_pilot.gd").new()
		fleet.setup()
	if streamed and mobility_qa:
		var all:bool="--fleet-mobility-qa" in boot_args
		if all or "--qa-twowheel" in boot_args:
			mobility_bikes=load_mobility_module("res://twowheel.gd","configure")
		if all or "--qa-fleet-water" in boot_args:
			mobility_water=load_mobility_module("res://fleet_water.gd","setup")
		if all or "--qa-fleet-plane" in boot_args:
			mobility_plane=load_mobility_module("res://fleet_plane.gd","setup")
	var anims := person.find_children("*","AnimationPlayer",true,false)
	if not anims.is_empty():
		clips = anims[0]
	camera = Camera3D.new()
	camera.fov = 64
	camera.far = 545
	add_child(camera)
	update_camera(1.0)
	hud()
	if streamed and not "--photo-disabled" in graphics_args:
		photo_mode=preload("res://graphics_photo_mode.gd").new()
		add_child(photo_mode)
		photo_mode.setup(self)
	if streamed and DisplayServer.get_name()!="headless" and not "--no-prewarm" in OS.get_cmdline_user_args():
		warming=true
		warm_renderer.call_deferred()
	if mobility_qa or "--qa-first-job" in boot_args or "--qa-standalone" in boot_args:
		progress_path="/tmp/tevy-first-job-%d.cfg" % OS.get_process_id()
	if "--smoke" in OS.get_cmdline_user_args():
		progress_path="user://tevy_godot_smoke_progress.cfg"
	else:
		job=load_delivery_state()
		if job==1:
			destination=job
			atlas.focus_site=destination
	update_starter_panel(0.0)
	if "--smoke" in OS.get_cmdline_user_args():
		smoke()
	elif "--qa-standalone" in OS.get_cmdline_user_args():
		check_standalone.call_deferred()

func check_standalone()->void:
	var ticks:=0
	while ticks<480:
		await get_tree().physics_frame
		ticks+=1
		if not warming and stream!=null and stream.active.size()>=5 and player.is_on_floor() and traffic!=null and not traffic.active.is_empty():break
	var ready:bool=streamed and ticks<480 and world_data.shores.size()>=6 and marine!=null and marine.marine_ready and ferry!=null and ferry.ready_to_sail and people!=null and coast_mission!=null and descent!=null and atlas!=null and nav!=null
	if ready and "--qa-map-pass" in OS.get_cmdline_user_args():
		# Validate the exported scenes/resources rather than the checkout alone.
		await visit_region(["Ironhaven QA",iron_recovery.FREIGHT.x,iron_recovery.FREIGHT.y])
		for i in 10:await get_tree().physics_frame
		var road_sector:Node3D=stream.active.get(stream.tile(player.position))
		var ground:float=floor_ray(iron_recovery.HANDOVER)
		ready=road_sector!=null and road_sector.has_node("ironhaven-freight") and player.is_on_floor() and is_finite(ground) and ResourceLoader.exists("res://assets/pine-supply-crate.glb")
		var crest_manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-crestview-frontage-patch.json"))
		if crest_manifest is Dictionary:
			for name in crest_manifest:
				ready=ready and ResourceLoader.exists("res://world/city_sectors/"+String(name)+".scn")
		else:ready=false
		if ready:print("MAC MAP PASS: Ironhaven freight yard, new Crestview sectors and shore data in standalone bundle")
	if ready and "--qa-ridge-green" in OS.get_cmdline_user_args():
		await visit_region(["Pinecrest Ridge Green QA",-28.5,-1151.3])
		for i in 10:await get_tree().physics_frame
		var valley:Node3D=stream.active.get(Vector2i(-1,-12))
		ready=valley!=null and valley.has_node("pinecrest-green-path") and valley.has_node("pinecrest-green-court") and player.is_on_floor()
		if ready:print("MAC RIDGE GREEN PASS: packed village court, public walk and dry arrival")
	if ready and "--qa-tidewalk" in OS.get_cmdline_user_args():
		var outlook:=Vector2(47.5,20.15)
		await visit_region(["Sunport Tidewalk QA",outlook.x,outlook.y])
		for i in 10:await get_tree().physics_frame
		ready=sunport_tidewalk!=null and sunport_tidewalk.decks==2 and atlas.local_walks.size()==6 and player.is_on_floor() and Vector2(player.position.x,player.position.z).distance_to(outlook)<.4
		if ready:print("MAC TIDEWALK PASS: public deck, dry arrival and waterfront atlas routes verified")
	if ready and "--qa-settings-panel" in OS.get_cmdline_user_args():
		Input.action_press("settings")
		for i in 2: await get_tree().physics_frame
		Input.action_release("settings")
		ready=settings.visible
	if ready:
		print("MAC PACKAGE PASS: %d loaded sectors, %d vehicle routes, six islands, player on ground, jobs, ferry and boat ready" % [stream.active.size(),traffic.drivers.size()])
		if DisplayServer.get_name()!="headless":
			for i in 20:await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var capture:=OS.get_environment("TEVY_PACKAGE_QA_FRAME")
			if not capture.is_empty():get_viewport().get_texture().get_image().save_jpg(capture,.91)
	else:
		push_error("MAC PACKAGE FAIL: startup world, simulation or HUD not ready")
	get_tree().quit(0 if ready else 2)

func mat(col: Color, texture: String = "", tile := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = .88
	if not texture.is_empty():
		m.albedo_texture = load(texture)
		m.uv1_scale = Vector3(tile,tile,1)
	return m

func lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#345e8b")
	sky_mat.sky_horizon_color = Color("#c9dae5")
	sky_mat.ground_horizon_color = Color("#aec3cd")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	world_env=env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c6ddf5")
	env.ambient_light_energy = .72
	env.fog_enabled = true
	env.fog_light_color = Color("#acbfca")
	env.fog_density = .0025
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sunlight=sun
	sun.rotation_degrees = Vector3(-47,-28,0)
	sun.light_color = Color("#fff0d9")
	sun.light_energy = 1.12
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 67
	add_child(sun)

func height_at(x:float,z:float) -> float:
	if streamed:
		var sampled:=floor_ray(Vector2(x,z))
		if is_finite(sampled):return sampled
		if x<map.bounds[0] or x>map.bounds[2] or z<map.bounds[1] or z>map.bounds[3]:
			return float(map.sea)-.5 if water_at(Vector2(x,z)) else sedan.position.y if sedan else 0.0
	var b:Array=map.bounds
	var step:float=map.step
	var width:=roundi((b[2]-b[0])/step)
	var depth:=roundi((b[3]-b[1])/step)
	var dx:=clampf((x-b[0])/step,0.0,width-.0001)
	var dz:=clampf((z-b[1])/step,0.0,depth-.0001)
	var i:=floori(dx)
	var j:=floori(dz)
	var u:=dx-i
	var v:=dz-j
	var base:=j*(width+1)+i
	var h:Array=map.surface
	var a:float=h[base][0]
	var c:float=h[base+1][0]
	var d:float=h[base+width+1][0]
	var e:float=h[base+width+2][0]
	return a*(1-u-v)+c*u+d*v if u+v<=1 else e*(u+v-1)+c*(1-v)+d*(1-u)

func load_mobility_module(path:String,method:String)->Node3D:
	# QA modules are never referenced by the normal startup path.
	if not ResourceLoader.exists(path):return null
	var script:=load(path) as Script
	if script==null or not script.can_instantiate():return null
	var module:Node3D=script.new()
	add_child(module)
	module.call(method,self)
	return module

func mobility_actor()->Node3D:
	if mobility_bikes:
		var ride:Node3D=mobility_bikes.active_actor()
		if is_instance_valid(ride):return ride
	if mobility_plane and mobility_plane.aboard:return mobility_plane.craft
	return null

func on_dry_foot()->bool:
	return not entered and mobility_actor()==null and player.is_on_floor() and not (marine and (marine.aboard or marine.swimming)) and not (flight and flight.aboard) and not (ferry and ferry.carrying)

func can_use_last_light()->bool:
	return on_dry_foot() and last_light.nearby(player.position)

func refresh_iron_cargo(focus:Vector3)->void:
	var close:=Vector2(focus.x,focus.z).distance_squared_to(iron_recovery.FREIGHT)<90*90
	if iron_cargo and (not close or iron_recovery.stage!=1):
		iron_cargo.queue_free()
		iron_cargo=null
	if not iron_cargo and close and iron_recovery.stage==1:
		var p:Vector2=iron_recovery.FREIGHT+Vector2(.9,0)
		var y:=floor_ray(p)
		if not is_finite(y):return
		var cargo:=load("res://assets/pine-supply-crate.glb") as PackedScene
		if cargo:
			iron_cargo=cargo.instantiate()
			iron_cargo.name="IronhavenRelayCrate"
			add_child(iron_cargo)
			iron_cargo.position=Vector3(p.x,y,p.y)

func refresh_carried_relay()->void:
	if iron_recovery.stage!=2:
		if iron_carried:iron_carried.queue_free()
		iron_carried=null
		return
	if iron_carried:return
	var cargo:=load("res://assets/pine-supply-crate.glb") as PackedScene
	if not cargo:return
	iron_carried=cargo.instantiate()
	iron_carried.name="IronhavenCarriedRelay"
	player.add_child(iron_carried)
	iron_carried.position=Vector3(0,.87,.51)
	iron_carried.scale=Vector3.ONE*.54

func refresh_iron_handover(focus:Vector3)->void:
	var target:Vector2=iron_recovery.HANDOVER+Vector2(1.7,-.4)
	var close:=Vector2(focus.x,focus.z).distance_squared_to(target)<85*85
	if not close:
		if iron_pallet:iron_pallet.queue_free()
		if iron_delivered:iron_delivered.queue_free()
		iron_pallet=null
		iron_delivered=null
		return
	var y:=floor_ray(target) if iron_pallet==null else iron_pallet.position.y
	if not is_finite(y):return
	if not iron_pallet:
		var pallet:=load("res://assets/wooden-pallet-grey.glb") as PackedScene
		if pallet:
			iron_pallet=pallet.instantiate()
			add_child(iron_pallet)
			iron_pallet.position=Vector3(target.x,y,target.y)
	if iron_recovery.stage==3 and iron_delivered==null:
		var crate:=load("res://assets/pine-supply-crate.glb") as PackedScene
		if crate:
			iron_delivered=crate.instantiate()
			add_child(iron_delivered)
			iron_delivered.position=Vector3(target.x,y+.14,target.y)

func island_name(where:Vector3)->String:
	var p:=Vector2(where.x,where.z)
	var region:=""
	if Rect2(-376,296,257,229).has_point(p):region="SALTWICK   /   OLD HARBOUR"
	elif Rect2(99,349,260,204).has_point(p):region="IRONHAVEN   /   FOUNDRY DISTRICT"
	elif Rect2(698,-695,296,392).has_point(p):region="BASANTAPUR   /   HERITAGE ISLAND"
	if not region.is_empty() and water_at(p):return ""
	return region

func water_at(p:Vector2)->bool:
	for poly in coast:
		if Geometry2D.is_point_in_polygon(p,poly):
			return false
	return true

func floor_ray(p:Vector2)->float:
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,220,p.y),Vector3(p.x,-20,p.y),2)
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)

func shore_height(p:Vector2)->float:
	if not streamed:return height_at(p.x,p.y)
	var hit:=floor_ray(p)
	return float(map.sea)-2.0 if not is_finite(hit) else hit

func ferry_arrival_ready(p:Vector2)->bool:
	var target:=Vector3(p.x,0,p.y)
	return stream.ready_at(target) and is_finite(floor_ray(p))

func road_height(x:float,z:float)->float:
	return floor_ray(Vector2(x,z)) if stream.ready_at(Vector3(x,0,z)) else NAN

func build_bridges()->void:
	var asphalt:=mat(Color("#aeb4bc"),"res://assets/asphalt.png",.25)
	var concrete:=mat(Color("#8c969b"))
	for b in world_data.bridges:
		var edges:Array=[Vector3(b.x0,.035,b.z),Vector3(b.x1,b.height,b.z),Vector3(b.x2,b.height,b.z),Vector3(b.x3,.035,b.z)]
		var ribbons:=SurfaceTool.new()
		ribbons.begin(Mesh.PRIMITIVE_TRIANGLES)
		ribbons.set_material(asphalt)
		var width:=Vector3(0,0,float(b.width)*.5)
		for i in 3:
			var a:Vector3=edges[i]
			var c:Vector3=edges[i+1]
			var center:=(a+c)/2
			var length:=a.distance_to(c)
			var tilt:=atan2(c.y-a.y,c.x-a.x)
			for p in [a-width,c-width,a+width,c-width,c+width,a+width]:
				ribbons.set_uv(Vector2(p.x,p.z))
				ribbons.add_vertex(p)
			for side in [-1,1]:
				var rail:=add_box(center+Vector3(0,.48,float(b.width)*.5*side),Vector3(length+.10,.70,.28),concrete,true)
				rail.rotation.z=tilt
			for k in range(1,int(length/20)):
				var pos:=a.lerp(c,float(k)*20.0/length)
				var top:=pos.y-.35
				add_box(Vector3(pos.x,(top-2.2)/2,pos.z),Vector3(1.3,top+2.2,5.5),concrete,false)

		ribbons.generate_normals()
		ribbons.index()
		var roadway:=MeshInstance3D.new()
		roadway.mesh=ribbons.commit()
		add_child(roadway)
		roadway.create_trimesh_collision()
		for collider in roadway.get_children():
			if collider is StaticBody3D:collider.collision_layer=3
		var line:=SurfaceTool.new()
		line.begin(Mesh.PRIMITIVE_TRIANGLES)
		line.set_material(mat(Color("#e6debc")))
		for i in 3:
			var a:Vector3=edges[i]
			var b_end:Vector3=edges[i+1]
			var n:=floori(a.distance_to(b_end)/6)
			for j in n:
				var p:=a.lerp(b_end,(float(j)+.18)/n)+Vector3.UP*.026
				var q:=a.lerp(b_end,(float(j)+.68)/n)+Vector3.UP*.026
				var w:=Vector3(0,0,.11)
				for v in [p-w,q-w,p+w,q-w,q+w,p+w]:line.add_vertex(v)
		line.generate_normals()
		var paint:=MeshInstance3D.new()
		paint.mesh=line.commit()
		add_child(paint)

func ground() -> void:
	var b:Array = map.bounds
	var step:float=map.step
	var nx := roundi((b[2]-b[0])/step)
	var nz := roundi((b[3]-b[1])/step)
	var points := PackedVector3Array()
	for j in range(nz+1):
		for i in range(nx+1):
			points.append(Vector3(b[0]+i*step,map.surface[j*(nx+1)+i][0],b[1]+j*step))
	var m := ArrayMesh.new()
	var materials := [mat(Color("#c1c7ca"),"res://assets/asphalt.png",.25),mat(Color("#dbd7ce"),"res://assets/paving-slabs.png",.50),mat(Color("#d6d5ca"),"res://assets/cobblestone.png",.50),mat(Color("#9a9a84"))]
	for k in materials.size():
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(materials[k])
		var count := 0
		for j in range(nz):
			for i in range(nx):
				if int(map.kinds[j*nx+i])!=k:
					continue
				var a := j*(nx+1)+i
				for idx in [a,a+1,a+nx+1,a+1,a+nx+2,a+nx+1]:
					var p:Vector3 = points[idx]
					s.set_uv(Vector2(p.x,p.z))
					s.add_vertex(p)
				count+=1
		if count>0:
			s.generate_normals()
			s.index()
			s.commit(m)
	var mesh := MeshInstance3D.new()
	mesh.mesh = m
	add_child(mesh)
	mesh.create_trimesh_collision()
	var stripes := SurfaceTool.new()
	stripes.begin(Mesh.PRIMITIVE_TRIANGLES)
	stripes.set_material(mat(Color("#dedccb")))
	for p in map.paint:
		var x:float=p[0]
		var y:float=p[1]+.012
		var z:float=p[2]
		var a:=Vector3(x-p[3]/2,y,z-p[4]/2)
		var c:=Vector3(x+p[3]/2,y,z+p[4]/2)
		var r:=Vector3(c.x,y,a.z)
		var l:=Vector3(a.x,y,c.z)
		for v in [a,r,l,r,c,l]:
			stripes.add_vertex(v)
	stripes.generate_normals()
	var signs := MeshInstance3D.new()
	signs.mesh=stripes.commit()
	add_child(signs)
	var mx:float=(b[0]+b[2])/2
	var mz:float=(b[1]+b[3])/2
	for wall in [[Vector3(b[0]-.25,2,mz),Vector3(.5,11,nz*step)],[Vector3(b[2]+.25,2,mz),Vector3(.5,11,nz*step)],[Vector3(mx,2,b[1]-.25),Vector3(nx*step,11,.5)]]:
		add_box(wall[0],wall[1],null,true)

func add_box(pos:Vector3,dims:Vector3,material:Material,solid:bool) -> Node3D:
	var root := StaticBody3D.new() if solid else Node3D.new()
	root.position=pos
	add_child(root)
	if solid:
		add_shape(root,dims,Vector3.ZERO)
	if material:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size=dims
		mesh.mesh=box
		mesh.material_override=material
		root.add_child(mesh)
	return root

func build_saltwick_deck()->void:
	for strip in last_light.data.get("deck",[]):
		var points:=PackedVector3Array()
		var y:float=strip.top
		for p in strip.corners:points.append(Vector3(p[0],y,p[1]))
		var indices:=[0,1,2,2,1,3]
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var finish:StandardMaterial3D=load("res://world/sidewalk.tres" if strip.kind=="verge" else "res://world/asphalt.tres")
		surface.set_material(finish)
		for i in indices:
			var at:=points[i]
			surface.set_uv(Vector2(at.x,at.z))
			surface.add_vertex(at)
		surface.generate_normals()
		surface.generate_tangents()
		var mesh:=MeshInstance3D.new()
		mesh.name="SaltwickRoadDeck" if strip.kind=="road" else "SaltwickDeckVerge"
		mesh.mesh=surface.commit()
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		var foundation:=StaticBody3D.new()
		foundation.collision_layer=3
		add_child(foundation)
		var shape:=CollisionShape3D.new()
		var solid:=ConvexPolygonShape3D.new()
		var hull:=points.duplicate()
		for p in points:hull.append(p-Vector3.UP*float(strip.depth))
		solid.points=hull
		shape.shape=solid
		foundation.add_child(shape)

func harbour() -> void:
	var sea := MeshInstance3D.new()
	sea_view=sea
	var mesh := PlaneMesh.new()
	mesh.size=Vector2(6400,6400) if streamed else Vector2(2400,2000)
	sea.mesh=mesh
	var surface := ShaderMaterial.new()
	surface.shader=preload("res://tide.gdshader")
	sea.material_override=surface
	sea.position=Vector3(90,map.sea,640)
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	for d in (world_data.docks if streamed else map.docks):
		build_dock(d)
	if streamed and not "--city-original" in OS.get_cmdline_user_args():
		sunport_tidewalk=preload("res://sunport_tidewalk.gd").new()
		sunport_tidewalk.name="SunportTidewalk"
		add_child(sunport_tidewalk)
		var walk_finish:=dock_wood
		if dock_wood is ShaderMaterial:
			walk_finish=dock_wood.duplicate()
			walk_finish.set_shader_parameter("deck_along_z",false)
		sunport_tidewalk.setup(walk_finish)
		marina_forecourt=preload("res://sunport_marina_forecourt.gd").new()
		marina_forecourt.name="EastMarinaForecourt"
		add_child(marina_forecourt)
		marina_forecourt.setup(self)

func build_quay_ladder()->void:
	for port:Dictionary in world_data.docks:
		if port.id!="main":continue
		var z:float=port.end[1]
		var x:float=port.end[0]
		var top:float=port.top
		var water:=float(map.sea)
		var finish:=mat(Color("#68747a"))
		finish.metallic=.67
		finish.roughness=.47
		for side in [-1.0,1.0]:
			add_box(Vector3(x+side*.32,(water+top)*.5-.17,z+.095),Vector3(.064,top-water+.86,.10),finish,false)
			add_box(Vector3(x+side*.32,top+.225,z-.08),Vector3(.064,.064,.37),finish,false)
		for i in 7:
			add_box(Vector3(x,top-.095-float(i)*.26,z+.12),Vector3(.60,.05,.08),finish,false)
		marine.set_quay_ladder(Vector3(x,top+.08,z-.78),Vector3(x,water-.51,z+.68))
		break

func build_dock(d:Dictionary) -> void:
	if not dock_wood:
		dock_wood=mat(Color("#78614b"))
		if streamed and not "--classic-graphics" in OS.get_cmdline_user_args():
			var timber:=ShaderMaterial.new()
			timber.shader=preload("res://quay_timber.gdshader")
			dock_wood=timber
	var wood:=dock_wood
	var at:=Vector3(d.deck[0],float(d.top),d.deck[1])
	var end:=Vector3(d.end[0],float(d.top),d.end[1])
	var measured:Dictionary=preload("res://dock_landing_profile.gd").HEIGHTS
	var dock_id:String=d.get("id","")
	var shore_y:float=measured[dock_id] if streamed and measured.has(dock_id) else height_at(d.start[0],d.start[1])
	var start:=Vector3(d.start[0],shore_y+.02,d.start[1])
	var ramp:=add_box((start+at)/2-Vector3(0,.13,0),Vector3(d.width,.24,start.distance_to(at)),wood,true)
	var axis:=(end-at).normalized()
	ramp.rotation.y=atan2(axis.x,axis.z)
	ramp.rotate_object_local(Vector3.RIGHT,-atan2(at.y-start.y,Vector2(at.x-start.x,at.z-start.z).length()))
	ramp.collision_layer=3
	var deck:=add_box((at+end)/2-Vector3(0,.14,0),Vector3(d.width,.28,at.distance_to(end)),wood,true)
	deck.rotation.y=atan2(axis.x,axis.z)
	deck.collision_layer=3
	for i in range(5):
		for side in [-1,1]:
			var p:Vector3=at.lerp(end,float(i)/4)+Vector3(axis.z,0,-axis.x)*side*(float(d.width)/2-.13)-Vector3.UP*.81
			add_box(p,Vector3(.19,1.75,.19),wood,false)

func add_shape(parent:Node3D,size:Vector3,center:Vector3) -> void:
	var c:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	c.shape=box
	c.position=center
	parent.add_child(c)

func bounds_of(model:Node3D) -> AABB:
	var result := AABB()
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mesh:=item as MeshInstance3D
		var a: AABB = model.global_transform.affine_inverse()* (mesh.global_transform*mesh.get_aabb())
		result=a if not result.has_volume() else result.merge(a)
	return result

func put_model(root:Node3D,asset:String,packed:PackedScene=null) -> Node3D:
	if packed==null:packed=load(asset) as PackedScene
	assert(packed!=null,asset)
	var model:=packed.instantiate() as Node3D
	root.add_child(model)
	# Godot's skinned fallback bounds are not the soles of the rig.
	if model.find_children("*","Skeleton3D",true,false).is_empty():
		var a:=bounds_of(model)
		model.position.y=-a.position.y
	total_models+=1
	return model

func prop(p:Dictionary) -> void:
	var root := StaticBody3D.new() if p.collision!="none" else Node3D.new()
	var a:Array=p.p
	root.position=Vector3(a[0],a[1],a[2])
	var model:=put_model_after(root,p.asset)
	var bb:=bounds_of(model)
	if p.collision=="box" and bb.has_volume():
		add_shape(root,bb.size,bb.get_center()+model.position)
	elif p.collision=="cylinder" and bb.has_volume():
		var col:=CollisionShape3D.new()
		var cylinder:=CylinderShape3D.new()
		cylinder.radius=clampf(minf(bb.size.x,bb.size.z)*.26,.13,.50)
		cylinder.height=clampf(bb.size.y, .35, 2.2)
		col.shape=cylinder
		col.position.y=cylinder.height/2
		root.add_child(col)
	root.rotation.y=p.yaw

func put_model_after(root:Node3D,asset:String) -> Node3D:
	add_child(root)
	return put_model(root,asset)

func actor(dims:Vector3,person:bool) -> CharacterBody3D:
	var a:=CharacterBody3D.new()
	a.floor_snap_length=.48
	a.floor_max_angle=deg_to_rad(48)
	if person:
		var sh:=CollisionShape3D.new()
		var capsule:=CapsuleShape3D.new()
		capsule.radius=dims.x/2
		capsule.height=dims.y
		sh.shape=capsule
		sh.position.y=dims.y/2
		a.add_child(sh)
	else:
		add_shape(a,dims,Vector3(0,dims.y/2+.08,0))
	add_child(a)
	return a

func handle_atlas_key(key:int)->bool:
	if not atlas.visible:return false
	if key==KEY_TAB:
		atlas.regional=not atlas.regional
		atlas.queue_redraw()
		return true
	if atlas.regional and streamed and not atlas.arrivals.is_empty():
		var chosen:Array=atlas.arrivals[atlas.arrival_index]
		match key:
			KEY_UP,KEY_DOWN:
				atlas.arrival_index=posmod(atlas.arrival_index+(1 if key==KEY_DOWN else -1),atlas.arrivals.size())
				atlas.queue_redraw()
				return true
			KEY_ENTER:
				pause_menu.resume()
				visit_region.call_deferred(chosen)
				return true
			KEY_G:
				nav_extra=chosen
				destination=-1
				atlas_notice=""
				nav.reset()
				pause_menu.resume()
				return true
	if not atlas.regional and key>=KEY_1 and key<=KEY_6:
		destination=key-KEY_1
		nav_extra=[]
		atlas.focus_site=destination
		atlas.queue_redraw()
		return true
	return false

func _unhandled_input(event:InputEvent) -> void:
	if atlas and atlas.visible:return
	if settings and settings.visible:return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		cam_orbit-=event.relative.x*.004

func _physics_process(dt:float) -> void:
	if warming:
		# Only the parking lots in the initial district. Load and fit their
		# cars while the title veil is still up rather than on the first drive.
		if fleet and not "--fleet-cold" in OS.get_cmdline_user_args():fleet.tick(self,player.position,dt)
		return
	if travelling:return
	if trace_subsystems:
		trace_start_usec=Time.get_ticks_usec()
		trace_mark_usec=trace_start_usec
		trace_tick.clear()
	if ferry:
		ferry.step_ferry(dt)
		ferry.update_markers(current_focus().position)
	if Input.is_action_just_pressed("perf"):
		show_perf=not show_perf
		perf.visible=show_perf
	if show_perf:
		fps_age+=dt
		if fps_age>.3:
			fps_age=0.0
			perf.text="%d FPS   |   %d active sectors   |   %.1f ms peak sector attach" % [Engine.get_frames_per_second(),stream.active.size() if streamed else 1,stream.mount_peak_ms if streamed else 0.0]
	if Input.is_action_just_pressed("job"):
		var did_coast:=false
		if coast_mission:
			var response:String=coast_mission.action(current_focus().position, String(vehicle_state().get("id","")),Input.is_action_pressed("sprint"))
			did_coast=not response.is_empty()
		if not did_coast and descent:
			var reply:String=descent.action(current_focus().position,vehicle_state(),Input.is_action_pressed("sprint"))
			did_coast=not reply.is_empty()
		if not did_coast:did_coast=use_garage()
		if not did_coast and can_use_last_light():
			var note:String=last_light.interact(player.position)
			if not note.is_empty():
				atlas_notice=note
				did_coast=true
		if not did_coast and on_dry_foot() and iron_recovery.nearby(player.position):
			var recovery_note:String=iron_recovery.interact(player.position)
			if not recovery_note.is_empty():
				atlas_notice=recovery_note
				did_coast=true
		if not did_coast:use_delivery()
	if Input.is_action_just_pressed("weather"):
		weather.next_weather()
	if Input.is_action_just_pressed("night") and descent_weather_saved<0:
		weather.next_lighting_phase()
	pace_mark("input")
	weather.update(dt,current_focus().position)
	if art:art.step(dt)
	update_harbour_materials()
	pace_mark("world_visuals")
	if civic_water:
		var in_land_ride:bool=entered and not (ferry and ferry.carrying_car)
		civic_water.tick_spray(sedan,in_land_ride,speed,weather.visual_quality)
	if Input.is_action_just_pressed("change_view"):
		cycle_gameplay_camera()
	if Input.is_action_just_pressed("reset_position"):
		if coast_mission and coast_mission.stranded:
			retry_coast_handoff.call_deferred()
		elif descent and descent.active and descent.restart(current_focus().position,vehicle_state()):
			pass
		else:
			reset_run()
	if streamed:
		var focus:=current_focus()
		stream.update(focus.position)
		pace_mark("sector_stream")
		if fleet:fleet.tick(self,focus.position,dt)
		refresh_north_vehicles(focus.position)
		if mobility_bikes:mobility_bikes.refresh(focus.position,dt)
		if mobility_water:mobility_water.tick(focus.position)
		if mobility_plane:mobility_plane.refresh(focus.position)
		refresh_iron_cargo(focus.position)
		refresh_iron_handover(focus.position)
		refresh_carried_relay()
		pace_mark("fleet_mobility")
		if traffic:
			traffic.tick(dt,focus.position,focus,focus==player and on_dry_foot())
		pace_mark("moving_traffic")
		if people:
			people.minute_of_day=weather.cycle.hour*60.0 if weather.timed() else (1320 if weather.night else 750)
			people.tick(dt,focus.position,focus,traffic)
		pace_mark("pedestrians")
		settle_parked_vehicles(focus.position,dt)
	pace_mark("parked_grounding")
	if Input.is_action_just_pressed("interact"):
		var used_mobility:=false
		if mobility_actor()!=null:
			if mobility_plane and mobility_plane.aboard:mobility_plane.interact(player)
			elif mobility_bikes:mobility_bikes.interact(player)
			used_mobility=true
		if not used_mobility:
			var used_ferry:bool=false
			if entered and ferry:
				used_ferry=ferry.try_car(sedan,speed)
				if used_ferry and ferry.carrying_car:
					speed=0.0
					planar=Vector3.ZERO
			elif ferry and not (marine and marine.aboard) and not (flight and flight.aboard):
				used_ferry=ferry.try_interact(player)
			var used_flight:bool=not entered and not used_ferry and not (marine and marine.aboard) and flight!=null and flight.interact(player)
			var used_ladder:bool=not entered and not used_ferry and not used_flight and marine!=null and marine.try_climb_quay(player)
			if not used_ferry and not used_flight and not used_ladder and not entered and not (ferry and ferry.carrying) and not (marine and marine.aboard):
				if mobility_water:used_mobility=mobility_water.try_board(player)
				if not used_mobility and on_dry_foot() and mobility_plane:used_mobility=mobility_plane.interact(player)
				if not used_mobility and on_dry_foot() and mobility_bikes:used_mobility=mobility_bikes.interact(player)
			if not used_mobility and not used_ferry and not used_flight and not used_ladder and (entered or not marine or not marine.toggle_boat(player)):
				toggle_seat()
	var throttle:=Input.get_axis("reverse","ahead")
	var steer:=Input.get_axis("left","right")
	if ferry and (ferry.carrying or ferry.carrying_car):
		if ferry.carrying_car:
			player.position=sedan.position
			speed=0.0
			planar=Vector3.ZERO
	elif mobility_plane and mobility_plane.aboard:
		mobility_plane.tick(player,dt,throttle,steer,Input.get_axis("descend","brake"),Input.is_action_pressed("sprint"))
	elif mobility_bikes and mobility_bikes.active_actor()!=null:
		mobility_bikes.tick_ride(player,dt,throttle,steer,Input.is_action_pressed("brake"),0.0)
	elif flight and flight.aboard:
		var lift:=Input.get_axis("descend","brake")
		flight.tick(player,dt,throttle,steer,lift)
	elif marine and marine.aboard:
		marine.step_boat(player,dt,throttle,steer,Input.is_action_pressed("brake"))
		if not streamed or stream.active.has(stream.tile(sedan.position)):
			ground_actor(sedan,dt)
	elif entered:
		drive(dt,throttle,steer,Input.is_action_pressed("brake"))
	else:
		var yaw:=player_yaw+cam_orbit
		var forward:=Vector3(sin(yaw),0,cos(yaw))
		var right:=Vector3(-cos(yaw),0,sin(yaw))
		var move:Vector3=(forward*throttle+right*steer).limit_length()
		if stamina<.015:surge=false
		if not Input.is_action_pressed("sprint") or move.length_squared()<.04:
			surge=false
		elif stamina>.22 and player.is_on_floor():
			surge=true
		stamina=clampf(stamina+(-.22 if surge else .19)*dt,0,1)
		var pace:=7.1 if surge else 4.45
		player.velocity.x=move_toward(player.velocity.x,move.x*pace,dt*27)
		player.velocity.z=move_toward(player.velocity.z,move.z*pace,dt*27)
		if move.length_squared()>.01:
			player.rotation.y=lerp_angle(player.rotation.y,atan2(move.x,move.z),minf(1,dt*14))
		var swimming:bool=marine and marine.step_swimmer(player,dt,move)
		if not swimming:
			ground_actor(player,dt)
		var real:=player.get_real_velocity()
		var ground_speed:=Vector2(real.x,real.z).length() if player.is_on_floor() and not swimming else 0.0
		animate_player(ground_speed>.24,surge,ground_speed)
		if human_preview:
			var wave:float=marine.wave_height.call(player.global_position) if swimming and marine.wave_height.is_valid() else 0.0
			human_preview.update_motion(not swimming,ground_speed,surge,move.length(),dt,wave,swimming and marine.climb_age>=0.0)
		if not streamed or stream.active.has(stream.tile(sedan.position)):
			ground_actor(sedan,dt)
	if mobility_water and art:mobility_water.update_water_interior(art.surface)
	if (player.position.y<float(map.sea)-2.15 and mobility_actor()==null and not (flight and flight.aboard) and not entered and (not marine or not marine.aboard and not marine.swimming)) or (entered and sedan.position.y<float(map.sea)-3.0):
		if coast_mission and entered:
			var lost:=vehicle_state()
			lost.flooded=true
			coast_mission.tick(0.0,sedan.position,lost,false)
		reset_run()
	update_camera(dt)
	pace_mark("controls_camera")
	if coast_mission:
		coast_mission.tick(dt,current_focus().position,vehicle_state(),on_dry_foot())
	if descent:
		descent.tick(dt,current_focus().position,vehicle_state())
		update_descent_atmosphere()
	update_mission_marker()
	update_starter_panel(dt)
	var area_title:=island_name(current_focus().position)
	if area_title.is_empty():area_title="SUNPORT HARBOUR   /   WORKING QUAY"
	if descent and descent.active:area_title="PINECREST   /   AFTER DARK" if descent.variant=="night" else "PINECREST   /   DESCENT"
	elif coast_mission and not coast_mission.stage.is_empty():area_title="TEVY BAY   /   NORTH COAST RUN"
	elif at_pinecrest_garage():area_title="PINECREST   /   GARAGE"
	elif Rect2(21,-91,25,82).has_point(Vector2(current_focus().position.x,current_focus().position.z)):area_title="SUNPORT   /   TIDEWORKS PASSAGE"
	elif Rect2(-80,-1203,110,96).has_point(Vector2(current_focus().position.x,current_focus().position.z)):area_title="PINECREST   /   RIDGE VILLAGE"
	label.text=("%d km/h" % roundi(absf(speed)*3.6)) if entered else ""
	if marine and marine.aboard:
		label.text="Boat  ·  %d km/h" % roundi(absf(marine.boat_speed)*3.6)
	elif marine and marine.swimming:
		label.text="Swimming"
	var close_to_car:=player.position.distance_to(sedan.position)<4.2
	hint.text=("Parked in Food Row  ·  R Restart" if parked else "F  Exit vehicle") if entered else ("F  Enter vehicle" if close_to_car else "")
	if not entered and fleet and on_dry_foot():
		var ride_name:String=fleet.boarding_name(self)
		if not ride_name.is_empty():hint.text="F  Enter "+ride_name
	if destination>=0:
		var p:Array=map.pois[destination]
		var tracking:=sedan.position if entered else player.position
		hint.text+="   |   %s   %d m" % [p[0],roundi(Vector2(tracking.x,tracking.z).distance_to(Vector2(p[1],p[2])))]
	if nav and (destination>=0 or not nav_extra.is_empty()):
		var p:Array=map.pois[destination] if destination>=0 else nav_extra
		var tracking:=current_focus().position
		var from:=Vector2(tracking.x,tracking.z)
		var to:=Vector2(p[1],p[2])
		if entered and not water_at(to):
			if nav.update(dt,from,to):atlas.road_path=nav.display_path()
			hint.text+=("   |   %s route %d m" % [p[0],roundi(nav.distance)]) if not nav.path.is_empty() else "   |   No road route"
		elif not nav_extra.is_empty():
			hint.text+="   |   %s   %d m" % [p[0],roundi(from.distance_to(to))]
			atlas.road_path=PackedVector2Array()
	
	if flight and flight.aboard:
		label.text="Flight  ·  %d m  ·  %d km/h" % [roundi(flight.craft.position.y),roundi(absf(flight.speed)*3.6)]
		hint.text="WASD Fly   •   Space Climb   •   Ctrl Descend   •   F Exit on the ground"
	elif flight and flight.can_board(player):
		hint.text="F Board the light helicopter"
	elif marine and marine.aboard:
		hint.text="WASD Pilot   •   Space Brake   •   F Disembark at a dock"
	elif marine and marine.can_climb_quay(player):
		hint.text="F  Climb quay ladder"
	elif marine and marine.can_board(player):
		hint.text="F Board Speedboat"
	if ferry:
		var sail_hint:String=ferry.car_hint(sedan,speed) if entered else ferry.status_hint(player)
		if not sail_hint.is_empty():hint.text=sail_hint
	if coast_mission and not coast_mission.stage.is_empty():
		var mission_goal:Dictionary=coast_mission.guidance()
		if mission_goal.has("position"):
			var to:Vector3=mission_goal.position
			var here:Vector3=current_focus().position
			hint.text+="   |   %s · %d m" % [mission_goal.name,roundi(Vector2(here.x-to.x,here.z-to.z).length())]
			if coast_mission.stranded:hint.text+="   |   R Retry"
	if at_pinecrest_garage() and (not descent or not descent.active) and coast_mission.stage.is_empty():
		if not coast_mission.garage_unlocked:
			hint.text="Pinecrest Garage · Complete North Coast Run to unlock"
		elif entered:
			hint.text="J Free repair   •   Shift + J Tune ($225)   |   CASH $%d" % garage_balance()
		else:
			hint.text="Pinecrest Garage · Bring a road vehicle into the service bay"
	if entered:
		if car_condition()<90.0:label.text+="  ·  Condition %d%%" % roundi(car_condition())
	if descent and descent.active:
		var run:Dictionary=descent.target()
		hint.text+="   |   Pinecrest gate %d / 7  ·  %ds" % [run.step,run.remaining]
	if not entered and area_title.begins_with("SALTWICK") and last_light.stage<4:
		var target:Vector2=last_light.point()
		var metres:=roundi(target.distance_to(Vector2(player.position.x,player.position.z)))
		hint.text=("J · " if metres<=3 else "")+last_light.LABELS[last_light.stage]+(" · %d m" % metres if metres>3 else "")
	if not entered and area_title.begins_with("IRONHAVEN") and iron_recovery.stage<3:
		var target:Vector2=iron_recovery.point()
		var metres:=roundi(target.distance_to(Vector2(player.position.x,player.position.z)))
		hint.text=("J · " if metres<=3 else "")+iron_recovery.LABELS[iron_recovery.stage]+(" · %d m" % metres if metres>3 else "")
	if not atlas_notice.is_empty():
		hint.text+="   |   "+atlas_notice
	if not entered and stamina<.99:
		label.text="Energy  %d%%" % roundi(stamina*100)
	if mobility_qa:update_mobility_hud()
	if sounds:
		var focus:Vector3=current_focus().position
		var boating:bool=marine and marine.aboard
		var swimming:bool=marine and marine.swimming
		var motor:float=marine.boat_speed if boating else speed
		var feet:=Vector2(player.velocity.x,player.velocity.z).length() if player.is_on_floor() and not swimming else 0.0
		var wet_zone:=clampf((focus.z+32)/55.0,0,1) if absf(focus.x)<490 else (1.0 if water_at(Vector2(focus.x,focus.z)) else 0.0)
		sounds.tick(dt,feet,motor,entered,boating,focus.y<-.20,wet_zone,absf(throttle)>.15)
	if hint.text.begins_with("   |   "):hint.text=hint.text.trim_prefix("   |   ")
	label.get_parent().visible=not label.text.is_empty()
	hint.visible=not hint.text.is_empty()
	hud_map.update_map(dt)
	var finish:=Vector2(map.finish[0],map.finish[1])
	if entered and Vector2(sedan.position.x,sedan.position.z).distance_to(finish)<3 and absf(speed)<.6:
		parked=true
	if trace_subsystems:
		pace_mark("missions_ui")
		trace_tick["total"]=float(Time.get_ticks_usec()-trace_start_usec)/1000.0


func update_mobility_hud()->void:
	if mobility_plane and mobility_plane.aboard:
		label.text="Light Aircraft  ·  %d km/h" % roundi(absf(mobility_plane.speed)*3.6)
		hint.text="W/S Power  ·  A/D Steer  ·  Space/Ctrl Pitch  ·  Shift Brake  ·  F Exit when stopped"
	elif mobility_bikes and mobility_bikes.active_actor()!=null:
		var mounted:Dictionary=mobility_bikes.ride_state()
		label.text="%s  ·  %d km/h" % [mounted.get("name","Two-wheeler"),roundi(absf(float(mounted.get("speed",0.0)))*3.6)]
		hint.text=mobility_bikes.hud_hint(player)
	elif mobility_water and marine and marine.aboard and not String(mobility_water.active_id()).is_empty():
		label.text="%s  ·  %d km/h" % [String(mobility_water.active_id()).trim_prefix("fleet-").capitalize(),roundi(absf(marine.boat_speed)*3.6)]
	elif not entered and not (ferry and ferry.carrying) and not (flight and flight.aboard) and not (marine and marine.aboard):
		var new_hint:=""
		if mobility_water and not (marine and marine.can_climb_quay(player)):
			var boat_name:String=mobility_water.boarding_name(player)
			if not boat_name.is_empty():new_hint="F  Board "+boat_name
		if new_hint.is_empty() and on_dry_foot():
			if mobility_plane and mobility_plane.can_board(player):new_hint="F  Board the light aircraft"
			elif mobility_bikes:new_hint=mobility_bikes.hud_hint(player)
		if not new_hint.is_empty():hint.text=new_hint

func update_harbour_materials()->void:
	if native_graphics:
		if native_graphics.grade:native_graphics.grade.update(weather)
		if native_graphics.wet_render:native_graphics.update_wet_render()
		if native_graphics.street_wear:native_graphics.street_wear.update_near(current_focus().position,1.0/60.0)
		if native_graphics.fog_preview:native_graphics.fog_preview.update(current_focus().position)
		if native_graphics.probes:native_graphics.probes.step(current_focus().position,1.0/60.0)
		if native_graphics.vehicle_finish:native_graphics.vehicle_finish.update(weather.wet)
		if native_graphics.harbour_life:native_graphics.harbour_life.update(current_focus().position,weather.wet,weather.night_blend,1.0/60.0)
		if native_graphics.groundcover:native_graphics.groundcover.step(current_focus().position,weather.wet,1.0/60.0)
		if native_graphics.wave_preview:
			var waves:RefCounted=native_graphics.wave_preview
			waves.step(current_focus().position,1.0/60.0,marine,ferry)
			if marine:marine.wave_height=Callable(waves,"sample") if waves.active else Callable()
	if civic_water and player:civic_water.update_rain(weather.wet,weather.visual_quality,current_focus().position)
	if streamed:
		if stream.window_occupancy:stream.window_occupancy.update(weather.night_blend,1.0/60.0)
		var previous_cold:float=stream.finish_cold
		stream.set_finish_weather(weather.wet,weather.cold)
		if previous_cold!=stream.finish_cold:
			for material in stream.shore_mats.values():material.set_shader_parameter("cold",stream.finish_cold)
	if streamed and absf(weather.wet-harbour_material_wet)>=.025:
		harbour_material_wet=weather.wet
		for material in stream.shore_mats.values():material.set_shader_parameter("wet",harbour_material_wet)
		if dock_wood is ShaderMaterial:dock_wood.set_shader_parameter("wet",harbour_material_wet)
		if sunport_tidewalk:
			sunport_tidewalk.quay_stone.set_shader_parameter("wet",harbour_material_wet)
			if sunport_tidewalk.hull is ShaderMaterial:sunport_tidewalk.hull.set_shader_parameter("wet",harbour_material_wet)


func visit_region(place:Array)->void:
	if travelling or not streamed:return
	if entered or mobility_actor()!=null or (marine and (marine.aboard or marine.swimming)) or (ferry and ferry.carrying) or (flight and flight.aboard):
		atlas_notice="Get out on dry land before travelling"
		atlas.hide()
		return
	travelling=true
	atlas_notice=""
	var wanted:=Vector3(place[1],0,place[2])
	stream.prime(wanted)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var capsule:=PhysicsShapeQueryParameters3D.new()
	capsule.shape=player.get_child(0).shape
	capsule.exclude=[player.get_rid()]
	var arrived:=false
	for radius in [0.0,2.0,4.0,7.0,11.0,16.0]:
		for i in range(1 if radius==0 else 16):
			var p:=wanted+Vector3(cos(TAU*i/16.0),0,sin(TAU*i/16.0))*float(radius)
			var y:=floor_ray(Vector2(p.x,p.z))
			if not is_finite(y) or y<float(map.sea)+.18 or water_at(Vector2(p.x,p.z)):
				continue
			capsule.transform=Transform3D(Basis.IDENTITY,Vector3(p.x,y+.93,p.z))
			if not get_world_3d().direct_space_state.intersect_shape(capsule,1).is_empty():continue
			player.position=Vector3(p.x,y+.05,p.z)
			player.velocity=Vector3.ZERO
			atlas_notice=str(place[0])
			destination=-1
			nav_extra=[]
			atlas.road_path=PackedVector2Array()
			cam_orbit=0.0
			atlas.hide()
			arrived=true
			break
		if arrived:break
	if not arrived:atlas_notice="No clear dry arrival at "+str(place[0])
	travelling=false

func land_class_for_asset(asset:String)->String:
	var file:=asset.get_file().to_lower()
	if "city-bus" in file:return "bus"
	if "delivery-van" in file:return "van"
	if "pickup-truck" in file:return "pickup"
	if "hatchback" in file:return "hatchback"
	if "city-taxi" in file:return "taxi"
	if "suv" in file:return "suv"
	return "sedan"

func land_handling(body:Node3D)->Dictionary:
	var key:=String(body.get_meta("vehicle_profile","sedan")) if is_instance_valid(body) else "sedan"
	return LAND_HANDLING.get(key,LAND_HANDLING["sedan"])

func collision_dims_of(body:Node3D)->Vector3:
	for child in body.get_children():
		if child is CollisionShape3D:
			var shape:Variant=(child as CollisionShape3D).shape
			if shape is BoxShape3D:
				return (shape as BoxShape3D).size
	return Vector3.ZERO

func vehicle_model_dims(body:Node3D)->Vector3:
	if is_instance_valid(body) and body.has_meta("vehicle_dims"):
		var dims:Variant=body.get_meta("vehicle_dims")
		if dims is Vector3 and dims.x>.1 and dims.z>.1:return dims
	var collision:=collision_dims_of(body)
	if collision.length_squared()>.01:
		return Vector3(collision.x,maxf(collision.y,1.2),collision.z)
	return Vector3(2.0,1.4,4.6)

func register_land_vehicle(body:CharacterBody3D,id:String,asset:String,model_dims:Vector3,profile_key:String)->void:
	body.set_meta("vehicle_id",id)
	body.set_meta("vehicle_asset",asset)
	body.set_meta("vehicle_dims",model_dims)
	body.set_meta("vehicle_profile",profile_key)
	body.set_meta("garage_model","quarry-pickup" if id=="ncr-quarry-truck" or profile_key=="pickup" and asset.contains("north-coast") else ("family-sedan" if id=="sunport-sedan" else "ambient-"+asset.get_file().get_basename()))
	if not body.has_meta("condition"):body.set_meta("condition",100.0)
	if not land_vehicles.has(body):land_vehicles.append(body)
	if native_graphics and native_graphics.vehicle_finish:native_graphics.vehicle_finish.attach_vehicle(body)

func spawn_land_vehicle(id:String,asset:String,model_dims:Vector3,profile_key:="",packed:PackedScene=null)->CharacterBody3D:
	if profile_key.is_empty():profile_key=land_class_for_asset(asset)
	var collision_size:=Vector3(maxf(model_dims.x*.90,1.0),maxf(model_dims.y*.86,.9),maxf(model_dims.z*.94,2.5))
	var body:=CharacterBody3D.new()
	body.name="Drivable_"+id
	body.floor_snap_length=.48
	body.floor_max_angle=deg_to_rad(48)
	add_shape(body,collision_size,Vector3(0,collision_size.y*.5+.08,0))
	add_child(body)
	put_model(body,asset,packed)
	register_land_vehicle(body,id,asset,model_dims,profile_key)
	return body

func activate_car(body:CharacterBody3D)->void:
	if not is_instance_valid(body):return
	if not body.has_meta("vehicle_dims"):
		var fallback_profile:="pickup" if body==quarry_truck else "sedan"
		var fallback_id:="sunport-pickup" if body==quarry_truck else "sunport-sedan"
		register_land_vehicle(body,fallback_id,str(map.get("car","res://assets/family-sedan.glb")),Vector3(2.1,1.445,4.906) if fallback_profile=="sedan" else Vector3(2.21,1.819,5.3),fallback_profile)
	elif not land_vehicles.has(body):
		land_vehicles.append(body)
	sedan=body
	sedan_visual=body.get_child(1) if body.get_child_count()>1 else null
	wheel_spin=0.0
	# Tyre layout comes from the model's wheel nodes; see vehicle_ground.gd.
	var r:=wheel_rig(body)
	if not r.is_empty():
		if float(r.wheelbase)>.6:body.set_meta("visual_wheelbase",float(r.wheelbase))
		if float(r.track)>.7:body.set_meta("visual_track",float(r.track))
		body.set_meta("wheel_radius",float(r.radius))
	if not body.has_meta("wheel_radius"):
		body.set_meta("wheel_radius",clampf(vehicle_model_dims(body).y*.22,.24,.58))
	if weather:
		for lamp in weather.headlamps:
			if lamp.get_parent()!=sedan:lamp.reparent(sedan,false)

func board_ambient_driver(driver:Variant)->bool:
	if traffic==null or driver==null or not is_instance_valid(driver):return false
	if not driver.has_method("hijack") and not ("hijacked" in driver):return false
	if bool(driver.get("hijacked")):return false
	var body:Variant=driver.get("body")
	if not is_instance_valid(body):return false
	if not can_enter_land_car(body):return false
	var info:Dictionary=traffic.hijack(driver)
	if info.is_empty():return false
	var actor_body:=spawn_land_vehicle(String(info.id),String(info.asset),info.dims)
	var pose:Transform3D=info.transform
	var ground_y:=floor_ray(Vector2(pose.origin.x,pose.origin.z))
	if not is_finite(ground_y) or absf(ground_y-(pose.origin.y-.04))>2.0:
		ground_y=pose.origin.y-.12
	actor_body.position=Vector3(pose.origin.x,ground_y-.08,pose.origin.z)
	actor_body.rotation.y=pose.basis.get_euler().y
	activate_car(actor_body)
	speed=0.0
	planar=Vector3.ZERO
	steering=0.0
	entered=true
	if sounds:sounds.toggle_door()
	player.hide()
	player.collision_layer=0
	player.collision_mask=0
	cam_orbit=0
	return true

func refresh_north_vehicles(focus:Vector3)->void:
	if not coast_mission:return
	var land:Dictionary=north_specs.land
	var p:Vector3=land.local
	if quarry_truck==null and Vector2(p.x,p.z).distance_to(Vector2(focus.x,focus.z))<145 and stream.ready_at(p) and not water_at(Vector2(p.x,p.z)):
		var y:=floor_ray(Vector2(p.x,p.z))
		if is_finite(y):
			quarry_truck=actor(Vector3(2.02,1.55,4.99),false)
			quarry_truck.position=Vector3(p.x,y+.08,p.z)
			quarry_truck.rotation.y=land.yaw
			put_model(quarry_truck,land.asset)
			var truck_size:Array=land.get("size",[2.21,1.819,5.3])
			register_land_vehicle(quarry_truck,coast_mission.vehicle_id("land") if coast_mission else "ncr-quarry-truck",String(land.asset),Vector3(truck_size[0],truck_size[1],truck_size[2]),"pickup")
	var aerial:Dictionary=north_specs.helicopter
	var a:Vector3=aerial.local
	if flight==null and Vector2(a.x,a.z).distance_to(Vector2(focus.x,focus.z))<160 and stream.ready_at(a) and not water_at(Vector2(a.x,a.z)):
		var y:=floor_ray(Vector2(a.x,a.z))
		if is_finite(y):
			flight=preload("res://flight.gd").new()
			add_child(flight)
			if not flight.configure(aerial.asset,Vector3(a.x,y+.08,a.z),float(aerial.yaw),Callable(self,"road_height")):
				flight.queue_free()
				flight=null
	var boat:Dictionary=north_specs.boat
	var b:Vector3=boat.local
	if courier_boat==null and not courier_failed and Vector2(b.x,b.z).distance_to(Vector2(focus.x,focus.z))<159:
		var script:Script=load("res://marine.gd")
		courier_boat=script.new()
		add_child(courier_boat)
		if not courier_boat.configure(float(map.sea),Callable(self,"water_at"),Callable(self,"shore_height"),b,float(boat.yaw),boat.asset,Vector2(boat.size[0],boat.size[2])):
			courier_boat.queue_free()
			courier_boat=null
			courier_failed=true
		else:
			courier_boat.set_swimmer_visual(player.get_child(1))
	if not entered and not (marine and (marine.aboard or marine.swimming)):
		if courier_boat and Vector2(b.x,b.z).distance_to(Vector2(focus.x,focus.z))<180:
			marine=courier_boat
		elif harbour_boat:
			marine=harbour_boat

func reset_mission_ride(id:String)->void:
	if not coast_mission:return
	if id==coast_mission.vehicle_id("land") and quarry_truck:
		var spec:Dictionary=coast_mission.ride("land")
		var p:Vector3=spec.local
		if is_finite(p.y):
			quarry_truck.position=p+Vector3.UP*.08
			quarry_truck.rotation.y=spec.yaw
			quarry_truck.velocity=Vector3.ZERO
	elif id==coast_mission.vehicle_id("boat") and courier_boat:
		courier_boat.reset(player)
	elif id==coast_mission.vehicle_id("helicopter") and flight:
		var spec:Dictionary=north_specs.helicopter
		var home:Vector3=spec.local
		# The homing sector may be streamed out at the Beacon depot. Its home
		# height was recorded before the native craft was created.
		home.y=flight.home_height
		if flight.aboard:flight.release(player)
		flight.craft.position=home
		flight.craft.rotation.y=float(spec.yaw)
		flight.craft.velocity=Vector3.ZERO
		flight.grounded=true
		flight.speed=0.0
		flight.climb_speed=0.0

func retry_coast_handoff()->void:
	if travelling or not coast_mission or not coast_mission.stranded:return
	# Resolve a dry arrival out of the carrier's collision volume, not out
	# at the waypoint where the passenger ran out of time.
	var branch:String=coast_mission.branch
	if coast_mission.retry().is_empty():return
	var landing:Vector3=coast_mission.site("choose").position
	if branch=="helicopter":
		var home:Dictionary=north_specs.helicopter
		landing=home.local+Vector3(4.0,0,0).rotated(Vector3.UP,float(home.yaw))
	else:
		for dock in world_data.docks:
			if dock.id=="north-transfer":
				landing=Vector3(dock.start[0],0,dock.start[1])
				break
	marine=harbour_boat if branch=="helicopter" else courier_boat
	await visit_region(["North Headland retry",landing.x,landing.z])

func car_condition()->float:
	return float(sedan.get_meta("condition",100.0))

func car_model()->String:
	if sedan==quarry_truck:return "quarry-pickup"
	if is_instance_valid(sedan) and sedan.has_meta("garage_model"):return String(sedan.get_meta("garage_model"))
	return "family-sedan"

func garage_balance()->int:
	return maxi(0,(int(coast_mission.earned) if coast_mission else 0)+(int(descent.earnings) if descent else 0)+iron_recovery.earned()-int(garage.spent))

func at_pinecrest_garage()->bool:
	if not coast_mission or not garage_pin.is_finite():return false
	var f:Vector3=current_focus().position
	if Vector2(f.x,f.z).distance_squared_to(garage_pin)>garage.RADIUS*garage.RADIUS:return false
	var site:Dictionary=coast_mission.site("garage")
	if not site.has("position"):return false
	var p:Vector3=site.position
	return absf(f.y-p.y)<5.0

func use_garage()->bool:
	if not at_pinecrest_garage() or not coast_mission.stage.is_empty() or (descent and descent.active):return false
	if not coast_mission.garage_unlocked:
		atlas_notice="Complete North Coast Run to unlock Pinecrest Garage"
	elif not entered or (ferry and ferry.carrying):
		atlas_notice="Bring a road vehicle into the service bay"
	elif absf(speed)>1.5 or not sedan.is_on_floor():
		atlas_notice="Stop in the service bay first"
	elif Input.is_action_pressed("sprint"):
		var earned:int=int(coast_mission.earned)+(int(descent.earnings) if descent else 0)+iron_recovery.earned()
		atlas_notice=garage.install(car_model(),earned)
	elif car_condition()<99.9:
		sedan.set_meta("condition",100.0)
		atlas_notice="Repaired at Pinecrest · Free"
	else:
		atlas_notice="Already at full condition"
	return true

func vehicle_state()->Dictionary:
	if mobility_plane and mobility_plane.aboard:
		return {"id":"fleet-light-aircraft","kind":"aircraft","speed":mobility_plane.speed,"grounded":mobility_plane.grounded}
	if mobility_bikes and mobility_bikes.active_actor()!=null:return mobility_bikes.ride_state()
	if flight and flight.aboard:
		return {"id":coast_mission.vehicle_id("helicopter"),"kind":"helicopter","speed":maxf(absf(flight.speed),absf(flight.climb_speed)),"grounded":flight.grounded}
	if marine and marine.aboard:
		var mobility_id:String=mobility_water.active_id() if mobility_water else ""
		var id:String=coast_mission.vehicle_id("boat") if coast_mission and marine==courier_boat else "sunport-speedboat"
		return {"id":mobility_id if not mobility_id.is_empty() else id,"kind":"boat","speed":marine.boat_speed}
	if entered:
		var id:="sunport-sedan"
		if coast_mission and sedan==quarry_truck:id=coast_mission.vehicle_id("land")
		elif is_instance_valid(sedan) and sedan.has_meta("vehicle_id"):id=String(sedan.get_meta("vehicle_id"))
		return {"id":id,"kind":"land","speed":speed,"grounded":sedan.is_on_floor(),"yaw":sedan.rotation.y,"asset":String(sedan.get_meta("vehicle_asset","")) if is_instance_valid(sedan) else ""}
	return {}

func place_descent_car(p:Vector3,yaw:float)->void:
	if not entered:return
	stream.prime(p)
	sedan.position=p+Vector3.UP*.09
	sedan.rotation.y=yaw
	sedan.velocity=Vector3.ZERO
	speed=0
	planar=Vector3.ZERO
	steering=0

func update_descent_atmosphere()->void:
	if descent.active and descent.variant=="night" and descent_weather_saved<0:
		descent_weather_saved=weather.index
		descent_night_saved=weather.night
		descent_hour_saved=float(weather.cycle.hour) if weather.timed() else -1.0
		if weather.timed():
			weather.cycle_paused=true
			weather.set_clock_hour(23.0)
		elif not weather.night:weather.toggle_night()
		for i in range(4):
			if weather.index==1:break
			weather.next_weather()
	elif descent_weather_saved>=0 and not descent.active:
		for i in range(4):
			if weather.index==descent_weather_saved:break
			weather.next_weather()
		if weather.timed() and descent_hour_saved>=0.0:
			weather.set_clock_hour(descent_hour_saved)
			weather.cycle_paused=false
		elif weather.night!=descent_night_saved:weather.toggle_night()
		descent_weather_saved=-1
		descent_hour_saved=-1.0

func update_mission_marker()->void:
	var target:Dictionary={}
	if descent and descent.active:target=descent.target()
	elif coast_mission and not coast_mission.stage.is_empty():target=coast_mission.guidance()
	elif entered and garage_pin.is_finite() and Vector2(sedan.position.x,sedan.position.z).distance_squared_to(garage_pin)<45.0*45.0:
		target=coast_mission.site("garage")
	elif last_light.stage<4 and not entered and island_name(player.position).begins_with("SALTWICK"):
		var stop:Vector2=last_light.point()
		var y:=floor_ray(stop)
		target={"position":Vector3(stop.x,y,stop.y),"name":last_light.LABELS[last_light.stage]}
	elif iron_recovery.stage<3 and not entered and island_name(player.position).begins_with("IRONHAVEN"):
		var stop:Vector2=iron_recovery.point()
		target={"position":Vector3(stop.x,floor_ray(stop),stop.y),"name":["Recovery order","Relay crate","Harbour handover"][iron_recovery.stage]}
	elif job==1 and not (marine and (marine.aboard or marine.swimming)) and not (flight and flight.aboard):
		var stop:Array=map.pois[job]
		var y:float=floor_ray(Vector2(stop[1],stop[2]))
		var text:="Pick up at Food Row" if job==0 else "Drop off at Working Quay"
		target={"position":Vector3(stop[1],y,stop[2]),"name":text}
	if not target.has("position"):
		active_marker.hide()
		return
	var p:Vector3=target.position
	var focus:=current_focus().position
	var range_m:=230.0 if coast_mission and coast_mission.branch=="boat" and marine and marine.aboard else 122.0
	if not is_finite(p.y) or focus.distance_squared_to(p)>range_m*range_m:
		active_marker.hide()
		return
	active_marker.text="◆  %s" % target.name
	active_marker.pixel_size=.0085 if target.name in ["Pinecrest Garage","Relay crate","Harbour handover","Recovery order"] else .013
	active_marker.position=p+Vector3.UP*2.8
	active_marker.show()

func use_delivery() -> void:
	if entered or not player.is_on_floor() or (marine and (marine.aboard or marine.swimming)) or (flight and flight.aboard):
		return
	var spot:=Vector2(player.position.x,player.position.z)
	var depot:Array=map.pois[0]
	var quay:Array=map.pois[1]
	if job==0 and spot.distance_to(Vector2(depot[1],depot[2]))<6:
		job=1
		store_delivery_state()
		destination=1
	elif job==1 and spot.distance_to(Vector2(quay[1],quay[2]))<4:
		job=2
		starter_complete_seconds=6.0
		store_delivery_state()
		destination=-1
	if atlas:
		atlas.focus_site=destination

func load_delivery_state() -> int:
	var save:=ConfigFile.new()
	return clampi(int(save.get_value("sunport","delivery",0)),0,2) if save.load(progress_path)==OK else 0

func store_delivery_state() -> void:
	var save:=ConfigFile.new()
	save.set_value("sunport","delivery",job)
	if save.save(progress_path)!=OK:
		push_warning("Sunport delivery could not save on this machine")

func ground_actor(body:CharacterBody3D,dt:float) -> void:
	body.velocity.y=-1.0 if body.is_on_floor() else body.velocity.y-22*dt
	body.move_and_slide()

func drive(dt:float,throttle:float,steer:float,brake:bool) -> void:
	var profile:Dictionary=land_handling(sedan)
	var tuned:bool=garage.tuned.has(car_model())
	var power:=lerpf(.65,1.0,car_condition()/100.0)
	var max_speed:=float(profile.max_speed)*(1.10 if tuned else 1.0)
	var reverse:=float(profile.reverse)
	var target:=throttle*(max_speed if throttle>0 else reverse)*power
	var opposing:=target*speed<0
	var accel:=float(profile.accel)*(1.14 if tuned else 1.0)*power
	var rate:=25.0 if opposing else (accel if absf(throttle)>.02 else float(profile.coast))
	speed=move_toward(speed,target,dt*rate)
	var turn_limit:=lerpf(float(profile.max_steer),float(profile.fast_steer),minf(absf(speed)/maxf(1.0,max_speed),1.0))
	steering=move_toward(steering,steer*turn_limit,dt*float(profile.steer_rate))
	var fwd:=sedan.basis.z
	var on_floor:=sedan.is_on_floor()
	if on_floor:
		var wheelbase:=float(sedan.get_meta("visual_wheelbase",float(profile.wheelbase)))
		var probe_half:=clampf(wheelbase*.5,.8,3.0)
		var front_y:=height_at(sedan.position.x+fwd.x*probe_half,sedan.position.z+fwd.z*probe_half)
		var rear_y:=height_at(sedan.position.x-fwd.x*probe_half,sedan.position.z-fwd.z*probe_half)
		if is_finite(front_y) and is_finite(rear_y):
			# Uphill grades pull speed back, downhill grades add a gentle gravity assist.
			var grade:=clampf((front_y-rear_y)/maxf(1.0,probe_half*2.0),-.55,.55)
			speed=clampf(speed-grade*6.5*dt,-maxf(reverse,max_speed),maxf(reverse,max_speed))
	if brake:
		speed=move_toward(speed,0,dt*float(profile.brake))
	if absf(speed)>.30 and on_floor:
		sedan.rotate_y(-tan(steering)*speed*dt/float(profile.wheelbase))
	fwd=sedan.basis.z
	var prev:=sedan.position
	var wet:float=weather.wet if weather else 0.0
	var snow:float=weather.cold if weather else 0.0
	var grip:float=(float(profile.brake_grip) if brake else float(profile.grip))*(1.0-maxf(wet*.19,snow*.31))
	planar=planar.lerp(fwd*speed,1.0-exp(-grip*dt))
	sedan.velocity.x=planar.x
	sedan.velocity.z=planar.z
	var before_speed:=absf(speed)
	ground_actor(sedan,dt)
	var travel:=Vector2(sedan.position.x-prev.x,sedan.position.z-prev.z).length()
	collision_cooldown=maxf(0.0,collision_cooldown-dt)
	if sedan.get_slide_collision_count()>0:
		var motion_dir:=Vector3(fwd.x,0,fwd.z)*signf(speed)
		var intended:=Vector3(planar.x,0,planar.z)
		var travel_dir:=intended.normalized() if intended.length_squared()>.0001 else (motion_dir.normalized() if motion_dir.length_squared()>.0001 else Vector3.ZERO)
		var block_into:=0.0
		for i in sedan.get_slide_collision_count():
			var hit:=sedan.get_slide_collision(i)
			var n:=hit.get_normal()
			if absf(n.y)>=.62:continue
			var flat:=Vector3(n.x,0,n.z)
			if flat.length_squared()<.0001:continue
			flat=flat.normalized()
			var into:=0.0
			if travel_dir!=Vector3.ZERO:into=maxf(into,-travel_dir.dot(flat))
			if motion_dir.length_squared()>.0001:into=maxf(into,-motion_dir.normalized().dot(flat))
			if into>.05:block_into=maxf(block_into,into)
		if block_into>.05:
			var impact:=before_speed*block_into
			if impact>4.5 and collision_cooldown<=0.0:
				sedan.set_meta("condition",maxf(25.0,car_condition()-clampf((impact-4.0)*1.2,2.0,24.0)))
				collision_cooldown=.35
			# Glancing contacts slide; head-on impacts shed most speed.
			speed*=clampf(1.0-block_into*.52,.28,.94)
			if block_into>.72 and absf(speed)<1.0:speed=0.0
			planar=Vector3(sedan.velocity.x,0,sedan.velocity.z)
	update_sedan_visual(fwd,travel,dt)
	player.position=sedan.position

func update_sedan_visual(_fwd:Vector3,travel:float,dt:float) -> void:
	if not is_instance_valid(sedan_visual):return
	var radius:=float(sedan.get_meta("wheel_radius",.31))
	wheel_spin=fposmod(wheel_spin+travel*signf(speed)/maxf(.12,radius),TAU)
	ground_vehicle_visual(sedan,dt,-steering*clampf(absf(speed)*.007,0,.12),wheel_spin,steering)

## Cached tyre rig of a land vehicle's model, read while the model is at rest.
func wheel_rig(body:Node3D)->Dictionary:
	if not is_instance_valid(body) or body.get_child_count()<2:return {}
	var model:=body.get_child(1) as Node3D
	if model==null:return {}
	if not model.has_meta("wheel_rig"):
		model.set_meta("rest_transform",model.transform)
		model.set_meta("wheel_rig",VehicleGround.rig(model))
	return model.get_meta("wheel_rig")

## Seats a land vehicle's model so every tyre rests on the road under it.
## The physics body is untouched: its box collider rides on the road while
## the model is placed on the plane fitted through the four tyre contacts,
## so crests, dips, crossfall and kerb ramps no longer float or bury tyres.
func ground_vehicle_visual(body:CharacterBody3D,dt:float,lean:=0.0,spin:=0.0,steer:=0.0)->bool:
	if "--wheel-contact-off" in OS.get_cmdline_user_args():return false
	var r:=wheel_rig(body)
	if r.is_empty():return false
	var model:=body.get_child(1) as Node3D
	var rest:Transform3D=model.get_meta("rest_transform")
	var patches:PackedVector3Array=[]
	for p in r.patches:patches.append(rest*p)
	var yaw:=body.global_rotation.y
	var exclude:Array[RID]=[body.get_rid(),player.get_rid()]
	var guess:Basis=body.get_meta("ground_tilt",Basis.IDENTITY)
	var hit:=VehicleGround.fit(get_world_3d().direct_space_state,body.global_position,yaw,patches,exclude,VehicleGround.SOLID_MASK,guess)
	body.set_meta("ground_tilt",hit.get("basis",Basis.IDENTITY))
	var residual:=PackedFloat32Array()
	residual.resize(r.wheels.size())
	var target:=rest
	# Airborne (jump, kerb launch, falling off a quay): the model stays with the
	# body instead of snapping to ground found up to 2.4 m below it. On steep
	# slopes move_and_slide drops the floor for single ticks and the flat box
	# rides high on its edge, so only a sustained loss of floor counts.
	var air_time:=0.0 if body.is_on_floor() else float(body.get_meta("air_time",0.0))+minf(dt,.1)
	body.set_meta("air_time",air_time)
	var airborne:=air_time>.25 and not hit.is_empty() and body.global_position.y+.08-float(hit.y)>.4
	if not hit.is_empty() and not airborne:
		var contact:=Transform3D(Basis(Vector3.UP,yaw)*hit.basis*Basis(Vector3.BACK,lean),Vector3(body.global_position.x,hit.y,body.global_position.z))
		# Model space -> contact frame: tyre bottoms on y=0.
		var seat:=Transform3D(rest.basis,Vector3(rest.origin.x,-float(r.bottom)*rest.basis.y.y,rest.origin.z))
		target=body.global_transform.affine_inverse()*contact*seat
		var gap:=target.origin.y-rest.origin.y
		# The flat box collider rests on its edge on steep verges, so the model
		# may sit well off the body; beyond this something is wrong, stay put.
		if absf(gap)>1.2:target=rest
		residual=hit.residual
		# Body roll lifts one side; let the suspension keep those tyres down.
		for i in residual.size():
			residual[i]=clampf(residual[i]-float(r.patches[i].x)*sin(lean),-VehicleGround.TRAVEL*1.5,VehicleGround.TRAVEL*1.5)
	# Exact every tick: the plane fit is continuous as the car moves, and any
	# easing lags on grade changes and lifts a tyre. Leaving the air is the
	# only jump, so ease only when coming back from rest (dt<1 and far off).
	var k:=1.0 if dt>=1.0 or model.transform.basis.y.angle_to(target.basis.y)<.2 else minf(1.0,dt*20.0)
	var eased:=model.transform.basis.orthonormalized().slerp(target.basis.orthonormalized(),k)
	model.transform=Transform3D(eased,target.origin)
	VehicleGround.pose_wheels(r,residual,spin,steer,VehicleGround.TRAVEL*1.5)
	return not hit.is_empty()

## Settles parked land vehicles near the camera once they stop moving.
func settle_parked_vehicles(focus:Vector3,dt:float)->void:
	parked_settle_age+=dt
	if parked_settle_age<.5:return
	parked_settle_age=0.0
	for body in land_vehicles:
		if not is_instance_valid(body) or (entered and body==sedan):continue
		if body.global_position.distance_squared_to(focus)>70.0*70.0:continue
		# Parked bodies may never have run move_and_slide (is_on_floor() stays
		# false), so rely on the tyre rays: no ground under them, no change.
		if body.has_meta("ground_settled_at") and body.get_meta("ground_settled_at").distance_squared_to(body.global_position)<.0004:continue
		if ground_vehicle_visual(body,1.0):body.set_meta("ground_settled_at",body.global_position)

func can_enter_land_car(ride:CollisionObject3D)->bool:
	if not is_instance_valid(ride) or not is_instance_valid(player):return false
	var dims:=vehicle_model_dims(ride)
	var rel:=ride.to_local(player.global_position)
	var half_len:=maxf(2.1,dims.z*.5)
	var half_width:=maxf(1.0,dims.x*.5)
	if absf(rel.y)>maxf(1.20,dims.y*.55+.65):return false
	if absf(rel.z)>half_len+1.45:return false
	if absf(rel.x)>maxf(3.45,half_width+2.25):return false
	var side_sign:=1.0 if rel.x>=0.0 else -1.0
	var collision_half:=collision_dims_of(ride).x*.5
	if collision_half<.45:collision_half=dims.x*.45
	var door_z:=clampf(rel.z,-maxf(1.1,half_len-1.1),maxf(1.1,half_len-1.1))
	var door_height:=clampf(dims.y*.55,.80,1.70)
	var door:=ride.to_global(Vector3(side_sign*collision_half,door_height,door_z))
	var path:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*.95,door,1,[ride.get_rid(),player.get_rid()])
	return ride.get_world_3d().direct_space_state.intersect_ray(path).is_empty()

func try_exit_land_car()->bool:
	if absf(speed)>1.5:return false
	var dims:=vehicle_model_dims(sedan)
	var collision:=collision_dims_of(sedan)
	var col_half_w:=collision.x*.5 if collision.x>.5 else dims.x*.45
	var col_half_l:=collision.z*.5 if collision.z>.5 else dims.z*.45
	var half_l:=maxf(col_half_l,dims.z*.5)
	var side_offset:=maxf(1.68,col_half_w+.76+maxf(0.0,dims.x*.5-col_half_w))
	var ground_ref:=sedan.global_position.y+.08
	var space:=sedan.get_world_3d().direct_space_state
	var offsets:Array[Vector3]=[]
	var side_axis:=sedan.global_basis.x
	var forward_axis:=sedan.global_basis.z.normalized()
	for side in [1.0,-1.0]:
		for fore in [0.0,-half_l*.52,half_l*.52]:
			offsets.append(side_axis*side*side_offset+forward_axis*fore)
	for end in [1.0,-1.0]:
		offsets.append(forward_axis*end*(maxf(col_half_l,half_l)+maxf(.82,.32*dims.z)))
	var max_step:=clampf(dims.y*.20,.35,.60)
	for offset in offsets:
		var p:=sedan.global_position+offset
		var top:=Vector3(p.x,sedan.global_position.y+dims.y+2.4,p.z)
		var bottom:=Vector3(p.x,sedan.global_position.y-2.0,p.z)
		var ground_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(top,bottom,3,[sedan.get_rid(),player.get_rid()]))
		if ground_hit.is_empty():continue
		var ground:Vector3=ground_hit.position
		if ground.y<float(map.sea)+.18 or ground_hit.normal.y<.66:continue
		var step:=ground.y-ground_ref
		if step<-.75 or step>max_step:continue
		var path_from:=sedan.global_position+Vector3.UP*clampf(dims.y*.45,.6,1.25)+offset.normalized()*maxf(.4,col_half_w*.35)
		var path_ray:=PhysicsRayQueryParameters3D.create(path_from,Vector3(p.x,ground.y+.9,p.z),3,[sedan.get_rid(),player.get_rid()])
		if not space.intersect_ray(path_ray).is_empty():continue
		var params:=PhysicsShapeQueryParameters3D.new()
		params.shape=player.get_child(0).shape
		params.transform=Transform3D(Basis.IDENTITY,Vector3(p.x,ground.y+.92,p.z))
		params.exclude=[sedan.get_rid(),player.get_rid()]
		if not space.intersect_shape(params,1).is_empty():continue
		entered=false
		speed=0.0
		planar=Vector3.ZERO
		steering=0.0
		collision_cooldown=0.0
		sedan.velocity=Vector3.ZERO
		if sounds:sounds.toggle_door()
		player.position=Vector3(p.x,ground.y+.045,p.z)
		player.velocity=Vector3.ZERO
		player_yaw=sedan.rotation.y
		player.show()
		player.collision_layer=1
		player.collision_mask=1
		return true
	return false

func toggle_seat() -> void:
	if not entered:
		if not player.is_on_floor() or (marine and (marine.swimming or marine.aboard)) or (flight and flight.aboard):
			return
		var best_body:CharacterBody3D=null
		var best_driver:Variant=null
		var best_dist:=INF
		for candidate in land_vehicles:
			if not is_instance_valid(candidate):continue
			var dist:=player.position.distance_to(candidate.global_position)
			if dist>14.0 or dist>=best_dist:continue
			if not can_enter_land_car(candidate):continue
			best_dist=dist
			best_body=candidate
			best_driver=null
		if traffic:
			for driver in traffic.active.duplicate():
				if driver.hijacked or not is_instance_valid(driver.body):continue
				var body:Node3D=driver.body
				var dist:=player.position.distance_to(body.global_position)
				if dist>maxf(10.0,float(driver.dims.z)*.5+4.0) or dist>=best_dist:continue
				if not can_enter_land_car(body as CollisionObject3D):continue
				best_dist=dist
				best_body=null
				best_driver=driver
		if best_driver!=null:
			board_ambient_driver(best_driver)
			return
		if best_body==null:return
		activate_car(best_body)
		if best_body.has_meta("fleet_name"):best_body.set_meta("fleet_taken",true)
		speed=0.0
		planar=Vector3.ZERO
		steering=0.0
		entered=true
		if sounds:sounds.toggle_door()
		player.hide()
		player.collision_layer=0
		player.collision_mask=0
		cam_orbit=0
		return
	try_exit_land_car()

func animate_player(walk:bool,run:=false,ground_speed:=-1.0) -> void:
	if not clips:
		return
	var wish:="run" if walk and run else ("walk" if walk else "idle")
	if wish=="run":
		var available:=false
		for name in clips.get_animation_list():
			if "run" in name.to_lower():available=true
		if not available:wish="walk"
	var playback:=1.4 if run and wish=="walk" else 1.0
	if walk and ground_speed>=0.0:
		playback*=clampf(ground_speed/(7.1 if run else 4.45),.44,1.25)
	clips.speed_scale=playback
	for clip in clips.get_animation_list():
		if wish in clip.to_lower():
			if clips.current_animation!=clip:
				clips.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
				clips.play(clip,.14)
			return

func reset_run() -> void:
	if mobility_bikes and mobility_bikes.active_actor()!=null:mobility_bikes.release(player)
	if mobility_plane and mobility_plane.aboard:mobility_plane.reset(player)
	if mobility_qa and streamed and not stream.ready_at(sedan_home):stream.prime(sedan_home)
	if ferry:ferry.reset_passenger()
	if flight and flight.aboard:flight.release(player)
	if marine:marine.reset(player)
	if is_instance_valid(sedan) and sedan!=family_sedan:sedan.velocity=Vector3.ZERO
	activate_car(family_sedan)
	collision_cooldown=0.0
	planar=Vector3.ZERO
	steering=0
	sedan.position=sedan_home
	sedan.rotation.y=-PI/2
	sedan.velocity=Vector3.ZERO
	player.position=sedan_home+Vector3(0,.1,-3.2)
	player.velocity=Vector3.ZERO
	player.show()
	player.collision_layer=1
	player.collision_mask=1
	player_yaw=-PI/2
	cam_orbit=0
	entered=false
	parked=false
	speed=0

func warm_renderer()->void:
	var began:=Time.get_ticks_usec()
	var veil:=CanvasLayer.new()
	veil.layer=100
	add_child(veil)
	var tint:=ColorRect.new()
	tint.color=Color("#112531")
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(tint)
	var title:=Label.new()
	title.text="TEVY BAY   /   DOWNHILL\nPreparing Sunport Harbour…"
	title.position=Vector2(46,48)
	title.add_theme_font_size_override("font_size",26)
	veil.add_child(title)
	var restore:=camera.global_transform
	var viewpoints:Array[Vector3]=[Vector3(64,3.8,-22),Vector3(64,3.8,-22),player.position+Vector3(0,3.0,0),player.position+Vector3(0,3.0,0)]
	if "--test-drive-views" in OS.get_cmdline_user_args():
		viewpoints[0]=Vector3(64,3.8,-13.5)
		viewpoints[1]=Vector3(64,3.8,-30.5)
	var directions:Array[Vector3]=[Vector3(0,-.14,-1),Vector3(0,-.14,1),Vector3(1,-.10,0),Vector3(-1,-.10,0)]
	if "--test-drive-views" in OS.get_cmdline_user_args():
		directions[0]=Vector3(0,-.33,-1)
		directions[1]=Vector3(0,-.33,1)
	for i in viewpoints.size():
		camera.position=viewpoints[i]
		camera.look_at(camera.position+directions[i])
		# Two actual draws in the main viewport warm the same Godot/driver
		# variants used by play. Do not prewarm unloaded regions.
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
	if fleet and not "--fleet-cold" in OS.get_cmdline_user_args():
		var deadline:=Time.get_ticks_msec()+700
		while fleet.waiting_for_nearby(player.position) and Time.get_ticks_msec()<deadline:
			await get_tree().physics_frame
		# Render the starting rides once under the veil on the real viewport.
		# Invisible/offscreen instances would not exercise first-draw pipelines.
		for ride:Node3D in fleet.bodies.values():
			if not is_instance_valid(ride):continue
			var at:=ride.position+Vector3.UP*.9
			camera.position=at+ride.basis*Vector3(4.0,1.6,5.4)
			camera.look_at(at)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
	camera.global_transform=restore
	await RenderingServer.frame_post_draw
	veil.queue_free()
	warm_ms=float(Time.get_ticks_usec()-began)/1000
	warming=false
	if "--profile-sunport" in OS.get_cmdline_user_args():print("STARTUP WARM %.1f ms" % warm_ms)

func current_focus()->Node3D:
	var pilot_ride:=mobility_actor()
	if pilot_ride:return pilot_ride
	if flight and flight.aboard:return flight.craft
	if marine and marine.aboard:return marine.boat
	return sedan if entered else player

func configure_cab_camera(on:bool)->void:
	if on and cab_camera==null:
		cab_camera=preload("res://graphics_cab_camera.gd").new()
		cab_camera.bind(self)
	if cab_camera:cab_camera.configure(on)

func cycle_gameplay_camera()->void:
	if cab_camera and is_instance_valid(cab_camera.mounted):
		cab_camera.close()
		close_camera=false
		return
	if cab_camera and close_camera and cab_camera.open():return
	close_camera=not close_camera

func update_camera(dt:float) -> void:
	if cab_camera and cab_camera.step(dt):return
	var target:=current_focus()
	var motorized:bool=entered or mobility_actor()!=null or (marine!=null and marine.aboard) or (flight!=null and flight.aboard)
	var yaw:=(target.rotation.y if motorized else player_yaw)+cam_orbit
	var behind:=Vector3(-sin(yaw),0,-cos(yaw))
	var aim:=target.position+Vector3.UP*(1.0 if motorized else 1.25)
	var ideal:=aim+behind*(3.4 if close_camera else (8.5 if motorized else 4.8))+Vector3.UP*(2.8 if motorized else 1.0)
	var excluded:Array[RID]=[sen_rid(),player.get_rid()]
	if mobility_qa and target is CollisionObject3D:excluded.append(target.get_rid())
	var q:=PhysicsRayQueryParameters3D.create(aim,ideal,1,excluded)
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		ideal=hit.position+(aim-hit.position).normalized()*.30
	camera.position=camera.position.lerp(ideal,minf(dt*10,1))
	var cinematic:bool=native_graphics!=null and native_graphics.active==3
	var road_speed:float=absf(speed) if entered else 0.0
	var target_fov:=64.0+smoothstep(11.1,28.0,road_speed)*4.5 if cinematic else 64.0
	if cinematic or absf(camera.fov-64.0)>.015:
		camera.fov=lerpf(camera.fov,target_fov,minf(1.0,dt*4.0))
	if camera.position.distance_to(aim)>.01:
		camera.look_at(aim)

func sen_rid()->RID:
	return sedan.get_rid()

func hud() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	layer.process_mode=Node.PROCESS_MODE_ALWAYS
	game_hud=Control.new()
	game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(game_hud)
	hud_map=preload("res://ui/minimap.gd").new()
	game_hud.add_child(hud_map)
	hud_map.configure(self)
	var top:=PanelContainer.new()
	top.position=Vector2(18,18)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#171d20de")
	style.border_color=Color("#f2c477")
	style.border_width_left=3
	style.content_margin_left=16
	style.content_margin_right=17
	style.content_margin_top=8
	style.content_margin_bottom=8
	top.add_theme_stylebox_override("panel",style)
	game_hud.add_child(top)
	top.hide()
	label=Label.new()
	label.add_theme_font_size_override("font_size",18)
	top.add_child(label)
	hint=Label.new()
	hint.position=Vector2(25,65)
	hint.add_theme_color_override("font_shadow_color",Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x",1)
	hint.add_theme_constant_override("shadow_offset_y",2)
	game_hud.add_child(hint)
	hint.hide()
	atlas=preload("res://harbour_map.gd").new()
	atlas.configure(map)
	atlas.archipelago_playable=streamed
	if sunport_tidewalk:
		atlas.local_walks.append(PackedVector2Array(sunport_tidewalk.ROUTE))
		atlas.local_walks.append(PackedVector2Array(marina_forecourt.WALK))
		atlas.local_walks.append(PackedVector2Array(sunport_tidewalk.MARINA_ROUTE))
		atlas.local_walks.append(PackedVector2Array([Vector2(99,16.9),sunport_tidewalk.MARINA_COURT]))
		var close_walk:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport-tideworks.json"))
		var passage:=PackedVector2Array()
		for point in close_walk.walk:passage.append(Vector2(point[0],point[1]))
		atlas.local_walks.append(passage)
		atlas.local_walks.append(PackedVector2Array([Vector2(24.25,-9.95),Vector2(.3,-8.9),Vector2(.3,9.1),Vector2(15.5,10.4)]))
	if streamed:
		atlas.arrivals=world_data.pois.duplicate()
		if marina_forecourt:atlas.arrivals.append(["East Marina · Harbour Court",marina_forecourt.ARRIVAL.x,marina_forecourt.ARRIVAL.y])
		atlas.arrivals.append_array([
			["Basantapur Heritage Island",770,-469],
			["Basantapur · Hanuman Dhoka",864,-482.5],
			["Basantapur · Kumari Ghar",807,-558.5],
			["Basantapur · Taleju approach",921,-449.5],
			["Basantapur · Maru Square",841,-602.5],
			["Saltwick · Old Main Road",-247,398],
			["Saltwick: Last Light",last_light.data.stops[0][0],last_light.data.stops[0][1]],
			["Ironhaven · Freight Yard",227,424],
			["Ironhaven · Freight Recovery",iron_recovery.ARRIVAL.x,iron_recovery.ARRIVAL.y],
			["Pinecrest · Ridge Green",-28.5,-1151.3],
			["Sunport · Tideworks Passage",24.25,-9.95],
			["Sunport · Tidewalk",47.5,20.15],
		])
		if mobility_bikes:
			var picks:Dictionary=mobility_bikes.get_script().get_script_constant_map().get("SPECS",{})
			for spec:Dictionary in picks.values():
				var a:Vector2=spec.p+Vector2(cos(spec.yaw),-sin(spec.yaw))*2.15
				atlas.arrivals.append(["QA · "+String(spec.name),a.x,a.y])
		if mobility_water:
			for spec:Dictionary in mobility_water.sites.values():
				for dock:Dictionary in world_data.docks:
					if dock.id==spec.dock:
						var land:=Vector2(dock.start[0],dock.start[1])
						var seaward:=Vector2(dock.end[0],dock.end[1])
						var a:=land+(land-seaward).normalized()*3.0
						atlas.arrivals.append(["QA · "+String(spec.name)+" landing",a.x,a.y])
						break
		if mobility_plane:
			var home:Vector2=mobility_plane.get_script().get_script_constant_map()["HOME"]
			atlas.arrivals.append(["QA · Palm Light Aircraft",home.x+3.0,home.y+.4])
		if ferry and ferry.ready_to_sail:
			for port in [0,1]:
				var approach:Vector2=ferry.car_terminal(port)
				atlas.arrivals.append(["Sunport Car Ferry Ramp" if port==0 else "Palm Car Ferry Ramp",approach.x,approach.y])
		if coast_mission:
			var service:Dictionary=coast_mission.site("garage")
			atlas.arrivals.append(["Pinecrest Garage",service.position.x,service.position.z])
			var dispatch:Dictionary=coast_mission.site("start")
			atlas.arrivals.append(["North Coast Run Dispatch",dispatch.position.x,dispatch.position.z])
		if descent:
			var grid:Dictionary=descent.site("grid")
			if grid.has("position"):atlas.arrivals.append(["Pinecrest Descent Grid",grid.position.x,grid.position.z])
	layer.add_child(atlas)
	atlas.hide()
	perf=Label.new()
	perf.position=Vector2(20,122)
	perf.hide()
	game_hud.add_child(perf)
	settings=preload("res://native_settings.gd").new()
	layer.add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var qa:=OS.get_cmdline_user_args()
	if native_graphics:settings.graphics_changed.connect(native_graphics.apply_profile)
	settings.configure("/tmp/tevy-settings-%d.cfg" % OS.get_process_id() if (mobility_qa or "--qa-first-job" in qa or "--qa-standalone" in qa or "--smoke" in qa or "--qa-graphics" in qa) else "user://tevy_native_settings.cfg",native_graphics!=null)
	starter_panel=PanelContainer.new()
	game_hud.add_child(starter_panel)
	starter_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	starter_panel.offset_left=-292
	starter_panel.offset_right=-18
	starter_panel.offset_top=18
	starter_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	starter_panel.add_theme_stylebox_override("panel",style)
	var items:=VBoxContainer.new()
	items.mouse_filter=Control.MOUSE_FILTER_IGNORE
	items.add_theme_constant_override("separation",5)
	starter_panel.add_child(items)
	starter_heading=Label.new()
	starter_heading.add_theme_font_size_override("font_size",15)
	starter_heading.add_theme_color_override("font_color",Color("#f2c477"))
	items.add_child(starter_heading)
	starter_detail=Label.new()
	starter_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	starter_detail.add_theme_font_size_override("font_size",15)
	items.add_child(starter_detail)
	pause_menu=preload("res://ui/pause_menu.gd").new()
	layer.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.configure(self)
	layer.move_child(pause_menu,0)
	layer.move_child(settings,-1)

func update_starter_panel(dt:float)->void:
	starter_complete_seconds=maxf(0.0,starter_complete_seconds-dt)
	if (coast_mission and not coast_mission.stage.is_empty()) or (descent and descent.active) or (marine and (marine.aboard or marine.swimming)) or (flight and flight.aboard):
		starter_panel.hide()
		return
	if job==2:
		starter_panel.visible=starter_complete_seconds>0
		if starter_panel.visible:
			starter_heading.text="DELIVERY COMPLETE"
			starter_detail.text="Explore Tevy Bay · M opens the atlas."
		return
	var stop:Array=map.pois[job]
	var here:Vector3=current_focus().position
	var distance:=Vector2(here.x,here.z).distance_to(Vector2(stop[1],stop[2]))
	starter_panel.visible=distance<(6.0 if job==0 else 280.0)
	if not starter_panel.visible:return
	starter_heading.text="OPTIONAL DELIVERY" if job==0 else "DELIVERY  2 / 2"
	if distance<(6.0 if job==0 else 4.0):
		var action_text:="F  Get out to pick up" if job==0 else "F  Get out to hand over"
		if not entered:action_text="J  Pick up cargo" if job==0 else "J  Hand over cargo"
		starter_detail.text=action_text+(" at Food Row" if job==0 else " at Working Quay")
	else:
		starter_detail.text=("Food Row" if job==0 else "Working Quay")+"  ·  %d m
" % roundi(distance)+("Follow the marker" if job==0 else "Take the cargo to the quay on foot.")

func check(ok:bool,reason:String) -> bool:
	if not ok:
		push_error("TEVY_SMOKE FAIL: "+reason)
		get_tree().quit(2)
	return ok

func smoke() -> void:
	for i in range(20):
		await get_tree().physics_frame
	if not check((streamed and stream.active.size()>=5 and total_models==2) or (not streamed and total_models==map.placements.size()+2 and total_models>12),"model imports"):return
	if not check(sedan.is_on_floor() and player.is_on_floor(),"spawn footing"):return
	toggle_seat()
	if not check(entered,"board the sedan"):return
	var start:=sedan.position
	Input.action_press("ahead")
	for i in range(145):
		await get_tree().physics_frame
	Input.action_release("ahead")
	Input.action_press("brake")
	for i in range(60):
		await get_tree().physics_frame
	Input.action_release("brake")
	var traveled:=sedan.position.distance_to(start)
	if not check(traveled>20 and traveled<48 and sedan.is_on_floor(),"drive and brake, distance %.2f" % traveled):return
	toggle_seat()
	if not check(not entered and player.visible,"dry exit"):return
	for i in range(8):
		await get_tree().physics_frame
	if not check(player.is_on_floor(),"exit footing"):return
	var shell:=StaticBody3D.new()
	shell.position=sedan.position+Vector3(-6,0,0)
	add_shape(shell,Vector3(1,3,3),Vector3(0,1.5,0))
	add_child(shell)
	player.position=sedan.position+Vector3(0,.02,-2.4)
	for i in 5:await get_tree().physics_frame
	toggle_seat()
	if not check(entered,"board after exit"):return
	Input.action_press("ahead")
	for i in range(100):
		await get_tree().physics_frame
	Input.action_release("ahead")
	if not check(sedan.position.x>shell.position.x+1.9,"vehicle blocks at a collider"):return
	shell.queue_free()
	reset_run()
	player.position=Vector3(map.finish[0],height_at(map.finish[0],map.finish[1])+.07,map.finish[1])
	for i in 8:await get_tree().physics_frame
	use_delivery()
	if not check(job==1 and destination==1,"accept Food Row delivery"):return
	if not check(await smoke_walk([Vector2(-18, -8.2),Vector2(.3,-8.9),Vector2(.3,9.1),Vector2(-2.5,9.08)]),"walk Food Row to Working Quay"):return
	use_delivery()
	if not check(job==2 and load_delivery_state()==2,"deliver and reload saved progress"):return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress_path))
	if not check(map.pois.size()==6 and map.docks.size()==3 and atlas.minimap!=null and atlas.world_survey.islands.size()>5,"district map, docks, regional survey"):return
	if "--capture" in OS.get_cmdline_user_args():
		reset_run()
		for i in range(15):
			await get_tree().physics_frame
		toggle_seat()
		for i in range(45):
			await get_tree().process_frame
		var intervals: Array[float] = []
		var previous := Time.get_ticks_usec()
		for i in range(180):
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			intervals.append(float(now-previous)/1000)
			previous=now
		intervals.sort()
		print("TEVY_RENDER: %s viewport; median %.2f ms; p99 %.2f ms; worst %.2f ms" % [get_viewport().get_visible_rect().size,intervals[90],intervals[178],intervals[-1]])
		await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		if not check(img.save_jpg("/tmp/Tevy-Godot-Sunport-District.jpg",.91)==OK,"screenshot"):return
		atlas.show()
		atlas.where=Vector2(sedan.position.x,sedan.position.z)
		atlas.heading=sedan.rotation.y
		atlas.focus_site=1
		atlas.queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var chart:=get_viewport().get_texture().get_image()
		if not check(chart.save_jpg("/tmp/Tevy-Godot-Sunport-Atlas.jpg",.93)==OK,"atlas screenshot"):return
		atlas.regional=true
		atlas.queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var regional:=get_viewport().get_texture().get_image()
		if not check(regional.save_jpg("/tmp/Tevy-Godot-Regional-Survey.jpg",.93)==OK,"regional survey screenshot"):return
	print("TEVY_SMOKE PASS: %d imported instances; %.2f m driven, dry entry/exit, static collision, saved quay delivery, six atlas destinations" % [total_models,traveled])
	get_tree().quit()


func smoke_walk(points:Array[Vector2]) -> bool:
	for point in points:
		var arrived:=false
		for i in range(450):
			var offset:=point-Vector2(player.position.x,player.position.z)
			if offset.length()<.26:
				arrived=true
				break
			player_yaw=atan2(offset.x,offset.y)
			Input.action_press("ahead")
			await get_tree().physics_frame
		Input.action_release("ahead")
		if not arrived:
			push_error("Delivery footpath blocked near %s toward %s" % [player.position,point])
			return false
	return player.is_on_floor()
