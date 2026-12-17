extends RefCounted
## Native colour correction: four small state LUTs, no compositor pass.
## Kept opt-in on Cinematic while the 1080p first-streaming budget is open.
var camera:Camera3D
var env:Environment
var settings:CameraAttributesPractical
var source:CameraAttributes
var tables:Dictionary={}
var current:=""
var active:=false

func bind(cam:Camera3D,environment:Environment)->void:
	camera=cam
	env=environment
	source=cam.attributes

func configure(enabled:bool)->void:
	active=enabled
	if not is_instance_valid(camera):return
	if not active:
		if settings!=null and camera.attributes==settings:camera.attributes=source
		if not current.is_empty():env.adjustment_color_correction=null
		current=""
		return
	if settings==null:
		settings=CameraAttributesPractical.new()
		settings.auto_exposure_enabled=true
		settings.auto_exposure_scale=.48
		settings.auto_exposure_speed=.62
		settings.auto_exposure_min_sensitivity=85.0
		settings.auto_exposure_max_sensitivity=950.0
		camera.attributes=settings
	elif camera.attributes!=settings:
		camera.attributes=settings
	# One source of chroma and contrast on this opt-in path.
	env.adjustment_saturation=1.0
	env.adjustment_contrast=1.0

func update(weather:Node3D)->void:
	if not active or settings==null:return
	var night:float=smoothstep(0.0,1.0,float(weather.night_blend))
	var damp:float=weather.wet
	var expected:="day"
	if weather.index==2 or damp>(.55 if current=="storm" else .68):
		expected="storm"
	elif night>(.76 if current=="night" else .83):
		expected="night"
	elif night>(.10 if current=="dusk" else .15):
		expected="dusk"
	var floor_iso:=lerpf(85.0,135.0,night)
	var ceiling_iso:=lerpf(950.0,385.0,night)
	settings.auto_exposure_min_sensitivity=snappedf(floor_iso,4.0)
	settings.auto_exposure_max_sensitivity=snappedf(ceiling_iso,4.0)
	settings.auto_exposure_scale=snappedf(lerpf(.48,.32,night),.01)
	if expected==current:return
	if not tables.has(expected):
		tables[expected]=read_strip(expected)
	if tables[expected]:
		env.adjustment_color_correction=tables[expected]
		current=expected


func read_strip(key:String)->Texture3D:
	var path:="res://assets/grade/tevy_"+key+".png"
	var strip:Image
	if ResourceLoader.exists(path) and DisplayServer.get_name()!="headless":
		var source_texture:=load(path) as Texture2D
		if source_texture:strip=source_texture.get_image()
	if strip==null or strip.is_empty():strip=Image.load_from_file(path)
	if strip==null or strip.get_width()!=1024 or strip.get_height()!=32:return null
	var slices:Array[Image]=[]
	for b in 32:
		var slice:=strip.get_region(Rect2i(b*32,0,32,32))
		slice.convert(Image.FORMAT_RGBA8)
		slices.append(slice)
	var lut:=ImageTexture3D.new()
	return lut if lut.create(Image.FORMAT_RGBA8,32,32,32,false,slices)==OK else null
