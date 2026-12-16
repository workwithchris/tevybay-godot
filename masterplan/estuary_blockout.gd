extends Node3D

const Layout:=preload("res://masterplan/estuary_layout.gd")
const MIN:=Vector2(92,143)
const MAX:=Vector2(743,708)
const STEP:=3.0
## Play mode keeps the 1 px height grid and grass cover for the grass field.
var heights:=PackedFloat32Array()
var grass_cover:=PackedFloat32Array()
var grid_size:=Vector2i.ZERO
const VIEWS:=["Regional overview","Sunport and Palm","North Ridge and upstream crossing","Ironhaven and deep-water approach"]
var routes:Array=[]
const ROUTE_CELL:=12.0
var route_grid:Dictionary={}
## Sunport shoreline that gets the masonry quay in play mode (Layout.MAIN 39..43).
var QUAY_SHORE:=PackedVector2Array([Vector2(378,440),Vector2(363,464),Vector2(342,485),Vector2(323,509),Vector2(303,526)])
var land:Array[PackedVector2Array]=[]
var channels:Array[PackedVector2Array]=[]
var camera:Camera3D
var caption:Label
var markers:=Node3D.new()
var view:=0
## Set before adding to the tree to build only world geometry (no camera, labels or guides).
var play_mode:=false

func _ready()->void:
	for points in [Layout.MAIN,Layout.PALM,Layout.LIGHTHOUSE]:
		land.append(PackedVector2Array(points))
	for points in Layout.CHANNELS:channels.append(PackedVector2Array(points))
	for road in Layout.roads():
		for i in range(road[2].size()-1):
			routes.append([road[2][i],road[2][i+1],road[1],road[0]])
	# Bucket the road pieces by 12 px cell, padded by the 29 m grading reach.
	for n in routes.size():
		var a:Vector3=routes[n][0]
		var b:Vector3=routes[n][1]
		var lo:=(Vector2(minf(a.x,b.x),minf(a.y,b.y))-Vector2.ONE*8.0)/ROUTE_CELL
		var hi:=(Vector2(maxf(a.x,b.x),maxf(a.y,b.y))+Vector2.ONE*8.0)/ROUTE_CELL
		for x in range(floori(lo.x),floori(hi.x)+1):
			for y in range(floori(lo.y),floori(hi.y)+1):
				var key:=Vector2i(x,y)
				if not route_grid.has(key):route_grid[key]=[]
				route_grid[key].append(n)
	if not play_mode:setup_lighting()
	build_ground()
	build_routes()
	if not play_mode:
		build_water_guides()
		build_landings()
	build_landmarks()
	if play_mode:return
	build_camera()
	if "--masterplan-qa" in OS.get_cmdline_user_args():validate_and_capture.call_deferred()

func pos(p:Vector2,y:float=0.0)->Vector3:
	var q:Vector2=(p-Layout.ORIGIN)*Layout.SCALE
	return Vector3(q.x,y,q.y)

func segment_fraction(p:Vector2,a:Vector2,b:Vector2)->float:
	var d:=b-a
	return clampf((p-a).dot(d)/maxf(d.length_squared(),.001),0.0,1.0)

func line_distance(p:Vector2,points:PackedVector2Array,closed:bool)->float:
	var d:=INF
	for i in range(points.size()-(0 if closed else 1)):
		var a:=points[i]
		var b:=points[(i+1)%points.size()]
		d=minf(d,p.distance_squared_to(a.lerp(b,segment_fraction(p,a,b))))
	return sqrt(d)

func land_profile(p:Vector2)->Vector2:
	var signed:=-INF
	var island:=0
	for i in land.size():
		var shore:=line_distance(p,land[i],true)
		if not Geometry2D.is_point_in_polygon(p,land[i]):shore=-shore
		if shore>signed:
			signed=shore
			island=i
	return Vector2(signed,float(island))

func tidal(p:Vector2)->float:
	if p.x<365 or p.x>507 or p.y<176 or p.y>386:return INF
	var measure:=INF
	for points in channels:measure=minf(measure,line_distance(p,points,false))
	return measure

func mound(p:Vector2,center:Vector2,width:float)->float:
	return exp(-p.distance_squared_to(center)/(width*width))

