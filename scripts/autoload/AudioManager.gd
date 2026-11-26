extends Node

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _using_a: bool = true
var _current_music: String = ""

var _voice_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _stream_cache: Dictionary = {}

var _music_duck_db: float = 0.0
var _target_music_db: float = -6.0
var _active_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	_voice_player = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	add_child(_voice_player)
	_voice_player.finished.connect(_on_voice_finished)

	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)

	apply_volumes()


func apply_volumes() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var lin := clampf(SaveManager.master_volume, 0.0001, 1.0)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(lin))
	var mus_lin := clampf(SaveManager.music_volume, 0.0001, 1.0)
	_target_music_db = linear_to_db(mus_lin) - 4.0
	var active := _music_a if _using_a else _music_b
	if active.playing:
		active.volume_db = _target_music_db + _music_duck_db


func load_wav(path: String, make_loop: bool = false) -> AudioStream:
	var cache_key := path + ("|loop" if make_loop else "")
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key]
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res == null:
		return null
	if make_loop and res is AudioStreamWAV:
		var wav: AudioStreamWAV = res.duplicate()
		var bytes_per_frame := 2 * (2 if wav.stereo else 1)
		if wav.format == AudioStreamWAV.FORMAT_8_BITS:
			bytes_per_frame = 1 * (2 if wav.stereo else 1)
		if bytes_per_frame > 0 and wav.data.size() > bytes_per_frame:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.data.size() / bytes_per_frame)
		_stream_cache[cache_key] = wav
		return wav
	_stream_cache[cache_key] = res
	return res


func play_music(track_name: String, fade_time: float = 1.6) -> void:
	if track_name == _current_music and ((_using_a and _music_a.playing) or (not _using_a and _music_b.playing)):
		return
	_current_music = track_name
	var path := "res://assets/audio/music/%s.wav" % track_name
	var stream := load_wav(path, true)
	if stream == null:
		return

	var incoming := _music_b if _using_a else _music_a
	var outgoing := _music_a if _using_a else _music_b
	_using_a = not _using_a

	incoming.stream = stream
	incoming.volume_db = -48.0
	incoming.play()

	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween().set_parallel(true)
	_active_tween.tween_property(incoming, "volume_db", _target_music_db + _music_duck_db, fade_time)
	if outgoing.playing:
		_active_tween.tween_property(outgoing, "volume_db", -52.0, fade_time)
		_active_tween.chain().tween_callback(outgoing.stop)


func stop_music(fade_time: float = 1.0) -> void:
	_current_music = ""
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween().set_parallel(true)
	if _music_a.playing:
		_active_tween.tween_property(_music_a, "volume_db", -52.0, fade_time)
	if _music_b.playing:
		_active_tween.tween_property(_music_b, "volume_db", -52.0, fade_time)
	_active_tween.chain().tween_callback(func():
		_music_a.stop()
		_music_b.stop()
	)


func play_sfx(sfx_name: String, volume_db: float = -3.0, pitch_scale: float = 1.0) -> void:
	var path := "res://assets/audio/sfx/%s.wav" % sfx_name
	var stream := load_wav(path, false)
	if stream == null:
		return
	var chosen: AudioStreamPlayer = _sfx_pool[0]
	for p in _sfx_pool:
		if not p.playing:
			chosen = p
			break
	chosen.stream = stream
	chosen.volume_db = volume_db
	chosen.pitch_scale = pitch_scale
	chosen.play()


func play_sfx_3d(sfx_name: String, world_pos: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0, max_distance: float = 42.0) -> void:
	var path := "res://assets/audio/sfx/%s.wav" % sfx_name
	var stream := load_wav(path, false)
	if stream == null:
		return
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		play_sfx(sfx_name, volume_db, pitch_scale)
		return
	var p3d := AudioStreamPlayer3D.new()
	p3d.stream = stream
	p3d.volume_db = volume_db
	p3d.pitch_scale = pitch_scale
	p3d.max_distance = max_distance
	p3d.unit_size = 5.5
	tree.current_scene.add_child(p3d)
	p3d.global_position = world_pos
	p3d.finished.connect(p3d.queue_free)
	p3d.play()


func play_voice(voice_id: String, volume_db: float = 1.5) -> float:
	stop_voice()
	if not SaveManager.voice_enabled or voice_id.is_empty():
		return 0.0
	var path := "res://assets/audio/voices/%s.wav" % voice_id
	var stream := load_wav(path, false)
	if stream == null:
		return 0.0
	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.play()
	_set_music_duck(-7.5)
	return stream.get_length()


func stop_voice() -> void:
	if _voice_player.playing:
		_voice_player.stop()
	_set_music_duck(0.0)


func is_voice_playing() -> bool:
	return _voice_player.playing


func _on_voice_finished() -> void:
	_set_music_duck(0.0)


func _exit_tree() -> void:
	if _music_a: _music_a.stop(); _music_a.stream = null
	if _music_b: _music_b.stop(); _music_b.stream = null
	if _voice_player: _voice_player.stop(); _voice_player.stream = null
	for p in _sfx_pool:
		p.stop()
		p.stream = null
	_stream_cache.clear()


func _set_music_duck(duck_db: float) -> void:
	_music_duck_db = duck_db
	var active := _music_a if _using_a else _music_b
	if active.playing:
		var tw := create_tween()
		tw.tween_property(active, "volume_db", _target_music_db + _music_duck_db, 0.35)
