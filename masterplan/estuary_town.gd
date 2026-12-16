extends Node3D
## Masterplan step 2 dressing for Civic → Sunport → Palm, built from the shipping
## Tevy materials and models on the surveyed estuary terrain:
## textured ground, surfaced roads and pavements, the Civic square, street
## frontages, the Sunport quay, Food Row, piers, ferry queue, the stepped
## Civic climb, Palm village and trees.
## Buildings collide on layer 1 only, so floor rays (mask 2) still read the ground.

const Layout:=preload("res://masterplan/estuary_layout.gd")
const SQUARE:=Vector2(285,383)
const SUNPORT_COURT:=Vector2(362.6,453.2)
const FOOD_ROW_WALK:=[Vector2(327,452),Vector2(332,459),Vector2(339,468),Vector2(345.5,477)]
# Shoreline stretch of Layout.MAIN that becomes the Sunport quay (indices, inclusive).
const QUAY_FROM:=39
const QUAY_TO:=43
const TOWN_STREETS:=["Civic harbour street","Market return","Sunport ferry approach","Palm village lane"]
const DENSE:=["res://assets/mixed-tenant-block.glb","res://assets/corner-shop-block.glb","res://assets/world/korean-villa-block.glb","res://assets/mixed-tenant-block.glb","res://assets/world/karaoke-building.glb","res://assets/world/pencil-building.glb"]
const MIDDLE:=["res://assets/world/korean-villa-block.glb","res://assets/world/village-house.glb","res://assets/world/timber-frame-house.glb","res://assets/noodle-shop.glb","res://assets/village-shop.glb","res://assets/mixed-tenant-block.glb"]
const OUTER:=["res://assets/world/village-house.glb","res://assets/world/red-cottage.glb","res://assets/world/timber-frame-house.glb","res://assets/world/red-cottage.glb"]
const HARBOUR:=["res://assets/harbour-office.glb","res://assets/boathouse.glb","res://assets/world/warehouse.glb","res://assets/world/workshop-building.glb","res://assets/noodle-shop.glb"]
const PALM:=["res://assets/world/village-house.glb","res://assets/world/red-cottage.glb","res://assets/world/red-cottage.glb","res://assets/world/timber-frame-house.glb"]

var host:Node3D
var terrain:Node3D
var rng:=RandomNumberGenerator.new()
var sizes:Dictionary={}
var footprints:Array[PackedVector2Array]=[]
var segments:Array=[]
## Road pieces bucketed by 40 m cell (each padded by one cell), for near lookups.
const SEG_CELL:=40.0
var seg_grid:Dictionary={}
var quay_top:Dictionary={}
var stone:StandardMaterial3D
var timber:Material
var building_count:=0
var tree_count:=0
var art:Node
var yards:Array=[]
var road:ShaderMaterial
## 8 m occupancy cells for footprints, so scattering does not test every building.
var occupied:Dictionary={}
var grass_count:=0
const NEAR_DETAIL:=170.0
var palm_count:=0

func w(p:Vector2)->Vector2:
	return (p-Layout.ORIGIN)*Layout.SCALE

func r(p:Vector2)->Vector2:
	return p/Layout.SCALE+Layout.ORIGIN

func gy(p:Vector2)->float:
	return terrain.ground(r(p))

func v3(p:Vector2,y:float)->Vector3:
	return Vector3(p.x,y,p.y)

func setup(owner_scene:Node3D,ground_node:Node3D,look:Node)->void:
	host=owner_scene
	terrain=ground_node
	art=look
	rng.seed=20261216
	stone=StandardMaterial3D.new()
	stone.albedo_texture=preload("res://assets/hd/stone-wall-color.png")
	stone.albedo_color=Color("#c9c1b2")
	stone.uv1_triplanar=true
	stone.uv1_world_triplanar=true
	stone.uv1_scale=Vector3.ONE*.42
	stone.normal_enabled=true
	stone.normal_texture=preload("res://assets/hd/stone-wall-normal.png")
	stone.normal_scale=.9
	stone.roughness_texture=preload("res://assets/hd/stone-wall-orm.png")
	stone.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	stone.ao_enabled=true
	stone.ao_texture=stone.roughness_texture
	stone.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	road=ShaderMaterial.new()
	road.shader=preload("res://masterplan/estuary_road.gdshader")
	road.set_shader_parameter("albedo_tex",preload("res://assets/hd/asphalt-color.png"))
	road.set_shader_parameter("normal_tex",preload("res://assets/hd/asphalt-normal.png"))
	road.set_shader_parameter("orm_tex",preload("res://assets/hd/asphalt-orm.png"))
	if art:art.road_material=road
	timber=ShaderMaterial.new()
	timber.shader=preload("res://quay_timber.gdshader")
	host.dock_wood=timber
	for road in Layout.roads():
		for i in range(road[2].size()-1):
			var a:Vector3=road[2][i]
			var b:Vector3=road[2][i+1]
			segments.append([w(Vector2(a.x,a.y)),w(Vector2(b.x,b.y)),float(road[1])*.5,road[0]])
	for i in range(FOOD_ROW_WALK.size()-1):
		segments.append([w(FOOD_ROW_WALK[i]),w(FOOD_ROW_WALK[i+1]),3.0,"Food Row"])
	for n in segments.size():
		var a:Vector2=segments[n][0]
		var b:Vector2=segments[n][1]
		var lo:=(a.min(b)-Vector2.ONE*SEG_CELL)/SEG_CELL
		var hi:=(a.max(b)+Vector2.ONE*SEG_CELL)/SEG_CELL
		for x in range(floori(lo.x),floori(hi.x)+1):
			for z in range(floori(lo.y),floori(hi.y)+1):
				var key:=Vector2i(x,z)
				if not seg_grid.has(key):seg_grid[key]=[]
				seg_grid[key].append(n)
	surface_ground()
	surface_roads()
	build_quay()
	build_square()
	build_ferry_court()
	build_food_row()
	build_piers()
	build_climb()
	reserve_quay_band()
	build_frontages()
	build_infill()
	build_villages()
	build_guardrails()
	build_yards()
	build_palm()
	plant_trees()
	plant_ground_cover()
	refine_materials()
	if art:
		for spot:Vector2 in [SQUARE,SUNPORT_COURT,FOOD_ROW_WALK[1],FOOD_ROW_WALK[3]]:
			var at:=w(spot)
			art.add_reflection_probe(v3(at,gy(at)+9.0),Vector3(110,40,110))

# ---------------------------------------------------------------- ground and roads

func surface_ground()->void:
	var ground_material:=ShaderMaterial.new()
	ground_material.shader=preload("res://masterplan/estuary_ground.gdshader")
	ground_material.set_shader_parameter("grass_tex",preload("res://assets/hd/meadow-ground-color.png"))
	ground_material.set_shader_parameter("grass_normal",preload("res://assets/hd/meadow-ground-normal.png"))
	ground_material.set_shader_parameter("sand_tex",preload("res://assets/hd/lake-sand-color.png"))
	ground_material.set_shader_parameter("sand_normal",preload("res://assets/hd/lake-sand-normal.png"))
	ground_material.set_shader_parameter("wet_sand_tex",preload("res://assets/hd/wet-sand-color.png"))
	ground_material.set_shader_parameter("rock_tex",preload("res://assets/hd/granite-rock-color.png"))
	ground_material.set_shader_parameter("rock_normal",preload("res://assets/hd/granite-rock-normal.png"))
	var mesh:=terrain.get_node("SurveyedTerrain") as MeshInstance3D
	mesh.material_override=ground_material
	if art:art.ground_material=ground_material

## A ribbon that follows the terrain, `offset` metres to the side of the centreline.
func on_pad(p:Vector2,margin:float,only:="")->bool:
	for pad in Layout.PADS:
		if not only.is_empty() and not String(pad[0]).contains(only):continue
		if r(p).distance_to(pad[1])<float(pad[2])+margin:return true
	return false

