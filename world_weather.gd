extends Node3D

const STATES:=["Clear","Rain","Fog","Snow"]
var index:=0
var night:=false
var cycle:RefCounted
var cycle_paused:=false
var sun:DirectionalLight3D
var env:Environment
var sky:ProceduralSkyMaterial
var rain:CPUParticles3D
var snow:CPUParticles3D
var headlamps:Array[SpotLight3D]=[]
var harbour_lights:Array[OmniLight3D]=[]
var audio:AudioStreamPlayer
var visual_quality:=-1
var depth_haze:=not "--visual-pilot-original" in OS.get_cmdline_user_args()
var wet:=0.0
var pooled_wet:=0.0
var ripple_wet:=0.0
var cold:=0.0
## 0 = full day, 1 = full night. Gameplay still reads the `night` flag; visuals follow this blend.
var night_blend:=0.0
## Lightning brightness pushed to the sky, ambient light and fog.
var flash:=0.0
var day_rotation:=Vector3.INF
const MOON_ROTATION:=Vector3(-52.0,-146.0,0.0)
const BLEND_RATE:=.45
var bolt_timer:=9.0
var pulses:Array[float]=[]
var thunder:AudioStreamPlayer
var thunder_out:AudioStreamGeneratorPlayback
var rumble_delay:=-1.0
var rumble:=0.0
var rumble_lp:=0.0
var rumble_lp2:=0.0
var sky_cache:Array=[]
var ambient_base:=-1.0
var light_base:=-1.0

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
	if DisplayServer.get_name()!="headless":
		thunder=AudioStreamPlayer.new()
		var gen:=AudioStreamGenerator.new()
		gen.mix_rate=22050
		gen.buffer_length=.4
		thunder.stream=gen
		thunder.volume_db=-6
		add_child(thunder)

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

func configure_cycle(on:bool)->void:
	if on and cycle==null:cycle=preload("res://graphics_day_cycle.gd").new()
	if cycle==null or cycle.active==on:return
	cycle.active=on
	cycle_paused=false
	sky_cache.clear()
	if on:cycle.set_hour(23.0 if night else 12.0)
	elif env.sky.sky_material is ShaderMaterial:
		env.sky.sky_material.set_shader_parameter("cloud_travel",Vector2.ZERO)
		env.sky.sky_material.set_shader_parameter("cloud_layers",false)

func timed()->bool:return cycle!=null and cycle.active

func set_clock_hour(at:float)->void:
	if not timed():return
	cycle.set_hour(at)
	_update_nightswitch(cycle.darkness()>.67)

func next_lighting_phase()->void:
	if not timed():
		toggle_night()
		return
	cycle.next_phase()
	set_clock_hour(cycle.hour)

func _update_nightswitch(value:bool)->void:
	if night==value:return
	night=value
	for lamp in headlamps:lamp.visible=night

func toggle_night()->void:
	if timed():set_clock_hour(12.0 if night else 23.0)
	else:_update_nightswitch(not night)

func nameplate()->String:
	return STATES[index]+"   /   "+cycle.label() if timed() else STATES[index]+("   /   NIGHT" if night else "   /   DAY")

