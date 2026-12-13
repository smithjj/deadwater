extends Node2D

const CREW = preload("res://art/crew.png")
const HOSTILES = preload("res://art/hostiles.png")
const Encounters = preload("res://src/encounters.gd")
const Raider = preload("res://src/enemy.gd")
const Yard = preload("res://src/yard.gd")
const Arsenal = preload("res://src/arsenal.gd")
const GOLD = Color("ffbf42")
const TEAL = Color("64ffde")
const RED = Color("ff5040")
const CUTS := [Rect2(110,12,422,600), Rect2(727,12,422,600), Rect2(110,637,422,607), Rect2(717,637,442,607)]
var g
var effects := []
var stains := []
var bodies := []
var glow: GradientTexture2D
var lettering := SystemFont.new()

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lettering.font_names = ["Bahnschrift","Arial"]
	lettering.font_weight = 700
	glow = g.yard.glow

func reset():
	effects.clear()
	stains.clear()
	bodies.clear()

func fx(what: String, p: Vector2, v: Vector2, time: float, tint: Color, size: float, data = null):
	effects.append({"type":what,"p":p,"v":v,"left":time,"duration":time,"c":tint,"s":size,"data":data})

func mark(p: Vector2, tint: Color, r: float):
	stains.append([p,tint,r])
	if stains.size()>550:
		stains.pop_front()

func ripple(p: Vector2):
	fx("ring",p,Vector2.ZERO,.42,Color(.64,.84,.94,.29),23)

func pulse(p: Vector2, size: float, color: Color):
	fx("ring",p,Vector2.ZERO,.28,color,size)
	fx("ring",p,Vector2.ZERO,.48,Color(color,.55),size*1.1)

func explosion(p: Vector2, size: float, color: Color):
	pulse(p,size,color)
	mark(p,Color("0a151987"),size*.42)
	fx("smoke",p,Vector2.ZERO,.23,Color(color,.9),size)
	for i in 18:
		var dir := Vector2.from_angle(i*TAU/18.0)
		fx("spark",p+dir*9,dir*randf_range(410,760),randf_range(.13,.32),color,3)
		if i%3==0:
			fx("smoke",p+dir*35,dir*125,.52,Color(.61,.58,.49,.26),52)

func blast(p: Vector2, dir: Vector2, power: float, enemy: bool, rail := false):
	var tint := Color("ff572e") if enemy else Color("ffb02e")
	if rail:
		tint = Color("3fe9ff")
	fx("flash",p,Vector2.ZERO,.066,tint,16+power*1.85,dir.angle())
	for i in 6:
		var d := dir.rotated(randf_range(-.82,.82))
		fx("spark",p,d*randf_range(110,490),randf_range(.055,.18),tint,randf_range(.7,2.6))
	for i in 3:
		fx("smoke",p,dir.rotated(randf_range(-.38,.38))*randf_range(50,178),randf_range(.18,.46),Color(.79,.83,.78,.23),randf_range(11,33))

func eject(p: Vector2, dir: Vector2):
	var v := dir.rotated(randf_range(1.35,2.15))*randf_range(175,316)
	fx("brass",p,v,.35,Color("ffd680"),4,randf()*PI)

func tracer(a: Vector2, b: Vector2, pellet: bool, rail: bool):
	if rail:
		fx("trace",a,Vector2.ZERO,.19,Color("18cef8"),8.0,b)
		fx("trace",a,Vector2.ZERO,.15,Color("acffff"),3.5,b)
	else:
		fx("trace",a,Vector2.ZERO,.068,Color("ffd67c"),1.1 if pellet else 2.2,b)

func impact(p: Vector2, dir: Vector2, flesh: bool, count: int):
	mark(p,Color("631a19b7") if flesh else Color("0e1922ce"),5 if flesh else 3)
	for i in count:
		var d := (dir if flesh else -dir).rotated(randf_range(-1.43,1.43))
		var tint := Color("c62925") if flesh else Color("ffc663")
		if flesh and i%3==0:
			tint = Color("742022")
		if flesh:
			mark(p + d*randf_range(6,47),Color("751618b9"),randf_range(1,4))
		fx("spark",p,d*randf_range(96,385),randf_range(.08,.24),tint,randf_range(1,4))
	fx("smoke",p,-dir*26,.24,Color(.78,.7,.62,.22),28)

func number(p: Vector2, value: int, kill: bool):
	var side := 1 if g.hits%2 else -1
	fx("number",p+Vector2(side*35,-23),Vector2(side*26,-96),.45,Color("ff8752") if kill else Color.WHITE,22 if kill else 17,str(value))

