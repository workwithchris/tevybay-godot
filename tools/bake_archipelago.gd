extends SceneTree

const SECTOR := 100.0
var materials: Array[StandardMaterial3D]=[]
var model_cache: Dictionary={}
var bounds_cache: Dictionary={}
var walk_cache: Dictionary={}
var city_edits:Dictionary={}
var city_variant:=false
var district_art:Dictionary={}
var district_materials:Dictionary={}
var heritage:Dictionary={}
var heritage_walks:Dictionary={}
var island_surfaces:Dictionary={}
var tevy_foliage:Dictionary={}
var crest_green:Dictionary={}
var tideworks:Dictionary={}
var stone:StandardMaterial3D
var pads:SurfaceTool
var num_batched:=0
var approach_mesh:SurfaceTool
var num_approaches:=0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<1 or args.size()>2:
		push_error("Usage: --script res://tools/bake_archipelago.gd -- /absolute/raw-sector-folder [--city-variant]")
		quit(2)
		return
	city_variant="--city-variant" in args
	if city_variant:
		if FileAccess.file_exists("res://data/sunport-tideworks.json"):
			tideworks=JSON.parse_string(FileAccess.get_file_as_string("res://data/sunport-tideworks.json"))
		if FileAccess.file_exists("res://data/pinecrest-green.json"):
			crest_green=JSON.parse_string(FileAccess.get_file_as_string("res://data/pinecrest-green.json"))
		if FileAccess.file_exists("res://data/heritage-foliage-sectors.json"):
			tevy_foliage=JSON.parse_string(FileAccess.get_file_as_string("res://data/heritage-foliage-sectors.json"))
		if FileAccess.file_exists("res://data/island-surface-sectors.json"):
			island_surfaces=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-surface-sectors.json"))
		if FileAccess.file_exists("res://data/heritage-sectors.json"):
			heritage=JSON.parse_string(FileAccess.get_file_as_string("res://data/heritage-sectors.json"))
		if FileAccess.file_exists("res://data/heritage-walk-sectors.json"):
			heritage_walks=JSON.parse_string(FileAccess.get_file_as_string("res://data/heritage-walk-sectors.json"))
		if FileAccess.file_exists("res://data/island-art-sectors.json"):
			district_art=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-art-sectors.json"))
		city_edits=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
		stone=StandardMaterial3D.new()
		stone.albedo_color=Color("#ab9d89")
		stone.albedo_texture=preload("res://assets/world/stone-wall_stone_wall_lod2_color.png")
		stone.normal_enabled=true
		stone.normal_texture=preload("res://assets/world/stone-wall_stone_wall_lod2_normal.png")
		stone.normal_scale=.55
		stone.roughness=.9
		stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		stone.uv1_triplanar=true
		stone.uv1_scale=Vector3(.63,.63,.63)
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/archipelago.json"))
	for row in [
		["asphalt","#c1c7ca","asphalt",.25],
		["sidewalk","#dbd7ce","paving-slabs",.5],
		["plaza","#d6d5ca","cobblestone",.5],
		["grass","#9aa17b","meadow-ground",.3],
		["sand","#b8a88b","lake-sand",.25],
		["paint","#dedccb","",1.0],
	]:
		if city_variant:
			materials.append(load("res://world/"+String(row[0])+".tres"))
			continue
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color(row[1])
		m.roughness=.94
		if row[2]!="":
			m.albedo_texture=load("res://assets/%s.png" % row[2])
			m.uv1_scale=Vector3(row[3],row[3],1)
			if row[0] in ["asphalt","sidewalk","plaza"]:
				m.normal_enabled=true
				m.normal_scale=.31 if row[0]=="asphalt" else .43
				m.normal_texture=load("res://assets/%s-normal.png" % row[2])
				m.roughness=1.0
				m.roughness_texture=load("res://assets/%s-orm.png" % row[2])
				m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN

		var filename:String="res://world/"+row[0]+".tres"
		if ResourceSaver.save(m,filename)!=OK:
			push_error(filename)
			quit(2)
			return
		m.take_over_path(filename)
		materials.append(m)
	if city_variant:prepare_district_materials()
	var baked:=0
	for key in (city_edits.keys() if city_variant else manifest["keys"]):
		var src:String=str(args[0])+"/"+key+".json"
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(src))
		if await bake(data,key)==false:
			quit(2)
			return
		baked+=1
		if baked%40==0:print("Baked ",baked," / ",manifest["keys"].size())
	print("TEVY_BAKE PASS: ",baked," sectors")
	quit()