func update(dt:float,focus:Vector3)->void:
	if timed():
		cycle.advance(0.0 if cycle_paused else dt,wet)
		_update_nightswitch(cycle.darkness()>(.58 if night else .67))
	global_position=focus+Vector3.UP*11.2
	for lamp in harbour_lights:lamp.visible=night and lamp.global_position.distance_squared_to(focus)<60.0*60.0
	wet=move_toward(wet,float(index==1),dt*.44)
	pooled_wet=move_toward(pooled_wet,float(index==1),dt/(20.0 if index==1 else 60.0))
	ripple_wet=move_toward(ripple_wet,float(index==1),dt*.7)
	cold=move_toward(cold,float(index==3),dt*.34)
	night_blend=move_toward(night_blend,float(cycle.darkness()) if timed() else float(night),dt*BLEND_RATE)
	storm(dt)
	var nb:=smoothstep(0.0,1.0,night_blend)
	var foggy:=1.0 if index==2 else (wet*.36+cold*.55)
	var f:=minf(1,dt*2.4)
	var dusk:=1.0-absf(nb*2.0-1.0)
	var day_horizon:=Color("#c9dae5").lerp(Color("#99a9b8"),foggy*.79)
	var horizon:=day_horizon.lerp(Color("#242f51"),nb)
	if env.sky.sky_material==sky:
		sky.sky_horizon_color=sky.sky_horizon_color.lerp(horizon,f)
		sky.ground_horizon_color=sky.ground_horizon_color.lerp(horizon,f)
		sky.sky_top_color=sky.sky_top_color.lerp(Color("#345e8b").lerp(Color("#7a8793"),foggy*.70).lerp(Color("#121f3d"),nb),f)
	var coastal:bool=env.sky.sky_material is ShaderMaterial
	if coastal:
		horizon=Color("#a2bfcb").lerp(Color("#6d8796"),foggy).lerp(Color("#17253f"),nb)
		# Warm haze while the sun is low.
		horizon=horizon.lerp(Color("#c98a6a").lerp(Color("#6d6f80"),foggy),dusk*.55)
	env.fog_light_color=env.fog_light_color.lerp(horizon,f).lerp(Color("#c8d2f0"),flash*.6)
	var density:float=(.00065+foggy*.011) if coastal else (.0023+foggy*.027)
	if visual_quality>=0:density=(.00034+foggy*.008)
	if coastal and visual_quality>=0 and depth_haze:
		if env.fog_mode!=Environment.FOG_MODE_DEPTH:
			env.fog_mode=Environment.FOG_MODE_DEPTH
			env.fog_density=.22
			env.fog_depth_begin=52.0
			env.fog_depth_end=435.0
			env.fog_depth_curve=1.35
		env.fog_density=lerpf(env.fog_density,lerpf(.22+.04*nb,.84,foggy),f)
		env.fog_depth_begin=lerpf(env.fog_depth_begin,lerpf(52.0,8.0,foggy),f)
		env.fog_depth_end=lerpf(env.fog_depth_end,lerpf(435.0,142.0,foggy),f)
		env.fog_depth_curve=lerpf(1.35,.91,foggy)
		env.fog_sky_affect=lerpf(.10,.27,foggy)
	elif env.fog_mode!=Environment.FOG_MODE_EXPONENTIAL:
		env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
		env.fog_density=density
	else:
		env.fog_density=lerpf(env.fog_density,density,f)
	env.fog_sun_scatter=lerpf(.16,.04,nb)*(1.0-foggy*.5)+dusk*.22
	var day_ambient:float=(.54 if coastal else .72)-foggy*(.14 if coastal else .16)
	var night_ambient:=.30 if coastal else .32
	if visual_quality>=0:
		day_ambient=.57-foggy*.12
		night_ambient=.43
	var ambient:=lerpf(day_ambient,night_ambient,nb)-dusk*.06
	if ambient_base<0:ambient_base=env.ambient_light_energy
	ambient_base=lerpf(ambient_base,ambient,f)
	env.ambient_light_energy=ambient_base+flash*1.4
	if visual_quality>=1:
		env.glow_intensity=lerpf(.24,.62,nb)
		env.glow_hdr_threshold=lerpf(1.45,.95,nb)
	if timed():celestial_cycle(nb,foggy,coastal,f)
	else:celestial(nb,foggy,coastal,f)

## Sun sets along its own azimuth, then the moon rises and takes over the shadows.
func celestial(nb:float,foggy:float,coastal:bool,f:float)->void:
	if day_rotation==Vector3.INF:day_rotation=sun.rotation_degrees
	var day_pitch:=day_rotation.x
	var sun_pitch:=lerpf(day_pitch,12.0,clampf(nb/.55,0,1))
	var moon_pitch:=lerpf(14.0,MOON_ROTATION.x,clampf((nb-.45)/.55,0,1))
	var sun_dir:=Basis.from_euler(Vector3(deg_to_rad(sun_pitch),deg_to_rad(day_rotation.y),0)).z
	var moon_dir:=Basis.from_euler(Vector3(deg_to_rad(moon_pitch),deg_to_rad(MOON_ROTATION.y),0)).z
	var day_level:float=(1.42 if coastal else 1.12)-foggy*(.83 if coastal else .76)
	var moon_level:=(.21 if coastal else .24)+.07*(1.0-foggy)
	var sun_share:=1.0-smoothstep(.0,.5,nb)
	var moon_share:=smoothstep(.5,1.0,nb)
	# Keep the light above the horizon so shadows never stretch to infinity.
	if nb<.5:sun.rotation_degrees=Vector3(minf(sun_pitch,-6.0),day_rotation.y,0)
	else:sun.rotation_degrees=Vector3(minf(moon_pitch,-6.0),MOON_ROTATION.y,0)
	var level:=day_level*sun_share+moon_level*moon_share
	if light_base<0:light_base=sun.light_energy
	light_base=lerpf(light_base,level,f)
	sun.light_energy=light_base+flash*.9
	var low_sun:=1.0-clampf((-sun_pitch-6.0)/(-day_pitch-6.0),0,1)
	var day_color:=Color("#fff0d9").lerp(Color("#ff9a5a"),low_sun*.85)
	sun.light_color=(day_color if nb<.5 else Color("#9db9f5")).lerp(Color("#dfe6ff"),flash)
	sun.shadow_opacity=lerpf(1.0,.78,moon_share)*(1.0-foggy*.25)
	if coastal:
		var material:ShaderMaterial=env.sky.sky_material
		var values:=[sun_dir,moon_dir,nb,snappedf(flash,.02)]
		if values!=sky_cache:
			sky_cache=values
			material.set_shader_parameter("sun_vector",sun_dir)
			material.set_shader_parameter("moon_vector",moon_dir)
			material.set_shader_parameter("night",nb)
			material.set_shader_parameter("flash",values[3])