func drape(tool:SurfaceTool,points:Array,width:float,lift:float,offset:=0.0,skip_pads:=false,only:="")->void:
	for i in range(points.size()-1):
		var a:Vector2=points[i]
		var b:Vector2=points[i+1]
		var d:=(b-a).normalized()
		var side:=Vector2(-d.y,d.x)
		var length:=a.distance_to(b)
		var along:=maxi(1,ceili(length/2.5))
		var across:=maxi(1,ceili(width/2.5))
		# Extend into the joint so bends do not open a gap.
		var a2:=a-d*(width*.5 if i>0 else 0.0)
		var span:=length+(width*.5 if i>0 else 0.0)
		for k in along:
			for j in across:
				var quad:Array[Vector3]=[]
				for c:Vector2 in [Vector2(k,j),Vector2(k,j+1),Vector2(k+1,j),Vector2(k+1,j+1)]:
					var p:=a2+d*(span*c.x/along)+side*(offset+width*(c.y/across-.5))
					quad.append(v3(p,gy(p)+lift))
				if skip_pads and on_pad(Vector2((quad[0].x+quad[3].x)*.5,(quad[0].z+quad[3].z)*.5),.2 if only.is_empty() else -.6,only):continue
				for n in [0,2,1,1,2,3]:
					tool.set_uv(Vector2(quad[n].x,quad[n].z))
					tool.set_uv2(Vector2((float(j)+(1.0 if n in [1,3] else 0.0))/across,0.0))
					tool.add_vertex(quad[n])

func commit(tool:SurfaceTool,name_text:String,material:Material,shadows:=false)->MeshInstance3D:
	tool.generate_normals()
	tool.generate_tangents()
	var mesh:=MeshInstance3D.new()
	mesh.name=name_text
	mesh.mesh=tool.commit()
	mesh.material_override=material
	if not shadows:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func ribbon()->SurfaceTool:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

func world_points(road:Array)->Array:
	var out:=[]
	for p:Vector3 in road[2]:out.append(w(Vector2(p.x,p.y)))
	return out

func surface_roads()->void:
	var asphalt:=ribbon()
	var paving:=ribbon()
	var kerb:=ribbon()
	var paint:=ribbon()
	var verge:=ribbon()
	for road in Layout.roads():
		var points:=world_points(road)
		var width:float=road[1]
		if road[0] in Layout.FOOTPATHS:continue
		# Earlier (through) roads sit highest, so branch ribbons tuck under them at junctions.
		drape(asphalt,points,width,.12+(Layout.ROADS.size()-Layout.roads().find(road))*.004,0.0,true,"ferry court")
		if road[0] not in TOWN_STREETS:
			# Gravel verge: a crisp, real edge where the asphalt meets the grass.
			for side in [-1.0,1.0]:
				drape(verge,points,1.8,.07,side*(width*.5+.55),true,"ferry court")
		if road[0] in TOWN_STREETS:
			for side in [-1.0,1.0]:
				drape(paving,points,2.6,.2,side*(width*.5+1.3),true)
				drape(kerb,points,.22,.2,side*(width*.5+.08),true)
		if road[0] in ["Basin road","Civic harbour street"]:
			# Centre dashes every 9 m along the curve, 3.8 m long.
			var run:=0.0
			for k in range(points.size()-1):
				var a:Vector2=points[k]
				var b:Vector2=points[k+1]
				var length:=a.distance_to(b)
				var at:=fposmod(-run,9.0)
				while at<length:
					var from:=a.lerp(b,at/length)
					var to:=a.lerp(b,minf(at+3.8,length)/length)
					if not crosses_other(from.lerp(to,.5),road[0]):drape(paint,[from,to],.16,.2)
					at+=9.0
				run+=length
	drape(paving,FOOD_ROW_WALK.map(w),17.0,.17)
	for road in Layout.ROADS:
		if road[0] in ["Palm beach path","South Bay walk","Lighthouse walk"]:drape(paving,world_points(road),float(road[1]),.17)
	junctions(asphalt)
	commit(asphalt,"Roads",road)
	var gravel:=StandardMaterial3D.new()
	gravel.albedo_texture=preload("res://assets/hd/dirt-road-color.png")
	gravel.albedo_color=Color("#b4aa98")
	gravel.normal_enabled=true
	gravel.normal_texture=preload("res://assets/hd/dirt-road-normal.png")
	gravel.roughness_texture=preload("res://assets/hd/dirt-road-orm.png")
	gravel.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	gravel.ao_enabled=true
	gravel.ao_texture=gravel.roughness_texture
	gravel.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	gravel.uv1_scale=Vector3(.33,.33,1)
	gravel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	commit(verge,"Verges",gravel)
	commit(paving,"Pavements",load("res://world/sidewalk.tres"))
	commit(kerb,"Kerbs",stone)
	commit(paint,"RoadPaint",load("res://world/paint.tres"))

# ---------------------------------------------------------------- placement

## Full-detail copy from assets/hd (tools/export-hd.mjs) when there is one.
func hd(asset:String)->String:
	var alt:="res://assets/hd/"+asset.get_file()
	return alt if ResourceLoader.exists(alt) else asset

func measure(asset:String)->AABB:
	if sizes.has(asset):return sizes[asset]
	# Lay out with the light model's bounds; the full-detail copy shares its origin.
	var scene:=load(asset) as PackedScene
	var node:=scene.instantiate() as Node3D
	add_child(node)
	var box:=AABB()
	var first:=true
	var inverse:=node.global_transform.affine_inverse()
	for item:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		var b:AABB=inverse*item.global_transform*item.get_aabb()
		box=b if first else box.merge(b)
		first=false
	node.free()
	sizes[asset]=box
	return box

func footprint(center:Vector2,yaw:float,box:AABB,scale:float,pad:=0.0)->PackedVector2Array:
	var out:=PackedVector2Array()
	# place() centres the model's box on `center`, so the footprint is centred too.
	var half:=Vector2(box.size.x,box.size.z)*scale*.5+Vector2.ONE*pad
	var lo:=-half
	var hi:=half
	for c:Vector2 in [lo,Vector2(hi.x,lo.y),hi,Vector2(lo.x,hi.y)]:
		# Godot yaw turns +Z toward +X.
		out.append(center+Vector2(c.x*cos(yaw)+c.y*sin(yaw),-c.x*sin(yaw)+c.y*cos(yaw)))
	return out

## Distance to the nearest carriageway edge; exact within ~40 m, else at least 40 m.
func road_distance(p:Vector2)->float:
	var best:=SEG_CELL
	for n:int in seg_grid.get(Vector2i(floori(p.x/SEG_CELL),floori(p.y/SEG_CELL)),[]):
		var s:Array=segments[n]
		best=minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,s[0],s[1]))-float(s[2]))
	return best

## Probe grid over the footprint, at most ~3 m apart, so a road crossing a long edge is caught too.
func grid(poly:PackedVector2Array)->Array:
	var out:=[]
	var nu:=clampi(ceili(poly[0].distance_to(poly[1])/3.0)+1,5,24)
	var nv:=clampi(ceili(poly[0].distance_to(poly[3])/3.0)+1,5,24)
	for i in nu:
		for j in nv:
			var u:=i/float(nu-1)
			out.append(poly[0].lerp(poly[1],u).lerp(poly[3].lerp(poly[2],u),j/float(nv-1)))
	return out

func clear_of_roads(poly:PackedVector2Array,margin:float)->bool:
	for p:Vector2 in grid(poly):
		if road_distance(p)<margin:return false
	return true

func lot_clear(poly:PackedVector2Array,road_margin:float,shore_px:float)->bool:
	var probes:=grid(poly)
	var low:=INF
	var high:=-INF
	for p:Vector2 in probes:
		if road_distance(p)<road_margin:return false
		if terrain.land_profile(r(p)).x<shore_px:return false
		var y:=gy(p)
		low=minf(low,y)
		high=maxf(high,y)
		for pad in Layout.PADS:
			if r(p).distance_to(pad[1])<float(pad[2])+1.6:return false
	if high-low>4.8:return false
	for other in footprints:
		if not Geometry2D.intersect_polygons(poly,other).is_empty():return false
	return true

