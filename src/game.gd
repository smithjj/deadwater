extends Node2D

const Yard = preload("res://src/yard.gd")
const Arsenal = preload("res://src/arsenal.gd")
const Armory = preload("res://src/armory.gd")
const Raider = preload("res://src/enemy.gd")
const Encounters = preload("res://src/encounters.gd")
const Sound = preload("res://src/sound.gd")
const Stage = preload("res://src/stage.gd")
const HUD = preload("res://src/hud.gd")
const MID := Vector2(720,405)
const EVAC_TIME := 3.5
const RAID_TIME := 300.0
const HOSTILE_SPEED_SCALE := 1.25
const BURST_SPEED := 630.0
const HURT_DURATION := .42
const HIT_GRACE := .10
const BASE_ZOOM := 1.125

var yard := Yard.new()
var sound := Sound.new()
var stage := Stage.new()
var hud := HUD.new()
var screen := "menu"
var page := ""
var armory := Armory.new()
var range_preview := -1
var lifeline_used := false
var protection := 0.0
var scan := 0.0
var scan_cd := 0.0
var credits := 0
var extractions := 0
var level := 1
var threat := 1
var exit_alert := false
var boss: Raider
var bounty := 0
var intel_kind := Raider.BRASSJAW
var drill := -1
var volume := 80
var shake := 80
var ambience := true
var autosave := true
var locker_path := "user://locker.cfg"
var save_error := false
var training := false
var training_clock := 0.0
var clock := 0.0
var remaining := RAID_TIME
var evac := Vector2.ZERO
var extraction := 0.0
var case_index := -1
var searching := 0.0
var cases := []
var cargo := []
var haul := 0
var kills := 0
var shots := 0
var hits := 0
var outcome := ""
var enemies := []
var rounds := []
var drops := []
var weapons := []
var slot := 0
var gun: Arsenal.Weapon
var hp := 100
var max_hp := 100
var meds := 2
var pos := Vector2.ZERO
var velocity := Vector2.ZERO
var aim := Vector2.RIGHT
var cursor := MID
var phase := 0.0
var foot := 0.0
var focus := 0.0
var dash := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var heal := 0.0
var reload_time := 0.0
var switch_time := 0.0
var hitmarker := 0.0
var lethal := false
var hurt := 0.0
var danger := Vector2.ZERO
var next_brass := 0.0
var lead := Vector2.ZERO
var kick := Vector2.ZERO
var trauma := 0.0
var zoom := 1.0
var freeze := 0.0
var fire_buffer := 0.0
var trigger := false
var hold_block := true
var interact := false
var map_open := false
var message := ""
var message_time := 0.0
var message_color := Color.WHITE
var late_wave := false

func _ready():
	Engine.max_fps = 165
	Input.use_accumulated_input = false
	load_locker()
	add_child(sound)
	sound.levels(volume,ambience)
	add_child(yard)
	stage.g = self
	add_child(stage)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.g = self
	layer.add_child(hud)
	set_screen("menu")
	if "--armory" in OS.get_cmdline_user_args():
		page = "armory"
	elif "--intel" in OS.get_cmdline_user_args():
		action("intel")

func load_locker():
	var file := ConfigFile.new()
	if file.load(locker_path)!=OK:
		return
	credits = file.get_value("locker","credits",0)
	extractions = file.get_value("locker","extractions",0)
	armory.read(file)
	volume = file.get_value("settings","volume",80)
	shake = file.get_value("settings","shake",80)
	ambience = file.get_value("settings","ambience",true)

func save_locker():
	if not autosave:
		return
	var file := ConfigFile.new()
	file.set_value("locker","credits",credits)
	file.set_value("locker","extractions",extractions)
	armory.write(file)
	file.set_value("settings","volume",volume)
	file.set_value("settings","shake",shake)
	file.set_value("settings","ambience",ambience)
	save_error = file.save(locker_path)!=OK

func set_screen(next: String):
	screen = next
	page = ""
	hold_block = true
	trigger = false
	interact = false
	map_open = false
	fire_buffer = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if screen=="raid" else Input.MOUSE_MODE_VISIBLE
	yard.visible = screen!="menu"
	stage.visible = yard.visible
	hud.buttons.clear()
	hud.queue_redraw()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen=="raid":
		set_screen("pause")