func ground(p:Vector2,profile:Vector2=Vector2.INF)->float:
	if not profile.is_finite():profile=land_profile(p)
	if profile.x<0:return maxf(-18.0,profile.x*1.25)
	var y:=3.0+smoothstep(0,11,profile.x)*2.8
	if profile.y==1:return graded(p,y+2.8*mound(p,Vector2(381,594),65),INF)
	if profile.y==2:return graded(p,y+14.0*mound(p,Vector2(584,646),19),INF)
	y+=113*mound(p,Vector2(314,181),41)+75*mound(p,Vector2(276,208),47)+52*mound(p,Vector2(242,246),42)+40*mound(p,Vector2(258,296),51)
	y+=61*mound(p,Vector2(510,178),72)+30*mound(p,Vector2(632,230),58)+26*mound(p,Vector2(676,398),51)
	y+=12*mound(p,Vector2(285,377),56)+14*mound(p,Vector2(316,257),39)
	y+=sin(p.x*.062)*sin(p.y*.054)*3.6*smoothstep(4,19,profile.x)
	# Natural undulation on the high ground, so hills are not smooth blobs.
	var rough:=smoothstep(14.0,45.0,y)
	if rough>0.0:y+=rough*((value_noise(p*.11)-.5)*4.2+(value_noise(p*.31+Vector2(17,5))-.5)*1.4)
	for place in Layout.PLACES:
		var t:=1.0-smoothstep(5.0,20.0,p.distance_to(place[1]))
		y=lerpf(y,float(place[2]),t*.92)
	var channel:=tidal(p)
	if is_finite(channel):
		var tidal_width:=3.4 if p.y<270 else 4.9
		var marsh:=smoothstep(tidal_width*.55,tidal_width+6.6,channel)
		y=lerpf(-2.75,y,marsh)
	return graded(p,y,channel)

## Cut and fill the natural height to the road grades and level pads.
func graded(p:Vector2,y:float,channel:float)->float:
	var weight:=0.0
	var design_y:=y
	for n:int in route_grid.get(Vector2i(floori(p.x/ROUTE_CELL),floori(p.y/ROUTE_CELL)),[]):
		var road:Array=routes[n]
		var a:Vector3=road[0]
		var b:Vector3=road[1]
		var pa:=Vector2(a.x,a.y)
		var pb:=Vector2(b.x,b.y)
		var along:=segment_fraction(p,pa,pb)
		var distance:=p.distance_to(pa.lerp(pb,along))*Layout.SCALE
		if p.x>410 and p.x<432 and p.y>240 and p.y<255 and channel<5.4:continue
		var influence:=1.0-smoothstep(float(road[2])*.55,29.0,distance)
		if influence>weight:
			weight=influence
			design_y=lerpf(a.z,b.z,along)-.09
	y=lerpf(y,design_y,weight)
	for pad in Layout.PADS:
		var flat:=1.0-smoothstep(float(pad[2]),float(pad[2])+4.0,p.distance_to(pad[1]))
		y=lerpf(y,float(pad[3]),flat)
	return y

func terrain_color(p:Vector2,y:float,coast:float)->Color:
	if y<0:
		return Color("#194656").lerp(Color("#549f9a"),smoothstep(-14.0,-.2,y))
	if coast<4.5 or y<1.6:return Color("#a39674").lerp(Color("#cfb88c"),smoothstep(0,6,y))
	if y>82:return Color("#657260").lerp(Color("#b2a894"),smoothstep(82,151,y))
	var faded:=Color("#506949").lerp(Color("#88916a"),smoothstep(7,75,y))
	return faded.lerp(Color("#a59b70"),(.19+.11*sin(p.x*.066)*sin(p.y*.051)) if p.x>435 else .085)

func surface(name_text:String,mesh:Mesh,collision:=false)->void:
	var instance:=MeshInstance3D.new()
	instance.name=name_text
	instance.mesh=mesh
	add_child(instance)
	if collision:instance.create_trimesh_collision()

func vertex_material()->StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.94
	return material

