extends Node3D

# A sheltered water balcony, not an extension of the delivery or forklift lane.
const WIDTH:=3.2
const DECK_Y:=.095
const ENTRY_Y:=.007
const ROUTE:=[Vector2(15.5,10.4),Vector2(15.5,13.85),Vector2(30.0,15.75),Vector2(46.0,18.5),Vector2(53.0,19.0),Vector2(53.0,10.2),Vector2(69.0,10.2),Vector2(69.0,19.3),Vector2(76.0,18.4),Vector2(76.0,10.55)]
# The marina leg approaches the existing ramp from its landside shoulder.
const MARINA_ROUTE:=[Vector2(76,10.55),Vector2(80,14.6),Vector2(92,16.9),Vector2(103,16.9),Vector2(111,13.0),Vector2(115.4,8.2),Vector2(120,7)]
const MARINA_LAMPS:=[Vector2(92.8,19.1),Vector2(103.2,19.1)]
const MARINA_COURT:=Vector2(99,21.0)
const LOOKOUT:=Vector2(47.5,22.5)
const RAIL:PackedScene=preload("res://assets/guardrail-section.glb")
const BENCH:PackedScene=preload("res://assets/park-bench.glb")
const POST:PackedScene=preload("res://assets/black-steel-street-bollard.glb")
const WALL:PackedScene=preload("res://assets/world/stone-wall.glb")
const LIMESTONE:PackedScene=preload("res://assets/world/limestone-boulder-flat.glb")
const GRASS:PackedScene=preload("res://assets/world/red-oat-grass-clump.glb")
const OLIVE:PackedScene=preload("res://assets/olive-tree.glb")
const MARINA_LAMP_SCALE:=.51
const LAMP:PackedScene=preload("res://assets/city-street-lamp.glb")
var hull:Material
var quay_stone:ShaderMaterial
var masonry:StandardMaterial3D
var decks:=0

func setup(timber:Material)->void:
	hull=timber
	masonry=StandardMaterial3D.new()
	masonry.albedo_color=Color("#4a5b60")
	masonry.roughness=.95
	var deck_mesh:=SurfaceTool.new()
	deck_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	deck_mesh.set_material(hull)
	var supports:=SurfaceTool.new()
	supports.begin(Mesh.PRIMITIVE_TRIANGLES)
	supports.set_material(masonry)
	var rail_meshes:Dictionary={}
	var work_base:=StaticBody3D.new()
	work_base.name="TidewalkCollision"
	work_base.collision_layer=3
	add_child(work_base)
	for i in range(ROUTE.size()-1):
		if i==5:continue # Keep the ferry access open: use the existing landside sidewalk here.
		var a:Vector2=ROUTE[i]
		var b:Vector2=ROUTE[i+1]
		var width:=WIDTH if i!=3 else 3.45
		if i in [1,2,3,7]:
			var forward:Vector2=(b-a).normalized()
			var outer:=Vector2(-forward.y,forward.x)
			for j in range(2,floori(a.distance_to(b)),5):
				var foot:=a+forward*float(j)
				for side in [-.76,.76]:
					add_pile(supports,foot+outer*side,DECK_Y)
			var count:=maxi(1,int((a.distance_to(b)-1.0)/4.15))
			for j in count:
				var pos:=a.lerp(b,(float(j)+.5)/count)+outer*(width*.5-.08)
				if pos.x>41.4 and pos.x<53.3:continue
				var yaw:=-atan2(forward.y,forward.x)
				batch_prop(rail_meshes,RAIL,pos-forward*2.0,Vector3.ONE,yaw,DECK_Y)
				var edge:=BoxShape3D.new()
				edge.size=Vector3(4.0,.78,.13)
				put_shape(work_base,edge,Vector3(pos.x,DECK_Y+.40,pos.y),Basis(Vector3.UP,yaw))
	# One clean perimeter per deck; widening a bay does not stack coplanar boards.
	var west:Array=[ROUTE[0],ROUTE[1],ROUTE[2],Vector2(43.9,18.15),Vector2(45.1,18.35),ROUTE[3],Vector2(50.5,18.81),Vector2(51.9,18.92),ROUTE[4],ROUTE[5]]
	add_ribbon(deck_mesh,work_base,west,{4:22.5,5:22.5,6:22.5})
	quay_stone=ShaderMaterial.new()
	quay_stone.shader=preload("res://sunport_quay_stone.gdshader")
	quay_stone.set_shader_parameter("mineral",preload("res://assets/world/stone-wall_stone_wall_lod2_color.png"))
	var stone:=SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_material(quay_stone)
	var east:Array=[ROUTE[6],ROUTE[7],ROUTE[8],ROUTE[9],MARINA_ROUTE[1],MARINA_ROUTE[2],Vector2(93.15,16.9),Vector2(102.85,16.9),MARINA_ROUTE[3],MARINA_ROUTE[4],MARINA_ROUTE[5]]
	add_ribbon(stone,work_base,east,{6:22.28,7:22.28},{3:ENTRY_Y})
	for pos in [Vector2(44.1,22.4),Vector2(50.8,22.4),Vector2(47.5,22.64)]:
		add_pile(supports,pos,DECK_Y)
	for x in [45.3,49.45]:
		var edge_pos:=Vector2(x,22.5)
		batch_prop(rail_meshes,RAIL,edge_pos-Vector2(2,0),Vector3.ONE,0.0,DECK_Y)
		var guard:=BoxShape3D.new()
		guard.size=Vector3(4.17,.78,.13)
		put_shape(work_base,guard,Vector3(x,DECK_Y+.4,22.5),Basis.IDENTITY)
	batch_prop(rail_meshes,BENCH,Vector2(45.1,21.0),Vector3.ONE,PI,DECK_Y)
	batch_prop(rail_meshes,BENCH,Vector2(50.0,21.0),Vector3.ONE,PI,DECK_Y)
	for x in [43.73,51.2]:batch_prop(rail_meshes,POST,Vector2(x,22.2),Vector3.ONE,0.0,DECK_Y)
	build_marina(supports,work_base,rail_meshes)
	finish(deck_mesh,"TidewalkTimber")
	finish(stone,"TidewalkStone")
	finish(supports,"TidewalkSupports")
	for key in rail_meshes:finish(rail_meshes[key],"TidewalkTevyFixtures")

