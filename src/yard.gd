extends Node2D

const SIZE := Vector2(3200,2160)
const BOUNDS := Rect2(Vector2.ZERO, SIZE)
const Layouts = preload("res://src/layouts.gd")
const PORT = preload("res://art/port.png")
enum { TRAIN = 6, TANK, PUMP }
const PORT_REGIONS := [Rect2(0,12,1254,241),Rect2(52,640,533,577),Rect2(654,655,553,560)]
const TUG := Rect2(19,268,1206,361)
const GROUND = preload("res://art/quay.png")
const FREIGHT = preload("res://art/freight.png")
const REGIONS := [
	Rect2(16,79,1223,352), Rect2(15,491,1223,344), Rect2(15,900,287,299),
	Rect2(324,898,291,302), Rect2(636,899,294,301), Rect2(946,892,306,312)
]
const CELL := 40
var walls: Array[Rect2] = []
var kind: Array[int] = []
var cover: Array[Rect2] = []
var basins: Array[Rect2] = []
var bridges: Array[Rect2] = []
var layout: Dictionary = {}
var water := Node2D.new()
var freight := Node2D.new()
var details := Node2D.new()
var training := false
const FIRING_LINE := Rect2(1000,834,310,455)
var grid := AStarGrid2D.new()
var stencil := SystemFont.new()
var glow: GradientTexture2D

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sea := ColorRect.new()
	sea.position = Vector2(-1250,-1250)
	sea.size = SIZE+Vector2(2500,2500)
	sea.show_behind_parent = true
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sea.material = ShaderMaterial.new()
	sea.material.shader = preload("res://src/sea.gdshader")
	add_child(sea)
	stencil.font_names = ["Impact","Arial Black","sans-serif"]
	glow = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)
	glow.width = 256
	glow.height = 256
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0,.15,.42,1])
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.65),Color(1,1,1,.25),Color(1,1,1,0)])
	grid.region = Rect2i(0,0,80,54)
	grid.cell_size = Vector2(CELL,CELL)
	grid.offset = grid.cell_size/2
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	water.material = ShaderMaterial.new()
	water.material.shader = preload("res://src/sea.gdshader")
	water.material.set_shader_parameter("dock",true)
	water.draw.connect(_draw_water)
	add_child(water)
	freight.material = ShaderMaterial.new()
	freight.material.shader = preload("res://src/freight.gdshader")
	freight.draw.connect(_draw_freight)
	add_child(freight)
	details.draw.connect(_draw_details)
	add_child(details)
	configure(1)

func obstacle(p: Vector2, size: Vector2, art: int):
	cover.append(Rect2(p,size))
	kind.append(art)

func configure(level: int, practice := false):
	var next := Layouts.for_level(level)
	if not layout.is_empty() and next.name == layout.name and training == practice:
		return
	layout = next
	training = practice
	cover.clear()
	kind.clear()
	basins.clear()
	bridges.clear()
	if training:
		for i in 5:
			for y in [590,1434]:
				obstacle(Vector2(385+i*330,y),Vector2(319,102),i%2)
		for x in [624,1994]:
			for y in [722,1054]:
				obstacle(Vector2(x,y),Vector2(102,319),1)
		for p in [Vector2(844,841),Vector2(844,917),Vector2(929,1240),Vector2(1840,761),Vector2(1840,1297)]:
			obstacle(p,Vector2(76,76),3)
	else:
		for c in layout.containers:
			var size := Vector2(102,319) if c[2] else Vector2(319,102)
			obstacle(Vector2(c[0],c[1]),size,c[3])
		for box in layout.boxes:
			obstacle(Vector2(box[0],box[1]),Vector2(76,76),box[2])
		for p in layout.get("trains",[]):
			obstacle(p,Vector2(590,120),TRAIN)
		for p in layout.get("tanks",[]):
			obstacle(p,Vector2(240,248),TANK)
		for p in layout.get("pumps",[]):
			obstacle(p,Vector2(184,184),PUMP)
		basins.assign(layout.get("basins",[]))
		# Slips are listed left to right within each row.
		for i in range(1,basins.size()):
			var prev := basins[i-1]
			var slip := basins[i]
			if prev.position.y==slip.position.y:
				bridges.append(Rect2(prev.end.x,slip.position.y,slip.position.x-prev.end.x,slip.size.y))
	# Water bars movement but leaves open sightlines across each slip.
	walls.assign(cover)
	walls.append_array(basins)
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var cell := Vector2i(x,y)
			grid.set_point_solid(cell,not open(grid.get_point_position(cell),23))
	queue_redraw()
	for layer in [water,freight,details]:
		layer.queue_redraw()

