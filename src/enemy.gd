extends RefCounted

enum { RIFLE, SCOUT, HEAVY, HOUND, DEADEYE, RIGGER, BRASSJAW, SIREN, KILN }
enum { BURST_FIRE, CHARGE, SNIPE, BARRAGE, SLAM, FAN, RING }
const HEALTH := [92,66,158,84,72,116,1360,1300,1700]
const SPEED := [111,153,86,198,95,104,151,169,92]
const REACTION := [.44,.35,.56,.52,1.05,1.15,.72,.86,1.28]
const BURST := [3,2,5]
const BURST_ALERT := .14
const BURST_LOCK := .14
const SPECIAL_LOCK := .32
const DAMAGE := [11,9,14,18,27,20,24,15,24]
const CADENCE := [.144,.12,.158]
const RANGE := [560,522,560,280,730,510,380,610,585]
const DISTANCE := [315,169,315,85,480,345,110,345,300]
const COLORS := [Color("ff5040"),Color("ff5040"),Color("ff5040"),Color("ff8740"),
	Color("c38bff"),Color("c7f457"),Color("ffbd40"),Color("ff66cd"),Color("ff6032")]

var pos: Vector2
var post: Vector2
var goal: Vector2
var dest: Vector2
var vel := Vector2.ZERO
var force := Vector2.ZERO
var facing := 0.0
var phase := 0.0
var kind: int
var hp: int
var flash := 0.0
var recoil := 0.0
var stun := 0.0
var stagger_cooldown := 0.0
var memory := 0.0
var route := 0.0
var patrol := 0.0
var strafe := 1.0
var delay := 0.0
var burst := 0
var windup := 0.0
var sees := false
var attack_angle := 0.0
var max_hp: int
var radius: float
var boss := false
var enraged := false
var attack := BURST_FIRE
var pattern := 0
var warning := 0.0
var charge_left := 0.0
var followup := false
var recovery := 0.0
var zones: Array[Vector2] = []
var zone_radius := 0.0
var tint: Color
var lanes: Array[float] = []

func _init(p: Vector2, t: int):
	kind = t
	pos = p
	goal = p
	dest = p
	post = p
	facing = randf()*TAU
	hp = HEALTH[kind]
	max_hp = hp
	boss = kind>=BRASSJAW
	tint = COLORS[kind]
	radius = 34.0 if boss else (23.0 if kind==HEAVY else 19.0)
	patrol = randf_range(.8,3.8)
	strafe = [-1.0,1.0].pick_random()
	delay = randf_range(.18,.65)

func hear(p: Vector2):
	if memory <= 0.0:
		route = 0
		delay = maxf(BURST_ALERT if kind<=HEAVY else .31,delay)
	goal = p
	memory = maxf(3.2,memory)

func struck(g, damage: int, dir: Vector2):
	hp -= damage
	flash = .095
	if not boss and charge_left<=0:
		force += dir * minf(damage*4.5,475)
		# Heavies and higher-threat patrols resist repeated flinches.
		if stagger_cooldown<=0:
			stun = .055 if g.gun.id==1 else .105
			if kind==HEAVY or g.threat>=3:
				stagger_cooldown = .60 if kind==HEAVY else .38
	hear(g.pos)
	if boss and hp>0 and hp*2<=max_hp and not enraged:
		enraged = true
		g.sound.play("phase",-6)
		g.notice("PHASE 2",tint)
		g.stage.pulse(pos,110,tint)

