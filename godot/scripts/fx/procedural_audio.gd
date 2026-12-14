extends Node

## 零外部依赖 44.1kHz 16-bit PCM 程序化合成音效引擎
## 配备 20 路短音效并发轮询池与 1 路独立环境声道，覆盖全局六组系统动画音效及三天十二步病房环境声

const SAMPLE_RATE := 44100
const POOL_CHANNELS := 20
const BLUE_CHORD_RATIOS: Array[float] = [1.0, 1.2599, 1.4983, 1.8877, 2.2449, 2.8284]
const TRUTH_NAIL_PITCHES: Array[float] = [1.00, 1.189, 1.414]
const WALL_KNOCK_VOLS: Array[float] = [-3.2, -2.0, -0.8]
const WALL_KNOCK_PITCHES: Array[float] = [0.98, 1.00, 0.96]

var _players: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer = null
var _ambience_tween: Tween = null
var _current_ambience_stage: String = "silent"
var _pool_idx: int = 0
var _cache: Dictionary = {}
var _cache_mutex: Mutex = Mutex.new()
var _synth_task_id: int = -1
var muted: bool = false
var master_volume_db: float = -5.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(POOL_CHANNELS):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Master"
	_ambience_player.volume_db = -60.0
	add_child(_ambience_player)

	_build_instant_ui_sounds()
	if OS.has_feature("web"):
		_build_sound_bank()
	else:
		_synth_task_id = WorkerThreadPool.add_task(_build_sound_bank)


