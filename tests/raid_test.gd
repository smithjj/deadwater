extends SceneTree

const Game = preload("res://src/game.gd")
const Yard = preload("res://src/yard.gd")
const Raider = preload("res://src/enemy.gd")
const DT := 1.0/120.0
var game: Game
var failures := 0
var checks := 0

func _initialize():
	call_deferred("run_tests")

func check(ok: bool, summary: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",summary)

func step(count: int):
	for i in count:
		if game.screen=="raid":
			game.tick(DT,Vector2.ZERO,false,false)

func range_setup(index: int):
	# Firing tests use the same unobstructed lane on level 1.
	game.extractions = 0
	game.armory.primary = index
	game.begin()
	game.aim = Vector2.RIGHT
	game.enemies.clear()

func shop(tab: int, i: int):
	game.set_screen("menu")
	game.action("armory")
	game.action("tab/"+str(tab))
	game.action("select/"+str(i))
	game.action("purchase")

func map_tests():
	var yard := game.yard
	var a := Vector2(350,1750)
	var b := Vector2(350,1000)
	check(yard.clip(a,b).is_equal_approx(Vector2(350,1407)),"vertical segment clips to nearest edge")
	check(yard.clear(a,a+Vector2(270,0)),"clear line")
	check(not yard.clear(a,b),"line of sight blocked")
	var p: Vector2 = yard.layout.start
	for i in 110:
		p = yard.move_body(p,Vector2(0,-5),18)
	check(is_equal_approx(p.y,1425),"movement collision")
	var names := []
	for index in Yard.Layouts.MAPS.size():
		game.extractions = index
		game.begin()
		var map := yard.layout
		check(not names.has(map.name),"new location "+map.name)
		names.append(map.name)
		check(game.pos==map.start and game.evac in map.exits,"deployment "+map.name)
		check(game.cases.size()==9 and game.cases[0].p==map.cases[0],"nearby case "+map.name)
		check(map.posts.size()==16 and map.exits.size()==2,"patrol and exit counts")
		for point in [map.start]+map.exits+map.cases+map.posts+map.bosses:
			check(yard.open(point,18),"clear spawn "+map.name+str(point))
			check(yard.grid.get_point_path(yard.cell_for(map.start),yard.cell_for(point)).size()>0,"path "+map.name+str(point))
		for boss in map.bosses:
			check(yard.open(boss,34),"boss clearance "+map.name+str(boss))
		for dest in map.exits:
			p = map.start
			var target := p
			for i in 3600:
				if p.distance_to(dest)<10:
					break
				if i%8==0 or p.distance_to(target)<5:
					target = yard.waypoint(p,dest)
				p = yard.move_body(p,p.direction_to(target)*3.0,18)
			check(p.distance_to(dest)<10,"traverse "+map.name+" to exit "+str(dest)+" ended at "+str(p))
		var original := yard.walls.duplicate()
		game.begin(true)
		check(yard.basins.is_empty() and yard.training,"free firing range")
		game.begin()
		check(yard.walls==original and yard.layout==map,"return to "+map.name)
		print("Checked ",map.name," with ",yard.cover.size()," props and ",yard.basins.size()," slips")
	game.extractions = 4
	game.begin()
	check(yard.layout.name==names[0],"port rotation repeats")
	game.extractions = 2
	game.begin()
	# Fire across the north slip and try to move straight across it.
	a = Vector2(488,520)
	b = Vector2(488,940)
	check(yard.clear(a,b) and yard.clip(a,b)==b,"clear shot over water")
	check(not yard.walkable(a,b,18.1) and yard.waypoint(a,b)!=b,"navigate around water")
	for bridge in yard.bridges:
		var half := Vector2(0,bridge.size.y*.5)
		check(yard.walkable(bridge.get_center()-half,bridge.get_center()+half,22.1),"bridge open for bosses")
	p = a
	for i in 90:
		p = yard.move_body(p,Vector2(0,5),18)
	check(p.y==572,"quay edge stops movement")
	game.pos = b
	var hound := Raider.new(a,Raider.HOUND)
	game.enemies = [hound]
	for i in 1200:
		hound.tick(game,DT)
		if hound.windup>0:
			break
	check(hound.windup>0 and hound.pos.y>850,"hound crosses before rushing "+str(hound.pos))
	game.extractions = 0
	game.begin()

func projectile_tests():
	range_setup(0)
	for pattern in [[Raider.RIFLE,Raider.BURST_FIRE,630.0],[Raider.DEADEYE,Raider.SNIPE,1110.0],
			[Raider.SIREN,Raider.FAN,485.0],[Raider.KILN,Raider.RING,390.0]]:
		var shooter := Raider.new(game.pos,pattern[0])
		shooter.attack = pattern[1]
		shooter.lanes.assign([0.0])
		shooter.burst = 1
		shooter.volley(game)
		var shot: Dictionary = game.rounds.pop_back()
		var original: float = pattern[2]
		check(is_equal_approx(shot.speed,original*1.25),"faster pattern "+str(pattern[1]))
		check(is_equal_approx(shot.life*shot.speed,maxf(800,original*1.22)),"preserved range")
		check(shot.damage==Raider.DAMAGE[shooter.kind],"preserved damage")
	var source := Raider.new(Vector2(355,1250),Raider.RIFLE)
	game.enemy_fire(source,PI/2)
	game.tick_rounds(.8)
	check(game.rounds.is_empty() and game.hp==game.max_hp,"fast bullet cannot pass through cover")
	source.pos = game.pos+Vector2.RIGHT*210
	game.enemy_fire(source,PI)
	game.dash = .1
	game.tick_rounds(.30)
	check(game.rounds.size()==1 and game.hp==game.max_hp,"dash avoids fast round")
	game.dash = 0
	game.enemy_fire(source,PI)
	game.tick_rounds(.30)
	check(game.hp==game.max_hp-11,"swept hit at high speed")

func pressure_tests():
	range_setup(0)
	var guard := Raider.new(game.pos+Vector2(520,0),Raider.RIFLE)
	guard.delay = 0
	game.velocity = Vector2.DOWN*243
	guard.tick(game,DT)
	check(not guard.sees,"walking keeps the original detection distance")
	game.velocity = Vector2.DOWN*338
	guard.tick(game,DT)
	check(guard.sees and guard.windup==0,"sprint attracts attention before firing")
	game.velocity = Vector2.DOWN*143
	for i in 20:
		guard.tick(game,DT)
	check(guard.windup>0 and not guard.aim_locked(),"burst warns before locking")
	check(Vector2.from_angle(guard.attack_angle).y>.06,"burst leads steady movement")
	for i in 40:
		if guard.aim_locked():
			break
		guard.tick(game,DT)
	var lane := guard.attack_angle
	game.velocity = Vector2.UP*243
	game.pos.y -= 25
	guard.tick(game,DT)
	check(guard.aim_locked() and guard.windup>0 and guard.attack_angle==lane,"reversing after lock clears the lane")
	game.pos = Vector2(296,1190)
	guard.tick(game,DT)
	check(not guard.sees and guard.windup==0 and guard.burst==0,"cover interrupts a locked burst")
	range_setup(0)
	var heavy := Raider.new(game.pos+Vector2(250,0),Raider.HEAVY)
	heavy.delay = 1.0
	heavy.struck(game,34,Vector2.RIGHT)
	check(heavy.stun>0,"first hit staggers a heavy")
	for i in 16:
		heavy.tick(game,DT)
	heavy.struck(game,34,Vector2.RIGHT)
	check(heavy.stun==0,"rapid follow-up hits cannot pin a heavy")
	for i in 60:
		heavy.tick(game,DT)
	heavy.struck(game,34,Vector2.RIGHT)
	check(heavy.stun>0,"heavy can stagger again after a pause")
	var near_guard := Raider.new(game.pos+Vector2(535,0),Raider.SCOUT)
	var far_guard := Raider.new(game.pos+Vector2(740,0),Raider.SCOUT)
	game.enemies = [near_guard,far_guard]
	game.aim = Vector2.UP
	game.fire()
	check(near_guard.memory>0 and far_guard.memory==0,"only nearby patrols hear the shot")

func weapon_tests():
	game.armory.primary = 0
	game.begin(true)
	game.aim = game.pos.direction_to(game.enemies[0].pos)
	game.trigger = true
	step(31)
	check(game.kills==1 and game.drops.is_empty(),"practice plate drops without loot")
	game.trigger = false
	step(105)
	check(game.enemies[0].hp==92,"plate resets")
	game.switch_weapon(3)
	check(game.gun.id==3,"all weapons selectable in training")
	range_setup(0)
	check(not game.yard.training and game.weapons.size()==2,"return to raid from range")
	game.enemies.append(Raider.new(Vector2(559,1750),0))
	game.fire_buffer = .1
	step(1)
	check(game.shots==1 and game.hits==1 and game.enemies[0].hp==58,"instant first hit")
	game.trigger = true
	step(27)
	check(game.kills==1 and game.drops.size()==1,"burst kills and drops ammo")
	game.trigger = false
	step(90)
	check(game.gun.heat==0,"burst recovery")
	var saved := game.gun.mag
	game.start_reload()
	step(20)
	game.fire_buffer = .1
	step(1)
	check(game.gun.mag==saved-1 and game.reload_time<=0,"fire cancels tactical reload")
	game.start_reload()
	step(185)
	check(game.gun.mag==30 and game.gun.reserve==116,"reload conserves rounds")
	range_setup(0)
	game.aim = Vector2.UP
	game.enemies.append(Raider.new(Vector2(355,1230),0))
	game.fire()
	check(game.hits==0 and game.enemies[0].hp==92,"no hits through cover")
	for id in [0,1]:
		range_setup(id)
		game.trigger = true
		step(240)
		check(game.shots==(21 if id==0 else 33),"two-second cadence "+str(id)+" fired "+str(game.shots))
		check(game.gun.heat>=game.gun.spec.limit-.001,"sustained fire bloom")
		var spread := game.spread()
		game.focus = 1
		check(game.spread()<spread,"focus tightens spread")
		game.trigger = false
		game.gun.mag = 0
		step(205)
		check(game.gun.mag==game.gun.spec.clip,"automatic reload")
	range_setup(2)
	game.enemies.append(Raider.new(Vector2(445,1750),2))
	game.fire_buffer = .1
	game.trigger = true
	step(105)
	check(game.shots==1 and game.kills==1,"shotgun single shot and close damage")
	game.trigger = false
	game.gun.mag = 2
	game.start_reload()
	step(57)
	check(game.gun.mag==3 and game.reload_time>0,"shotgun single-shell reload")
	game.fire_buffer = .1
	step(1)
	check(game.gun.mag==2 and game.reload_time<=0,"interrupt shell reload")
	game.switch_weapon(1)
	step(25)
	game.fire_buffer = .13
	step(1)
	check(game.gun.id==3 and game.gun.mag==11,"swap to sidearm")
	step(15)
	game.fire_buffer = .13
	step(10)
	check(game.gun.mag==10,"buffered semi-auto press")
	game.switch_weapon(0)
	check(game.gun.mag==2,"magazine retained across swap")
	var target := Vector2(520,1760)
	var event := InputEventMouseButton.new()
	event.position = root.canvas_transform*target
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)
	check(game.aim.is_equal_approx(game.pos.direction_to(target)),"press samples current mouse")

