extends Node3D

const RADIUS:=2
const RETAIN:=3
const INFLIGHT:=4
const UNIT:=100.0
var keys:Dictionary={}
var active:Dictionary={}
var waiting:Dictionary={}
var good_count:=0
var retired:=0
var peak:=0
var mount_peak_ms:=0.0
var mount_peak_sector:=Vector2i.ZERO
var staged:Dictionary={}
var retirement:Array[Vector2i]=[]
var cell:=Vector2i(999,999)
var queue:Array[Vector2i]=[]
var shore_mats:Dictionary={}
const FINISH_SHADER=preload("res://world/terrain_finish.gdshader")
const TERRAIN_BY_TEXTURE:Dictionary={
	"asphalt":"asphalt","paving-slabs":"sidewalk","cobblestone":"plaza",
	"meadow-ground":"grass","lake-sand":"sand"
}
var finish_mats:Dictionary={}
var finish_maps:Dictionary={}
var finish_enabled:=false
var projected_clouds:=Vector4.ZERO

func set_cloud_shadow(projection:Vector4)->void:
	if projected_clouds==projection:return
	projected_clouds=projection
	for mat:ShaderMaterial in finish_mats.values():_cloud_params(mat)

func _cloud_params(mat:ShaderMaterial)->void:
	mat.set_shader_parameter("cloud_shadow_offset",Vector2(projected_clouds.x,projected_clouds.y))
	mat.set_shader_parameter("cloud_shadow_strength",projected_clouds.z)
	mat.set_shader_parameter("cloud_shadow_mist",projected_clouds.w)
var finish_profile:=1
var finish_pools:=0.0
var finish_rain:=0.0
var finish_wear_macro:=false
var puddle_texture:Texture2D
var ripple_texture:Texture2D
var finish_wet:=0.0
var finish_cold:=0.0
var sea_level:=0.0
var foundation_finish:StandardMaterial3D
const VISIBILITY:=preload("res://graphics_visibility.gd")
var visibility_preview:=false
var sky_blocks:Node3D
var tree_wind:RefCounted
var tree_atlas:Node3D

func set_tree_atlas(on:bool)->void:
	if on and tree_atlas==null:
		tree_atlas=preload("res://graphics_tree_atlas.gd").new()
		add_child(tree_atlas)
	if tree_atlas==null or tree_atlas.enabled==on:return
	tree_atlas.configure(on)
	if on:
		for sector:Node3D in active.values():
			for child:Node in sector.get_children():tree_atlas.add_lot(child)
var tree_wind_last:=0

func set_tree_wind(on:bool)->void:
	if on and tree_wind==null:tree_wind=preload("res://graphics_tree_wind.gd").new()
	if not tree_wind:return
	if tree_wind.enabled==on:return
	tree_wind.configure(on)
	if on:
		for sector:Node3D in active.values():
			for child:Node in sector.get_children():tree_wind.apply(child)
var previous_update_usec:=0

func set_skyline_preview(on:bool)->void:
	if on and sky_blocks==null:
		sky_blocks=preload("res://graphics_skyline.gd").new()
		add_child(sky_blocks)
		sky_blocks.bind(self)
	if sky_blocks:sky_blocks.configure(on)
var window_occupancy:RefCounted
var wall_wear:RefCounted
var uses_wall_wear:=false