func prepare_district_materials()->void:
	var palettes:Dictionary={
		"saltwick":[Color("#878483"),Color("#9d9580"),Color("#ad9e83"),Color("#948873"),Color("#a69a81"),Color("#aaa08b")],
		"ironhaven":[Color("#929598"),Color("#a39e98"),Color("#a79886"),Color("#847565"),Color("#9d8e7c"),Color("#b3a884")],
	}
	for district in palettes:
		var options:Array[StandardMaterial3D]=[]
		for i in materials.size():
			var mat:StandardMaterial3D=materials[i].duplicate()
			mat.albedo_color=palettes[district][i]
			mat.roughness=.94
			options.append(mat)
		district_materials[district]=options

func put(root:Node,parent:Node,node:Node)->void:
	parent.add_child(node)
	node.owner=root

func bake(data:Dictionary,key:String) -> bool:
	var world:=Node3D.new()
	world.name="Sector_"+key
	root.add_child(world)
	var offset:=Vector3(float(data.x)*SECTOR,0,float(data.z)*SECTOR)
	world.position=offset
	var mesh:=ArrayMesh.new()
	var local_mats:Array=district_materials.get(district_art.get(key,""),materials)
	for row in data.mesh:
		var coords:Array=row[1]
		var samples:=PackedVector3Array()
		var uvs:=PackedVector2Array()
		samples.resize(coords.size()/3)
		uvs.resize(samples.size())
		for i in samples.size():
			samples[i]=Vector3(coords[i*3],coords[i*3+1],coords[i*3+2])
			uvs[i]=Vector2(samples[i].x+offset.x,samples[i].z+offset.z)
		var s:=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(local_mats[int(row[0])])
		for i in samples.size():
			s.set_uv(uvs[i])
			s.add_vertex(samples[i])
		for j in row[2]:
			s.add_index(int(j))
		s.generate_normals()
		if int(row[0])<3:s.generate_tangents()
		s.commit(mesh)
	if mesh.get_surface_count()>0:
		var terrain:=MeshInstance3D.new()
		terrain.name="Terrain"
		terrain.mesh=mesh
		terrain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		put(world,world,terrain)
		collision(world,world,mesh.create_trimesh_shape(),Vector3.ZERO,3)
	if not data.paint.is_empty():
		var s:=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(local_mats[5])
		for row in data.paint:
			for k in [0,1,2,1,3,2]:
				s.add_vertex(Vector3(row[k*3],row[k*3+1],row[k*3+2])-offset)
		s.generate_normals()
		var paint:=MeshInstance3D.new()
		paint.name="RoadPaint"
		paint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		paint.mesh=s.commit()
		put(world,world,paint)
	pads=SurfaceTool.new()
	num_batched=0
	approach_mesh=SurfaceTool.new()
	approach_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	approach_mesh.set_material(materials[1])
	num_approaches=0
	var swaps:Dictionary=city_edits.get(key,{})
	for p in data.props:
		var swapped:bool=swaps.has(p[0])
		make_prop(world,swaps[p[0]] if swapped else p,offset,swapped)
	if num_batched>0:
		pads.set_material(stone)
		var batch:=MeshInstance3D.new()
		batch.name="SurveyedFootingBatch"
		batch.mesh=pads.commit()
		put(world,world,batch)
	if num_approaches>0:
		approach_mesh.generate_normals()
		approach_mesh.generate_tangents()
		var walkway:=MeshInstance3D.new()
		walkway.name="SurveyedFrontageWalks"
		walkway.mesh=approach_mesh.commit()
		walkway.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		put(world,world,walkway)
		collision(world,world,walkway.mesh.create_trimesh_shape(),Vector3.ZERO,3)
	for landmark in heritage.get(key,[]):
		if landmark.id!="square-court-trees":place_heritage(world,landmark,offset)
	for plant in tevy_foliage.get(key,[]):place_tevy_foliage(world,plant,offset)
	if heritage_walks.has(key):place_heritage_walk(world,offset,heritage_walks[key])
	for id in island_surfaces.get(key,{}):place_island_surface(world,offset,id,island_surfaces[key][id])
	if key=="0_-1" and not tideworks.is_empty():
		var index:=0
		for p in tideworks.props:
			var scene:=load("res://assets/"+String(p[0])+".glb") as PackedScene
			if not scene:continue
			var prop:=scene.instantiate() as Node3D
			prop.name="TideworksFixture"+str(index)
			prop.position=Vector3(p[1],0,p[2])-offset
			prop.rotation.y=p[3]
			put(world,world,prop)
			index+=1
	if key=="-1_-12" and not crest_green.is_empty():
		place_ridge_lodge_steps(world,offset)
		var count:=0
		for p in crest_green.props:
			var scene:=load("res://assets/"+String(p[0])+".glb") as PackedScene
			if not scene:continue
			var prop:=scene.instantiate() as Node3D
			prop.name="RidgeGreenProp"+str(count)
			prop.position=Vector3(p[1],p[2],p[3])-offset
			prop.rotation.y=p[4]
			prop.scale=Vector3.ONE*float(p[5])
			put(world,world,prop)
			count+=1
	var output:=PackedScene.new()
	var ok:=output.pack(world)==OK and ResourceSaver.save(output,("res://world/city_sectors/" if city_variant else "res://world/sectors/")+key+".scn",ResourceSaver.FLAG_COMPRESS)==OK
	world.free()
	return ok

