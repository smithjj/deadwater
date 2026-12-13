extends Node2D

const Arsenal = preload("res://src/arsenal.gd")
const Armory = preload("res://src/armory.gd")
const Raider = preload("res://src/enemy.gd")
const Encounters = preload("res://src/encounters.gd")
const HOSTILES = preload("res://art/hostiles.png")
const WEAPON_ART = preload("res://art/weapons.png")
const GEAR_ART = preload("res://art/gear.png")
const REGIONS := [
	Rect2(44,11,600,286),Rect2(731,11,479,290),Rect2(16,357,694,220),Rect2(801,334,370,254),
	Rect2(6,609,620,267),Rect2(639,630,615,205),Rect2(14,903,712,330),Rect2(784,923,388,294)
]
const Yard = preload("res://src/yard.gd")
const HARBOR = preload("res://art/harbor-v3.png")
const FULL := Rect2(0,0,1440,810)
const MID := Vector2(720,405)
const INK := Color("081319")
const PANEL := Color("06141be8")
const PAPER := Color("f3f1df")
const MUTED := Color("afc2c5")
const ACCENT := Color("ff6127")
const TEAL := Color("69f2d3")
const GOLD := Color("ffc356")
const RED := Color("ff5036")
const LINE := Color("aac8cf4d")
var g
var buttons := []
var display := SystemFont.new()
var bold := SystemFont.new()
var regular := SystemFont.new()
var mono := SystemFont.new()
var vignette := GradientTexture2D.new()
var rain := []
var scratches := []
var mouse := Vector2.ZERO

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	display.font_names = ["Impact","Anton","DejaVu Sans"]
	display.font_weight = 900
	bold.font_names = ["Bahnschrift","Arial","DejaVu Sans"]
	bold.font_weight = 700
	regular.font_names = ["Bahnschrift","Arial","DejaVu Sans"]
	mono.font_names = ["Consolas","Courier New","DejaVu Sans Mono"]
	mono.font_weight = 700
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(.5,.5)
	vignette.fill_to = Vector2(1,.5)
	vignette.gradient = Gradient.new()
	vignette.width = 512
	vignette.height = 512
	vignette.gradient.offsets = PackedFloat32Array([0,.4,.74,1])
	vignette.gradient.colors = PackedColorArray([Color(1,1,1,0),Color(1,1,1,.03),Color(1,1,1,.36),Color.WHITE])
	var rng := RandomNumberGenerator.new()
	rng.seed = 93
	for i in 205:
		rain.append([rng.randf()*1480,rng.randf()*860,rng.randf_range(480,1030),rng.randf_range(.05,.25)])
	for i in 720:
		scratches.append([Vector2(rng.randf()*630,rng.randf_range(-99,1)),Vector2(rng.randf_range(.1,1.7),rng.randf_range(.3,2.1)),rng.randf_range(.12,.78)])

func button_at(p: Vector2) -> String:
	for b in buttons:
		if b[1].has_point(p):
			return b[0]
	return ""

func area(key: String,r: Rect2) -> bool:
	buttons.append([key,r])
	return r.has_point(mouse)

func rect(x,y,w,h,c: Color):
	draw_rect(Rect2(x,y,w,h),c)

func line(x,y,x2,y2,c: Color,width := 1.0):
	draw_line(Vector2(x,y),Vector2(x2,y2),c,width,true)