func configure(manifest:Dictionary,water_height:=0.0) -> void:
	var opts:=OS.get_cmdline_user_args()
	sea_level=water_height
	finish_enabled=RenderingServer.get_current_rendering_method()=="forward_plus" and not ("--classic-graphics" in opts or "--terrain-original" in opts)
	var city_edits:Dictionary={}
	if not ("--city-original" in opts) and FileAccess.file_exists("res://data/city-redesign-baked.json"):
		var read:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
		if read is Dictionary:city_edits=read
	if not ("--city-original" in opts) and not ("--classic-graphics" in opts):
		for kind in ["plaza","grass","sand"]:
			var path:="res://world/%s.tres" % kind
			var base:=load(path) as StandardMaterial3D
			var coast:=ShaderMaterial.new()
			coast.shader=preload("res://sunport_shore.gdshader")
			coast.set_shader_parameter("original_albedo",base.albedo_texture)
			coast.set_shader_parameter("shore_grain",preload("res://assets/lake-sand.png"))
			coast.set_shader_parameter("original_normal",base.normal_texture)
			coast.set_shader_parameter("original_tint",base.albedo_color)
			coast.set_shader_parameter("texture_scale",base.uv1_scale.x)
			coast.set_shader_parameter("normal_strength",base.normal_scale if base.normal_enabled else 0.0)
			shore_mats[path]=coast
	for name in manifest["keys"]:
		var parts:=str(name).split("_")
		var candidate:="res://world/city_sectors/"+String(name)+".scn"
		keys[Vector2i(int(parts[0]),int(parts[1]))]=candidate if city_edits.has(name) and ResourceLoader.exists(candidate) else "res://world/sectors/"+name+".scn"

func tile(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/UNIT),floori(p.z/UNIT))

func prime(p:Vector3,radius:=1)->void:
	var which:=tile(p)
	if maxi(absi(which.x-cell.x),absi(which.y-cell.y))>RETAIN:
		for key in active.keys():
			if maxi(absi(which.x-key.x),absi(which.y-key.y))>RETAIN:drop(key)
	refresh(which)
	for z in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var key:=tile(p)+Vector2i(x,z)
			if keys.has(key) and not active.has(key):
				# Atlas arrivals and resets prime collision synchronously. If
				# normal streaming already requested the same sector, consume
				# that request instead of starting a second resource load.
				var scene:PackedScene
				if waiting.has(key):
					scene=ResourceLoader.load_threaded_get(waiting[key]) as PackedScene
					waiting.erase(key)
				if scene==null:scene=load(keys[key]) as PackedScene
				if scene:mount(key,scene,true)
			if staged.has(key):
				for child in staged[key]:
					active[key].add_child(child)
					if tree_wind:tree_wind.apply(child)
					if tree_atlas:tree_atlas.add_lot(child)
				staged.erase(key)
	refresh(tile(p))

func terrain_kind(source:StandardMaterial3D)->String:
	if not source.albedo_texture:return ""
	return TERRAIN_BY_TEXTURE.get(source.albedo_texture.resource_path.get_file().get_basename().trim_suffix("-color"),"")

func apply_terrain_finish(scene:Node3D,key:Vector2i)->void:
	var ground:=scene.get_node_or_null("Terrain") as MeshInstance3D
	if not ground or not ground.mesh:return
	ground.layers|=1 << 12 # dedicated receiver for road-wear previews
	var sunport_shore:=(key.y==0 and key.x>=-1 and key.x<=1) or (key.y==-1 and key.x in [0,1])
	for i in ground.mesh.get_surface_count():
		var source:=ground.mesh.surface_get_material(i) as StandardMaterial3D
		if not source:continue
		var coast:ShaderMaterial=shore_mats.get(source.resource_path) if sunport_shore else null
		if coast:
			ground.set_surface_override_material(i,coast)
		elif finish_enabled:
			var kind:=terrain_kind(source)
			if not kind.is_empty():ground.set_surface_override_material(i,terrain_finish(kind,source))
		else:
			ground.set_surface_override_material(i,null)