func fall(enemy, dir: Vector2):
	bodies.append([enemy.pos+dir*8,enemy.facing+randf_range(-1.8,1.8),enemy.kind+1])
	for i in 10:
		mark(enemy.pos+dir*randf_range(4,26)+Vector2.from_angle(randf()*TAU)*randf_range(3,23),Color("541819ac"),randf_range(4,16))

func tick(dt: float):
	for i in range(effects.size()-1,-1,-1):
		var e = effects[i]
		e.left -= dt
		e.p += e.v*dt
		if e.type in ["spark","brass","smoke"]:
			e.v *= exp(-dt*5)
		if e.left<=0:
			if e.type=="brass":
				mark(e.p,Color("caa25d"),1.55)
			effects.remove_at(i)

func pool(p: Vector2, radius: float, tint: Color):
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*radius,Vector2.ONE*2*radius),false,tint)

func actor(p: Vector2, angle: float, id: int, walk: float, speed: float, recoil: float, flash: float):
	var forward := Vector2.from_angle(angle)
	var sway := sin(walk)*minf(speed/165,1)
	var large := id>Raider.BRASSJAW
	var scale_factor := 1.12 if id==3 else 1.0
	var q := p - forward*recoil + forward.orthogonal()*sway*1.8
	pool(p+Vector2(5,9),76 if large else 48,Color(.01,.03,.04,.93))
	for sign_foot in [-1,1]:
		var foot: Vector2 = p+forward.orthogonal()*sign_foot*10+forward*(sway*sign_foot*20-6)
		draw_set_transform(foot,angle)
		draw_rect(Rect2(-12,-6,24,12),Color("0a141b"))
		draw_rect(Rect2(-7,-4,15,8),Color("37424b"))
	draw_set_transform(q,angle+PI/2,Vector2.ONE*scale_factor)
	var art := HOSTILES if id>=4 else CREW
	var cut: Rect2 = Encounters.REGIONS[id-4] if id>=4 else CUTS[id]
	var dest := Rect2(-28,-46,56,79)
	if id>=4:
		var h := 102.0 if large else 72.0
		var w := h*cut.size.x/cut.size.y
		dest = Rect2(-w*.5,-h*(.50 if large else .58),w,h)
	if id==0 and g.gun.id in Arsenal.SIDEARMS:
		cut.position.y += 92
		cut.size.y -= 92
		dest.position.y += 12
		dest.size.y -= 12
	draw_texture_rect_region(art,dest,cut,Color(1.1,1.1,1.1))
	if flash>0:
		draw_texture_rect_region(art,dest,cut,Color(4,3,3,flash*7))
	draw_set_transform(Vector2.ZERO)

func plate(target):
	var p: Vector2 = target.pos
	pool(p+Vector2(6,7),40,Color(.02,.04,.05,.8))
	draw_circle(p,23,Color("111c22"))
	if target.hp<=0:
		draw_arc(p,18,-PI/2,-PI/2+TAU*(1-target.stun/.72),32,TEAL,2,true)
		return
	draw_circle(p,20,Color("848e90"))
	for i in 4:
		draw_circle(p,19-i*5,Color("ec4e2d") if i%2 else Color("fdf4dc"),true,-1,true)
	if target.flash>0:
		pool(p,46,Color(1,.85,.38,target.flash*10))
	draw_rect(Rect2(p-Vector2(22,37),Vector2(44,7)),Color("07171f"))
	draw_rect(Rect2(p-Vector2(20,35),Vector2(40.0*target.hp/target.max_hp,3)),RED)