func collision(root:Node,parent:Node3D,shape:Shape3D,center:Vector3,layer:=1) -> void:
	if not shape:return
	var body:=StaticBody3D.new()
	body.position=center
	body.collision_layer=layer
	put(root,parent,body)
	var node:=CollisionShape3D.new()
	node.shape=shape
	put(root,body,node)

func aabb_of(model:Node3D)->AABB:
	var a:=AABB()
	for n in model.find_children("*","MeshInstance3D",true,false):
		var item:=n as MeshInstance3D
		var transformed: AABB=(model.global_transform.affine_inverse()*item.global_transform)*item.get_aabb()
		a=transformed if not a.has_volume() else a.merge(transformed)
	return a

func make_prop(world:Node3D,p:Array,offset:Vector3,updated:=false)->void:
	var scene_path:String=p[1]
	if not model_cache.has(scene_path):
		model_cache[scene_path]=load(scene_path)
	var scene:=model_cache[scene_path] as PackedScene
	if not scene:
		return
	var root:=Node3D.new()
	root.name=String(p[0]).validate_node_name()
	root.position=Vector3(p[2],p[3],p[4])-offset
	put(world,world,root)
	var vis:=scene.instantiate() as Node3D
	put(world,root,vis)
	if not bounds_cache.has(scene_path):
		bounds_cache[scene_path]=aabb_of(vis)
	var a:AABB=bounds_cache[scene_path]
	vis.position.y=-a.position.y
	if p[6]=="cylinder":
		var shape:=CylinderShape3D.new()
		shape.radius=clampf(minf(a.size.x,a.size.z)*.14,.12,.45)
		shape.height=clampf(a.size.y,.40,2.4)
		collision(world,root,shape,Vector3(0,shape.height/2,0))
	elif p[6]=="box" and a.has_volume():
		var box:=BoxShape3D.new()
		box.size=(a.size*Vector3(.92,.98,.92)).max(Vector3(.16,.16,.16))
		collision(world,root,box,a.get_center()+vis.position)
	root.rotation.y=float(p[5])

	if updated and p[9] is Dictionary:
		var f:Dictionary=p[9]
		if f.has("approach"):add_approach(f.approach,offset)
		var at:=Vector3(f.x,f.top-f.depth*.5,f.z)
		var base:=BoxMesh.new()
		base.size=Vector3(f.width,f.depth,f.length)
		base.material=stone
		if f.get("batch",false):
			pads.append_from(base,0,root.transform*Transform3D(Basis.IDENTITY,at))
			num_batched+=1
		else:
			var visible:=MeshInstance3D.new()
			visible.name="SurveyedStoneFoundation"
			visible.position=at
			visible.mesh=base
			put(world,root,visible)
		var support:=BoxShape3D.new()
		support.size=base.size
		collision(world,root,support,at)

