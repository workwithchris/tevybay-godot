extends Node3D
## Surveyed local probes. No global capture or per-frame cubemap updates.
const CAP:=2
const LOAD_M:=56.0
const KEEP_M:=88.0
var world:Node3D
var sites:Array=[]
var mounted:Dictionary={}
var redo:Dictionary={}
var stage_clock:=0.0
var active:=false
var sdfgi_trial:=false
var captures:=0

func setup(host:Node3D)->void:
	world=host
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics-probes.json"))
	if data is Array:sites=data

func configure(local:bool,sdfgi:bool)->void:
	active=local
	sdfgi_trial=sdfgi
	var env:Environment=world.world_env
	env.sdfgi_enabled=sdfgi
	if sdfgi:
		env.sdfgi_cascades=4
		env.sdfgi_min_cell_size=.26
		env.sdfgi_use_occlusion=true
		env.sdfgi_read_sky_light=true
		env.sdfgi_bounce_feedback=.45
		env.sdfgi_energy=.82
	if not active:
		for item:ReflectionProbe in mounted.values():item.queue_free()
		mounted.clear()
		redo.clear()

func step(focus:Vector3,dt:float)->void:
	if not active and not sdfgi_trial:return
	stage_clock+=dt
	if stage_clock<.60:return
	stage_clock=0.0
	if sdfgi_trial:mark_moving_meshes()
	if not active:return
	var here:=Vector2(focus.x,focus.z)
	var signature:int=int(world.weather.index)*2+int(world.weather.night)
	for name:String in mounted.keys():
		var probe:ReflectionProbe=mounted[name]
		if Vector2(probe.position.x,probe.position.z).distance_squared_to(here)>KEEP_M*KEEP_M:
			probe.queue_free()
			mounted.erase(name)
			redo.erase(name)
	# Cubemap capture can wait until the car slows rather than hitching a turn.
	if world.entered and absf(world.speed)>5.8:return
	for name:String in mounted.keys():
		if redo[name]==signature:continue
		var recapture:ReflectionProbe=mounted[name]
		recapture.position.y+=.004 if captures%2==0 else -.004
		redo[name]=signature
		captures+=1
		return
	if mounted.size()>=CAP:return
	var best:Array=[]
	var nearest:=LOAD_M*LOAD_M
	for spec:Array in sites:
		if mounted.has(spec[0]):continue
		var p:=Vector2(spec[1],spec[2])
		var distance:=here.distance_squared_to(p)
		if distance<nearest and world.stream.ready_at(Vector3(p.x,0,p.y)):
			nearest=distance
			best=spec
	if best.is_empty():return
	var y:float=world.floor_ray(Vector2(best[1],best[2]))
	if not is_finite(y):return
	var capture:=ReflectionProbe.new()
	capture.name="LocalReflect_"+String(best[0]).replace(" ","_")
	capture.size=Vector3(best[3],best[4],best[5])
	capture.origin_offset=Vector3(0.0,-minf(6.0,float(best[4])*.29),0.0)
	capture.box_projection=true
	capture.enable_shadows=false
	capture.update_mode=ReflectionProbe.UPDATE_ONCE
	capture.ambient_mode=ReflectionProbe.AMBIENT_ENVIRONMENT
	capture.max_distance=92.0
	capture.intensity=.76
	capture.position=Vector3(best[1],y+float(best[4])*.26,best[2])
	add_child(capture)
	mounted[best[0]]=capture
	redo[best[0]]=signature
	captures+=1

func mark_moving_meshes()->void:
	var actors:Array=[world.player,world.harbour_boat,world.courier_boat,world.ferry,world.flight,world.traffic,world.people,world.mobility_bikes,world.mobility_plane,world.mobility_water]
	actors.append_array(world.land_vehicles)
	for actor:Node in actors:
		if not is_instance_valid(actor):continue
		for element:Node in actor.find_children("*","MeshInstance3D",true,false):
			if element.gi_mode!=GeometryInstance3D.GI_MODE_DYNAMIC:element.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
