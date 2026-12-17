extends RefCounted
## Shared small-scale detail survives HD swaps without replacing the Tevy atlas or UV1.
const SETTINGS:=["detail_enabled","detail_albedo","detail_normal","detail_blend_mode","detail_uv_layer","uv2_triplanar","uv2_triplanar_sharpness","uv2_scale"]
var maps:Dictionary={}
var original:Dictionary={}

func apply_to(material:StandardMaterial3D,kind:String,scale:float)->bool:
	if material==null or material.detail_enabled or material.ao_on_uv2 or material.emission_on_uv2:return false
	if material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:return false
	if not maps.has(kind):
		var color:=load("res://assets/material-detail/"+kind+"-detail.png") as Texture2D
		var bump:=load("res://assets/material-detail/"+kind+"-normal.png") as Texture2D
		if color==null or bump==null:return false
		maps[kind]=[color,bump]
	var previous:Array=[]
	for property:String in SETTINGS:previous.append(material.get(property))
	original[material]=previous
	material.detail_albedo=maps[kind][0]
	material.detail_normal=maps[kind][1]
	material.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	material.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	material.uv2_triplanar=true
	material.uv2_triplanar_sharpness=4.0
	material.uv2_scale=Vector3.ONE*scale
	material.detail_enabled=true
	return true

func forget(material:StandardMaterial3D)->void:
	original.erase(material)

func restore()->void:
	for material:StandardMaterial3D in original:
		for i in SETTINGS.size():material.set(SETTINGS[i],original[material][i])
	original.clear()
