extends RefCounted
## One 192 m two-metre grid, fading to its flat perimeter before four horizon quads.
## Keep the CPU sampler in lockstep with the four modes in coastline_realism.gdshader.
const HALF:=96.0
const STEP:=2.0
const FAR:=4800.0
const K:=[Vector2(.29,.42),Vector2(-.69,.39),Vector2(.48,-.68),Vector2(-.24,-.31)]
const RATE:=[.78,1.17,1.36,.61]
const AMPLITUDE:=[.067,.036,.025,.030]
var active:=false
var center:=Vector2.ZERO
var clock:=0.0
var storm:=0.0
var sea:MeshInstance3D
var material:ShaderMaterial
var original:Mesh
var original_position:Vector3
var patch:ArrayMesh

func bind(view:MeshInstance3D,water:ShaderMaterial)->void:
	sea=view
	material=water
	original=view.mesh
	original_position=view.position

func configure(on:bool)->void:
	if active==on:return
	active=on
	if active:
		if patch==null:patch=_grid()
		sea.mesh=patch
	else:
		sea.mesh=original
		sea.position=original_position
	material.set_shader_parameter("wave_preview",active)
	if not active:
		material.set_shader_parameter("wake_boat",Vector4.ZERO)
		material.set_shader_parameter("wake_ferry",Vector4.ZERO)

func step(focus:Vector3,dt:float,boat:Node3D,ferry:Node3D)->void:
	if not active:return
	clock=fposmod(clock+dt,86400.0)
	center=Vector2(snappedf(focus.x,STEP),snappedf(focus.z,STEP))
	sea.position=Vector3(center.x,original_position.y,center.y)
	storm=float(material.get_shader_parameter("storminess"))
	material.set_shader_parameter("wave_clock",clock)
	material.set_shader_parameter("wave_center",center)
	var short:=Vector4.ZERO
	var wide:=Vector4.ZERO
	if is_instance_valid(boat) and boat.marine_ready and absf(boat.boat_speed)>1.7:
		var direction:Vector3=boat.boat.global_basis.z*signf(boat.boat_speed)
		var stern:Vector3=boat.boat.global_position-direction*boat.hull_half_length
		short=Vector4(stern.x,stern.z,direction.x,direction.z)*Vector4(1,1,clampf(absf(boat.boat_speed)/8.0,.2,1),clampf(absf(boat.boat_speed)/8.0,.2,1))
	if is_instance_valid(ferry) and ferry.ready_to_sail and ferry.phase=="sailing":
		var direction:Vector3=ferry.ship.global_basis.z if ferry.destination==1 else -ferry.ship.global_basis.z
		var stern:Vector3=ferry.ship.global_position-direction*35.0
		wide=Vector4(stern.x,stern.z,direction.x,direction.z)
	material.set_shader_parameter("wake_boat",short)
	material.set_shader_parameter("wake_ferry",wide)

func sample(world:Vector3)->float:
	if not active:return 0.0
	var p:=Vector2(world.x,world.z)
	var blend:=1.0-smoothstep(42.0,86.0,p.distance_to(center))
	if blend<=0:return 0.0
	var y:=0.0
	for i in K.size():y+=sin(p.dot(K[i])-clock*RATE[i])*AMPLITUDE[i]
	return y*lerpf(.64,1.25,storm)*blend

func _grid()->ArrayMesh:
	var verts:=PackedVector3Array()
	var normal:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var side:=int(2.0*HALF/STEP)+1
	for z in side:
		for x in side:
			verts.append(Vector3(-HALF+x*STEP,0,-HALF+z*STEP))
			normal.append(Vector3.UP)
	for z in side-1:
		for x in side-1:
			var a:=z*side+x
			indices.append_array(PackedInt32Array([a,a+1,a+side,a+1,a+side+1,a+side]))
	for rect:Vector4 in [Vector4(-FAR,-FAR,FAR,-HALF),Vector4(-FAR,HALF,FAR,FAR),Vector4(-FAR,-HALF,-HALF,HALF),Vector4(HALF,-HALF,FAR,HALF)]:
		var a:=verts.size()
		verts.append_array(PackedVector3Array([Vector3(rect.x,0,rect.y),Vector3(rect.z,0,rect.y),Vector3(rect.x,0,rect.w),Vector3(rect.z,0,rect.w)]))
		for i in 4:normal.append(Vector3.UP)
		indices.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normal
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb=AABB(Vector3(-FAR,-.25,-FAR),Vector3(2.0*FAR,.5,2.0*FAR))
	return mesh