func map_color(index: int) -> Color:
	var id := kind[index]
	if id < 2:
		return Color("26363c").lerp(layout.paint[id],.39)
	if id == TRAIN:
		return Color("a57a42")
	return Color("546970") if id >= TANK else Color("374950")

func open(p: Vector2, radius: float) -> bool:
	if not BOUNDS.grow(-radius).has_point(p):
		return false
	for wall in walls:
		if wall.grow(radius).has_point(p):
			return false
	return true

func move_body(p: Vector2, delta: Vector2, radius: float) -> Vector2:
	# Resolve each axis separately so a dash slides along cover.
	var margin := Vector2.ONE * radius
	var q := (p+delta).clamp(margin,SIZE-margin)
	for r in walls:
		if not r.grow(radius+1).has_point(q):
			continue
		if p.y > r.position.y-radius and p.y < r.end.y+radius:
			if p.x <= r.position.x-radius:
				q.x = minf(q.x,r.position.x-radius)
			elif p.x >= r.end.x+radius:
				q.x = maxf(q.x,r.end.x+radius)
		if q.x > r.position.x-radius and q.x < r.end.x+radius:
			if p.y <= r.position.y-radius:
				q.y = minf(q.y,r.position.y-radius)
			elif p.y >= r.end.y+radius:
				q.y = maxf(q.y,r.end.y+radius)
	return q

func segment_fraction(a: Vector2, b: Vector2, obstacles: Array[Rect2], pad: float, any_hit: bool) -> float:
	var d := b-a
	var inv_x := 1.0/d.x if d.x != 0 else 1.0e12
	var inv_y := 1.0/d.y if d.y != 0 else 1.0e12
	var nearest := 1.0
	for r in obstacles:
		var x0 := (r.position.x-pad-a.x)*inv_x
		var x1 := (r.end.x+pad-a.x)*inv_x
		if minf(x0,x1) > nearest or maxf(x0,x1) < 0:
			continue
		var y0 := (r.position.y-pad-a.y)*inv_y
		var y1 := (r.end.y+pad-a.y)*inv_y
		var entry := maxf(minf(x0,x1),minf(y0,y1))
		if maxf(0,entry) <= minf(nearest,minf(maxf(x0,x1),maxf(y0,y1))):
			if any_hit:
				return 0.0
			nearest = maxf(0,entry)
	return nearest

func clear(a: Vector2, b: Vector2) -> bool:
	return segment_fraction(a,b,cover,0,true) >= 1.0

func walkable(a: Vector2, b: Vector2, pad: float) -> bool:
	return segment_fraction(a,b,walls,pad,true) >= 1.0

func clip(a: Vector2, b: Vector2) -> Vector2:
	return a.lerp(b,segment_fraction(a,b,cover,0,false))

func cell_for(p: Vector2) -> Vector2i:
	var c := Vector2i(p/CELL).clamp(Vector2i.ZERO,grid.region.end-Vector2i.ONE)
	if not grid.is_point_solid(c):
		return c
	var best := c
	var nearest := INF
	for x in range(c.x-2,c.x+3):
		for y in range(c.y-2,c.y+3):
			var other := Vector2i(x,y)
			if grid.is_in_boundsv(other) and not grid.is_point_solid(other):
				var d := grid.get_point_position(other).distance_squared_to(p)
				if d < nearest:
					nearest = d
					best = other
	return best

func waypoint(a: Vector2, b: Vector2, padding := 18.1) -> Vector2:
	if walkable(a,b,padding):
		return b
	var path := grid.get_point_path(cell_for(a),cell_for(b))
	for i in range(mini(path.size()-1,7),-1,-1):
		if walkable(a,path[i],padding):
			return path[i]
	# When touching cover the origin may already be inside the padded ray
	# bounds. Step out to the nearest grid center before smoothing the route.
	return path[0] if path.size() else a

func pool(p: Vector2, radius: float, color: Color):
	draw_texture_rect(glow, Rect2(p-Vector2.ONE*radius, Vector2.ONE*radius*2),false,color)

func stripes(origin: Vector2, width: int, tint: Color):
	for i in range(0,width-15,23):
		var p := origin + Vector2(i,0)
		draw_colored_polygon([p,p+Vector2(11,0),p+Vector2(20,-16),p+Vector2(9,-16)],tint)

