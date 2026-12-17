extends RefCounted
## Near-camera lit haze is separate from the existing long-distance fog.
const PATCHES:=[
	[Vector2(46.0,25.9),Vector3(37,3.0,23),.075,Color("#c3d3df"),true],
	[Vector2(-21.0,-12.2),Vector3(11,5.0,8),.040,Color("#d2d5d3"),false],
	[Vector2(229.0,428.0),Vector3(26,5.2,18),.046,Color("#c4b5a6"),false],
]
var game:Node3D
var env:Environment
var active:=false
var profile:=1
var economy:=false
var nearby:Array[FogVolume]=[]
var age:=0.0
var plume_texture:NoiseTexture3D
var standard_size:=64
var standard_depth:=64

func bind(host:Node3D)->void:
	game=host
	env=host.world_env
	standard_size=int(ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_size",64))
	standard_depth=int(ProjectSettings.get_setting("rendering/environment/volumetric_fog/volume_depth",64))

func configure(enabled:bool,preset:int,budget:bool=false)->void:
	active=enabled
	economy=budget
	profile=preset
	var grid_w:int=[64,64,72,88][clampi(preset,0,3)]
	var grid_z:int=[48,48,52,64][clampi(preset,0,3)]
	if economy:
		grid_w=56
		grid_z=44
	RenderingServer.environment_set_volumetric_fog_volume_size(grid_w if enabled else standard_size,grid_z if enabled else standard_depth)
	env.volumetric_fog_enabled=false
	if enabled:
		env.volumetric_fog_length=96.0 if preset>=2 else 64.0
		env.volumetric_fog_albedo=Color("#dce6ed")
		env.volumetric_fog_anisotropy=.55
		env.volumetric_fog_detail_spread=2.0
		env.volumetric_fog_ambient_inject=.16
		env.volumetric_fog_sky_affect=0.0
		env.volumetric_fog_temporal_reprojection_enabled=true
	if not enabled:
		for patch:FogVolume in nearby:
			if is_instance_valid(patch):patch.hide()
	age=.3

func stock_texture()->NoiseTexture3D:
	if plume_texture==null:
		var noise:=FastNoiseLite.new()
		noise.seed=2917
		noise.frequency=.10
		noise.fractal_octaves=2
		plume_texture=NoiseTexture3D.new()
		plume_texture.width=32
		plume_texture.height=16
		plume_texture.depth=32
		plume_texture.seamless=true
		plume_texture.noise=noise
	return plume_texture

func update(focus:Vector3)->void:
	if not active:return
	var weather:Node3D=game.weather
	var fog:float=1.0 if weather.index==2 else minf(.9,float(weather.wet)*.52+float(weather.cold)*.4)
	var dusk:float=1.0-absf(2.0*float(weather.night_blend)-1.0)
	var visible:=fog>.12 or dusk>.18
	if visible and economy and weather.index in [1,3] and dusk<.18:
		# Keep camera-depth fog globally. Light-scattering froxels stay where the world has a real visible volume.
		var at:=Vector2(focus.x,focus.z)
		var local:=false
		for spec:Array in PATCHES:
			if at.distance_squared_to(spec[0])<85.0*85.0:
				local=true
				break
		visible=local
	env.volumetric_fog_enabled=visible
	if visible:
		var coast:float=game.art.island_haze if game.art else 0.0
		env.volumetric_fog_density=snappedf(clampf(.004+fog*.023+dusk*.006+coast*.008,0.0,.035),.001)
		for lamp:SpotLight3D in weather.headlamps:lamp.light_volumetric_fog_energy=1.65
		for lamp:OmniLight3D in weather.harbour_lights:lamp.light_volumetric_fog_energy=.35
	else:
		for patch:FogVolume in nearby:
			if is_instance_valid(patch):patch.hide()
		return
	age+=1.0/60.0
	if age<.28:return
	age=0.0
	if nearby.is_empty():nearby.resize(PATCHES.size())
	for i in PATCHES.size():
		var spec:Array=PATCHES[i]
		var at:Vector2=spec[0]
		var distance:=Vector2(focus.x,focus.z).distance_to(at)
		var patch:FogVolume=nearby[i]
		var in_view:=distance<94.0
		if not in_view:
			if patch:patch.hide()
			continue
		var y:float=float(game.map.sea)+1.08 if spec[4] else game.floor_ray(at)+1.3
		if not is_finite(y):continue
		if patch==null:
			patch=FogVolume.new()
			patch.name="AtmosphereVolume_%d" % i
			patch.size=spec[1]
			patch.shape=RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			var material:=FogMaterial.new()
			material.albedo=spec[3]
			material.density_texture=stock_texture()
			material.edge_fade=.23
			patch.material=material
			game.add_child(patch)
			patch.global_position=Vector3(at.x,y,at.y)
			nearby[i]=patch
		patch.material.density=float(spec[2])*maxf(fog,.29*dusk)
		patch.show()
