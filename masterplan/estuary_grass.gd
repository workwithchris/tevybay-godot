extends Node3D
## Camera-following GPU grass: a dense near field and a sparser far field of blade
## clumps, placed on the baked terrain grid and kept off everything that is not meadow.

const Layout:=preload("res://masterplan/estuary_layout.gd")
const Blockout:=preload("res://masterplan/estuary_blockout.gd")
const SHADER:=preload("res://masterplan/estuary_grass.gdshader")
## Fine mask texels per terrain grid cell (one cell is 4.1 m, so 2 m texels).
const FINE:=2

var game:Node3D
var layers:Array[ShaderMaterial]=[]
var tiles:Array=[]
var map_min:=Vector2.ZERO
var map_size:=Vector2.ZERO
var mask:Image
var water:ShaderMaterial

func setup(owner_scene:Node3D)->void:
	game=owner_scene
	var terrain:Node3D=game.terrain
	var n:Vector2i=terrain.grid_size
	if n.x<2:return
	var cell:=Layout.SCALE
	map_min=(Blockout.MIN-Layout.ORIGIN)*cell-Vector2.ONE*cell*.5
	map_size=Vector2(n)*cell
	var height:=Image.create_from_data(n.x,n.y,false,Image.FORMAT_RF,terrain.heights.to_byte_array())
	mask=coarse_mask(terrain,n)
	mask.resize(n.x*FINE,n.y*FINE,Image.INTERPOLATE_BILINEAR)
	carve(game.town)
	var quality:String=game.art.quality if game.art else "high"
	var height_tex:=ImageTexture.create_from_image(height)
	var mask_tex:=ImageTexture.create_from_image(mask)
	# spacing, inner, outer, blades per clump, blade width, scale, tile size
	var rings:=[[.25,0.0,36.0,7,.034,1.0,6.0],[.75,30.0,140.0,5,.075,1.2,24.0]]
	if quality=="high":rings=[[.28,0.0,32.0,6,.036,1.0,5.6],[.84,27.0,120.0,4,.08,1.2,25.2]]
	elif quality=="medium":rings=[[.4,0.0,28.0,5,.045,1.05,6.0],[1.2,24.0,90.0,3,.1,1.25,24.0]]
	for ring in rings:
		var material:=ShaderMaterial.new()
		material.shader=SHADER
		material.set_shader_parameter("height_map",height_tex)
		material.set_shader_parameter("mask_map",mask_tex)
		material.set_shader_parameter("map_min",map_min)
		material.set_shader_parameter("map_size",map_size)
		material.set_shader_parameter("spacing",ring[0])
		material.set_shader_parameter("inner",ring[1])
		material.set_shader_parameter("outer",ring[2])
		material.set_shader_parameter("blade_scale",ring[5])
		layers.append(material)
		# One shared tile of instances; tiles are culled against the view on their own.
		var tile:=float(ring[6])
		var per:=roundi(tile/float(ring[0]))
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=clump(int(ring[3]),float(ring[4]),layers.size()==1,float(ring[0])*.55)
		multi.instance_count=per*per
		for i in per:
			for j in per:
				multi.set_instance_transform(i*per+j,Transform3D(Basis.IDENTITY,Vector3(i*ring[0],0,j*ring[0])))
		multi.custom_aabb=AABB(Vector3(-1,-30,-1),Vector3(tile+2,260,tile+2))
		var count:=ceili(float(ring[2])*2.0/tile)+1
		var nodes:Array[MultiMeshInstance3D]=[]
		for k in count*count:
			var view:=MultiMeshInstance3D.new()
			view.multimesh=multi
			view.material_override=material
			view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (quality=="ultra" and layers.size()==1) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			view.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			add_child(view)
			nodes.append(view)
		tiles.append([nodes,tile,count,float(ring[1])])
	print("  grass: %d layers, %s quality" % [layers.size(),quality])
	# The sea reads its depth from the same terrain grid.
	water=ShaderMaterial.new()
	water.shader=preload("res://masterplan/estuary_water.gdshader")
	water.set_shader_parameter("height_map",height_tex)
	water.set_shader_parameter("map_min",map_min)
	water.set_shader_parameter("map_size",map_size)
	if game.sea_view:game.sea_view.material_override=water

## Cover from the terrain build, thinned on steep ground; green carries blade height.
func coarse_mask(terrain:Node3D,n:Vector2i)->Image:
	var image:=Image.create(n.x,n.y,false,Image.FORMAT_RG8)
	var h:PackedFloat32Array=terrain.heights
	for z in n.y:
		for x in n.x:
			var i:=z*n.x+x
			var y:=h[i]
			var dx:=h[mini(i+1,i-x+n.x-1)]-h[maxi(i-1,i-x)]
			var dz:=h[mini(i+n.x,h.size()-1)]-h[maxi(i-n.x,0)]
			var slope:=Vector2(dx,dz).length()/(2.0*Layout.SCALE)
			var cover:float=terrain.grass_cover[i]*(1.0-smoothstep(.85,1.3,slope))
			var lush:=1.0-smoothstep(55.0,120.0,y)*.6
			image.set_pixel(x,z,Color(cover,lush,0))
	return image

func texel(p:Vector2)->Vector2:
	return (p-map_min)/map_size*Vector2(mask.get_size())-Vector2(.5,.5)

func clear_disc(center:Vector2,radius:float)->void:
	clear_capsule(center,center,radius)

