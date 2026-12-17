extends Node

var world:Node3D
var weather:Node3D
var surface:ShaderMaterial
var sky:ShaderMaterial
var regular_sky:ShaderMaterial
var cloud_sky:ShaderMaterial
var clouds_enabled:=false
var cloud_tick:=0.0

func configure_cloud_volume(on:bool)->void:
	if clouds_enabled==on:return
	if regular_sky==null:return
	if on and cloud_sky==null:
		cloud_sky=ShaderMaterial.new()
		var volume:=Shader.new()
		volume.code=regular_sky.shader.code.replace("shader_type sky;","shader_type sky;\n#define TEVY_CLOUD_VOLUME")
		cloud_sky.shader=volume
	var old:=sky
	sky=cloud_sky if on else regular_sky
	for param in ["sun_vector","moon_vector","night","mist","flash","cloud_layers","cloud_travel"]:
		sky.set_shader_parameter(param,old.get_shader_parameter(param))
	environment.sky.sky_material=sky
	weather.sky_cache.clear()
	clouds_enabled=on
	cloud_tick=0.0
	if not on:world.stream.set_cloud_shadow(Vector4.ZERO)

func project_clouds(dt:float,nightness:float)->void:
	if not clouds_enabled:return
	cloud_tick-=dt
	if cloud_tick>0.0:return
	cloud_tick=.10
	var bearing:Vector3=sky.get_shader_parameter("sun_vector")
	var drift:Vector2=sky.get_shader_parameter("cloud_travel")
	var mistiness:float=sky.get_shader_parameter("mist")
	var shift:=Vector2(bearing.x,bearing.z)*(2000.0*.00082/maxf(.2,bearing.y))+drift
	var strength:=.19*smoothstep(.12,.38,bearing.y)*(1.0-smoothstep(.10,.42,nightness))*(1.0-mistiness*.75)
	world.stream.set_cloud_shadow(Vector4(shift.x,shift.y,strength,mistiness))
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
var facade_detail_targets:Array[StandardMaterial3D]=[]
var facade_detail:RefCounted
var island_haze:=0.0
var night_preview:=false
var window_prepared:=false
var window_bank:Array[StandardMaterial3D]=[]
var window_original:Array[Dictionary]=[]
var brake_glow:OmniLight3D
var shop_glow:Array[OmniLight3D]=[]
var night_active_before:=false
var headlamp_defaults:Array[Array]=[]
var quay_fixtures:Dictionary={}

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

# Only separated opaque surfaces; never overlay a signage or mixed window atlas.
const FACADE_DETAIL_NAMES:=[
	"clad_harbour-office","precast_harbour-office","band_harbour-office",
	"daub_l2","dressed_l2","stone_l2",
]

func configure_facade_detail(on:bool)->void:
	if on:
		if facade_detail==null:facade_detail=preload("res://graphics_surface_detail.gd").new()
		for material:StandardMaterial3D in facade_detail_targets:
			facade_detail.apply_to(material,"masonry",2.0)
	elif facade_detail:
		facade_detail.restore()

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
					if String(material.resource_name) in FACADE_DETAIL_NAMES:
						facade_detail_targets.append(material)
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
	regular_sky=sky
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_64
	environment.sky.process_mode=Sky.PROCESS_MODE_QUALITY
	environment.tonemap_mode=Environment.TONE_MAPPER_AGX if RenderingServer.get_current_rendering_method()=="forward_plus" else Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure=1.08
	environment.fog_sky_affect=.13
	environment.tonemap_white=4.0
	environment.ambient_light_energy=.58
	# Ambient follows the sky dome (blue from above, warm at dusk) instead of one flat colour.
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution=.62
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

