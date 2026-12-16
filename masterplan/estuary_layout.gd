extends RefCounted

# Surveyed against preview/Tevy-Bay-Region.png in image-space; one point is 4.1 m.
const SCALE:=4.1
const ORIGIN:=Vector2(423,434)
const MAIN:=[Vector2(147,328),Vector2(137,302),Vector2(156,270),Vector2(188,246),Vector2(207,212),Vector2(258,184),Vector2(321,163),Vector2(353,179),Vector2(397,180),Vector2(446,177),Vector2(505,156),Vector2(553,170),Vector2(606,182),Vector2(639,195),Vector2(668,219),Vector2(694,258),Vector2(710,302),Vector2(700,348),Vector2(712,379),Vector2(699,410),Vector2(708,450),Vector2(699,492),Vector2(679,526),Vector2(640,544),Vector2(607,536),Vector2(572,520),Vector2(536,500),Vector2(518,477),Vector2(519,451),Vector2(537,423),Vector2(528,405),Vector2(508,386),Vector2(476,373),Vector2(466,361),Vector2(445,367),Vector2(419,355),Vector2(402,371),Vector2(393,398),Vector2(392,427),Vector2(378,440),Vector2(363,464),Vector2(342,485),Vector2(323,509),Vector2(303,526),Vector2(269,548),Vector2(239,548),Vector2(215,561),Vector2(180,560),Vector2(150,546),Vector2(131,524),Vector2(137,494),Vector2(155,468),Vector2(153,441),Vector2(141,406),Vector2(134,371)]
const PALM:=[Vector2(263,625),Vector2(274,609),Vector2(300,596),Vector2(323,582),Vector2(357,575),Vector2(393,577),Vector2(433,577),Vector2(464,582),Vector2(490,597),Vector2(508,619),Vector2(503,637),Vector2(474,645),Vector2(443,640),Vector2(416,627),Vector2(383,624),Vector2(350,631),Vector2(321,647),Vector2(290,653),Vector2(273,644)]
const LIGHTHOUSE:=[Vector2(548,660),Vector2(562,638),Vector2(581,626),Vector2(605,636),Vector2(624,653),Vector2(620,665),Vector2(598,680),Vector2(571,674)]
# Low, branching tidal channels. The upstream crossing is a separate bridge deck.
const CHANNELS:=[
	[Vector2(435,374),Vector2(432,350),Vector2(451,329),Vector2(434,301),Vector2(421,278),Vector2(421,251),Vector2(430,224),Vector2(422,199),Vector2(407,177)],
	[Vector2(431,349),Vector2(411,333),Vector2(388,329),Vector2(370,308)],
	[Vector2(448,344),Vector2(472,337),Vector2(496,319),Vector2(504,296)],
	[Vector2(432,365),Vector2(408,358),Vector2(387,366),Vector2(373,382)]
]
const PLACES:=[
	["Civic",Vector2(291,389),22.0,"res://assets/world/town-hall.glb"],
	["Sunport",Vector2(308,453),5.0,"res://assets/boathouse.glb"],
	["South Bay",Vector2(181,521),3.0,"res://assets/world/village-house.glb"],
	["Crestview",Vector2(219,322),34.0,"res://assets/world/village-house.glb"],
	["Basantapur",Vector2(305,285),44.0,"res://assets/heritage/hanuman-dhoka.glb"],
	["Pinecrest",Vector2(373,247),28.0,"res://assets/world/workshop-building.glb"],
	["North Ridge",Vector2(273,217),75.0,""],
	["Airfield",Vector2(628,291),23.0,"res://assets/world/aircraft-hangar.glb"],
	["Saltwick",Vector2(550,380),8.0,"res://assets/world/abandoned-warehouse.glb"],
	["Ironhaven",Vector2(604,478),5.0,"res://assets/world/factory-hall.glb"],
	["Palm",Vector2(365,604),4.0,"res://assets/world/village-house.glb"],
	["Lighthouse",Vector2(584,654),10.0,"res://assets/lighthouse.glb"]
]
# Points are (reference x, reference y, road elevation in metres).
const ROADS:=[
	["Basin road",8.0,[
		Vector3(176,519,3),Vector3(212,494,5),Vector3(248,450,11),Vector3(274,409,18),Vector3(283,378,22),Vector3(286,345,29),Vector3(300,318,37),Vector3(329,285,41),Vector3(355,267,36),Vector3(388,252,22),Vector3(407,248,15),Vector3(419,248,13),Vector3(435,249,13),Vector3(458,258,16),Vector3(499,271,20),Vector3(531,300,21),Vector3(561,338,16),Vector3(582,377,10),Vector3(594,419,7),Vector3(597,452,5),Vector3(585,474,5),Vector3(613,500,4)]],
	["Civic harbour street",7.0,[Vector3(283,378,22),Vector3(301,394,20),Vector3(318,412,15),Vector3(325,433,8),Vector3(316,456,5),Vector3(294,479,3),Vector3(267,493,3),Vector3(242,510,3),Vector3(212,522,3)]],
	["Sunport ferry approach",7.2,[Vector3(325,433,8),Vector3(339,443,5.2),Vector3(352,451,2.6),Vector3(362,452.7,2.0)]],
	["Market return",6.0,[Vector3(274,409,18),Vector3(297,418,15),Vector3(300,439,8),Vector3(288,460,5),Vector3(267,473,4),Vector3(248,490,4),Vector3(242,510,3)]],
	["Crestview lane",5.5,[Vector3(283,378,22),Vector3(256,354,28),Vector3(229,340,32),Vector3(212,320,37),Vector3(222,299,44),Vector3(237,280,51)]],
	["Heritage access",5.5,[Vector3(329,285,41),Vector3(310,292,44),Vector3(290,287,47)]],
	["Pinecrest climb",6.0,[Vector3(388,252,22),Vector3(383,239,28),Vector3(366,231,37),Vector3(351,231,43),Vector3(332,224,50),Vector3(314,214,57),Vector3(295,222,62),Vector3(276,217,67),Vector3(266,225,68)]],
	["Airfield turnoff",6.0,[Vector3(499,271,20),Vector3(540,267,22),Vector3(572,269,23),Vector3(599,282,23)]],
	["Saltwick road",5.5,[Vector3(582,377,10),Vector3(565,384,8),Vector3(544,386,7),Vector3(532,404,5)]],
	["Ironhaven yard loop",6.0,[Vector3(597,452,5),Vector3(623,455,5),Vector3(647,466,5),Vector3(654,488,4),Vector3(638,509,4),Vector3(613,500,4)]],
	["Palm village lane",5.5,[Vector3(293,622,3),Vector3(320,605,4),Vector3(346,594,5),Vector3(378,591,6),Vector3(412,593,5),Vector3(450,601,4),Vector3(466,619,3)]],
	["Palm ferry access",6.4,[Vector3(385,581,2.0),Vector3(385,586,3.6),Vector3(378,591,6.0)]],	["Civic climb",2.6,[Vector3(286,385,22),Vector3(291,398,19.5),Vector3(299,411,15.6),Vector3(307,427,10),Vector3(316,443,6),Vector3(327,452,3.6)]],
	["Palm beach path",2.4,[Vector3(399,592,5.6),Vector3(400,604,4.2),Vector3(400,617,3.0)]],
	["South Bay walk",2.6,[Vector3(212,522,3),Vector3(200,527,2.6),Vector3(188,526,2.4),Vector3(176,519,3)]],
	["Lighthouse walk",2.2,[Vector3(583,642,2.4),Vector3(586,647,5.4),Vector3(584,651,8.4)]],
]
const FOOTPATHS:=["Civic climb","Palm beach path","South Bay walk","Lighthouse walk"]
# Level ground: centre (reference px), flat radius (px), elevation (m).
const PADS:=[
	["Civic square",Vector2(285,383),4.2,22.0],
	["Sunport ferry court",Vector2(362.6,453.2),4.6,2.0],
	["Palm ferry court",Vector2(385,581),4.0,2.0],
	["Palm turning circle",Vector2(360,592.5),3.6,5.4],
	["Crestview turning circle",Vector2(237,280),3.4,51.0],
	["Basantapur court",Vector2(290,287),3.8,47.0],
	["North Ridge lookout",Vector2(266,225),3.4,68.0],
	["Saltwick turnaround",Vector2(532,404),4.0,5.0],
	["South Bay parking",Vector2(210,516),3.0,3.0],
]
# Ferry berths: shoreline point and seaward normal, both in reference px space.
const BERTHS:=[
	["Sunport",Vector2(367.2,457.1),Vector2(.762,.648)],
	["Palm",Vector2(385,576.6),Vector2(0,-1)],
]
const FERRY:=[Vector2(380,468),Vector2(392,489),Vector2(399,506),Vector2(414,536),Vector2(407,555),Vector2(385,567)]
const FREIGHT:=[Vector2(711,598),Vector2(650,580),Vector2(600,563),Vector2(555,542),Vector2(543,512),Vector2(554,491)]

