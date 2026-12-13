extends RefCounted

const Raider = preload("res://src/enemy.gd")
const BOUNTY := 1250
const INTERVAL := 3
const MAX_THREAT := 5
const BOSSES := [Raider.BRASSJAW, Raider.SIREN, Raider.KILN]
const NAMES := ["Raider","Scout","Heavy","Hound","Deadeye","Rigger","Brassjaw","Siren","Kiln"]
const REGIONS := [Rect2(146,68,292,396),Rect2(612,4,310,480),Rect2(1086,34,326,450),
	Rect2(12,501,540,510),Rect2(554,503,435,505),Rect2(998,502,516,510)]
const SECTORS := ["South yard","North pier","East freight"]
# Open approaches to the three boss positions in the Freight Yard.
const DRILL_STARTS := [Vector2(1455,1540),Vector2(1500,363),Vector2(2565,1310)]
const ROLES := ["Close pursuit","Precision fire","Area denial","Armored bruiser","Volley commander","Siege mech"]
const TIPS := [
	["Locks onto a lane, then rushes forward.","Step sideways when the orange line stops", "moving. The Hound pauses after a miss."],
	["Holds a long sightline. The violet beam","locks just before the shot. Break sight or","cross the beam after it locks."],
	["Clear the green circles before impact.","At threat 4 or higher, a second blast","can land directly in your path."],
	["Rushes down a marked lane, then slams","the ground. Clear the gold shockwave.","Below half health, expect a second rush."],
	["Alternates a fan of bolts with precise","three-lane shots. Slip between the lanes.","At half health the volleys repeat."],
	["Alternates marked blast zones with rings","of fire. Move along the gaps between them.","At half health both patterns expand."]
]

static func threat_for(level: int, cases := 0) -> int:
	return clampi(1+(level-1)/2+cases/3,1,MAX_THREAT)

static func boss_for(level: int) -> int:
	if level%INTERVAL!=0:
		return -1
	return BOSSES[(level/INTERVAL-1)%BOSSES.size()]

static func next_boss_level(level: int) -> int:
	return level+posmod(-level,INTERVAL)

static func area_index(kind: int) -> int:
	return (kind-Raider.HOUND)%3

static func roster(level: int) -> Array:
	# Keep the landing and exit guards predictable. Shuffle the interior patrols.
	var patrols := [Raider.HOUND,Raider.DEADEYE,Raider.RIGGER,
		Raider.RIFLE,Raider.SCOUT,Raider.HEAVY]
	var specialists := [Raider.HOUND,Raider.DEADEYE,Raider.RIGGER]
	var extras := mini(5,1+(level-1)/2)
	for i in extras:
		patrols.append(specialists[(i+level)%3])
	while patrols.size()<13:
		patrols.append([Raider.RIFLE,Raider.SCOUT,Raider.HEAVY].pick_random())
	patrols.shuffle()
	patrols.push_front(Raider.RIFLE)
	patrols.insert(13,Raider.HEAVY)
	patrols.insert(14,Raider.HEAVY)
	return patrols
