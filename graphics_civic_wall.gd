extends RefCounted
## Restricted to the surveyed west-facing replacement storefront, no curb receiver overlap.
const LAYER:=1<<13
const TRIMS:=preload("res://civic_frontage_pilot.gd")
const PATCHES:=[[Vector3(77.67,.19,-137.52),Vector3(2.95,.53,.43)],
	[Vector3(77.67,.17,-134.42),Vector3(2.75,.53,.39)]]
var mounts:Array[Decal]=[]
var mounted_site:WeakRef
var receivers:Array[Array]=[]

func configure(sector:Node3D,on:bool,staged:Array=[])->void:
	if not on:
		for decal:Decal in mounts:
			if is_instance_valid(decal):
				decal.hide()
				decal.queue_free()
		mounts.clear()
		mounted_site=null
		for pair:Array in receivers:
			var element:MeshInstance3D=pair[0].get_ref()
			if is_instance_valid(element):element.layers=pair[1]
		receivers.clear()
		return
	var site:=sector.get_node_or_null(TRIMS.LOT) as Node3D
	if not site:
		for entry:Node3D in staged:
			if entry.name==TRIMS.LOT:
				site=entry
				break
	if not site or site.get_child_count()==0:return
	var front:Node3D=site.get_child(0)
	if front.scene_file_path!=TRIMS.REPLACEMENT:return
	if mounted_site and mounted_site.get_ref()==site and not mounts.is_empty():return
	if not mounts.is_empty() or not receivers.is_empty():configure(sector,false)
	mounted_site=weakref(site)
	var atlas:=load("res://assets/decals/civic-wall-wear.png") as Texture2D
	if not atlas:return
	for node:MeshInstance3D in front.find_children("*","MeshInstance3D",true,false):
		receivers.append([weakref(node),node.layers])
		node.layers|=LAYER
	var local:= (sector.transform*site.transform).affine_inverse()
	for patch:Array in PATCHES:
		var decal:=Decal.new()
		decal.name="ShopfrontBaseWash"
		decal.size=patch[1]
		decal.cull_mask=LAYER
		decal.albedo_mix=.59
		decal.normal_fade=.55
		decal.upper_fade=.16
		decal.lower_fade=.17
		decal.distance_fade_enabled=true
		decal.distance_fade_begin=29.0
		decal.distance_fade_length=12.0
		decal.texture_albedo=atlas
		# Point decal -Y into the east-facing interior of this west wall.
		decal.transform=local*Transform3D(Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,PI*.5),patch[0])
		site.add_child(decal)
		mounts.append(decal)