## Instance a model with its footprint centred on `center`, seated at the highest
## ground under it, with a masonry plinth down to the lowest.
func place(asset:String,center:Vector2,yaw:float,scale:=1.0,solid:=true,base:=NAN)->Node3D:
	var box:=measure(asset)
	var poly:=footprint(center,yaw,box,scale)
	var low:=INF
	var high:=-INF
	for p:Vector2 in Array(poly)+[center]:
		var y:=gy(p)
		low=minf(low,y)
		high=maxf(high,y)
	if is_finite(base):high=base
	elif solid:high=low+(high-low)*.4
	var node:=(load(hd(asset)) as PackedScene).instantiate() as Node3D
	node.name=asset.get_file().get_basename()
	node.rotation.y=yaw
	node.scale=Vector3.ONE*scale
	var middle:=Vector2(box.get_center().x,box.get_center().z)*scale
	var shift:=Vector2(middle.x*cos(yaw)+middle.y*sin(yaw),-middle.x*sin(yaw)+middle.y*cos(yaw))
	node.position=v3(center-shift,high-box.position.y*scale)
	add_child(node)
	# Full detail up close, the light model beyond NEAR_DETAIL metres.
	if hd(asset)!=asset:
		var far:=(load(asset) as PackedScene).instantiate() as Node3D
		far.transform=node.transform
		add_child(far)
		var reach:=NEAR_DETAIL*(1.6 if box.size.y*scale>14.0 else 1.0)
		set_range(node,0.0,reach)
		set_range(far,reach,0.0)
	if solid:
		footprints.append(poly)
		mark(poly)
		var body:=StaticBody3D.new()
		body.collision_layer=1
		body.collision_mask=0
		node.add_child(body)
		var shape:=CollisionShape3D.new()
		var cube:=BoxShape3D.new()
		cube.size=box.size
		shape.shape=cube
		shape.position=box.get_center()
		body.add_child(shape)
		if high-low>.22:
			var size:=Vector3(box.size.x*scale+.3,high-low+.5,box.size.z*scale+.3)
			var plinth:=MeshInstance3D.new()
			var cubemesh:=BoxMesh.new()
			cubemesh.size=size
			plinth.mesh=cubemesh
			plinth.material_override=stone
			plinth.position=v3(center,high-size.y*.5+.02)
			plinth.rotation.y=yaw
			add_child(plinth)
	return node

func mark(poly:PackedVector2Array)->void:
	var lo:=poly[0]
	var hi:=poly[0]
	for p in poly:
		lo=lo.min(p)
		hi=hi.max(p)
	for x in range(floori(lo.x/8.0),floori(hi.x/8.0)+1):
		for z in range(floori(lo.y/8.0),floori(hi.y/8.0)+1):
			occupied[Vector2i(x,z)]=true

func free_ground(p:Vector2)->bool:
	return not occupied.has(Vector2i(floori(p.x/8.0),floori(p.y/8.0)))

func set_range(root:Node,begin:float,end:float)->void:
	for item:GeometryInstance3D in root.find_children("*","GeometryInstance3D",true,false):
		item.visibility_range_begin=begin
		item.visibility_range_begin_margin=begin*.1
		item.visibility_range_end=end
		item.visibility_range_end_margin=end*.1
		item.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func prop(asset:String,p:Vector2,yaw:float,scale:=1.0,solid:=false,y:=NAN)->Node3D:
	return place(asset,p,yaw,scale,solid,gy(p) if not is_finite(y) else y)

func pick(list:Array)->String:
	return list[rng.randi_range(0,list.size()-1)]

func face(from:Vector2,to:Vector2)->float:
	var d:=to-from
	return atan2(d.x,d.y)

# ---------------------------------------------------------------- Civic square

func build_square()->void:
	var c:=w(SQUARE)
	var radius:=float(Layout.PADS[0][2])*Layout.SCALE
	var top:=float(Layout.PADS[0][3])
	# Town hall on the clearest edge, facing the square.
	var best:=-INF
	var hall_at:=Vector2.ZERO
	var hall:="res://assets/world/town-hall.glb"
	var box:=measure(hall)
	for k in 72:
		for extra:float in [5.0,9.0,14.0]:
			var angle:=TAU*k/72.0
			var dir:=Vector2(sin(angle),cos(angle))
			var at:=c+dir*(radius+box.size.z*.5+extra)
			var poly:=footprint(at,face(at,c),box,1.0,1.0)
			var score:=INF
			for p:Vector2 in grid(poly):score=minf(score,road_distance(p))
			score-=extra*.2
			if score>best:
				best=score
				hall_at=at
	if best>1.5:place(hall,hall_at,face(hall_at,c),1.0,true,top)
	else:push_warning("No clear town hall lot on the Civic square")
	# Lamps, benches and olive planters on the ring, clear of the road mouths.
	for k in 16:
		var angle:=TAU*(k+.5)/16.0
		var dir:=Vector2(sin(angle),cos(angle))
		var edge:=c+dir*(radius-2.2)
		if road_distance(edge)<1.5:continue
		if k%2==0:
			prop("res://assets/city-street-lamp.glb",edge,face(edge,c),.55,false,top)
		else:
			prop("res://assets/park-bench.glb",c+dir*(radius-3.4),face(c+dir*(radius-3.4),c),1.0,false,top)
	for k in 6:
		var angle:=TAU*k/6.0+.3
		var at:=c+Vector2(sin(angle),cos(angle))*(radius*.55)
		if road_distance(at)<5.0:continue
		var planter:=MeshInstance3D.new()
		var ring:=CylinderMesh.new()
		ring.top_radius=1.6
		ring.bottom_radius=1.75
		ring.height=.55
		planter.mesh=ring
		planter.material_override=stone
		planter.position=v3(at,top+.2)
		add_child(planter)
		prop("res://assets/olive-tree.glb",at,rng.randf()*TAU,1.0,false,top+.45)
		add_solid_cylinder(at,top,1.75,.6)
	var stop:=c+(w(Vector2(301,394))-c).normalized().rotated(.55)*(radius+3.5)
	var shelter:="res://assets/glass-bus-shelter.glb"
	if clear_of_roads(footprint(stop,face(stop,c),measure(shelter),1.0,.5),1.0):prop(shelter,stop,face(stop,c),1.0,true,top)
	var kiosk:=c+(w(Vector2(301,394))-c).normalized().rotated(-.9)*(radius+3.0)
	var stand:="res://assets/newsstand-kiosk.glb"
	if clear_of_roads(footprint(kiosk,face(kiosk,c),measure(stand),1.0,.5),1.0):prop(stand,kiosk,face(kiosk,c),1.0,true,top)
	if art:
		for k in 4:
			var angle:=TAU*k/4.0+.4
			art.add_night_light(v3(c+Vector2(sin(angle),cos(angle))*radius*.6,top+6.0),Color("#ffd29a"),22.0)

func add_solid_cylinder(at:Vector2,y:float,radius:float,height:float)->void:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	body.position=v3(at,y+height*.5)
	var shape:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.radius=radius
	cylinder.height=height
	shape.shape=cylinder
	body.add_child(shape)
	add_child(body)

# ---------------------------------------------------------------- Sunport

func shoreline()->Array:
	var out:=[]
	for i in range(QUAY_FROM,QUAY_TO+1):out.append(w(Layout.MAIN[i]))
	return out

func inland(p:Vector2,d:Vector2)->Vector2:
	var n:=Vector2(-d.y,d.x)
	return n if Geometry2D.is_point_in_polygon(r(p+n*4.0),PackedVector2Array(Layout.MAIN)) else -n

func near_berth(p:Vector2,margin:float)->bool:
	for berth in Layout.BERTHS:
		var shore:=w(berth[1])
		var normal:Vector2=(berth[2] as Vector2).normalized()
		var rel:=p-shore
		if absf(rel.dot(Vector2(-normal.y,normal.x)))<margin and rel.dot(normal)>-30.0 and rel.dot(normal)<40.0:return true
	return false

## Masonry quay along the Sunport shore: a stone wall into the water and a
## paved top flush with the ground behind it. The ferry berth stays open.
func build_quay()->void:
	var line:=shoreline()
	var hulls:=ribbon()
	var tops:=ribbon()
	var body:=StaticBody3D.new()
	body.name="SunportQuay"
	body.collision_layer=3
	add_child(body)
	for i in range(line.size()-1):
		var a:Vector2=line[i]
		var b:Vector2=line[i+1]
		var n:=maxi(1,ceili(a.distance_to(b)/5.0))
		for k in n:
			var p:=a.lerp(b,float(k)/n)
			var q:=a.lerp(b,float(k+1)/n)
			var d:=(q-p).normalized()
			var land:=inland(p,d)
			if near_berth((p+q)*.5,6.5):continue
			var pi:=p+land*10.0
			var qi:=q+land*10.0
			var po:=p-land*4.0
			var qo:=q-land*4.0
			var py:=maxf(gy(pi),2.3)
			var qy:=maxf(gy(qi),2.3)
			quay_top[k+i*100]=[po,qo,py,qy]
			var pts:=PackedVector3Array([v3(pi,py),v3(qi,qy),v3(qo,qy),v3(po,py),v3(pi,-5),v3(qi,-5),v3(qo,-5),v3(po,-5)])
			var shape:=CollisionShape3D.new()
			var hull:=ConvexPolygonShape3D.new()
			hull.points=pts
			shape.shape=hull
			body.add_child(shape)
			for f in [[0,1,2],[0,2,3]]:
				for j in f:
					tops.set_uv(Vector2(pts[j].x,pts[j].z))
					tops.add_vertex(pts[j])
			for f in [[3,2,6],[3,6,7]]:
				for j in f:
					hulls.set_uv(Vector2(pts[j].x+pts[j].z,pts[j].y))
					hulls.add_vertex(pts[j])
	commit(tops,"QuayPaving",load("res://world/plaza.tres"))
	commit(hulls,"QuayWall",stone,true)
	# Bollards and lamps along the edge.
	var keys:=quay_top.keys()
	for n in keys.size():
		var row:Array=quay_top[keys[n]]
		var edge:Vector2=(row[0] as Vector2).lerp(row[1],.5)
		var y:=lerpf(row[2],row[3],.5)
		var land:=inland(edge,((row[1] as Vector2)-(row[0] as Vector2)).normalized())
		if n%2==0:prop("res://assets/black-steel-street-bollard.glb",edge+land*1.2,0.0,.55,false,y)
		if n%4==1:
			var lamp:=edge+land*3.0
			prop("res://assets/city-street-lamp.glb",lamp,face(lamp,lamp-land),.55,false,y)
		if n%6==3:prop("res://assets/park-bench.glb",edge+land*5.5,face(edge+land*5.5,edge),1.0,false,y)
		if art and n%5==2:art.add_night_light(v3(edge+land*3.0,y+5.0),Color("#ffcf96"),18.0)