# Fixed shore-side reservations, separate from the traversable water guides.
const LANDINGS:=[
	["Sunport ferry",Vector2(360,451),Vector2(380,468),18.0],
	["Sunport public pier",Vector2(347,479),Vector2(365,494),7.0],
	["Sunport outer quay",Vector2(312,518),Vector2(328,529),8.0],
	["Palm ferry",Vector2(385,585),Vector2(385,566),18.0],
	["Palm village pier",Vector2(476,634),Vector2(483,648),7.0],
	["Lighthouse sheltered landing",Vector2(583,642),Vector2(579,623),6.0],
	["Ironhaven freight quay",Vector2(546,485),Vector2(530,503),14.0]
]
const BLOCKS:=[
	[Vector2(282,390),"res://assets/mixed-tenant-block.glb",.73,.2],
	[Vector2(293,406),"res://assets/corner-shop-block.glb",.82,-.38],
	[Vector2(306,394),"res://assets/mixed-tenant-block.glb",.74,-.55],
	[Vector2(270,400),"res://assets/world/village-house.glb",1.1,.5],
	[Vector2(281,442),"res://assets/world/village-house.glb",1.0,.15],
	[Vector2(315,437),"res://assets/world/warehouse.glb",1.0,1.04],
	[Vector2(301,467),"res://assets/world/workshop-building.glb",1.0,.73],
	[Vector2(325,455),"res://assets/boathouse.glb",1.0,.44],
	[Vector2(331,603),"res://assets/world/village-house.glb",1.15,-.8],
	[Vector2(345,607),"res://assets/village-shop.glb",1.1,.3],
	[Vector2(400,601),"res://assets/world/village-house.glb",1.12,.4],
	[Vector2(427,605),"res://assets/world/village-house.glb",1.16,-.6],
	[Vector2(564,471),"res://assets/tower-crane.glb",.72,1.4],
	[Vector2(584,489),"res://assets/world/warehouse.glb",.92,.8],
	[Vector2(627,499),"res://assets/world/warehouse.glb",1.07,-.7],
]