func raid_tests():
	range_setup(0)
	game.credits = 0
	game.hp = 34
	game.mend()
	step(157)
	check(game.hp==94 and game.meds==1,"medkit restores health")
	game.rounds.append({"p":game.pos,"dir":Vector2.RIGHT,"life":.4,"damage":12})
	game.evade()
	step(1)
	check(game.hp==94 and game.dash_cd>0,"dodge window")
	step(65)
	game.pos = game.evac
	step(450)
	check(game.screen=="raid" and game.extraction==0,"no empty extraction")
	game.pos = game.cases[0].p
	game.interact = true
	step(110)
	var loot := game.haul
	check(loot>0 and game.cargo.size()==1 and game.credits==0,"loot held at risk")
	game.pos = game.evac
	step(220)
	game.pos = game.yard.layout.start
	step(2)
	check(game.extraction==0,"leaving evac resets timer")
	game.pos = game.evac
	step(425)
	check(game.outcome=="EXTRACTED" and game.credits==loot,"bank only on extraction")
	range_setup(1)
	game.haul = 900
	game.hp = 1
	game.rounds.append({"p":game.pos,"dir":Vector2.RIGHT,"life":.5,"damage":12})
	step(1)
	check(game.outcome=="KILLED IN ACTION" and game.credits==loot,"death forfeits haul")
	range_setup(1)
	game.remaining = .001
	game.haul = 400
	step(1)
	check(game.outcome=="TIME EXPIRED" and game.credits==loot,"timeout forfeits haul")
	game.credits = 1000
	shop(1,0)
	game.action("purchase")
	range_setup(0)
	check(game.hp==125 and game.credits==100,"upgrade purchased once")
	var shooter := Raider.new(game.pos+Vector2.RIGHT*195,0)
	game.enemies.append(shooter)
	step(40)
	check(game.hp==125,"burst warning before damage")
	step(550)
	check(game.hp<125,"enemy projectiles deal damage")
	game.begin()
	for i in 1200:
		game.tick(DT,Vector2.RIGHT,false,false)
		if game.screen!="raid":
			break
	for e in game.enemies:
		check(game.yard.open(e.pos,16.9),"AI outside walls "+str(e.pos))