func configure_night_preview(enabled:bool,profile:int)->void:
	night_preview=enabled
	if street_lights:street_lights.set_night_preview(enabled,profile)
	if headlamp_defaults.is_empty():
		for beam:SpotLight3D in weather.headlamps:
			headlamp_defaults.append([beam.light_energy,beam.spot_range,beam.spot_angle,beam.spot_angle_attenuation])
	for i in weather.headlamps.size():
		var beam:SpotLight3D=weather.headlamps[i]
		var source:Array=headlamp_defaults[i]
		beam.light_energy=5.5 if enabled else source[0]
		beam.spot_range=38.0 if enabled else source[1]
		beam.spot_angle=26.5 if enabled else source[2]
		beam.spot_angle_attenuation=.65 if enabled else source[3]
	if enabled and not window_prepared:
		window_prepared=true
		# These are separated glazing surfaces, not a luminance guess over
		# brickwork. Atlased residential coverage needs its own masks.
		var scene:=load("res://assets/harbour-office.glb") as PackedScene
		if scene:
			var model:=scene.instantiate()
			for child:Node in model.find_children("*","MeshInstance3D",true,false):
				var mesh:=child as MeshInstance3D
				for i in mesh.mesh.get_surface_count():
					var m:=mesh.get_active_material(i) as StandardMaterial3D
					if m and String(m.resource_name) in ["office_glass","control_glass"] and not window_bank.has(m):
						window_bank.append(m)
						window_original.append({"active":m.emission_enabled,"tint":m.emission,"power":m.emission_energy_multiplier})
			model.free()
		brake_glow=OmniLight3D.new()
		brake_glow.name="PreviewPlayerBrakeGlow"
		brake_glow.light_color=Color("#ff3123")
		brake_glow.omni_range=4.0
		brake_glow.light_energy=1.22
		brake_glow.hide()
		world.sedan.add_child(brake_glow)
		# Commissioned frontage sample only; fixture geometry is not changed.
		for sign:Array in [[Vector3(-18.7,1.95,-10.3),Color("#ff996f")],[Vector3(75.5,1.9,-136.5),Color("#ffac77")]]:
			var wash:=OmniLight3D.new()
			wash.light_color=sign[1]
			wash.light_energy=1.32
			wash.omni_range=6.2
			wash.shadow_enabled=false
			wash.hide()
			world.add_child(wash)
			wash.global_position=sign[0]
			shop_glow.append(wash)
	if not enabled and window_prepared:
		step_night_preview(world.current_focus(),false)

func update_ironhaven_fixtures(focus:Node3D,enabled:bool,lit:bool)->void:
	for at in [Vector2(227,435),Vector2(240,424)]:
		var nearby:bool=enabled and is_instance_valid(focus) and Vector2(focus.global_position.x,focus.global_position.z).distance_squared_to(at)<115.0*115.0
		var existing:Node3D=quay_fixtures.get(at)
		if existing:
			existing.visible=nearby
			existing.get_node("WorkLight").visible=nearby and lit
			continue
		if not nearby or not world.stream.ready_at(Vector3(at.x,0,at.y)):continue
		var height:float=world.floor_ray(at)
		if not is_finite(height) or world.water_at(at):continue
		var p:=Vector3(at.x,height,at.y)
		var shape:=BoxShape3D.new()
		shape.size=Vector3(1.15,5.1,1.15)
		var q:=PhysicsShapeQueryParameters3D.new()
		q.shape=shape
		q.collision_mask=1
		q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*2.65)
		if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
		var fixture:=Node3D.new()
		fixture.name="IronhavenYardWorkLamp"
		world.add_child(fixture)
		fixture.global_position=p
		var pole:=MeshInstance3D.new()
		var steel:=CylinderMesh.new()
		steel.height=4.6
		steel.top_radius=.075
		steel.bottom_radius=.105
		pole.mesh=steel
		pole.position.y=2.3
		var finish:=StandardMaterial3D.new()
		finish.albedo_color=Color("#41474d")
		finish.roughness=.52
		pole.material_override=finish
		fixture.add_child(pole)
		var box:=MeshInstance3D.new()
		var frame:=BoxMesh.new()
		frame.size=Vector3(.53,.19,.35)
		box.mesh=frame
		box.position.y=4.62
		box.material_override=finish
		fixture.add_child(box)
		var lamp:=SpotLight3D.new()
		lamp.name="WorkLight"
		lamp.position=Vector3(0,4.50,0)
		lamp.rotation.x=-PI/2
		lamp.spot_range=20.0
		lamp.spot_angle=59.0
		lamp.light_color=Color("#ffc786")
		lamp.light_energy=6.0
		lamp.visible=lit
		fixture.add_child(lamp)
		quay_fixtures[at]=fixture