## Keep the waterfront walk and promenade free of buildings.
func reserve_quay_band()->void:
	for row in quay_top.values():
		var a:Vector2=row[0]
		var b:Vector2=row[1]
		var land:=inland(a,(b-a).normalized())
		var band:=PackedVector2Array([a,b,b+land*20.0,a+land*20.0])
		footprints.append(band)
		mark(band)

func build_ferry_court()->void:
	var c:=w(SUNPORT_COURT)
	var berth:=Layout.BERTHS[0]
	var shore:=w(berth[1])
	var out:Vector2=(berth[2] as Vector2).normalized()
	var side:=Vector2(-out.y,out.x)
	var top:=float(Layout.PADS[1][3])
	# Two painted queue lanes leading to the ramp, a stop bar and a holding bay.
	var paint:=ribbon()
	for lane:float in [-1.0,0.0,1.0]:
		var start:=shore-out*34.0+side*lane*3.6
		var finish:=shore-out*9.0+side*lane*3.6
		for k in 6:
			drape(paint,[start.lerp(finish,k/6.0),start.lerp(finish,(k+.55)/6.0)],.18,.13)
	drape(paint,[shore-out*9.0-side*3.7,shore-out*9.0+side*3.7],.45,.13)
	var queue:=w(Vector2(339,443))
	var court_in:=w(Vector2(352,451))
	for lane:float in [-1.0,1.0]:
		var d:=(court_in-queue).normalized()
		var o:=Vector2(-d.y,d.x)*lane*.0
		for k in 8:
			drape(paint,[queue.lerp(court_in,k/8.0)+o,queue.lerp(court_in,(k+.5)/8.0)+o],.14,.15)
	commit(paint,"FerryQueuePaint",load("res://world/paint.tres"))
	for k in 7:
		for s:float in [-1.0,1.0]:
			var p:=shore-out*(6.0+k*3.5)+side*s*8.5
			if road_distance(p)<.5 and k<3:continue
			prop("res://assets/black-steel-street-bollard.glb",p,0.0,.55,false,maxf(gy(p),top))
	var office_at:=c-side*22.0-out*6.0
	var office:="res://assets/harbour-office.glb"
	if clear_of_roads(footprint(office_at,face(office_at,c),measure(office),.8,1.0),1.5):
		place(office,office_at,face(office_at,c),.8,true)
	var sign_at:=shore-out*12.0+side*11.0
	var sign_y:=maxf(gy(sign_at),top)
	var holder:=Node3D.new()
	holder.position=v3(sign_at,sign_y)
	holder.rotation.y=face(shore,shore-out)
	add_child(holder)
	var panel:=MeshInstance3D.new()
	var slab:=BoxMesh.new()
	slab.size=Vector3(5.2,1.5,.14)
	panel.mesh=slab
	var navy:=StandardMaterial3D.new()
	navy.albedo_color=Color("#1d3a4a")
	navy.roughness=.6
	panel.material_override=navy
	panel.position=Vector3(0,3.3,0)
	holder.add_child(panel)
	for s:float in [-1.0,1.0]:
		var post:=MeshInstance3D.new()
		var pole:=CylinderMesh.new()
		pole.top_radius=.07
		pole.bottom_radius=.07
		pole.height=4.0
		post.mesh=pole
		post.material_override=navy
		post.position=Vector3(s*2.2,2.0,0)
		holder.add_child(post)
	for s:float in [1.0,-1.0]:
		var sign:=Label3D.new()
		sign.text="SUNPORT FERRY\nPalm · every 15 min"
		sign.font_size=40
		sign.outline_size=0
		sign.pixel_size=.0085
		sign.modulate=Color("#ffe2b0")
		sign.position=Vector3(0,3.3,s*.08)
		sign.rotation.y=0.0 if s>0 else PI
		holder.add_child(sign)
	if art:art.add_night_light(v3(c,top+6.0),Color("#cfe6ff"),26.0)

func build_food_row()->void:
	var stalls:=["res://assets/street-food-stall-cart.glb","res://assets/bakers-awning-stall.glb","res://assets/bakers-awning-stall.glb","res://assets/street-food-stall-cart.glb"]
	var walk:Array=FOOD_ROW_WALK.map(w)
	var placed:=0
	for i in range(walk.size()-1):
		var a:Vector2=walk[i]
		var b:Vector2=walk[i+1]
		var d:=(b-a).normalized()
		var n:=Vector2(-d.y,d.x)
		var length:=a.distance_to(b)
		var t:=4.0
		while t<length-3.0:
			for s:float in [-1.0,1.0]:
				var at:=a+d*t+n*s*6.2
				var stall:String=stalls[placed%stalls.size()]
				if not clear_of_roads(footprint(at,face(at,a+d*t),measure(stall),1.0,.3),.8):continue
				place(stall,at,face(at,a+d*t),1.0,true)
				placed+=1
				var table:=a+d*(t+3.4)+n*s*4.0
				prop("res://assets/red-plaza-bistro-table.glb",table,0.0)
				for k in 2:prop("res://assets/red-folding-bistro-chair.glb",table+Vector2(.9,0).rotated(PI*k+.4),PI*k+.4+PI*.5)
			t+=8.5
	var board:Vector2=walk[0]+((walk[1] as Vector2)-walk[0]).normalized()*-2.0+Vector2(2.5,0)
	prop("res://assets/a-frame-chalkboard-sign.glb",board,face(board,walk[1]))
	var tag:=Label3D.new()
	tag.text="FOOD ROW"
	tag.font_size=52
	tag.outline_size=12
	tag.pixel_size=.02
	tag.modulate=Color("#ffd790")
	tag.outline_modulate=Color("#3a2216")
	tag.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.position=v3(walk[0],gy(walk[0])+5.2)
	add_child(tag)

func build_piers()->void:
	for name_text in ["Sunport public pier","Sunport outer quay","Palm village pier"]:
		for dock in Layout.LANDINGS:
			if dock[0]!=name_text:continue
			var a:=w(dock[1])
			var b:=w(dock[2])
			var d:=(b-a).normalized()
			# Start where the ground meets the water so the deck lands on dry footing.
			var start:=a
			for k in 60:
				if gy(a+d*k)<.6:break
				start=a+d*k
			var y:=maxf(gy(start),2.2)
			var length:=start.distance_to(b)
			var width:=minf(float(dock[3]),5.0)
			var deck:=StaticBody3D.new()
			deck.collision_layer=3
			deck.position=v3((start+b)*.5,y-.15)
			deck.rotation.y=face(start,b)
			add_child(deck)
			var plank:=MeshInstance3D.new()
			var box:=BoxMesh.new()
			box.size=Vector3(width,.3,length)
			plank.mesh=box
			plank.material_override=timber
			deck.add_child(plank)
			var shape:=CollisionShape3D.new()
			var cube:=BoxShape3D.new()
			cube.size=box.size
			shape.shape=cube
			deck.add_child(shape)
			var n:=Vector2(-d.y,d.x)
			for k in range(0,int(length),5):
				for s:float in [-1.0,1.0]:
					var pile:=MeshInstance3D.new()
					var post:=CylinderMesh.new()
					post.top_radius=.16
					post.bottom_radius=.18
					post.height=y+4.0
					pile.mesh=post
					pile.material_override=timber
					pile.position=v3(start+d*(k+2.0)+n*s*(width*.5-.1),y-post.height*.5)
					add_child(pile)
			for k in range(6,int(length)-2,12):
				prop("res://assets/black-steel-street-bollard.glb",start+d*k+n*(width*.5-.35),0.0,.45,false,y)
			# Moored boats along the pier.
			var boat:=load("res://marine_assets/speedboat.glb") as PackedScene
			if boat:
				for k in range(12,int(length)-4,16):
					var hull:=boat.instantiate() as Node3D
					hull.position=v3(start+d*k+n*(width*.5+2.4)*(1 if k%32<16 else -1),.05)
					hull.rotation.y=face(start,b)+(.04 if k%2 else -.05)
					add_child(hull)

