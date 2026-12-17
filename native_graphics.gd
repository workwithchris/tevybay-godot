extends RefCounted
## Profiles for the shipping scene, independent of 3D resolution.
const RESOLVE:=preload("res://render_resolve.gd")
const SURFACES := {
	"asphalt": ["asphalt", .36], "sidewalk": ["paving-slabs", .36],
	"plaza": ["cobblestone", .38], "grass": ["meadow-ground", .22], "sand": ["lake-sand", .16],
}
var game:Node3D
var original:Dictionary={}
var active:=-1
var model_textures:Node
var grade:RefCounted
var wet_render:=false
var cine_budget:=false
var optional_rain:Node3D
var street_wear:Node3D
var fog_preview:RefCounted
var probes:Node3D
var vehicle_finish:RefCounted
var wave_preview:RefCounted
var groundcover:RefCounted
var harbour_life:Node3D

func setup(world:Node3D)->void:
	game=world
	model_textures=preload("res://model_texture_quality.gd").new()
	game.add_child(model_textures)
	for key in SURFACES:
		var m:=load("res://world/%s.tres" % key) as StandardMaterial3D
		original[key]=[m,m.albedo_texture,m.normal_texture,m.roughness_texture,m.normal_enabled,m.normal_scale,m.roughness_texture_channel]