func prepare(g):
	var dir := pos.direction_to(g.pos)
	attack_angle = dir.angle()
	lanes.clear()
	zones.clear()
	match kind:
		HOUND, BRASSJAW: attack = CHARGE
		DEADEYE: attack = SNIPE
		RIGGER: attack = BARRAGE
		SIREN: attack = FAN if pattern%2==0 else SNIPE
		KILN: attack = BARRAGE if pattern%2==0 else RING
		_: attack = BURST_FIRE
	pattern += 1
	warning = REACTION[kind]*(.82 if enraged else 1.0)
	warning *= 1.0-(g.threat-1)*(.055 if attack==BURST_FIRE else .04)
	match attack:
		CHARGE:
			g.sound.play("charge",-10,.78 if boss else 1.15,.02,pos.x-g.pos.x)
		SNIPE:
			lanes.assign([-.21,0.0,.21] if boss else [0.0])
			g.sound.play("lock",-12,1.2 if boss else 1.0,.01,pos.x-g.pos.x)
		FAN:
			for i in range(-3,4):
				lanes.append(i*.18)
			g.sound.play("lock",-12,1.3,.01,pos.x-g.pos.x)
		BARRAGE:
			zone_radius = 92 if boss else 79
			zones.append(g.pos)
			if not boss and g.threat>=4 and g.velocity.length()>80:
				var ahead: Vector2 = g.pos+g.velocity.normalized()*163
				if g.yard.open(ahead,2):
					zones.append(ahead)
			if boss:
				for side in [-1,1]:
					var across: Vector2 = dir.orthogonal()*side*182
					var point: Vector2 = g.pos+across
					if g.yard.open(point,2):
						zones.append(point)
					if enraged:
						point = g.pos+dir*side*185
						if g.yard.open(point,2):
							zones.append(point)
			g.sound.play("marker",-11)
		RING:
			for i in 16:
				lanes.append(i*TAU/16)
			g.sound.play("charge",-11,.76)
	windup = warning

func aim_locked() -> bool:
	return windup<=(BURST_LOCK if attack==BURST_FIRE else SPECIAL_LOCK)

func release(g):
	if attack==CHARGE:
		charge_left = 395.0 if boss else 304.0
		g.sound.play("rush",-4,.82)
	elif attack in [BARRAGE,SLAM]:
		g.detonate(self)
		zones.clear()
		recovery = .53 if attack==SLAM else .18
		delay = (.48 if enraged else .72) if boss else 1.45
	elif attack==BURST_FIRE:
		burst = BURST[kind]
	else:
		burst = 2 if enraged else 1
		if attack==FAN:
			burst += 1

func volley(g):
	recoil = 5
	if attack==BURST_FIRE:
		var spread: float = .063-.005*(g.threat-1)
		g.enemy_fire(self,attack_angle+randf_range(-spread,spread))
	else:
		for i in lanes.size():
			var speed := 1110.0 if attack==SNIPE else (485.0 if attack==FAN else 390.0)
			g.enemy_fire(self,attack_angle+lanes[i],speed,i==0)
		if attack==FAN:
			attack_angle += .09 if burst%2==0 else -.09
		elif attack==RING:
			attack_angle += TAU/32
	burst -= 1
	if attack==BURST_FIRE:
		delay = CADENCE[kind] if burst else randf_range(.72,1.2)
	else:
		delay = .31 if burst else (1.15 if not boss else .58)

func rush(g, dt: float):
	var dir := Vector2.from_angle(attack_angle)
	var step := minf(charge_left,dt*(850 if enraged else 740))
	var source := pos
	pos = g.yard.move_body(pos,dir*step,22 if boss else 17)
	charge_left -= step
	phase += step*.09
	var hit: bool = pos.distance_to(g.pos)<radius+17 and g.dash<=0 and g.yard.clear(pos,g.pos)
	if hit:
		g.take_hit(g.hostile_damage(kind),dir)
	if hit or charge_left<=0 or source.distance_to(pos)<step*.97:
		charge_left = 0
		recovery = .75
		delay = .94
		g.stage.pulse(pos,55,tint)
		if boss:
			if enraged and not followup:
				followup = true
				recovery = .16
				delay = .2
			else:
				followup = false
				attack = SLAM
				zone_radius = 165
				zones.assign([pos])
				warning = .68
				windup = warning
				recovery = 0
				delay = 0
				g.sound.play("marker",-10,.85)