func build_ground()->void:
	var step:=1.0 if play_mode else STEP
	var nx:=ceili((MAX.x-MIN.x)/step)+1
	var nz:=ceili((MAX.y-MIN.y)/step)+1
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(vertex_material())
	grid_size=Vector2i(nx,nz)
	heights.resize(nx*nz)
	grass_cover.resize(nx*nz)
	for z in nz:
		for x in nx:
			var p:=MIN+Vector2(x,z)*step
			var profile:=land_profile(p)
			var y:=ground(p,profile)
			heights[z*nx+x]=y
			if play_mode:
				# Grass grows on dry, sand-free land away from the quay and the rock island.
				var sandy:=0.0 if profile.y==0 else (1.0-smoothstep(15.0,24.0,profile.x+sin(p.x*.31)*2.5) if profile.y==1 else 0.0)
				var harbour:=1.0-smoothstep(10.0,18.0,line_distance(p,QUAY_SHORE,false))
				var cover:=smoothstep(3.7,4.8,y)*(1.0-smoothstep(.08,.3,sandy))*(1.0-harbour)*(0.0 if profile.y==2 else 1.0)
				grass_cover[z*nx+x]=cover
			if play_mode:
				# Shader hints: red = sand cover, green = bare rock (Palm is a sand island, Lighthouse a rock).
				var sand:=0.0 if profile.y==0 else (1.0-smoothstep(15.0,24.0,profile.x+sin(p.x*.31)*2.5) if profile.y==1 else 0.0)
				var quay:=1.0-smoothstep(10.0,18.0,line_distance(p,QUAY_SHORE,false))
				tool.set_color(Color(sand,1.0 if profile.y==2 else 0.0,quay))
			else:
				tool.set_color(terrain_color(p,y,profile.x).srgb_to_linear())
			tool.add_vertex(pos(p,y))
	for z in range(nz-1):
		for x in range(nx-1):
			var i:=z*nx+x
			for j in [i,i+1,i+nx,i+1,i+nx+1,i+nx]:tool.add_index(j)
	tool.generate_normals()
	surface("SurveyedTerrain",tool.commit(),true)
	var water:=PlaneMesh.new()
	water.size=Vector2(25000,25000)
	var color:=StandardMaterial3D.new()
	color.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	color.albedo_color=Color(0.07,0.23,0.29,.26)
	color.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	water.material=color
	var view_water:=MeshInstance3D.new()
	view_water.mesh=water
	view_water.position=Vector3(-6,.04,8)
	view_water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view_water)

func add_road(tool:SurfaceTool,a:Vector3,b:Vector3,width:float,color:Color)->void:
	if a.distance_squared_to(b)<.002:return
	var offset:=Vector3(b.z-a.z,0,a.x-b.x).normalized()*width*.5
	for v:Vector3 in [a-offset,a+offset,b-offset,b-offset,a+offset,b+offset]:
		tool.set_color(color.srgb_to_linear())
		tool.add_vertex(v)

## Paint a road over the terrain, which is the only drive surface in play mode.
func drape_road(tool:SurfaceTool,a:Vector3,b:Vector3,width:float,color:Color)->void:
	var side:=Vector2(b.y-a.y,a.x-b.x).normalized()*width*.5/Layout.SCALE
	var along:=maxi(1,ceili(Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))*Layout.SCALE/2.5))
	var across:=maxi(2,ceili(width/2.0))
	for i in along:
		for j in across:
			var corners:Array[Vector3]=[]
			for c:Vector2 in [Vector2(i,j),Vector2(i,j+1),Vector2(i+1,j),Vector2(i+1,j+1)]:
				var centre:=a.lerp(b,c.x/along)
				var p:=Vector2(centre.x,centre.y)+side*(c.y/across*2.0-1.0)
				corners.append(pos(p,ground(p)+.07))
			for k in [0,1,2,2,1,3]:
				tool.set_color(color.srgb_to_linear())
				tool.add_vertex(corners[k])

