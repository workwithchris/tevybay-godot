extends RefCounted
## Small masonry and steel trims around the existing west-facing Civic shop.
## Shared source dimensions match civic_frontage_pilot.gd's measured variant.
const SHELTER:=Vector4(75.95,-138.75,77.48,-131.82)

static func add_to(sector:Node3D)->void:
	var frame:=MeshInstance3D.new()
	frame.name="CivicShopAwningAndReveals"
	var shared:=ArrayMesh.new()
	var local:=sector.transform.affine_inverse()
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("#353e40")
	metal.roughness=.68
	metal.metallic=.33
	var masonry:=StandardMaterial3D.new()
	masonry.albedo_color=Color("#777365")
	masonry.roughness=.93
	var paint:=SurfaceTool.new()
	var stone:=SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint.set_material(metal)
	stone.set_material(masonry)
	# Mesh rays put the brick face at X 77.704, plinth at X 77.743,
	# and the shop fascia at X 77.65. Follow those faces, then stop where
	# the corner turns diagonally at Z -132.5.
	box(paint,local,Vector3(76.87,2.085,-135.61),Vector3(1.65,.11,6.35))
	box(paint,local,Vector3(76.075,2.02,-135.61),Vector3(.09,.10,6.36))
	for z in [-138.55,-135.88,-132.72]:
		box(paint,local,Vector3(77.65,1.78,z),Vector3(.20,.50,.067))
		box(paint,local,Vector3(77.01,2.035,z),Vector3(1.46,.06,.08))
	box(stone,local,Vector3(77.72,.145,-135.97),Vector3(.14,.14,6.91))
	box(stone,local,Vector3(77.69,2.30,-135.97),Vector3(.17,.095,6.91))
	box(stone,local,Vector3(77.67,5.35,-135.97),Vector3(.22,.11,6.91))
	# Sills project slightly from the measured inset upper windows.
	for z in [-138.50,-137.00,-135.00,-133.00]:
		box(stone,local,Vector3(77.66,3.87,z),Vector3(.165,.095,.54))
	# Threshold follows the building's real 45° corner entrance.
	box(stone,local,Vector3(78.97,.028,-131.02),Vector3(.43,.056,1.19),PI*.25)
	paint.commit(shared)
	stone.commit(shared)
	frame.mesh=shared
	frame.visibility_range_end=92.0
	sector.add_child(frame)

static func box(builder:SurfaceTool,local:Transform3D,center:Vector3,size:Vector3,yaw:=0.0)->void:
	var piece:=BoxMesh.new()
	piece.size=size
	builder.append_from(piece,0,local*Transform3D(Basis(Vector3.UP,yaw),center))