func terrain_finish(kind:String,source:StandardMaterial3D)->ShaderMaterial:
	# Share by the actual finish, not by sector. Retain Saltwick/Ironhaven tints.
	var id:="%s|%s|%s|%s" % [kind,source.albedo_color,source.roughness,source.uv1_scale.x]
	if finish_mats.has(id):return finish_mats[id]
	var finish:=ShaderMaterial.new()
	finish.shader=FINISH_SHADER
	finish.set_shader_parameter("tint",source.albedo_color)
	finish.set_shader_parameter("uv_scale",source.uv1_scale.x)
	finish.set_shader_parameter("roughness_base",source.roughness)
	finish.set_shader_parameter("natural",1.0 if kind=="grass" else (.86 if kind=="sand" else .0))
	finish.set_shader_parameter("snow_hold",{"asphalt":.24,"sidewalk":.48,"plaza":.52,"grass":.89,"sand":.45}[kind])
	finish.set_shader_parameter("sea_level",sea_level)
	finish.set_shader_parameter("detail",[0.0,.70,1.0][mini(finish_profile,2)])
	finish.set_shader_parameter("wet",finish_wet)
	finish.set_shader_parameter("wear_macro",finish_wear_macro)
	finish.set_shader_parameter("cold",finish_cold)
	if puddle_texture:
		finish.set_shader_parameter("puddle_noise",puddle_texture)
		finish.set_shader_parameter("ripple_normal",ripple_texture)
		finish.set_shader_parameter("pools",finish_pools)
		finish.set_shader_parameter("rain_ripples",finish_rain)
	finish.set_shader_parameter("shelter_enabled",not "--visual-pilot-original" in OS.get_cmdline_user_args())
	_cloud_params(finish)
	finish_mats[id]=finish
	var maps:Array=finish_maps.get(kind,[source.albedo_texture,source.normal_texture,source.roughness_texture,source.normal_scale if source.normal_enabled else 0.0])
	assign_finish_maps(finish,kind,maps)
	return finish

func assign_finish_maps(finish:ShaderMaterial,kind:String,maps:Array)->void:
	finish.set_shader_parameter("color_map",maps[0])
	finish.set_shader_parameter("normal_map",maps[1])
	finish.set_shader_parameter("rough_map",maps[2])
	finish.set_shader_parameter("has_roughness",maps[2]!=null)
	# Only the three paved baked surfaces have tangents.
	finish.set_shader_parameter("normal_strength",0.0 if kind in ["grass","sand"] else maps[3])

func set_finish_maps(kind:String,maps:Array)->void:
	finish_maps[kind]=maps
	for id in finish_mats:
		if id.begins_with(kind+"|"):assign_finish_maps(finish_mats[id],kind,maps)

func set_finish_profile(profile:int)->void:
	finish_profile=profile
	for finish in finish_mats.values():finish.set_shader_parameter("detail",[0.0,.70,1.0][mini(profile,2)])

func set_wear_macro(enabled:bool)->void:
	if finish_wear_macro==enabled:return
	finish_wear_macro=enabled
	for finish:ShaderMaterial in finish_mats.values():finish.set_shader_parameter("wear_macro",enabled)

func set_finish_puddles(amount:float,rain:float)->void:
	if amount>.01 and puddle_texture==null:
		puddle_texture=load("res://assets/fx/puddle_noise.png") as Texture2D
		ripple_texture=load("res://assets/fx/rain_ripples.png") as Texture2D
		for finish:ShaderMaterial in finish_mats.values():
			finish.set_shader_parameter("puddle_noise",puddle_texture)
			finish.set_shader_parameter("ripple_normal",ripple_texture)
	var next:=clampf(snappedf(amount,.02),0.0,1.0)
	var drops:=clampf(snappedf(rain,.05),0.0,1.0)
	if next==finish_pools and drops==finish_rain:return
	finish_pools=next
	finish_rain=drops
	for finish:ShaderMaterial in finish_mats.values():
		finish.set_shader_parameter("pools",finish_pools)
		finish.set_shader_parameter("rain_ripples",finish_rain)

func set_finish_weather(wet:float,cold:float)->void:
	if absf(wet-finish_wet)<.025 and absf(cold-finish_cold)<.025:return
	finish_wet=wet
	finish_cold=cold
	for finish in finish_mats.values():
		finish.set_shader_parameter("wet",wet)
		finish.set_shader_parameter("cold",cold)