func play_raid(weapon: int, seed_number: int):
	seed(seed_number)
	game.armory.primary = weapon
	game.armory.ranks.fill(0)
	game.begin()
	var initial := game.credits
	var waypoint := game.pos
	var destination := game.cases[0].p as Vector2
	var nearest = null
	for i in 120*65:
		if game.screen!="raid":
			break
		game.interact = game.haul==0
		if game.haul>0:
			destination = game.evac
		if i%8==0 or waypoint.distance_to(game.pos)<5:
			waypoint = game.yard.waypoint(game.pos,destination)
		var move := game.pos.direction_to(waypoint)
		if game.extraction>0:
			# Strafe around the middle of the ring while waiting for the pickup.
			var offset := game.evac.direction_to(game.pos)
			move = (offset.orthogonal()+offset*(62-game.pos.distance_to(game.evac))/50.0).limit_length()
		elif game.pos.distance_to(destination)<26:
			move = Vector2.ZERO
		if i%6==0 or nearest==null or nearest.hp<=0:
			nearest = null
			var best := 380.0 if weapon==2 else 518.0
			for e in game.enemies:
				var distance := game.pos.distance_to(e.pos)
				if distance<best and game.yard.clear(game.pos,e.pos):
					best = distance
					nearest = e
		game.update_view(0)
		var shoot: bool = nearest!=null and game.heal<=0 and game.gun.mag>0
		game.trigger = shoot
		if shoot:
			game.aim = game.pos.direction_to(nearest.pos)
			if game.gun.cooldown<=0:
				game.fire_buffer = .06
		elif game.hp<=53 and game.meds>0 and game.heal<=0:
			game.mend()
		elif game.gun.mag<game.gun.spec.clip*.55:
			game.start_reload()
		game.tick(DT,move,shoot and weapon!=2,not shoot)
	print(game.gun.spec.name," ",game.outcome," in ",snappedf(game.RAID_TIME-game.remaining,.1),"s at ",game.pos," HP ",game.hp,". Shots ",game.shots,", hits ",game.hits,", kills ",game.kills,", cargo ",game.haul)
	check(game.outcome=="EXTRACTED" and game.credits>initial and game.kills>0,"live raid "+game.gun.spec.name)

