extends "res://visual_direction.gd"
## The shipping coastal look (sky, sea, tone, facade tuning, wet streets) for the
## estuary scene, without the old-world street-lamp table or island haze.

var ground_material:ShaderMaterial
var night_lights:Array[OmniLight3D]=[]
var road_material:ShaderMaterial
var high_end:=false
var quality:="high"

func setup(context:Node3D,sea:MeshInstance3D)->void:
	world=context
	weather=world.weather
	environment=world.world_env
	if RenderingServer.get_current_rendering_method()!="gl_compatibility":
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
	environment.tonemap_white=4.0
	environment.fog_sky_affect=.13
	environment.fog_density=.00028
	environment.fog_light_color=Color("#b7c8d2")
	environment.ambient_light_energy=.58
	environment.ambient_light_color=Color("#b9cde7")
	sun.rotation_degrees=Vector3(-42,32,0)
	sun.light_color=Color("#fff0d7")
	sun.light_energy=1.32
	sun.directional_shadow_max_distance=110
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.3
	sun.shadow_normal_bias=.52
	sky.set_shader_parameter("sun_vector",sun.global_basis.z.normalized())
	finish_lighting()
	upgrade_surfaces()
	for slug in ["asphalt","sidewalk","plaza"]:
		var material:StandardMaterial3D=load("res://world/"+slug+".tres")
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mats.append(material)
		palettes.append(material.albedo_color)
		baseline_rough.append(material.roughness)
	prepare_facades()
	var rain_quad:QuadMesh=weather.rain.mesh
	rain_quad.size=Vector2(.011,.23)
	rain_quad.material.albedo_color=Color(.76,.87,1.,.28)
	step(1.0)

## Physically based finish. Sky-lit ambient and reflections, AgX tone, glow,
## soft 4K shadows. With Forward+ (`--rendering-method forward_plus`) also
## SSAO, SSIL, screen-space reflections, TAA and 4x MSAA.
func finish_lighting()->void:
	high_end=RenderingServer.get_current_rendering_method()=="forward_plus"
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=.85
	environment.ambient_light_energy=.75
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure=1.12
	environment.adjustment_enabled=true
	environment.adjustment_contrast=1.06
	environment.adjustment_saturation=1.12
	environment.glow_enabled=true
	environment.glow_intensity=.32
	environment.glow_bloom=.03
	environment.glow_hdr_threshold=1.15
	environment.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.fog_sun_scatter=.18
	environment.fog_aerial_perspective=.12
	sun.shadow_blur=1.4
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=180
	sun.directional_shadow_blend_splits=true
	RenderingServer.directional_shadow_atlas_set_size(4096,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	if not high_end:return
	environment.ssao_enabled=true
	environment.ssao_radius=1.4
	environment.ssao_intensity=1.8
	environment.ssao_detail=.6
	environment.ssil_enabled=true
	environment.ssil_radius=4.0
	environment.ssil_intensity=.7
	environment.ssr_enabled=true
	environment.ssr_max_steps=48
	environment.ssr_fade_out=1.6
	environment.ssr_max_steps=96
	# Real-time global illumination: sunlight bounces off walls, roads and grass.
	environment.sdfgi_enabled=true
	environment.sdfgi_use_occlusion=true
	environment.sdfgi_read_sky_light=true
	environment.sdfgi_cascades=6
	environment.sdfgi_min_cell_size=.25
	environment.sdfgi_energy=1.0
	environment.sdfgi_bounce_feedback=.5
	# Volumetric fog: thin sea air that catches the sun.
	environment.volumetric_fog_enabled=true
	environment.volumetric_fog_density=.0004
	environment.volumetric_fog_albedo=Color("#dfe8ee")
	environment.volumetric_fog_anisotropy=.55
	environment.volumetric_fog_length=140.0
	environment.volumetric_fog_gi_inject=.3
	environment.volumetric_fog_sky_affect=0.0
	environment.ambient_light_energy=.6
	environment.fog_density=.00012
	sun.light_volumetric_fog_energy=.8
	sun.directional_shadow_max_distance=260
	sun.shadow_blur=1.1
	RenderingServer.directional_shadow_atlas_set_size(8192,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA,true,.5,2,50,300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH,true,.5,4,50,300)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_128)
	RenderingServer.environment_set_volumetric_fog_volume_size(128,96)
	var view:=world.get_viewport()
	view.use_taa=true
	view.msaa_3d=Viewport.MSAA_4X
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	view.mesh_lod_threshold=.5
	view.positional_shadow_atlas_size=8192
	view.anisotropic_filtering_level=Viewport.ANISOTROPY_16X
	apply_quality(view)