func apply_foundation_finish(scene:Node3D)->void:
	var batch:=scene.get_node_or_null("SurveyedFootingBatch") as MeshInstance3D
	if batch:finish_foundation(batch)
	for child in scene.get_children():
		if child is Node3D and not (child is MeshInstance3D or child is StaticBody3D):
			var footing:=child.get_node_or_null("SurveyedStoneFoundation") as MeshInstance3D
			if footing:finish_foundation(footing)

func finish_foundation(mesh:MeshInstance3D)->void:
	if not mesh.mesh or mesh.mesh.get_surface_count()==0:return
	if not foundation_finish:
		var baked:=mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if not baked:return
		foundation_finish=baked.duplicate()
		foundation_finish.uv1_scale*=1.61
		foundation_finish.uv1_world_triplanar=true
		foundation_finish.albedo_color=Color("#b5ae9f")
		foundation_finish.normal_scale=.42
		foundation_finish.roughness=.91
	mesh.material_override=foundation_finish

func set_visibility_preview(on:bool)->void:
	if visibility_preview==on:return
	visibility_preview=on
	for key:Vector2i in active:
		var sector:Node3D=active[key]
		var mounted:=VISIBILITY.apply_sector(sector.get_children(),on)
		if staged.has(key):VISIBILITY.apply_sector(staged[key],on,VISIBILITY.MAX_CORES-mounted)

func set_wall_wear(on:bool)->void:
	if uses_wall_wear==on:return
	uses_wall_wear=on
	if on and wall_wear==null:wall_wear=preload("res://graphics_civic_wall.gd").new()
	var key:=Vector2i(0,-2)
	if wall_wear and active.has(key):wall_wear.configure(active[key],on,staged.get(key,[]))

func apply_window_preview()->void:
	if not window_occupancy or not window_occupancy.active:return
	for key:Vector2i in active:
		var current:Node3D=active[key]
		window_occupancy.mount_sites(current.get_children(),current.position)
		if staged.has(key):window_occupancy.mount_sites(staged[key],current.position)

func mount(key:Vector2i,resource:PackedScene,immediate:=false)->void:
	if not resource:return
	var start:=Time.get_ticks_usec()
	var scene:=resource.instantiate()
	if key==Vector2i(0,-2):
		var options:=OS.get_cmdline_user_args()
		if not ("--frontage-original" in options or "--city-original" in options):
			if preload("res://civic_frontage_pilot.gd").apply(scene) and not "--visual-pilot-original" in options:
				preload("res://civic_frontage_detail.gd").add_to(scene)
	apply_terrain_finish(scene,key)
	if finish_enabled:apply_foundation_finish(scene)
	if uses_wall_wear and key==Vector2i(0,-2):wall_wear.configure(scene,true)
	if visibility_preview:VISIBILITY.apply_sector(scene.get_children(),true)
	if window_occupancy:window_occupancy.mount_sites(scene.get_children(),scene.position)
	if not immediate:
		var deferred:Array[Node]=[]
		for child in scene.get_children():
			if child is Node3D and not (child is MeshInstance3D) and not (child is StaticBody3D):
				clear_sector_owner(child,scene)
				scene.remove_child(child)
				deferred.append(child)
		if not deferred.is_empty():staged[key]=deferred
	add_child(scene)
	active[key]=scene
	if tree_wind and tree_wind.enabled:
		for child:Node in scene.get_children():tree_wind.apply(child)
	if tree_atlas and tree_atlas.enabled:
		for child:Node in scene.get_children():tree_atlas.add_lot(child)
	if sky_blocks:sky_blocks.retire(key)
	good_count+=1
	peak=maxi(peak,active.size())
	var ms:=float(Time.get_ticks_usec()-start)/1000.0
	if ms>mount_peak_ms:
		mount_peak_ms=ms
		mount_peak_sector=key
	if ms>25.0 and "--render-evidence" in OS.get_cmdline_user_args():
		print("STREAM ATTACH %.1f ms at %s" % [ms,key])

