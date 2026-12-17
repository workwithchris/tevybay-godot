extends RefCounted
## Shared lightweight celestial clock. Visual phase labels stay separate from mission night flags.
const PHASES:=[6.02,12.0,17.85,22.5]
const PHASE_NAMES:=["DAWN","DAY","DUSK","NIGHT"]
var active:=false
var hour:=12.0
var settled_tick:=-1.0
var cloud_travel:=Vector2.ZERO
var clouds_pending:=0.0

func set_hour(at:float)->void:
	hour=fposmod(at,24.0)

func next_phase()->void:
	for instant:float in PHASES:
		if instant>hour+.025:
			set_hour(instant)
			return
	set_hour(PHASES[0])

func advance(seconds:float,wind:float)->void:
	if not active:return
	var step:=maxf(seconds,0.0)
	set_hour(hour+step/60.0)
	clouds_pending+=step
	if clouds_pending>=2.0:
		cloud_travel+=Vector2(.0072,.0039)*clouds_pending*lerpf(.65,2.2,wind)
		clouds_pending=0.0

func altitude() -> float:
	return sin((hour-5.9)*TAU/24.0)*.87-.046

func darkness() -> float:
	return 1.0-smoothstep(-.24,.15,altitude())

func day_heading() -> Vector3:
	return _orbit(hour)

func moon_heading() -> Vector3:
	return _orbit(fposmod(hour+12.0,24.0)).rotated(Vector3.UP,.24)

func _orbit(at:float)->Vector3:
	# At dawn the light is east; at dusk it's west. The latitude leans the orbit south.
	var theta:=(at-5.9)*TAU/24.0
	return Vector3(cos(theta),sin(theta)*.87-.046,sin(theta)*.41+.15).normalized()

func label()->String:
	var m:=floori(hour*60.0)
	var phase:="NIGHT"
	if hour>=4.6 and hour<7.15:phase="DAWN"
	elif hour>=7.15 and hour<16.7:phase="DAY"
	elif hour>=16.7 and hour<19.7:phase="DUSK"
	return "%02d:%02d   /   %s" % [m/60,m%60,phase]