func build_routes()->void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(vertex_material())
	# Play mode surfaces the roads in estuary_town.gd with the shipping materials.
	for road in ([] if play_mode else Layout.ROADS):
		for i in range(road[2].size()-1):
			var a:Vector3=road[2][i]
			var b:Vector3=road[2][i+1]
			var color:=Color("#5c5a51") if road[0]=="Basin road" else Color("#c4b89a") if road[0] in Layout.FOOTPATHS else Color("#787663")
			if play_mode:drape_road(tool,a,b,road[1],color)
			else:add_road(tool,pos(Vector2(a.x,a.y),a.z+.12),pos(Vector2(b.x,b.y),b.z+.12),road[1],color)
	# The alignment lines reserve a strip; their turns and crossings are not yet a road network.
	var runway_a:=pos(Vector2(617,262),23.15)
	var runway_b:=pos(Vector2(640,320),23.15)
	add_road(tool,runway_a,runway_b,19.5,Color("#666969"))
	if play_mode:
		tool.generate_normals()
		surface("FirstRouteAlignments",tool.commit())
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(vertex_material())
	add_road(tool,pos(Vector2(407,248),14.20),pos(Vector2(435,249),13.20),9.0,Color("#946f52"))
	tool.generate_normals()
	surface("UpstreamBridge" if play_mode else "FirstRouteAlignments",tool.commit(),true)

func build_water_guides()->void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat:=vertex_material()
	flat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.set_material(flat)
	for branch in [Layout.FERRY,Layout.FREIGHT]:
		for i in range(branch.size()-1):
			var a:Vector3=pos(branch[i],.4)
			var b:Vector3=pos(branch[i+1],.4)
			var n:=maxi(1,floori(a.distance_to(b)/26.0))
			for j in n:add_road(mesh,a.lerp(b,float(j)/n),a.lerp(b,(float(j)+.50)/n),3.0,Color("#e7d6ac") if branch==Layout.FERRY else Color("#507e88").lightened(.34))
	surface("WaterRouteGuides",mesh.commit())

func build_landings()->void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(vertex_material())
	for dock in Layout.LANDINGS:
		var a:Vector2=dock[1]
		var b:Vector2=dock[2]
		var first:=a.lerp(b,.27)
		add_road(tool,pos(a,ground(a)+.14),pos(first,.85),dock[3],Color("#b19a76"))
		add_road(tool,pos(first,.85),pos(b,.85),dock[3],Color("#a68c65"))
	tool.generate_normals()
	surface("LandingReservations",tool.commit(),true)

func stamp(asset:String,p:Vector2,scale:float=1.0,yaw:float=0.0)->void:
	var scene:=load(asset) as PackedScene
	if not scene:return
	var node:=scene.instantiate() as Node3D
	node.position=pos(p,ground(p))
	node.scale=Vector3.ONE*scale
	node.rotation.y=yaw
	add_child(node)
	var lowest:=INF
	for item in node.find_children("*","MeshInstance3D",true,false):
		lowest=minf(lowest,(item.global_transform*item.get_aabb()).position.y)
	if is_finite(lowest):node.position.y+=ground(p)-lowest

func build_landmarks()->void:
	# Play mode replaces the planning blocks and the near-town stamps with estuary_town.gd.
	for block in ([] if play_mode else Layout.BLOCKS):
		stamp(block[1],block[0],block[2],block[3])
	markers.visible=not play_mode
	add_child(markers)
	for place in Layout.PLACES:
		var name_text:String=place[0]
		var p:Vector2=place[1]
		var asset:String=place[3]
		var y:=ground(p)
		if not asset.is_empty() and not (play_mode and name_text in ["Civic","Sunport","Palm","Crestview","Basantapur","Pinecrest","Airfield","Saltwick","Ironhaven"]):stamp(asset,p)
		var tag:=Label3D.new()
		tag.text=name_text
		tag.position=pos(p,40+y)
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size=.95
		tag.font_size=35
		tag.outline_size=7
		tag.modulate=Color("#fff3d9")
		tag.outline_modulate=Color("#21332a")
		markers.add_child(tag)

func setup_lighting()->void:
	var root_env:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#234b5a")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#cbd9dc")
	env.ambient_light_energy=.63
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.97
	root_env.environment=env
	add_child(root_env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-38,-42,0)
	sun.light_color=Color("#fff2d6")
	sun.light_energy=1.06
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=3400
	add_child(sun)

