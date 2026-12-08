extends Node
## SFX prosedural (PCM16 di-generate saat start) + pemutar musik.

const RATE := 22050

var _streams := {}
var _players := {}
var music_players: Array[AudioStreamPlayer] = []
var _music_idx := 0

func _ready() -> void:
	_built_sfx()
	# pemutar musik (2 player untuk crossfade)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		music_players.append(p)

func _make_player(stream: AudioStream, vol_db := 0.0, polyphony := 4) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	p.max_polyphony = polyphony
	add_child(p)
	return p

func play(name: String, vol_db := 0.0) -> void:
	if not _players.has(name):
		return
	var p: AudioStreamPlayer = _players[name]
	p.volume_db = vol_db
	p.play()

# ---------------------------------------------------------------- musik
func play_music(path: String, fade := true) -> void:
	var stream: AudioStream = load(path)
	if stream == null:
		return
	# kalau sudah memutar stream yang sama, biarkan
	for p in music_players:
		if p.playing and p.stream == stream:
			return
	var target: AudioStreamPlayer = music_players[_music_idx]
	if target.playing and fade:
		var tw := create_tween()
		tw.tween_property(target, "volume_db", -40.0, 0.6)
		tw.tween_callback(target.stop)
		_music_idx = (_music_idx + 1) % 2
		target = music_players[_music_idx]
	elif not fade:
		for p in music_players:
			p.stop()
	target.stream = stream
	target.volume_db = -8.0
	target.play()
	if fade:
		target.volume_db = -40.0
		var tw2 := create_tween()
		tw2.tween_property(target, "volume_db", -8.0, 0.6)

func stop_music(fade := true) -> void:
	for p in music_players:
		if p.playing:
			if fade:
				var tw := create_tween()
				tw.tween_property(p, "volume_db", -40.0, 0.5)
				tw.tween_callback(p.stop)
			else:
				p.stop()

# ---------------------------------------------------------------- generator
func _pcm(freq_from: float, freq_to: float, dur: float, wave: int, vol: float, decay := 2.0, attack := 0.004) -> PackedByteArray:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var attack_n := maxi(int(attack * RATE), 1)
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		var f := lerpf(freq_from, freq_to, t)
		phase += f / RATE
		var s := 0.0
		match wave:
			0: s = signf(sin(TAU * phase)) * 0.6 # square
			1: s = 2.0 * (phase - floorf(phase + 0.5)) # saw
			2: s = sin(TAU * phase) # sine
			3: s = randf_range(-1.0, 1.0) # noise
		var env := pow(1.0 - t, decay)
		if i < attack_n:
			env *= float(i) / attack_n
		var v := int(clampf(s * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return data

func _silence(dur: float) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(int(dur * RATE) * 2)
	return data

func _concat(parts: Array[PackedByteArray]) -> PackedByteArray:
	var out := PackedByteArray()
	for p in parts:
		out.append_array(p)
	return out

func _stream_from(data: PackedByteArray) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

func _built_sfx() -> void:
	#ayunan pedang: noise pendek menyusut
	_streams["swing"] = _stream_from(_pcm(900, 300, 0.14, 3, 0.5, 3.0))
	# tekenan: square turun
	_streams["hit"] = _stream_from(_pcm(220, 70, 0.12, 0, 0.55, 4.0))
	# kena damage player
	_streams["hurt"] = _stream_from(_concat([
		_pcm(300, 120, 0.18, 1, 0.5, 3.0),
		_pcm(160, 90, 0.12, 1, 0.4, 3.0),
	]))
	# koin
	_streams["coin"] = _stream_from(_concat([
		_pcm(900, 900, 0.05, 0, 0.4, 1.0),
		_pcm(1350, 1350, 0.09, 0, 0.4, 1.5),
	]))
	# ramuan
	_streams["potion"] = _stream_from(_pcm(420, 980, 0.25, 2, 0.45, 1.2, 0.01))
	# musuh mati
	_streams["enemy_die"] = _stream_from(_concat([
		_pcm(400, 80, 0.22, 0, 0.5, 3.0),
		_pcm(300, 60, 0.15, 3, 0.3, 4.0),
	]))
	# boss roar
	_streams["roar"] = _stream_from(_concat([
		_pcm(110, 45, 0.5, 1, 0.6, 1.5),
		_pcm(70, 40, 0.35, 3, 0.25, 2.0),
	]))
	# pintu / gerbang
	_streams["door"] = _stream_from(_concat([
		_pcm(150, 60, 0.2, 3, 0.4, 3.0),
		_pcm(90, 50, 0.15, 0, 0.3, 3.0),
	]))
	# UI tolak
	_streams["denied"] = _stream_from(_pcm(140, 110, 0.09, 0, 0.4, 2.0))
	# serangan musuh lempar
	_streams["throw"] = _stream_from(_pcm(700, 350, 0.1, 2, 0.35, 3.0))
	# masuk area
	_streams["enter"] = _stream_from(_concat([
		_pcm(500, 700, 0.1, 2, 0.35, 1.5),
		_pcm(700, 1000, 0.14, 2, 0.35, 1.5),
	]))
	# jingle menang (nada naik)
	_streams["victory"] = _stream_from(_concat([
		_pcm(523, 523, 0.12, 0, 0.4, 1.0), _silence(0.03),
		_pcm(659, 659, 0.12, 0, 0.4, 1.0), _silence(0.03),
		_pcm(784, 784, 0.12, 0, 0.4, 1.0), _silence(0.03),
		_pcm(1047, 1047, 0.3, 0, 0.45, 1.2),
	]))
	# kalah (nada turun)
	_streams["gameover"] = _stream_from(_concat([
		_pcm(392, 392, 0.2, 1, 0.4, 1.5), _silence(0.05),
		_pcm(330, 330, 0.2, 1, 0.4, 1.5), _silence(0.05),
		_pcm(262, 262, 0.2, 1, 0.4, 1.5), _silence(0.05),
		_pcm(196, 130, 0.5, 1, 0.45, 1.5),
	]))
	# heartbeat pelan saat HP kritis
	_streams["heartbeat"] = _stream_from(_concat([
		_pcm(70, 45, 0.1, 3, 0.5, 3.0), _silence(0.08),
		_pcm(60, 40, 0.12, 3, 0.4, 3.0),
	]))

	for k in _streams:
		_players[k] = _make_player(_streams[k])
