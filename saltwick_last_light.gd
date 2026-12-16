extends RefCounted

const LABELS := [
	"Read the landing notice",
	"Read the Market Street duty board",
	"Restore the West Headland beacon",
	"Return to the landing and sign the log",
	"Read the signed landing log",
]
const NOTES := [
	"Last ferry cleared. The main lamp went dark. Read the keeper's next entry on Market Street.",
	"The storm cracked the lens. The keeper left a spare at the West Headland signal post.",
	"The new lamp catches. Follow the service path and sign the landing log.",
	"Beacon restored. Your name sits beneath the last ferry crew.",
]
const DISTRICTS := [0,1,2,0,0]
var data:Dictionary={}
var path:=""
var stage:=0

func configure(save_path:String)->void:
	data=JSON.parse_string(FileAccess.get_file_as_string("res://data/saltwick-last-light-native.json"))
	path=save_path
	var saved:=ConfigFile.new()
	if saved.load(path)==OK:stage=clampi(int(saved.get_value("saltwick","last_light",0)),0,4)

func point()->Vector2:
	var target:Array=data.stops[DISTRICTS[stage]]
	return Vector2(target[0],target[1])

func nearby(pos:Vector3)->bool:
	return Vector2(pos.x,pos.z).distance_squared_to(point())<3.5*3.5

func interact(pos:Vector3)->String:
	if not nearby(pos):return ""
	if stage==4:return NOTES[3]
	var next:=stage+1
	var file:=ConfigFile.new()
	file.set_value("saltwick","last_light",next)
	if file.save(path)!=OK:return "Could not save the Saltwick log"
	stage=next
	return NOTES[next-1]
