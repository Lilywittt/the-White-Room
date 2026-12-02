extends Node

const MIX_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 6

const SFX_ALIASES: Dictionary = {
	"knock_wall": "knock",
	"wall_knock": "knock",
	"wall_thud": "knock",
	"tap": "knock",
	"bowl_break": "shatter",
	"break": "shatter",
	"crash": "shatter",
	"glass": "shatter",
	"headache": "tinnitus",
	"ear_ring": "tinnitus",
	"pain": "tinnitus",
	"pulse": "tinnitus",
	"psy_pulse": "tinnitus",
	"siren": "alarm",
	"alert": "alarm",
	"emergency": "alarm",
	"slide_door": "door",
	"door_slide": "door",
	"palm_door": "door",
	"open_door": "door",
	"car_hum": "door",
	"city_breeze": "door",
	"paper_fall": "step",
	"clap": "knock",
	"splash": "water",
	"water_splash": "water",
	"bubble_pop": "water",
	"drown": "water",
	"bubbles": "water",
	"foam": "water",
	"music": "music_box",
	"chime": "music_box",
	"melody": "music_box",
	"telepathy_hum": "pickup",
	"candy_drop": "pickup",
	"fragment": "pickup",
	"memory": "pickup",
	"unlock": "pickup",
	"star": "pickup",
	"whip_zap": "whip",
	"shock": "whip",
	"slap": "whip",
	"hit": "whip",
	"footstep": "step",
	"walk": "step",
	"ui": "click",
	"select": "click",
}

var muted: bool = false
var _is_headless: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _last_type_msec: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20260303
	var disp := DisplayServer.get_name().to_lower()
	var drv := AudioServer.get_driver_name().to_lower()
	_is_headless = (disp == "headless" or drv == "dummy")

	_build_all_streams()
	if not _is_headless:
		for i in range(PLAYER_POOL_SIZE):
			var p := AudioStreamPlayer.new()
			p.name = "SfxChannel_%d" % i
			p.volume_db = -6.0
			add_child(p)
			_players.append(p)


func has_sfx(sfx_name: String) -> bool:
	var key := resolve_sfx_key(sfx_name)
	return _streams.has(key)


func get_stream(sfx_name: String) -> AudioStreamWAV:
	var key := resolve_sfx_key(sfx_name)
	return _streams.get(key, null)


func resolve_sfx_key(sfx_name: String) -> String:
	var clean := sfx_name.strip_edges().to_lower()
	if _streams.has(clean):
		return clean
	if SFX_ALIASES.has(clean):
		return str(SFX_ALIASES[clean])
	return clean


func play_sfx(sfx_name: String, volume_offset_db: float = 0.0) -> void:
	if muted or _is_headless or sfx_name.is_empty():
		return
	if _players.is_empty():
		return

	var key := resolve_sfx_key(sfx_name)
	if key == "type":
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_type_msec < 42:
			return
		_last_type_msec = now_ms

	if not _streams.has(key):
		return

	var stream: AudioStreamWAV = _streams[key]
	var player := _players[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _players.size()
	player.stop()
	player.stream = stream
	var base_db := -7.0
	if key == "type":
		base_db = -15.0
	elif key == "pickup" or key == "music_box":
		base_db = -9.0
	player.volume_db = base_db + volume_offset_db
	player.play()


func _build_all_streams() -> void:
	_streams["knock"] = _synth_knock()
	_streams["shatter"] = _synth_shatter()
	_streams["tinnitus"] = _synth_tinnitus()
	_streams["alarm"] = _synth_alarm()
	_streams["door"] = _synth_door()
	_streams["water"] = _synth_water()
	_streams["music_box"] = _synth_music_box()
	_streams["type"] = _synth_type()
	_streams["pickup"] = _synth_pickup()
	_streams["whip"] = _synth_whip()
	_streams["step"] = _synth_step()
	_streams["click"] = _synth_click()


func _pack_pcm16(samples: PackedFloat32Array) -> AudioStreamWAV:
	var byte_arr := PackedByteArray()
	byte_arr.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampf(samples[i], -1.0, 1.0)
		var s16 := int(roundf(v * 32760.0))
		byte_arr.encode_s16(i * 2, s16)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = byte_arr
	return wav


func _synth_knock() -> AudioStreamWAV:
	var dur := 0.36
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var hits := [0.0, 0.165]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var s := 0.0
		for h in hits:
			var dt: float = t - float(h)
			if dt >= 0.0 and dt < 0.14:
				var env := exp(-dt * 34.0)
				var freq := lerpf(155.0, 82.0, clampf(dt / 0.08, 0.0, 1.0))
				var body := sin(TAU * freq * dt) * 0.75 + sin(TAU * freq * 1.9 * dt) * 0.25
				var thud_noise := (_rng.randf() * 2.0 - 1.0) * exp(-dt * 90.0) * 0.22
				s += (body + thud_noise) * env * 0.72
		buf[i] = s
	return _pack_pcm16(buf)


func _synth_shatter() -> AudioStreamWAV:
	var dur := 0.48
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var shard_offsets := [0.0, 0.045, 0.11, 0.19, 0.27]
	var shard_freqs := [2380.0, 3420.0, 4680.0, 2910.0, 5120.0]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var s := 0.0
		var burst := (_rng.randf() * 2.0 - 1.0) * exp(-t * 28.0) * 0.55
		s += burst
		for k in range(shard_offsets.size()):
			var dt: float = t - float(shard_offsets[k])
			if dt >= 0.0:
				var env := exp(-dt * 18.0)
				var f: float = float(shard_freqs[k])
				s += (sin(TAU * f * dt) * 0.6 + sin(TAU * (f * 1.41) * dt) * 0.4) * env * 0.22
		buf[i] = s * 0.8
	return _pack_pcm16(buf)


func _synth_tinnitus() -> AudioStreamWAV:
	var dur := 0.92
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var fade_in := clampf(t / 0.12, 0.0, 1.0)
		var fade_out := clampf((dur - t) / 0.28, 0.0, 1.0)
		var env := fade_in * fade_out
		var low_pulse := sin(TAU * 68.0 * t + sin(TAU * 4.0 * t) * 0.8) * 0.42
		var high_ring := sin(TAU * 3140.0 * t) * 0.18 + sin(TAU * 3154.0 * t) * 0.12
		buf[i] = (low_pulse + high_ring) * env * 0.75
	return _pack_pcm16(buf)


func _synth_alarm() -> AudioStreamWAV:
	var dur := 0.68
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var cycle := fmod(t, 0.34)
		var freq := 740.0 if cycle < 0.17 else 560.0
		var local_env := clampf(sin((cycle / 0.17) * PI), 0.0, 1.0)
		var tone := sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 2.0 * t) * 0.22 + sin(TAU * freq * 3.0 * t) * 0.10
		buf[i] = tone * local_env * 0.58
	return _pack_pcm16(buf)