func action(key: String):
	sound.play("click",-14)
	match key:
		"deploy":
			save_locker()
			begin()
		"range":
			begin(true)
		"intel":
			page = "intel"
			intel_kind = Encounters.boss_for(Encounters.next_boss_level(extractions+1))
		"practice":
			begin(false,-1,intel_kind)
		"retry":
			if drill>=0:
				begin(false,-1,drill)
		"try":
			begin(true,armory.selection[Armory.WEAPONS])
		"purchase":
			if screen=="menu" and page=="armory":
				var paid := armory.apply_selection(credits)
				if paid>=0:
					credits -= paid
					sound.play("pick" if paid>0 else "rack",-8)
					save_locker()
		"back":
			page = ""
			save_locker()
		"quit":
			save_locker()
			get_tree().quit()
		"resume":
			set_screen("raid")
		"retreat":
			finish("ABANDONED")
		"menu":
			leave_raid()
		"next","prev":
			var choices := armory.primaries()
			var index := choices.find(armory.primary)
			armory.primary = choices[posmod(index+(1 if key=="next" else -1),choices.size())]
			save_locker()
			sound.play("mag",-13)
		"volume+","volume-":
			volume = clampi(volume + (10 if key=="volume+" else -10),0,100)
			sound.levels(volume,ambience)
		"shake+","shake-":
			shake = clampi(shake + (10 if key=="shake+" else -10),0,100)
		"ambience":
			ambience = not ambience
			sound.levels(volume,ambience)
		"fullscreen":
			get_window().mode = Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"guide","armory","settings","confirm":
			page = key
		_:
			if page=="intel" and key.begins_with("enemy/"):
				intel_kind = clampi(key.get_slice("/",1).to_int(),Raider.HOUND,Raider.KILN)
			if page=="armory":
				var index := key.get_slice("/",1).to_int()
				if key.begins_with("tab/") and index>=0 and index<Armory.TABS.size():
					armory.tab = index
				elif key.begins_with("select/") and index>=0 and index<armory.count_for(armory.tab):
					armory.selection[armory.tab] = index
	hud.buttons.clear()

func leave_raid():
	set_screen("menu")
	if drill>=0:
		page = "intel"
		drill = -1
	if training and range_preview>=0:
		page = "armory"
		range_preview = -1

func _input(event):
	if screen=="raid" and (event is InputEventMouseMotion or event is InputEventMouseButton):
		point_at(event.position)
	if event is InputEventKey and event.is_pressed() and not event.echo:
		if event.keycode==KEY_F11:
			action("fullscreen")
			return
		if event.keycode==KEY_ESCAPE:
			if page!="":
				action("back")
			elif screen=="raid":
				if training or drill>=0:
					leave_raid()
				else:
					set_screen("pause")
			elif screen=="pause":
				set_screen("raid")
			elif screen=="result":
				leave_raid()
			return
		if page=="intel":
			match event.keycode:
				KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
					var change := -1 if event.keycode in [KEY_LEFT,KEY_A] else 1
					action("enemy/"+str(Raider.HOUND+posmod(intel_kind-Raider.HOUND+change,6)))
				KEY_UP, KEY_DOWN, KEY_TAB:
					action("enemy/"+str(Raider.HOUND+posmod(intel_kind-Raider.HOUND+3,6)))
				KEY_ENTER, KEY_KP_ENTER: action("practice")
		elif page=="armory":
			var i: int = armory.selection[armory.tab]
			var count := armory.count_for(armory.tab)
			match event.keycode:
				KEY_TAB:
					action("tab/"+str((armory.tab+1)%3))
				KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
					var delta: int = {KEY_LEFT:-1, KEY_RIGHT:1, KEY_UP:-2, KEY_DOWN:2}[event.keycode]
					action("select/"+str(posmod(i+delta,count)))
				KEY_ENTER, KEY_KP_ENTER: action("purchase")
				KEY_T:
					if armory.tab==Armory.WEAPONS:
						action("try")
		elif screen=="menu" and page=="":
			match event.keycode:
				KEY_ENTER, KEY_KP_ENTER: action("deploy")
				KEY_LEFT, KEY_A: action("prev")
				KEY_RIGHT, KEY_D: action("next")
				KEY_H: action("guide")
				KEY_U: action("armory")
				KEY_B: action("intel")
		elif screen=="result" and event.keycode==KEY_ENTER:
			action("retry" if drill>=0 else "menu")
		elif screen=="raid":
			match event.physical_keycode:
				KEY_R: start_reload()
				KEY_Q: switch_weapon((slot+1)%weapons.size())
				KEY_1: switch_weapon(0)
				KEY_2: switch_weapon(1)
				KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
					if training:
						switch_weapon(event.physical_keycode-KEY_1)
				KEY_SPACE: evade()
				KEY_F: mend()
	if event is InputEventMouseButton and event.pressed:
		if screen=="raid":
			if event.button_index==MOUSE_BUTTON_LEFT:
				fire_buffer = .145
				hold_block = false
			if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				switch_weapon(posmod(slot+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),weapons.size()))
		elif event.button_index==MOUSE_BUTTON_LEFT:
			var key: String = hud.button_at(event.position)
			if key!="":
				action(key)

