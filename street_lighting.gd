extends Node3D

const MAX_LIGHTS:=5
const CELL_SIZE:=64.0
const RADIUS:=72.0
# The emitter's position in the unscaled Tevy city-street-lamp GLB.
const EMITTER:=Vector3(0,9.028,2.86)
var cells:Dictionary={}
var slots:Array[SpotLight3D]=[]
var assigned:Dictionary={}
var level:Array[float]=[]
var refresh:=0.0
var is_dark:=false
var initialized:=false
var last_light_restored:=false
var resident_ids:Array[int]=[]
var detailed_shadows:=false
var shadow_slot:=-1
var extra_night:=false
var active_cap:=MAX_LIGHTS
var active_radius:=RADIUS
var beams:Texture2D
var halos:MultiMeshInstance3D
var sites:Array[Vector3]=[]

func initialize(extra:Array=[])->void:
	var rows:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/street-lamps.json"))
	if not rows is Array:return
	rows.append_array(extra)
	for i in rows.size():
		var record:Array=rows[i]
		var height_scale:=float(record[4]) if record.size()>4 else 1.0
		var position:=Vector3(record[0],record[1],record[2])+EMITTER.rotated(Vector3.UP,float(record[3]))*height_scale
		sites.append(position)
		var cell:=cell_at(position)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append([i,position])
	ensure_slots(MAX_LIGHTS)
	initialized=true

func ensure_slots(count:int)->void:
	while slots.size()<count:
		var light:=SpotLight3D.new()
		light.rotation_degrees.x=-90.0
		light.spot_range=26.0
		light.spot_angle=51.0
		light.spot_attenuation=.87
		light.spot_angle_attenuation=1.8
		light.shadow_enabled=false
		light.light_specular=.75
		light.light_energy=.0
		light.visible=false
		add_child(light)
		slots.append(light)
		resident_ids.append(-1)
		level.append(0.0)

func set_night_preview(enabled:bool,profile:int)->void:
	var budget:int=[5,8,12,18][clampi(profile,0,3)] if enabled else MAX_LIGHTS
	if extra_night==enabled and active_cap==budget:return
	extra_night=enabled
	active_cap=budget
	active_radius=[72.0,92.0,110.0,126.0][clampi(profile,0,3)] if enabled else RADIUS
	if beams==null and enabled:beams=soft_texture(64,.72,.68)
	ensure_slots(budget)
	for light:SpotLight3D in slots:
		light.light_projector=beams if enabled else null
		light.distance_fade_enabled=enabled
		light.distance_fade_begin=active_radius-18.0
		light.distance_fade_length=18.0
	if enabled and halos==null:make_halos()
	if halos:halos.visible=enabled and is_dark
	refresh=0.0

func soft_texture(size:int,oval:float,floor_energy:=0.0)->Texture2D:
	var img:=Image.create_empty(size,size,false,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d:=Vector2((x+.5)/size*2.0-1.0,((y+.5)/size*2.0-1.0)/oval).length()
			var opacity:=maxf(0.0,1.0-smoothstep(.06,1.0,d))
			var value:=lerpf(floor_energy,1.0,opacity)
			img.set_pixel(x,y,Color(value,value,value,1.0 if floor_energy>0.0 else opacity))
	return ImageTexture.create_from_image(img)

func make_halos()->void:
	halos=MultiMeshInstance3D.new()
	halos.name="DistantStreetLampHalos"
	halos.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var geo:=QuadMesh.new()
	geo.size=Vector2(.78,.78)
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	ink.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	ink.albedo_texture=soft_texture(32,1.0)
	ink.albedo_color=Color(.99,.81,.54,.58)
	geo.material=ink
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=geo
	instances.instance_count=sites.size()
	for i in sites.size():instances.set_instance_transform(i,Transform3D(Basis.IDENTITY,sites[i]-Vector3.UP*.03))
	halos.multimesh=instances
	halos.visible=false
	add_child(halos)


func cell_at(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/CELL_SIZE),floori(p.z/CELL_SIZE))

func step(dt:float,focus:Vector3,dark:bool)->void:
	if not initialized:return
	refresh-=dt
	if dark!=is_dark:
		is_dark=dark
		if halos:halos.visible=extra_night and is_dark
		refresh=0.0
	if refresh<=0:
		refresh=.14
		assigned.clear()
		if is_dark:
			var candidates:Array=[]
			var cell:=cell_at(focus)
			for j in range(-2,3):
				for i in range(-2,3):
					for row in cells.get(cell+Vector2i(i,j),[]):
						var d:float=focus.distance_squared_to(row[1])
						if d>active_radius*active_radius:continue
						if not last_light_restored and Vector2(row[1].x,row[1].z).distance_squared_to(Vector2(-290.5,433))<25:continue
						candidates.append([row[0],row[1],d-(85.0 if resident_ids.has(row[0]) else 0.0)])
			candidates.sort_custom(func(a:Array,b:Array)->bool: return a[2]<b[2] if a[2]!=b[2] else int(a[0])<int(b[0]))
			for i in mini(candidates.size(),active_cap):
				assigned[candidates[i][0]]=candidates[i][1]
	for i in slots.size():
		var light:=slots[i]
		var id:=resident_ids[i]
		var include:=assigned.has(id)
		level[i]=move_toward(level[i],1.0 if include else 0.0,dt*3.6)
		light.visible=level[i]>.001
		if id<0:continue
		light.light_energy=level[i]*(8.5 if light.position.z < -900 else 10.0)*(1.0 if not extra_night or i<5 else .69)
		if not include and level[i]<=.001:resident_ids[i]=-1
	for id in assigned:
		if resident_ids.has(id):continue
		var next:=resident_ids.find(-1)
		if next<0:break
		var light:=slots[next]
		var p:Vector3=assigned[id]
		light.position=p-Vector3.UP*.09
		var saltwick:=p.x>-376 and p.x< -119 and p.z>296 and p.z<525
		var ironhaven:=p.x>99 and p.x<359 and p.z>349 and p.z<553
		light.light_color=Color("#ffa152") if saltwick else (Color("#ffc371") if ironhaven else (Color("#ffcf8c") if (p.z < -900 or p.x < -410) else Color("#ffddb5")))
		resident_ids[next]=id
	update_shadow_slot(focus)


func update_shadow_slot(focus:Vector3)->void:
	var chosen:=-1
	if detailed_shadows and is_dark:
		var min_gap:=19.0*19.0
		for i in slots.size():
			if resident_ids[i]<0 or level[i]<.72:continue
			var p:=slots[i].position-focus
			var score:=Vector2(p.x,p.z).length_squared()
			# A small bias keeps the existing caster across near ties.
			if i==shadow_slot:score-=44.0
			if score<min_gap:
				min_gap=score
				chosen=i
	if chosen==shadow_slot:return
	if shadow_slot>=0:slots[shadow_slot].shadow_enabled=false
	shadow_slot=chosen
	if shadow_slot>=0:
		var light:=slots[shadow_slot]
		light.shadow_bias=.055
		light.shadow_normal_bias=.55
		light.shadow_blur=1.0
		light.shadow_enabled=true
