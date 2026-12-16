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
var descent_night_saved:=false
var quarry_truck:CharacterBody3D
var family_sedan:CharacterBody3D
var north_specs:Dictionary={}
var courier_failed:=false
var ferry:Node3D
var traffic:Node3D
var people:Node3D
var weather:Node3D
var art:Node
var sea_view:MeshInstance3D
var coastal_graphics:=false
var dock_wood:Material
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
var destination := -1
var job := 0
var wheel_nodes: Array[Node3D]=[]
var wheel_bases: Array[Basis]=[]
var wheel_spin := 0.0
var progress_path := "user://tevy_godot_progress.cfg"
var settings:PanelContainer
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
	iron_recovery.configure("/tmp/tevy-ironhaven-%d.cfg" % OS.get_process_id() if ("--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://ironhaven_freight_recovery.cfg")
	last_light.configure("/tmp/tevy-last-light-%d.cfg" % OS.get_process_id() if ("--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://saltwick_last_light.cfg")
	garage.load_profile("/tmp/tevy-garage-%d.cfg" % OS.get_process_id() if ("--qa-first-job" in boot_args or "--qa-north" in boot_args or "--qa-standalone" in boot_args or "--smoke" in boot_args) else "user://pinecrest_garage.cfg")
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
		stream.configure(world_data)
		stream.prime(Vector3(map.spawn[0],0,map.spawn[1]))
		nav=preload("res://road_nav.gd").new()
		nav.setup()
		build_bridges()
		build_saltwick_deck()
	else:
		ground()
		for p in map.placements:
			prop(p)
	var graphics_args:=OS.get_cmdline_user_args()
	coastal_graphics=streamed and not ("--classic-graphics" in graphics_args) and ("--art-candidate" in graphics_args or RenderingServer.get_current_rendering_method()=="mobile")
	harbour()
	sedan = actor(Vector3(1.88,1.15,4.46),false)
	family_sedan=sedan
	sedan_home = Vector3(map.spawn[0],height_at(map.spawn[0],map.spawn[1])+.1,map.spawn[1])
	sedan.position = sedan_home
	sedan.rotation.y = -PI/2
	sedan_visual=put_model(sedan,map.car)
	activate_car(sedan)
	weather=preload("res://world_weather.gd").new()
	add_child(weather)
	weather.initialize(world_env,sunlight,sedan)
	if coastal_graphics:
		art=preload("res://visual_direction.gd").new()
		add_child(art)
		art.setup(self,sea_view)
	if DisplayServer.get_name()!="headless" and not ("--smoke" in OS.get_cmdline_user_args()):
		sounds=preload("res://soundscape.gd").new()
		add_child(sounds)
	player = actor(Vector3(.65,1.75,.65),true)
	player.position = sedan_home + Vector3(0,.10,-3.2)
	player.rotation.y = player_yaw
	var person := put_model(player,map.player)
	if streamed and ResourceLoader.exists("res://marine.gd"):
		var layer:Script=load("res://marine.gd")
		marine=layer.new()
		add_child(marine)
		var start:=Vector3(3.10,float(map.sea),23.0)
		if not marine.configure(float(map.sea),Callable(self,"water_at"),Callable(self,"shore_height"),start,0.0):
			marine.queue_free()
			marine=null
		elif marine.has_method("set_swimmer_visual"):
			marine.set_swimmer_visual(person)
		harbour_boat=marine
	if streamed and ResourceLoader.exists("res://north_coast_run.gd"):
		var mission:Script=load("res://north_coast_run.gd")
		if mission and mission.can_instantiate():
			coast_mission=mission.new()
			add_child(coast_mission)
			if "--smoke" in OS.get_cmdline_user_args() or "--profile-sunport" in OS.get_cmdline_user_args() or "--qa-north" in OS.get_cmdline_user_args():coast_mission.save_path=""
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
			if "--smoke" in OS.get_cmdline_user_args() or "--qa-north" in OS.get_cmdline_user_args() or "--profile-sunport" in OS.get_cmdline_user_args():descent.save_path=""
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
		if marina_forecourt:traffic.pedestrian_crossing=marina_forecourt.CROSSING
	if streamed and ResourceLoader.exists("res://ambient_people.gd") and not ("--smoke" in OS.get_cmdline_user_args()):
		var script:Script=load("res://ambient_people.gd")
		if script and script.can_instantiate():
			people=script.new()
			add_child(people)
			people.configure(Vector2(map.origin[0],map.origin[1]),Callable(self,"road_height"))


	var anims := person.find_children("*","AnimationPlayer",true,false)
	if not anims.is_empty():
		clips = anims[0]
	camera = Camera3D.new()
	camera.fov = 64
	camera.far = 545
	add_child(camera)
	update_camera(1.0)
	hud()
	if streamed and DisplayServer.get_name()!="headless" and not "--no-prewarm" in OS.get_cmdline_user_args():
		warming=true
		warm_renderer.call_deferred()
	if "--qa-first-job" in OS.get_cmdline_user_args() or "--qa-standalone" in OS.get_cmdline_user_args():
		progress_path="/tmp/tevy-first-job-%d.cfg" % OS.get_process_id()
	if "--smoke" in OS.get_cmdline_user_args():
		progress_path="user://tevy_godot_smoke_progress.cfg"
	else:
		job=load_delivery_state()
		if job<2:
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

func on_dry_foot()->bool:
	return not entered and player.is_on_floor() and not (marine and (marine.aboard or marine.swimming)) and not (flight and flight.aboard) and not (ferry and ferry.carrying)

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
		sunport_tidewalk.setup(dock_wood)
		marina_forecourt=preload("res://sunport_marina_forecourt.gd").new()
		marina_forecourt.name="EastMarinaForecourt"
		add_child(marina_forecourt)
		marina_forecourt.setup(self)

func build_dock(d:Dictionary) -> void:
	if not dock_wood:
		dock_wood=mat(Color("#78614b"))
		if coastal_graphics:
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

func put_model(root:Node3D,asset:String) -> Node3D:
	var packed:=load(asset) as PackedScene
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

func _unhandled_input(event:InputEvent) -> void:
	if atlas and atlas.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode==KEY_TAB:
				atlas.regional=not atlas.regional
				atlas.queue_redraw()
			if atlas.regional and streamed and not atlas.arrivals.is_empty():
				if event.physical_keycode in [KEY_UP,KEY_DOWN]:
					atlas.arrival_index=posmod(atlas.arrival_index+(1 if event.physical_keycode==KEY_DOWN else -1),atlas.arrivals.size())
					atlas.queue_redraw()
				if event.physical_keycode==KEY_ENTER:
					visit_region.call_deferred(atlas.arrivals[atlas.arrival_index])
				if event.physical_keycode==KEY_G:
					nav_extra=atlas.arrivals[atlas.arrival_index]
					destination=-1
					atlas_notice=""
					nav.reset()
					atlas.hide()
			if not atlas.regional and event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_6:
				destination=event.physical_keycode-KEY_1
				nav_extra=[]
				atlas.focus_site=destination
				atlas.queue_redraw()
		starter_panel.hide()
		return
	if settings and settings.visible:return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		cam_orbit-=event.relative.x*.004

func _physics_process(dt:float) -> void:
	if travelling or warming:return
	if Input.is_action_just_pressed("settings"):
		settings.visible=not settings.visible
		atlas.hide()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		return
	if settings.visible:
		if Input.is_action_just_pressed("unlock"):settings.hide()
		return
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
	if Input.is_action_just_pressed("atlas"):
		atlas.visible=not atlas.visible
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if Input.is_action_just_pressed("unlock"):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		atlas.hide()
	if atlas.visible:
		var tracked:=sedan if entered else player
		atlas.where=Vector2(tracked.position.x,tracked.position.z)
		atlas.heading=tracked.rotation.y
		atlas.queue_redraw()
		return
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
	if Input.is_action_just_pressed("night"):
		weather.toggle_night()
	weather.update(dt,current_focus().position)
	if art:art.step(dt)
	if Input.is_action_just_pressed("change_view"):
		close_camera=not close_camera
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
		refresh_north_vehicles(focus.position)
		refresh_iron_cargo(focus.position)
		refresh_iron_handover(focus.position)
		refresh_carried_relay()
		if traffic:
			traffic.tick(dt,focus.position,focus,focus==player and on_dry_foot())
		if people:
			people.minute_of_day=1320 if weather.night else 750
			people.tick(dt,focus.position,focus,traffic)
	if Input.is_action_just_pressed("interact"):
		var used_ferry:bool=false
		if entered and ferry:
			used_ferry=ferry.try_car(sedan,speed)
			if used_ferry and ferry.carrying_car:
				speed=0.0
				planar=Vector3.ZERO
		elif ferry and not (marine and marine.aboard) and not (flight and flight.aboard):
			used_ferry=ferry.try_interact(player)
		var used_flight:bool=not entered and not used_ferry and not (marine and marine.aboard) and flight!=null and flight.interact(player)
		if not used_ferry and not used_flight and (entered or not marine or not marine.toggle_boat(player)):
			toggle_seat()
	var throttle:=Input.get_axis("reverse","ahead")
	var steer:=Input.get_axis("left","right")
	if ferry and (ferry.carrying or ferry.carrying_car):
		if ferry.carrying_car:
			player.position=sedan.position
			speed=0.0
			planar=Vector3.ZERO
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
		animate_player(move.length_squared()>.01 and not swimming,surge)
		if not swimming:
			ground_actor(player,dt)
		if not streamed or stream.active.has(stream.tile(sedan.position)):
			ground_actor(sedan,dt)
	if (player.position.y<float(map.sea)-2.15 and not (flight and flight.aboard) and not entered and (not marine or not marine.aboard and not marine.swimming)) or (entered and sedan.position.y<float(map.sea)-3.0):
		if coast_mission and entered:
			var lost:=vehicle_state()
			lost.flooded=true
			coast_mission.tick(0.0,sedan.position,lost,false)
		reset_run()
	update_camera(dt)
	if coast_mission:
		coast_mission.tick(dt,current_focus().position,vehicle_state(), not entered and not (marine and (marine.aboard or marine.swimming)) and not (flight and flight.aboard) and not (ferry and ferry.carrying) and player.is_on_floor())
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
	label.text=area_title+"    "+("%03d KM/H" % roundi(absf(speed)*3.6) if entered else "ON FOOT")
	if marine and marine.aboard:
		label.text="TEVY BAY   /   BOAT   %03d KM/H" % roundi(absf(marine.boat_speed)*3.6)
	elif marine and marine.swimming:
		label.text="TEVY BAY   /   SWIMMING"
	var close_to_car := player.position.distance_to(sedan.position)<4.2
	hint.text=("Parked in Food Row  •  R Restart" if parked else "WASD Drive  •  Space Brake  •  F Exit  •  V View") if entered else ("F Enter Family Sedan  •  WASD Walk" if close_to_car else "WASD Walk  •  Mouse Look  •  R Reset")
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
			if nav.update(dt,from,to):atlas.road_path=nav.path
			hint.text+=("   |   %s route %d m" % [p[0],roundi(nav.distance)]) if not nav.path.is_empty() else "   |   No road route"
		elif not nav_extra.is_empty():
			hint.text+="   |   %s   %d m" % [p[0],roundi(from.distance_to(to))]
			atlas.road_path=PackedVector2Array()
	
	if flight and flight.aboard:
		label.text="TEVY BAY   /   FLIGHT   %03d M   |   %03d KM/H" % [roundi(flight.craft.position.y),roundi(absf(flight.speed)*3.6)]
		hint.text="WASD Fly   •   Space Climb   •   Ctrl Descend   •   F Exit on the ground"
	elif flight and flight.can_board(player):
		hint.text="F Board the light helicopter"
	elif marine and marine.aboard:
		hint.text="WASD Pilot   •   Space Brake   •   F Disembark at a dock"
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
		label.text+="   |   CONDITION %d%%" % roundi(car_condition())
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
		label.text+="   |   ENERGY %d%%" % roundi(stamina*100)
	if sounds:
		var focus:Vector3=current_focus().position
		var boating:bool=marine and marine.aboard
		var swimming:bool=marine and marine.swimming
		var motor:float=marine.boat_speed if boating else speed
		var feet:=Vector2(player.velocity.x,player.velocity.z).length() if player.is_on_floor() and not swimming else 0.0
		var wet_zone:=clampf((focus.z+32)/55.0,0,1) if absf(focus.x)<490 else (1.0 if water_at(Vector2(focus.x,focus.z)) else 0.0)
		sounds.tick(dt,feet,motor,entered,boating,focus.y<-.20,wet_zone,absf(throttle)>.15)
	label.text+="   |   "+weather.nameplate()
	var finish:=Vector2(map.finish[0],map.finish[1])
	if entered and Vector2(sedan.position.x,sedan.position.z).distance_to(finish)<3 and absf(speed)<.6:
		parked=true

func visit_region(place:Array)->void:
	if travelling or not streamed:return
	if entered or (marine and (marine.aboard or marine.swimming)) or (ferry and ferry.carrying) or (flight and flight.aboard):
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

func activate_car(body:CharacterBody3D)->void:
	sedan=body
	sedan_visual=body.get_child(1)
	wheel_nodes.clear()
	wheel_bases.clear()
	wheel_spin=0.0
	for n in sedan_visual.find_children("*","Node3D",true,false):
		if str(n.name).to_lower() in ["wheel_fl","wheel_fr","wheel_rl","wheel_rr"]:
			wheel_nodes.append(n)
			wheel_bases.append(n.basis)
	if weather:
		for lamp in weather.headlamps:
			lamp.reparent(sedan,false)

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
	return "quarry-pickup" if sedan==quarry_truck else "family-sedan"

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
	if flight and flight.aboard:
		return {"id":coast_mission.vehicle_id("helicopter"),"kind":"helicopter","speed":maxf(absf(flight.speed),absf(flight.climb_speed)),"grounded":flight.grounded}
	if marine and marine.aboard:
		return {"id":coast_mission.vehicle_id("boat") if coast_mission and marine==courier_boat else "sunport-speedboat","kind":"boat","speed":marine.boat_speed}
	if entered:
		return {"id":coast_mission.vehicle_id("land") if coast_mission and sedan==quarry_truck else "sunport-sedan","kind":"land","speed":speed,"grounded":sedan.is_on_floor(),"yaw":sedan.rotation.y}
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
		if not weather.night:weather.toggle_night()
		for i in range(4):
			if weather.index==1:break
			weather.next_weather()
	elif descent_weather_saved>=0 and not descent.active:
		for i in range(4):
			if weather.index==descent_weather_saved:break
			weather.next_weather()
		if weather.night!=descent_night_saved:weather.toggle_night()
		descent_weather_saved=-1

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
	elif job<2 and not (marine and (marine.aboard or marine.swimming)) and not (flight and flight.aboard):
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
	var tuned:bool=garage.tuned.has(car_model())
	var power:=lerpf(.65,1.0,car_condition()/100.0)
	var target:=throttle*(19.0*(1.10 if tuned else 1.0) if throttle>0 else 5.0)*power
	var opposing:=target*speed<0
	speed=move_toward(speed,target,dt*(25.0 if opposing else (15.5*(1.14 if tuned else 1.0)*power if throttle!=0 else 5.4)))
	if brake:
		speed=move_toward(speed,0,dt*28)
	var turn_limit:=lerpf(.47,.21,minf(absf(speed)/19.0,1.0))
	steering=move_toward(steering,steer*turn_limit,dt*2.7)
	if absf(speed)>.30 and sedan.is_on_floor():
		sedan.rotate_y(-tan(steering)*speed*dt/2.7)
	var fwd:=sedan.basis.z
	var prev:=sedan.position
	var wet:float=weather.wet if weather else 0.0
	var snow:float=weather.cold if weather else 0.0
	var grip:float=(13.0 if brake else 8.5)*(1.0-maxf(wet*.19,snow*.31))
	planar=planar.lerp(fwd*speed,1.0-exp(-grip*dt))
	sedan.velocity.x=planar.x
	sedan.velocity.z=planar.z
	ground_actor(sedan,dt)
	var travel:=Vector2(sedan.position.x-prev.x,sedan.position.z-prev.z).length()
	if sedan.get_slide_collision_count()>0 and travel<absf(speed)*dt*.35:
		if absf(speed)>5.5:
			for i in sedan.get_slide_collision_count():
				var hit:=sedan.get_slide_collision(i)
				var n:=hit.get_normal()
				if absf(n.y)<.40 and (n * signf(speed)).dot(fwd)<-.45:
					sedan.set_meta("condition",maxf(25.0,car_condition()-clampf((absf(speed)-4.0)*1.4,2.0,24.0)))
					break
		speed*=.53
		planar=Vector3(sedan.velocity.x,0,sedan.velocity.z)
	update_sedan_visual(fwd,travel,dt)
	player.position=sedan.position

func update_sedan_visual(fwd:Vector3,travel:float,dt:float) -> void:
	var side:=sedan.basis.x
	var p:=sedan.position
	var f:=p+fwd*1.35
	var r:=p+side*.77
	var b:=p-fwd*1.35
	var l:=p-side*.77
	var target:=Vector3(
		clampf(atan2(height_at(b.x,b.z)-height_at(f.x,f.z),2.7),-.19,.19),
		0,
		clampf(atan2(height_at(r.x,r.z)-height_at(l.x,l.z),1.54),-.19,.19)-steering*clampf(absf(speed)*.007,0,.12)
	)
	sedan_visual.rotation=sedan_visual.rotation.lerp(target,minf(dt*9,1))
	wheel_spin=fposmod(wheel_spin+travel*signf(speed)/.31,TAU)
	for i in wheel_nodes.size():
		var wheel:=wheel_nodes[i]
		var front:=str(wheel.name).to_lower() in ["wheel_fl","wheel_fr"]
		wheel.basis=Basis(Vector3.UP,-steering if front else 0)*wheel_bases[i]*Basis(Vector3.RIGHT,wheel_spin)

func can_enter_land_car(ride:CharacterBody3D)->bool:
	if not is_instance_valid(ride):return false
	var rel:=ride.to_local(player.global_position)
	if absf(rel.y)>1.20 or absf(rel.z)>2.10 or absf(rel.x)>3.45:return false
	var door:=ride.to_global(Vector3(signf(rel.x)*.87,.87,clampf(rel.z,-.66,.66)))
	var path:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*.93,door,1,[ride.get_rid(),player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(path).is_empty()

func toggle_seat() -> void:
	if not entered:
		if not player.is_on_floor() or (marine and (marine.swimming or marine.aboard)) or (flight and flight.aboard):
			return
		var ride:CharacterBody3D=family_sedan
		if quarry_truck and player.position.distance_to(quarry_truck.position)<player.position.distance_to(family_sedan.position):
			ride=quarry_truck
		if not can_enter_land_car(ride):return
		activate_car(ride)
		entered=true
		if sounds:sounds.toggle_door()
		player.hide()
		player.collision_layer=0
		player.collision_mask=0
		cam_orbit=0
		return
	if absf(speed)>1.5:
		return
	for side in [1,-1]:
		var p:Vector3=sedan.position+sedan.basis.x*(side*1.7)
		var space:=get_world_3d().direct_space_state
		var ground_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.4,p+Vector3.DOWN*2.0,1,[sedan.get_rid(),player.get_rid()]))
		if ground_hit.is_empty() or ground_hit.position.y<float(map.sea)+.25 or ground_hit.position.y>sedan.position.y+.32 or ground_hit.normal.y<.68:
			continue
		var params:=PhysicsShapeQueryParameters3D.new()
		params.shape=player.get_child(0).shape
		params.transform=Transform3D(Basis.IDENTITY,ground_hit.position+Vector3.UP*.92)
		params.exclude=[sedan.get_rid(),player.get_rid()]
		if not space.intersect_shape(params,1).is_empty():
			continue
		entered=false
		if sounds:sounds.toggle_door()
		player.position=ground_hit.position+Vector3.UP*.04
		player.velocity=Vector3.ZERO
		player_yaw=sedan.rotation.y
		player.show()
		player.collision_layer=1
		player.collision_mask=1
		return

func animate_player(walk:bool,run:=false) -> void:
	if not clips:
		return
	var wish:="run" if walk and run else ("walk" if walk else "idle")
	if wish=="run":
		var available:=false
		for name in clips.get_animation_list():
			if "run" in name.to_lower():available=true
		if not available:wish="walk"
	clips.speed_scale=1.4 if run and wish=="walk" else 1.0
	for clip in clips.get_animation_list():
		if wish in clip.to_lower():
			if clips.current_animation!=clip:
				clips.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
				clips.play(clip,.14)
			return

func reset_run() -> void:
	if ferry:ferry.reset_passenger()
	if flight and flight.aboard:flight.release(player)
	if marine:marine.reset(player)
	activate_car(family_sedan)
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
	camera.global_transform=restore
	await RenderingServer.frame_post_draw
	veil.queue_free()
	warm_ms=float(Time.get_ticks_usec()-began)/1000
	warming=false
	if "--profile-sunport" in OS.get_cmdline_user_args():print("STARTUP WARM %.1f ms" % warm_ms)

func current_focus()->Node3D:
	if flight and flight.aboard:return flight.craft
	if marine and marine.aboard:return marine.boat
	return sedan if entered else player

func update_camera(dt:float) -> void:
	var target:=current_focus()
	var motorized:bool=entered or (marine!=null and marine.aboard) or (flight!=null and flight.aboard)
	var yaw:=(target.rotation.y if motorized else player_yaw)+cam_orbit
	var behind:=Vector3(-sin(yaw),0,-cos(yaw))
	var aim:=target.position+Vector3.UP*(1.0 if motorized else 1.25)
	var ideal:=aim+behind*(3.4 if close_camera else (8.5 if motorized else 4.8))+Vector3.UP*(2.8 if motorized else 1.0)
	var q:=PhysicsRayQueryParameters3D.create(aim,ideal,1,[sen_rid(),player.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		ideal=hit.position+(aim-hit.position).normalized()*.30
	camera.position=camera.position.lerp(ideal,minf(dt*10,1))
	if camera.position.distance_to(aim)>.01:
		camera.look_at(aim)

func sen_rid()->RID:
	return sedan.get_rid()

func hud() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	var top:=PanelContainer.new()
	top.position=Vector2(18,18)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#122530e8")
	style.border_color=Color("#5bd2c8")
	style.border_width_left=3
	style.content_margin_left=16
	style.content_margin_right=17
	style.content_margin_top=8
	style.content_margin_bottom=8
	top.add_theme_stylebox_override("panel",style)
	layer.add_child(top)
	label=Label.new()
	label.add_theme_font_size_override("font_size",18)
	top.add_child(label)
	hint=Label.new()
	hint.position=Vector2(20,72)
	hint.add_theme_color_override("font_shadow_color",Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x",1)
	hint.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(hint)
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
	layer.add_child(perf)
	var tag:=Label.new()
	tag.position=Vector2(20,101)
	tag.text="TEVY BAY   /   M ATLAS   •   N WEATHER   •   T DAY/NIGHT   •   G SETTINGS"
	tag.add_theme_font_size_override("font_size",12)
	layer.add_child(tag)
	settings=preload("res://native_settings.gd").new()
	layer.add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	settings.offset_left=-200
	settings.offset_right=200
	settings.offset_top=-150
	var qa:=OS.get_cmdline_user_args()
	settings.configure("/tmp/tevy-settings-%d.cfg" % OS.get_process_id() if ("--qa-first-job" in qa or "--qa-standalone" in qa or "--smoke" in qa) else "user://tevy_native_settings.cfg")
	starter_panel=PanelContainer.new()
	layer.add_child(starter_panel)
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
	starter_heading.add_theme_color_override("font_color",Color("#8cdfce"))
	items.add_child(starter_heading)
	starter_detail=Label.new()
	starter_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	starter_detail.add_theme_font_size_override("font_size",15)
	items.add_child(starter_detail)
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
	starter_panel.visible=distance<280
	if not starter_panel.visible:return
	starter_heading.text="FIRST DELIVERY  %d / 2" % (job+1)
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