func begin(practice := false, preview := -1, opponent := -1):
	level = extractions+1
	threat = 1 if practice or opponent>=0 else Encounters.threat_for(level)
	exit_alert = false
	boss = null
	bounty = 0
	drill = opponent
	training = practice
	range_preview = preview if practice else -1
	lifeline_used = false
	protection = 0
	scan = 0
	scan_cd = 0
	training_clock = 0
	# Duel drills always use the same sightlines, independent of campaign level.
	yard.configure(1 if training or drill>=0 else level,training)
	pos = yard.layout.start
	velocity = Vector2.ZERO
	lead = Vector2.ZERO
	kick = Vector2.ZERO
	danger = Vector2.ZERO
	trauma = 0
	freeze = 0
	zoom = BASE_ZOOM
	focus = 0
	aim = Vector2.RIGHT
	phase = 0
	foot = 0
	dash = 0
	dash_cd = 0
	heal = 0
	switch_time = 0
	reload_time = 0
	hitmarker = 0
	hurt = 0
	next_brass = 0
	shots = 0
	hits = 0
	haul = 0
	kills = 0
	message_time = 0
	outcome = ""
	remaining = RAID_TIME
	late_wave = false
	max_hp = armory.stat(Armory.LINING)
	hp = max_hp
	meds = armory.stat(Armory.MEDIC)
	slot = 0
	evac = yard.layout.exits.pick_random()
	extraction = 0
	searching = 0
	case_index = -1
	cargo.clear()
	drops.clear()
	rounds.clear()
	cases.clear()
	enemies.clear()
	stage.reset()
	if training:
		pos = Vector2(1234,1060)
		weapons = []
		for i in Arsenal.GUNS.size():
			weapons.append(armory.weapon(i))
		slot = range_preview if range_preview>=0 else armory.primary
		gun = weapons[slot]
		for p in [Vector2(1410,932),Vector2(1586,1070),Vector2(1762,894),Vector2(1720,1230)]:
			enemies.append(Raider.new(p,0))
		set_screen("raid")
		update_view(0)
		sound.play("rack",-9)
		return
	weapons = [armory.weapon(armory.primary),armory.weapon(armory.sidearm)]
	gun = weapons[slot]
	gun.reserve += gun.spec.clip*armory.stat(Armory.RIG)
	if drill>=0:
		var area := Encounters.area_index(drill)
		pos = Encounters.DRILL_STARTS[area]
		var fighter := Raider.new(yard.layout.bosses[area],drill)
		fighter.facing = fighter.pos.angle_to_point(pos)
		fighter.delay = .44
		enemies.append(fighter)
		if fighter.boss:
			boss = fighter
		set_screen("raid")
		update_view(0)
		sound.play("ready",-13)
		return
	var rewards := Arsenal.SALVAGE.duplicate()
	rewards.shuffle()
	var locations: Array = yard.layout.cases.slice(1)
	locations.shuffle()
	locations.push_front(yard.layout.cases[0])
	for i in 9:
		cases.append({"p":locations[i],"item":rewards[i],"looted":false})
	var encounter := Encounters.boss_for(level)
	if encounter>=0:
		boss = Raider.new(yard.layout.bosses[Encounters.area_index(encounter)],encounter)
		enemies.append(boss)
	var roster := Encounters.roster(level)
	for i in yard.layout.posts.size():
		if boss and boss.pos.distance_to(yard.layout.posts[i])<370:
			continue
		enemies.append(Raider.new(yard.layout.posts[i],roster[i]))
	deploy_support()
	set_screen("raid")
	update_view(0)
	sound.play("ready",-13)

