extends Node

## 零外部依赖 44.1kHz 16-bit PCM 程序化合成音效引擎
## 提供纸牌摩挲、厚卡落桌、亚克力筹码碰撞、监护仪脉冲、熄灯低鸣与印章敲击反馈

const SAMPLE_RATE := 44100
var _players: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _cache: Dictionary = {}
var _cache_mutex: Mutex = Mutex.new()
var _synth_task_id: int = -1
var muted: bool = false
var master_volume_db: float = -5.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(14):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_build_instant_ui_sounds()
	if OS.has_feature("web"):
		_build_sound_bank()
	else:
		_synth_task_id = WorkerThreadPool.add_task(_build_sound_bank)

func _exit_tree() -> void:
	if _synth_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_synth_task_id)
		_synth_task_id = -1

func _get_cached_stream(key: String, fallback_key: String = "") -> AudioStreamWAV:
	_cache_mutex.lock()
	var s: AudioStreamWAV = _cache.get(key) as AudioStreamWAV
	if s == null and fallback_key != "":
		s = _cache.get(fallback_key) as AudioStreamWAV
	_cache_mutex.unlock()
	return s

func _store_cached_batch(entries: Dictionary) -> void:
	_cache_mutex.lock()
	for k in entries.keys():
		_cache[k] = entries[k]
	_cache_mutex.unlock()

func _build_instant_ui_sounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027051
	var quick := {}
	quick["btn"] = _synth(0.035, func(t: float) -> float:
		return sin(TAU * 1020.0 * t) * exp(-t * 95.0) * 0.38
	)
	quick["hover"] = _synth(0.055, func(t: float) -> float:
		var env := exp(-t * 68.0) * sin(minf(t * 280.0, PI * 0.5))
		var noise := rng.randf_range(-1.0, 1.0) * 0.38
		var tone := sin(TAU * (1280.0 + t * 1800.0) * t) * 0.22
		return (noise + tone) * env
	)
	_store_cached_batch(quick)