func _synth_door() -> AudioStreamWAV:
	var dur := 0.44
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		var raw_noise := (_rng.randf() * 2.0 - 1.0) * 0.38
		lp = lerpf(lp, raw_noise, 0.14)
		var sweep := sin(TAU * lerpf(220.0, 140.0, t / dur) * t) * 0.24
		var latch := sin(TAU * 880.0 * t) * exp(-t * 45.0) * 0.25
		buf[i] = (lp + sweep) * env + latch
	return _pack_pcm16(buf)


func _synth_water() -> AudioStreamWAV:
	var dur := 0.62
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var bubbles := [0.06, 0.21, 0.38]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		var n := (_rng.randf() * 2.0 - 1.0) * 0.45
		lp = lerpf(lp, n, 0.08)
		var s := lp * env * 0.65 + sin(TAU * 96.0 * t) * env * 0.22
		for b in bubbles:
			var dt: float = t - float(b)
			if dt >= 0.0 and dt < 0.11:
				var bf := lerpf(340.0, 760.0, dt / 0.11)
				s += sin(TAU * bf * dt) * exp(-dt * 26.0) * 0.28
		buf[i] = s * 0.85
	return _pack_pcm16(buf)


func _synth_music_box() -> AudioStreamWAV:
	var dur := 0.88
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var notes := [659.25, 783.99, 987.77, 1318.5]
	var starts := [0.0, 0.16, 0.32, 0.48]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var s := 0.0
		for k in range(notes.size()):
			var dt: float = t - float(starts[k])
			if dt >= 0.0:
				var f: float = float(notes[k])
				var env := exp(-dt * 6.5) * clampf(dt / 0.006, 0.0, 1.0)
				s += (sin(TAU * f * dt) * 0.72 + sin(TAU * f * 2.0 * dt) * 0.20 + sin(TAU * f * 3.0 * dt) * 0.08) * env * 0.34
		buf[i] = s
	return _pack_pcm16(buf)


func _synth_type() -> AudioStreamWAV:
	var dur := 0.026
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * 165.0)
		var click_tone := sin(TAU * 1120.0 * t) * 0.55 + sin(TAU * 620.0 * t) * 0.45
		buf[i] = click_tone * env * 0.42
	return _pack_pcm16(buf)


func _synth_pickup() -> AudioStreamWAV:
	var dur := 0.56
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var notes := [523.25, 659.25, 1046.5]
	var starts := [0.0, 0.09, 0.18]
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var s := 0.0
		for k in range(notes.size()):
			var dt: float = t - float(starts[k])
			if dt >= 0.0:
				var f: float = float(notes[k])
				var env := exp(-dt * 7.8) * clampf(dt / 0.005, 0.0, 1.0)
				s += (sin(TAU * f * dt) * 0.76 + sin(TAU * f * 2.0 * dt) * 0.24) * env * 0.36
		buf[i] = s
	return _pack_pcm16(buf)


func _synth_whip() -> AudioStreamWAV:
	var dur := 0.24
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * 24.0)
		var crack := (_rng.randf() * 2.0 - 1.0) * exp(-t * 40.0) * 0.65
		var zap := sin(TAU * lerpf(1600.0, 260.0, clampf(t / 0.12, 0.0, 1.0)) * t) * 0.45
		buf[i] = (crack + zap) * env * 0.8
	return _pack_pcm16(buf)


func _synth_step() -> AudioStreamWAV:
	var dur := 0.055
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * 75.0)
		buf[i] = (sin(TAU * 165.0 * t) * 0.6 + (_rng.randf() * 2.0 - 1.0) * 0.25) * env * 0.38
	return _pack_pcm16(buf)


func _synth_click() -> AudioStreamWAV:
	var dur := 0.04
	var count := int(MIX_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * 110.0)
		buf[i] = sin(TAU * 880.0 * t) * env * 0.45
	return _pack_pcm16(buf)