# ---------------------------------------------------------------- Civic climb

## Stepped walk from Civic down to the waterfront. Treads are drawn every
## 0.12 m of fall; the graded path underneath carries the collision.
func build_climb()->void:
	var road:Array=[]
	for row in Layout.ROADS:
		if row[0]=="Civic climb":road=row
	var points:=world_points(road)
	var treads:=ribbon()
	var risers:=ribbon()
	var width:=3.2
	for i in range(points.size()-1):
		var a:Vector2=points[i]
		var b:Vector2=points[i+1]
		var d:=(b-a).normalized()
		var n:=Vector2(-d.y,d.x)*width*.5
		var length:=a.distance_to(b)
		var fall:=absf(gy(a)-gy(b))
		var steps:=maxi(1,floori(fall/.12))
		for k in steps:
			var p:=a.lerp(b,float(k)/steps)
			var q:=a.lerp(b,float(k+1)/steps)
			var y:=gy((p+q)*.5)+.05
			var quad:=[v3(p-n,y),v3(p+n,y),v3(q-n,y),v3(q+n,y)]
			for j in [0,2,1,1,2,3]:
				treads.set_uv(Vector2(quad[j].x,quad[j].z))
				treads.add_vertex(quad[j])
			var next_y:=gy(q.lerp(q+d*length/steps,.5))+.05
			var face_quad:=[v3(q-n,y),v3(q+n,y),v3(q-n,next_y),v3(q+n,next_y)]
			for j in [0,1,2,1,3,2]:
				risers.set_uv(Vector2(face_quad[j].x+face_quad[j].z,face_quad[j].y))
				risers.add_vertex(face_quad[j])
		for s:float in [-1.0,1.0]:
			var t:=6.0
			while t<length:
				var at:=a+d*t+n.normalized()*s*(width*.5+.5)
				if road_distance(at)>-.5 and int(t)%24<12 and s>0:
					prop("res://assets/city-street-lamp.glb",at,face(at,at-n*s),.45,false)
				t+=24.0
		for s:float in [-1.0,1.0]:
			var t2:=0.0
			while t2<length:
				var piece:=minf(4.0,length-t2)
				var mid:=a+d*(t2+piece*.5)+n.normalized()*s*(width*.5+.25)
				if on_pad(mid,.5):
					t2+=piece
					continue
				var wall:=MeshInstance3D.new()
				var cube:=BoxMesh.new()
				cube.size=Vector3(.4,1.1,piece+.05)
				wall.mesh=cube
				wall.material_override=stone
				wall.position=v3(mid,gy(mid)+.05)
				wall.rotation.y=face(a,b)
				add_child(wall)
				t2+=piece
	commit(treads,"ClimbTreads",load("res://world/sidewalk.tres"))
	commit(risers,"ClimbRisers",stone)

# ---------------------------------------------------------------- frontages

func zone_assets(p:Vector2)->Array:
	var ref:=r(p)
	if ref.y>560:return PALM
	if ref.distance_to(SUNPORT_COURT)<26 or gy(p)<5.5:return HARBOUR
	var d:=ref.distance_to(SQUARE)
	if d<28:return DENSE
	if d<55:return MIDDLE
	return OUTER

func build_frontages()->void:
	for road in Layout.roads():
		var town:bool=road[0] in TOWN_STREETS or road[0]=="Basin road" or road[0]=="Crestview lane"
		if not town:continue
		var points:=world_points(road)
		var half:=float(road[1])*.5
		var total:=polyline_length(points)
		for s:float in [-1.0,1.0]:
			var t:=3.0
			while t<total-3.0:
				var here:Array=along(points,t)
				var ref:=r(here[0])
				# Basin road and Crestview lane only carry houses near town.
				if road[0] in ["Basin road","Crestview lane"] and (ref.distance_to(SQUARE)>70 or ref.y<340):
					t+=6.0
					continue
				var n0:=Vector2(-here[1].y,here[1].x)
				var asset:=pick(zone_assets(here[0]+n0*s*12.0))
				var box:=measure(asset)
				var dense:=asset in DENSE
				var frontage:=box.size.x
				var depth:=box.size.z
				# Lots follow the curve: face the road at the middle of the frontage.
				var mid:Array=along(points,t+frontage*.5)
				var n:=Vector2(-mid[1].y,mid[1].x)
				var yaw:=face(Vector2.ZERO,-n*s)
				var center:Vector2=mid[0]+n*s*(half+3.4+depth*.5)
				var poly:=footprint(center,yaw,box,1.0,.6)
				if lot_clear(poly,2.4,2.2):
					place(asset,center,yaw)
					yards.append([asset,center,yaw])
					building_count+=1
					if r(center).y>560:palm_count+=1
					t+=frontage+(1.2 if dense else rng.randf_range(3.0,7.5))
				else:
					t+=3.0

func polyline_length(points:Array)->float:
	var total:=0.0
	for i in range(points.size()-1):total+=(points[i] as Vector2).distance_to(points[i+1])
	return total

## Point and unit direction `dist` metres along a polyline.
func along(points:Array,dist:float)->Array:
	var left:=dist
	for i in range(points.size()-1):
		var a:Vector2=points[i]
		var b:Vector2=points[i+1]
		var length:=a.distance_to(b)
		if left<=length or i==points.size()-2:
			return [a.lerp(b,clampf(left/maxf(length,.001),0.0,1.0)),(b-a).normalized()]
		left-=length
	return [points[0],Vector2.RIGHT]

func nearest_street(p:Vector2)->Vector2:
	var best:=INF
	var at:=p
	var near:Array=seg_grid.get(Vector2i(floori(p.x/SEG_CELL),floori(p.y/SEG_CELL)),[])
	for n:int in near:
		var q:=Geometry2D.get_closest_point_to_segment(p,segments[n][0],segments[n][1])
		if q.distance_to(p)<best:
			best=q.distance_to(p)
			at=q
	if not near.is_empty():return at
	for s in segments:
		var q:=Geometry2D.get_closest_point_to_segment(p,s[0],s[1])
		if q.distance_to(p)<best:
			best=q.distance_to(p)
			at=q
	return at

## Fill the blocks between streets: dense near the square, thinning uphill and
## toward the coast, with gaps left for views down to the harbour.
func build_infill()->void:
	var step:=15.0
	var lo:=w(Vector2(250,360))
	var hi:=w(Vector2(345,505))
	var y:=lo.y
	while y<hi.y:
		var x:=lo.x
		while x<hi.x:
			var p:=Vector2(x+rng.randf_range(-4,4),y+rng.randf_range(-4,4))
			x+=step
			var ref:=r(p)
			var d_square:=ref.distance_to(SQUARE)
			var d_port:=ref.distance_to(SUNPORT_COURT)
			if d_square>62 and d_port>40:continue
			# Keep a clear view corridor from the square down to the ferry.
			var corridor:=Geometry2D.get_closest_point_to_segment(ref,SQUARE,SUNPORT_COURT).distance_to(ref)
			if corridor<5.0:continue
			if rng.randf()<smoothstep(30.0,62.0,d_square)*.55:continue
			var street:=nearest_street(p)
			if street.distance_to(p)>75.0:continue
			var asset:=pick(zone_assets(p))
			var yaw:=face(p,street)
			var poly:=footprint(p,yaw,measure(asset),1.0,1.2)
			if lot_clear(poly,4.0,2.4):
				place(asset,p,yaw)
				yards.append([asset,p,yaw])
				building_count+=1
		y+=step