func _draw():
	var rng := RandomNumberGenerator.new()
	rng.seed = 58
	# The reinforced quay edge.
	draw_rect(BOUNDS.grow(22),Color("10191f"))
	for x in 4:
		for y in 3:
			draw_set_transform(Vector2(x*800+400,y*720+360),0,Vector2(-1 if x%2 else 1,-1 if y%2 else 1))
			draw_texture_rect(GROUND,Rect2(-400,-360,800,720),false,layout.ground)
	draw_set_transform(Vector2.ZERO)
	var paint := Color(.94,.77,.42,.36)
	var white := Color(.78,.86,.83,.22)
	for i in 4:
		var w := int(SIZE.x if i%2 == 0 else SIZE.y)
		draw_set_transform([Vector2.ZERO,Vector2(SIZE.x,0),SIZE,Vector2(0,SIZE.y)][i], i*PI/2)
		draw_rect(Rect2(0,-14,w,19),Color("566367"))
		draw_rect(Rect2(0,5,w,6),Color("17252b"))
		draw_rect(Rect2(0,21,w,4),paint)
		stripes(Vector2(0,5),w,Color("be8539"))
		for j in range(55,w,188):
			draw_circle(Vector2(j,-8),17,Color("101d23"))
			draw_circle(Vector2(j,-8),11,Color("475356"))
			draw_circle(Vector2(j,-8),7,Color("182629"))
			if j+154<w:
				for offset in [61,104]:
					var fender := Vector2(j+offset,-22)
					draw_circle(fender,19,Color("080e14"))
					draw_arc(fender,15,0,TAU,32,Color("273238"),5,true)
					draw_arc(fender,18,PI,TAU-.7,24,Color("48545a"),1.6,true)
					draw_line(fender+Vector2(-6,6),fender+Vector2(-6,20),Color("b58b4e"),3)
					draw_line(fender+Vector2(6,6),fender+Vector2(6,20),Color("b58b4e"),3)
	draw_set_transform(Vector2.ZERO)
	# Apron markings, drain covers and worn numbered berths.
	for x in [622,833,1563,1828,2528,2846]:
		draw_dashed_line(Vector2(x,42),Vector2(x,2118),white,4,48)
	for y in [585,1170,1595]:
		draw_line(Vector2(45,y),Vector2(3155,y),paint,4)
		draw_line(Vector2(45,y+9),Vector2(3155,y+9),paint,2)
		for x in range(360,3000,740):
			var q := Vector2(x,y+30)
			draw_rect(Rect2(q,Vector2(104,32)),Color("19282e"))
			for j in 17:
				draw_line(q+Vector2(4+j*6,2),q+Vector2(4+j*6,30),Color("425259"),3)
	for label in [[172,1650,"07"],[1110,391,"01"],[1510,1884,"04"],[2460,319,"02"],[2840,1520,"06"],[129,694,"03"],[1465,1265,"05"]]:
		draw_string(stencil,Vector2(label[0],label[1]),label[2],HORIZONTAL_ALIGNMENT_LEFT,-1,106,white)
		stripes(Vector2(label[0],label[1]+24),126,paint)
	if not training:
		if layout.has("trains"):
			draw_tracks()
		elif layout.has("tanks"):
			draw_refinery()
		for bridge in bridges:
			draw_bridge(bridge)
	for i in 1650:
		var p := Vector2(rng.randf_range(25,3170),rng.randf_range(30,2130))
		draw_line(p,p+Vector2(rng.randf_range(-8,7),rng.randf_range(-5,5)),Color(.07,.12,.14,rng.randf_range(.14,.62)),rng.randf_range(1,4))
	for p in layout.lights:
		# Broken streaks of reflected light on the wet apron.
		draw_texture_rect(glow,Rect2(p-Vector2(72,112),Vector2(144,395)),false,Color(1,.42,.065,.21))
		for i in 130:
			var y := rng.randf_range(12,195)
			var a: Vector2 = p+Vector2(rng.randfn(0,7+y*.052),y)
			draw_line(a,a+Vector2(rng.randf_range(2,17),.4),Color(1,.63,.16,rng.randf_range(.08,.44)*(1-y/195)),rng.randf_range(1,3))
	for p in [Vector2(603,1691),Vector2(1205,871),Vector2(1898,1968),Vector2(2972,794),Vector2(275,414),Vector2(2154,589)]:
		pool(p,353,Color(.21,.72,.88,.14))
	for i in cover.size():
		var r := cover[i]
		if kind[i]<2:
			draw_rect(r.grow(9),white,false,2)
		elif kind[i]>=TRAIN:
			draw_rect(r.grow(10),paint,false,3)
		for j in 5:
			draw_rect(Rect2(r.position+Vector2(6+j,9+j*2),r.size).grow(1+j*3),Color(.01,.025,.035,.17))
		if kind[i]>=TRAIN:
			draw_texture_rect_region(PORT,r,PORT_REGIONS[kind[i]-TRAIN],Color(.77,.83,.86))
	if training:
		draw_rect(FIRING_LINE,Color(.025,.1,.12,.24))
		draw_rect(FIRING_LINE,white,false,3)
		for y in range(836,1278,24):
			draw_line(Vector2(1300,y),Vector2(1320,y+12),Color("efa048a9"),8,true)
		draw_string(stencil,Vector2(1035,790),"RANGE",HORIZONTAL_ALIGNMENT_LEFT,-1,64,white)
		for i in 3:
			var x := 1410+176*i
			draw_dashed_line(Vector2(x,744),Vector2(x,1332),paint,3,15)
			draw_string(stencil,Vector2(x-20,1380),"%02d M"%(4+i*4),HORIZONTAL_ALIGNMENT_LEFT,-1,32,white)
	for p in layout.lights:
		pool(p,223,Color(1,.45,.09,.31))
		draw_rect(Rect2(p-Vector2(20,9),Vector2(40,20)),Color("142028"))
		draw_rect(Rect2(p-Vector2(16,6),Vector2(32,12)),Color("412b20"))
		draw_rect(Rect2(p-Vector2(13,4),Vector2(26,8)),Color("ff9e32"))
		pool(p,65,Color(1,.49,.12,.54))
		for x in [-8,0,8]:
			draw_rect(Rect2(p+Vector2(x-3,-3),Vector2(6,6)),Color("fffbd9"))
		draw_texture_rect(glow,Rect2(p-Vector2(100,6),Vector2(200,12)),false,Color(1,.61,.17,.45))

