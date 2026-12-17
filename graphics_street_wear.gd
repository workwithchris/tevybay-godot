extends Node3D
const RECEIVER_LAYER:=1 << 12
var game:Node3D
var sectors:Dictionary={}
var mounted:Dictionary={}
var textures:Dictionary={}
var orm_maps:Dictionary={}
var normals:Dictionary={}
var age:=0.0
var limit:=56
var radius:=58.0
var enabled:=false

func setup(host:Node3D)->void:
	game=host
	var decoded:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics-street-wear.json"))
	if decoded is Dictionary:sectors=decoded

func apply_profile(active:bool,preset:int)->void:
	if enabled==active and not active:return
	enabled=active
	limit=96 if preset==3 else 64
	radius=78.0 if preset==3 else 64.0
	if not enabled:
		for decal:Decal in mounted.values():decal.queue_free()
		mounted.clear()

func update_near(focus:Vector3,dt:float)->void:
	if not enabled:return
	age+=dt
	if age<.24:return
	age=0.0
	var home:=Vector2(focus.x,focus.z)
	var sector:Vector2i=game.stream.tile(focus)
	var options:Array=[]
	for z in range(-1,2):
		for x in range(-1,2):
			var key:=sector+Vector2i(x,z)
			var found:Array=sectors.get("%d_%d" % [key.x,key.y],[])
			for i in found.size():
				var row:Array=found[i]
				var at:=Vector2(row[1],row[2])
				var d:=home.distance_squared_to(at)
				if d<radius*radius:
					options.append(["%d_%d_%d" % [key.x,key.y,i],row,d])
	options.sort_custom(func(a:Array,b:Array)->bool:return a[2]<b[2])
	var desired:Dictionary={}
	var mounts:=0
	for entry:Array in options.slice(0,limit):
		var id:String=entry[0]
		var row:Array=entry[1]
		desired[id]=true
		if mounted.has(id) or mounts>=10:continue
		var place:=Vector2(row[1],row[2])
		if not game.stream.ready_at(Vector3(place.x,0.0,place.y)) or game.water_at(place):continue
		var height:float=game.floor_ray(place)
		if not is_finite(height):continue
		var material_key:=int(row[0])
		if not textures.has(material_key):
			textures[material_key]=load("res://assets/decals/wear_%02d.png" % material_key) as Texture2D
		if not textures[material_key]:continue
		var decal:=Decal.new()
		decal.size=Vector3(row[4],.42,row[5])
		decal.texture_albedo=textures[material_key]
		if material_key in [0,1,2,6,7,8,9]:
			if not orm_maps.has(material_key):orm_maps[material_key]=load("res://assets/decals/wear_%02d_orm.png" % material_key)
			decal.texture_orm=orm_maps[material_key]
		if material_key in [8,9]:
			if not normals.has(material_key):normals[material_key]=load("res://assets/decals/wear_%02d_normal.png" % material_key)
			decal.texture_normal=normals[material_key]
		decal.albedo_mix=.70
		decal.normal_fade=.45
		decal.upper_fade=.25
		decal.lower_fade=.28
		decal.cull_mask=RECEIVER_LAYER
		decal.distance_fade_enabled=true
		decal.distance_fade_begin=radius-14.
		decal.distance_fade_length=14.0
		decal.rotation.y=row[3]
		add_child(decal)
		decal.global_position=Vector3(place.x,height+.03,place.y)
		mounted[id]=decal
		mounts+=1
	for id:String in mounted.keys():
		if not desired.has(id):
			mounted[id].queue_free()
			mounted.erase(id)
