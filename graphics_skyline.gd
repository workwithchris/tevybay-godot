extends Node3D
## Only the 250–460 m band. Render-only, independent of terrain collision streaming.
const LIMIT:=6
const NEAR:=245.0
const FAR:=465.0
var stream:Node3D
var sites:Dictionary={}
var visible_tiles:Dictionary={}
var enabled:=false
var pending_tile:=Vector2i.ZERO
var pending:=""
var interval:=0.0

func bind(host:Node3D)->void:
	stream=host
	var payload:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics-skyline.json"))
	if not payload is Dictionary:return
	for key:String in payload:
		var a:=key.split("_")
		if a.size()==2:sites[Vector2i(int(a[0]),int(a[1]))]=key

func configure(on:bool)->void:
	enabled=on
	if not on:
		for key:Vector2i in visible_tiles.keys():retire(key)

func retire(key:Vector2i)->void:
	if not visible_tiles.has(key):return
	var tile_node:Node3D=visible_tiles[key]
	tile_node.hide()
	tile_node.queue_free()
	visible_tiles.erase(key)

func eligible(key:Vector2i,p:Vector2,held:bool)->bool:
	if stream.active.has(key):return false
	var distance:float=(Vector2(key)*100.0+Vector2(50,50)).distance_to(p)
	return distance>=NEAR-(17.0 if held else 0.0) and distance<=FAR+(16.0 if held else 0.0)

func step(focus:Vector3,dt:float)->void:
	if not enabled and pending.is_empty():return
	var p:=Vector2(focus.x,focus.z)
	# Hand off as soon as the real sector mounts. Hysteresis only applies to
	# the outer distance limits, never to overlapping terrain.
	for key:Vector2i in visible_tiles.keys():
		if not eligible(key,p,true):retire(key)
	if not pending.is_empty():
		var status:=ResourceLoader.load_threaded_get_status(pending)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var resource:=ResourceLoader.load_threaded_get(pending) as PackedScene
			if enabled and resource and eligible(pending_tile,p,false) and visible_tiles.size()<LIMIT:
				var distant:=resource.instantiate()
				add_child(distant)
				visible_tiles[pending_tile]=distant
		pending=""
	if not enabled or visible_tiles.size()>=LIMIT:return
	interval-=dt
	if interval>0.0:return
	interval=.30
	var best:=Vector2i.ZERO
	var best_dist:=INF
	for key:Vector2i in sites:
		if visible_tiles.has(key) or not eligible(key,p,false):continue
		var d:float=(Vector2(key)*100.0+Vector2(50,50)).distance_squared_to(p)
		if d<best_dist:
			best_dist=d
			best=key
	if best_dist==INF:return
	var address:="res://world/skyline/"+String(sites[best])+".scn"
	if ResourceLoader.load_threaded_request(address,"PackedScene",false)==OK:
		pending_tile=best
		pending=address
