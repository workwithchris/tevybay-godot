extends Node3D
## Paint only: seven animated gulls in a single raster batch; no actors, audio or collisions.
const SITES:=[Vector3(82,16,73),Vector3(-405,12,217)]
const SHADER:=preload("res://graphics_harbour_birds.gdshader")
var flock:MultiMeshInstance3D
var finish:ShaderMaterial
var enabled:=false
var clock:=0.0

func configure(on:bool)->void:
	enabled=on
	if on and flock==null:_build()
	if flock and not on:flock.hide()

func update(focus:Vector3,wet:float,night:float,dt:float)->void:
	if not enabled or not flock:return
	var chosen:Vector3=SITES[0]
	for site:Vector3 in SITES:
		if site.distance_squared_to(focus)<chosen.distance_squared_to(focus):chosen=site
	flock.visible=wet<.54 and night<.78 and focus.distance_squared_to(chosen)<136.0*136.0
	if not flock.visible:return
	flock.position=chosen
	clock+=dt
	finish.set_shader_parameter("flight_clock",clock)
	finish.set_shader_parameter("wind",wet)

func _build()->void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side:float in [-1.0,1.0]:
		var shoulder:=Vector3(side*.065,.013,.08)
		var elbow:=Vector3(side*.28,.024,.076)
		var tip:=Vector3(side*.53,.03,-.09)
		var rear:=Vector3(side*.22,0,-.132)
		var hip:=Vector3(side*.065,-.005,-.16)
		for v:Vector3 in [shoulder,elbow,rear,elbow,tip,rear,shoulder,rear,hip]:surface.add_vertex(v)
	for v:Vector3 in [Vector3(0,.027,.22),Vector3(-.075,.032,-.06),Vector3(.075,.032,-.06),Vector3(-.075,.032,-.06),Vector3(0,.004,-.29),Vector3(.075,.032,-.06)]:surface.add_vertex(v)
	surface.generate_normals()
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.use_custom_data=true
	instances.mesh=surface.commit()
	instances.instance_count=7
	for i in instances.instance_count:
		var size:=.74+.05*float(i)
		instances.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),Vector3.ZERO))
		instances.set_instance_custom_data(i,Color(float(i)*.137,fposmod(float(i)*.43,.93),0.0,1.0))
	finish=ShaderMaterial.new()
	finish.shader=SHADER
	flock=MultiMeshInstance3D.new()
	flock.name="HarbourGulls"
	flock.multimesh=instances
	flock.material_override=finish
	flock.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flock.custom_aabb=AABB(Vector3(-24,-7,-20),Vector3(48,23,40))
	flock.hide()
	add_child(flock)