func step_night_preview(focus:Node3D,enabled:bool)->void:
	var lit:bool=enabled and weather.night
	update_ironhaven_fixtures(focus,enabled,lit)
	if lit!=night_active_before or not enabled:
		for i in window_bank.size():
			var m:=window_bank[i]
			var was:Dictionary=window_original[i]
			m.emission=Color("#ffd7ae") if lit else was.tint
			m.emission_energy_multiplier=.74 if lit else was.power
			m.emission_enabled=lit or was.active
		night_active_before=lit
	if brake_glow:
		if world.sedan and brake_glow.get_parent()!=world.sedan:brake_glow.reparent(world.sedan,false)
		if world.sedan:
			var dims:Vector3=world.vehicle_model_dims(world.sedan)
			brake_glow.position=Vector3(0,.55,-dims.z*.5+.02)
		brake_glow.visible=lit and world.entered and Input.is_action_pressed("brake")
	for i in weather.headlamps.size():weather.headlamps[i].shadow_enabled=lit and world.entered and i==0
	for wash:OmniLight3D in shop_glow:
		wash.visible=lit and is_instance_valid(focus) and wash.global_position.distance_squared_to(focus.global_position)<38.0*38.0

func step(dt:float)->void:
	if not surface or not weather:return
	var wet:float=weather.wet
	var haze:=float(weather.index==2)
	var cold:float=weather.cold
	var is_night:=float(weather.night)
	var blend:float=weather.night_blend
	var focus:Node3D=world.current_focus()
	if night_preview:step_night_preview(focus,true)
	if street_lights and focus:
		street_lights.last_light_restored=world.last_light.stage>=3
		street_lights.step(dt,focus.global_position,weather.night)
	if focus and not "--city-original" in OS.get_cmdline_user_args():
		var p:=Vector2(focus.global_position.x,focus.global_position.z)
		var target:=clampf(1.0-p.distance_to(Vector2(-240,415))/153.0,0,1)
		island_haze=move_toward(island_haze,target,dt*.7)
		if island_haze>.001:
			if environment.fog_mode==Environment.FOG_MODE_DEPTH:
				environment.fog_density=maxf(environment.fog_density,.20+.47*island_haze)
				environment.fog_depth_end=minf(environment.fog_depth_end,lerpf(435.0,162.0,island_haze))
			else:environment.fog_density=maxf(environment.fog_density,.00065+.006*island_haze)
			environment.fog_light_color=environment.fog_light_color.lerp(Color("#648297") if weather.night else Color("#8ea3aa"),island_haze*.65)
	surface.set_shader_parameter("storminess",maxf(wet,haze*.49+cold*.32))
	surface.set_shader_parameter("night",blend)
	if int(weather.index)!=previous_state or night!=is_night:
		previous_state=weather.index
		night=is_night
		if lamp_material:lamp_material.emission_energy_multiplier=2.4 if night>0.5 else .15
		for i in fixture_emission.size():
			fixture_emission[i].emission_energy_multiplier=fixture_basis[i]*(1.38 if night>.5 else .7)
		sky.set_shader_parameter("mist",[0.0,.75,.92,.66][previous_state])
	project_clouds(dt,blend)
	clock+=dt
	if clock<.1:return
	clock=0
	for i in mats.size():
		mats[i].roughness=lerpf(baseline_rough[i],.48 if i==0 else .60,wet*.89)
		mats[i].albedo_color=palettes[i].lerp(palettes[i]*Color(.73,.80,.84,1),wet*.75)
