extends Node
## Autoload "Audio": pooled SFX playback, crossfading music, mute toggle.

const SFX_NAMES: Array[String] = [
	"shoot", "enemy_shoot", "hit", "explode_small", "explode_big",
	"player_hit", "wave_start", "wave_clear", "boss_alarm", "boss_phase",
	"victory", "game_over",
]
const MUSIC_TRACKS: Array[String] = ["music", "music_boss"]
const SFX_VOICES := 20
## Minimum interval between two identical SFX triggers (seconds).
const MIN_REPEAT := {
	"shoot": 0.055,
	"enemy_shoot": 0.11,
	"hit": 0.035,
	"explode_small": 0.045,
	"explode_big": 0.08,
}

var muted: bool = false
var music_volume_db: float = -7.0
var sfx_volume_db: float = -3.0
## Linear music volume (0..1) shown in the settings screen.
var music_level: float = 0.7

var _sfx: Dictionary = {}
var _music_streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_played: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_index: int = 0
var _current_track: String = ""
var _music_target_db: Array[float] = [-60.0, -60.0]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_music_bus()

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_sfx[sfx_name] = load(path)

	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_voices.append(p)

	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Music"
		mp.process_mode = Node.PROCESS_MODE_ALWAYS
		mp.volume_db = -60.0
		add_child(mp)
		_music_players.append(mp)

	for track in MUSIC_TRACKS:
		var path := "res://assets/audio/%s.wav" % track
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path)
		if stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(round(wav.get_length() * wav.mix_rate))
		_music_streams[track] = stream


func _ensure_music_bus() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")


func _process(delta: float) -> void:
	for i in _music_players.size():
		var mp := _music_players[i]
		if not mp.playing:
			continue
		var target: float = _music_target_db[i]
		mp.volume_db = move_toward(mp.volume_db, target, 26.0 * delta)
		if mp.volume_db <= -59.0 and target <= -59.0:
			mp.stop()


func play(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not _sfx.has(sfx_name):
		return
	var now := Time.get_ticks_msec() * 0.001
	var min_gap: float = MIN_REPEAT.get(sfx_name, 0.0)
	if min_gap > 0.0 and now - float(_last_played.get(sfx_name, -10.0)) < min_gap:
		return
	_last_played[sfx_name] = now

	var voice: AudioStreamPlayer = null
	for i in _voices.size():
		var idx := (_next_voice + i) % _voices.size()
		if not _voices[idx].playing:
			voice = _voices[idx]
			_next_voice = (idx + 1) % _voices.size()
			break
	if voice == null:
		voice = _voices[_next_voice]
		_next_voice = (_next_voice + 1) % _voices.size()

	voice.stream = _sfx[sfx_name]
	voice.volume_db = sfx_volume_db + volume_db
	voice.pitch_scale = pitch
	voice.play()


func play_music(track: String) -> void:
	if track == _current_track:
		return
	_current_track = track

	# Fade out the current player, fade in the other one.
	var old_idx := _music_index
	_music_target_db[old_idx] = -60.0
	_music_index = 1 - old_idx
	var mp := _music_players[_music_index]
	_music_target_db[_music_index] = music_volume_db

	var stream: AudioStream = _music_streams.get(track)
	if stream == null:
		return
	mp.stream = stream
	mp.volume_db = -42.0
	mp.play()


func stop_music() -> void:
	_current_track = ""
	for i in _music_players.size():
		_music_target_db[i] = -60.0


## Sets the music volume from a linear 0..1 value (settings slider).
func set_music_volume(linear: float) -> void:
	music_level = clampf(linear, 0.0, 1.0)
	music_volume_db = -60.0 if music_level <= 0.01 else linear_to_db(music_level) - 3.0
	if _music_index >= 0 and _music_index < _music_target_db.size():
		_music_target_db[_music_index] = music_volume_db
		var mp := _music_players[_music_index]
		if mp.playing and mp.volume_db < -40.0:
			mp.volume_db = music_volume_db


func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