func armory_tests():
	var a = game.armory
	# The first public save format had four boolean keys and no rank or unlock lists.
	var legacy := ConfigFile.new()
	for i in 4:
		legacy.set_value("upgrades",str(i),true)
	legacy.set_value("locker","credits",290)
	legacy.set_value("locker","primary",2)
	legacy.set_value("locker","extractions",1)
	check(legacy.save(game.locker_path)==OK,"write old-format fixture")
	game.load_locker()
	check(game.credits==290 and a.primary==2 and a.sidearm==3 and game.extractions==1,"legacy stash and loadout")
	check(a.ranks==[1,1,1,1,0,0,0,0],"four old perks migrate to rank one")
	game.begin()
	check(game.max_hp==125 and game.meds==3 and game.gun.reserve==49 and is_equal_approx(game.search_duration(),.36),"old perk values retained")
	shop(0,5)
	check(game.credits==290 and not a.owned[5] and a.primary==2,"no purchase on insufficient funds")
	game.action("try")
	check(game.training and game.gun.id==5 and game.weapons.size()==8,"locked gear is playable in range")
	game.leave_raid()
	check(game.page=="armory" and a.selection[0]==5 and not a.owned[5],"range preserves selection and ownership")
	game.action("back")
	game.action("next")
	check(a.primary==0,"loadout cycle skips locked weapons")
	shop(1,6)
	check(game.credits==40 and a.ranks[6]==1,"legacy balance buys quick hands")
	game.credits = 100000
	var before := game.credits
	for i in a.ranks.size():
		while a.ranks[i]<3:
			var level: int = a.ranks[i]
			var price: int = a.TRACKS[i][2][level]
			var old := game.credits
			shop(1,i)
			check(a.ranks[i]==level+1 and game.credits==old-price,"upgrade %d rank %d"%[i,level+1])
			if a.ranks[i]==level:
				break
		var balance := game.credits
		game.action("purchase")
		check(a.ranks[i]==3 and game.credits==balance,"rank cap %d"%i)
	range_setup(0)
	check(game.hp==145 and game.meds==5 and game.gun.reserve==240,"highest deployment ranks")
	check(is_equal_approx(game.search_duration(),.18),"highest search rank")
	game.hp = 65
	game.mend()
	check(is_equal_approx(game.heal,.7),"highest healing rank")
	game.evade()
	check(is_equal_approx(game.dash_cd,1.25),"highest dodge rank")
	check(is_equal_approx(game.gun.spec.reload,1.48*.78) and is_equal_approx(game.gun.spec.recover,.195*1.5),"gear modifies weapon handling")
	check(is_equal_approx(game.Arsenal.GUNS[0].reload,1.48),"runtime mods do not mutate base stats")
	for id in [4,5,6,7]:
		var old := game.credits
		shop(0,id)
		check(game.credits==old-a.PRICES[id] and a.owned[id] and a.equipped(id),"unlock and equip %d"%id)
		game.action("purchase")
		check(game.credits==old-a.PRICES[id],"cannot rebuy %d"%id)
	check(a.primaries().size()==6,"all primaries cycle")
	for i in 4:
		var old := game.credits
		shop(2,i)
		check(game.credits==old-a.MODS[i][1] and a.module==i,"purchase and replace module %d"%i)
		game.action("purchase")
		check(a.module==-1 and a.unlocked[i],"free module removal")
		game.action("purchase")
		check(game.credits==old-a.MODS[i][1] and a.module==i,"free module re-equip")
	print("Remaining cost after original four and Quick Hands I: ",before-game.credits," CR")
	game.autosave = true
	game.save_locker()
	var balance := game.credits
	a.read(ConfigFile.new())
	game.credits = 0
	game.load_locker()
	game.autosave = false
	check(game.credits==balance and a.ranks.count(3)==8 and a.owned.count(true)==8 and a.unlocked.count(true)==4,"collection round trip")
	game.begin()
	check(game.gun.id==6 and game.weapons[1].id==7 and a.module==3,"saved loadout redeploys")
	a.ranks.fill(0)
	a.module = -1
	range_setup(4)
	game.fire_buffer = .1
	game.trigger = true
	step(90)
	check(game.shots==3 and game.gun.mag==21,"one held press fires one Trident burst")
	game.gun.mag = 2
	game.fire_buffer = .1
	step(21)
	check(game.shots==5 and game.gun.mag==0 and game.gun.burst_left==0,"partial burst stops at empty")
	range_setup(4)
	game.fire_buffer = .1
	step(1)
	game.switch_weapon(1)
	step(30)
	game.switch_weapon(0)
	step(34)
	check(game.shots==1,"no stray shots after interrupted burst")
	range_setup(5)
	game.aim = Vector2.UP
	for y in [1660,1530,1220]:
		game.enemies.append(Raider.new(Vector2(355,y),0))
	game.fire()
	check(game.kills==2 and game.enemies.size()==1 and game.enemies[0].pos.y==1220,"rail pierces multiple targets and stops at cover")
	range_setup(6)
	game.trigger = true
	step(1)
	var first := game.gun.cooldown
	step(125)
	check(game.gun.spin==1 and game.gun.cooldown<first and game.shots>=10,"heavy ramps over held fire")
	game.trigger = false
	step(72)
	check(game.gun.spin==0,"heavy spins down when idle")
	range_setup(0)
	game.switch_weapon(1)
	step(25)
	game.fire_buffer = .1
	step(24)
	game.fire_buffer = .1
	step(5)
	check(game.gun.mag==0 and game.shots==2,"two-shot sidearm")
	step(165)
	check(game.gun.mag==2 and game.gun.reserve==16,"sidearm reloads both shots")
	a.module = 0
	range_setup(0)
	step(2)
	check(game.scan>0,"sonar reveals")
	step(250)
	check(game.scan==0,"sonar fades")
	step(480)
	check(game.scan>0,"sonar repeats")
	a.module = 1
	range_setup(5)
	game.hp = 83
	game.enemies.append(Raider.new(game.pos+Vector2.RIGHT*130,0))
	game.fire()
	check(game.hp==89,"siphon restores 6 HP")
	a.module = 2
	range_setup(0)
	game.gun.mag = 0
	game.gun.reserve = 17
	game.evade()
	check(game.gun.mag==15 and game.gun.reserve==2,"Volt transfers up to half a magazine")
	game.dash_cd = 0
	game.evade()
	check(game.gun.mag==17 and game.gun.reserve==0,"Volt respects remaining supply")
	a.module = 3
	range_setup(0)
	for i in 2:
		game.rounds.append({"p":game.pos,"dir":Vector2.RIGHT,"life":.02,"damage":150})
		step(1)
	check(game.hp==25 and game.lifeline_used and game.protection>0,"Lifeline saves once and shields follow-up hit")
	step(195)
	game.rounds.append({"p":game.pos,"dir":Vector2.RIGHT,"life":.02,"damage":150})
	step(1)
	check(game.outcome=="KILLED IN ACTION","Lifeline cannot trigger twice")
	game.begin()
	check(not game.lifeline_used and game.protection==0,"Lifeline reset on next raid")
	a.module = -1
	a.sidearm = 3
	for weapon in [4,5,6]:
		play_raid(weapon,78+weapon)

