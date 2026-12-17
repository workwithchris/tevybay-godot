extends SceneTree
## Offline, deterministic sampling of baked GRASS triangles; never raycast in play.
const SITES:=["0_-2","0_-1","0_0","-1_-12","-1_-11","-1_-8","-5_1","-5_2","-3_3","-3_4","2_3","7_-5","7_-4"]
const MAX_TUFTS:=480
func _initialize()->void:run.call_deferred()

func run()->void:
	var all:Dictionary={}
	var total:=0
	var variants:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
	for key:String in SITES:
		var path:="res://world/city_sectors/"+key+".scn"
		if not variants.has(key) or not ResourceLoader.exists(path):path="res://world/sectors/"+key+".scn"
		if not ResourceLoader.exists(path):continue
		var scene:Node3D=load(path).instantiate()
		var land:=scene.get_node_or_null("Terrain") as MeshInstance3D
		if is_instance_valid(land):
			var row:=sample(scene,land,key)
			if not row.is_empty():
				all[key]=row
				total+=row.size()
		scene.free()
	var file:=FileAccess.open("res://data/graphics-groundcover.json",FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(all)+"\n")
	print("GROUND COVER DATA: ",total," sites in ",all.size()," surveyed sectors")
	quit(0 if file and total>0 else 2)

func sample(scene:Node3D,land:MeshInstance3D,key:String)->Array:
	var triangles:Array[PackedVector3Array]=[]
	var cumulative:=PackedFloat64Array()
	var total:=0.0
	for surface in land.mesh.get_surface_count():
		var m:=land.mesh.surface_get_material(surface) as StandardMaterial3D
		if not m or not m.albedo_texture or not "meadow-ground" in m.albedo_texture.resource_path:continue
		var array:=land.mesh.surface_get_arrays(surface)
		var positions:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
		var indices:Variant=array[Mesh.ARRAY_INDEX]
		var indexed:bool=indices!=null and not indices.is_empty()
		var count:int=indices.size() if indexed else positions.size()
		for i in range(0,count-2,3):
			var tri:=PackedVector3Array()
			for j in 3:
				tri.append(land.transform*positions[indices[i+j] if indexed else i+j])
			var normal:Vector3=(tri[1]-tri[0]).cross(tri[2]-tri[0])
			var area:=absf(normal.y)*.5
			if area<.025 or absf(normal.normalized().y)<.76:continue
			total+=area
			cumulative.append(total)
			triangles.append(tri)
	if total<=0:return []
	var blocks:Array[AABB]=[]
	for site:Node3D in scene.get_children():
		if not site is Node3D or site is MeshInstance3D or site is StaticBody3D:continue
		for body:Node in site.get_children():
			if not body is StaticBody3D:continue
			for collider:Node in body.get_children():
				if collider is CollisionShape3D and collider.shape is BoxShape3D:
					var size:Vector3=collider.shape.size
					if size.x>.5 and size.z>.5:
						var bounds:AABB=(site.transform*body.transform*collider.transform)*AABB(-size*.5,size)
						blocks.append(bounds.grow(.26))
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(key)^42731
	var count:=mini(MAX_TUFTS,ceili(total*.39))
	var rows:Array=[]
	var patches:=FastNoiseLite.new()
	patches.seed=int(rng.seed)%2147483647
	patches.frequency=.093
	for i in count*5:
		var t:=triangles[mini(cumulative.bsearch(rng.randf()*total),triangles.size()-1)]
		var u:=rng.randf()
		var v:=rng.randf()
		if u+v>1.0:
			u=1.0-u
			v=1.0-v
		var p:=t[0]+(t[1]-t[0])*u+(t[2]-t[0])*v
		if scene.position.y+p.y<.29 or minf(minf(p.x,p.z),minf(100.0-p.x,100.0-p.z))<.32:continue
		if rng.randf()>.33+maxf(0.0,patches.get_noise_2d(p.x,p.z))*.72:continue
		var blocked:=false
		for b:AABB in blocks:
			if p.x>b.position.x and p.x<b.end.x and p.z>b.position.z and p.z<b.end.z:
				blocked=true
				break
		if blocked:continue
		rows.append([snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001),rng.randi_range(0,255),rng.randi_range(64,126),1 if rng.randf()<.14 else 0])
		if rows.size()>=count:break
	return rows
