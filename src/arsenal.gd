extends RefCounted

# Timings in seconds. Bloom is in radians, kick is a camera impulse in pixels.
const GUNS = [
	{ "name":"KESTREL", "type":"Assault rifle", "clip":30, "pool":120, "delay":.099,
	  "damage":34, "pellets":1, "spread":.003, "bloom":.015, "limit":.103, "recover":.195,
	  "reload":1.48, "kick":5.7, "range":920, "automatic":true, "snd":"kestrel" },
	{ "name":"WAKE-9", "type":"Submachine gun", "clip":40, "pool":160, "delay":.062,
	  "damage":20, "pellets":1, "spread":.009, "bloom":.012, "limit":.128, "recover":.225,
	  "reload":1.16, "kick":3.6, "range":690, "automatic":true, "snd":"wake" },
	{ "name":"BREAKER", "type":"Pump shotgun", "clip":7, "pool":35, "delay":.64,
	  "damage":21, "pellets":9, "spread":.145, "bloom":.075, "limit":.115, "recover":.25,
	  "reload":.465, "kick":13.5, "range":525, "automatic":false, "snd":"breaker" },
	{ "name":"DART", "type":"Sidearm", "clip":12, "pool":60, "delay":.185,
	  "damage":37, "pellets":1, "spread":.002, "bloom":.023, "limit":.114, "recover":.18,
	  "reload":1.04, "kick":6.2, "range":755, "automatic":false, "snd":"dart" },
	{ "name":"TRIDENT", "type":"Burst rifle", "clip":24, "pool":120, "delay":.063,
	  "damage":36, "pellets":1, "spread":.002, "bloom":.009, "limit":.072, "recover":.22,
	  "reload":1.58, "kick":4.7, "range":965, "automatic":false, "snd":"trident" },
	{ "name":"MARLIN", "type":"Rail rifle", "clip":6, "pool":36, "delay":.74,
	  "damage":102, "pellets":1, "spread":.001, "bloom":.09, "limit":.09, "recover":.29,
	  "reload":1.98, "kick":15.0, "range":1220, "automatic":false, "snd":"marlin" },
	{ "name":"UNDERTOW", "type":"Heavy automatic", "clip":64, "pool":192, "delay":.067,
	  "damage":27, "pellets":1, "spread":.006, "bloom":.008, "limit":.093, "recover":.174,
	  "reload":2.68, "kick":6.6, "range":891, "automatic":true, "snd":"undertow" },
	{ "name":"CINDER", "type":"Scatter pistol", "clip":2, "pool":18, "delay":.18,
	  "damage":18, "pellets":7, "spread":.166, "bloom":.047, "limit":.07, "recover":.26,
	  "reload":1.13, "kick":10.2, "range":380, "automatic":false, "snd":"cinder" },
]

enum { KESTREL, WAKE, BREAKER, DART, TRIDENT, MARLIN, UNDERTOW, CINDER }
const PRIMARIES := [KESTREL, WAKE, BREAKER, TRIDENT, MARLIN, UNDERTOW]
const SIDEARMS := [DART, CINDER]

const SALVAGE = [
	["Relay coil",180],["Dive computer",320],["Encrypted drive",450],
	["Pressure gauge",215],["Survey recorder",280],["Signal amplifier",360],
	["Reactor cell",540],["Optical glass",245],["Sonar module",400]
]

class Weapon:
	var id: int
	var spec: Dictionary
	var mag: int
	var reserve: int
	var cooldown := 0.0
	var heat := 0.0
	var recoil := 0.0
	var last_shot := 1.0
	var burst_left := 0
	var spin := 0.0

	func _init(index: int, reload_factor := 1.0, recovery_factor := 1.0):
		id = index
		spec = GUNS[id].duplicate()
		spec.reload *= reload_factor
		spec.recover *= recovery_factor
		mag = spec.clip
		reserve = spec.pool

	func tick(dt: float):
		cooldown = maxf(-dt, cooldown - dt)
		last_shot += dt
		if last_shot>.16:
			spin = maxf(0,spin-dt*3.0)
		recoil *= exp(-20.0 * dt)
		if last_shot > minf(.12, spec.delay * 1.06):
			heat = move_toward(heat, 0.0, dt * spec.recover)

	func spread(focus: float, motion: float) -> float:
		return (spec.spread + heat + .032 * motion) * lerpf(1.0, .77 if spec.pellets>1 else .52, focus)

	func discharge(focus: float):
		mag -= 1
		# Carry only the fractional tick across consecutive automatic shots.
		var interval: float = spec.delay
		if id==TRIDENT:
			burst_left = mini(2,mag) if burst_left==0 else burst_left-1
			if burst_left==0:
				interval = .29
		elif id==UNDERTOW:
			interval = lerpf(.137,spec.delay,spin)
			spin = minf(1,spin+.125)
		if last_shot>.3:
			cooldown = 0
		cooldown += interval
		last_shot = 0.0
		heat = minf(spec.limit, heat + spec.bloom * (1.0-.25*focus))
		recoil = minf(13, recoil + spec.kick)

	func refill():
		var n := mini(spec.clip - mag, reserve)
		if id == 2:
			n = mini(n, 1)
		mag += n
		reserve -= n