func apply_profile(profile:int)->void:
	if active==profile:return
	active=profile
	cine_budget=profile==3 and "--graphics-cine-budget-qa" in OS.get_cmdline_user_args()
	var max_quality:=profile>=2
	var detailed:=profile>=1
	var view:=game.get_viewport()
	var env:Environment=game.world_env
	var sun:DirectionalLight3D=game.sunlight
	var forward:=RenderingServer.get_current_rendering_method()=="forward_plus"
	view.anisotropic_filtering_level=Viewport.ANISOTROPY_16X if max_quality else (Viewport.ANISOTROPY_8X if detailed else Viewport.ANISOTROPY_4X)
	RESOLVE.apply_aa(view,profile)
	view.mesh_lod_threshold=.65 if max_quality else 1.0
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.13
	env.adjustment_enabled=true
	env.adjustment_saturation=1.05
	env.adjustment_contrast=1.045
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled=forward and detailed
	env.ssao_radius=.8
	env.ssao_intensity=1.12
	env.ssao_detail=.38
	env.ssil_enabled=forward and max_quality
	env.ssil_radius=2.2
	env.ssil_intensity=.44
	wet_render=forward and not "--graphics-wet-disabled" in OS.get_cmdline_user_args() and (profile==3 or (max_quality and "--graphics-wet-qa" in OS.get_cmdline_user_args()))
	env.ssr_enabled=false
	var rain_candidate:=wet_render and "--graphics-rain-qa" in OS.get_cmdline_user_args()
	if rain_candidate and optional_rain==null:
		optional_rain=preload("res://graphics_rain.gd").new()
		game.add_child(optional_rain)
	if optional_rain:
		optional_rain.configure(profile)
		if not rain_candidate:
			optional_rain.update_rain(game.current_focus().position,false)
			game.weather.rain.emitting=game.weather.index==1
	if wet_render:
		env.ssr_max_steps=24 if cine_budget else 34
		env.ssr_fade_in=.13
		env.ssr_fade_out=2.30
		env.ssr_depth_tolerance=.24
	else:
		game.stream.set_finish_puddles(0.0,0.0)
	env.glow_enabled=forward and detailed
	env.glow_intensity=.24
	env.glow_bloom=.019
	env.glow_hdr_threshold=1.45
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if max_quality else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=115.0 if max_quality else (90.0 if detailed else 70.0)
	sun.directional_shadow_split_1=.105 if max_quality else .33
	sun.directional_shadow_split_2=.29
	sun.directional_shadow_split_3=.57
	sun.directional_shadow_blend_splits=detailed
	sun.shadow_normal_bias=.43 if max_quality else .54
	sun.shadow_blur=1.0 if max_quality else 1.2
	# Ultra: contact-hardening (PCSS) shadows — crisp at the base of a post, soft at the tip.
	sun.light_angular_distance=.55 if max_quality else 0.0
	# Distant land picks up the sky colour instead of flat fog.
	env.fog_aerial_perspective=.35 if detailed else .0
	RenderingServer.directional_shadow_atlas_set_size(4096 if max_quality else (2048 if detailed else 1024),detailed)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if max_quality else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	game.weather.visual_quality=profile
	if game.art:
		var night_candidate:=forward and (profile==3 or (detailed and "--graphics-night-qa" in OS.get_cmdline_user_args())) and not "--graphics-night-disabled" in OS.get_cmdline_user_args()
		game.art.configure_night_preview(night_candidate,profile)
	if game.art and game.art.street_lights:
		game.art.street_lights.detailed_shadows=detailed and not "--street-shadow-original" in OS.get_cmdline_user_args()
	if game.art and game.art.surface:
		game.art.surface.set_shader_parameter("water_detail",[0.0,.65,1.0][mini(profile,2)])
	var candidate:bool=forward and (profile==3 or (detailed and "--graphics-grade-qa" in OS.get_cmdline_user_args())) and not "--graphics-grade-disabled" in OS.get_cmdline_user_args()
	if candidate and grade==null:
		grade=preload("res://graphics_grade.gd").new()
		grade.bind(game.camera,env)
	if grade:
		grade.configure(candidate)
		grade.update(game.weather)
	var wear_candidate:=forward and (profile==3 or (detailed and "--graphics-wear-qa" in OS.get_cmdline_user_args())) and not "--graphics-wear-disabled" in OS.get_cmdline_user_args()
	if wear_candidate and street_wear==null:
		street_wear=preload("res://graphics_street_wear.gd").new()
		game.add_child(street_wear)
		street_wear.setup(game)
	if street_wear:street_wear.apply_profile(wear_candidate,profile)
	game.stream.set_wear_macro(wear_candidate)
	var fog_candidate:=forward and (profile==3 or (detailed and "--graphics-fog-qa" in OS.get_cmdline_user_args())) and not "--graphics-fog-disabled" in OS.get_cmdline_user_args()
	if fog_candidate and fog_preview==null:
		fog_preview=preload("res://graphics_fog.gd").new()
		fog_preview.bind(game)
	if fog_preview:fog_preview.configure(fog_candidate,profile,cine_budget)
	var local_probe:bool=forward and (profile==3 or (detailed and "--graphics-probes-qa" in OS.get_cmdline_user_args())) and not "--graphics-probes-disabled" in OS.get_cmdline_user_args()
	var sdfgi_trial:bool=forward and profile==3 and "--graphics-sdfgi-qa" in OS.get_cmdline_user_args()
	if (local_probe or sdfgi_trial) and probes==null:
		probes=preload("res://graphics_probes.gd").new()
		game.add_child(probes)
		probes.setup(game)
	if probes:probes.configure(local_probe,sdfgi_trial)
	var finish_candidate:=forward and (profile==3 or (detailed and "--graphics-materials-qa" in OS.get_cmdline_user_args())) and not "--graphics-materials-disabled" in OS.get_cmdline_user_args()
	if finish_candidate and vehicle_finish==null:vehicle_finish=preload("res://graphics_vehicle_finish.gd").new()
	var detail_candidate:bool=finish_candidate and "--graphics-detail-qa" in OS.get_cmdline_user_args()
	if vehicle_finish:
		vehicle_finish.micro_detail=detail_candidate
		vehicle_finish.configure(finish_candidate,game.land_vehicles)
	if game.art:game.art.configure_facade_detail(detail_candidate)
	var wave_candidate:bool=forward and game.art!=null and (profile==3 or (detailed and "--graphics-waves-qa" in OS.get_cmdline_user_args())) and not "--graphics-waves-disabled" in OS.get_cmdline_user_args()
	if wave_candidate and wave_preview==null:
		wave_preview=preload("res://graphics_wave_preview.gd").new()
		wave_preview.bind(game.sea_view,game.art.surface)
	if game.art and game.art.surface:
		var coastal_candidate:bool=wave_candidate and "--graphics-coast-detail-qa" in OS.get_cmdline_user_args()
		game.art.surface.set_shader_parameter("coastal_detail_preview",coastal_candidate)
		if coastal_candidate:
			game.art.surface.set_shader_parameter("shore_pattern",preload("res://assets/fx/puddle_noise.png"))
	if wave_preview:
		wave_preview.configure(wave_candidate)
		if game.ferry:game.ferry.wave_height=Callable(wave_preview,"sample") if wave_candidate else Callable()
	var cull_candidate:=forward and (profile==3 or (detailed and "--graphics-cull-qa" in OS.get_cmdline_user_args())) and not "--graphics-cull-disabled" in OS.get_cmdline_user_args()
	if game.stream.visibility_preview!=cull_candidate:game.stream.set_visibility_preview(cull_candidate)
	view.use_occlusion_culling=cull_candidate
	game.stream.set_skyline_preview(forward and detailed and "--graphics-skyline-qa" in OS.get_cmdline_user_args() and not "--city-original" in OS.get_cmdline_user_args())
	var cover_candidate:=forward and (profile==3 or (detailed and "--graphics-groundcover-qa" in OS.get_cmdline_user_args())) and not "--graphics-groundcover-disabled" in OS.get_cmdline_user_args()
	if cover_candidate and groundcover==null:
		groundcover=preload("res://graphics_groundcover.gd").new()
		groundcover.bind(game.stream)
	if groundcover:groundcover.configure(cover_candidate)
	game.stream.set_tree_wind(forward and detailed and "--graphics-tree-wind-qa" in OS.get_cmdline_user_args())
	game.stream.set_tree_atlas(forward and detailed and "--graphics-tree-atlas-qa" in OS.get_cmdline_user_args())
	if game.people:game.people.set_crowd_preview(forward and detailed and "--graphics-crowds-qa" in OS.get_cmdline_user_args())
	var life_candidate:=forward and (profile==3 or (detailed and "--graphics-life-qa" in OS.get_cmdline_user_args())) and not "--graphics-life-disabled" in OS.get_cmdline_user_args()
	if life_candidate and harbour_life==null:
		harbour_life=preload("res://graphics_harbour_life.gd").new()
		game.add_child(harbour_life)
	if harbour_life:harbour_life.configure(life_candidate)
	var cycle_candidate:=forward and (profile==3 or (detailed and "--graphics-clock-qa" in OS.get_cmdline_user_args())) and not "--graphics-clock-disabled" in OS.get_cmdline_user_args()
	game.configure_cab_camera(forward and detailed and "--graphics-cab-qa" in OS.get_cmdline_user_args())
	var volume_cloud_candidate:bool=forward and detailed and "--graphics-cloud-volume-qa" in OS.get_cmdline_user_args()
	game.weather.configure_cycle(cycle_candidate or volume_cloud_candidate)
	if game.art:game.art.configure_cloud_volume(volume_cloud_candidate)
	var windows_candidate:bool=forward and detailed and "--graphics-windows-qa" in OS.get_cmdline_user_args()
	if windows_candidate and game.stream.window_occupancy==null:
		game.stream.window_occupancy=preload("res://graphics_window_occupancy.gd").new()
	if game.stream.window_occupancy:
		game.stream.window_occupancy.configure(windows_candidate)
		if windows_candidate:game.stream.apply_window_preview()
	game.stream.set_wall_wear(forward and detailed and "--graphics-wall-qa" in OS.get_cmdline_user_args())
	game.stream.set_finish_profile(profile)
	materials(max_quality)
	model_textures.set_hd(max_quality)

