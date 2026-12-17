extends SceneTree
## Offline preview: actual Tevy silhouettes with imported UVs, grouped by source
## material and paired with the baked ground so the far buildings never float.
const CENTER_RANGE:=Rect2i(-2,-5,5,5)
const MAX_DRAW_GROUPS:=12
const MAX_TRIANGLES:=12000
const FAMILIES:=[
	"office-tower","apartment-block","public-housing-slab","mixed-tenant-block",
	"corner-shop-block","town-hall","hotel-building","harbour-office",
	"police-station","fire-station","karaoke-building","pencil-building",
	"parking-garage","warehouse","supermarket-shell",
]
func _initialize()->void:run.call_deferred()

func run()->void:
	var edits:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/city-redesign-baked.json"))
	var output:Dictionary={}
	for x in range(CENTER_RANGE.position.x,CENTER_RANGE.end.x):
		for z in range(CENTER_RANGE.position.y,CENTER_RANGE.end.y):
			var key:="%d_%d" % [x,z]
			var filename:="res://world/city_sectors/"+key+".scn"
			if not edits.has(key) or not ResourceLoader.exists(filename):filename="res://world/sectors/"+key+".scn"
			if not ResourceLoader.exists(filename):continue
			var scene:Node3D=load(filename).instantiate()
			root.add_child(scene)
			var row:=bake(scene,key)
			if not row.is_empty():output[key]=row
			scene.free()
	var file:=FileAccess.open("res://data/graphics-skyline.json",FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(output,"\t")+"\n")
	print("SKYLINE BAKE ",output.size()," nonempty sectors ",JSON.stringify(output))
	quit(0 if file and not output.is_empty() else 2)

func bake(source:Node3D,key:String)->Array:
	var groups:Dictionary={}
	var terrain:=source.get_node_or_null("Terrain") as MeshInstance3D
	if not terrain or not terrain.mesh:return []
	var building_count:=0
	var tris:=0
	var local:=source.global_transform.affine_inverse()
	for lot:Node in source.get_children():
		if not lot is Node3D or lot.get_child_count()==0 or lot is StaticBody3D:continue
		var model:Node=lot.get_child(0)
		var family:=model.scene_file_path.get_file().get_basename()
		if family not in FAMILIES:continue
		var meshes:Array[Node]=model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:meshes.append(model)
		var lot_triangles:=0
		var lot_materials:Dictionary={}
		var accepted:Array=[]
		for part:MeshInstance3D in meshes:
			if not part.mesh or not part.visible or not part.is_visible_in_tree():continue
			for i in part.mesh.get_surface_count():
				var mat:=part.get_active_material(i) as StandardMaterial3D
				if not mat or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
				var arr:=part.mesh.surface_get_arrays(i)
				var idx:Variant=arr[Mesh.ARRAY_INDEX]
				var count:int=(idx.size() if idx!=null and not idx.is_empty() else arr[Mesh.ARRAY_VERTEX].size())/3
				lot_triangles+=count
				if not groups.has(mat):lot_materials[mat]=true
				accepted.append([part,i,mat])
		if accepted.is_empty() or tris+lot_triangles>MAX_TRIANGLES or groups.size()+lot_materials.size()>MAX_DRAW_GROUPS:continue
		for row:Array in accepted:
			var part:MeshInstance3D=row[0]
			var i:int=row[1]
			var mat:StandardMaterial3D=row[2]
			if not groups.has(mat):
				var painter:=SurfaceTool.new()
				painter.begin(Mesh.PRIMITIVE_TRIANGLES)
				var cheap:=mat.duplicate() as StandardMaterial3D
				cheap.normal_enabled=false
				cheap.emission_enabled=false
				cheap.metallic=0.0
				cheap.roughness=maxf(mat.roughness,.65)
				cheap.ao_enabled=false
				cheap.detail_enabled=false
				painter.set_material(cheap)
				groups[mat]=painter
			groups[mat].append_from(part.mesh,i,local*part.global_transform)
		tris+=lot_triangles
		building_count+=1
	if groups.is_empty():return []
	var combined:=ArrayMesh.new()
	for painter:SurfaceTool in groups.values():painter.commit(combined)
	var far_root:=Node3D.new()
	far_root.name="Skyline_"+key.replace("-","n")
	far_root.position=source.position
	var skyline:=MeshInstance3D.new()
	skyline.name="Buildings"
	skyline.mesh=combined
	skyline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skyline.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	far_root.add_child(skyline)
	skyline.owner=far_root
	var ground:=MeshInstance3D.new()
	ground.name="Ground"
	ground.mesh=terrain.mesh
	ground.transform=terrain.transform
	ground.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	far_root.add_child(ground)
	ground.owner=far_root
	var packed:=PackedScene.new()
	var okay:=packed.pack(far_root)==OK and ResourceSaver.save(packed,"res://world/skyline/"+key+".scn",ResourceSaver.FLAG_COMPRESS)==OK
	far_root.free()
	return [building_count,tris,combined.get_surface_count(),terrain.mesh.get_surface_count()] if okay else []