func encounter_tests():
	seed(6204)
	game.armory.read(ConfigFile.new())
	var order := [-1,-1,Raider.BRASSJAW,-1,-1,Raider.SIREN,-1,-1,Raider.KILN,-1,-1,Raider.BRASSJAW]
	for i in order.size():
		game.extractions = i
		game.begin()
		check(game.level==i+1 and (game.boss.kind if game.boss else -1)==order[i],"level %d rotation"%game.level)
		check(game.enemies.filter(func(e): return e.boss).size()==int(order[i]>=0),"correct boss count")
		if game.boss:
			check(game.yard.open(game.boss.pos,30),"boss spawn clear")
		else:
			for kind in range(Raider.HOUND,Raider.BRASSJAW):
				check(game.enemies.any(func(e): return e.kind==kind),"specialist present on level "+str(game.level))
	game.extractions = 2
	game.credits = 290
	game.begin()
	game.finish("KILLED IN ACTION")
	game.begin()
	check(game.level==3 and game.boss.kind==Raider.BRASSJAW,"death repeats boss level")
	game.enemies.clear()
	game.boss = null
	# Hound rush can be sidestepped, but deals contact damage to a stationary player.
	for dodge in [false,true]:
		game.begin(false,-1,Raider.HOUND)
		var dog = game.enemies[0]
		dog.pos = game.pos+Vector2(206,0)
		dog.delay = 0
		dog.memory = 1
		step(3)
		check(dog.attack==Raider.CHARGE and dog.windup>0,"hound telegraph")
		step(37)
		if dodge:
			game.pos.y += 103
		step(78)
		check(game.hp==(100 if dodge else 82),"hound contact and evasion")
	game.begin(false,-1,Raider.DEADEYE)
	var sniper = game.enemies[0]
	sniper.delay = 0
	sniper.memory = 1
	step(100)
	var angle: float = sniper.attack_angle
	game.pos += Vector2(0,-71)
	step(18)
	check(is_equal_approx(sniper.attack_angle,angle) and game.rounds.is_empty(),"Deadeye locks before the shot")
	step(15)
	check(game.rounds.size()==1 and game.rounds[0].speed>1000,"precision shot")
	step(70)
	check(game.hp==100,"sidestep avoids precision shot")
	for evade in [true,false]:
		game.begin(false,-1,Raider.RIGGER)
		var rigger = game.enemies[0]
		rigger.delay = 0
		rigger.memory = 1
		step(16)
		check(rigger.zones.size()==1 and game.hp==100,"marked area warns before impact")
		if evade:
			game.pos.x += 120
		step(125)
		check(game.hp==(100 if evade else 80),"Rigger blasts original position")
	for kind in [Raider.BRASSJAW,Raider.SIREN,Raider.KILN]:
		game.begin(false,-1,kind)
		var leader = game.boss
		check(game.yard.open(game.pos,18) and game.yard.clear(game.pos,leader.pos),"clear duel approach "+str(kind))
		leader.struck(game,leader.max_hp/2,Vector2.LEFT)
		check(leader.enraged and leader.stun==0,"phase change at half health")
		leader.prepare(game)
		match kind:
			Raider.BRASSJAW:
				leader.release(game)
				check(leader.charge_left>0,"Brassjaw rush")
				leader.charge_left = 1
				leader.rush(game,DT)
				check(leader.delay<.3,"phase two chained rush")
				leader.prepare(game)
				leader.charge_left = 1
				leader.rush(game,DT)
				check(leader.attack==Raider.SLAM and leader.zones.size()==1,"Brassjaw slam")
			Raider.SIREN:
				check(leader.attack==Raider.FAN and leader.lanes.size()==7,"Siren fan")
				leader.release(game)
				check(leader.burst==3,"Siren repeats volleys")
				leader.prepare(game)
				check(leader.attack==Raider.SNIPE and leader.lanes.size()==3,"Siren triple lock")
			Raider.KILN:
				check(leader.attack==Raider.BARRAGE and leader.zones.size()>2,"Kiln area pattern")
				leader.prepare(game)
				check(leader.attack==Raider.RING and leader.lanes.size()==16,"Kiln ring")
	# Exercise each duel from full health using normal firing and reload timers.
	for kind in range(Raider.HOUND,Raider.KILN+1):
		game.set_screen("menu")
		game.action("intel")
		game.action("enemy/"+str(kind))
		game.action("practice")
		check(game.drill==kind and game.enemies.size()==1 and game.cases.is_empty(),"solo practice "+str(kind))
		var enemy = game.enemies[0]
		for i in 1800:
			if game.screen!="raid":
				break
			game.aim = game.pos.direction_to(enemy.pos)
			var move := Vector2.ZERO
			if enemy.attack==Raider.CHARGE and enemy.windup>0 and enemy.windup<.30 and game.dash_cd<=0:
				game.evade()
				game.dash_dir = Vector2.DOWN if game.pos.y<1650 else Vector2.UP
			elif enemy.attack==Raider.SLAM and enemy.windup>0:
				move = enemy.pos.direction_to(game.pos)
			game.trigger = true
			game.tick(DT,move,move==Vector2.ZERO,false)
		check(game.outcome=="CLEARED","duel win "+str(kind)+" "+game.outcome)
		if enemy.boss:
			check(enemy.enraged and enemy.pattern>=2,"boss executes attack cycles and phase two")
		print(game.Encounters.NAMES[kind]," duel ",game.outcome,", shots ",game.shots,", remaining HP ",game.hp)
		check(game.extractions==2 and game.credits==290 and game.bounty==0 and game.drops.is_empty(),"practice has no rewards")
		game.action("retry")
		check(game.drill==kind and game.enemies[0].hp==Raider.HEALTH[kind],"retry resets duel")
		game.take_hit(180,Vector2.RIGHT)
		game.leave_raid()
		check(game.page=="intel" and game.intel_kind==kind and game.credits==290,"practice loss returns to intel")
	# Kill, then lose or bank the at-risk bounty. Hunting alone does not replace cargo.
	for survive in [false,true]:
		game.begin()
		game.enemies = [game.boss]
		game.pos = game.boss.pos-Vector2(180,0)
		game.boss.hp = 12
		game.aim = Vector2.RIGHT
		game.fire()
		check(game.bounty==1250 and game.credits==290,"bounty stays at risk")
		game.pos = game.evac
		step(440)
		check(game.screen=="raid" and game.extraction==0,"bounty still requires cargo")
		game.cargo.append(["Relay coil",180])
		game.haul = 180
		if survive:
			step(430)
			check(game.credits==1720 and game.extractions==3,"bounty plus cargo paid on extraction")
		else:
			game.finish("TIME EXPIRED")
			check(game.credits==290 and game.extractions==2,"failed extraction loses bounty")
	# Take the direct route and fight the exit guards while leaving Siren alive.
	game.extractions = 5
	var bank := game.credits
	play_raid(0,83)
	check(game.boss.hp>0 and game.extractions==6 and game.credits==bank+game.haul,"boss is optional")
	game.begin()
	check(game.level==7 and not game.boss and game.bounty==0,"normal raid resumes after boss")