## Quality tiers: --quality=ultra|high|medium (default high). Ultra keeps every
## effect above; high and medium trade the costliest ones for frame rate.
func apply_quality(view:Viewport)->void:
	quality="high"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):quality=arg.get_slice("=",1)
	if quality=="ultra":return
	view.msaa_3d=Viewport.MSAA_DISABLED
	view.mesh_lod_threshold=1.0
	environment.ssil_enabled=false
	environment.ssr_max_steps=32
	environment.sdfgi_cascades=4
	environment.sdfgi_min_cell_size=.4
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_32)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH,true,.5,2,50,300)
	RenderingServer.environment_set_volumetric_fog_volume_size(64,64)
	RenderingServer.directional_shadow_atlas_set_size(4096,true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	view.positional_shadow_atlas_size=4096
	sun.directional_shadow_max_distance=180
	if quality=="high":return
	environment.sdfgi_enabled=false
	environment.volumetric_fog_enabled=false
	environment.ssr_enabled=false
	environment.ambient_light_energy=.8
	environment.fog_density=.00022
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM,true,.5,2,50,300)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=130

## Swap the shared paving, plaza and road materials to the 1k web maps. Runtime
## only: the .tres files on disk (and the main game) keep their 512 px maps.
func upgrade_surfaces()->void:
	for row in [["sidewalk","paving-slabs"],["plaza","cobblestone"],["asphalt","asphalt"]]:
		var material:StandardMaterial3D=load("res://world/"+row[0]+".tres")
		var base:String="res://assets/hd/"+row[1]
		material.albedo_texture=load(base+"-color.png")
		material.normal_texture=load(base+"-normal.png")
		material.roughness_texture=load(base+"-orm.png")
		material.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		material.ao_enabled=true
		material.ao_texture=material.roughness_texture
		material.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED

## Reflection probes over the places people stand, so glass and wet paving
## reflect the town instead of only the sky.
func add_reflection_probe(at:Vector3,size:Vector3)->void:
	if not high_end:return
	var probe:=ReflectionProbe.new()
	probe.position=at
	probe.size=size
	probe.box_projection=true
	probe.enable_shadows=true
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	probe.max_distance=400.0
	probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
	world.add_child(probe)

func add_night_light(at:Vector3,color:Color,reach:float)->void:
	var lamp:=OmniLight3D.new()
	lamp.position=at
	lamp.light_color=color
	lamp.omni_range=reach
	lamp.light_energy=1.6
	lamp.visible=false
	world.add_child(lamp)
	night_lights.append(lamp)

func step(dt:float)->void:
	if not surface or not weather:return
	var wet:float=weather.wet
	var haze:=float(weather.index==2)
	var is_night:=float(weather.night)
	surface.set_shader_parameter("storminess",maxf(wet,haze*.49+float(weather.cold)*.32))
	surface.set_shader_parameter("night",is_night)
	if int(weather.index)!=previous_state or night!=is_night:
		previous_state=weather.index
		night=is_night
		sky.set_shader_parameter("night",night)
		sky.set_shader_parameter("mist",[0.0,.75,.92,.66][previous_state])
		if lamp_material:lamp_material.emission_energy_multiplier=2.4 if night>.5 else .15
		for i in fixture_emission.size():
			fixture_emission[i].emission_energy_multiplier=fixture_basis[i]*(1.38 if night>.5 else .7)
		for lamp in night_lights:lamp.visible=night>.5
	clock+=dt
	if clock<.1:return
	clock=0
	if ground_material:ground_material.set_shader_parameter("wet",wet)
	if road_material:road_material.set_shader_parameter("wet",wet)
	if world.dock_wood is ShaderMaterial:world.dock_wood.set_shader_parameter("wet",wet)
	for i in mats.size():
		mats[i].roughness=lerpf(baseline_rough[i],.48 if i==0 else .60,wet*.89)
		mats[i].albedo_color=palettes[i].lerp(palettes[i]*Color(.73,.80,.84,1),wet*.75)