func build_marina(piles:SurfaceTool,body:StaticBody3D,batches:Dictionary)->void:
	for i in range(MARINA_ROUTE.size()-2):
		var a:Vector2=MARINA_ROUTE[i]
		var b:Vector2=MARINA_ROUTE[i+1]
		var ya:=ENTRY_Y if i==0 else DECK_Y
		var yb:=ENTRY_Y if i==4 else DECK_Y
		for n in range(2,floori(a.distance_to(b)),4):
			var along:Vector2=(b-a).normalized()
			var side:=Vector2(-along.y,along.x)*1.12
			var p:=a+along*n
			var y:=lerpf(ya,yb,float(n)/a.distance_to(b))
			add_pile(piles,p+side,y)
			add_pile(piles,p-side,y)
		if i in [1,3]:
			var dir:Vector2=(b-a).normalized()
			var edge:=Vector2(-dir.y,dir.x)*1.49
			for n in range(2,floori(a.distance_to(b))-1,3):
				marina_guard(body,batches,a+dir*n+edge,-atan2(dir.y,dir.x))
	for x in [93.35,95.25,100.75,102.65]:
		add_pile(piles,Vector2(x,22.04),DECK_Y)
	for x in [94.2,97.15,100.1,102.75]:
		marina_guard(body,batches,Vector2(x,22.0),0)
	# An open water terrace instead of a road shelter. Seating stays behind the through line.
	for x in [95.0,98.2,101.4]:
		batch_prop(batches,BENCH,Vector2(x,20.95),Vector3.ONE,0,DECK_Y)
		var seat:=BoxShape3D.new()
		seat.size=Vector3(1.55,.62,.60)
		put_shape(body,seat,Vector3(x,DECK_Y+.31,20.95),Basis.IDENTITY)
	for p:Vector2 in MARINA_LAMPS:
		batch_prop(batches,LAMP,p,Vector3.ONE*MARINA_LAMP_SCALE,0,DECK_Y)
		var base:=BoxShape3D.new()
		base.size=Vector3(.25,.92,.25)
		put_shape(body,base,Vector3(p.x,DECK_Y+.46,p.y),Basis.IDENTITY)
	plant_marina(body,batches)

func plant_marina(body:StaticBody3D,batches:Dictionary)->void:
	# Small planting pockets follow the sheltered/land edge and leave the crossing clear.
	for p:Vector2 in [Vector2(85.5,11.5),Vector2(90,12.05),Vector2(107.8,10.9)]:
		batch_prop(batches,WALL,p,Vector3(1.15,.57,1),0,0)
		var structure:=BoxShape3D.new()
		structure.size=Vector3(3.40,.43,.75)
		put_shape(body,structure,Vector3(p.x,.215,p.y),Basis.IDENTITY)
		for i in range(5):
			batch_prop(batches,GRASS,p+Vector2((i-2)*.68,.76+.30*cos(i*2.0)),Vector3.ONE*(.53+float(i%3)*.14),i*.94,-.018)
	for p:Vector2 in [Vector2(90.0,10.65),Vector2(108.4,11.3)]:
		batch_prop(batches,OLIVE,p,Vector3.ONE*.76,.56,0)
		var trunk:=CylinderShape3D.new()
		trunk.radius=.24
		trunk.height=1.4
		put_shape(body,trunk,Vector3(p.x,.69,p.y),Basis.IDENTITY)
	# A small revetment sits in the bank below the central parapet, with clear dock approaches.
	for i in range(9):
		var x:=92.9+i*1.38
		var z:=22.75+.25*sin(i*1.6)
		var size:=.66+float(i%3)*.21
		batch_prop(batches,LIMESTONE,Vector2(x,z),Vector3(size,1.0,size),i*1.71,-1.55-.085*i)
	for site in [Vector3(81.8,-.28,17.7),Vector3(83.05,-.43,18.6),Vector3(110.7,-.78,16.8),Vector3(112,-.92,17.7)]:
		batch_prop(batches,LIMESTONE,Vector2(site.x,site.z),Vector3(.72,.63,.76),site.x,site.y)