func _draw_freight():
	for i in cover.size():
		var id := kind[i]
		if id >= TRAIN:
			continue
		var r := cover[i]
		var vertical := r.size.y>r.size.x
		var size := Vector2(r.size.y,r.size.x) if vertical else r.size
		freight.draw_set_transform(r.get_center(),PI/2 if vertical else 0)
		var tint: Color = layout.paint[id] if id<2 else layout.paint[2]
		if i%5 == 1:
			tint *= Color(.76,.83,.88)
		freight.draw_texture_rect_region(FREIGHT,Rect2(-size/2,size),REGIONS[id],tint)

func _draw_water():
	for r in basins:
		water.draw_rect(r,Color.WHITE)

func _draw_details():
	for i in basins.size():
		draw_slip(basins[i],i)
	for i in cover.size():
		if kind[i]<2:
			var beacon := cover[i].position+Vector2(19,1)
			details.draw_rect(Rect2(beacon-Vector2(8,5),Vector2(16,10)),Color("111b23"))
			details.draw_texture_rect(glow,Rect2(beacon-Vector2(47,47),Vector2(94,94)),false,Color(.25,.84,1,.48))
			details.draw_line(beacon-Vector2(5,0),beacon+Vector2(5,0),Color("a9fbff"),3)

func draw_tracks():
	for y in [480,1030,1650]:
		draw_rect(Rect2(24,y-62,3152,124),Color("0b121966"))
		for x in range(40,3160,30):
			draw_rect(Rect2(x,y-52,14,104),Color("151d21"))
			draw_rect(Rect2(x,y-51,11,100),Color("493e38"))
			for offset in [-34,34]:
				draw_rect(Rect2(x-1,y+offset-10,13,20),Color("192328"))
		for offset in [-34,34]:
			var top: int = y+offset
			draw_rect(Rect2(24,top-6,3152,13),Color("0d1418"))
			draw_rect(Rect2(24,top-4,3152,7),Color("636569"))
			draw_rect(Rect2(24,top-4,3152,2),Color("acb4ae"))
			for x in range(60,3170,180):
				draw_rect(Rect2(x,top-5,5,10),Color("242932"))
		for side in [-1,1]:
			draw_dashed_line(Vector2(26,y+side*75),Vector2(3174,y+side*75),Color("ffb44583"),4,24)

