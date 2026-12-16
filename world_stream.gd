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

func configure(manifest:Dictionary) -> void:
	var opts:=OS.get_cmdline_user_args()
	var city_edits:Dictionary={}
	if not ("--city-original" in opts) and FileAccess.file_exists("res://data/city-redesign-baked.json"):
		var read:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
		if read is Dictionary:city_edits=read
	if not ("--city-original" in opts) and not ("--classic-graphics" in opts) and RenderingServer.get_current_rendering_method()=="mobile":
		for kind in ["plaza","grass","sand"]:
			var path:="res://world/%s.tres" % kind
			var base:=load(path) as StandardMaterial3D
			var coast:=ShaderMaterial.new()
			coast.shader=preload("res://sunport_shore.gdshader")
			coast.set_shader_parameter("original_albedo",base.albedo_texture)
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
				mount(key,load(keys[key]),true)
			if staged.has(key):
				for child in staged[key]:
					active[key].add_child(child)
				staged.erase(key)
	refresh(tile(p))

func mount(key:Vector2i,resource:PackedScene,immediate:=false)->void:
	if not resource:return
	var start:=Time.get_ticks_usec()
	var scene:=resource.instantiate()
	# Override only the coastal terrain surfaces; the original collision and road paint stay intact.
	if ((key.y==0 and key.x>=-1 and key.x<=1) or (key.y==-1 and key.x in [0,1])) and not shore_mats.is_empty():
		var ground:=scene.get_node_or_null("Terrain") as MeshInstance3D
		if ground:
			for i in ground.mesh.get_surface_count():
				var source:=ground.mesh.surface_get_material(i)
				if source and shore_mats.has(source.resource_path):
					ground.set_surface_override_material(i,shore_mats[source.resource_path])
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
	good_count+=1
	peak=maxi(peak,active.size())
	var ms:=float(Time.get_ticks_usec()-start)/1000.0
	if ms>mount_peak_ms:
		mount_peak_ms=ms
		mount_peak_sector=key
	if ms>25.0 and "--render-evidence" in OS.get_cmdline_user_args():
		print("STREAM ATTACH %.1f ms at %s" % [ms,key])

func update(focus:Vector3)->void:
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
