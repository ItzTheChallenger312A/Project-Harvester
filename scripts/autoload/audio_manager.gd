extends Node

const SFX_PATHS: Dictionary = {
	"shoot": "res://assets/audio/sfx_shoot.wav",
	"mortar": "res://assets/audio/sfx_mortar.wav",
	"laser": "res://assets/audio/sfx_laser.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"explosion": "res://assets/audio/sfx_explosion.wav",
	"jump": "res://assets/audio/sfx_jump.wav",
	"dash": "res://assets/audio/sfx_dash.wav",
	"pickup": "res://assets/audio/sfx_pickup.wav",
	"slot_spin": "res://assets/audio/sfx_slot_spin.wav",
	"slot_win": "res://assets/audio/sfx_slot_win.wav",
	"fuse": "res://assets/audio/sfx_fuse.wav",
	"boss_alert": "res://assets/audio/sfx_boss_alert.wav",
}

const UI_SOUNDS: Array[String] = ["slot_spin", "slot_win", "fuse"]

var sfx_players: Dictionary = {}
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var active_music: AudioStreamPlayer
var idle_music: AudioStreamPlayer
var current_track: String = ""
var duck_tween: Tween
var bus_volumes: Dictionary = {
	"Master": 0.9,
	"Music": 0.65,
	"SFX": 0.85,
	"UI": 0.85,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	for bus_name: String in bus_volumes.keys():
		set_bus_volume(StringName(bus_name), float(bus_volumes[bus_name]))


func _setup_players() -> void:
	for key: String in SFX_PATHS.keys():
		var path: String = str(SFX_PATHS[key])
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path) as AudioStream
		if stream == null:
			continue
		var rnd := AudioStreamRandomizer.new()
		rnd.add_stream(-1, stream)
		rnd.random_pitch_semitones = 0.8 if key in UI_SOUNDS else 1.2
		rnd.random_volume_offset_db = 1.5
		var p := AudioStreamPlayer.new()
		p.stream = rnd
		p.max_polyphony = 6
		p.bus = &"UI" if key in UI_SOUNDS else &"SFX"
		add_child(p)
		sfx_players[key] = p

	music_a = AudioStreamPlayer.new()
	music_a.bus = &"Music"
	add_child(music_a)

	music_b = AudioStreamPlayer.new()
	music_b.bus = &"Music"
	add_child(music_b)

	active_music = music_a
	idle_music = music_b


func play_sfx(key: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p: AudioStreamPlayer = sfx_players.get(key) as AudioStreamPlayer
	if p != null:
		p.play()


func play_music(track: String, crossfade_sec: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless" or track == current_track:
		return
	var path: String = "res://assets/audio/bgm_%s.wav" % track
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if wav.data.size() > 0:
			wav.loop_end = wav.data.size() / 2
	if stream == null:
		return
	current_track = track
	idle_music.stream = stream
	idle_music.volume_db = -36.0
	idle_music.play()
	var tw: Tween = create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(active_music, "volume_db", -36.0, crossfade_sec)
	tw.tween_property(idle_music, "volume_db", 0.0, crossfade_sec)
	var old_player: AudioStreamPlayer = active_music
	tw.chain().tween_callback(old_player.stop)
	active_music = idle_music
	idle_music = old_player


func duck_music(active: bool, dip_db: float = -10.0) -> void:
	var idx: int = AudioServer.get_bus_index(&"MusicDuck")
	if idx == -1:
		return
	if duck_tween and duck_tween.is_valid():
		duck_tween.kill()
	var from_db: float = AudioServer.get_bus_volume_db(idx)
	var to_db: float = dip_db if active else 0.0
	duck_tween = create_tween()
	duck_tween.set_ignore_time_scale(true)
	duck_tween.tween_method(
		func(db: float) -> void: AudioServer.set_bus_volume_db(idx, db),
		from_db,
		to_db,
		0.25
	)


func set_bus_volume(bus_name: StringName, slider01: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var gain: float = clampf(slider01, 0.0, 1.0)
	bus_volumes[String(bus_name)] = gain
	AudioServer.set_bus_mute(idx, gain <= 0.001)
	if gain > 0.001:
		AudioServer.set_bus_volume_linear(idx, gain * gain)
