extends Node3D
## Keep ordinary traffic and skeletal walkers intact. Far views use only their
## existing real schedules/paths, capped and detached when one gains a near rig.
const MAX_TOTAL:=32
const PER_MODEL:=14
const NEAR:=40.0
const FAR:=105.0
const ROSTER:=["casual-walker","hiker","dog-walker","road-worker"]
var loaded:Dictionary={}
var shaders:Dictionary={}
var people:Node3D
var visible_walkers:Dictionary={}
var targets:Array=[]
var enabled:=false
var refresh_left:=0.0
var clock:=0.0
var position_elapsed:=0.0

func bind(host:Node3D)->void:
	people=host

func configure(on:bool)->void:
	if enabled==on:return
	enabled=on
	if not enabled:
		for row:MultiMeshInstance3D in loaded.values():row.hide()
		targets.clear()
		visible_walkers.clear()
		return
	for family:String in ROSTER:
		if not loaded.has(family):build(family)
	# Remain hidden until the first grounded update.
	for row:MultiMeshInstance3D in loaded.values():row.hide()

func build(family:String)->void:
	var data:=load("res://assets/graphics-crowd/"+family+"-vat.res") as Resource
	if not data:return
	var mesh:ArrayMesh=data.get_meta("mesh")
	var source:=mesh.surface_get_material(0) as StandardMaterial3D
	if not source or not source.albedo_texture:return
	var material:=ShaderMaterial.new()
	material.shader=preload("res://graphics_crowd.gdshader")
	material.set_shader_parameter("outfit",source.albedo_texture)
	material.set_shader_parameter("base_tint",source.albedo_color)
	material.set_shader_parameter("poses",data.get_meta("poses"))
	material.set_shader_parameter("pose_rows",data.get_meta("rows"))
	material.set_shader_parameter("duration",data.get_meta("duration"))
	material.set_shader_parameter("floor_offset",data.get_meta("floor"))
	var pivot:=MultiMeshInstance3D.new()
	pivot.name="FarCrowd_"+family
	pivot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	pivot.material_override=material
	var set:=MultiMesh.new()
	set.transform_format=MultiMesh.TRANSFORM_3D
	set.use_custom_data=true
	set.mesh=mesh
	set.instance_count=PER_MODEL
	set.visible_instance_count=0
	pivot.multimesh=set
	pivot.hide()
	add_child(pivot)
	loaded[family]=pivot
	shaders[family]=material

func choose(focus:Vector2)->void:
	targets.clear()
	var candidates:Array=[]
	for p in people.walkers:
		if p.view!=null or not people.scheduled(p) or p.asset.get_file().get_basename() not in loaded:continue
		var d:float=p.current.distance_squared_to(focus)
		if d<NEAR*NEAR or d>FAR*FAR:continue
		if not is_finite(people.dry_height(p.current)):continue
		candidates.append([d,p])
	candidates.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
	for row:Array in candidates:
		targets.append(row[1])
		if targets.size()>=MAX_TOTAL:break

func step(dt:float,focus:Vector3,blocker:Node3D,traffic:Node3D,signal_clock:float)->void:
	if not enabled:return
	clock=fposmod(clock+dt,1200.0)
	for material:ShaderMaterial in shaders.values():material.set_shader_parameter("animate_clock",clock)
	refresh_left-=dt
	position_elapsed+=dt
	var flat:=Vector2(focus.x,focus.z)
	if refresh_left<=0.0:
		refresh_left=.35
		choose(flat)
	var near_handoff:=false
	for p in people.active:
		if visible_walkers.has(p.id):
			near_handoff=true
			break
	if position_elapsed<.079 and not near_handoff:return
	var elapsed:=minf(.14,position_elapsed)
	position_elapsed=0.0
	visible_walkers.clear()
	var counts:Dictionary={}
	for p in targets:
		# No duplicate model during the frame a near skeleton is assigned.
		if p.view!=null or not people.scheduled(p):continue
		var d:float=p.current.distance_squared_to(flat)
		if d<NEAR*NEAR or d>FAR*FAR:continue
		var key:String=p.asset.get_file().get_basename()
		var index:int=counts.get(key,0)
		if index>=PER_MODEL:continue
		var before:Vector2=p.current
		people.walk(p,elapsed,blocker,traffic,signal_clock)
		var height:float=people.dry_height(p.current)
		if not is_finite(height):continue
		var layout:MultiMesh=loaded[key].multimesh
		var stood:=Transform3D(Basis(Vector3.UP,p.facing),Vector3(p.current.x,height+.008,p.current.y))
		layout.set_instance_transform(index,stood)
		var moved:bool=before.distance_squared_to(p.current)>.00004
		layout.set_instance_custom_data(index,Color(float(posmod(hash(p.id),1021))/1021.0,p.speed/1.55,float(moved),0))
		counts[key]=index+1
		visible_walkers[p.id]=stood.origin
	for key:String in loaded:
		var node:MultiMeshInstance3D=loaded[key]
		var count:int=counts.get(key,0)
		node.multimesh.visible_instance_count=count
		node.visible=count>0