func finish(reason: String):
	if screen!="raid" and screen!="pause":
		return
	outcome = reason
	if drill>=0:
		sound.play("success" if reason=="CLEARED" else "lost",-7)
	elif reason=="EXTRACTED":
		credits += haul+bounty
		extractions += 1
		sound.play("success",-6)
		save_locker()
	else:
		sound.play("lost",-6)
	set_screen("result")

func notice(msg: String, tint := Color("f6e8c7")):
	message = msg
	message_time = 2.15
	message_color = tint

func _process(dt):
	clock += dt
	sound.mix_menu(dt,screen=="menu")
	if screen=="raid":
		update_view(dt)
		stage.queue_redraw()
	hud.queue_redraw()

func point_at(screen_point: Vector2):
	# Sample the latest input event even if a press arrives between displayed frames.
	cursor = screen_point
	var world_point := get_viewport().canvas_transform.affine_inverse()*screen_point
	if pos.distance_squared_to(world_point)>1.0:
		aim = pos.direction_to(world_point)

func update_view(dt: float):
	var mouse := get_viewport().get_mouse_position()
	zoom = BASE_ZOOM+.107*focus
	var margin := MID/zoom-Vector2(171,140)
	var anchor := pos.clamp(margin,Yard.SIZE-margin)
	var cursor_offset := (mouse-MID)/zoom + anchor-pos
	lead = lead.lerp(cursor_offset.limit_length(520)*(.145+.26*focus),1-exp(-12*dt))
	var noise := Vector2.from_angle(randf()*TAU)*trauma
	var center := (anchor+lead).clamp(margin,Yard.SIZE-margin) + (kick+noise)*shake*.01
	get_viewport().canvas_transform = Transform2D(0,Vector2.ONE*zoom,0,MID-center*zoom)
	point_at(mouse)

func move_input() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()

func _physics_process(dt):
	if screen!="raid":
		return
	var holding := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not holding:
		hold_block = false
	trigger = holding and not hold_block
	interact = Input.is_physical_key_pressed(KEY_E)
	map_open = not training and Input.is_physical_key_pressed(KEY_TAB)
	tick(dt,move_input(),Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),Input.is_physical_key_pressed(KEY_SHIFT))

func tick(dt: float, move: Vector2, scoped: bool, sprint: bool):
	if freeze > 0:
		freeze -= dt
		return
	if not training and drill<0:
		remaining -= dt
	if remaining <= 0:
		remaining = 0
		finish("TIME EXPIRED")
		return
	for w in weapons:
		w.tick(dt)
	trauma = move_toward(trauma,0,dt*45)
	kick *= exp(-17*dt)
	message_time = maxf(0,message_time-dt)
	hitmarker = maxf(0,hitmarker-dt)
	hurt = maxf(0,hurt-dt)
	switch_time = maxf(0,switch_time-dt)
	dash_cd = maxf(0,dash_cd-dt)
	dash = maxf(0,dash-dt)
	protection = maxf(0,protection-dt)
	if armory.module==Armory.SONAR and not training:
		scan_cd -= dt
		scan = maxf(0,scan-dt)
		if scan_cd<=0:
			scan = 2.0
			scan_cd = 6.0
			sound.play("pick",-21,.68)
	focus = move_toward(focus,1 if scoped and dash<=0 else 0,dt*8)
	if next_brass>0:
		next_brass -= dt
		if next_brass<=0:
			sound.play("brass",-25)
	var speed := 243.0
	if sprint and not scoped and not trigger and gun.last_shot>.17:
		speed = 338.0
	speed *= 1-.41*focus
	if heal>0 or searching>0:
		speed *= .52
	if dash>0:
		velocity = dash_dir*735
	else:
		velocity = velocity.limit_length(340).move_toward(move*speed,dt*(2650 if move==Vector2.ZERO else 2020))
	var prev := pos
	pos = yard.move_body(pos,velocity*dt,18)
	if training:
		pos = pos.clamp(Yard.FIRING_LINE.position,Yard.FIRING_LINE.end)
	var step_length := pos.distance_to(prev)
	phase += step_length*.081
	foot += step_length
	if foot>67 and dash<=0:
		foot = 0
		sound.play("step",-19,randf_range(.92,1.08))
		stage.ripple(pos)
	tick_actions(dt)
	if training:
		training_clock += dt
		gun.reserve = gun.spec.pool
		for i in enemies.size():
			var target = enemies[i]
			target.flash = maxf(0,target.flash-dt)
			target.stun = maxf(0,target.stun-dt)
			if target.hp<=0 and target.stun<=0:
				target.hp = target.max_hp
			if i==3:
				target.pos = target.post+Vector2(128*sin(2.2*training_clock),0)
		stage.tick(dt)
		return
	for enemy in enemies:
		enemy.tick(self,dt)
		if screen!="raid":
			return
	if drill>=0 and enemies.is_empty():
		finish("CLEARED")
		return
	tick_rounds(dt)
	if screen!="raid":
		return
	if drill<0:
		tick_cargo(dt)
	stage.tick(dt)