func build_camera()->void:
	camera=Camera3D.new()
	camera.far=6200
	camera.current=true
	add_child(camera)
	var ui:=CanvasLayer.new()
	add_child(ui)
	caption=Label.new()
	caption.position=Vector2(24,18)
	caption.add_theme_font_size_override("font_size",20)
	caption.add_theme_constant_override("outline_size",8)
	caption.add_theme_color_override("font_outline_color",Color("#192d39"))
	ui.add_child(caption)
	set_view(0)

func set_view(i:int)->void:
	view=i
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=[2460.0,1050.0,1070.0,1180.0][i]
	var aim:=pos([Vector2(423,428),Vector2(332,494),Vector2(372,252),Vector2(588,479)][i])
	if i==0:
		camera.position=aim+Vector3(0,2930,.1)
		camera.look_at(aim,Vector3.FORWARD)
	else:
		camera.position=aim+[Vector3.ZERO,Vector3(620,630,740),Vector3(370,520,610),Vector3(-530,590,680)][i]
		camera.look_at(aim)
	caption.text="TEVY BAY  /  ESTUARY BLOCKOUT\n%s    ·    1–4 Views    ·    M Toggle place labels" % VIEWS[i]

func _unhandled_key_input(event:InputEvent)->void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode>=KEY_1 and event.keycode<=KEY_4:set_view(event.keycode-KEY_1)
	if event.keycode==KEY_M:markers.visible=not markers.visible

func validate_and_capture()->void:
	await get_tree().physics_frame
	var water_points:=[Vector2(435,410),Vector2(428,567),Vector2(534,617),Vector2(657,571)]
	var wet_points:=0
	for p:Vector2 in water_points:
		if ground(p)<-.2:wet_points+=1
	var spatial:=get_world_3d().direct_space_state
	var grounded:=0
	for row in Layout.PLACES:
		var p:Vector2=row[1]
		var hit:=spatial.intersect_ray(PhysicsRayQueryParameters3D.create(pos(p,210),pos(p,-24)))
		if not hit.is_empty() and hit.position.y>0:grounded+=1
	var ferry_water:=true
	for i in range(Layout.FERRY.size()-1):
		var a:Vector2=Layout.FERRY[i]
		var b:Vector2=Layout.FERRY[i+1]
		for n in range(9):
			if ground(a.lerp(b,float(n)/8.0))>=-.2:ferry_water=false
	# This gate covers reference geometry; it is not a simulation of ferry or vehicle trips.
	var crossing:=spatial.intersect_ray(PhysicsRayQueryParameters3D.create(pos(Vector2(421,248),80),pos(Vector2(421,248),-24)))
	if grounded!=12 or wet_points!=4 or not ferry_water or crossing.is_empty() or crossing.position.y<10:
		push_error("MASTERPLAN FAIL: %d landmarks, %d water samples, ferry water %s, bridge %s" % [grounded,wet_points,ferry_water,crossing])
		get_tree().quit(2)
		return
	if DisplayServer.get_name()!="headless":
		for index in VIEWS.size():
			set_view(index)
			await RenderingServer.frame_post_draw
			var saved:=get_viewport().get_texture().get_image().save_jpg("/tmp/Tevy-Masterplan-View-%d.jpg" % index,.94)
			if saved!=OK:
				get_tree().quit(3)
				return
	print("MASTERPLAN BLOCKOUT PASS: 12 landmark ground rays, 4 water separations, ferry guide in water and upstream bridge; %d initial road alignments" % Layout.ROADS.size())
	get_tree().quit()

func value_noise(p:Vector2)->float:
	var i:=p.floor()
	var f:=p-i
	f=f*f*(Vector2(3,3)-2.0*f)
	var a:=fposmod(sin(i.dot(Vector2(127.1,311.7)))*43758.5453,1.0)
	var b:=fposmod(sin((i+Vector2(1,0)).dot(Vector2(127.1,311.7)))*43758.5453,1.0)
	var c:=fposmod(sin((i+Vector2(0,1)).dot(Vector2(127.1,311.7)))*43758.5453,1.0)
	var d:=fposmod(sin((i+Vector2(1,1)).dot(Vector2(127.1,311.7)))*43758.5453,1.0)
	return lerpf(lerpf(a,b,f.x),lerpf(c,d,f.x),f.y)
