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

func initialize(extra:Array=[])->void:
	var rows:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/street-lamps.json"))
	if not rows is Array:return
	rows.append_array(extra)
	for i in rows.size():
		var record:Array=rows[i]
		var height_scale:=float(record[4]) if record.size()>4 else 1.0
		var position:=Vector3(record[0],record[1],record[2])+EMITTER.rotated(Vector3.UP,float(record[3]))*height_scale
		var cell:=cell_at(position)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append([i,position])
	for i in MAX_LIGHTS:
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
	initialized=true

func cell_at(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/CELL_SIZE),floori(p.z/CELL_SIZE))

func step(dt:float,focus:Vector3,dark:bool)->void:
	if not initialized:return
	refresh-=dt
	if dark!=is_dark:
		is_dark=dark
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
						if d>RADIUS*RADIUS:continue
						if not last_light_restored and Vector2(row[1].x,row[1].z).distance_squared_to(Vector2(-290.5,433))<25:continue
						candidates.append([row[0],row[1],d-(85.0 if resident_ids.has(row[0]) else 0.0)])
			candidates.sort_custom(func(a:Array,b:Array)->bool: return a[2]<b[2] if a[2]!=b[2] else int(a[0])<int(b[0]))
			for i in mini(candidates.size(),MAX_LIGHTS):
				assigned[candidates[i][0]]=candidates[i][1]
	for i in slots.size():
		var light:=slots[i]
		var id:=resident_ids[i]
		var include:=assigned.has(id)
		level[i]=move_toward(level[i],1.0 if include else 0.0,dt*3.6)
		light.visible=level[i]>.001
		if id<0:continue
		light.light_energy=level[i]*(8.5 if light.position.z < -900 else 10.0)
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