## Paved yards around town buildings; gardens with trees and low walls round houses.
func build_yards()->void:
	var yard:=ribbon()
	for row in yards:
		var asset:String=row[0]
		var center:Vector2=row[1]
		var yaw:float=row[2]
		var box:=measure(asset)
		var house:=asset in OUTER or asset in PALM
		if not house:
			var poly:=footprint(center,yaw,box,1.0,2.6)
			for i in 6:
				for j in 6:
					var quad:Array[Vector3]=[]
					for c:Vector2 in [Vector2(i,j),Vector2(i,j+1),Vector2(i+1,j),Vector2(i+1,j+1)]:
						var p:=poly[0].lerp(poly[1],c.x/6.0).lerp(poly[3].lerp(poly[2],c.x/6.0),c.y/6.0)
						quad.append(v3(p,gy(p)+.16))
					for n in [0,2,1,1,2,3]:
						yard.set_uv(Vector2(quad[n].x,quad[n].z))
						yard.add_vertex(quad[n])
			continue
		# Back garden: a low stone wall along the rear and a tree or two.
		var back:=Vector2(-sin(yaw),-cos(yaw))
		var across:=Vector2(back.y,-back.x)
		var rear:=center+back*(box.size.z*.5+5.5)
		if lot_clear(PackedVector2Array([rear-across*4.0,rear+across*4.0,rear+across*4.0+back*.6,rear-across*4.0+back*.6]),1.5,2.0):
			var wall:=MeshInstance3D.new()
			var cube:=BoxMesh.new()
			cube.size=Vector3(box.size.x+4.0,.9,.45)
			wall.mesh=cube
			wall.material_override=stone
			wall.position=v3(rear,gy(rear)+.3)
			wall.rotation.y=yaw
			add_child(wall)
			for s:float in [-1.0,1.0]:
				var side_wall:=MeshInstance3D.new()
				var piece:=BoxMesh.new()
				piece.size=Vector3(.45,.9,5.0)
				side_wall.mesh=piece
				side_wall.material_override=stone
				var at:=center+back*(box.size.z*.5+3.0)+across*s*(box.size.x*.5+2.0)
				side_wall.position=v3(at,gy(at)+.3)
				side_wall.rotation.y=yaw
				add_child(side_wall)
			var tree:=center+back*(box.size.z*.5+2.6)+across*rng.randf_range(-2.0,2.0)
			prop("res://assets/olive-tree.glb",tree,rng.randf()*TAU,rng.randf_range(.7,.95))
	commit(yard,"Yards",load("res://world/plaza.tres"))

func build_palm()->void:
	var lane:Array=[]
	for row in Layout.ROADS:
		if row[0]=="Palm village lane":lane=world_points(row)
	var shop:=w(Vector2(392,598))
	if lot_clear(footprint(shop,face(shop,w(Vector2(392,591))),measure("res://assets/village-shop.glb"),1.0),2.0,2.0):
		place("res://assets/village-shop.glb",shop,face(shop,w(Vector2(392,591))))
	# Beach dressing on the sheltered south shore, off the beach path.
	var beach:=w(Vector2(400,617))
	for k in 9:
		var p:=beach+Vector2(-60+k*15.0,rng.randf_range(-6,6))
		if gy(p)<.4 or gy(p)>3.6:continue
		prop("res://assets/world/beach-umbrella.glb",p,rng.randf()*TAU,1.0)
		prop("res://assets/world/sun-lounger.glb",p+Vector2(1.8,1.2),rng.randf_range(-.4,.4),1.0)
	var tower:=w(Vector2(420,622))
	if gy(tower)>.5 and clear_of_roads(footprint(tower,PI,measure("res://assets/world/lifeguard-tower.glb"),1.0),1.0):
		prop("res://assets/world/lifeguard-tower.glb",tower,PI,1.0,true)

# ---------------------------------------------------------------- trees

## Trees as one MultiMesh per model part; pines on the slopes, olives near town and on Palm.
func plant_trees()->void:
	var pines:Array[Transform3D]=[]
	var olives:Array[Transform3D]=[]
	var tries:=0
	while tries<26000:
		tries+=1
		var ref:=Vector2(rng.randf_range(190,470),rng.randf_range(280,660))
		var p:=w(ref)
		var profile:Vector2=terrain.land_profile(ref)
		if profile.x<2.5:continue
		var y:=gy(p)
		if y<4.0 or road_distance(p)<7.0:continue
		var town:=ref.distance_to(SQUARE)<46 or ref.distance_to(SUNPORT_COURT)<30
		var pine:=profile.y==0 and y>26.0 and not town
		var density:=.0
		if pine:density=.55
		elif profile.y==1:density=.22
		elif town:density=.08
		else:density=.12
		if rng.randf()>density:continue
		var blocked:=false
		for poly in footprints:
			if Geometry2D.is_point_in_polygon(p,poly) or Geometry2D.get_closest_point_to_segment(p,poly[0],poly[2]).distance_to(p)<6.0:
				blocked=true
				break
		if blocked:continue
		var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.8,1.25))
		(pines if pine else olives).append(Transform3D(basis,v3(p,y-.1)))
	tree_count=pines.size()+olives.size()
	for pair in [["res://assets/scots-pine.glb",pines],["res://assets/olive-tree.glb",olives]]:
		var cells:Dictionary={}
		for tree:Transform3D in pair[1]:
			var key:=Vector2i(floori(tree.origin.x/96.0),floori(tree.origin.z/96.0))
			if not cells.has(key):
				var fresh:Array[Transform3D]=[]
				cells[key]=fresh
			cells[key].append(tree)
		for key in cells:
			var batch:Array[Transform3D]=cells[key]
			scatter(hd(pair[0]),batch,220.0)
			scatter(pair[0],batch,1100.0,true,220.0)

## Grass clumps and stones in 48 m cells that fade out with distance, kept off
## roads, paving, lots, the quay and the beach.
func plant_ground_cover()->void:
	var cells:Dictionary={}
	var lo:=w(Vector2(240,340))
	var hi:=w(Vector2(480,650))
	var tries:=int((hi.x-lo.x)*(hi.y-lo.y)/16.0)
	for i in tries:
		var p:=Vector2(rng.randf_range(lo.x,hi.x),rng.randf_range(lo.y,hi.y))
		var ref:=r(p)
		var near_town:=ref.distance_to(SQUARE)<95 or ref.distance_to(SUNPORT_COURT)<70 or ref.y>565
		if not near_town:continue
		if not free_ground(p):continue
		var y:=gy(p)
		if y<3.4 or road_distance(p)<2.2 or on_pad(p,1.0):continue
		var profile:Vector2=terrain.land_profile(ref)
		if profile.x<4.0:continue
		var cluster:=noise_at(p)
		if rng.randf()>cluster:continue
		var key:=Vector2i(floori(p.x/48.0),floori(p.y/48.0))
		if not cells.has(key):cells[key]=[[],[],[]]
		var kind:=0 if rng.randf()<.72 else (1 if rng.randf()<.85 else 2)
		if profile.y==1 and kind==0 and rng.randf()<.5:kind=1
		var size:=rng.randf_range(.65,1.25) if kind<2 else rng.randf_range(.25,.6)
		var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
		cells[key][kind].append(Transform3D(basis,v3(p,y-.05)))
		grass_count+=1
	var assets:=["res://assets/world/grazed-grass-tussock.glb","res://assets/world/red-oat-grass-clump.glb","res://assets/world/granite-boulder.glb"]
	for key in cells:
		for kind in 3:
			var batch:Array[Transform3D]=[]
			batch.assign(cells[key][kind])
			scatter(hd(assets[kind]),batch,140.0 if kind<2 else 420.0,kind==2)

## Patchy 0..1 density so grass grows in drifts, not an even carpet.
func noise_at(p:Vector2)->float:
	var a:=sin(p.x*.071+cos(p.y*.053)*2.1)*.5+.5
	var b:=sin(p.y*.113-p.x*.041)*.5+.5
	return clampf(a*b*1.6,0.0,1.0)

## Anisotropic filtering on every imported texture, and the wet-road response.
func refine_materials()->void:
	var seen:Dictionary={}
	for item:MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if not item.mesh:continue
		for i in item.mesh.get_surface_count():
			var material:=item.get_active_material(i) as BaseMaterial3D
			if material and not seen.has(material):
				seen[material]=true
				material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func scatter(asset:String,where:Array[Transform3D],reach:=900.0,shadows:=true,begin:=0.0)->void:
	if where.is_empty():return
	var model:=(load(asset) as PackedScene).instantiate() as Node3D
	add_child(model)
	var box:=measure(asset)
	var lift:=Transform3D(Basis.IDENTITY,Vector3(0,-box.position.y,0))
	var inverse:=model.global_transform.affine_inverse()
	for item:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=item.mesh
		multi.instance_count=where.size()
		var part:=inverse*item.global_transform
		for i in where.size():multi.set_instance_transform(i,where[i]*lift*part)
		var view:=MultiMeshInstance3D.new()
		view.multimesh=multi
		view.name=asset.get_file().get_basename()+"-"+item.name
		if item.material_override:view.material_override=item.material_override
		view.visibility_range_begin=begin
		view.visibility_range_begin_margin=begin*.15
		view.visibility_range_end=reach
		view.visibility_range_end_margin=reach*.15
		view.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if not shadows:view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
	model.free()

