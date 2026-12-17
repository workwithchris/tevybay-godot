extends SceneTree
## Original 32³ graded colour transforms. PNG source strips are laid out as
## B slices left-to-right, R horizontally within each slice, G vertically.
const SIZE:=32
const GRADES:={
	"day":[1.04,.10,Vector3(-.012,.002,.022),Vector3(.025,.011,-.014)],
	"dusk":[1.065,.11,Vector3(-.026,.008,.050),Vector3(.066,.026,-.036)],
	"night":[.91,.09,Vector3(-.018,.004,.040),Vector3(.023,.009,-.015)],
	"storm":[.87,.045,Vector3(-.025,.012,.033),Vector3(.012,.003,.009)],
}

func _initialize()->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/grade"))
	var status:=OK
	for key:String in GRADES:
		var look:Array=GRADES[key]
		var strip:=Image.create_empty(SIZE*SIZE,SIZE,false,Image.FORMAT_RGBA8)
		for b in SIZE:
			for g in SIZE:
				for r in SIZE:
					var node:=Vector3(r,g,b)/float(SIZE-1)
					var luma:=node.dot(Vector3(.2126,.7152,.0722))
					var edge:=4.0*luma*(1.0-luma)
					var shade:Vector3=look[2]
					var high:Vector3=look[3]
					var graded:=Vector3.ONE*luma+(node-Vector3.ONE*luma)*float(look[0])
					graded+=(node-Vector3.ONE*.5)*edge*float(look[1])
					graded+=shade*edge*(1.0-luma)+high*edge*luma
					var pixel:=Color(clampf(graded.x,0.0,1.0),clampf(graded.y,0.0,1.0),clampf(graded.z,0.0,1.0))
					strip.set_pixel(b*SIZE+r,g,pixel)
		var base:="res://assets/grade/tevy_"+key
		var made:=strip.save_png(base+".png")
		if made!=OK:status=made
		print("GRADE LUT ",key," ",SIZE,"³")
	quit(status)