func add_approach(a:Dictionary,offset:Vector3)->void:
	var right:=Vector3(cos(a.yaw),0,-sin(a.yaw))*float(a.width)*.5
	var points:Array=a.points
	for j in range(points.size()-1):
		var from:=Vector3(points[j][0],points[j][1],points[j][2])
		var to:=Vector3(points[j+1][0],points[j+1][1],points[j+1][2])
		for vertex in [from-right,from+right,to-right,to-right,from+right,to+right]:
			approach_mesh.set_uv(Vector2(vertex.x,vertex.z))
			approach_mesh.add_vertex(vertex-offset)
	num_approaches+=1

func place_heritage_walk(world:Node3D,offset:Vector3,vertices:Array)->void:
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:StandardMaterial3D=materials[2].duplicate()
	mat.albedo_color=Color("#b88e6d")
	mat.roughness=.92
	strip.set_material(mat)
	for p in vertices:
		strip.set_uv(Vector2(p[0],p[2]))
		strip.add_vertex(Vector3(p[0],p[1],p[2])-offset)
	strip.generate_normals()
	strip.generate_tangents()
	var walk:=MeshInstance3D.new()
	walk.name="BasantapurTrailSurface"
	walk.mesh=strip.commit()
	walk.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(world,world,walk)

func place_heritage(world:Node3D,asset:Dictionary,offset:Vector3)->void:
	var scene:=load(asset.path) as PackedScene
	if not scene:return
	var node:=Node3D.new()
	node.name=("heritage_"+String(asset.id)).validate_node_name()
	node.position=Vector3(asset.p[0],asset.p[1],asset.p[2])-offset
	node.rotation.y=-PI*.5
	put(world,world,node)
	put(world,node,scene.instantiate())
	# Use closed authored building footprints, including courtyard rings.
	# These blockers have no roof/floor faces; the original floor stays walkable.
	var faces:=PackedVector3Array()
	for entry in asset.collision:
		var rings:Array=[]
		if entry.has("poly"):
			rings.append(entry.poly)
			rings.append_array(entry.get("holes",[]))
		else:
			var ring:Array=[]
			for i in 12:
				var theta:=TAU*i/12.0
				ring.append([entry.x+cos(theta)*entry.r,entry.z+sin(theta)*entry.r])
			rings.append(ring)
		for ring in rings:
			if ring.size()<3:continue
			for i in ring.size():
				var a:=Vector3(ring[i][0],-.5,ring[i][1])
				var n:Array=ring[(i+1)%ring.size()]
				var b:=Vector3(n[0],-.5,n[1])
				if a.distance_squared_to(b)<.001:continue
				var h:=Vector3.UP*maxf(2.5,float(entry.get("top",7.0)))
				faces.append_array(PackedVector3Array([a,b,a+h,a+h,b,b+h]))
	if not faces.is_empty():
		var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision=true
		collision(world,node,shape,Vector3.ZERO)