# ---------------------------------------------------------------- basin villages

const HOUSES:=["res://assets/world/village-house.glb","res://assets/world/red-cottage.glb","res://assets/world/timber-frame-house.glb"]
## name, centre (ref px), reach (ref px), palette, landmarks [asset, near (ref px), scale].
const VILLAGES:=[
	["Crestview",Vector2(222,318),26.0,["res://assets/world/village-house.glb","res://assets/world/red-cottage.glb","res://assets/world/timber-frame-house.glb","res://assets/world/korean-villa-block.glb"],[
		["res://assets/world/village-church.glb",Vector2(226,312),1.0],
		["res://assets/village-shop.glb",Vector2(233,338),1.0]]],
	["Basantapur",Vector2(303,287),18.0,["res://assets/world/timber-frame-house.glb","res://assets/world/village-house.glb"],[
		["res://assets/heritage/hanuman-dhoka.glb",Vector2(310,280),1.0],
		["res://assets/heritage/gaddi-baithak.glb",Vector2(300,296),1.0],
		["res://assets/heritage/square-pavilion.glb",Vector2(292,281),1.0]]],
	["Pinecrest",Vector2(373,247),20.0,["res://assets/world/red-cottage.glb","res://assets/world/village-house.glb","res://assets/world/timber-frame-house.glb"],[
		["res://assets/world/workshop-building.glb",Vector2(378,257),1.0],
		["res://assets/village-shop.glb",Vector2(368,244),1.0],
		["res://assets/fuel-station.glb",Vector2(394,258),.9]]],
	["Airfield",Vector2(615,288),22.0,[],[
		["res://assets/world/aircraft-hangar.glb",Vector2(626,298),1.0],
		["res://assets/world/control-tower.glb",Vector2(606,296),1.0],
		["res://assets/world/hay-barn.glb",Vector2(570,256),1.0],
		["res://assets/world/hay-barn.glb",Vector2(536,258),.9]]],
	["Saltwick",Vector2(548,388),18.0,["res://assets/world/red-cottage.glb","res://assets/world/timber-frame-house.glb","res://assets/world/ruined-apartment-shell.glb"],[
		["res://assets/world/abandoned-warehouse.glb",Vector2(551,378),1.0],
		["res://assets/world/ruined-apartment-shell.glb",Vector2(538,394),.8]]],
	["Ironhaven",Vector2(620,480),26.0,["res://assets/world/warehouse.glb"],[
		["res://assets/world/factory-hall.glb",Vector2(625,482),1.0],
		["res://assets/world/warehouse.glb",Vector2(600,490),.92],
		["res://assets/world/warehouse.glb",Vector2(640,497),1.0],
		["res://assets/tower-crane.glb",Vector2(566,474),.72],
		["res://assets/tower-crane.glb",Vector2(558,494),.72]]],
]
var village_count:=0

## Find the nearest clear lot to `near` on a spiral and face it to the closest street.
func site(asset:String,near:Vector2,scale:=1.0,road_margin:=6.5)->Node3D:
	var box:=measure(asset)
	var origin:=w(near)
	for ring in 10:
		var count:=maxi(1,ring*7)
		for k in count:
			var p:=origin+Vector2.from_angle(TAU*k/count+ring*.7)*ring*5.5
			var yaw:=face(p,nearest_street(p))
			var poly:=footprint(p,yaw,box,scale,.8)
			# Big landmarks stand well back from turning circles and courts.
			var roomy:=true
			for q:Vector2 in grid(poly):roomy=roomy and not on_pad(q,4.5)
			if roomy and lot_clear(poly,road_margin,1.2):
				var node:=place(asset,p,yaw,scale)
				yards.append([asset,p,yaw])
				building_count+=1
				village_count+=1
				return node
	return null

## Frontage lots along every road segment inside a village's reach.
func village_frontage(center:Vector2,reach:float,palette:Array)->void:
	if palette.is_empty():return
	for road in Layout.roads():
		if road[0] in Layout.FOOTPATHS or road[0]=="Heritage access":continue
		var points:=world_points(road)
		var half:=float(road[1])*.5
		var total:=polyline_length(points)
		for s:float in [-1.0,1.0]:
			var t:=4.0
			while t<total-4.0:
				var asset:=pick(palette)
				var box:=measure(asset)
				var mid:Array=along(points,t+box.size.x*.5)
				var n:=Vector2(-mid[1].y,mid[1].x)
				var center_lot:Vector2=mid[0]+n*s*(half+5.6+box.size.z*.5)
				# Dead ends are turning room: no lots within ~45 m of a turnaround or court.
				if r(center_lot).distance_to(center)>reach or on_pad(center_lot,7.0):
					t+=6.0
					continue
				var yaw:=face(Vector2.ZERO,-n*s)
				var poly:=footprint(center_lot,yaw,box,1.0,.8)
				if lot_clear(poly,4.2,2.0):
					place(asset,center_lot,yaw)
					yards.append([asset,center_lot,yaw])
					building_count+=1
					village_count+=1
					t+=box.size.x+rng.randf_range(6.0,14.0)
				else:
					t+=4.0

func build_villages()->void:
	for v in VILLAGES:
		for mark_row in v[4]:site(mark_row[0],mark_row[1],float(mark_row[2]))
		village_frontage(v[1],float(v[2]),v[3])
	build_airstrip()
	build_yard_props()
	build_south_bay()
	build_pad_walls()
	report_landings()

func build_airstrip()->void:
	var strip:=ribbon()
	drape(strip,[w(Vector2(612,286)),w(Vector2(642,292)),w(Vector2(672,300))],15.0,.1)
	commit(strip,"Airstrip",road)
	var paint:=ribbon()
	for k in 14:
		var a:=w(Vector2(612,286)).lerp(w(Vector2(672,300)),(k+.2)/14.0)
		var b:=w(Vector2(612,286)).lerp(w(Vector2(672,300)),(k+.6)/14.0)
		drape(paint,[a,b],.5,.13)
	commit(paint,"AirstripPaint",load("res://world/paint.tres"))

## Containers, pallets and a forklift in the Ironhaven yard; tyres at the Pinecrest garage.
func build_yard_props()->void:
	var yard:=w(Vector2(612,470))
	for k in 10:
		var p:=yard+Vector2(rng.randf_range(-40,40),rng.randf_range(-30,30))
		if road_distance(p)<4.0 or not free_ground(p) or gy(p)<1.0:continue
		var yaw:=rng.randi_range(0,1)*PI*.5+rng.randf_range(-.05,.05)
		var box:=measure("res://assets/world/shipping-container-40ft.glb")
		if not lot_clear(footprint(p,yaw,box,1.0,.4),3.0,1.0):continue
		place("res://assets/world/shipping-container-40ft.glb",p,yaw)
	for k in 12:
		var p:=yard+Vector2(rng.randf_range(-45,45),rng.randf_range(-35,35))
		if road_distance(p)<3.0 or not free_ground(p) or gy(p)<1.0:continue
		prop(pick(["res://assets/wooden-pallet-grey.glb","res://assets/wrapped-pallet-load.glb","res://assets/pine-supply-crate.glb"]),p,rng.randf()*TAU)
	var lift:=yard+Vector2(10,6)
	if road_distance(lift)>3.0 and free_ground(lift):prop("res://assets/forklift.glb",lift,.6,1.0,true)
	var garage:=w(Vector2(380,252))
	for k in 4:
		var p:=garage+Vector2(rng.randf_range(-12,12),rng.randf_range(-12,12))
		if road_distance(p)>2.5 and free_ground(p):prop("res://assets/world/salvage-tyre-stack.glb",p,rng.randf()*TAU)

