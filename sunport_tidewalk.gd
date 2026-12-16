extends Node3D

# A sheltered water balcony, not an extension of the delivery or forklift lane.
const WIDTH:=3.2
const DECK_Y:=.095
const ENTRY_Y:=.007
const ROUTE:=[Vector2(15.5,10.4),Vector2(15.5,13.85),Vector2(30.0,15.75),Vector2(46.0,18.5),Vector2(53.0,19.0),Vector2(53.0,10.2),Vector2(69.0,10.2),Vector2(69.0,19.3),Vector2(76.0,18.4),Vector2(76.0,10.55)]
const LOOKOUT:=Vector2(47.5,22.5)
const RAIL:PackedScene=preload("res://assets/guardrail-section.glb")
const BENCH:PackedScene=preload("res://assets/park-bench.glb")
const POST:PackedScene=preload("res://assets/black-steel-street-bollard.glb")
var hull:Material
var masonry:StandardMaterial3D
var strips:=0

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
		var ya:=ENTRY_Y if i in [0,6] else DECK_Y
		var yb:=ENTRY_Y if i in [4,8] else DECK_Y
		var width:=WIDTH if i!=3 else 3.45
		add_strip(deck_mesh,work_base,a,b,ya,yb,width)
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
				if pos.x>43.2 and pos.x<51.5:continue
				var yaw:=-atan2(forward.y,forward.x)
				batch_prop(rail_meshes,RAIL,pos-forward*2.0,Vector3.ONE,yaw,DECK_Y)
				var edge:=BoxShape3D.new()
				edge.size=Vector3(4.0,.78,.13)
				put_shape(work_base,edge,Vector3(pos.x,DECK_Y+.40,pos.y),Basis(Vector3.UP,yaw))
	# Observation deck branches east of the working quay without blocking its boat or pontoon.
	add_strip(deck_mesh,work_base,Vector2(47.5,18.6),LOOKOUT,DECK_Y,DECK_Y,7.6)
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
	finish(deck_mesh,"TidewalkTimber")
	finish(supports,"TidewalkSupports")
	for key in rail_meshes:finish(rail_meshes[key],"TidewalkTevyFixtures")

func add_strip(surface:SurfaceTool,support:StaticBody3D,a:Vector2,b:Vector2,ya:float,yb:float,width:float)->void:
	var d:=b-a
	var u:=Vector2(-d.y,d.x).normalized()*width*.5
	# A small overlap at elbows closes an otherwise visible seam after rotation.
	var along:=d.normalized()*.27
	var q:=[a-u-along,a+u-along,b-u+along,b+u+along]
	var ys:=[ya,ya,yb,yb]
	var hull_pts:=PackedVector3Array()
	for i in range(4):
		var v:=Vector3(q[i].x,ys[i],q[i].y)
		hull_pts.append(v)
		hull_pts.append(v-Vector3.UP*.21)
	for i in [0,2,1,1,2,3]:
		var coord:Vector2=q[i]
		surface.set_uv(coord)
		surface.add_vertex(Vector3(coord.x,ys[i],coord.y))
	for face in [[0,1],[1,3],[3,2],[2,0]]:
		var p:Vector2=q[face[0]]
		var t:Vector2=q[face[1]]
		var top:=Vector3(p.x,ys[face[0]],p.y)
		var end:=Vector3(t.x,ys[face[1]],t.y)
		for v in [top,end,top-Vector3.UP*.21,top-Vector3.UP*.21,end,end-Vector3.UP*.21]:
			surface.set_uv(Vector2(v.x+v.z,v.y))
			surface.add_vertex(v)
	var shape:=ConvexPolygonShape3D.new()
	shape.points=hull_pts
	put_shape(support,shape,Vector3.ZERO,Basis.IDENTITY)
	strips+=1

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
	if label=="TidewalkTimber":tool.generate_normals()
	var mesh:=tool.commit()
	if not mesh or mesh.get_surface_count()==0:return
	var batch:=MeshInstance3D.new()
	batch.name=label
	batch.mesh=mesh
	add_child(batch)
