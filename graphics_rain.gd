extends Node3D
## Optional local GPU rain candidate, built on demand only during rain.
## A snapped heightfield reduces roof/road update cost compared with moving it every frame.
var field:GPUParticlesCollisionHeightField3D
var drops:GPUParticles3D
var splashes:GPUParticles3D
var field_cell:=Vector2.INF
var target_amount:=800
var is_raining:=false

func quad(size_:Vector2,color:Color)->QuadMesh:
	var shape:=QuadMesh.new()
	shape.size=size_
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=color
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	shape.material=m
	return shape

func configure(profile:int)->void:
	target_amount=1800 if profile>=3 else (1250 if profile>=2 else 800)
	if drops:drops.amount=target_amount

func setup()->void:
	field=GPUParticlesCollisionHeightField3D.new()
	field.name="LocalRainCollision"
	field.size=Vector3(40,24,40)
	field.resolution=GPUParticlesCollisionHeightField3D.RESOLUTION_256
	field.follow_camera_enabled=false
	field.update_mode=GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(field)
	splashes=GPUParticles3D.new()
	splashes.name="GroundRainSplashes"
	splashes.amount=320
	splashes.lifetime=.23
	splashes.local_coords=false
	splashes.emitting=false
	splashes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splashes.visibility_aabb=AABB(Vector3(-23,-23,-23),Vector3(46,46,46))
	var atom:=ParticleProcessMaterial.new()
	atom.direction=Vector3.UP
	atom.spread=72.0
	atom.initial_velocity_min=.45
	atom.initial_velocity_max=1.15
	atom.gravity=Vector3(0,-12.0,0)
	atom.scale_min=.65
	atom.scale_max=1.15
	splashes.process_material=atom
	splashes.draw_pass_1=quad(Vector2(.035,.065),Color(.78,.87,.95,.43))
	add_child(splashes)
	drops=GPUParticles3D.new()
	drops.name="CameraRain"
	drops.amount=target_amount
	drops.lifetime=.68
	drops.local_coords=false
	drops.emitting=false
	drops.fixed_fps=30
	drops.visibility_aabb=AABB(Vector3(-23,-24,-23),Vector3(46,42,46))
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var streak:=ParticleProcessMaterial.new()
	streak.direction=Vector3(.14,-1.0,.08)
	streak.spread=4.0
	streak.gravity=Vector3(.2,-14.0,0)
	streak.initial_velocity_min=14.0
	streak.initial_velocity_max=21.0
	streak.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	streak.emission_box_extents=Vector3(12.0,1.0,12.0)
	streak.collision_mode=ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	streak.sub_emitter_mode=ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	streak.sub_emitter_amount_at_collision=2
	streak.sub_emitter_keep_velocity=false
	drops.process_material=streak
	drops.draw_pass_1=quad(Vector2(.011,.31),Color(.68,.80,.95,.38))
	add_child(drops)
	drops.sub_emitter=drops.get_path_to(splashes)

func update_rain(focus:Vector3,enabled:bool)->void:
	if not enabled:
		if is_raining:
			drops.emitting=false
			field.hide()
		is_raining=false
		return
	if drops==null:setup()
	if not is_raining:
		is_raining=true
		field.show()
		drops.emitting=true
	drops.global_position=focus+Vector3.UP*10.5
	splashes.global_position=focus
	var cell:=Vector2(roundf(focus.x/8.0),roundf(focus.z/8.0))
	if cell!=field_cell or absf(field.global_position.y-focus.y)>5.0:
		field_cell=cell
		field.global_position=Vector3(cell.x*8.0,focus.y+3.0,cell.y*8.0)