static var _smooth:Array=[]

## ROADS with each carriageway resampled as a centripetal Catmull-Rom curve through
## its surveyed points (every point, junctions included, stays on the curve).
## Footpaths keep their straight legs. Rows are cached, so find() works on them.
static func roads()->Array:
	if not _smooth.is_empty():return _smooth
	for row in ROADS:
		if row[0] in FOOTPATHS:
			_smooth.append(row)
			continue
		_smooth.append([row[0],row[1],curve(row[2])])
	return _smooth

static func curve(points:Array)->Array:
	if points.size()<3:return points
	var px:Array[Vector3]=[]
	for p:Vector3 in points:px.append(Vector3(p.x,p.y,p.z/SCALE))
	var out:=[]
	for i in range(px.size()-1):
		var p1:=px[i]
		var p2:=px[i+1]
		var p0:=px[i-1] if i>0 else p1*2.0-p2
		var p3:=px[i+2] if i+2<px.size() else p2*2.0-p1
		var t1:=pow(maxf(p0.distance_to(p1),.001),.5)
		var t2:=t1+pow(maxf(p1.distance_to(p2),.001),.5)
		var t3:=t2+pow(maxf(p2.distance_to(p3),.001),.5)
		var steps:=maxi(1,ceili(Vector2(p1.x,p1.y).distance_to(Vector2(p2.x,p2.y))*SCALE/5.0))
		for k in steps:
			var t:=lerpf(t1,t2,float(k)/steps)
			var a1:=p0*((t1-t)/t1)+p1*(t/t1)
			var a2:=p1*((t2-t)/(t2-t1))+p2*((t-t1)/(t2-t1))
			var a3:=p2*((t3-t)/(t3-t2))+p3*((t-t2)/(t3-t2))
			var b1:=a1*((t2-t)/t2)+a2*(t/t2)
			var b2:=a2*((t3-t)/(t3-t1))+a3*((t-t1)/(t3-t1))
			var c:=b1*((t2-t)/(t2-t1))+b2*((t-t1)/(t2-t1))
			out.append(Vector3(c.x,c.y,c.z*SCALE))
	out.append(points[points.size()-1])
	return out