func tick(g, dt: float):
	var offset: Vector2 = g.pos-pos
	var distance := offset.length()
	var dir := offset.normalized()
	memory = maxf(0,memory-dt)
	flash = maxf(0,flash-dt)
	recoil *= exp(-17*dt)
	stun = maxf(0,stun-dt)
	stagger_cooldown = maxf(0,stagger_cooldown-dt)
	var intensity: int = g.threat-1
	delay = maxf(0,delay-dt*(1.0+.09*intensity))
	recovery = maxf(0,recovery-dt)
	patrol -= dt
	route -= dt
	if charge_left>0:
		rush(g,dt)
		return
	var was_seen := sees
	var vision := 730.0 if kind==DEADEYE else (635.0 if boss else 465.0)
	# Running through the open gives patrols more time to react.
	if kind<=HEAVY and g.velocity.length_squared()>300*300 and g.dash<=0:
		vision = 565.0
	sees = distance < vision+(115+12*intensity if memory>0 else 0) and g.yard.clear(pos,g.pos)
	# Melee enemies must path to a crossing before committing to a rush.
	if sees and kind in [HOUND,BRASSJAW] and not g.yard.basins.is_empty():
		sees = g.yard.walkable(pos,g.pos,16.0)
		if not sees:
			goal = g.pos
			memory = 4.0
	var movement := Vector2.ZERO
	if sees:
		if not was_seen and memory <= 0:
			delay = maxf(delay,BURST_ALERT if kind<=HEAVY else .26)
			if intensity>0:
				g.alert_patrols(g.pos,550+intensity*45)
			g.sound.play("phase" if boss else "alert",-11.0 if boss else -17.0,1.0,.05,-offset.x)
		goal = g.pos
		memory = 4.0
		facing = lerp_angle(facing,dir.angle(),1-exp(-15*dt))
		var approach := clampf((distance-DISTANCE[kind])/80,-.7,1)
		movement = dir*approach+dir.orthogonal()*strafe*(.19 if kind in [HOUND,BRASSJAW] else .53)
		if patrol < 0:
			strafe *= -1
			patrol = randf_range(.75,1.95)
		var reach: int = RANGE[kind]+intensity*14 if kind<=HEAVY else RANGE[kind]
		if delay<=0 and stun<=0 and windup<=0 and burst==0 and distance<reach:
			prepare(g)
	else:
		if attack==BURST_FIRE:
			windup = 0
			burst = 0
		if was_seen:
			route = 0
		if boss and pos.distance_to(post)>610:
			goal = post
			memory = 0
		if memory <= 0 and patrol < 0:
			goal = post + Vector2.from_angle(randf()*TAU)*randf_range(56,174)
			if not g.yard.open(goal,32 if boss else 23):
				goal = post
			patrol = randf_range(2,4)
			route = 0
		if pos.distance_to(goal) > 13:
			if route <= 0 or pos.distance_to(dest)<5:
				dest = g.yard.waypoint(pos,goal,22.1 if boss else 18.1)
				route = randf_range(.23,.4)
			movement = pos.direction_to(dest) * (1.0 if memory > 0 else .45)
			facing = lerp_angle(facing,movement.angle(),1-exp(-7*dt))
	# Once committed, specialist attacks finish at the telegraphed location.
	if windup>0:
		if sees and not aim_locked() and attack not in [SLAM,BARRAGE]:
			# Burst fire anticipates steady movement, then commits to the
			# displayed lane. A dodge or reversal can still clear the burst.
			if attack==BURST_FIRE:
				var flight: float = distance/(g.BURST_SPEED*g.HOSTILE_SPEED_SCALE)
				var lead := minf(.36+.075*intensity,BURST_LOCK+flight*(.5+.085*intensity))
				attack_angle = (offset+g.velocity.limit_length(250+22*intensity)*lead).angle()
			else:
				attack_angle = (offset+g.velocity*.1).angle()
		facing = attack_angle
		windup = maxf(0,windup-dt)
		if windup<=0:
			release(g)
	if burst>0 and delay<=0 and stun<=0:
		volley(g)
	if distance < 54:
		movement -= dir*(54-distance)*.052
	for other in g.enemies:
		if other == self:
			continue
		var between: Vector2 = pos-other.pos
		if between.length_squared() < 58*58:
			movement += between.normalized()*(58-between.length())*.035
	if windup>0 or burst>0 or recovery>0 or charge_left>0:
		movement *= .25 if attack==BURST_FIRE else 0.0
	var speed: float = SPEED[kind]*(1.0+intensity*.075)
	if not sees and memory>0:
		speed *= 1.0+intensity*.055
	vel = vel.move_toward(movement.limit_length()*speed*(.15 if stun>0 else 1.0),dt*900)
	phase += vel.length()*dt*.085
	pos = g.yard.move_body(pos,(vel+force)*dt,22 if boss else 17)
	force *= exp(-10*dt)
