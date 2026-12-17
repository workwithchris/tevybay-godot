extends Node3D
## Native curb pilot for the surveyed straight corridor. Crossings and driveway
## throats retain their authored level; road and foot traffic geometry stay put.
const RUNS:=[Vector2(-88.0,-25.0),Vector2(-187.0,-112.0),Vector2(-228.0,-213.0)]
const EDGES:=[Vector2(52.02,-1.0),Vector2(67.98,1.0)]
const WIDTH:=2.62
const LIP:=.105
const TAPER:=2.0
const SECTIONS:=[0.0,.15,.21,WIDTH]
const HEIGHTS:=[.002,LIP,LIP,.002]

func setup()->void:
	var curb:=SurfaceTool.new()
	var pavement:=SurfaceTool.new()
	for builder in [curb,pavement]:builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_finish:=StandardMaterial3D.new()
	curb_finish.albedo_color=Color("#a49f91")
	curb_finish.roughness=.9
	curb.set_material(curb_finish)
	pavement.set_material(load("res://world/sidewalk.tres"))
	for edge:Vector2 in EDGES:
		for run:Vector2 in RUNS:
			var sections:=PackedFloat32Array([run.x,run.x+TAPER,run.y-TAPER,run.y])
			for z in range(sections.size()-1):
				for x in range(SECTIONS.size()-1):
					var a:=at(edge,x,sections[z],run)
					var b:=at(edge,x+1,sections[z],run)
					var c:=at(edge,x,sections[z+1],run)
					var d:=at(edge,x+1,sections[z+1],run)
					var builder:=curb if x<2 else pavement
					if edge.y>0:
						triangle(builder,a,b,c)
						triangle(builder,b,d,c)
					else:
						triangle(builder,a,c,b)
						triangle(builder,b,c,d)
	var mesh:=ArrayMesh.new()
	for builder in [curb,pavement]:
		builder.generate_normals()
		builder.generate_tangents()
		builder.commit(mesh)
	var rendered:=MeshInstance3D.new()
	rendered.name="SurveyedCurbSurface"
	rendered.mesh=mesh
	rendered.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rendered)
	var body:=StaticBody3D.new()
	body.name="SurveyedCurbCollision"
	body.collision_layer=3
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)

func at(edge:Vector2,index:int,z:float,run:Vector2)->Vector3:
	var ease:=clampf(minf(z-run.x,run.y-z)/TAPER,0.0,1.0)
	return Vector3(edge.x+edge.y*SECTIONS[index],lerpf(.002,HEIGHTS[index],ease),z)

func triangle(builder:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	for p in [a,b,c]:
		builder.set_uv(Vector2(p.x,p.z))
		builder.add_vertex(p)
