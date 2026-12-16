extends Node3D

const STATES:=["Clear","Rain","Fog","Snow"]
var index:=0
var night:=false
var sun:DirectionalLight3D
var env:Environment
var sky:ProceduralSkyMaterial
var rain:CPUParticles3D
var snow:CPUParticles3D
var headlamps:Array[SpotLight3D]=[]
var harbour_lights:Array[OmniLight3D]=[]
var audio:AudioStreamPlayer
var wet:=0.0
var cold:=0.0

func initialize(scene_env:Environment,daylight:DirectionalLight3D,sedan:Node3D)->void:
	env=scene_env
	sun=daylight
	sky=env.sky.sky_material
	rain=precipitation(false)
	snow=precipitation(true)
	for x in [-.67,.67]:
		var lamp:=SpotLight3D.new()
		lamp.position=Vector3(x,.63,2.21)
		lamp.rotation.y=PI
		lamp.rotation.x=-.075
		lamp.light_color=Color("#fff5df")
		lamp.light_energy=2.2
		lamp.spot_range=30
		lamp.spot_angle=30
		lamp.visible=false
		sedan.add_child(lamp)
		headlamps.append(lamp)
	for post in [
		[Vector3(-21,3.6,-13),Color("#ffbc6c"),12.0,1.75],
		[Vector3(-6,3.8,-14.5),Color("#ffd3a0"),13.0,1.95],
		[Vector3(.4,3.2,9.1),Color("#a6daff"),13.0,1.5],
		[Vector3(120,4.0,8.3),Color("#a8d8ff"),15.0,1.6],
	]:
		var lamp:=OmniLight3D.new()
		lamp.position=post[0]
		lamp.light_color=post[1]
		lamp.omni_range=post[2]
		lamp.light_energy=post[3]
		lamp.shadow_enabled=false
		lamp.visible=false
		# Lamps are stationary even though precipitation follows the camera.
		lamp.top_level=true
		add_child(lamp)
		harbour_lights.append(lamp)
	if ResourceLoader.exists("res://weather_assets/rain.mp3"):
		audio=AudioStreamPlayer.new()
		audio.stream=load("res://weather_assets/rain.mp3")
		audio.volume_db=-19
		add_child(audio)
		audio.finished.connect(func():if index==1:audio.play())

func precipitation(is_snow:bool)->CPUParticles3D:
	var p:=CPUParticles3D.new()
	p.amount=96 if is_snow else 144
	p.lifetime=2.5 if is_snow else .73
	p.visibility_aabb=AABB(Vector3(-16,-20,-16),Vector3(32,37,32))
	p.local_coords=false
	p.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents=Vector3(10,3,10)
	p.direction=Vector3(.20,-1,.07) if is_snow else Vector3(.18,-1,.05)
	p.gravity=Vector3(.2,-.6,0) if is_snow else Vector3(.9,-14,0)
	p.initial_velocity_min=1.9 if is_snow else 13.0
	p.initial_velocity_max=3.8 if is_snow else 19.4
	p.spread=9 if is_snow else 3
	var quad:=QuadMesh.new()
	quad.size=Vector2(.051,.059) if is_snow else Vector2(.020,.27)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(1.,1.,1.,.72) if is_snow else Color(.76,.87,1.,.36)
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	quad.material=mat
	p.mesh=quad
	p.emitting=false
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func next_weather()->void:
	index=(index+1)%STATES.size()
	rain.emitting=index==1
	snow.emitting=index==3
	if audio:
		if index==1:audio.play()
		else:audio.stop()

func toggle_night()->void:
	night=not night
	for lamp in headlamps:lamp.visible=night

func nameplate()->String:
	return STATES[index]+("   /   NIGHT" if night else "   /   DAY")

func update(dt:float,focus:Vector3)->void:
	global_position=focus+Vector3.UP*11.2
	for lamp in harbour_lights:lamp.visible=night and lamp.global_position.distance_squared_to(focus)<60.0*60.0
	wet=move_toward(wet,float(index==1),dt*.44)
	cold=move_toward(cold,float(index==3),dt*.34)
	var foggy:=1.0 if index==2 else (wet*.36+cold*.55)
	var f:=minf(1,dt*2.4)
	var horizon:=Color("#242f51") if night else Color("#c9dae5").lerp(Color("#99a9b8"),foggy*.79)
	if env.sky.sky_material==sky:
		sky.sky_horizon_color=sky.sky_horizon_color.lerp(horizon,f)
		sky.ground_horizon_color=sky.ground_horizon_color.lerp(horizon,f)
		sky.sky_top_color=sky.sky_top_color.lerp(Color("#121f3d") if night else Color("#345e8b").lerp(Color("#7a8793"),foggy*.70),f)
	var coastal:bool=env.sky.sky_material is ShaderMaterial
	if coastal:
		horizon=Color("#17253f") if night else Color("#a2bfcb").lerp(Color("#6d8796"),foggy)
	env.fog_light_color=env.fog_light_color.lerp(horizon,f)
	var density:float=(.00065+foggy*.011) if coastal else (.0023+foggy*.027)
	env.fog_density=lerpf(env.fog_density,density,f)
	var ambient:float=(.30 if night else .54-foggy*.14) if coastal else (.32 if night else .72-foggy*.16)
	env.ambient_light_energy=lerpf(env.ambient_light_energy,ambient,f)
	var light_level:float=(.21 if night else 1.42-foggy*.83) if coastal else (.24 if night else 1.12-foggy*.76)
	sun.light_energy=lerpf(sun.light_energy,light_level,f)
	sun.light_color=sun.light_color.lerp(Color("#96b9fd") if night else Color("#fff0d9"),f)