func marina_guard(body:StaticBody3D,batches:Dictionary,at:Vector2,yaw:float)->void:
	# Half-metre local stone parapet; no motorway rail or street-height barrier.
	var base:=Basis(Vector3.UP,yaw)
	batch_prop(batches,WALL,at,Vector3(1.0,.64,.67),yaw,DECK_Y)
	var fence:=BoxShape3D.new()
	fence.size=Vector3(2.92,.54,.50)
	put_shape(body,fence,Vector3(at.x,DECK_Y+.27,at.y),base)

func add_ribbon(surface:SurfaceTool,body:StaticBody3D,axis:Array,bays:Dictionary,dips:Dictionary={})->void:
	var sides:Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]
	for i in axis.size():
		var at:Vector2=axis[i]
		var before:Vector2=(at-axis[i-1]).normalized() if i>0 else (axis[1]-at).normalized()
		var after:Vector2=(axis[i+1]-at).normalized() if i+1<axis.size() else before
		var middle:Vector2=(before+after).normalized()
		var edge:=Vector2(-middle.y,middle.x)*(WIDTH*.5/maxf(.28,middle.dot(before)))
		var inside:=at-edge
		var outside:=at+edge
		if bays.has(i):outside.y=bays[i]
		var y:float=dips.get(i,ENTRY_Y if i==0 or i==axis.size()-1 else DECK_Y)
		sides[0].append(Vector3(inside.x,y,inside.y))
		sides[1].append(Vector3(outside.x,y,outside.y))
	var top:=PackedVector3Array()
	for i in range(axis.size()-1):
		var a:=sides[0][i]
		var b:=sides[0][i+1]
		var c:=sides[1][i]
		var d:=sides[1][i+1]
		for v:Vector3 in [a,b,c,c,b,d]:
			surface.set_uv(Vector2(v.x,v.z))
			surface.add_vertex(v)
			top.append(v)
		add_fascia(surface,a,b)
		add_fascia(surface,d,c)
	add_fascia(surface,sides[1][0],sides[0][0])
	add_fascia(surface,sides[0][-1],sides[1][-1])
	var shell:=ConcavePolygonShape3D.new()
	shell.set_faces(top)
	put_shape(body,shell,Vector3.ZERO,Basis.IDENTITY)
	decks+=1

func add_fascia(surface:SurfaceTool,a:Vector3,b:Vector3)->void:
	var down:=Vector3.DOWN*.21
	for v:Vector3 in [a,a+down,b,b,a+down,b+down]:
		surface.set_uv(Vector2(v.x+v.z,v.y))
		surface.add_vertex(v)

func add_pile(surface:SurfaceTool,at:Vector2,top:float)->void:
	var box:=BoxMesh.new()
	box.size=Vector3(.29,top+1.73,.29)
	surface.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(at.x,(top-1.73)*.5,at.y)))

func batch_prop(batches:Dictionary,scene:PackedScene,at:Vector2,k:Vector3,yaw:float,floor_y:float)->void:
	var instance:=scene.instantiate() as Node3D
	add_child(instance)
	instance.position=Vector3(at.x,floor_y,at.y)
	instance.rotation.y=yaw
	instance.scale=k
	for mesh in instance.find_children("*","MeshInstance3D",true,false):
		for j in mesh.mesh.get_surface_count():
			var mat:Material=mesh.get_active_material(j)
			if not has_mesh_vertices(mesh.mesh,j):continue
			var target:SurfaceTool=batches.get(mat)
			if not target:
				target=SurfaceTool.new()
				target.begin(Mesh.PRIMITIVE_TRIANGLES)
				target.set_material(mat)
				batches[mat]=target
			target.append_from(mesh.mesh,j,global_transform.affine_inverse()*mesh.global_transform)
	remove_child(instance)
	instance.free()

func has_mesh_vertices(mesh:Mesh,slot:int)->bool:
	return mesh.surface_get_arrays(slot)[Mesh.ARRAY_VERTEX]!=null

func put_shape(body:StaticBody3D,shape:Shape3D,at:Vector3,base:Basis)->void:
	var c:=CollisionShape3D.new()
	c.shape=shape
	c.transform=Transform3D(base,at)
	body.add_child(c)

func finish(tool:SurfaceTool,label:String)->void:
	if label in ["TidewalkTimber","TidewalkStone"]:tool.generate_normals()
	var mesh:=tool.commit()
	if not mesh or mesh.get_surface_count()==0:return
	var batch:=MeshInstance3D.new()
	batch.name=label
	batch.mesh=mesh
	add_child(batch)
