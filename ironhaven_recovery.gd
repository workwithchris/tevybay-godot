extends RefCounted
const ARRIVAL := Vector2(204.92,412.01)
const FREIGHT := Vector2(227,424)
const HANDOVER := Vector2(222,378)
const PAYOUT := 145
const LABELS := ["Read the freight recovery order", "Collect the relay crate from the freight yard", "Bring the crate to the harbour handover", "Freight recovery complete"]
var stage:=0
var path:=""

func configure(file:String)->void:
	path=file
	var save:=ConfigFile.new()
	if save.load(path)==OK:stage=clampi(int(save.get_value("ironhaven","freight_recovery",0)),0,3)

func point()->Vector2:
	return [ARRIVAL,FREIGHT,HANDOVER,HANDOVER][stage]

func nearby(pos:Vector3)->bool:
	return Vector2(pos.x,pos.z).distance_squared_to(point())<=3.1*3.1

func earned()->int:
	return PAYOUT if stage==3 else 0

func interact(pos:Vector3)->String:
	if not nearby(pos):return ""
	if stage==3:return "Freight recovery already logged"
	var save:=ConfigFile.new()
	save.set_value("ironhaven","freight_recovery",stage+1)
	if save.save(path)!=OK:return "Could not save the freight recovery"
	stage+=1
	return ["","Order accepted. Bring the sealed relay crate back to the harbour.","Relay crate collected. Return to the harbour handover.","Relay crate secured at the harbour. +$145"][stage]