func celestial_cycle(nb:float,foggy:float,coastal:bool,f:float)->void:
	if day_rotation==Vector3.INF:day_rotation=sun.rotation_degrees
	var day_dir:Vector3=cycle.day_heading()
	var moon_dir:Vector3=cycle.moon_heading()
	var day_energy:float=(1.42-foggy*.83)*smoothstep(-.07,.63,day_dir.y)
	var moon_energy:float=(.24-foggy*.07)*smoothstep(-.09,.56,moon_dir.y)
	var use_moon:=nb>.61
	var light_dir:=moon_dir if use_moon else day_dir
	light_dir.y=maxf(.1045,light_dir.y)
	var target:=Basis.looking_at(-light_dir.normalized())
	sun.basis=sun.basis.orthonormalized().slerp(target,minf(1.0,f*1.5))
	var energy:=lerpf(day_energy,moon_energy,smoothstep(.29,.89,nb))
	if light_base<0.0:light_base=sun.light_energy
	light_base=lerpf(light_base,energy,f)
	sun.light_energy=light_base+flash*.9
	var warm:=1.0-smoothstep(.05,.55,day_dir.y)
	var heat:=Color("#fff0d9").lerp(Color("#ff9a5a"),warm*.83)
	sun.light_color=heat.lerp(Color("#9db9f5"),smoothstep(.50,.90,nb)).lerp(Color("#dfe6ff"),flash)
	sun.shadow_opacity=(1.0-foggy*.25)*lerpf(1.0,.76,nb)
	if coastal:
		var material:ShaderMaterial=env.sky.sky_material
		var step:=Vector3.ONE*.012
		var values:=[day_dir.snapped(step),moon_dir.snapped(step),snappedf(nb,.015),snappedf(flash,.02),cycle.cloud_travel]
		if values!=sky_cache:
			sky_cache=values
			if material.get_shader_parameter("cloud_layers")!=true:material.set_shader_parameter("cloud_layers",true)
			material.set_shader_parameter("sun_vector",values[0])
			material.set_shader_parameter("moon_vector",values[1])
			material.set_shader_parameter("night",values[2])
			material.set_shader_parameter("flash",values[3])
			material.set_shader_parameter("cloud_travel",values[4])

## Lightning during rain: a lead strike with one or two return strokes, thunder after.
func storm(dt:float)->void:
	if index==1 and wet>.6:
		bolt_timer-=dt
		if bolt_timer<=0:
			bolt_timer=randf_range(7.0,19.0)
			var t:=0.0
			pulses.clear()
			for k in randi_range(2,3):
				pulses.append(t)
				t+=randf_range(.07,.22)
			rumble_delay=randf_range(.6,2.8)
	var target:=0.0
	for k in pulses.size():
		pulses[k]-=dt
		if pulses[k]<=0.0 and pulses[k]>-.09:target=maxf(target,(1.0 if k==0 else .65)*(1.0+pulses[k]/.09))
	if pulses.size()>0 and pulses[-1]<-.09:pulses.clear()
	flash=maxf(target,move_toward(flash,0.0,dt*6.0))
	if rumble_delay>0:
		rumble_delay-=dt
		if rumble_delay<=0:rumble=1.0
	if thunder:
		if rumble>0.0 and not thunder.playing:
			thunder.play()
			thunder_out=thunder.get_stream_playback()
		if thunder.playing and thunder_out:
			var frames:=thunder_out.get_frames_available()
			for n in frames:
				rumble=maxf(0.0,rumble-1.0/(22050.0*3.4))
				# Two-pole low-passed noise gives a deep, rolling rumble.
				rumble_lp=lerpf(rumble_lp,randf_range(-1,1),.035)
				rumble_lp2=lerpf(rumble_lp2,rumble_lp,.06)
				var crack:=randf_range(-1,1)*maxf(0.0,rumble-.9)*2.5
				var v:=(rumble_lp2*9.0+crack)*rumble*rumble
				thunder_out.push_frame(Vector2(v,v))
			if rumble<=0.0:thunder.stop()