func check_wave(before: int, count: int, destination: Vector2):
	var arrivals := game.enemies.slice(before)
	check(arrivals.size()==count,"response size at "+str(destination))
	for enemy in arrivals:
		check(not root.get_visible_rect().grow(70).has_point(root.canvas_transform*enemy.pos),"offscreen arrival")
		check(game.yard.open(enemy.pos,34) and enemy.goal==destination,"clear spawn and reported target")
		check(not game.yard.grid.get_id_path(game.yard.cell_for(enemy.pos),game.yard.cell_for(destination)).is_empty(),"responders can reach target")
		for other in arrivals:
			if other!=enemy:
				check(other.pos.distance_to(enemy.pos)>=330,"separate approaches")

func threat_tests():
	seed(2026)
	game.armory.read(ConfigFile.new())
	for i in 12:
		game.extractions = i
		game.begin()
		var tier: int = [1,1,2,2,3,3,4,4,5,5,5,5][i]
		check(game.threat==tier and not game.exit_alert,"starting threat at level "+str(i+1))
		var support := game.enemies.filter(func(e): return not e.boss and e.post not in game.yard.layout.posts)
		check(support.size()==tier-1,"extra patrols at level "+str(i+1))
		for guard in support:
			check(game.yard.open(guard.pos,34) and guard.pos.distance_to(game.pos)>=710,"safe patrol deployment")
			check(guard.hp==Raider.HEALTH[guard.kind],"no health scaling")
		game.pos = game.evac
		game.update_view(0)
		game.tick_cargo(DT)
		check(not game.exit_alert,"empty-handed scouting does not trigger the exit")
		game.cargo.append(["Relay coil",180])
		var before := game.enemies.size()
		game.pos = game.evac.move_toward(game.yard.layout.start,500)
		game.update_view(0)
		game.tick_cargo(DT)
		check(game.exit_alert==(tier>=2) and game.extraction==0,"early warning before the ring")
		check_wave(before,2 if tier>=3 else 0,game.evac)
		game.pos = game.yard.layout.start
		game.tick_cargo(DT)
		game.pos = game.evac
		game.tick_cargo(DT)
		check(game.enemies.size()==before+(2 if tier>=3 else 0),"exit response happens at most once")
	game.extractions = 6
	game.begin()
	check(game.hostile_damage(Raider.RIFLE)==14,"level seven damage")
	var rigger := Raider.new(game.pos+Vector2(195,0),Raider.RIGGER)
	game.velocity = Vector2.RIGHT*242
	rigger.prepare(game)
	check(rigger.zones.size()==2 and rigger.zones[1].x>game.pos.x and rigger.windup>0,"second blast telegraphed ahead")
	var guards := game.enemies.size()
	game.interact = true
	for crate in game.cases:
		if crate.p.distance_to(game.evac)<800:
			continue
		game.pos = crate.p
		game.update_view(0)
		game.tick_cargo(1.0)
		if game.cargo.size()==3:
			break
		check(game.threat==4 and game.enemies.size()==guards,"no early cargo wave")
	check(game.cargo.size()==3 and game.threat==5,"third case raises threat")
	check_wave(guards,3,game.pos)
	check(game.Encounters.threat_for(1,6)==3 and game.Encounters.threat_for(9,9)==5,"cargo escalation and cap")
	game.begin()
	check(game.threat==4 and not game.exit_alert and game.cargo.is_empty(),"retry resets raid pressure")
	game.enemies.clear()
	game.take_hit(14,Vector2.LEFT)
	game.take_hit(14,Vector2.UP)
	check(game.hp==86,"simultaneous hits count once")
	step(14)
	game.take_hit(14,Vector2.UP)
	check(game.hp==72,"next shot after grace still hurts")
	game.begin(true)
	check(game.threat==1 and game.enemies.size()==4,"range ignores raid threat")
	game.begin(false,-1,Raider.RIGGER)
	check(game.threat==1 and game.hostile_damage(Raider.RIGGER)==Raider.DAMAGE[Raider.RIGGER],"duels retain base difficulty")

