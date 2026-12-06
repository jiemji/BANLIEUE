## Moteur audio générique (musiques OGG/WAV par contexte, SFX custom + synthétiseur procédural optionnel).
extends Node

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _music_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _current_music_path: String = ""
var _muted: bool = false
## Active le fond sonore d'accueil sur l'écran titre.
var title_mode: bool = false

var _mix_rate: float = 22050.0
var _phase_wave: float = 0.0
var _phase_bass: float = 0.0
var _sfx_timer: float = 0.0
var _sfx_kind: String = ""
var _sfx_freq: float = 440.0
var _noise_seed: int = 20260101

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = _mix_rate
	gen.buffer_length = 0.25
	_player.stream = gen
	_player.volume_db = -12.0
	add_child(_player)
	if DisplayServer.get_name() != "headless":
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -8.0
	add_child(_music_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)
	SettingsManager.settings_changed.connect(_apply_audio_settings)
	_apply_audio_settings()

## Libère explicitement AudioStreamGeneratorPlayback et les lecteurs à la fermeture pour éviter toute fuite ObjectDB.
func _exit_tree() -> void:
	set_process(false)
	if SettingsManager != null and SettingsManager.settings_changed.is_connected(_apply_audio_settings):
		SettingsManager.settings_changed.disconnect(_apply_audio_settings)
	AudioServer.lock()
	_playback = null
	if _player != null:
		_player.stop()
		_player.stream = null
		remove_child(_player)
		_player.free()
		_player = null
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
		remove_child(_music_player)
		_music_player.free()
		_music_player = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
		remove_child(_sfx_player)
		_sfx_player.free()
		_sfx_player = null
	AudioServer.unlock()

func _apply_audio_settings() -> void:
	_muted = SettingsManager.muted
	var db_main: float = -80.0 if (_muted or SettingsManager.master_volume <= 0.001) else (linear_to_db(SettingsManager.master_volume) - 10.0)
	if _player != null:
		_player.volume_db = db_main
	if _music_player != null:
		_music_player.volume_db = db_main
	if _sfx_player != null:
		_sfx_player.volume_db = db_main + 4.0 if db_main > -70.0 else -80.0

## Lit une piste OGG/WAV définie dans audio.json["music"][ctx_key] (sinon coupe le lecteur musical).
func sync_music_for_context(ctx_key: String = "") -> void:
	if _music_player == null:
		return
	var key: String = ctx_key if ctx_key != "" else GameState.phase
	var t_path: String = DataLoader.get_audio_track_path("music", key)
	if t_path == "" and key != "default":
		t_path = DataLoader.get_audio_track_path("music", "default")
	if t_path == "":
		if _music_player.playing:
			_music_player.stop()
		_current_music_path = ""
		return
	if _current_music_path == t_path and _music_player.playing:
		return
	var stream: AudioStream = DataLoader.load_audio_stream_safe(t_path)
	if stream != null:
		_music_player.stream = stream
		_music_player.play()
		_current_music_path = t_path

func _try_play_custom_sfx(sfx_key: String) -> bool:
	if _sfx_player == null or _muted:
		return false
	var s_path: String = DataLoader.get_audio_track_path("sfx", sfx_key)
	if s_path == "":
		return false
	var stream: AudioStream = DataLoader.load_audio_stream_safe(s_path)
	if stream == null:
		return false
	_sfx_player.stream = stream
	_sfx_player.play()
	return true

func is_muted() -> bool:
	return SettingsManager.muted

func toggle_mute() -> bool:
	SettingsManager.set_muted(not SettingsManager.muted)
	return SettingsManager.muted

func play_sfx(sfx_key: String, fallback_freq: float = 440.0, fallback_dur: float = 0.08) -> void:
	if _try_play_custom_sfx(sfx_key):
		return
	_sfx_kind = sfx_key
	_sfx_timer = fallback_dur
	_sfx_freq = fallback_freq

func play_ui_click() -> void:
	play_cassette_click()

func play_cassette_click() -> void:
	if _try_play_custom_sfx("click"):
		return
	_sfx_kind = "click"
	_sfx_timer = 0.06
	_sfx_freq = 640.0

func play_interrupt_hit() -> void:
	if _try_play_custom_sfx("hit"):
		return
	_sfx_kind = "hit"
	_sfx_timer = 0.14
	_sfx_freq = 280.0

func play_crisis_buzz() -> void:
	if _try_play_custom_sfx("buzz"):
		return
	_sfx_kind = "buzz"
	_sfx_timer = 0.35
	_sfx_freq = 110.0

