extends Node3D
## Surveyed pilot-only gutter pools and one two-emitter tyre spray rig.
## The patches are visual: they leave collision, grip and the road mesh alone.
const POOLS:=[Vector4(66.78,-46.80,.92,4.6),Vector4(66.76,-61.0,.82,4.1),
	Vector4(53.23,-76.0,.99,5.1),Vector4(66.67,-128.3,.96,4.6),
	Vector4(66.65,-140.2,1.01,4.3),Vector4(53.29,-159.8,.95,5.4)]
const MIN_WET:=.32
var displayed_wet:=0.0
var surface:ShaderMaterial
var patch_view:MeshInstance3D
var spray:Array[CPUParticles3D]=[]
var baseline:=false

func setup()->void:
	surface=ShaderMaterial.new()
	surface.shader=preload("res://street_water.gdshader")
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(surface)
	var quad:=PlaneMesh.new()
	for p:Vector4 in POOLS:
		quad.size=Vector2(p.z*2.0,p.w*2.0)
		builder.append_from(quad,0,Transform3D(Basis.IDENTITY,Vector3(p.x,.014,p.y)))
	patch_view=MeshInstance3D.new()
	patch_view.name="CivicGutterPools"
	patch_view.mesh=builder.commit()
	patch_view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch_view.hide()
	add_child(patch_view)
	var drop:=QuadMesh.new()
	drop.size=Vector2(.031,.072)
	var tint:=StandardMaterial3D.new()
	tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color=Color(.77,.85,.91,.40)
	tint.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	drop.material=tint
	for i in 2:
		var jets:=CPUParticles3D.new()
		jets.mesh=drop
		jets.amount=12
		jets.lifetime=.34
		jets.explosiveness=.14
		jets.initial_velocity_min=1.4
		jets.initial_velocity_max=3.7
		jets.gravity=Vector3(0,-8.5,0)
		jets.spread=26.0
		jets.local_coords=false
		jets.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jets.emitting=false
		add_child(jets)
		spray.append(jets)

func update_rain(wet:float,quality:int,focus:Vector3)->void:
	var next_wet:=smoothstep(MIN_WET,.98,wet) if not baseline else 0.0
	if absf(displayed_wet-next_wet)>.005:
		displayed_wet=next_wet
		surface.set_shader_parameter("water_level",displayed_wet)
	patch_view.visible=displayed_wet>.025 and focus.x>16.0 and focus.x<105.0 and focus.z<3.0 and focus.z>-225.0
	if quality==0:
		for jet in spray:jet.emitting=false

func is_wet_tyre(tyre:Vector3)->bool:
	if displayed_wet<.32 or absf(tyre.y)>.43:return false
	for p:Vector4 in POOLS:
		var uv:=(Vector2(tyre.x,tyre.z)-Vector2(p.x,p.y))/Vector2(p.z,p.w)
		if uv.length_squared()<.68*.68:return true
	return false

func tick_spray(car:CharacterBody3D,active:bool,speed:float,quality:int)->void:
	var tyres:Variant=car.get_meta("visual_track",1.54)
	var half_track:=clampf(float(tyres)*.5,.55,1.22)
	var half_base:=clampf(float(car.get_meta("visual_wheelbase",2.7))*.5,.85,2.4)
	for i in spray.size():
		var sign_x:=-1.0 if i==0 else 1.0
		var jet:=spray[i]
		if not active or not patch_view.visible or quality==0 or absf(speed)<2.6 or not car.is_on_floor():
			jet.emitting=false
			continue
		var tyre:=car.to_global(Vector3(half_track*sign_x,.07,-half_base*signf(speed)))
		jet.emitting=is_wet_tyre(tyre)
		if jet.emitting:
			jet.global_position=tyre
			jet.direction=(Vector3.UP*.40+car.global_basis.x*sign_x*.44-car.global_basis.z*signf(speed)*.63).normalized()
