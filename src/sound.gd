extends Node

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var voice := 0
var rain: AudioStreamPlayer
var music: AudioStreamPlayer
var volume := 0.8
var ambience := true
var channels: Array[StringName] = []

func _ready():
	# Positional effects have a handful of stereo positions to share.
	# Local actions stay centered and do not move with camera shake.
	AudioServer.add_bus_effect(0,AudioEffectHardLimiter.new())
	for i in 9:
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		var bus := &"Yard%02d"%i
		AudioServer.set_bus_name(index,bus)
		var pan := AudioEffectPanner.new()
		pan.pan = (i-4)*.19
		AudioServer.add_bus_effect(index,pan)
		channels.append(bus)
	for key in ["step","mag","rack","hit","kill","wall","brass","hurt","dry","pick","ready","success","lost","heal","rush","click","alert","rain","drone",
			"charge","lock","marker","phase","slam","bolt"]:
		clips[key] = load("res://audio/" + key + ".wav")
	for key in ["kestrel","wake","breaker","dart","hostile","trident","marlin","undertow","cinder"]:
		for i in 3:
			clips[key+str(i)] = load("res://audio/" + key + str(i) + ".wav")
	for i in 34:
		var channel := AudioStreamPlayer.new()
		add_child(channel)
		voices.append(channel)
	rain = voices.pop_back()
	music = voices.pop_back()
	for channel in [rain, music]:
		var clip: AudioStreamWAV = clips["rain" if channel == rain else "drone"]
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = int(clip.get_length() * clip.mix_rate)
		channel.stream = clip
		channel.volume_db = -30.0
		channel.play()

func levels(master: int, ambient: bool):
	volume = master * 0.01
	ambience = ambient
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, master == 0)

func _exit_tree():
	for channel in get_children():
		channel.stop()

func mix_menu(delta: float, in_menu: bool):
	rain.volume_db = move_toward(rain.volume_db, -10 if ambience else -80, 65*delta)
	music.volume_db = move_toward(music.volume_db, -12 if in_menu and ambience else -80, 58*delta)

func play(key: String, db := -8.0, pitch := 1.0, variance := .042, offset := 0.0):
	var channel: AudioStreamPlayer = voices[voice]
	voice = (voice + 1) % voices.size()
	channel.stream = clips[key]
	channel.bus = &"Master" if offset==0 else channels[clampi(roundi(offset/135)+4,0,8)]
	channel.pitch_scale = pitch * randf_range(1.0-variance, 1.0+variance)
	channel.volume_db = db
	channel.play()

func report(key: String, db := -4.0, pitch := 1.0, offset := 0.0):
	play(key + str(randi()%3), db, pitch, .055, offset)