func run_tests():
	seed(109)
	game = Game.new()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	FileAccess.open("res://build/.gdignore",FileAccess.WRITE).close()
	game.locker_path = "res://build/test_locker.cfg"
	game.autosave = false
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.armory.read(ConfigFile.new())
	map_tests()
	projectile_tests()
	pressure_tests()
	weapon_tests()
	raid_tests()
	for weapon in 3:
		play_raid(weapon,78+weapon)
	play_raid(0,81)
	game.autosave = true
	game.credits = 1550
	game.extractions = 4
	game.armory.ranks.fill(0)
	shop(1,1)
	game.credits = 0
	game.extractions = 0
	game.armory.ranks.fill(0)
	game.load_locker()
	check(not game.save_error,"write isolated locker")
	check(game.credits==950 and game.extractions==4,"reload saved balance and extraction count")
	check(game.armory.ranks[1]==1 and game.armory.ranks[2]==0,"reload purchased upgrades")
	game.autosave = false
	game.set_screen("menu")
	await process_frame
	await process_frame
	check(game.hud.button_at(Vector2(230,465))=="deploy","deployment button active")
	var click := InputEventMouseButton.new()
	click.position = Vector2(230,465)
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	game._input(click)
	check(game.screen=="raid" and game.meds==3,"deployment loads purchased perk")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	game._input(esc)
	check(game.screen=="pause","escape pauses")
	game._input(esc)
	check(game.screen=="raid","escape resumes")
	armory_tests()
	encounter_tests()
	threat_tests()
	print("Deadwater: %d checks, %d failures" % [checks,failures])
	await process_frame
	game.queue_free()
	await process_frame
	await create_timer(.55).timeout
	quit(1 if failures else 0)
