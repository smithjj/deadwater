extends RefCounted

const Arsenal = preload("res://src/arsenal.gd")
enum { WEAPONS, GEAR, MODULES }
enum { LINING, MEDIC, RIG, PACK, BOOTS, TRAUMA, HANDS, OPTICS }
enum { SONAR, SIPHON, VOLT, LIFELINE }
const TABS := ["Weapons","Gear","Modules"]
const PRICES := [0,0,0,0,1250,2400,3600,1750]
const NOTES := [
	["Automatic fire with a steady rhythm.", "Short bursts keep the spread tight."],
	["Fast automatic fire and a short reload.", "Damage falls off at longer distances."],
	["Nine pellets per shot. Loads one shell", "at a time. Fire to interrupt the reload."],
	["A light, accurate backup pistol.", "Click once per shot."],
	["One click fires three rounds in quick", "succession. Track targets through the burst."],
	["A single pulse hits every enemy in line", "until it strikes cover. Slow to fire again."],
	["Hold fire to build speed over eight rounds.", "A long reload leaves you exposed."],
	["Two fast, close-range blasts. Reload both", "with one break in the action."],
]

# Each row has a baseline and three cumulative ranks. The first four entries
# preserve the effect and save key of the corresponding original upgrades.
const TRACKS := [
	["Ballistic lining", "Maximum health", [900,1800,3200], [100,125,135,145], "%d HP"],
	["Field medic", "Medkits at deployment", [600,1250,2450], [2,3,4,5], "%d kits"],
	["Extended rig", "Extra primary magazines at deployment", [450,800,1500], [0,2,3,4], "+%d mags"],
	["Quick-release pack", "Time to search a cargo case", [750,1050,1900], [.72,.36,.26,.18], "%.2f s"],
	["Tidal boots", "Dodge cooldown", [650,1450,2750], [1.85,1.65,1.45,1.25], "%.2f s"],
	["Trauma kit", "Time to use a medkit", [450,950,1750], [1.3,1.1,.9,.7], "%.2f s"],
	["Quick hands", "Reduction in reload and swap time", [250,1550,2900], [0,8,15,22], "%d%%"],
	["Focus optics", "Faster spread recovery after firing", [600,1200,2500], [0,15,30,50], "+%d%%"]
]
const MODS := [
	["Sonar",1400,"Every 6 seconds, reveal all hostiles on", "the map for 2 seconds, even behind cover."],
	["Siphon",2450,"Restore 6 HP for every hostile downed.", "Healing stops at maximum health."],
	["Volt",2150,"Dodging refills up to half your current", "magazine using ammo from your reserve."],
	["Lifeline",3800,"Once per raid, survive a lethal hit with", "25 HP and 1.5 seconds of protection."]
]

var primary := Arsenal.KESTREL
var sidearm := Arsenal.DART
var module := -1
var ranks := [0,0,0,0,0,0,0,0]
var owned := [true,true,true,true,false,false,false,false]
var unlocked := [false,false,false,false]
var tab := WEAPONS
var selection := [Arsenal.TRIDENT,HANDS,SONAR]

func read(file: ConfigFile):
	for i in ranks.size():
		var legacy := int(file.get_value("upgrades",str(i),false))
		ranks[i] = clampi(file.get_value("ranks",str(i),legacy),0,3)
	for i in owned.size():
		owned[i] = PRICES[i]==0 or file.get_value("weapons",str(i),false)
	for i in unlocked.size():
		unlocked[i] = file.get_value("modules",str(i),false)
	primary = file.get_value("locker","primary",Arsenal.KESTREL)
	sidearm = file.get_value("locker","sidearm",Arsenal.DART)
	module = file.get_value("locker","module",-1)
	if primary not in Arsenal.PRIMARIES or not owned[primary]:
		primary = Arsenal.KESTREL
	if sidearm not in Arsenal.SIDEARMS or not owned[sidearm]:
		sidearm = Arsenal.DART
	if module<0 or module>=unlocked.size() or not unlocked[module]:
		module = -1

func write(file: ConfigFile):
	file.set_value("locker","primary",primary)
	file.set_value("locker","sidearm",sidearm)
	file.set_value("locker","module",module)
	for i in ranks.size():
		file.set_value("ranks",str(i),ranks[i])
		if i<4:
			file.set_value("upgrades",str(i),ranks[i]>0)
	for i in owned.size():
		file.set_value("weapons",str(i),owned[i])
	for i in unlocked.size():
		file.set_value("modules",str(i),unlocked[i])

func stat(i: int):
	return TRACKS[i][3][ranks[i]]

func reload_factor() -> float:
	return 1.0-stat(HANDS)*.01

func weapon(id: int):
	return Arsenal.Weapon.new(id,reload_factor(),1.0+stat(OPTICS)*.01)

func primaries() -> Array:
	return Arsenal.PRIMARIES.filter(func(i): return owned[i])

func count_for(t: int) -> int:
	return [owned.size(),ranks.size(),unlocked.size()][t]

func progress(t: int) -> String:
	match t:
		WEAPONS: return "%d / %d"%[owned.count(true),owned.size()]
		GEAR: return "%d / %d"%[ranks.reduce(func(sum,n): return sum+n,0),3*ranks.size()]
		_: return "%d / %d"%[unlocked.count(true),unlocked.size()]

func name_of(i: int) -> String:
	match tab:
		WEAPONS: return Arsenal.GUNS[i].name
		GEAR: return TRACKS[i][0]
		_: return MODS[i][0]

func equipped(i: int) -> bool:
	if tab==WEAPONS:
		return i==primary or i==sidearm
	return tab==MODULES and module==i

func cost(i: int) -> int:
	match tab:
		WEAPONS: return 0 if owned[i] else PRICES[i]
		GEAR: return 0 if ranks[i]>=3 else TRACKS[i][2][ranks[i]]
		_: return 0 if unlocked[i] else MODS[i][1]

# Buying a weapon or module also equips it. Returning -1 signals no transaction.
func apply_selection(balance: int) -> int:
	var i: int = selection[tab]
	var price := cost(i)
	if price>balance or (tab==GEAR and price==0) or (tab==WEAPONS and equipped(i)):
		return -1
	match tab:
		WEAPONS:
			owned[i] = true
			if i in Arsenal.SIDEARMS:
				sidearm = i
			else:
				primary = i
		GEAR:
			ranks[i] += 1
		MODULES:
			unlocked[i] = true
			module = -1 if module==i else i
	return price
