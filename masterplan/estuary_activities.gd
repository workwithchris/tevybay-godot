extends Node3D
## Step 4: where every activity lives on the estuary map, and where an arrival or
## save written against the old geography lands now. Positions are reference px.

const Layout:=preload("res://masterplan/estuary_layout.gd")

## id, title, start (ref px), what the board says.
const SITES:=[
	["north-coast-run","North Coast Run",Vector2(612,468),"Dispatch · Ironhaven freight yard"],
	["pinecrest-descent","Pinecrest Descent",Vector2(266,225),"Start board · North Ridge lookout, finish in Pinecrest"],
	["pinecrest-garage","Pinecrest Garage",Vector2(375,253),"Service bay · Pinecrest"],
	["saltwick-last-light","Last Light",Vector2(540,392),"Saltwick · walk from the landing"],
	["ironhaven-freight-recovery","Freight Recovery",Vector2(560,486),"Ironhaven freight quay"],
	["basantapur-boat-arrival","Basantapur Arrival",Vector2(362,300),"Marsh landing · walk up to the temples"],
]
## Old site keys (activity/key) mapped to a safe, dry, drivable arrival.
const LEGACY:={
	"north-coast-run/start":Vector2(612,468),
	"north-coast-run/pickup":Vector2(614,472),
	"north-coast-run/quarry":Vector2(599,282),
	"north-coast-run/pine":Vector2(388,252),
	"north-coast-run/transfer":Vector2(532,404),
	"north-coast-run/choose":Vector2(532,404),
	"north-coast-run/deliver":Vector2(584,651),
	"north-coast-run/garage":Vector2(375,253),
	"north-coast-run/boat_board":Vector2(546,485),
	"north-coast-run/boat_cross":Vector2(560,560),
	"north-coast-run/boat_arrive":Vector2(583,642),
	"north-coast-run/helicopter_board":Vector2(615,290),
	"pinecrest-descent/grid":Vector2(266,225),
	"pinecrest-descent/start":Vector2(266,225),
	"saltwick/last_light":Vector2(540,392),
	"ironhaven/recovery":Vector2(560,486),
	"basantapur/arrival":Vector2(362,300),
}

var game:Node3D

func setup(owner_scene:Node3D)->void:
	game=owner_scene
	for row in SITES:boards(row)
	var wet:=[]
	for key:String in LEGACY:
		if key.ends_with("_cross"):continue
		if float(game.terrain.ground(LEGACY[key]))<.25:wet.append(key)
	print("  activities: %d sites, %d legacy arrivals, wet: %s" % [SITES.size(),LEGACY.size(),wet])

func world(p:Vector2)->Vector2:
	return (p-Layout.ORIGIN)*Layout.SCALE

## Where an old arrival key lands now: dry ground, on the floor ray. Unknown keys go to Civic.
func arrival(key:String)->Vector3:
	var ref:Vector2=LEGACY.get(key,Vector2(284,380))
	var at:=world(ref)
	return Vector3(at.x,float(game.height_at(at.x,at.y))+.4,at.y)

func site(id:String)->Dictionary:
	for row in SITES:
		if row[0]==id:
			var at:=world(row[2])
			return {"id":id,"name":row[1],"position":Vector3(at.x,float(game.height_at(at.x,at.y)),at.y)}
	return {}

## A post-mounted board at each activity start, readable from the road.
func boards(row:Array)->void:
	var at:=world(row[2])
	var y:float=game.terrain.ground(row[2])
	var post:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=Vector3(.18,3.2,.18)
	post.mesh=mesh
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("#1d3b4a")
	paint.roughness=.6
	post.material_override=paint
	post.position=Vector3(at.x,y+1.6,at.y)
	add_child(post)
	var tag:=Label3D.new()
	tag.text=row[1]+"\n"+row[3]
	tag.billboard=BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.pixel_size=.011
	tag.font_size=48
	tag.outline_size=12
	tag.modulate=Color("#fff3d9")
	tag.outline_modulate=Color("#1d3b4a")
	tag.position=Vector3(at.x,y+4.0,at.y)
	tag.visibility_range_end=180.0
	add_child(tag)