func switch_weapon(index: int):
	if index==slot or index<0 or index>=weapons.size() or switch_time>.06:
		return
	gun.burst_left = 0
	reload_time = 0
	heal = 0
	switch_time = .19*armory.reload_factor()
	slot = index
	gun = weapons[slot]
	sound.play("rack",-11,1.15)

func evade():
	if dash_cd>0:
		return
	dash_dir = move_input()
	if dash_dir==Vector2.ZERO:
		dash_dir = aim
	dash = .157
	dash_cd = armory.stat(Armory.BOOTS)
	gun.burst_left = 0
	if armory.module==Armory.VOLT:
		var amount := mini(gun.reserve,mini(gun.spec.clip-gun.mag,ceili(gun.spec.clip*.5)))
		if amount>0:
			gun.mag += amount
			gun.reserve -= amount
			sound.play("rack",-11,1.25)
			notice("VOLT   +%d ROUNDS"%amount,Color("69f2d3"))
	heal = 0
	reload_time = 0
	sound.play("rush",-9)
	stage.ripple(pos)

func mend():
	if training:
		return
	if meds>0 and hp<max_hp and heal<=0 and dash<=0:
		heal = armory.stat(Armory.TRAUMA)
		gun.burst_left = 0
		reload_time = 0
		sound.play("mag",-10,.75)
	elif meds==0:
		notice("NO MEDKITS")
	elif hp==max_hp:
		notice("HEALTH FULL")

func start_reload():
	if reload_time>0 or gun.mag==gun.spec.clip or dash>0 or heal>0 or switch_time>0 or gun.burst_left>0:
		return
	if gun.reserve<=0:
		notice("NO RESERVE   /   Q  SWAP WEAPON")
		return
	reload_time = gun.spec.reload
	sound.play("mag",-9,.86)

func tick_actions(dt: float):
	if heal>0:
		heal -= dt
		if heal<=0:
			meds -= 1
			hp = mini(hp+60,max_hp)
			sound.play("heal",-10)
	if reload_time>0:
		reload_time -= dt
		if reload_time<=0:
			gun.refill()
			sound.play("rack",-8)
			if gun.id==2 and gun.mag<gun.spec.clip and gun.reserve>0:
				reload_time = gun.spec.reload
		elif reload_time<.32 and reload_time+dt>=.32 and gun.id!=2:
			sound.play("mag",-8,1.16)
	var wants_fire: bool = fire_buffer>0 or gun.burst_left>0 or (trigger and gun.spec.automatic)
	if wants_fire and switch_time<=0 and dash<=0 and gun.cooldown<=0:
		if fire_buffer>0:
			heal = 0
			if gun.mag>0:
				reload_time = 0
		if heal<=0 and reload_time<=0:
			if gun.mag>0:
				fire()
			else:
				if fire_buffer>0:
					sound.play("dry")
					if gun.reserve<=0:
						notice("EMPTY   /   Q  SWAP WEAPON")
				if gun.reserve>0:
					start_reload()
			fire_buffer = 0
	if gun.mag==0 and gun.reserve>0 and gun.last_shot>.16:
		start_reload()
	fire_buffer = maxf(0,fire_buffer-dt)