func place_island_surface(world:Node3D,offset:Vector3,id:String,vertices:Array)->void:
	var strip:=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:StandardMaterial3D=materials[2 if id.begins_with("basantapur") else 0].duplicate()
	mat.albedo_color=Color("#a57555") if id.begins_with("basantapur") else (Color("#888074") if id.begins_with("saltwick") else Color("#777671"))
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.94
	if id=="sunport-tideworks":
		mat=materials[1].duplicate()
		mat.albedo_color=Color("#91a29e")
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if id=="pinecrest-service" or id.begins_with("pinecrest-green-"):
		mat=materials[2].duplicate()
		mat.albedo_color=Color("#989083")
		mat.roughness=.96
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	strip.set_material(mat)
	for p in vertices:
		strip.set_uv(Vector2(p[0],p[2]))
		strip.add_vertex(Vector3(p[0],p[1],p[2])-offset)
	strip.generate_normals()
	strip.generate_tangents()
	var pad:=MeshInstance3D.new()
	pad.name=id.validate_node_name()
	pad.mesh=strip.commit()
	pad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(world,world,pad)
	if id=="pinecrest-service":collision(world,world,pad.mesh.create_trimesh_shape(),Vector3.ZERO,3)

func place_tevy_foliage(world:Node3D,record:Dictionary,offset:Vector3)->void:
	var path:String=record.path
	if not model_cache.has(path):model_cache[path]=load(path)
	var scene:=model_cache[path] as PackedScene
	if not scene:return
	var parent:=Node3D.new()
	parent.name="TevyFoliage"
	parent.position=Vector3(record.p[0],record.p[1],record.p[2])-offset
	parent.rotation.y=record.yaw
	put(world,world,parent)
	var fig:=scene.instantiate() as Node3D
	fig.scale=Vector3.ONE*float(record.k)
	put(world,parent,fig)
	if record.solid:
		var trunk:=CylinderShape3D.new()
		trunk.radius=.9*float(record.k)
		trunk.height=3.1*float(record.k)
		collision(world,parent,trunk,Vector3.UP*(trunk.height*.5-.1))

func place_ridge_lodge_steps(world:Node3D,offset:Vector3)->void:
	# Stair visuals with one continuous stair-walking collision ramp to avoid
	# snagging the player's capsule on individual risers.
	const X:float=-30.65
	const LOW_Z:float=-1151.65
	const HIGH_Z:float=-1157.87
	const LOW:float=58.379
	const HIGH:float=60.682
	const WIDTH:float=1.72
	const N:int=15
	var stonework:=SurfaceTool.new()
	stonework.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_y:=57.75
	for i in N:
		var a:=float(i)/N
		var b:=float(i+1)/N
		var z0:=lerpf(LOW_Z,HIGH_Z,a)
		var z1:=lerpf(LOW_Z,HIGH_Z,b)
		var y:=lerpf(LOW,HIGH,b)
		var block:=BoxMesh.new()
		block.size=Vector3(WIDTH,y-floor_y,z0-z1+.002)
		stonework.append_from(block,0,Transform3D(Basis.IDENTITY,Vector3(X,(y+floor_y)*.5,(z0+z1)*.5)-offset))
	stonework.set_material(materials[2])
	var tread:=MeshInstance3D.new()
	tread.name="RidgeLodgeStoneSteps"
	tread.mesh=stonework.commit()
	put(world,world,tread)
	var shape:=ConvexPolygonShape3D.new()
	var hull:=PackedVector3Array()
	for side in [-.5,.5]:
		hull.append(Vector3(X+WIDTH*side,LOW,LOW_Z)-offset)
		hull.append(Vector3(X+WIDTH*side,HIGH,HIGH_Z)-offset)
		hull.append(Vector3(X+WIDTH*side,LOW-.15,LOW_Z)-offset)
		hull.append(Vector3(X+WIDTH*side,HIGH-.15,HIGH_Z)-offset)
	shape.points=hull
	collision(world,world,shape,Vector3.ZERO,3)