func _play_stream(stream: AudioStreamWAV, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	if muted or stream == null or _players.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		return
	var p := _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = clampf(pitch, 0.5, 2.2)
	p.volume_db = master_volume_db + vol_offset_db
	p.play()

func play_card_hover(pitch_jitter: float = 0.0) -> void:
	_play_stream(_get_cached_stream("hover"), 1.0 + pitch_jitter, -7.0)

func play_card_draw(index: int = 0) -> void:
	_play_stream(_get_cached_stream("draw"), 0.96 + minf(index * 0.035, 0.28), -3.0)

func play_card_slap(card_type: String = "green") -> void:
	match card_type:
		"blue":
			_play_stream(_get_cached_stream("slap_blue"), 1.0, -1.0)
		"red":
			_play_stream(_get_cached_stream("slap_red"), 1.0, -0.5)
		_:
			_play_stream(_get_cached_stream("slap_green"), 1.0, -1.5)

func play_chip_clink(combo_step: int = 0) -> void:
	var pitch := 0.95 + minf(combo_step * 0.055, 0.55)
	_play_stream(_get_cached_stream("chip"), pitch, -3.5)

func play_cursor_tick() -> void:
	_play_stream(_get_cached_stream("tick"), randf_range(0.97, 1.05), -6.0)

func play_map_unlock(ring: int = 1) -> void:
	var pitch := 0.92 + (ring - 1) * 0.14
	_play_stream(_get_cached_stream("unlock"), pitch, -1.5)

func play_alarm_pulse() -> void:
	_play_stream(_get_cached_stream("alarm"), 1.0, -2.0)

func play_chaos_alarm() -> void:
	play_alarm_pulse()

func play_fan_spread(card_count: int = 8) -> void:
	var key := "fan_spread_short" if card_count <= 4 else "fan_spread"
	var clamped_cnt := clampi(card_count, 1, 14)
	var pitch := clampf(1.07 - float(clamped_cnt) * 0.011, 0.88, 1.10)
	_play_stream(_get_cached_stream(key), pitch, -3.5)

func play_fan_gather() -> void:
	_play_stream(_get_cached_stream("fan_gather"), randf_range(0.98, 1.03), -3.0)

func play_card_discard_slide(idx: int = 0) -> void:
	var pitch := clampf(1.03 - minf(float(maxi(0, idx)) * 0.035, 0.24), 0.76, 1.12)
	_play_stream(_get_cached_stream("discard_slide"), pitch, -3.2)

func play_discard_settle() -> void:
	_play_stream(_get_cached_stream("discard_settle"), randf_range(0.97, 1.03), -2.5)

func play_lights_out() -> void:
	_play_stream(_get_cached_stream("lights_out"), 1.0, -1.0)

func play_morning_chime() -> void:
	_play_stream(_get_cached_stream("morning"), 1.0, -2.5)

func play_stamp() -> void:
	_play_stream(_get_cached_stream("stamp"), 1.0, -1.0)

func play_error() -> void:
	_play_stream(_get_cached_stream("error"), 1.0, -4.0)

func play_button() -> void:
	_play_stream(_get_cached_stream("btn"), randf_range(0.98, 1.03), -6.5)

func play_undo() -> void:
	_play_stream(_get_cached_stream("undo", "btn"), 1.0, -3.0)

func _build_sound_bank() -> void:
	var built := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027051

	# 0. 时光倒流撤回声（轻快抽回摩擦 + 880Hz 落回 587.33Hz 五度下行清音）
	built["undo"] = _synth(0.14, func(t: float) -> float:
		var slip := rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.30
		var f_u := 880.0 if t < 0.048 else 587.33
		var chime_u := sin(TAU * f_u * t) * exp(-t * 15.0) * 0.32
		return slip + chime_u
	)

	# 1. 轻盈纸牌摩挲（带滤波白噪 + 高频短促泛音）
	built["hover"] = _synth(0.055, func(t: float) -> float:
		var env := exp(-t * 68.0) * sin(minf(t * 280.0, PI * 0.5))
		var noise := rng.randf_range(-1.0, 1.0) * 0.38
		var tone := sin(TAU * (1280.0 + t * 1800.0) * t) * 0.22
		return (noise + tone) * env
	)

	# 2. 抽牌滑出声（摩擦扫频）
	built["draw"] = _synth(0.11, func(t: float) -> float:
		var env := sin(PI * clampf(t / 0.11, 0.0, 1.0)) * exp(-t * 16.0)
		var n := rng.randf_range(-1.0, 1.0) * 0.42
		var body := sin(TAU * (520.0 + t * 2400.0) * t) * 0.28
		return (n + body) * env
	)

	# 3. 绿牌落桌（厚卡纸低频拍击 + 温暖医疗五度泛音）
	built["slap_green"] = _synth(0.22, func(t: float) -> float:
		var thud := sin(TAU * (155.0 * exp(-t * 22.0) + 52.0) * t) * exp(-t * 28.0) * 0.75
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 85.0) * 0.45
		var chime := (sin(TAU * 587.33 * t) + 0.5 * sin(TAU * 880.0 * t)) * exp(-t * 14.0) * 0.22
		return thud + snap + chime
	)

	# 4. 蓝牌入驻（厚卡落座 + 清冷监护仪双音锁扣）
	built["slap_blue"] = _synth(0.28, func(t: float) -> float:
		var thud := sin(TAU * (140.0 * exp(-t * 20.0) + 48.0) * t) * exp(-t * 26.0) * 0.68
		var f := 659.25 if t < 0.07 else 987.77
		var ping := sin(TAU * f * t) * exp(-t * 11.0) * 0.28
		return thud + ping
	)

	# 5. 红牌事件（重拍 + 警戒下行和弦脉冲）
	built["slap_red"] = _synth(0.32, func(t: float) -> float:
		var thud := sin(TAU * (170.0 * exp(-t * 18.0) + 45.0) * t) * exp(-t * 20.0) * 0.78
		var siren := (sin(TAU * (740.0 - t * 520.0) * t) + 0.4 * sin(TAU * 370.0 * t)) * exp(-t * 9.0) * 0.30
		return thud + siren
	)

	# 6. 亚克力筹码清脆碰撞
	built["chip"] = _synth(0.095, func(t: float) -> float:
		var env := exp(-t * 42.0)
		var c1 := sin(TAU * 2180.0 * t) * 0.42
		var c2 := sin(TAU * 3490.0 * t) * exp(-t * 65.0) * 0.32
		var click := rng.randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.28
		return (c1 + c2 + click) * env
	)

	# 7. 轨道游标刻度声
	built["tick"] = _synth(0.045, func(t: float) -> float:
		return (sin(TAU * 1480.0 * t) * 0.45 + rng.randf_range(-1.0, 1.0) * 0.25) * exp(-t * 78.0)
	)

	# 8. 点亮医院房间节点（继电器闭合 + 澄澈三和弦）
	built["unlock"] = _synth(0.34, func(t: float) -> float:
		var latch := sin(TAU * 240.0 * t) * exp(-t * 48.0) * 0.45
		var c := sin(TAU * 523.25 * t) * 0.22
		var e := sin(TAU * 659.25 * maxf(0.0, t - 0.035)) * 0.22
		var g := sin(TAU * 783.99 * maxf(0.0, t - 0.07)) * 0.24
		return latch + (c + e + g) * exp(-t * 7.5)
	)

	# 9. 混乱推进警报声
	built["alarm"] = _synth(0.38, func(t: float) -> float:
		var pulse := 1.0 if fmod(t, 0.16) < 0.09 else 0.2
		var tone := (sin(TAU * 622.25 * t) + 0.45 * sin(TAU * 311.13 * t)) * 0.32
		return tone * pulse * exp(-t * 4.5)
	)

	# 10. 十点整熄灯（日光灯继电器啪嗒断电 + 低沉夜色余韵）
	built["lights_out"] = _synth(0.55, func(t: float) -> float:
		var relay := (rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 190.0 * t) * 0.5) * exp(-t * 55.0)
		var relay2 := 0.0
		if t > 0.065:
			var t2 := t - 0.065
			relay2 = sin(TAU * 125.0 * t2) * exp(-t2 * 45.0) * 0.45
		var hum := (sin(TAU * 110.0 * t) + 0.5 * sin(TAU * 164.81 * t)) * exp(-t * 3.8) * 0.26
		return relay + relay2 + hum
	)

	# 11. 晨间破晓提示音
	built["morning"] = _synth(0.42, func(t: float) -> float:
		var a := sin(TAU * 587.33 * t) * exp(-t * 7.5) * 0.26
		var b := 0.0
		if t > 0.09:
			var t2 := t - 0.09
			b = sin(TAU * 880.0 * t2) * exp(-t2 * 6.5) * 0.30
		return a + b
	)

	# 12. 宣告里程碑 / 落座印章重击
	built["stamp"] = _synth(0.26, func(t: float) -> float:
		var impact := sin(TAU * (120.0 * exp(-t * 18.0) + 42.0) * t) * exp(-t * 20.0) * 0.85
		var ring := sin(TAU * 1046.5 * t) * exp(-t * 14.0) * 0.20
		return impact + ring
	)

	# 13. 条件不足轻提示
	built["error"] = _synth(0.18, func(t: float) -> float:
		var f := 260.0 if t < 0.08 else 205.0
		return sin(TAU * f * t) * exp(-t * 14.0) * 0.36
	)

	# 14. 临床按键微响
	built["btn"] = _synth(0.035, func(t: float) -> float:
		return sin(TAU * 1020.0 * t) * exp(-t * 95.0) * 0.38
	)

	# 15. 多脉冲纸张铺展音（少牌紧凑四连脉冲与标准七连扇展脉冲）
	var spread_short_times: Array[float] = [0.0, 0.034, 0.070, 0.108]
	built["fan_spread_short"] = _synth(0.175, func(t: float) -> float:
		var acc: float = 0.0
		for pi in range(spread_short_times.size()):
			var dt: float = t - spread_short_times[pi]
			if dt >= 0.0 and dt < 0.062:
				var env: float = sin(minf(dt * 260.0, PI * 0.5)) * exp(-dt * 88.0)
				var gain: float = 0.26 + float(pi) * 0.03
				var n: float = rng.randf_range(-1.0, 1.0) * 0.44
				var tone: float = sin(TAU * (960.0 + float(pi) * 165.0 + dt * 1200.0) * dt) * 0.24
				acc += (n + tone) * env * gain
		return acc
	)

	var spread_times: Array[float] = [0.0, 0.029, 0.060, 0.093, 0.128, 0.165, 0.204]
	built["fan_spread"] = _synth(0.265, func(t: float) -> float:
		var acc: float = 0.0
		for pi in range(spread_times.size()):
			var dt: float = t - spread_times[pi]
			if dt >= 0.0 and dt < 0.060:
				var env: float = sin(minf(dt * 270.0, PI * 0.5)) * exp(-dt * 92.0)
				var gain: float = 0.22 + float(pi) * 0.022
				var n: float = rng.randf_range(-1.0, 1.0) * 0.44
				var tone: float = sin(TAU * (890.0 + float(pi) * 135.0 + dt * 1150.0) * dt) * 0.23
				acc += (n + tone) * env * gain
		return acc
	)

	# 16. 拢牌轻磕音（纸牌收拢擦声接卡叠齐边轻磕）
	built["fan_gather"] = _synth(0.165, func(t: float) -> float:
		var brush: float = 0.0
		if t < 0.062:
			var b_env: float = sin(PI * clampf(t / 0.062, 0.0, 1.0))
			brush = (rng.randf_range(-1.0, 1.0) * 0.30 + sin(TAU * (1180.0 - t * 4200.0) * t) * 0.16) * b_env
		var tap: float = 0.0
		if t >= 0.050:
			var dt: float = t - 0.050
			var thock: float = sin(TAU * (230.0 * exp(-dt * 36.0) + 92.0) * dt) * exp(-dt * 42.0) * 0.62
			var edge_click: float = (sin(TAU * 1380.0 * dt) * 0.22 + rng.randf_range(-1.0, 1.0) * 0.24) * exp(-dt * 115.0)
			tap = thock + edge_click
		return brush + tap
	)

	# 17. 弃牌滑出声（下行滤波纸张摩擦扫频）
	var lp_state: Array[float] = [0.0]
	built["discard_slide"] = _synth(0.14, func(t: float) -> float:
		var u: float = clampf(t / 0.14, 0.0, 1.0)
		var env: float = sin(PI * u) * exp(-t * 10.5)
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var cutoff_alpha: float = lerpf(0.56, 0.08, u)
		lp_state[0] = lp_state[0] + cutoff_alpha * (raw_n - lp_state[0])
		var phase_sweep: float = TAU * (1320.0 * t - 3100.0 * t * t)
		var body: float = sin(phase_sweep) * 0.24
		return (lp_state[0] * 0.56 + body) * env
	)

	# 18. 厚纸落叠软拍音（弃牌归入牌堆时的低频空气缓冲与纸叠轻拍）
	var settle_lp: Array[float] = [0.0]
	built["discard_settle"] = _synth(0.145, func(t: float) -> float:
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		settle_lp[0] = settle_lp[0] + 0.24 * (raw_n - settle_lp[0])
		var air_puff: float = settle_lp[0] * exp(-t * 68.0) * 0.42
		var soft_thud: float = sin(TAU * (126.0 * exp(-t * 26.0) + 56.0) * t) * exp(-t * 32.0) * 0.64
		var paper_body: float = sin(TAU * 395.0 * t) * exp(-t * 50.0) * 0.17
		return air_puff + soft_thud + paper_body
	)
	_store_cached_batch(built)

func _synth(duration: float, fn: Callable) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var s := clampf(float(fn.call(t)), -0.98, 0.98)
		var pcm := int(round(s * 32767.0))
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
