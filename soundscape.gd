extends Node

var idle:AudioStreamPlayer
var load_motor:AudioStreamPlayer
var foot:AudioStreamPlayer
var surf:AudioStreamPlayer
var doors:AudioStreamPlayer
var step_clock:=0.0
var boat_mode:=false

func _ready()->void:
	idle=loop_player("motor-road-idle")
	load_motor=loop_player("motor-road-load")
	surf=loop_player("coast")
	foot=AudioStreamPlayer.new()
	add_child(foot)
	doors=AudioStreamPlayer.new()
	doors.stream=load("res://sound_assets/door.mp3")
	doors.volume_db=-12
	add_child(doors)

func loop_player(slug:String)->AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	add_child(p)
	set_loop(p,slug)
	return p

func set_loop(p:AudioStreamPlayer,slug:String)->void:
	p.stop()
	p.stream=load("res://sound_assets/"+slug+".mp3")
	if p.stream is AudioStreamMP3:p.stream.loop=true
	p.volume_db=-65
	p.play()

func toggle_door()->void:
	doors.play()

func tick(dt:float,ground_speed:float,motor_speed:float,driving:bool,sailing:bool,on_sand:bool,near_shore:float,accelerating:bool)->void:
	if boat_mode!=sailing and (sailing or driving):
		boat_mode=sailing
		set_loop(idle,"motor-boat-idle" if sailing else "motor-road-idle")
		set_loop(load_motor,"motor-boat-load" if sailing else "motor-road-load")
	var meter:=clampf(absf(motor_speed)/18.0,0.0,1.0)
	var throttle:=clampf(meter*.7+(0.30 if accelerating else 0.0),0,1)
	var turning_motor:=driving or sailing
	idle.volume_db=lerpf(idle.volume_db, -18-throttle*13 if turning_motor else -70, minf(1,dt*7))
	load_motor.volume_db=lerpf(load_motor.volume_db, -45+25*throttle if turning_motor else -70, minf(1,dt*7))
	idle.pitch_scale=.86+meter*.58
	load_motor.pitch_scale=.83+meter*.72
	surf.volume_db=lerpf(surf.volume_db,-65+43*near_shore,minf(1,dt*1.9))
	if ground_speed>.7 and not turning_motor:
		step_clock-=dt
		if step_clock<=0:
			step_clock=clampf(.68-ground_speed*.052,.25,.5)
			foot.stream=load("res://sound_assets/foot-sand.mp3" if on_sand else "res://sound_assets/foot-asphalt.mp3")
			foot.volume_db=-23+minf(6.0,ground_speed)
			foot.pitch_scale=randf_range(.93,1.09)
			foot.play()
	else:
		step_clock=minf(step_clock,.15)