func update(focus:Vector3)->void:
	if tree_wind and tree_wind.enabled:
		var now:=Time.get_ticks_usec()
		var dt:=clampf(float(now-tree_wind_last)/1000000.0,0.0,.1)
		tree_wind_last=now
		tree_wind.step(dt,finish_wet,finish_cold)
	if sky_blocks:
		var now:=Time.get_ticks_usec()
		var elapsed:=clampf(float(now-previous_update_usec)/1000000.0,0.0,.1)
		previous_update_usec=now
		sky_blocks.step(focus,elapsed)
	if tree_atlas and tree_atlas.enabled:
		var world:Node=get_parent()
		tree_atlas.step(world.camera.global_position,float(world.weather.night_blend),1.0/60.0)
	var which:=tile(focus)
	if which!=cell:refresh(which)
	commit_props()
	if not retirement.is_empty():
		var old:Vector2i=retirement.pop_front()
		if active.has(old) and maxi(absi(old.x-cell.x),absi(old.y-cell.y))>RETAIN:
			drop(old)
	for key in waiting.keys():
		var file:String=waiting[key]
		match ResourceLoader.load_threaded_get_status(file):
			ResourceLoader.THREAD_LOAD_LOADED:
				var scene:=ResourceLoader.load_threaded_get(file) as PackedScene
				waiting.erase(key)
				if maxi(absi(key.x-cell.x),absi(key.y-cell.y))<=RETAIN and not active.has(key):
					mount(key,scene)
				break # Bound activations to one sector per physics tick.
			ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				waiting.erase(key)
	if waiting.size()<INFLIGHT and not queue.is_empty():
		var key:Vector2i=queue.pop_front()
		var source:String=keys[key]
		if DisplayServer.get_name()=="headless":
			mount(key,load(source))
		elif ResourceLoader.load_threaded_request(source,"PackedScene",false)==OK:
			waiting[key]=source

func refresh(center:Vector2i)->void:
	cell=center
	retirement.clear()
	for key in active.keys():
		if maxi(absi(key.x-center.x),absi(key.y-center.y))>RETAIN:
			retirement.append(key)
	queue.clear()
	for z in range(-RADIUS,RADIUS+1):
		for x in range(-RADIUS,RADIUS+1):
			var key:=cell+Vector2i(x,z)
			if keys.has(key) and not active.has(key) and not waiting.has(key):
				queue.append(key)
	queue.sort_custom(func(a:Vector2i,b:Vector2i)->bool: return a.distance_squared_to(cell)<b.distance_squared_to(cell))

func clear_sector_owner(node:Node,old:Node)->void:
	if node.owner==old:node.owner=null
	for child in node.get_children():
		if child.owner==old:clear_sector_owner(child,old)

func commit_props()->void:
	if staged.is_empty():return
	var key:Vector2i=staged.keys()[0]
	for k in staged:
		if k.distance_squared_to(cell)<key.distance_squared_to(cell):key=k
	var slice_start:=Time.get_ticks_usec()
	for i in range(4):
		var list:Array=staged[key]
		var next:Node=list.pop_front()
		active[key].add_child(next)
		if tree_wind:tree_wind.apply(next)
		if tree_atlas:tree_atlas.add_lot(next)
		if list.is_empty():
			staged.erase(key)
			break
		if Time.get_ticks_usec()-slice_start>1900:break

func drop(key:Vector2i)->void:
	if staged.has(key):
		for child in staged[key]:child.free()
		staged.erase(key)
	var scene:Node=active[key]
	remove_child(scene)
	scene.queue_free()
	active.erase(key)
	retired+=1

func ready_at(p:Vector3)->bool:
	var key:=tile(p)
	return not keys.has(key) or active.has(key)


func _exit_tree()->void:
	for list in staged.values():
		for child in list:child.free()
	staged.clear()
	for file in waiting.values():
		var status:=ResourceLoader.load_threaded_get_status(file)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS or status==ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(file)
	waiting.clear()