func _draw():
	var view := Rect2(g.pos-Vector2(1060,740),Vector2(2120,1480))
	var pulse := .5+.5*sin(g.clock*4)
	for stain in stains:
		if view.has_point(stain[0]):
			draw_circle(stain[0],stain[2],stain[1])
	for body in bodies:
		var id: int = body[2]
		draw_set_transform(body[0],body[1])
		var cut: Rect2 = Encounters.REGIONS[id-4] if id>=4 else CUTS[id]
		var size := cut.size*(90.0 if id>Raider.BRASSJAW else 66.0)/cut.size.y
		draw_texture_rect_region(HOSTILES if id>=4 else CREW,Rect2(-size*.5,size),cut,Color(.43,.47,.5,.88))
		draw_set_transform(Vector2.ZERO)
	var exit_color := TEAL if g.haul>0 else Color("94a6a9")
	var center: Vector2 = g.evac if not g.training and g.drill<0 else Vector2(-1500,-1500)
	pool(center,171,Color(exit_color,.32))
	draw_circle(center,108,Color(exit_color,.08))
	draw_arc(center,108,0,TAU,100,Color(exit_color,.74),3,true)
	for i in 12:
		var a := TAU*i/12
		draw_arc(center,100,a,a+.28,12,exit_color,2,true)
		var v := Vector2.from_angle(a)*108
		if i%3==0:
			pool(center+v,54,Color(exit_color,.4+pulse*.3))
			draw_circle(center+v,6,exit_color)
	draw_string(lettering,center+Vector2(-100,6),"EXTRACT",HORIZONTAL_ALIGNMENT_CENTER,200,23,exit_color)
	if g.extraction>0:
		draw_arc(center,116,-PI/2,-PI/2+TAU*g.extraction/g.EVAC_TIME,100,TEAL,7,true)
	for crate in g.cases:
		var p: Vector2 = crate.p
		if not view.has_point(p):
			continue
		pool(p,44,Color(.02,.04,.05,.84))
		if not crate.looted:
			pool(p,79,Color(1,.57,.12,.27+pulse*.12))
			var top := p+Vector2(0,-38-pulse*4)
			draw_polyline([top+Vector2(-7,-5),top,top+Vector2(7,-5)],GOLD,3,true)
		draw_texture_rect_region(Yard.FREIGHT,Rect2(p-Vector2(23,23),Vector2(46,46)),Yard.REGIONS[5],Color(.32,.37,.41) if crate.looted else Color.WHITE)
	for d in g.drops:
		var p: Vector2 = d.p
		pool(p,38,Color(TEAL,.32))
		draw_rect(Rect2(p-Vector2(12,9),Vector2(24,18)),Color("0c2025"))
		draw_rect(Rect2(p-Vector2(12,9),Vector2(24,18)),TEAL,false,1)
		for i in 3:
			draw_rect(Rect2(p+Vector2(-7+i*5,-5),Vector2(3,10)),TEAL)
		if d.med:
			draw_circle(p+Vector2(11,-9),8,Color("d24b37"))
			draw_line(p+Vector2(7,-9),p+Vector2(15,-9),Color.WHITE,2)
			draw_line(p+Vector2(11,-13),p+Vector2(11,-5),Color.WHITE,2)
	# A faint cone and laser clipped at the same point as a shot.
	var direction: Vector2 = g.aim
	var start: Vector2 = g.pos
	var cone := PackedVector2Array([start])
	for i in 25:
		cone.append(g.yard.clip(start,start+direction.rotated((i-12)*.03)*(296+g.focus*130)))
	draw_colored_polygon(cone,Color(.79,.92,1,.054))
	var sight: Vector2 = g.yard.clip(start,start+direction*(172+g.focus*392))
	draw_line(start,sight,Color(.5,1,.9,.19+g.focus*.21),1,true)
	if g.focus>.5:
		draw_circle(sight,2,TEAL)
	for e in g.enemies:
		var p: Vector2 = e.pos
		if not view.has_point(p):
			continue
		if g.training:
			plate(e)
			continue
		if e.boss:
			pool(p,100,Color(e.tint,.28 if e.enraged else .12))
			draw_arc(p,57,0,TAU,64,Color(e.tint,.55),1.5,true)
		if e.windup>0:
			warning(e)
		if e.charge_left>0:
			draw_line(p,p-Vector2.from_angle(e.attack_angle)*79,Color(e.tint,.42),16,true)
		actor(p,e.facing,e.kind+1,e.phase,e.vel.length(),e.recoil,e.flash)
		if not e.boss and (e.memory>0 or e.hp<e.max_hp):
			var upper := p-Vector2(20,41)
			draw_rect(Rect2(upper-Vector2.ONE,Vector2(42,6)),Color("121619"))
			draw_rect(Rect2(upper,Vector2(40.0*e.hp/e.max_hp,4)),e.tint)
	if g.dash>0:
		pool(start,59,Color(TEAL,.3))
	if g.protection>0:
		pool(start,70,Color(GOLD,.43))
		draw_arc(start,39,-PI/2,-PI/2+TAU*g.protection/1.5,54,GOLD,3,true)
	var tilt := 0.0
	if g.reload_time>0:
		tilt = sin(PI*g.reload_time/g.gun.spec.reload)*.89
	if g.switch_time>0:
		tilt = -g.switch_time*4
	actor(start,direction.angle()+tilt,0,g.phase,g.velocity.length(),g.gun.recoil,0)
	for r in g.rounds:
		var hue: Color = r.get("tint",RED)
		pool(r.p,27,Color(hue,.78))
		var trail := clampf(r.get("speed",0)*.04,24,47)
		draw_line(r.p-r.dir*trail,r.p,hue,5,true)
		draw_line(r.p-r.dir*trail*.56,r.p,Color("fff2bb"),2,true)
		draw_circle(r.p,3,Color("fffce1"))
	for e in effects:
		var p: Vector2 = e.p
		var k: float = e.left/e.duration
		var tint := Color(e.c,e.c.a*minf(1,k*2.3))
		var size: float = e.s
		match e.type:
			"flash":
				pool(p,size*4.7,Color(e.c,.51*k))
				draw_set_transform(p,e.data,Vector2.ONE*size*(.52+.48*k))
				draw_colored_polygon([Vector2(-.2,0),Vector2(.32,-.22),Vector2(.1,-.62),Vector2(.59,-.17),Vector2(1.65,0),Vector2(.43,.17),Vector2(.2,.57),Vector2(.18,.15)],tint)
				draw_colored_polygon([Vector2(-.2,0),Vector2(.35,-.13),Vector2(1,0),Vector2(.35,.13)],Color.WHITE)
				draw_set_transform(Vector2.ZERO)
			"brass":
				var d := Vector2.from_angle(e.data+k*11)*size
				draw_line(p-d,p+d,tint,2,true)
			"spark":
				draw_line(p,p-e.v*.032,tint,size*k+.45,true)
			"ring":
				draw_arc(p,size*(1-k),0,TAU,28,tint,1.2,true)
			"trace":
				var end: Vector2 = e.data
				draw_line(p,end,Color(e.c,.42*k),size,true)
				draw_line(p.lerp(end,1-k),end,Color(1,.96,.76,k),size*.84,true)
			"smoke":
				pool(p,size*(1.7-k),tint)
			"number":
				var q := p-Vector2(40,0)
				draw_string_outline(lettering,q,e.data,HORIZONTAL_ALIGNMENT_CENTER,80,size,4,Color(.02,.04,.06,tint.a))
				draw_string(lettering,q,e.data,HORIZONTAL_ALIGNMENT_CENTER,80,size,tint)