func spread() -> float:
	return gun.spread(focus,minf(1.35,velocity.length()/240))

func fire():
	var spec := gun.spec
	var cone := spread()
	gun.discharge(focus)
	shots += 1
	var pitch := .91+.18*gun.spin if gun.id==Arsenal.UNDERTOW else 1.0
	sound.report(spec.snd,-4.0 if gun.id!=1 else -5.5,pitch)
	next_brass = .22
	kick -= aim*spec.kick*(1.0-.45*focus)
	trauma = maxf(trauma,spec.kick*.39)
	var muzzle := yard.clip(pos,pos+aim*(33 if gun.id in Arsenal.SIDEARMS else 46))
	stage.blast(muzzle,aim,spec.kick,false,gun.id==Arsenal.MARLIN)
	if gun.id!=Arsenal.MARLIN:
		stage.eject(pos+aim*12,aim)
	var hearing_radius := (670.0 if gun.id==Arsenal.BREAKER else 600.0)+40*(threat-1)
	for enemy in enemies:
		if enemy.pos.distance_to(pos)<hearing_radius:
			enemy.hear(pos)
	var impacts := {}
	var clank := false
	for i in spec.pellets:
		# Stratify the shotgun pattern, keeping one pellet close to center.
		var factor := randf_range(-1,1)
		if spec.pellets>1:
			factor = (i+randf_range(.15,.85))*2.0/spec.pellets-1
		var dir := aim.rotated(factor*cone)
		var end := yard.clip(pos,pos+dir*spec.range)
		var length := pos.distance_to(end)
		var victim = null
		var rail := gun.id==Arsenal.MARLIN
		for enemy in enemies:
			if enemy.hp<=0:
				continue
			var to: Vector2 = enemy.pos-pos
			var along := to.dot(dir)
			if along<=0:
				continue
			var offset := to.cross(dir)
			var chord: float = enemy.radius*enemy.radius - offset*offset
			if chord<0:
				continue
			var contact := maxf(0,along-sqrt(chord))
			if rail and contact<length:
				impacts[enemy] = spec.damage
			elif contact<length:
				length = contact
				victim = enemy
		end = pos + dir*length
		stage.tracer(pos+dir*minf(length,39),end,spec.pellets>1,rail)
		if victim!=null:
			var scale := 1.0
			if gun.id==Arsenal.WAKE or spec.pellets>1:
				scale = clampf(1.52-length/spec.range,.53,1)
			impacts[victim] = impacts.get(victim,0)+roundi(spec.damage*scale)
		elif length < spec.range-.25:
			stage.impact(end,dir,false,4)
			clank = true
	if clank and impacts.is_empty():
		sound.play("wall",-17,1.0,.06,aim.x*320)
	if impacts.is_empty():
		return
	hits += 1
	lethal = false
	for enemy in impacts:
		var damage: int = impacts[enemy]
		enemy.struck(self,damage,aim)
		var dead: bool = enemy.hp<=0
		stage.impact(enemy.pos,aim,not training,18 if dead else 8)
		stage.number(enemy.pos,damage,dead)
		if dead:
			lethal = true
			kills += 1
			if training:
				enemy.stun = .72
				continue
			stage.fall(enemy,aim)
			enemies.erase(enemy)
			if armory.module==Armory.SIPHON and hp<max_hp:
				var gain := mini(max_hp-hp,6)
				hp += gain
				notice("SIPHON   +%d HP"%gain,Color("69f2d3"))
			if enemy.boss and drill<0:
				bounty = Encounters.BOUNTY
				notice("BOUNTY   +%d CR   /   EXTRACT TO BANK"%bounty,Color("ffca62"))
				sound.play("success",-8)
				stage.pulse(enemy.pos,160,enemy.tint)
			if drill<0:
				var med_interval := 3+Encounters.threat_for(level)/2
				drops.append({"p":enemy.pos,"med":enemy.boss or kills%med_interval==0})
	hitmarker = .19 if lethal else .12
	if lethal:
		freeze = .038 if gun.id in [Arsenal.BREAKER,Arsenal.MARLIN] else .023
		sound.play("kill",-10)
	else:
		sound.play("hit",-8)