## Zero the mask within `radius` metres of segment a-b.
func clear_capsule(a:Vector2,b:Vector2,radius:float)->void:
	var size:=mask.get_size()
	var lo:=texel(a.min(b)-Vector2.ONE*radius).floor()
	var hi:=texel(a.max(b)+Vector2.ONE*radius).ceil()
	var step:=map_size/Vector2(size)
	for z in range(maxi(0,int(lo.y)),mini(size.y,int(hi.y)+1)):
		for x in range(maxi(0,int(lo.x)),mini(size.x,int(hi.x)+1)):
			var p:=map_min+(Vector2(x,z)+Vector2(.5,.5))*step
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<radius:
				var c:=mask.get_pixel(x,z)
				mask.set_pixel(x,z,Color(0,c.g,0))

func clear_polygon(poly:PackedVector2Array,grow:float)->void:
	var lo:=poly[0]
	var hi:=poly[0]
	for p in poly:
		lo=lo.min(p)
		hi=hi.max(p)
	var centre:=(lo+hi)*.5
	var grown:=PackedVector2Array()
	for p in poly:grown.append(p+(p-centre).normalized()*grow)
	var size:=mask.get_size()
	var a:=texel(lo-Vector2.ONE*grow).floor()
	var b:=texel(hi+Vector2.ONE*grow).ceil()
	var step:=map_size/Vector2(size)
	for z in range(maxi(0,int(a.y)),mini(size.y,int(b.y)+1)):
		for x in range(maxi(0,int(a.x)),mini(size.x,int(b.x)+1)):
			var p:=map_min+(Vector2(x,z)+Vector2(.5,.5))*step
			if Geometry2D.is_point_in_polygon(p,grown):
				var c:=mask.get_pixel(x,z)
				mask.set_pixel(x,z,Color(0,c.g,0))

## Roads with their verges or pavements, courts, buildings and their yards, Food Row.
func carve(town:Node3D)->void:
	for road in Layout.roads():
		var verge:=2.9 if road[0] in town.TOWN_STREETS else 2.6
		if road[0] in Layout.FOOTPATHS:verge=.6
		var points:Array=town.world_points(road)
		for i in range(points.size()-1):clear_capsule(points[i],points[i+1],float(road[1])*.5+verge)
	for pad in Layout.PADS:clear_disc(town.w(pad[1]),float(pad[2])*Layout.SCALE+2.5)
	for poly:PackedVector2Array in town.footprints:clear_polygon(poly,2.0)
	for row in town.yards:
		if row[0] in town.OUTER or row[0] in town.PALM:continue
		clear_polygon(town.footprint(row[1],row[2],town.measure(row[0]),1.0,2.6),.5)
	var walk:Array=town.FOOD_ROW_WALK.map(town.w)
	for i in range(walk.size()-1):clear_capsule(walk[i],walk[i+1],9.5)
	clear_disc(town.w(town.SQUARE),Layout.SCALE*6.0)

## Curved, tapering blades around a clump centre; UV.y runs root to tip.
func clump(blades:int,width:float,segmented:bool,spread:float)->ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=7
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels:=3 if segmented else 2
	for b in blades:
		var base:=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*spread
		var facing:=rng.randf()*TAU
		var lean:=Vector2.from_angle(facing+rng.randf_range(-.6,.6))*rng.randf_range(.08,.2)
		var tall:=rng.randf_range(.32,.55)
		var across:=Vector2.from_angle(facing+PI*.5)
		var normal:=Vector3(cos(facing),.0,sin(facing))
		var rows:Array=[]
		for l in levels+1:
			var t:=float(l)/levels
			var centre:=base+lean*t*t
			var w:=width*(1.0-t)*(1.0 if l<levels else 0.0)
			rows.append([Vector3(centre.x-across.x*w*.5,tall*t,centre.y-across.y*w*.5),Vector3(centre.x+across.x*w*.5,tall*t,centre.y+across.y*w*.5),t])
		for l in levels:
			var r0:Array=rows[l]
			var r1:Array=rows[l+1]
			for v:Array in [[r0[0],r0[2]],[r0[1],r0[2]],[r1[0],r1[2]],[r0[1],r0[2]],[r1[1],r1[2]],[r1[0],r1[2]]]:
				tool.set_normal(normal)
				tool.set_uv(Vector2(0,v[1]))
				tool.add_vertex(v[0])
	return tool.commit()

func _process(_dt:float)->void:
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	var at:=camera.global_position
	var wet:=0.0
	if game.art and game.art.road_material:
		var value:Variant=game.art.road_material.get_shader_parameter("wet")
		if value!=null:wet=float(value)
	if water:water.set_shader_parameter("wet",wet)
	for material in layers:
		material.set_shader_parameter("center",at)
		material.set_shader_parameter("wet",wet)
	for set in tiles:
		var size:float=set[1]
		var count:int=set[2]
		var base:=Vector2(floorf(at.x/size),floorf(at.z/size))*size-Vector2.ONE*size*(count/2)
		var k:=0
		for i in count:
			for j in count:
				var view:MultiMeshInstance3D=set[0][k]
				var corner:=base+Vector2(i,j)*size
				# Tiles wholly inside the inner ring of the far field stay hidden.
				var near_edge:=Vector2(clampf(at.x,corner.x,corner.x+size),clampf(at.z,corner.y,corner.y+size)).distance_to(Vector2(at.x,at.z))
				var far_corner:=maxf(Vector2(corner.x,corner.y).distance_to(Vector2(at.x,at.z)),Vector2(corner.x+size,corner.y+size).distance_to(Vector2(at.x,at.z)))
				view.visible=far_corner>set[3] and near_edge<size*count*.5
				view.position=Vector3(corner.x,0,corner.y)
				k+=1