func warning(e: Raider):
	var t := 1-e.windup/e.warning
	var dir := Vector2.from_angle(e.attack_angle)
	var c := e.tint
	var origin := e.pos
	var locked := e.aim_locked()
	var radius := 61 if e.boss else 33
	draw_arc(origin,radius,-PI/2,-PI/2+TAU*t,48,c,3,true)
	match e.attack:
		Raider.BARRAGE, Raider.SLAM:
			for point in e.zones:
				var r := e.zone_radius
				draw_circle(point,r,Color(c,.12+t*.16))
				draw_arc(point,r,0,TAU,64,c,2.4,true)
				draw_arc(point,r*(1-t),0,TAU,64,c,3,true)
				draw_line(point-Vector2(8,0),point+Vector2(8,0),c,2)
				draw_line(point-Vector2(0,8),point+Vector2(0,8),c,2)
		Raider.CHARGE:
			var dest: Vector2 = g.yard.clip(origin,origin+dir*(395 if e.boss else 304))
			var side := dir.orthogonal()*e.radius
			draw_line(origin,dest,Color(c,.31 if locked else .16),e.radius*2,true)
			for n in [-1,1]:
				draw_line(origin+side*n,dest+side*n,Color(c,.78),2,true)
			for i in range(61,int(origin.distance_to(dest)),43):
				var tip := origin+dir*i
				draw_polyline([tip-dir*10-side*.48,tip,tip-dir*10+side*.48],c,2,true)
		Raider.SNIPE, Raider.FAN, Raider.RING:
			for lane in e.lanes:
				var end: Vector2 = g.yard.clip(origin,origin+dir.rotated(lane)*(820 if e.attack==Raider.SNIPE else 415))
				if locked:
					draw_line(origin,end,Color(c,.22),6,true)
					draw_line(origin,end,Color(c,.96),1.8,true)
				else:
					draw_dashed_line(origin,end,Color(c,.77),1.6,9)
			pool(origin+dir*42,36,Color(c,.8))
		_:
			var end: Vector2 = g.yard.clip(origin,origin+dir*(origin.distance_to(g.pos)+46))
			if locked:
				draw_line(origin,end,Color(RED,.85),1.8,true)
			else:
				draw_dashed_line(origin,end,Color(RED,.57),1.5,7)
			pool(origin+dir*42,27,Color(RED,.65))