func _exit_tree() -> void:
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = null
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
	quick["ecg_beep"] = _synth(0.150, func(t: float) -> float:
		var att := minf(1.0, t / 0.004)
		var gate := 1.0 if t < 0.085 else exp(-(t - 0.085) * 48.0)
		var env := att * gate
		return (sin(TAU * 1046.50 * t) * 0.44 + sin(TAU * 2093.0 * t) * 0.07) * env
	)
	var anes_lp: Array[float] = [0.0]
	quick["anesthesia_swell"] = _synth(0.380, func(t: float) -> float:
		var env := sin(PI * clampf(t / 0.38, 0.0, 1.0))
		var raw_n := rng.randf_range(-1.0, 1.0)
		anes_lp[0] = anes_lp[0] + 0.06 * (raw_n - anes_lp[0])
		return (sin(TAU * (130.81 + 42.0 * t) * t) * 0.22 + anes_lp[0] * 0.18) * env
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
	p.pitch_scale = clampf(pitch, 0.4, 3.2)
	p.volume_db = master_volume_db + vol_offset_db
	p.play()


# ==================== 既有基础音效接口 ====================

func play_card_hover(pitch_jitter: float = 0.0) -> void:
	_play_stream(_get_cached_stream("hover"), 1.0 + pitch_jitter, -7.0)


func play_card_draw(index: int = 0) -> void:
	_play_stream(_get_cached_stream("draw"), 0.96 + minf(float(index) * 0.035, 0.28), -3.0)


func play_card_slap(card_type: String = "green") -> void:
	match card_type:
		"blue":
			_play_stream(_get_cached_stream("slap_blue"), 1.0, -1.0)
		"red":
			_play_stream(_get_cached_stream("slap_red"), 1.0, -0.5)
		_:
			_play_stream(_get_cached_stream("slap_green"), 1.0, -1.5)


func play_chip_clink(combo_step: int = 0) -> void:
	var pitch := 0.95 + minf(float(combo_step) * 0.055, 0.55)
	_play_stream(_get_cached_stream("chip"), pitch, -3.5)


func play_cursor_tick() -> void:
	_play_stream(_get_cached_stream("tick"), randf_range(0.97, 1.05), -6.0)


func play_map_unlock(ring: int = 1) -> void:
	var pitch := 0.92 + float(ring - 1) * 0.14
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


func play_discard_settle(vol_offset_db: float = -2.5) -> void:
	_play_stream(_get_cached_stream("discard_settle"), randf_range(0.97, 1.03), vol_offset_db)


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


func play_quiet_clue_tap() -> void:
	_play_stream(_get_cached_stream("quiet_tap", "btn"), randf_range(0.98, 1.03), -12.5)


func play_undo() -> void:
	_play_stream(_get_cached_stream("undo", "btn"), 1.0, -3.0)


# ==================== 动画 01 ~ 06 全局系统合成音效接口 ====================

## 动画 01A：1046.5Hz 临床心电监护仪峰值短促「嘀」声（150ms）
func play_ecg_monitor_beep() -> void:
	_play_stream(_get_cached_stream("ecg_beep", "btn"), 1.0, -2.0)


## 动画 01A：麻药苏醒微睁畏光时的耳鸣低通呼吸声（380ms）
func play_anesthesia_focus_swell() -> void:
	_play_stream(_get_cached_stream("anesthesia_swell"), 1.0, -5.5)


## 动画 01B：桌面磨砂遮罩滑盖点亮时的青光扫描与清脆金属滑轨卡入声（zone_idx 每块递增 +1 半音）
func play_zone_rail_unlock(zone_idx: int = 0) -> void:
	var pitch := clampf(1.0 + float(maxi(0, zone_idx)) * 0.059, 1.0, 1.35)
	_play_stream(_get_cached_stream("zone_rail_unlock", "unlock"), pitch, -2.5)


## 动画 02：费用盾机械滚轮逐跳递减咔哒声，step_idx 每跳音高上扬 +2 半音，hits_zero 为 true 时叠加薄荷绿八度五度清音
func play_cost_roller_tick(step_idx: int = 0, hits_zero: bool = false) -> void:
	var pitch := clampf(pow(2.0, float(maxi(0, step_idx)) * 2.0 / 12.0), 1.0, 2.0)
	_play_stream(_get_cached_stream("roller_tick", "tick"), pitch, -2.5)
	if hits_zero:
		_play_stream(_get_cached_stream("roller_zero_mint", "morning"), 1.0, -2.2)


## 动画 03A：绿牌分流化光钻入左侧属性/资源/标志格时的弹跳清响（stream_idx 递增微调音高）
func play_hud_slot_pop(stream_idx: int = 0) -> void:
	var pitch := 0.98 + minf(float(maxi(0, stream_idx)) * 0.06, 0.30)
	_play_stream(_get_cached_stream("hud_slot_pop", "chip"), pitch, -3.5)


## 动画 03B：蓝牌空中由纸牌折叠变形为深石板金属板的机械折页声（170ms）
func play_blue_fold_morph() -> void:
	_play_stream(_get_cached_stream("blue_fold", "fan_gather"), 1.0, -3.5)


## 动画 03B：蓝牌仪器板垂直沉稳落锁声 + 四角铆钉电火花微响（280ms）
func play_blue_latch_lock() -> void:
	_play_stream(_get_cached_stream("blue_latch", "slap_blue"), 1.0, -1.0)


## 动画 03C：红牌原地 3D 翻面露出双叉树深红牌背的硬卡纸弹翻声（190ms）
func play_red_card_flip_seal() -> void:
	_play_stream(_get_cached_stream("red_flip_seal", "draw"), 1.0, -2.5)


## 动画 03C：红牌滑入左侧「已结算事件」红胶囊的档案归匣软拍声（160ms）
func play_red_event_archive_tuck() -> void:
	_play_stream(_get_cached_stream("red_archive_tuck", "discard_settle"), 1.0, -2.8)


## 动画 04：在场蓝牌攒入单枚琥珀方标（未满格）时的蓄能轻响
func play_token_charge_tick(cur_tokens: int, max_tokens: int) -> void:
	var ratio := clampf(float(cur_tokens) / float(maxi(1, max_tokens)), 0.0, 1.0)
	var pitch := lerpf(0.96, 1.26, ratio)
	_play_stream(_get_cached_stream("token_charge", "tick"), pitch, -3.0)


## 动画 04：多张在场蓝牌错峰触发时的递进大九和弦琶音（combo_idx = 0..5 依次对应 C5, E5, G5, B5, D6, F#6）
func play_blue_passive_chord(combo_idx: int = 0, is_auto_draw: bool = false) -> void:
	var clamped := clampi(combo_idx, 0, BLUE_CHORD_RATIOS.size() - 1)
	var pitch := BLUE_CHORD_RATIOS[clamped]
	_play_stream(_get_cached_stream("blue_chord_base", "unlock"), pitch, -2.2)
	if is_auto_draw:
		_play_stream(_get_cached_stream("roller_zero_mint", "morning"), clampf(pitch * 0.75, 0.85, 2.2), -5.0)


## 动画 05：闲置机会青绿微光融入理智条时的温润泛音（240ms）
func play_sanity_wisp_absorb(step_idx: int = 0) -> void:
	var pitch := 1.0 + minf(float(maxi(0, step_idx)) * 0.05, 0.30)
	_play_stream(_get_cached_stream("sanity_wisp", "morning"), pitch, -4.5)


## 动画 05：深色属性格双脉冲「咚-咚」有机心脏搏动声 + 对应音阶微泛音（active_idx = 0..5）
func play_attr_heartbeat_pulse(active_idx: int = 0) -> void:
	var pitch := 0.96 + float(clampi(active_idx, 0, 6)) * 0.04
	_play_stream(_get_cached_stream("attr_heartbeat", "stamp"), pitch, -1.8)


## 动画 05：资源颗粒落入上方库存大字引发数字翻滚时的轻快计数器声
func play_stock_counter_roll(active_idx: int = 0) -> void:
	var pitch := 1.0 + float(clampi(active_idx, 0, 6)) * 0.045
	_play_stream(_get_cached_stream("stock_roll", "tick"), pitch, -4.5)


## 动画 06B：三轨满格三色光束向地图中心疾射汇聚的三声部上行扫频（380ms）
func play_tritrack_convergence_beam() -> void:
	_play_stream(_get_cached_stream("tritrack_beam", "unlock"), 1.0, -1.5)


## 动画 06B：地图中心银白冲击波绽放低频共鸣与晶簇泛音（450ms）
func play_breakout_shockwave() -> void:
	_play_stream(_get_cached_stream("breakout_shock", "stamp"), 1.0, -0.8)


## 动画 06B：纯白双叉树重型气密门合拢咬合声（260ms）
func play_airlock_seal_clank() -> void:
	_play_stream(_get_cached_stream("airlock_clank", "stamp"), 1.0, -1.0)


## 动画 06B：气密门中央红锁转绿电磁锁舌弹开与双音确认声（320ms）
func play_airlock_green_unlatch() -> void:
	_play_stream(_get_cached_stream("airlock_unlatch", "unlock"), 1.0, -1.5)


## 动画 06B：气密门高压泄气嘶声 + 重轨滑开 + 温暖大调破晓和弦铺满（950ms）
func play_airlock_pneumatic_open() -> void:
	_play_stream(_get_cached_stream("airlock_pneumatic", "morning"), 1.0, -1.0)


# ==================== 新手序章三天十二步专属病房环境音效接口 ====================

## 第 1 步 / 第 6 步：单小林头像被动触发轻闪清音（150ms）
func play_role_passive_glint() -> void:
	_play_stream(_get_cached_stream("role_passive_glint", "chip"), 1.0, -3.0)


## 第 2 步：病房墙上旧屏幕自下而上通电扫描点亮声（560ms）
func play_old_monitor_boot() -> void:
	_play_stream(_get_cached_stream("old_monitor_boot", "unlock"), 1.0, -3.5)


## 第 3 步：左侧病房隔墙传来的厚墙闷响「咚」（knock_idx = 0, 1, 2 力度递增）
func play_wall_muffled_knock(knock_idx: int = 0) -> void:
	var idx := clampi(knock_idx, 0, 2)
	_play_stream(_get_cached_stream("wall_knock", "stamp"), WALL_KNOCK_PITCHES[idx], WALL_KNOCK_VOLS[idx])


## 第 3 步：《贴墙夜谈》顺着樱粉声波涟漪滑入手牌的柔风纸滑声（380ms）
func play_sakura_ripple_glide() -> void:
	_play_stream(_get_cached_stream("sakura_glide", "draw"), 1.0, -3.2)


## 第 4 步：熄灯前走廊看守巡逻四步皮鞋橡胶底脚步声（860ms）
func play_corridor_patrol_footsteps() -> void:
	_play_stream(_get_cached_stream("corridor_footsteps"), 1.0, -3.0)


## 第 5 步：清晨窗缝微风与灰白晨光拂过牌桌的空气底声（620ms）
func play_dawn_window_breeze() -> void:
	_play_stream(_get_cached_stream("dawn_breeze", "morning"), 1.0, -4.5)


## 第 5 步：晨光中四张候选牌依次翻开的清脆翻牌声（card_idx = 0..3）
func play_card_dawn_flip(card_idx: int = 0) -> void:
	var pitch := 0.96 + float(clampi(card_idx, 0, 5)) * 0.05
	_play_stream(_get_cached_stream("card_dawn_flip", "draw"), pitch, -3.0)


## 第 6 步：病房微暗时门外走廊护士由远及近再远去的低语声（880ms 共振峰滤波粉噪）
func play_corridor_nurse_whisper() -> void:
	_play_stream(_get_cached_stream("nurse_whisper"), 1.0, -6.5)


## 第 6 步：感知格两颗半透明线索虚影上飘再收回的轻灵回音（320ms）
func play_ghost_yield_preview() -> void:
	_play_stream(_get_cached_stream("ghost_yield", "sanity_wisp"), 1.0, -4.0)


## 第 8 步：中环暗红电子锁细小红色电流噼啪声（110ms 轻静电脉冲）
func play_red_lock_static_zap() -> void:
	_play_stream(_get_cached_stream("red_lock_zap", "tick"), randf_range(0.95, 1.06), -6.0)


## 第 8 步：权限冷蓝光束击碎中环暗红电子锁的金属崩裂与清音（340ms）
func play_electronic_lock_shatter() -> void:
	_play_stream(_get_cached_stream("lock_shatter", "unlock"), 1.0, -1.8)


## 第 9 步：查房前远处走廊不锈钢医疗推车滚轮与托盘微颤声（1180ms）
func play_distant_medical_cart_roll() -> void:
	_play_stream(_get_cached_stream("med_cart_roll"), 1.0, -7.5)


## 第 9 步：消耗理智时细碎白光从理智条剥落消散的晶砂声（260ms）
func play_sanity_peel_shimmer() -> void:
	_play_stream(_get_cached_stream("sanity_peel", "chip"), 1.0, -3.8)


## 第 10 步：三枚真相标志像钉子依次钉入左侧标志盘的金属入墙声（nail_idx = 0, 1, 2 音高递增）
func play_truth_nail_pin(nail_idx: int = 0) -> void:
	var idx := clampi(nail_idx, 0, 2)
	_play_stream(_get_cached_stream("truth_nail_pin", "stamp"), TRUTH_NAIL_PITCHES[idx], -2.0)


## 第 10 步：候选牌左上角灰条件格翻转为翡翠绿勾的机械解锁声（card_idx = 0..3）
func play_req_check_flip(card_idx: int = 0) -> void:
	var pitch := 0.96 + float(clampi(card_idx, 0, 5)) * 0.05
	_play_stream(_get_cached_stream("req_check_flip", "unlock"), pitch, -3.0)


## 第 11 步：远处医院重型铁门厚重回响（1150ms 多抽头走廊混响）
func play_distant_iron_gate_echo() -> void:
	_play_stream(_get_cached_stream("iron_gate_echo", "stamp"), 1.0, -1.8)


## 第 11 步 / 第 12 步：独立环境声道切换（stage = "silent" | "ward_quiet" | "chain_pulse"，支持平滑交叉淡入淡出）
func set_tutorial_ambience_stage(stage: String, fade_sec: float = 0.85) -> void:
	var norm_stage := stage if (stage == "ward_quiet" or stage == "chain_pulse") else "silent"
	_current_ambience_stage = norm_stage
	if DisplayServer.get_name() == "headless" or _ambience_player == null:
		return
	if _ambience_tween != null and _ambience_tween.is_valid():
		_ambience_tween.kill()
	_ambience_tween = null

	var eff_fade := maxf(0.05, fade_sec)
	if muted or norm_stage == "silent":
		if not _ambience_player.playing:
			return
		var tw_out := create_tween()
		_ambience_tween = tw_out
		tw_out.tween_property(_ambience_player, "volume_db", -56.0, eff_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_out.tween_callback(func() -> void:
			if _ambience_player != null and _current_ambience_stage == "silent":
				_ambience_player.stop()
		)
		return

	var stream_key := "bgm_chain_pulse" if norm_stage == "chain_pulse" else "bgm_ward_quiet"
	var target_offset_db := -11.5 if norm_stage == "chain_pulse" else -16.5
	var target_vol := master_volume_db + target_offset_db
	var next_stream := _get_cached_stream(stream_key)
	if next_stream == null and _synth_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_synth_task_id)
		_synth_task_id = -1
		next_stream = _get_cached_stream(stream_key)
	if next_stream == null:
		return

	if _ambience_player.playing and _ambience_player.stream == next_stream:
		var tw_adj := create_tween()
		_ambience_tween = tw_adj
		tw_adj.tween_property(_ambience_player, "volume_db", target_vol, eff_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return

	if _ambience_player.playing:
		var half_fade := maxf(0.05, eff_fade * 0.35)
		var in_fade := maxf(0.08, eff_fade * 0.65)
		var tw_cross := create_tween()
		_ambience_tween = tw_cross
		tw_cross.tween_property(_ambience_player, "volume_db", -46.0, half_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw_cross.tween_callback(func() -> void:
			if _ambience_player == null or _current_ambience_stage != norm_stage:
				return
			_ambience_player.stream = next_stream
			_ambience_player.pitch_scale = 1.0
			_ambience_player.play()
		)
		tw_cross.tween_property(_ambience_player, "volume_db", target_vol, in_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_ambience_player.stream = next_stream
		_ambience_player.pitch_scale = 1.0
		_ambience_player.volume_db = -48.0
		_ambience_player.play()
		var tw_in := create_tween()
		_ambience_tween = tw_in
		tw_in.tween_property(_ambience_player, "volume_db", target_vol, eff_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ==================== 离线程序化 PCM 声库合成 ====================

func _build_sound_bank() -> void:
	var built := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027051

	# 0. 时光倒流撤回声
	built["undo"] = _synth(0.14, func(t: float) -> float:
		var slip := rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.30
		var f_u := 880.0 if t < 0.048 else 587.33
		var chime_u := sin(TAU * f_u * t) * exp(-t * 15.0) * 0.32
		return slip + chime_u
	)

	# 1. 轻盈纸牌摩挲
	built["hover"] = _synth(0.055, func(t: float) -> float:
		var env := exp(-t * 68.0) * sin(minf(t * 280.0, PI * 0.5))
		var noise := rng.randf_range(-1.0, 1.0) * 0.38
		var tone := sin(TAU * (1280.0 + t * 1800.0) * t) * 0.22
		return (noise + tone) * env
	)

	# 2. 抽牌滑出声
	built["draw"] = _synth(0.11, func(t: float) -> float:
		var env := sin(PI * clampf(t / 0.11, 0.0, 1.0)) * exp(-t * 16.0)
		var n := rng.randf_range(-1.0, 1.0) * 0.42
		var body := sin(TAU * (520.0 + t * 2400.0) * t) * 0.28
		return (n + body) * env
	)

	# 3. 绿牌落桌
	built["slap_green"] = _synth(0.22, func(t: float) -> float:
		var thud := sin(TAU * (155.0 * exp(-t * 22.0) + 52.0) * t) * exp(-t * 28.0) * 0.75
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 85.0) * 0.45
		var chime := (sin(TAU * 587.33 * t) + 0.5 * sin(TAU * 880.0 * t)) * exp(-t * 14.0) * 0.22
		return thud + snap + chime
	)

	# 4. 蓝牌入驻
	built["slap_blue"] = _synth(0.28, func(t: float) -> float:
		var thud := sin(TAU * (140.0 * exp(-t * 20.0) + 48.0) * t) * exp(-t * 26.0) * 0.68
		var f := 659.25 if t < 0.07 else 987.77
		var ping := sin(TAU * f * t) * exp(-t * 11.0) * 0.28
		return thud + ping
	)

	# 5. 红牌事件重拍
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

	# 8. 点亮医院房间节点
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

	# 10. 十点整熄灯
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

	# 12. 宣告里程碑与印章重击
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

	# 14. 临床按键微响与安静房间轻叩音
	built["btn"] = _synth(0.035, func(t: float) -> float:
		return sin(TAU * 1020.0 * t) * exp(-t * 95.0) * 0.38
	)
	built["quiet_tap"] = _synth(0.055, func(t: float) -> float:
		var wood := sin(TAU * (460.0 * exp(-t * 24.0) + 280.0) * t) * exp(-t * 68.0) * 0.32
		var glass := sin(TAU * 1420.0 * t) * exp(-t * 110.0) * 0.14
		return wood + glass
	)

	# 15. 多脉冲纸张铺展音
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

	# 16. 拢牌轻磕音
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

	# 17. 弃牌滑出声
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

	# 18. 厚纸落叠软拍音
	var settle_lp: Array[float] = [0.0]
	built["discard_settle"] = _synth(0.145, func(t: float) -> float:
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		settle_lp[0] = settle_lp[0] + 0.24 * (raw_n - settle_lp[0])
		var air_puff: float = settle_lp[0] * exp(-t * 68.0) * 0.42
		var soft_thud: float = sin(TAU * (126.0 * exp(-t * 26.0) + 56.0) * t) * exp(-t * 32.0) * 0.64
		var paper_body: float = sin(TAU * 395.0 * t) * exp(-t * 50.0) * 0.17
		return air_puff + soft_thud + paper_body
	)

	# ==================== v2.4.7 全局六组系统动画专属声波 ====================

	# 01A-1. 临床心电监护仪峰值短促「嘀」声 (1046.50Hz)
	built["ecg_beep"] = _synth(0.150, func(t: float) -> float:
		var att := minf(1.0, t / 0.004)
		var gate := 1.0 if t < 0.085 else exp(-(t - 0.085) * 48.0)
		var env := att * gate
		return (sin(TAU * 1046.50 * t) * 0.44 + sin(TAU * 2093.0 * t) * 0.07) * env
	)

	# 01A-2. 麻药苏醒微睁低通呼吸声
	var anes_lp2: Array[float] = [0.0]
	built["anesthesia_swell"] = _synth(0.380, func(t: float) -> float:
		var env := sin(PI * clampf(t / 0.38, 0.0, 1.0))
		var raw_n := rng.randf_range(-1.0, 1.0)
		anes_lp2[0] = anes_lp2[0] + 0.06 * (raw_n - anes_lp2[0])
		return (sin(TAU * (130.81 + 42.0 * t) * t) * 0.22 + anes_lp2[0] * 0.18) * env
	)

	# 01B. 磨砂遮罩金属导轨滑行与清脆卡入声
	var rail_lp: Array[float] = [0.0]
	built["zone_rail_unlock"] = _synth(0.320, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		rail_lp[0] = rail_lp[0] + 0.22 * (raw_n - rail_lp[0])
		var rail := 0.0
		if t <= 0.22:
			rail = rail_lp[0] * sin(PI * clampf(t / 0.22, 0.0, 1.0)) * 0.28
		var latch := 0.0
		if t >= 0.18:
			var dt := t - 0.18
			latch = (
				sin(TAU * 1567.98 * dt) * 0.26
				+ sin(TAU * 2349.32 * dt) * 0.18
				+ raw_n * exp(-dt * 160.0) * 0.25
			) * exp(-dt * 24.0)
		return rail + latch
	)

	# 02-1. 费用盾机械滚轮逐跳棘轮咔哒与水晶短音
	var roller_lp: Array[float] = [0.0]
	built["roller_tick"] = _synth(0.110, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		roller_lp[0] = roller_lp[0] + 0.48 * (raw_n - roller_lp[0])
		var click := roller_lp[0] * exp(-t * 145.0) * 0.36
		var body := (sin(TAU * 783.99 * t) * 0.38 + sin(TAU * 1567.98 * t) * exp(-t * 55.0) * 0.20) * exp(-t * 34.0)
		return click + body
	)

	# 02-2. 费用归 0 薄荷绿八度五度双音
	built["roller_zero_mint"] = _synth(0.200, func(t: float) -> float:
		var att := sin(minf(t * 240.0, PI * 0.5))
		var env := att * exp(-t * 14.0)
		return (sin(TAU * 1046.50 * t) * 0.34 + sin(TAU * 1567.98 * t) * 0.24) * env
	)

	# 03A. 绿牌流光命中左侧属性/资源/标志格弹跳清响
	built["hud_slot_pop"] = _synth(0.105, func(t: float) -> float:
		var pop := sin(TAU * (360.0 + 1800.0 * t) * t) * exp(-t * 38.0) * 0.34
		var chime := sin(TAU * 1318.51 * t) * exp(-t * 28.0) * 0.20
		return pop + chime
	)

	# 03B-1. 蓝牌空中折叠变形为深石板金属板的双段折页声
	var fold_lp1: Array[float] = [0.0]
	var fold_lp2: Array[float] = [0.0]
	built["blue_fold"] = _synth(0.170, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		fold_lp1[0] = fold_lp1[0] + 0.44 * (raw_n - fold_lp1[0])
		fold_lp2[0] = fold_lp2[0] + 0.12 * (raw_n - fold_lp2[0])
		var bp := fold_lp1[0] - fold_lp2[0]
		var p1 := (sin(TAU * 880.0 * t) * 0.55 + bp * 0.45) * sin(minf(t * 280.0, PI * 0.5)) * exp(-t * 46.0) * 0.28
		var p2 := 0.0
		if t >= 0.075:
			var dt := t - 0.075
			p2 = (sin(TAU * 1174.66 * dt) * 0.58 + bp * 0.42) * sin(minf(dt * 300.0, PI * 0.5)) * exp(-dt * 50.0) * 0.32
		return p1 + p2
	)

	# 03B-2. 蓝牌仪器板垂直沉稳落锁声 + 四角铆钉电火花微响
	var latch_lp: Array[float] = [0.0]
	built["blue_latch"] = _synth(0.280, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		latch_lp[0] = latch_lp[0] + 0.52 * (raw_n - latch_lp[0])
		var thud := sin(TAU * (148.0 * exp(-t * 22.0) + 49.0) * t) * exp(-t * 26.0) * 0.72
		var clack := latch_lp[0] * exp(-absf(t - 0.018) * 180.0) * 0.42
		var f_ping := 659.25 if t < 0.065 else 987.77
		var ping := sin(TAU * f_ping * t) * exp(-t * 11.5) * 0.28
		var spark := 0.0
		if t >= 0.02:
			spark = (raw_n - latch_lp[0]) * exp(-(t - 0.02) * 38.0) * 0.16
		return thud + clack + ping + spark
	)

	# 03C-1. 红牌原地 3D 翻面硬卡纸弹翻与深红封印低音
	var flip_lp: Array[float] = [0.0]
	built["red_flip_seal"] = _synth(0.190, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		flip_lp[0] = flip_lp[0] + 0.38 * (raw_n - flip_lp[0])
		var whip_env := sin(PI * clampf(t / 0.13, 0.0, 1.0)) if t < 0.13 else 0.0
		var whip := flip_lp[0] * whip_env * 0.44
		var seal := (sin(TAU * 293.66 * t) + 0.5 * sin(TAU * 440.0 * t)) * exp(-t * 16.0) * 0.24
		return whip + seal
	)

	# 03C-2. 红牌归入左侧已结算事件区软拍声
	var tuck_lp: Array[float] = [0.0]
	built["red_archive_tuck"] = _synth(0.160, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		tuck_lp[0] = tuck_lp[0] + 0.20 * (raw_n - tuck_lp[0])
		var puff := tuck_lp[0] * exp(-t * 58.0) * 0.36
		var thock := sin(TAU * (135.0 * exp(-t * 28.0) + 62.0) * t) * exp(-t * 34.0) * 0.56
		return puff + thock
	)

	# 04-1. 蓝牌攒入单枚琥珀方标蓄能轻响
	var tok_lp: Array[float] = [0.0]
	built["token_charge"] = _synth(0.130, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		tok_lp[0] = tok_lp[0] + 0.42 * (raw_n - tok_lp[0])
		var click := tok_lp[0] * exp(-t * 120.0) * 0.20
		var tone := (sin(TAU * 659.25 * t) * 0.34 + sin(TAU * 1318.51 * t) * exp(-t * 32.0) * 0.18) * exp(-t * 22.0)
		return click + tone
	)

	# 04-2. 多张在场蓝牌错峰递进大九和弦基准玻璃钟琴音 (C5 = 523.25Hz)
	var chord_lp: Array[float] = [0.0]
	built["blue_chord_base"] = _synth(0.380, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		chord_lp[0] = chord_lp[0] + 0.40 * (raw_n - chord_lp[0])
		var mallet := chord_lp[0] * exp(-t * 130.0) * 0.16
		var fund := sin(TAU * 523.25 * t) * 0.38
		var oct := sin(TAU * 1046.50 * t) * exp(-t * 14.0) * 0.16
		return (fund + oct + mallet) * exp(-t * 6.8)
	)

	# 05-1. 闲置机会青绿微光融入理智条温润泛音
	built["sanity_wisp"] = _synth(0.240, func(t: float) -> float:
		var env := sin(minf(t * 90.0, PI * 0.5)) * exp(-t * 11.0)
		return (sin(TAU * 528.0 * t) * 0.28 + sin(TAU * 792.0 * t) * 0.16) * env
	)

	# 05-2. 深色属性格双脉冲「咚-咚」有机心脏搏动声
	built["attr_heartbeat"] = _synth(0.280, func(t: float) -> float:
		var beat1 := sin(TAU * (22.0 * exp(-t * 18.0) + 42.0) * t) * exp(-t * 26.0) * 0.62
		var beat2 := 0.0
		if t >= 0.095:
			var dt := t - 0.095
			var low2 := sin(TAU * (30.0 * exp(-dt * 20.0) + 48.0) * dt) * exp(-dt * 28.0) * 0.74
			var crystal := sin(TAU * 440.0 * dt) * exp(-dt * 18.0) * 0.14
			beat2 = low2 + crystal
		return beat1 + beat2
	)

	# 05-3. 资源颗粒落入库存大字三连计数器声
	var roll_times: Array[float] = [0.0, 0.024, 0.048]
	built["stock_roll"] = _synth(0.085, func(t: float) -> float:
		var acc := 0.0
		for rt in roll_times:
			var dt := t - rt
			if dt >= 0.0:
				acc += sin(TAU * 1320.0 * dt) * exp(-dt * 95.0) * 0.26
		return acc
	)

	# 06B-1. 三轨满格三色光束汇聚三声部大三和弦上行扫频
	built["tritrack_beam"] = _synth(0.380, func(t: float) -> float:
		var u := clampf(t / 0.38, 0.0, 1.0)
		var phase_unit := TAU * (t + (0.38 / 2.8) * pow(u, 2.8))
		var env := sin(PI * u)
		var v1 := sin(261.63 * phase_unit)
		var v2 := sin(329.63 * phase_unit)
		var v3 := sin(392.00 * phase_unit)
		return (v1 + v2 + v3) * 0.24 * env
	)

	# 06B-2. 地图中心银白冲击波低频共鸣与晶簇扩散
	built["breakout_shock"] = _synth(0.450, func(t: float) -> float:
		var boom := sin(TAU * (130.0 * exp(-t * 14.0) + 38.0) * t) * exp(-t * 8.5) * 0.76
		var shimmer := (sin(TAU * 1046.50 * t) + 0.6 * sin(TAU * 1567.98 * t)) * exp(-t * 7.2) * 0.24
		return boom + shimmer
	)

	# 06B-3. 纯白双叉树重型气密门合拢咬合声
	var clank_lp: Array[float] = [0.0]
	built["airlock_clank"] = _synth(0.260, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		clank_lp[0] = clank_lp[0] + 0.35 * (raw_n - clank_lp[0])
		var thud := sin(TAU * (108.0 * exp(-t * 19.0) + 40.0) * t) * exp(-t * 16.0) * 0.82
		var steel := clank_lp[0] * exp(-t * 52.0) * 0.38
		return thud + steel
	)

	# 06B-4. 气密门中央红锁转绿电磁锁舌弹开与上行三音确认声
	var unlatch_lp: Array[float] = [0.0]
	built["airlock_unlatch"] = _synth(0.320, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		unlatch_lp[0] = unlatch_lp[0] + 0.55 * (raw_n - unlatch_lp[0])
		var bolt := (sin(TAU * 220.0 * t) * 0.45 + unlatch_lp[0] * 0.40) * exp(-t * 48.0)
		var notes := 0.0
		if t >= 0.070:
			var d1 := t - 0.070
			notes += sin(TAU * 587.33 * d1) * sin(minf(d1 * 180.0, PI * 0.5)) * exp(-d1 * 12.0) * 0.24
		if t >= 0.115:
			var d2 := t - 0.115
			notes += sin(TAU * 880.00 * d2) * sin(minf(d2 * 180.0, PI * 0.5)) * exp(-d2 * 11.0) * 0.24
		if t >= 0.160:
			var d3 := t - 0.160
			notes += sin(TAU * 1174.66 * d3) * sin(minf(d3 * 180.0, PI * 0.5)) * exp(-d3 * 10.0) * 0.26
		return bolt + notes
	)

	# 06B-5. 气密门高压泄气嘶声 + 重轨滑开 + 温暖晨光 C大九和弦铺满
	var pneu_lp1: Array[float] = [0.0]
	var pneu_lp2: Array[float] = [0.0]
	var dawn_chord_freqs: Array[float] = [261.63, 329.63, 392.00, 493.88, 587.33]
	built["airlock_pneumatic"] = _synth(0.950, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		pneu_lp1[0] = pneu_lp1[0] + 0.42 * (raw_n - pneu_lp1[0])
		pneu_lp2[0] = pneu_lp2[0] + 0.08 * (raw_n - pneu_lp2[0])
		var hiss := (pneu_lp1[0] - pneu_lp2[0]) * sin(minf(t * 25.0, PI * 0.5)) * exp(-t * 3.6) * 0.42
		var rail_env := sin(PI * clampf(t / 0.76, 0.0, 1.0)) if t < 0.76 else 0.0
		var rail := sin(TAU * (72.0 + 18.0 * t) * t) * rail_env * 0.30
		var chord := 0.0
		if t >= 0.14:
			var dt := t - 0.14
			var c_env := sin(minf(dt * 6.5, PI * 0.5)) * exp(-dt * 2.1) * 0.11
			for cf in dawn_chord_freqs:
				chord += sin(TAU * cf * dt) * c_env
		return hiss + rail + chord
	)

	# ==================== v2.4.7 新手序章三天十二步病房环境声波 ====================

	# 序章 S1/S6. 单小林头像被动触发轻闪清音
	built["role_passive_glint"] = _synth(0.150, func(t: float) -> float:
		var f_g := 880.0 if t < 0.035 else 1318.51
		var env := sin(minf(t * 240.0, PI * 0.5)) * exp(-t * 20.0)
		return (sin(TAU * f_g * t) * 0.34 + sin(TAU * f_g * 2.0 * t) * 0.12) * env
	)

	# 序章 S2. 病房墙上旧屏幕自下而上通电扫描点亮声
	var crt_lp: Array[float] = [0.0]
	built["old_monitor_boot"] = _synth(0.560, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		crt_lp[0] = crt_lp[0] + 0.50 * (raw_n - crt_lp[0])
		var cap := crt_lp[0] * exp(-t * 90.0) * 0.35
		var scan := 0.0
		if t >= 0.04:
			var u_s := clampf((t - 0.04) / 0.52, 0.0, 1.0)
			var ph := TAU * (220.0 * t + 340.0 * (t * t / 0.56))
			scan = (sin(ph) * 0.18 + sin(TAU * 2480.0 * t) * 0.05) * sin(PI * u_s)
		return cap + scan
	)

	# 序章 S3-1. 隔墙低通厚实闷响（严禁混入高频脆响）
	var wall_lp: Array[float] = [0.0]
	built["wall_knock"] = _synth(0.240, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		wall_lp[0] = wall_lp[0] + 0.045 * (raw_n - wall_lp[0])
		var low_air := wall_lp[0] * exp(-t * 38.0) * 0.55
		var cavity := sin(TAU * (96.0 * exp(-t * 18.0) + 52.0) * t) * exp(-t * 24.0) * 0.78
		return low_air + cavity
	)

	# 序章 S3-2. 《贴墙夜谈》顺樱粉声波涟漪滑入手牌柔风纸滑声
	var sakura_lp: Array[float] = [0.0]
	built["sakura_glide"] = _synth(0.380, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		sakura_lp[0] = sakura_lp[0] + 0.16 * (raw_n - sakura_lp[0])
		var env := sin(PI * clampf(t / 0.38, 0.0, 1.0))
		var breeze := sakura_lp[0] * env * 0.24
		var warm_sixth := (sin(TAU * 523.25 * t) + 0.6 * sin(TAU * 880.0 * t)) * env * exp(-t * 4.2) * 0.18
		return breeze + warm_sixth
	)

	# 序章 S4. 熄灯前走廊看守巡逻四步皮鞋橡胶底脚步声
	var step_times: Array[float] = [0.0, 0.25, 0.51, 0.78]
	var step_gains: Array[float] = [0.55, 0.80, 0.66, 0.38]
	var foot_lp: Array[float] = [0.0]
	built["corridor_footsteps"] = _synth(0.860, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		foot_lp[0] = foot_lp[0] + 0.09 * (raw_n - foot_lp[0])
		var acc := 0.0
		for si in range(step_times.size()):
			var dt := t - step_times[si]
			if dt >= 0.0 and dt < 0.22:
				var sole := foot_lp[0] * exp(-dt * 42.0) * 0.52 + sin(TAU * 118.0 * dt) * exp(-dt * 32.0) * 0.58
				acc += sole * step_gains[si]
		return acc
	)

	# 序章 S5-1. 清晨窗缝微风与灰白晨光空气底声
	var br_lp1: Array[float] = [0.0]
	var br_lp2: Array[float] = [0.0]
	built["dawn_breeze"] = _synth(0.620, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		br_lp1[0] = br_lp1[0] + 0.11 * (raw_n - br_lp1[0])
		br_lp2[0] = br_lp2[0] + 0.025 * (raw_n - br_lp2[0])
		var env := sin(PI * clampf(t / 0.62, 0.0, 1.0))
		var air := (br_lp1[0] - br_lp2[0]) * env * 0.38
		var dew := (sin(TAU * 659.25 * t) * 0.10 + sin(TAU * 987.77 * t) * 0.08) * env
		return air + dew
	)

	# 序章 S5-2. 晨光中四张候选牌依次翻开声
	var dflip_lp: Array[float] = [0.0]
	built["card_dawn_flip"] = _synth(0.140, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		dflip_lp[0] = dflip_lp[0] + 0.42 * (raw_n - dflip_lp[0])
		var p_env := sin(PI * clampf(t / 0.09, 0.0, 1.0)) if t < 0.09 else 0.0
		var paper := dflip_lp[0] * p_env * 0.38
		var tone := sin(TAU * (680.0 + t * 1900.0) * t) * exp(-t * 28.0) * 0.22
		return paper + tone
	)

	# 序章 S6-1. 病房微暗门外走廊护士双共振峰带通低语声 (650Hz & 1450Hz)
	var pink_b: Array[float] = [0.0, 0.0, 0.0]
	var svf1: Array[float] = [0.0, 0.0]
	var svf2: Array[float] = [0.0, 0.0]
	var f1_coef := 2.0 * sin(PI * 650.0 / float(SAMPLE_RATE))
	var f2_coef := 2.0 * sin(PI * 1450.0 / float(SAMPLE_RATE))
	built["nurse_whisper"] = _synth(0.880, func(t: float) -> float:
		var w := rng.randf_range(-1.0, 1.0)
		pink_b[0] = 0.997 * pink_b[0] + w * 0.029
		pink_b[1] = 0.985 * pink_b[1] + w * 0.032
		pink_b[2] = 0.950 * pink_b[2] + w * 0.048
		var pink := (pink_b[0] + pink_b[1] + pink_b[2] + w * 0.05) * 3.2

		var hp1 := pink - svf1[0] - 0.28 * svf1[1]
		svf1[1] += f1_coef * hp1
		svf1[0] += f1_coef * svf1[1]

		var hp2 := pink - svf2[0] - 0.24 * svf2[1]
		svf2[1] += f2_coef * hp2
		svf2[0] += f2_coef * svf2[1]

		var syllable := 0.55 + 0.45 * sin(TAU * 4.4 * t) * cos(TAU * 2.7 * t)
		var dist_env := sin(PI * clampf(t / 0.88, 0.0, 1.0))
		return (svf1[1] * 0.34 + svf2[1] * 0.22) * syllable * dist_env
	)

	# 序章 S6-2. 感知格两颗半透明线索虚影上飘再收回轻灵回音
	built["ghost_yield"] = _synth(0.320, func(t: float) -> float:
		var env := sin(PI * clampf(t / 0.32, 0.0, 1.0)) * exp(-t * 3.2)
		var freq := lerpf(783.99, 1046.50, t / 0.16) if t < 0.16 else lerpf(1046.50, 783.99, (t - 0.16) / 0.16)
		return (sin(TAU * freq * t) * 0.24 + sin(TAU * 1567.98 * t) * 0.08) * env
	)

	# 序章 S8-1. 中环暗红电子锁细小红色电流噼啪声
	var zap_lp: Array[float] = [0.0]
	built["red_lock_zap"] = _synth(0.110, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		zap_lp[0] = zap_lp[0] + 0.58 * (raw_n - zap_lp[0])
		var burst_gate := 1.0 if (t < 0.028 or (t > 0.048 and t < 0.072)) else 0.18
		var crackle := (raw_n - zap_lp[0]) * burst_gate * exp(-t * 24.0) * 0.34
		var buzz := sin(TAU * 1860.0 * t) * exp(-t * 55.0) * 0.12
		return crackle + buzz
	)

	# 序章 S8-2. 权限冷蓝光束击碎中环暗红电子锁声
	var shat_lp: Array[float] = [0.0]
	var shard_times: Array[float] = [0.038, 0.082, 0.128]
	built["lock_shatter"] = _synth(0.340, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		shat_lp[0] = shat_lp[0] + 0.55 * (raw_n - shat_lp[0])
		var snap := sin(TAU * 310.0 * t) * exp(-t * 36.0) * 0.50 + shat_lp[0] * exp(-t * 44.0) * 0.40
		var shards := 0.0
		for st_t in shard_times:
			var dt := t - st_t
			if dt >= 0.0 and dt < 0.055:
				shards += ((raw_n - shat_lp[0]) * 0.32 + sin(TAU * (2240.0 + st_t * 3200.0) * dt) * 0.22) * exp(-dt * 75.0)
		var pure_chord := (
			sin(TAU * 783.99 * t) * 0.22
			+ sin(TAU * 1174.66 * t) * 0.15
			+ sin(TAU * 1567.98 * t) * 0.10
		) * exp(-t * 8.5)
		return snap + shards + pure_chord
	)

	# 序章 S9-1. 查房前远处走廊不锈钢医疗推车滚轮与托盘微颤声
	var cart_lp: Array[float] = [0.0]
	built["med_cart_roll"] = _synth(1.180, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		cart_lp[0] = cart_lp[0] + 0.14 * (raw_n - cart_lp[0])
		var dist_env := sin(PI * clampf(t / 1.18, 0.0, 1.0))
		var seam_dt := fmod(t, 0.18)
		var wheel_seam := sin(TAU * 115.0 * seam_dt) * exp(-seam_dt * 36.0) * 0.34
		var rumble := cart_lp[0] * 0.24
		var tray_mod := 0.5 + 0.5 * sin(TAU * 13.5 * t)
		var tray_clink := (sin(TAU * 2840.0 * t) * 0.08 + sin(TAU * 4120.0 * t) * 0.05) * tray_mod
		return (wheel_seam + rumble + tray_clink) * dist_env
	)

	# 序章 S9-2. 消耗理智时细碎白光剥落消散晶砂声
	var peel_lp: Array[float] = [0.0]
	var peel_times: Array[float] = [0.0, 0.045, 0.090, 0.135]
	var peel_freqs: Array[float] = [1760.0, 1479.98, 1244.51, 1046.50]
	built["sanity_peel"] = _synth(0.260, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		peel_lp[0] = peel_lp[0] + 0.62 * (raw_n - peel_lp[0])
		var sand := (raw_n - peel_lp[0]) * sin(PI * clampf(t / 0.24, 0.0, 1.0)) * 0.20
		var grains := 0.0
		for gi in range(peel_times.size()):
			var dt := t - peel_times[gi]
			if dt >= 0.0:
				grains += sin(TAU * peel_freqs[gi] * dt) * exp(-dt * 28.0) * 0.18
		return sand + grains
	)

	# 序章 S10-1. 三枚真相标志钉入墙面金属声
	built["truth_nail_pin"] = _synth(0.210, func(t: float) -> float:
		var body := sin(TAU * (220.0 * exp(-t * 32.0) + 76.0) * t) * exp(-t * 36.0) * 0.68
		var cap_ring := sin(TAU * 1760.0 * t) * exp(-t * 22.0) * 0.24
		return body + cap_ring
	)

	# 序章 S10-2. 候选牌灰条件条翻转为翡翠绿勾声
	var req_lp: Array[float] = [0.0]
	built["req_check_flip"] = _synth(0.160, func(t: float) -> float:
		var raw_n := rng.randf_range(-1.0, 1.0)
		req_lp[0] = req_lp[0] + 0.45 * (raw_n - req_lp[0])
		var click := req_lp[0] * exp(-t * 110.0) * 0.26
		var f_chk := 659.25 if t < 0.045 else 830.61
		var tone := sin(TAU * f_chk * t) * exp(-t * 16.0) * 0.30
		return click + tone
	)

	# 序章 S11-1. 远处重型铁门厚重走廊四重反射回响 (1150ms)
	built["iron_gate_echo"] = _build_iron_gate_echo_wav(rng)

	# 序章环境声道：安静病房底噪循环与第 11 步 120 BPM 推进鼓点循环 (4.000s 无缝循环)
	built["bgm_ward_quiet"] = _build_ward_quiet_loop_wav(rng)
	built["bgm_chain_pulse"] = _build_chain_pulse_loop_wav(rng)

	_store_cached_batch(built)


func _build_iron_gate_echo_wav(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var duration := 1.150
	var count := int(duration * SAMPLE_RATE)
	var raw := PackedFloat32Array()
	raw.resize(count)
	var gate_lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		gate_lp = gate_lp + 0.14 * (n - gate_lp)
		var sub := sin(TAU * 46.0 * t) * exp(-t * 8.0) * 0.65
		var metal := (sin(TAU * 138.0 * t) + 0.5 * sin(TAU * 214.0 * t)) * exp(-t * 14.0) * 0.28
		var air := gate_lp * exp(-t * 22.0) * 0.35
		raw[i] = sub + metal + air

	var d1 := int(0.078 * SAMPLE_RATE)
	var d2 := int(0.165 * SAMPLE_RATE)
	var d3 := int(0.280 * SAMPLE_RATE)
	var d4 := int(0.430 * SAMPLE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s := raw[i]
		if i >= d1:
			s += 0.42 * raw[i - d1]
		if i >= d2:
			s += 0.24 * raw[i - d2]
		if i >= d3:
			s += 0.14 * raw[i - d3]
		if i >= d4:
			s += 0.08 * raw[i - d4]
		var clamped := clampf(s * 0.86, -0.98, 0.98)
		bytes.encode_s16(i * 2, int(round(clamped * 32767.0)))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _build_ward_quiet_loop_wav(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var count := SAMPLE_RATE * 4
	var xfade := 882
	var total := count + xfade
	var buf := PackedFloat32Array()
	buf.resize(total)
	var lp := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lp + 0.028 * (n - lp)
		var breath := 0.65 + 0.35 * sin(TAU * 0.25 * t)
		var drone := (sin(TAU * 110.0 * t) * 0.12 + sin(TAU * 165.0 * t) * 0.08) * breath
		buf[i] = lp * 0.16 + drone
	return _encode_seamless_loop_wav(buf, count, xfade)


func _build_chain_pulse_loop_wav(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var count := SAMPLE_RATE * 4
	var xfade := 882
	var total := count + xfade
	var buf := PackedFloat32Array()
	buf.resize(total)
	var kick_times: Array[float] = [0.0, 0.75, 1.0, 2.0, 2.75, 3.0, 4.0]
	var brush_lp := 0.0
	# 取 0.25Hz 的整数倍谐波频率以确保 4.0s 边界相位严格连续
	var f_a2 := 110.00
	var f_e3 := 164.75
	var f_b3 := 247.00
	var f_e4 := 329.75
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var kick := 0.0
		for kt in kick_times:
			var dt := t - kt
			if dt >= 0.0 and dt < 0.32:
				kick += sin(TAU * (62.0 * exp(-dt * 20.0) + 38.0) * dt) * exp(-dt * 18.0) * 0.46

		var n := rng.randf_range(-1.0, 1.0)
		brush_lp = brush_lp + 0.36 * (n - brush_lp)
		var eighth_idx := int(floor(t / 0.25))
		var eighth_dt := t - float(eighth_idx) * 0.25
		var brush_amp := 0.18 if (eighth_idx % 2 == 1) else 0.10
		var brush := brush_lp * exp(-eighth_dt * 95.0) * brush_amp

		var pad_env := 0.72 + 0.28 * (0.5 - 0.5 * cos(TAU * 2.0 * t))
		var pad := (
			sin(TAU * f_a2 * t) * 0.11
			+ sin(TAU * f_e3 * t) * 0.09
			+ sin(TAU * f_b3 * t) * 0.07
			+ sin(TAU * f_e4 * t) * 0.05
		) * pad_env

		buf[i] = clampf(kick + brush + pad, -0.55, 0.55)
	return _encode_seamless_loop_wav(buf, count, xfade)


func _encode_seamless_loop_wav(buf: PackedFloat32Array, count: int, xfade: int) -> AudioStreamWAV:
	# 用尾部延展采样与头部做 20ms 线性重叠交叉淡入，确保循环接缝零跳变
	var eff_xfade := mini(xfade, count >> 3)
	for k in range(eff_xfade):
		var w := float(k) / float(eff_xfade)
		buf[k] = lerpf(buf[count + k], buf[k], w)

	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var s := clampf(buf[i], -0.98, 0.98)
		bytes.encode_s16(i * 2, int(round(s * 32767.0)))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = bytes
	return wav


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
