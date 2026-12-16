extends Node

var world:Node3D
var weather:Node3D
var surface:ShaderMaterial
var sky:ShaderMaterial
var environment:Environment
var sun:DirectionalLight3D
var mats:Array[StandardMaterial3D]=[]
var palettes:Array[Color]=[]
var baseline_rough:Array[float]=[]
var previous_state:=-1
var night:=-1.0
var clock:=0.0
var street_lights:Node3D
var lamp_material:StandardMaterial3D
var fixture_emission:Array[StandardMaterial3D]=[]
var fixture_basis:Array[float]=[]
var facade_count:=0
var island_haze:=0.0

# Retain original Tevy atlases and UVs. Tune only surveyed exterior assets.
const FACADES:=[
	["harbour-office",["clad_harbour-office","precast_harbour-office","door_harbour-office","band_harbour-office"],.71],
	["world/karaoke-building",["karaoke_far"],.65],
	["world/pencil-building",["pencil_far"],.71],
	["noodle-shop",["noodle_shop_far"],.67],
	["roadside-diner",["roadside-diner_2"],.61],
	["village-shop",["village-shop_1"],.69],
	["world/supermarket-shell",["store_2"],.61],
	["world/red-cottage",["red-cottage_2"],.78],
	["world/village-house",["village-house_2"],.75],
	["world/timber-frame-house",["daub_l2","dressed_l2","oak_l2","plank_l2","shingle_l2","stone_l2","thatch_l2","wood_l2"],.82],
]

func prepare_facades()->void:
	for entry in FACADES:
		var scene:PackedScene=load("res://assets/"+String(entry[0])+".glb")
		if not scene:continue
		var model:=scene.instantiate()
		var seen:Dictionary={}
		for element in model.find_children("*","MeshInstance3D",true,false):
			var mesh:=element as MeshInstance3D
			for i in mesh.mesh.get_surface_count():
				var material:=mesh.get_active_material(i) as StandardMaterial3D
				if not material or seen.has(material):continue
				seen[material]=true
				if String(material.resource_name) in entry[1]:
					facade_count+=1
					material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					material.roughness=entry[2]
					material.metallic=0.0
					if material.normal_enabled:material.normal_scale=maxf(material.normal_scale,.78)
				if material.emission_enabled:
					fixture_emission.append(material)
					fixture_basis.append(material.emission_energy_multiplier)
		model.free()
	var lamp_scene:PackedScene=load("res://assets/city-street-lamp.glb")
	var prop:=lamp_scene.instantiate()
	for element in prop.find_children("*","MeshInstance3D",true,false):
		var mesh:=element as MeshInstance3D
		if String(mesh.name)!="lamp_led":continue
		lamp_material=mesh.get_active_material(0) as StandardMaterial3D
		break
	prop.free()


func setup(context:Node3D, sea:MeshInstance3D)->void:
	world=context
	weather=world.weather
	environment=world.world_env
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		world.get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	sun=world.sunlight
	surface=ShaderMaterial.new()
	surface.shader=preload("res://coastline_realism.gdshader")
	sea.material_override=surface
	sky=ShaderMaterial.new()
	sky.shader=preload("res://tevy_coastal_sky.gdshader")
	environment.sky.sky_material=sky
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_64
	environment.sky.process_mode=Sky.PROCESS_MODE_QUALITY
	environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure=1.08
	environment.fog_sky_affect=.13
	environment.tonemap_white=4.0
	environment.ambient_light_energy=.58
	environment.ambient_light_color=Color("#b9cde7")
	sun.rotation_degrees=Vector3(-42,32,0)
	sun.light_color=Color("#fff0d7")
	sun.light_energy=1.32
	sun.directional_shadow_max_distance=85
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.38
	sun.shadow_normal_bias=.52
	sky.set_shader_parameter("sun_vector",sun.global_basis.z.normalized())
	for slug in ["asphalt","sidewalk","plaza"]:
		var material:StandardMaterial3D=load("res://world/"+slug+".tres")
		if not material:continue
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mats.append(material)
		palettes.append(material.albedo_color)
		baseline_rough.append(material.roughness)
	if not ("--classic-streets" in OS.get_cmdline_user_args()):
		prepare_facades()
		street_lights=preload("res://street_lighting.gd").new()
		world.add_child(street_lights)
		var lamps:Array=[]
		if world.sunport_tidewalk:
			for p:Vector2 in world.sunport_tidewalk.MARINA_LAMPS:
				lamps.append([p.x,world.sunport_tidewalk.DECK_Y,p.y,0.0,world.sunport_tidewalk.MARINA_LAMP_SCALE])
		street_lights.initialize(lamps)
		var rain_quad:QuadMesh=weather.rain.mesh
		rain_quad.size=Vector2(.011,.23)
		rain_quad.material.albedo_color=Color(.76,.87,1.,.28)
	step(1.0)

func step(dt:float)->void:
	if not surface or not weather:return
	var wet:float=weather.wet
	var haze:=float(weather.index==2)
	var cold:float=weather.cold
	var is_night:=float(weather.night)
	var focus:Node3D=world.current_focus()
	if street_lights and focus:
		street_lights.last_light_restored=world.last_light.stage>=3
		street_lights.step(dt,focus.global_position,weather.night)
	if focus and not "--city-original" in OS.get_cmdline_user_args():
		var p:=Vector2(focus.global_position.x,focus.global_position.z)
		var target:=clampf(1.0-p.distance_to(Vector2(-240,415))/153.0,0,1)
		island_haze=move_toward(island_haze,target,dt*.7)
		if island_haze>.001:
			environment.fog_density=maxf(environment.fog_density,.00065+.006*island_haze)
			environment.fog_light_color=environment.fog_light_color.lerp(Color("#648297") if weather.night else Color("#8ea3aa"),island_haze*.65)
	surface.set_shader_parameter("storminess",maxf(wet,haze*.49+cold*.32))
	surface.set_shader_parameter("night",is_night)
	if int(weather.index)!=previous_state or night!=is_night:
		previous_state=weather.index
		night=is_night
		sky.set_shader_parameter("night",night)
		if lamp_material:lamp_material.emission_energy_multiplier=2.4 if night>0.5 else .15
		for i in fixture_emission.size():
			fixture_emission[i].emission_energy_multiplier=fixture_basis[i]*(1.38 if night>.5 else .7)
		sky.set_shader_parameter("mist",[0.0,.75,.92,.66][previous_state])
	clock+=dt
	if clock<.1:return
	clock=0
	if world.stream:
		for material in world.stream.shore_mats.values():material.set_shader_parameter("wet",wet)
	if world.sunport_tidewalk:world.sunport_tidewalk.quay_stone.set_shader_parameter("wet",wet)
	if world.dock_wood is ShaderMaterial:world.dock_wood.set_shader_parameter("wet",wet)
	for i in mats.size():
		mats[i].roughness=lerpf(baseline_rough[i],.48 if i==0 else .60,wet*.89)
		mats[i].albedo_color=palettes[i].lerp(palettes[i]*Color(.73,.80,.84,1),wet*.75)