func hostile_damage(kind: int) -> int:
	return roundi(Raider.DAMAGE[kind]*(1.0+.10*(threat-1)))

func enemy_fire(enemy: Raider, angle: float, speed := BURST_SPEED, audible := true):
	var dir := Vector2.from_angle(angle)
	var p := enemy.pos
	var muzzle := yard.clip(p,p+dir*41)
	if audible:
		if enemy.attack==Raider.BURST_FIRE:
			sound.report("hostile",-10-p.distance_to(pos)*.013,1.08-.12*enemy.kind,p.x-pos.x)
		else:
			sound.play("bolt",-6,1.2 if speed>900 else .75,.04,p.x-pos.x)
	stage.blast(muzzle,dir,4,true)
	if muzzle.distance_to(p)<40.9:
		stage.impact(muzzle,dir,false,5)
		return
	# Scale flight time inversely to keep each pattern's original reach.
	var reach := maxf(800.0,1.22*speed)
	speed *= HOSTILE_SPEED_SCALE
	rounds.append({"p":p+dir*19,"dir":dir,"damage":hostile_damage(enemy.kind),
		"speed":speed,"tint":enemy.tint,"life":reach/speed})

func detonate(enemy: Raider):
	var hit := false
	var direction := enemy.pos.direction_to(pos)
	for p in enemy.zones:
		stage.explosion(p,enemy.zone_radius,enemy.tint)
		if pos.distance_to(p)<enemy.zone_radius and yard.clear(p,pos):
			hit = true
	sound.play("slam",-6,.85 if enemy.boss else 1.14)
	# Multiple overlapping circles in the same volley only deal damage once.
	if hit:
		take_hit(hostile_damage(enemy.kind),direction)

func take_hit(damage: int, dir: Vector2):
	# A cluster of simultaneous impacts should give one readable hit.
	if dash>0 or protection>0 or screen!="raid" or hurt>HURT_DURATION-HIT_GRACE:
		return
	hp = maxi(0,hp-damage)
	danger = -dir
	hurt = HURT_DURATION
	kick += dir*6
	trauma = 4
	sound.play("hurt",-6)
	stage.impact(pos,dir,true,5)
	if hp==0 and armory.module==Armory.LIFELINE and not lifeline_used:
		lifeline_used = true
		protection = 1.5
		hp = 25
		sound.play("heal",-6)
		notice("LIFELINE   /   25 HP",Color("ffca62"))
	elif hp==0:
		finish("KILLED IN ACTION")

func tick_rounds(dt: float):
	for i in range(rounds.size()-1,-1,-1):
		var r = rounds[i]
		var a: Vector2 = r.p
		var b: Vector2 = a+r.dir*minf(dt,r.life)*r.get("speed",BURST_SPEED*HOSTILE_SPEED_SCALE)
		r.p = yard.clip(a,b)
		r.life -= dt
		var blocked := b.distance_to(r.p)>.05
		if dash<=0 and Geometry2D.get_closest_point_to_segment(pos,a,r.p).distance_to(pos)<17 and yard.clear(a,pos):
			r.life = 0
			take_hit(r.damage,r.dir)
			if screen!="raid":
				return
		elif blocked:
			stage.impact(r.p,r.dir,false,5)
		if blocked or r.life<=0:
			rounds.remove_at(i)

func search_duration() -> float:
	return armory.stat(Armory.PACK)