## Guardrails wherever the ground falls away more than 3 m beside a basin road.
func build_guardrails()->void:
	var asset:="res://assets/guardrail-section.glb"
	var box:=measure(asset)
	var length:=box.size.x
	var rails:Array[Transform3D]=[]
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	add_child(body)
	# Leave every junction and road end open for turning.
	var ends:Array[Vector2]=[]
	for road in Layout.ROADS:
		var pts:=world_points(road)
		ends.append(pts[0])
		ends.append(pts[pts.size()-1])
	# Bends too: cars swing wide there.
	var bends:Array[Vector2]=[]
	for road in Layout.ROADS:
		var pts:=world_points(road)
		for i in range(1,pts.size()-1):
			var turn:=absf((pts[i]-pts[i-1]).angle_to(pts[i+1]-pts[i]))
			if turn>.3:bends.append(pts[i])
	for road in Layout.ROADS:
		if road[0] in TOWN_STREETS or road[0] in Layout.FOOTPATHS:continue
		if road[0] in ["Palm ferry access","Sunport ferry approach"]:continue
		var points:=world_points(road)
		var half:=float(road[1])*.5
		for i in range(points.size()-1):
			var a:Vector2=points[i]
			var b:Vector2=points[i+1]
			var d:=(b-a).normalized()
			var n:=Vector2(-d.y,d.x)
			var count:=floori(a.distance_to(b)/length)
			for k in count:
				var mid:=a+d*(k+.5)*length
				if on_pad(mid,1.0):continue
				var open:=false
				for e:Vector2 in ends:open=open or e.distance_to(mid)<80.0
				for e:Vector2 in bends:open=open or e.distance_to(mid)<22.0
				if open:continue
				for s:float in [-1.0,1.0]:
					var edge:=mid+n*s*(half+3.0)
					# Grading blends over ~29 m, so read the fall just beyond it.
					var drop:=gy(mid)-gy(mid+n*s*(half+27.0))
					if drop<6.5:continue
					if road_distance(edge)<.5:continue
					var yaw:=atan2(-d.y,d.x)
					var basis:=Basis(Vector3.UP,yaw)
					var centre:=basis*Vector3(box.get_center().x,0,box.get_center().z)
					var y:=gy(edge)
					rails.append(Transform3D(basis,Vector3(edge.x,y,edge.y)-Vector3(centre.x,0,centre.z)))
					var shape:=CollisionShape3D.new()
					var cube:=BoxShape3D.new()
					cube.size=Vector3(length,.8,.2)
					shape.shape=cube
					shape.transform=Transform3D(basis,Vector3(edge.x,y+.45,edge.y))
					body.add_child(shape)
	scatter(asset,rails,700.0)
	print("  guardrails: %d sections" % rails.size())

## Centre-line dashes stop where another road's ribbon lies across this one.
func crosses_other(p:Vector2,own:String)->bool:
	for n:int in seg_grid.get(Vector2i(floori(p.x/SEG_CELL),floori(p.y/SEG_CELL)),[]):
		var s:Array=segments[n]
		if s[3]==own or s[3] in Layout.FOOTPATHS:continue
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,s[0],s[1]))<float(s[2])+1.5:return true
	return false

## South Bay: lifeguard tower, umbrellas and loungers on the dry sand by the walk.
func build_south_bay()->void:
	var placed:=0
	for k in 40:
		if placed>=8:break
		var p:=w(Vector2(190,532))+Vector2(rng.randf_range(-70,70),rng.randf_range(-30,30))
		var y:=gy(p)
		if y<.5 or y>2.8 or road_distance(p)<3.0 or not free_ground(p):continue
		prop("res://assets/world/beach-umbrella.glb",p,rng.randf()*TAU)
		prop("res://assets/world/sun-lounger.glb",p+Vector2(1.8,1.2),rng.randf_range(-.4,.4))
		placed+=1
	var tower:=w(Vector2(193,531))
	for k in 12:
		var t:=tower+Vector2(rng.randf_range(-25,25),rng.randf_range(-12,12))
		if gy(t)>.5 and gy(t)<3.0 and road_distance(t)>3.0 and free_ground(t):
			prop("res://assets/world/lifeguard-tower.glb",t,face(t,w(Vector2(190,545))),1.0,true)
			break
	for k in 4:
		var bench:=w(Vector2(200,527))+Vector2(rng.randf_range(-30,30),rng.randf_range(-4,4))
		if road_distance(bench)>1.5 and road_distance(bench)<4.0:prop("res://assets/park-bench.glb",bench,face(bench,w(Vector2(195,540))))
	print("  south bay: %d beach sets" % placed)

## Every landing's shore end must be dry ground a boat can be left beside.
func report_landings()->void:
	var dry:=0
	for row in Layout.LANDINGS:
		var y:float=terrain.ground(row[1])
		if y>.25:dry+=1
		else:print("  WET landing: %s (%.2f m)" % [row[0],y])
	print("  landings: %d/%d dry" % [dry,Layout.LANDINGS.size()])

## Stone retaining walls on the uphill side of turnarounds and courts cut into a slope.
func build_pad_walls()->void:
	var count:=0
	for pad in Layout.PADS:
		if String(pad[0]) in ["Civic square","Sunport ferry court","Palm ferry court"]:continue
		var at:=w(pad[1])
		var radius:=float(pad[2])*Layout.SCALE+7.0
		var top:=float(pad[3])
		var steps:=28
		for k in steps:
			var a:=TAU*k/steps
			var p:=at+Vector2.from_angle(a)*radius
			var rise:=gy(at+Vector2.from_angle(a)*(radius+5.0))-top
			if rise<2.2 or road_distance(p)<1.5:continue
			var height:=minf(rise+.6,7.0)
			var wall:=MeshInstance3D.new()
			var cube:=BoxMesh.new()
			cube.size=Vector3(TAU*radius/steps+.4,height,1.1)
			wall.mesh=cube
			wall.material_override=stone
			wall.position=v3(p,top+height*.5-.3)
			wall.rotation.y=-a+PI*.5
			add_child(wall)
			var body:=StaticBody3D.new()
			body.collision_layer=1
			body.collision_mask=0
			var shape:=CollisionShape3D.new()
			var box:=BoxShape3D.new()
			box.size=cube.size
			shape.shape=box
			body.add_child(shape)
			wall.add_child(body)
			count+=1
	print("  pad retaining walls: %d" % count)

## Rounded curb returns: where a road ends on another, fill both corners with an
## asphalt fillet tangent to the two carriageway edges.
func junctions(tool:SurfaceTool)->void:
	var rows:=Layout.roads()
	for row in rows:
		if row[0] in Layout.FOOTPATHS:continue
		var pts:=world_points(row)
		for e in [0,pts.size()-1]:
			var j:Vector2=pts[e]
			var b:Vector2=(pts[1 if e==0 else e-1]-j).normalized()
			var hb:=float(row[1])*.5
			for other in rows:
				if other==row or other[0] in Layout.FOOTPATHS:continue
				var ops:=world_points(other)
				for k in range(ops.size()-1):
					var q:=Geometry2D.get_closest_point_to_segment(j,ops[k],ops[k+1])
					if q.distance_to(j)>1.0:continue
					var d:Vector2=(ops[k+1]-ops[k]).normalized()
					# A road that merely continues another (end to end) needs no fillet.
					if absf(d.dot(b))>.94:continue
					var hp:=float(other[1])*.5
					var np:=Vector2(-d.y,d.x)
					if np.dot(b)<0:np=-np
					for side:float in [-1.0,1.0]:
						var nb:=Vector2(-b.y,b.x)*side
						var along:=d if d.dot(nb)>0 else -d
						fillet(tool,j+nb*hb,b,j+np*hp,along,7.0)
					break

func fillet(tool:SurfaceTool,p1:Vector2,d1:Vector2,p2:Vector2,d2:Vector2,radius:float)->void:
	# Corner where the branch edge (p1 + d1 t) meets the main edge (p2 + d2 u).
	var hit:Variant=Geometry2D.line_intersects_line(p1,d1,p2,d2)
	if hit==null:return
	var c:Vector2=hit
	var theta:=d1.angle_to(d2)
	theta=absf(theta)
	if theta<.25 or theta>2.9:return
	var reach:=minf(radius/tan(theta*.5),12.0)
	var r:=reach*tan(theta*.5)
	var t1:=c+d1*reach
	var t2:=c+d2*reach
	var centre:=c+(d1+d2).normalized()*(r/sin(theta*.5))
	var a1:=(t1-centre).angle()
	var a2:=(t2-centre).angle()
	var sweep:=wrapf(a2-a1,-PI,PI)
	var arc:Array[Vector2]=[]
	var steps:=10
	for i in steps+1:arc.append(centre+Vector2.from_angle(a1+sweep*i/steps)*r)
	var lift:=.135
	for i in steps:
		# Same winding as the road ribbons (counter-clockwise in x/z), so it faces up.
		var tri:Array[Vector2]=[c,arc[i],arc[i+1]]
		if (arc[i]-c).cross(arc[i+1]-c)<0:tri=[c,arc[i+1],arc[i]]
		for p:Vector2 in tri:
			tool.set_uv(p)
			tool.set_uv2(Vector2(.5,0))
			tool.add_vertex(v3(p,gy(p)+lift))
