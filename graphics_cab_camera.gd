extends RefCounted
## The family sedan has an authored seat and separate windshield. Other cars
## keep both existing chase views until their individual interiors are fitted.
var world:Node3D
var enabled:=false
var mounted:CharacterBody3D
var shield:MeshInstance3D
var original_material:Material
var drop_glass:ShaderMaterial
var original_near:=.05
var sway:=0.0
var drift:=0.0
var last_speed:=0.0
var clock:=0.0

func bind(host:Node3D)->void:
	world=host

func configure(on:bool)->void:
	enabled=on
	if not on:close()

func supported()->bool:
	return enabled and world.entered and is_instance_valid(world.sedan) and String(world.sedan.get_meta("vehicle_id",""))=="sunport-sedan"

func open()->bool:
	if not supported():return false
	var win:=world.sedan.find_child("glass_windshield",true,false) as MeshInstance3D
	if not win:return false
	mounted=world.sedan
	shield=win
	original_material=shield.material_override
	if drop_glass==null:
		drop_glass=ShaderMaterial.new()
		drop_glass.shader=preload("res://graphics_cab_glass.gdshader")
	shield.material_override=drop_glass
	world.cam_orbit=0.0
	original_near=world.camera.near
	world.camera.near=.035
	last_speed=world.speed
	sway=0.0
	drift=0.0
	return true

func close()->void:
	if not is_instance_valid(mounted):return
	if is_instance_valid(shield):shield.material_override=original_material
	world.camera.near=original_near
	world.cam_orbit=0.0
	shield=null
	mounted=null
	original_material=null

func step(dt:float)->bool:
	if not is_instance_valid(mounted):return false
	if not supported() or mounted!=world.sedan:
		close()
		return false
	clock=fposmod(clock+dt,180.0)
	var basis:=mounted.global_basis.orthonormalized()
	var yaw:=clampf(float(world.cam_orbit),-.55,.55)
	var pace:=absf(float(world.speed))
	var acceleration:=clampf((float(world.speed)-last_speed)/maxf(dt,.001),-11.0,11.0)
	last_speed=world.speed
	drift=lerpf(drift,clampf(acceleration*.0035,-.034,.032),minf(dt*9.0,1.0))
	sway=lerpf(sway,clampf(float(world.steering)*pace*.004,-.038,.038),minf(dt*8.0,1.0))
	var road_texture:=sin(clock*19.0)*smoothstep(4.0,19.0,pace)*.005
	var eye:=Vector3(.365+sway,1.238+road_texture,-.48-drift)
	var look:Vector3=(basis.z*cos(yaw)-basis.x*sin(yaw)-basis.y*.079).normalized()
	var camera:Camera3D=world.camera
	camera.global_position=mounted.global_transform*eye
	camera.look_at(camera.global_position+look,basis.y)
	camera.fov=lerpf(camera.fov,69.0+smoothstep(11.0,25.0,pace)*2.2,minf(dt*7.0,1.0))
	drop_glass.set_shader_parameter("wetness",world.weather.wet)
	drop_glass.set_shader_parameter("rain_time",clock)
	drop_glass.set_shader_parameter("moving",smoothstep(0.0,14.0,pace))
	return true
