extends RefCounted
## Numeric ids 0–2 are deliberately unchanged for existing saved settings.
const SCALES:=[.70,.85,1.0,.67,.59,.67]
const LABELS:=["70%","85%","100% Native","FSR 2 Quality","FSR 2 Balanced","MetalFX Temporal"]

static func options()->Array[int]:
	var valid:Array[int]=[0,1,2]
	if RenderingServer.get_current_rendering_method()!="forward_plus":return valid
	var device:=RenderingServer.get_rendering_device()
	if device==null:return valid
	valid.append_array([3,4])
	if RenderingServer.get_current_rendering_driver_name()!="metal":return valid
	if not ClassDB.class_has_integer_constant("Viewport","SCALING_3D_MODE_METALFX_TEMPORAL"):return valid
	if not ClassDB.class_has_integer_constant("RenderingDevice","LIMIT_METALFX_TEMPORAL_SCALER_MIN_SCALE"):return valid
	var lower:=ClassDB.class_get_integer_constant("RenderingDevice","LIMIT_METALFX_TEMPORAL_SCALER_MIN_SCALE")
	var upper:=ClassDB.class_get_integer_constant("RenderingDevice","LIMIT_METALFX_TEMPORAL_SCALER_MAX_SCALE")
	var minimum:=float(device.limit_get(lower))/1000000.0
	var maximum:=float(device.limit_get(upper))/1000000.0
	if minimum>0.0 and minimum<=SCALES[5] and maximum>=SCALES[5]:valid.append(5)
	return valid

static func supported(choice:int,valid:Array[int])->int:
	if valid.has(choice):return choice
	if choice>=3 and choice<=5:return 3 if valid.has(3) else 0
	return 2

static func apply(view:Viewport,choice:int,profile:int)->void:
	var mode:=Viewport.SCALING_3D_MODE_BILINEAR
	if choice in [3,4]:mode=Viewport.SCALING_3D_MODE_FSR2
	elif choice==5:mode=ClassDB.class_get_integer_constant("Viewport","SCALING_3D_MODE_METALFX_TEMPORAL")
	if choice>=3:
		view.use_taa=false
		view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode=mode
	view.scaling_3d_scale=SCALES[choice]
	# Godot automatically adds log2(scale); a second override oversharpens.
	view.texture_mipmap_bias=0.0
	apply_aa(view,profile)

static func apply_aa(view:Viewport,profile:int)->void:
	var temporal:=view.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2
	if ClassDB.class_has_integer_constant("Viewport","SCALING_3D_MODE_METALFX_TEMPORAL"):
		temporal=temporal or view.scaling_3d_mode==ClassDB.class_get_integer_constant("Viewport","SCALING_3D_MODE_METALFX_TEMPORAL")
	view.use_taa=not temporal and profile>=2 and RenderingServer.get_current_rendering_method()=="forward_plus"
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED if temporal or view.use_taa else Viewport.SCREEN_SPACE_AA_FXAA