func draw_refinery():
	# Recessed service trenches connecting the pads. The grating is traversable.
	for r in [Rect2(810,60,46,2030),Rect2(1935,60,46,2030),Rect2(45,956,3110,46),Rect2(45,1650,3110,46)]:
		var vertical: bool = r.size.y>r.size.x
		draw_set_transform(r.position+Vector2(46 if vertical else 0,0),PI/2 if vertical else 0)
		var width := maxf(r.size.x,r.size.y)
		draw_rect(Rect2(0,0,width,46),Color("0d1c1e"))
		for y in [11,32]:
			draw_rect(Rect2(0,y-7,width,15),Color("74512d") if y==11 else Color("416763"))
			draw_rect(Rect2(0,y-4,width,3),Color("b3a77d"))
		for x in range(0,int(width),9):
			draw_rect(Rect2(x,0,5,46),Color("202c2e"))
		for x in range(0,int(width),108):
			draw_rect(Rect2(x,0,6,46),Color("536063"))
		draw_set_transform(Vector2.ZERO)
	for p in layout.tanks:
		draw_arc(p+Vector2(120,124),137,0,TAU,80,Color("ece89d72"),3,true)

func draw_bridge(r: Rect2):
	draw_rect(r,Color("1a272e9e"))
	for i in 8:
		var y := r.position.y+r.size.y*i/8
		var plank := Rect2(r.position.x,y,r.size.x,r.size.y/8)
		draw_rect(plank,Color("687a812f") if i%2==0 else Color("82909829"))
		draw_line(plank.position,plank.position+Vector2(r.size.x,0),Color("131d23a8"),3)
		for x in [r.position.x+36,r.end.x-36]:
			draw_circle(Vector2(x,y+6),3,Color("0e171c"))
			draw_circle(Vector2(x,y+5),2,Color("727c75"))
	for x in [r.position.x+22,r.end.x-22]:
		var a := Vector2(x,r.position.y)
		draw_line(a,a+Vector2(0,r.size.y),Color("0f171c"),13)
		draw_dashed_line(a,a+Vector2(0,r.size.y),Color("c99440"),10,16)
		for y in [r.position.y,r.end.y]:
			var lamp := Vector2(x,y)
			draw_rect(Rect2(lamp-Vector2(8,6),Vector2(16,12)),Color("0d161b"))
			pool(lamp,44,Color(.3,.82,1,.4))
			draw_line(lamp-Vector2(5,0),lamp+Vector2(5,0),Color("bae9fd"),4)
	for side in [-1,1]:
		for offset in [70,93]:
			var p := r.get_center()+Vector2(0,side*offset)
			draw_polyline([p+Vector2(-30,0),p+Vector2(0,side*12),p+Vector2(30,0)],Color("eddfb995"),6,true)

func draw_slip(r: Rect2, index: int):
	var left := r.position.x
	var right := r.end.x
	details.draw_rect(r.grow(5),Color("0f1c22"),false,12)
	details.draw_rect(r.grow(9),Color("859494"),false,3)
	for y in [r.position.y,r.end.y]:
		var toward := 1 if y==r.position.y else -1
		for x in range(int(left)+30,int(right)-15,90):
			var p := Vector2(x,y+toward*5)
			details.draw_circle(p,14,Color("0a1118"))
			details.draw_arc(p,11,0,TAU,18,Color("415159"),3,true)
			details.draw_rect(Rect2(x-3,y-4,6,8),Color("c2a272"))
		for end in [left+14,right-110]:
			var a := Vector2(end,y-toward*5)
			details.draw_dashed_line(a,a+Vector2(96,0),Color("e4b452"),6,9)
	if index in [1,5]:
		return
	var center := r.get_center()
	var size := Vector2(506,149)
	center.x += (r.size.x-size.x)*(.27 if index%2 else -.27)
	details.draw_texture_rect(glow,Rect2(center-Vector2(336,123),Vector2(672,266)),false,Color(0,0,0,.94))
	for side in [-1,1]:
		var bollard := Vector2(center.x+side*196,r.position.y+4)
		details.draw_line(bollard,center+Vector2(side*155,-43),Color("928061"),3,true)
	details.draw_set_transform(center,PI if index%2 else 0)
	details.draw_texture_rect_region(PORT,Rect2(-size/2,size),TUG,Color(.71,.83,.87))
	details.draw_set_transform(Vector2.ZERO)