func play_boeing_roar() -> void:
	if _try_play_custom_sfx("roar") or _try_play_custom_sfx("boeing"):
		return
	_sfx_kind = "boeing"
	_sfx_timer = 2.6
	_sfx_freq = 72.0

func play_radio_zap() -> void:
	if _try_play_custom_sfx("zap"):
		return
	_sfx_kind = "zap"
	_sfx_timer = 0.20
	_sfx_freq = 320.0

func play_charge_alert() -> void:
	if _try_play_custom_sfx("charge_alert"):
		return
	_sfx_kind = "charge_alert"
	_sfx_timer = 0.28
	_sfx_freq = 520.0

func _process(_delta: float) -> void:
	if _playback == null or _muted:
		return
	var frames_avail: int = _playback.get_frames_available()
	if frames_avail <= 0:
		return
	var to_push: int = mini(frames_avail, 1024)
	var dt: float = 1.0 / _mix_rate
	var is_night: bool = GameState.phase == "night"
	var station_idx: int = GameState.current_station_idx
	var is_phantom_fm: bool = false
	var st_count: int = DataLoader.radio_stations.size()
	if st_count > 0:
		var st_dict: Dictionary = DataLoader.radio_stations[posmod(station_idx, st_count)]
		is_phantom_fm = bool(st_dict.get("white_noise_ambience", false))
	var preset: String = str(DataLoader.audio_config.get("procedural_preset", "cold_wave_fm" if st_count > 0 else "none"))
	var radio_on: bool = SettingsManager.radio_ambience and (preset == "cold_wave_fm") and DataLoader.get_theme_flag("cold_wave_ambience", DataLoader.get_theme_flag("show_radio_widget", st_count > 0))

	for i in range(to_push):
		var sample: float = 0.0

		if radio_on:
			if is_night and not title_mode:
				_phase_bass += 65.4 * dt
				if _phase_bass > 1.0:
					_phase_bass -= 1.0
				var pulse_env: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
				var saw: float = (_phase_bass * 2.0 - 1.0) * 0.035 * pulse_env
				sample += saw

			if is_phantom_fm and not title_mode:
				sample += _next_noise() * (0.025 if is_night else 0.038)
			elif title_mode:
				_phase_bass += 55.0 * dt
				if _phase_bass > 1.0:
					_phase_bass -= 1.0
				var hum: float = sin(_phase_bass * TAU) * 0.010
				sample += _next_noise() * 0.012 + hum

		if _sfx_timer > 0.0:
			_sfx_timer -= dt
			_phase_wave += _sfx_freq * dt
			if _phase_wave > 1.0:
				_phase_wave -= 1.0
			if _sfx_kind == "click":
				sample += sin(_phase_wave * TAU) * 0.24 * clampf(_sfx_timer / 0.06, 0.0, 1.0)
			elif _sfx_kind == "hit":
				var env_h: float = clampf(_sfx_timer / 0.14, 0.0, 1.0)
				sample += (sin(_phase_wave * TAU) + _next_noise() * 0.35) * 0.26 * env_h
			elif _sfx_kind == "buzz":
				var sq: float = 1.0 if _phase_wave < 0.5 else -1.0
				sample += sq * 0.12 * clampf(_sfx_timer / 0.35, 0.0, 1.0)
			elif _sfx_kind == "boeing":
				var env_b: float = sin(clampf(_sfx_timer / 2.6, 0.0, 1.0) * PI)
				sample += (_next_noise() * 0.22 + sin(_phase_wave * TAU) * 0.14) * env_b
			elif _sfx_kind == "zap":
				sample += _next_noise() * 0.18 * clampf(_sfx_timer / 0.20, 0.0, 1.0)
			elif _sfx_kind == "charge_alert":
				var tone_mult: float = 1.0 if fmod(_sfx_timer, 0.14) > 0.07 else 0.75
				var env_c: float = clampf(_sfx_timer / 0.28, 0.0, 1.0)
				sample += sin(_phase_wave * TAU * tone_mult) * 0.28 * env_c
			else:
				sample += sin(_phase_wave * TAU) * 0.20 * clampf(_sfx_timer / 0.08, 0.0, 1.0)

		sample = clampf(sample, -0.65, 0.65)
		_playback.push_frame(Vector2(sample, sample))

func _next_noise() -> float:
	_noise_seed = (_noise_seed * 1103515245 + 12345) & 0x7fffffff
	return (float(_noise_seed) / float(0x7fffffff)) * 2.0 - 1.0
