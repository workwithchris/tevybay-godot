extends Node3D

const CROSSING := Vector2(95.6, -.5)
const WALK := [Vector2(96,16.9),Vector2(95.6,11.0),Vector2(95.6,7.2),Vector2(95.6,-9.4),Vector2(95.6,-17.0),Vector2(91.0,-19.4),Vector2(83,-19.4)]
const ARRIVAL := Vector2(95.6,-17)
const OFFICE := Vector2(118,-30)
const SHED := Vector2(81,-26)
const PANEL := preload("res://assets/world/workshop-building.glb")
const BOATSHED := preload("res://assets/boathouse.glb")
const SEAT := preload("res://assets/park-bench.glb")
const BOLLARD := preload("res://assets/black-steel-street-bollard.glb")
const OLIVE := preload("res://assets/olive-tree.glb")
const PALLET := preload("res://assets/wooden-pallet-grey.glb")

func setup(world:Node3D)->void:
	put_building(world,"Boatshed",BOATSHED,SHED,0,Vector3(4.9,3.3,8.6),Vector2(0,-.45))
	put_building(world,"ServiceWorkshop",PANEL,OFFICE,0,Vector3(16.0,6,13.7),Vector2(0,-.7))
	for x in [90.7,100.5]:
		put_fixture(world,"CourtBench",SEAT,Vector2(x,-16.8),PI,Vector3(2.0,.65,.65))
	for x in [92.35,98.85]:
		put_fixture(world,"LandingBollard",BOLLARD,Vector2(x,-10.4),0,Vector3(.25,.65,.25))
	for site in [Vector2(87.3,-17.6),Vector2(104.5,-20)]:
		put_fixture(world,"CourtyardOlive",OLIVE,site,0,Vector3(.31,1.35,.31))
	for site in [Vector2(121.8,-20.0),Vector2(123.05,-20.2)]:
		put_fixture(world,"RepairYardPallet",PALLET,site,0,Vector3(1.17,.15,.78))
	add_crossing()

func put_building(world:Node3D,key:String,scene:PackedScene,site:Vector2,yaw:float,solid:Vector3,center:Vector2)->void:
	var body:=StaticBody3D.new()
	body.name=key
	body.position=Vector3(site.x,0,site.y)
	body.rotation.y=yaw
	add_child(body)
	var model:=scene.instantiate() as Node3D
	body.add_child(model)
	if scene!=BOATSHED:model.position.y=-world.bounds_of(model).position.y
	world.add_shape(body,solid,Vector3(center.x,solid.y*.5,center.y))

func put_fixture(world:Node3D,key:String,scene:PackedScene,site:Vector2,yaw:float,solid:Vector3)->void:
	var body:=StaticBody3D.new()
	body.name=key
	body.position=Vector3(site.x,0,site.y)
	body.rotation.y=yaw
	add_child(body)
	var model:=scene.instantiate() as Node3D
	body.add_child(model)
	model.position.y=-world.bounds_of(model).position.y
	world.add_shape(body,solid,Vector3.UP*solid.y*.5)

func add_crossing()->void:
	# Vehicle lanes stay physically unchanged; paint is one lightweight surface.
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var marking:=StandardMaterial3D.new()
	marking.albedo_color=Color("#ccc4ae")
	marking.roughness=.97
	s.set_material(marking)
	for i in range(18):
		var z:float=-8.25+i*.87
		for p:Vector2 in [Vector2(-1.72,z),Vector2(1.72,z),Vector2(-1.72,z+.35),Vector2(-1.72,z+.35),Vector2(1.72,z),Vector2(1.72,z+.35)]:
			s.add_vertex(Vector3(p.x+CROSSING.x,.008,p.y))
	s.generate_normals()
	var mesh:=MeshInstance3D.new()
	mesh.name="EastMarinaCrossing"
	mesh.mesh=s.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