func materials(use_hd:bool)->void:
	for key in SURFACES:
		var row:Array=original[key]
		var m:StandardMaterial3D=row[0]
		var slug:String=SURFACES[key][0]
		var color:Texture2D=row[1]
		var normals:Texture2D=row[2]
		var orm:Texture2D=row[3]
		var strength:float=row[5]
		if use_hd:
			var base:="res://assets/hd/%s-" % slug
			color=load(base+"color.png")
			normals=load(base+"normal.png")
			orm=load(base+"orm.png")
			strength=SURFACES[key][1]
		m.albedo_texture=color
		m.normal_texture=normals
		m.normal_enabled=normals!=null and (use_hd or row[4])
		m.normal_scale=strength
		m.roughness_texture=orm
		m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN if use_hd else row[6]
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		game.stream.set_finish_maps(key,[color,normals,orm,strength if m.normal_enabled else 0.0])
		var shore:ShaderMaterial=game.stream.shore_mats.get("res://world/%s.tres" % key)
		if shore:
			shore.set_shader_parameter("original_albedo",color)
			shore.set_shader_parameter("original_normal",normals)
			shore.set_shader_parameter("normal_strength",strength if m.normal_enabled else 0.0)
			if key=="sand":shore.set_shader_parameter("shore_grain",color)

func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE and active>=0:
		for row:Array in original.values():
			var m:StandardMaterial3D=row[0]
			m.albedo_texture=row[1]
			m.normal_texture=row[2]
			m.roughness_texture=row[3]
			m.normal_enabled=row[4]
			m.normal_scale=row[5]
			m.roughness_texture_channel=row[6]

func update_wet_render()->void:
	if not wet_render:return
	var env:Environment=game.world_env
	var amount:float=game.weather.pooled_wet
	var enable:=amount>(.09 if env.ssr_enabled else .18)
	if cine_budget and game.entered:
		# Keep puddles/ripples at cruise speed; only suspend the expensive screen-space ray pass.
		enable=enable and absf(float(game.speed))<(7.1 if env.ssr_enabled else 5.6)
	if env.ssr_enabled!=enable:env.ssr_enabled=enable
	game.stream.set_finish_puddles(amount,float(game.weather.ripple_wet))
	if optional_rain and "--graphics-rain-qa" in OS.get_cmdline_user_args():
		game.weather.rain.emitting=false
		optional_rain.update_rain(game.current_focus().position,game.weather.index==1)