func tick_cargo(dt: float):
	for i in range(drops.size()-1,-1,-1):
		var drop = drops[i]
		if pos.distance_to(drop.p)<52 and yard.clear(pos,drop.p):
			var supply: int = weapons[0].spec.clip
			weapons[0].reserve += supply
			weapons[1].reserve += 6 if armory.sidearm==Arsenal.DART else 2
			if drop.med:
				meds += 1
			notice("+%d ROUNDS"%supply + ("   /   +1 MEDKIT" if drop.med else ""))
			sound.play("pick",-13)
			drops.remove_at(i)
	case_index = -1
	for i in cases.size():
		if not cases[i].looted and pos.distance_to(cases[i].p)<78 and yard.clear(pos,cases[i].p):
			case_index = i
			break
	if case_index>=0 and interact and dash<=0:
		searching += dt
		if searching>=search_duration():
			var crate = cases[case_index]
			crate.looted = true
			cargo.append(crate.item)
			haul += crate.item[1]
			case_index = -1
			searching = 0
			notice(crate.item[0].to_upper()+"   +%d CR"%crate.item[1],Color("ffca62"))
			sound.play("pick",-6)
			threat = Encounters.threat_for(level,cargo.size())
			if cargo.size()==1 and threat>=3:
				alert_patrols(pos,900)
			if cargo.size()%3==0:
				reinforce(pos)
				notice("REINFORCEMENTS   /   +%d CR"%crate.item[1],Color("ff9846"))
	else:
		searching = 0
	if remaining<60 and not late_wave:
		late_wave = true
		reinforce(pos)
		notice("ONE MINUTE LEFT",Color("ff7443"))
	if not exit_alert and threat>=2 and not cargo.is_empty() and pos.distance_to(evac)<710:
		exit_alert = true
		alert_patrols(evac,930)
		if threat>=3:
			reinforce(evac,true)
		notice("EXIT ALERT   /   GUARDS MOBILIZED",Color("ff7443"))
		sound.play("alert",-9)
	if not cargo.is_empty() and pos.distance_to(evac)<108:
		if extraction==0:
			sound.play("ready",-9)
			for enemy in enemies:
				if enemy.pos.distance_to(pos)<825:
					enemy.hear(pos)
		extraction += dt
		if extraction>=EVAC_TIME:
			finish("EXTRACTED")
	else:
		extraction = 0

func alert_patrols(point: Vector2, radius: float):
	# One report of a position, never continuous tracking through cover.
	for enemy in enemies:
		if not enemy.boss and not enemy.sees and enemy.pos.distance_to(point)<radius:
			enemy.hear(point)
			enemy.memory = maxf(enemy.memory,6.0)

func free_post(p: Vector2) -> bool:
	if not yard.open(p,34):
		return false
	for enemy in enemies:
		if p.distance_to(enemy.pos)<(370 if enemy.boss else 92):
			return false
	return true

func deploy_support():
	if threat<2:
		return
	# Back up the active exit first, then distribute pairs across the interior.
	var posts: Array = yard.layout.posts.slice(1,13)
	posts.shuffle()
	posts.push_front(yard.layout.posts[13+yard.layout.exits.find(evac)])
	var count := 0
	for post in posts:
		for i in 8:
			var p: Vector2 = post+Vector2.from_angle(i*TAU/8)*145
			if p.distance_to(pos)<710 or p.distance_to(evac)<150 or not free_post(p):
				continue
			if not yard.walkable(post,p,20):
				continue
			var kind: int = [Raider.SCOUT,Raider.RIFLE,Raider.HOUND][count%3]
			enemies.append(Raider.new(p,kind))
			count += 1
			break
		if count>=threat-1:
			return

func reinforce(destination: Vector2, guarding_exit := false):
	# Bring squads in from outside the view, on separate approaches.
	var spots: Array[Vector2] = []
	var view := get_viewport().get_visible_rect().grow(70)
	var camera := get_viewport().canvas_transform
	for i in 32:
		var dir := Vector2.from_angle(TAU*i/32)
		for radius in [610,790,980]:
			var p: Vector2 = pos+dir*radius
			if view.has_point(camera*p) or not free_post(p):
				continue
			spots.append(p)
			break
	spots.sort_custom(func(a,b): return a.distance_squared_to(destination)<b.distance_squared_to(destination))
	var members := [Raider.SCOUT,Raider.RIFLE]
	if threat>=4 and not guarding_exit:
		members.append(Raider.HOUND)
	var arrivals: Array[Vector2] = []
	for p in spots:
		if arrivals.size()>=members.size() or enemies.size()>=32:
			break
		if arrivals.any(func(other): return other.distance_to(p)<330):
			continue
		if yard.grid.get_id_path(yard.cell_for(p),yard.cell_for(destination)).is_empty():
			continue
		var enemy := Raider.new(p,members[arrivals.size()])
		enemy.hear(destination)
		enemy.memory = 11
		enemies.append(enemy)
		arrivals.append(p)