func label(s: String,x: float,y: float,size: int,color := PAPER,font: Font=bold,align := 0):
	var tw := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	draw_string(font,Vector2(round(x-tw*align*.5),round(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func outlined(s: String,p: Vector2,sz: int,c: Color):
	var start := p-Vector2(mono.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*.5,0)
	draw_string_outline(mono,start,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,5,Color("041319ca"))
	draw_string(mono,start,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func mark(x:float,y:float,h:float,tint:Color):
	for i in 3:
		var top := Vector2(x+h*(.46+i*.45),y)
		draw_colored_polygon([top,top+Vector2(.32*h,0),top+Vector2(-.14*h,h),top+Vector2(-.46*h,h)],tint)

func threat_meter(x: float, y: float, threat: int):
	var tint := RED if threat==Encounters.MAX_THREAT else (ACCENT if threat>=3 else GOLD)
	label("THREAT %d"%threat,x,y,15,tint,mono)
	for i in Encounters.MAX_THREAT:
		var p := Vector2(x+82+i*14,y-12)
		draw_colored_polygon([p,p+Vector2(10,0),p+Vector2(5,12),p+Vector2(-5,12)],tint if i<threat else Color("41545c"))

func chevron(p: Vector2,dir: int,tint: Color,size:=7.0):
	draw_polyline([p+Vector2(-size*dir,-size),p,p+Vector2(-size*dir,size)],tint,2.5,true)

func icon(id: String, p: Vector2, tint: Color):
	draw_set_transform(p)
	match id:
		"armory":
			draw_polyline([Vector2(-10,-6),Vector2(10,-6),Vector2(10,7),Vector2(-10,7),Vector2(-10,-6)],tint,2)
			line(-5,-9,5,-9,tint,2)
			line(-9,0,9,0,tint,2)
			rect(-2,-2,4,5,tint)
		"range":
			for radius in [3,7,11]:
				draw_arc(Vector2.ZERO,radius,0,TAU,24,tint,1.5,true)
		"intel":
			draw_polyline([Vector2(-10,-9),Vector2(0,-5),Vector2(10,-9),Vector2(10,3),Vector2(0,10),Vector2(-10,3),Vector2(-10,-9)],tint,2,true)
			draw_circle(Vector2(0,1),3,tint)
		"guide":
			draw_rect(Rect2(-7,-10,15,20),tint,false,2)
			for i in 3:
				line(-4,-5+5*i,5,-5+5*i,tint,1.5)
		"settings":
			for i in 3:
				var y := i*7-7
				var x := 4 if i==1 else -4
				line(-10,y,10,y,tint,2)
				rect(x-2,y-3,4,6,tint)
		"quit":
			draw_arc(Vector2.ZERO,9,-1.05,4.19,30,tint,2,true)
			line(0,-11,0,-1,tint,2)
		"med":
			rect(-8,-3,16,6,tint)
			rect(-3,-8,6,16,tint)
		"case":
			draw_rect(Rect2(-9,-7,18,14),tint,false,2)
			line(-5,-10,5,-10,tint,2)
			line(-9,-1,9,-1,tint,2)
			rect(-2,-3,4,5,tint)
		"exit":
			draw_arc(Vector2.ZERO,10,0,TAU,32,tint,2,true)
			draw_polyline([Vector2(-5,2),Vector2(0,-3),Vector2(5,2)],tint,2,true)
	draw_set_transform(Vector2.ZERO)

func item_art(tab: int, id: int, center: Vector2, bounds: Vector2):
	var region: Rect2
	if tab==Armory.WEAPONS:
		region = REGIONS[id]
	else:
		var index := id+8 if tab==Armory.MODULES else id
		region = Rect2(index%4*362,index/4*362,362,362)
	var size := region.size*minf(bounds.x/region.size.x,bounds.y/region.size.y)
	var art := WEAPON_ART if tab==Armory.WEAPONS else GEAR_ART
	var dest := Rect2(center-size*.5,size)
	draw_texture_rect_region(art,Rect2(dest.position+Vector2(0,4),size),region,Color(.01,.02,.03,.46))
	draw_texture_rect_region(art,dest,region)

func command(key: String, title: String, x:float,y:float,w:float,highlight:=false,hotkey:=""):
	var hover := area(key,Rect2(x,y,w,58))
	var c := PAPER if hover else ACCENT
	var active := highlight or hover
	rect(x,y,w,58,c if active else Color("193039ef"))
	if not active:
		draw_rect(Rect2(x,y,w,58),LINE,false,1)
	label(title,x+21,y+38,25,INK if active else PAPER,bold)
	if hotkey!="":
		label(hotkey,x+w-58,y+35,15,Color("5d2818") if highlight and not hover else INK,mono,2)
	chevron(Vector2(x+w-22,y+29),1,INK if active else MUTED,8)
	chevron(Vector2(x+w-32,y+29),1,INK if active else MUTED,8)

func text_button(key:String, title:String, x:int,y:int,w:int):
	var hover := area(key,Rect2(x-10,y-27,w,38))
	var color := ACCENT if hover else PAPER
	icon(key,Vector2(x+12,y-8),color)
	label(title,x+38+(5 if hover else 0),y,21,color)

func weather(menu: bool):
	var t: float = g.clock
	for drop in rain:
		var length: float = drop[2]*(.023 if menu else .012)
		var x := fposmod(drop[0]-t*drop[2]*.35,1480)-20
		var y := fposmod(drop[1]+t*drop[2],860)-30
		line(x,y,x-length*.35,y+length,Color(.72,.91,1,drop[3]*(.67 if menu else .66)),1)
	if not menu:
		for i in 38:
			var a := fposmod(t*1.5+i*.139,1)
			var p := Vector2(fposmod(i*393+int(t*1.5+i*.139)*293,1440),fposmod(i*177+int(t*1.5+i*.139)*343,810))
			draw_arc(p,1+a*10,0,TAU,14,Color(.57,.75,.83,.16*(1-a)),1)

func _draw():
	buttons.clear()
	mouse = g.cursor if g.screen=="raid" else get_viewport().get_mouse_position()
	if g.screen=="menu":
		draw_texture_rect(HARBOR,FULL,false)
		draw_texture_rect(vignette,FULL,false,Color(.01,.04,.06,.46))
		weather(true)
		if g.page=="":
			menu()
	elif g.screen=="raid":
		draw_texture_rect(vignette,FULL,false,Color(.005,.025,.045,.68))
		weather(false)
		raid_hud()
	elif g.screen=="result":
		results()
	else:
		draw_rect(FULL,Color("041218b5"))
		if g.page=="":
			pause_menu()
	if g.page!="":
		buttons.clear()
		subpage()
	if g.save_error and g.screen!="raid":
		label("Progress could not be saved",1410,785,18,RED,bold,2)
	var shape := Input.CURSOR_POINTING_HAND if button_at(mouse)!="" else Input.CURSOR_ARROW
	if Input.get_current_cursor_shape()!=shape and g.screen!="raid":
		Input.set_default_cursor_shape(shape)

func menu():
	mark(82,81,20,ACCENT)
	label("S O L O   E X T R A C T I O N",131,97,17,ACCENT,mono)
	var title := "DEADWATER"
	var tw := display.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,134).x
	draw_set_transform(Vector2(78,226),0,Vector2(624/tw,1))
	label(title,0,0,134,PAPER,display)
	draw_set_transform(Vector2.ZERO)
	for s in scratches:
		draw_line(Vector2(80,224)+s[0],Vector2(80,224)+s[0]+s[1],Color(.04,.08,.1,s[2]),1.15)
	var level: int = g.extractions+1
	var next := Encounters.next_boss_level(level)
	var name: String = Encounters.NAMES[Encounters.boss_for(next)]
	label("LEVEL %02d"%level,85,272,20,PAPER,bold)
	line(189,255,189,275,ACCENT,2)
	label(Yard.Layouts.for_level(level).name.to_upper(),205,272,20,PAPER,bold)
	line(367,255,367,275,ACCENT,2)
	label("Boss hunt   /   "+name if next==level else "Next boss   /   %s at LV %02d"%[name,next],383,272,19,GOLD if next==level else MUTED,regular)
	var gun: Dictionary = Arsenal.GUNS[g.armory.primary]
	var y := 335
	var w := 412
	rect(84,y,w,84,Color("07171dd9"))
	line(84,y,84+w,y,LINE)
	line(84,y+84,84+w,y+84,LINE)
	for i in 2:
		var x := 84 if i==0 else 454
		var hover := area("prev" if i==0 else "next",Rect2(x,y,42,84))
		chevron(Vector2(x+(16 if i==0 else 26),y+42),-1 if i==0 else 1,ACCENT if hover else MUTED)
	item_art(Armory.WEAPONS,g.armory.primary,Vector2(199,y+42),Vector2(135,60))
	line(277,y+19,277,y+65,LINE)
	label(gun.name,298,y+38,22,PAPER)
	label(gun.type.to_upper(),298,y+60,14,MUTED,mono)
	var choices: Array = g.armory.primaries()
	var dx := 424.0/choices.size()
	for i in choices.size():
		rect(84+dx*i,y+83,dx-12,2,ACCENT if choices[i]==g.armory.primary else LINE)
	var mod_name: String = Armory.MODS[g.armory.module][0].to_upper() if g.armory.module>=0 else "NO MODULE"
	label(Arsenal.GUNS[g.armory.sidearm].name+"   /   "+mod_name,85,319,15,MUTED,mono)
	threat_meter(348,319,Encounters.threat_for(level))
	command("deploy","DEPLOY",84,441,w,true,"[ ENTER ]")
	text_button("armory","Armory",84,538,232)
	text_button("intel","Enemy intel",84,577,232)
	text_button("range","Firing range",84,616,232)
	text_button("guide","Field guide",84,655,232)
	text_button("settings","Settings",84,694,232)
	text_button("quit","Quit",84,749,168)
	line(84,709,496,709,LINE)
	label("%d CR"%g.credits,496,749,19,GOLD,mono,2)
	if g.credits>0:
		label("STASH",464-mono.get_string_size("%d CR"%g.credits,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,748,15,MUTED,mono,2)

func pause_menu():
	rect(465,129,510,560,PANEL)
	mark(522,189,17,ACCENT)
	label("RAID PAUSED",519,276,62,PAPER,display)
	command("resume","Resume",520,319,400,true,"[ ESC ]")
	text_button("guide","Field guide",520,439,385)
	text_button("settings","Settings",520,496,385)
	line(520,547,920,547,LINE)
	if g.training or g.drill>=0:
		text_button("menu","Return to intel" if g.drill>=0 else "Return to port",520,609,395)
	else:
		text_button("confirm","Abandon raid",520,609,395)

func subpage():
	if g.page=="intel":
		intel_page()
		return
	if g.page=="armory":
		armory_page()
		return
	draw_rect(FULL,Color("04121992"))
	rect(311,86,818,638,Color("091a21fa"))
	rect(311,86,818,4,ACCENT)
	var titles := {"guide":"FIELD GUIDE","settings":"SETTINGS","confirm":"ABANDON RAID?"}
	label(titles[g.page],365,189,64,PAPER,display)
	line(366,217,1074,217,LINE)
	match g.page:
		"guide":
			label("Search a yellow case, then stay inside the green extraction ring",367,256,22,PAPER,regular)
			label("for 3.5 seconds. Only extracted cargo earns credits.",367,285,22,PAPER,regular)
			var controls := [
				["W A S D","Move"],["SHIFT","Sprint"],["SPACE","Dodge"],["E  HOLD","Search case"],["TAB","Hold for map"],["ESC","Pause"],
				["MOUSE 1","Fire"],["MOUSE 2","Focus aim"],["R","Reload"],["Q / 1 / 2","Swap weapon"],["F","Use medkit"],["F11","Fullscreen"]]
			for i in controls.size():
				var x := 368 if i<6 else 740
				var y := 343+i%6*40
				rect(x,y-23,116,31,Color("223941"))
				label(controls[i][0],x+58,y,17,TEAL,mono,1)
				label(controls[i][1],x+132,y,20,PAPER,regular)
			label("Walk over blue drops for ammo and meds. Fire to cancel a reload.",368,582,18,MUTED,regular)
			label("Threat rises every two levels and every three cases, up to 5.",368,607,18,GOLD,regular)
		"settings":
			var names := ["Master volume","Camera shake","Music & rain","Fullscreen"]
			for i in 4:
				var y := 298+i*82
				label(names[i],368,y,24)
				line(368,y+29,1072,y+29,LINE)
				if i<2:
					var v: int = g.volume if i==0 else g.shake
					for j in 2:
						var x := 784+j*240
						var key: String = ("volume" if i==0 else "shake")+("-" if j==0 else "+")
						var hover := area(key,Rect2(x,y-33,50,46))
						rect(x,y-33,50,46,ACCENT if hover else Color("233b42"))
						label("-" if j==0 else "+",x+25,y,29,PAPER,mono,1)
					label(str(v)+"%",929,y,24,TEAL,mono,1)
				else:
					var hover := area("ambience" if i==2 else "fullscreen",Rect2(909,y-33,164,46))
					var state: bool = g.ambience if i==2 else get_window().mode==Window.MODE_FULLSCREEN
					rect(909,y-33,164,46,ACCENT if hover else Color("233b42"))
					label("ON" if state else "OFF",991,y-2,21,INK if hover else TEAL,mono,1)
		"confirm":
			label("You will lose all unbanked cargo from this raid.",368,305,24)
			command("retreat","Abandon raid",368,376,360,true)
	command("back","Back",367,629,234)
	label("[ ESC ]",1075,666,18,MUTED,mono,2)

func results():
	draw_rect(FULL,Color("031017ce"))
	if g.drill>=0:
		var clear: bool = g.outcome=="CLEARED"
		rect(371,186,698,438,PANEL)
		rect(371,186,698,5,TEAL if clear else ACCENT)
		label("PRACTICE   /   "+Encounters.NAMES[g.drill].to_upper(),423,258,21,MUTED,mono)
		label("TARGET DOWN" if clear else "DEFEATED",420,352,77,TEAL if clear else ACCENT,display)
		label("Shots on target     %d / %d"%[g.hits,g.shots],423,408,23)
		label("Practice leaves your level and stash unchanged.",423,453,20,MUTED,regular)
		command("retry","Retry",422,508,275,true,"[ ENTER ]")
		command("menu","Enemy intel",715,508,304)
		return
	var won: bool = g.outcome=="EXTRACTED"
	var tint := TEAL if won else ACCENT
	rect(326,89,788,632,PANEL)
	rect(326,89,788,5,tint)
	mark(382,138,17,tint)
	label("R A I D   R E P O R T",425,153,17,tint,mono)
	label("LEVEL %02d"%g.level,1058,153,19,MUTED,mono,2)
	label(g.outcome,377,247,83,PAPER,display)
	line(383,277,1058,277,LINE)
	var stats := [["Time on site",duration(g.RAID_TIME-g.remaining)],["Hostiles down",str(g.kills)],["Shots on target","%d / %d"%[g.hits,g.shots]],["Cases recovered",str(g.cargo.size())],["Cargo banked" if won else "Cargo lost","%d CR"%g.haul],["Stash","%d CR"%g.credits]]
	if g.boss:
		var hunt: String = Encounters.NAMES[g.boss.kind]+" bounty"
		stats.insert(5,[hunt,("%d CR"%g.bounty if won else "Lost") if g.bounty else "Unclaimed"])
	for i in stats.size():
		var y := 324+i*(38 if g.boss else 45)
		label(stats[i][0],383,y,22,MUTED,regular)
		label(stats[i][1],1058,y,23,tint if i==4 or i==5 and g.bounty>0 else PAPER,mono,2)
	line(383,585,1058,585,LINE)
	command("menu","Return to port",383,622,399,true,"[ ENTER ]")

func duration(seconds: float) -> String:
	var time := ceili(seconds)
	return "%02d:%02d"%[time/60,time%60]

func draw_map(bounds: Rect2, big: bool):
	draw_rect(bounds,Color("07171ef7"))
	draw_rect(bounds,LINE,false,1)
	var scale_map := bounds.size.x/Yard.SIZE.x
	var o := bounds.position
	for bridge in g.yard.bridges:
		var path := Rect2(o+bridge.position*scale_map,bridge.size*scale_map)
		draw_rect(path,Color("203439"))
		if big:
			var start := path.position+Vector2(path.size.x/2,0)
			draw_dashed_line(start,start+Vector2(0,path.size.y),Color("a49262"),2,6)
	for slip in g.yard.basins:
		var water := Rect2(o+slip.position*scale_map,slip.size*scale_map)
		draw_rect(water,Color("13415c"))
		if big:
			draw_rect(water,Color("307490"),false,1)
			for i in range(9,int(water.size.y),11):
				draw_dashed_line(water.position+Vector2(6,i),Vector2(water.end.x-6,water.position.y+i),Color("24516a"),1,8)
	for i in g.yard.cover.size():
		var wall: Rect2 = g.yard.cover[i]
		draw_rect(Rect2(o+wall.position*scale_map,wall.size*scale_map),g.yard.map_color(i))
	for crate in g.cases:
		if not crate.looted:
			var p: Vector2 = o+crate.p*scale_map
			if big:
				icon("case",p,GOLD)
			else:
				draw_rect(Rect2(p-Vector2(2.5,2.5),Vector2(5,5)),GOLD)
	for enemy in g.enemies:
		if enemy.boss:
			var marker: Vector2 = o+enemy.pos*scale_map
			boss_mark(marker,15 if big else 7)
			if big:
				outlined(Encounters.NAMES[enemy.kind].to_upper(),marker-Vector2(0,24),16,ACCENT)
		elif g.scan>0 or enemy.sees or enemy.memory>0 and enemy.pos.distance_to(g.pos)<585:
			draw_circle(o+enemy.pos*scale_map,4 if big else 2.7,enemy.tint)
	var ex: Vector2 = o+g.evac*scale_map
	draw_arc(ex,14 if big else 7,0,TAU,26,TEAL,2,true)
	draw_circle(ex,4 if big else 2,TEAL)
	var p: Vector2 = o+g.pos*scale_map
	var dir: Vector2 = g.aim*(10 if big else 5)
	draw_circle(p,12 if big else 6,Color("10242a"))
	draw_colored_polygon([p+dir*1.52,p-dir+dir.orthogonal()*.88,p-dir*.4,p-dir-dir.orthogonal()*.88],PAPER)
	if big:
		label("%s   /   LEVEL %02d"%[g.yard.layout.name.to_upper(),g.level],o.x,o.y-25,22,PAPER,mono)
		if g.boss:
			var sector: String = Encounters.SECTORS[Encounters.area_index(g.boss.kind)]
			label("%s   /   %s"%[Encounters.NAMES[g.boss.kind].to_upper(),sector.to_upper()],bounds.end.x,o.y-25,19,ACCENT,mono,2)
		icon("case",o+Vector2(12,bounds.size.y+36),GOLD)
		label("Cargo",o.x+34,bounds.end.y+42,18)
		icon("exit",o+Vector2(159,bounds.size.y+36),TEAL)
		label("Extraction",o.x+181,bounds.end.y+42,18)
		label("%d / 9 CASES      %d CR"%[g.cargo.size(),g.haul],bounds.end.x,bounds.end.y+42,19,GOLD,mono,2)
		if not g.yard.basins.is_empty():
			label("Shots cross open water. Use the striped bridges or the outer quays to cross on foot.",o.x,bounds.end.y+80,18,MUTED,regular)

func raid_hud():
	var spec: Dictionary = g.gun.spec
	if g.training:
		range_hud()
		weapon_hud(spec)
		return
	var collect: bool = g.haul==0
	var target: Vector2 = g.evac
	if collect:
		var dist := INF
		for crate in g.cases:
			if g.pos.distance_to(crate.p)<dist:
				target = crate.p
				dist = target.distance_to(g.pos)
	var distance: int = ceili(g.pos.distance_to(target)/44)
	var objective_color := GOLD if collect else TEAL
	var alert := RED if g.remaining<60 else PAPER
	if g.hurt>0 or g.hp<=25:
		draw_texture_rect(vignette,FULL,false,Color(.83,.055,.018,maxf(g.hurt*2,.23+.07*sin(g.clock*5) if g.hp<=25 else 0)))
	if g.hurt>0:
		draw_arc(MID,131,g.danger.angle()-.28,g.danger.angle()+.28,24,Color(RED,g.hurt*2.6),6,true)
	for enemy in g.enemies:
		if enemy.windup<=0 and enemy.burst==0 and enemy.charge_left<=0:
			continue
		var threat: Vector2 = get_viewport().canvas_transform*enemy.pos
		if not FULL.grow(-45).has_point(threat):
			var d := threat-MID
			var marker := MID+d/maxf(absf(d.x)/652,absf(d.y)/330)
			draw_set_transform(marker,d.angle())
			chevron(Vector2.ZERO,1,enemy.tint,12)
			chevron(Vector2(-8,0),1,enemy.tint,12)
			draw_set_transform(Vector2.ZERO)
	# Mission and timer.
	if g.drill>=0:
		target = g.enemies[0].pos if not g.enemies.is_empty() else g.pos
		objective_color = Raider.COLORS[g.drill]
		rect(30,28,305,85,PANEL)
		rect(30,28,4,85,ACCENT)
		label("PRACTICE",52,62,22)
		label("[ESC]  RETURN TO INTEL",52,93,17,MUTED,mono)
		if not g.boss and not g.enemies.is_empty():
			enemy_bar(g.enemies[0])
	else:
		rect(30,28,299,113,PANEL)
		rect(30,28,4,113,objective_color)
		icon("case" if collect else "exit",Vector2(62,54),objective_color)
		label("SEARCH A CASE" if collect else "REACH EXTRACTION",86,62,21,PAPER)
		label("CARGO    %d CR"%g.haul,53,93,17,GOLD,mono)
		label("%d M"%distance,309,93,17,objective_color,mono,2)
		threat_meter(53,123,g.threat)
		if g.exit_alert:
			label("EXIT ALERT",309,123,15,RED,mono,2)
		var timer_x := 1076 if g.boss else 720
		rect(timer_x-61,26,122,45,PANEL)
		label(duration(g.remaining),timer_x,58,27,alert,mono,1)
		draw_map(Rect2(1202,28,208,140.4),false)
		rect(1202,169,208,29,PANEL)
		label("%02d  %s"%[g.level,g.yard.layout.name.to_upper()],1212,189,14,MUTED,mono)
		label("[TAB]",1399,189,15,PAPER,mono,2)
		if g.boss:
			rect(30,147,299,40,PANEL)
			boss_mark(Vector2(54,167),10)
			label("BOUNTY" if g.bounty else Encounters.NAMES[g.boss.kind].to_upper(),75,173,16,PAPER,mono)
			label("+%d CR"%Encounters.BOUNTY,312,173,16,TEAL if g.bounty else GOLD,mono,2)
	if g.boss and g.boss.hp>0 and (g.drill>=0 or g.boss.memory>0 or g.boss.pos.distance_to(g.pos)<675):
		enemy_bar(g.boss)
	# Health and dodge recovery.
	rect(30,679,305,104,PANEL)
	var health_color := TEAL if g.hp>30 else RED
	icon("med",Vector2(57,709),health_color)
	label(str(g.hp),77,721,32,PAPER,display)
	label("[F]  MED  x%d"%g.meds,315,718,17,PAPER if g.meds else MUTED,mono,2)
	rect(49,733,267,8,Color("33454b"))
	rect(49,733,267.0*g.hp/g.max_hp,8,health_color)
	for i in range(1,5):
		rect(49+i*53.4,733,2,8,INK)
	label("[SPACE]  DODGE",49,767,15,MUTED,mono)
	rect(185,758,131,5,Color("384c51"))
	rect(185,758,131*(1-g.dash_cd/g.armory.stat(Armory.BOOTS)),5,TEAL if g.dash_cd<=0 else MUTED)
	if g.armory.module>=0:
		var mod_name: String = Armory.MODS[g.armory.module][0].to_upper()
		var tint := TEAL
		if g.armory.module==Armory.SONAR:
			mod_name += "  ACTIVE" if g.scan>0 else "  %.1fs"%g.scan_cd
		if g.lifeline_used:
			tint = GOLD if g.protection>0 else MUTED
			mod_name += "  %.1fs"%g.protection if g.protection>0 else "  SPENT"
		rect(30,634,218,40,PANEL)
		item_art(Armory.MODULES,g.armory.module,Vector2(53,653),Vector2(33,33))
		label(mod_name,80,660,16,tint,mono)
	var low := weapon_hud(spec)
	var projected: Vector2 = get_viewport().canvas_transform*target
	if not FULL.grow(-68).has_point(projected):
		var dir := projected-MID
		var edge := MID+dir/maxf(absf(dir.x)/633,absf(dir.y)/287)
		var top := 222 if edge.x>1148 else 139
		if edge.x<353 and g.drill<0:
			top = 212 if g.boss else 166
		edge.y = clampf(edge.y,top,642)
		draw_circle(edge,21,PANEL)
		draw_arc(edge,20,0,TAU,32,objective_color,1.5,true)
		draw_set_transform(edge,dir.angle())
		chevron(Vector2(5,0),1,objective_color,9)
		draw_set_transform(Vector2.ZERO)
	else:
		if g.drill<0 and target.distance_to(g.pos)>84:
			outlined("CARGO" if collect else "EXTRACT",projected-Vector2(0,59 if collect else 136),15,objective_color)
	var prompt := ""
	var progress := 0.0
	var tint := PAPER
	if g.extraction>0:
		prompt = "EXTRACTING   %.1f"%maxf(0,g.EVAC_TIME-g.extraction)
		progress = g.extraction/g.EVAC_TIME
		tint = TEAL
	elif g.case_index!=-1:
		prompt = "HOLD  [E]  TO SEARCH"
		progress = g.searching/g.search_duration()
		tint = GOLD
	elif g.heal>0:
		prompt = "HEALING"
		progress = 1-g.heal/g.armory.stat(Armory.TRAUMA)
		tint = TEAL
	elif g.reload_time>0:
		prompt = "RELOADING"
		progress = 1-g.reload_time/spec.reload
	elif low:
		prompt = "[R]  RELOAD" if g.gun.reserve else "[Q]  SWAP"
		tint = GOLD
	if prompt!="":
		rect(600,583,240,42,PANEL)
		label(prompt,720,609,18,tint,mono,1)
		rect(600,622,240*progress,3,tint)
	if g.message_time>0:
		outlined(g.message,Vector2(720,129),19,Color(g.message_color,minf(1,g.message_time*3)))
	if g.drill<0 and not g.map_open and g.remaining>g.RAID_TIME-7 and g.message_time==0:
		outlined("WASD  MOVE     LMB  FIRE     RMB  FOCUS     R  RELOAD",Vector2(720,745),16,PAPER)
	if g.map_open and g.drill<0:
		draw_rect(FULL,Color("031016ba"))
		draw_map(Rect2(300,110,840,567),true)
		return
	reticle()

func range_hud():
	rect(30,28,312,85,PANEL)
	rect(30,28,4,85,ACCENT)
	label("FIRING RANGE",52,63,23,PAPER)
	label("[ESC]  RETURN TO ARMORY" if g.range_preview>=0 else "[ESC]  RETURN TO PORT",52,92,17,MUTED,mono)
	rect(1123,28,287,85,PANEL)
	label("TARGETS  %d"%g.kills,1143,62,19,PAPER,mono)
	label("HITS  %d/%d"%[g.hits,g.shots],1143,93,17,TEAL,mono)
	label("%d%%"%roundi(100.0*g.hits/maxi(1,g.shots)),1390,88,41,PAPER,display,2)
	for i in Arsenal.GUNS.size():
		var x := 30+i*132
		var color := INK if i==g.slot else MUTED
		rect(x,694,126,88,ACCENT if i==g.slot else PANEL)
		item_art(Armory.WEAPONS,i,Vector2(x+63,724),Vector2(108,44))
		label("[%d] %s"%[i+1,Arsenal.GUNS[i].name],x+63,770,15,color,mono,1)
	if g.reload_time>0:
		outlined("RELOADING",Vector2(720,606),18,GOLD)
	elif g.training_clock<8:
		outlined("LMB  FIRE      RMB  FOCUS      R  RELOAD",Vector2(720,147),16,PAPER)
	reticle()

func weapon_hud(spec: Dictionary) -> bool:
	rect(1105,679,305,104,PANEL)
	item_art(Armory.WEAPONS,g.gun.id,Vector2(1178,706),Vector2(114,44))
	var low: bool = g.gun.mag<=maxi(1,spec.clip/5)
	label("%02d"%g.gun.mag,1315,727,46,GOLD if low else PAPER,display,2)
	label("/ INF" if g.training else "/ %03d"%g.gun.reserve,1389,725,20,MUTED,mono,2)
	label(spec.name,1125,765,19,PAPER)
	label("[Q] "+g.weapons[(g.slot+1)%g.weapons.size()].spec.name,1389,764,16,MUTED,mono,2)
	var width: float = 267.0/spec.clip
	for i in spec.clip:
		rect(1125+width*i,735,width-1.5,6,(GOLD if low else PAPER) if i<g.gun.mag else Color("38474c"))
	return low

func reticle():
	var player: Vector2 = get_viewport().canvas_transform*g.pos
	var gap := clampf(6+g.spread()*player.distance_to(mouse)*.72,6,50)
	var wall: Vector2 = g.yard.clip(g.pos,get_viewport().canvas_transform.affine_inverse()*mouse)
	var stop: Vector2 = get_viewport().canvas_transform*wall
	if stop.distance_to(mouse)>9:
		draw_circle(stop,5,INK)
		draw_arc(stop,3,0,TAU,16,GOLD,1.6,true)
	var cross_color := GOLD if g.gun.mag==0 else PAPER
	for i in 4:
		var direction := Vector2.from_angle(i*PI/2)
		var a := mouse+direction*gap
		draw_line(a-direction, a+direction*10,Color("061119ed"),4,true)
		draw_line(a,a+direction*9,cross_color,2,true)
		if g.hitmarker>0:
			var d := direction.rotated(PI/4)
			var size: float = 9+5*g.hitmarker/.19
			draw_line(mouse+d*size,mouse+d*(size+8),RED if g.lethal else Color.WHITE,3,true)
	draw_circle(mouse,3,INK)
	draw_circle(mouse,1.65,TEAL if g.focus>.5 else PAPER)
	if g.reload_time>0:
		draw_arc(mouse,26,-PI/2,-PI/2+TAU*(1-g.reload_time/g.gun.spec.reload),36,GOLD,2,true)

func armory_page():
	var a: Armory = g.armory
	draw_rect(FULL,Color("031116ac"))
	rect(96,38,1248,734,Color("091921fa"))
	rect(96,38,1248,4,ACCENT)
	mark(134,75,28,ACCENT)
	label("ARMORY",191,114,57,PAPER,display)
	label("STASH",1145,100,17,MUTED,mono,2)
	label("%d CR"%g.credits,1302,103,28,GOLD,mono,2)
	line(136,190,1304,190,LINE)
	for t in Armory.TABS.size():
		var x := 136+t*214
		var hover := area("tab/"+str(t),Rect2(x,137,204,54))
		var selected := t==a.tab
		if selected or hover:
			rect(x,137,204,53,Color("223940") if hover else Color("162e36"))
		if selected:
			rect(x,187,204,4,ACCENT)
		label(Armory.TABS[t].to_upper(),x+15,171,20,PAPER if selected or hover else MUTED)
		label(a.progress(t),x+188,170,16,ACCENT if selected else MUTED,mono,2)
	label(["Try any weapon before buying.","Upgrades apply to every raid.","Equip one module at a time."][a.tab],1303,169,19,MUTED,regular,2)
	for i in a.count_for(a.tab):
		armory_item(a,i)
	armory_detail(a,a.selection[a.tab])
	line(136,691,1304,691,LINE)
	var back := area("back",Rect2(132,702,179,54))
	chevron(Vector2(145,728),-1,ACCENT if back else PAPER)
	label("Back",168,737,23,ACCENT if back else PAPER)
	label("[ESC]",234,735,16,MUTED,mono)
	var mod: String = Armory.MODS[a.module][0].to_upper() if a.module>=0 else "NO MODULE"
	label("EQUIPPED",766,734,16,TEAL,mono)
	label("%s   /   %s   /   %s"%[Arsenal.GUNS[a.primary].name,Arsenal.GUNS[a.sidearm].name,mod],1304,735,18,PAPER,mono,2)

func armory_item(a: Armory,i: int):
	var tall := a.tab==Armory.MODULES
	var x := 136+i%2*316
	var y := 210+i/2*(236 if tall else 118)
	var h := 226 if tall else 108
	var box := Rect2(x,y,306,h)
	var hover := area("select/"+str(i),box)
	var selected: bool = a.selection[a.tab]==i
	draw_rect(box,Color("31332f") if selected else Color("223a43") if hover else Color("10262f"))
	draw_rect(box,ACCENT if selected else MUTED if hover else Color("263b42"),false,2 if selected else 1)
	if selected:
		rect(x,y,5,h,ACCENT)
	var text_x := x+144 if a.tab==Armory.WEAPONS else x+108
	var text_y := y+48
	if tall:
		item_art(a.tab,i,Vector2(x+153,y+83),Vector2(138,138))
		text_x = x+153
		text_y = y+177
	elif a.tab==Armory.WEAPONS:
		item_art(a.tab,i,Vector2(x+73,y+52),Vector2(116,69))
	else:
		item_art(a.tab,i,Vector2(x+56,y+54),Vector2(82,82))
	var align := 1 if tall else 0
	label(a.name_of(i),text_x,text_y,22 if tall else 20,PAPER,bold,align)
	var price := a.cost(i)
	var status := "%d CR"%price
	var tint := GOLD
	if a.equipped(i):
		status = "EQUIPPED"
		tint = TEAL
	elif price==0:
		status = "MAX RANK" if a.tab==Armory.GEAR else "OWNED"
		tint = TEAL if a.tab==Armory.GEAR else MUTED
	if a.tab==Armory.GEAR:
		for rank in 3:
			rect(text_x+rank*22,text_y+17,18,6,TEAL if rank<a.ranks[i] else Color("41535b"))
		text_x += 78
	label(status,text_x,text_y+26,16,tint,mono,align)

func armory_detail(a: Armory,i: int):
	var price := a.cost(i)
	var weapons := a.tab==Armory.WEAPONS
	var gear := a.tab==Armory.GEAR
	var title := a.name_of(i).to_upper()
	var category := "PERMANENT GEAR" if gear else "MODULE"
	if weapons:
		category = "SIDEARM" if i in Arsenal.SIDEARMS else "PRIMARY"
	rect(782,210,522,462,Color("10262f"))
	rect(782,210,522,188,Color("17323c"))
	for j in 16:
		line(802+j*32,210,802+j*32,398,Color("9dcde00d"))
	for j in 6:
		line(782,224+j*32,1304,224+j*32,Color("9dcde00d"))
	label(category,803,238,15,MUTED,mono)
	if a.equipped(i):
		label("EQUIPPED",1282,238,15,TEAL,mono,2)
	item_art(a.tab,i,Vector2(1043,311),Vector2(385,149))
	label(title,806,449,43,PAPER,display)
	var action_text := "Buy & equip"
	var active := true
	if weapons:
		var gun: Dictionary = Arsenal.GUNS[i]
		label(gun.type.to_upper(),1281,446,16,MUTED,mono,2)
		var damage := str(gun.damage)
		if gun.pellets>1:
			damage += " x %d"%gun.pellets
		var stats := [damage,str(gun.clip),"%.2fs"%(gun.reload*a.reload_factor())]
		for j in 3:
			var x := 808+166*j
			label(["DAMAGE","CAPACITY","SHELL" if i==Arsenal.BREAKER else "RELOAD"][j],x,543,15,MUTED,mono)
			label(stats[j],x,573,23,PAPER,bold)
		if a.equipped(i):
			active = false
			action_text = "Equipped"
		elif price==0:
			action_text = "Equip"
	elif gear:
		var track: Array = Armory.TRACKS[i]
		var level: int = a.ranks[i]
		label(track[1],807,482,20,PAPER,regular)
		for j in 4:
			var x := 807+j*121
			var c := TEAL if level>=j else GOLD if level+1==j else MUTED
			rect(x,509,108,3,c if j<=level+1 else LINE)
			label("BASE" if j==0 else "RANK %d"%j,x,537,15,c,mono)
			label(track[4]%track[3][j],x,568,22,PAPER if level>=j else c)
		action_text = "Upgrade to rank %d"%(level+1) if level<3 else "Max rank"
		active = level<3
	else:
		label("ACTIVE MODULE",808,544,15,MUTED,mono)
		label(Armory.MODS[a.module][0] if a.module>=0 else "Empty slot",808,573,22,TEAL)
		if price==0:
			action_text = "Unequip" if a.equipped(i) else "Equip"
	if not gear:
		var notes: Array = Armory.NOTES[i] if weapons else Armory.MODS[i].slice(2)
		for j in 2:
			label(notes[j],807,480+j*25,20,PAPER,regular)
	var w := 306 if weapons else 474
	var available: bool = active and price<=g.credits
	var hover := available and area("purchase",Rect2(806,599,w,53))
	var ink := INK if available else MUTED
	rect(806,599,w,53,PAPER if hover else ACCENT if available else Color("223942"))
	if price>g.credits:
		action_text = "Need %d more"%(price-g.credits)
	label(action_text,823,633,20,ink)
	if price>0:
		label("%d CR"%price,806+w-17,633,18,INK if available else GOLD,mono,2)
	if weapons:
		var test_hover := area("try",Rect2(1123,599,157,53))
		draw_rect(Rect2(1123,599,157,53),TEAL if test_hover else LINE,false,2)
		label("Try in range",1201,633,20,TEAL if test_hover else PAPER,bold,1)

func boss_mark(p: Vector2, r: float):
	draw_set_transform(p,0,Vector2.ONE*r)
	draw_colored_polygon([Vector2(0,-1.25),Vector2(1.2,0),Vector2(0,1.25),Vector2(-1.2,0)],ACCENT)
	draw_colored_polygon([Vector2(-.67,-.31),Vector2(-.29,-.06),Vector2(0,-.54),Vector2(.29,-.06),Vector2(.67,-.31),Vector2(.44,.4),Vector2(-.44,.4)],INK)
	draw_set_transform(Vector2.ZERO)

func enemy_bar(e: Raider):
	rect(459,26,522,74,PANEL)
	var color := e.tint
	if e.boss:
		boss_mark(Vector2(486,53),12)
	label(Encounters.NAMES[e.kind].to_upper(),510 if e.boss else 480,61,22)
	if e.boss:
		label("PHASE 2" if e.enraged else "PHASE 1",778,60,17,color,mono,1)
	label("%d / %d"%[e.hp,e.max_hp],961,60,16,MUTED,mono,2)
	rect(479,75,482,9,Color("39454c"))
	rect(479,75,482.0*e.hp/e.max_hp,9,color)
	if e.boss:
		rect(719,73,3,13,INK)

func hostile_art(id: int, center: Vector2, extent: float):
	var region: Rect2 = Encounters.REGIONS[id-Raider.HOUND]
	var size := region.size*(extent/maxf(region.size.x,region.size.y))
	var dest := Rect2(center-size*.5,size)
	draw_texture_rect_region(HOSTILES,Rect2(dest.position+Vector2(3,5),size),region,Color(.01,.02,.03,.55))
	draw_texture_rect_region(HOSTILES,dest,region)

func intel_page():
	var id: int = g.intel_kind
	var index := id-Raider.HOUND
	var area := Encounters.area_index(id)
	var boss := id>=Raider.BRASSJAW
	var hue: Color = Raider.COLORS[id]
	var level: int = g.extractions+1
	var next := Encounters.next_boss_level(level)
	var upcoming := Encounters.boss_for(next)
	draw_rect(FULL,Color("031116ac"))
	rect(96,38,1248,734,Color("091921fa"))
	rect(96,38,1248,4,ACCENT)
	mark(134,75,28,ACCENT)
	label("ENEMY INTEL",191,114,57,PAPER,display)
	label("LEVEL %02d"%level,1303,78,17,MUTED,mono,2)
	label(("ACTIVE BOSS   /   " if next==level else "LEVEL %02d BOSS   /   "%next)+Encounters.NAMES[upcoming].to_upper(),1303,112,23,GOLD,bold,2)
	line(136,140,1304,140,LINE)
	label("SPECIALISTS",136,179,19,MUTED,mono)
	label("AREA BOSSES",136,432,19,MUTED,mono)
	label("+%d CR ON EXTRACTION"%Encounters.BOUNTY,754,432,16,GOLD,mono,2)
	for i in 6:
		var kind := Raider.HOUND+i
		var x := 136+i%3*210
		var y := 195 if i<3 else 448
		var box := Rect2(x,y,199,209)
		var hover := area("enemy/"+str(kind),box)
		var active := kind==id
		draw_rect(box,Color("21333b") if hover or active else Color("10252d"))
		var color: Color = Raider.COLORS[kind]
		draw_rect(box,color if active else MUTED if hover else LINE,false,2 if active else 1)
		if active:
			rect(x,y,199,4,color)
		if kind==upcoming:
			boss_mark(Vector2(x+21,y+23),10)
		hostile_art(kind,Vector2(x+100,y+89),137)
		label(Encounters.NAMES[kind].to_upper(),x+100,y+190,21,color if active else PAPER,bold,1)
	rect(788,160,516,497,Color("10262f"))
	rect(788,160,516,201,Color("162e37"))
	for j in 16:
		line(805+j*32,160,805+j*32,361,Color("9dcde00d"))
	for j in 6:
		line(788,178+j*32,1304,178+j*32,Color("9dcde00d"))
	hostile_art(id,Vector2(1046,260),179)
	label(Encounters.SECTORS[area].to_upper() if boss else "PORT 07",808,188,15,MUTED,mono)
	label("%d HP"%Raider.HEALTH[id],1284,188,16,hue,mono,2)
	label(Encounters.NAMES[id].to_upper(),814,418,48,PAPER,display)
	label(Encounters.ROLES[index].to_upper(),1280,415,17,hue,mono,2)
	for i in 3:
		label(Encounters.TIPS[index][i],815,461+27*i,21,PAPER,regular)
	label("Uses your loadout. No loot or level progress.",815,561,18,MUTED,regular)
	command("practice","Practice",814,580,464,true,"[ ENTER ]")
	line(136,688,1304,688,LINE)
	var back := area("back",Rect2(132,702,179,54))
	chevron(Vector2(145,728),-1,ACCENT if back else PAPER)
	label("Back",168,737,23,ACCENT if back else PAPER)
	label("[ESC]",234,735,16,MUTED,mono)
	label("Extract to level up. An optional boss patrols the port every third level.",1303,735,19,MUTED,regular,2)
