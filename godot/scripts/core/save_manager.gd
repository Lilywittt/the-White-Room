extends Node

## 《白屋 · 逃离圣心医院》原子化病历存档、逐日清晨起点、八槽手动病历与往期结案病历馆管理器
## 注册为全局 Autoload 单例 SaveManager，同时支持传入隔离目录供无头单元测试独立校验

const SerializerScript := preload("res://scripts/core/state_serializer.gd")

const MANUAL_SLOT_COUNT: int = 8
const MAX_HISTORY_CASES: int = 100

var base_dir: String = "user://saves"
var last_notice: String = ""

var _dirs_ensured_for: String = ""
var _io_mutex: Mutex = Mutex.new()
var _worker_task_id: int = -1
var _pending_live_dirty: bool = false
var _pending_live_timer: float = 0.0
var _pending_live_match_id: String = ""
var _pending_live_engine: WhiteRoomEngine = null
var _pending_live_ui_ctx: Dictionary = {}


func _init(custom_base_dir: String = "") -> void:
	if not custom_base_dir.is_empty():
		base_dir = custom_base_dir


func _ready() -> void:
	set_process(false)
	ensure_directories()


func _exit_tree() -> void:
	flush_pending_writes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush_pending_writes()


func set_base_dir_for_test(custom_dir: String) -> void:
	flush_pending_writes()
	base_dir = custom_dir
	_dirs_ensured_for = ""
	ensure_directories()


func ensure_directories() -> void:
	if _dirs_ensured_for == base_dir and DirAccess.dir_exists_absolute(base_dir):
		return
	DirAccess.make_dir_recursive_absolute(base_dir)
	DirAccess.make_dir_recursive_absolute(base_dir.path_join("morning"))
	DirAccess.make_dir_recursive_absolute(base_dir.path_join("manual"))
	DirAccess.make_dir_recursive_absolute(base_dir.path_join("history"))
	_dirs_ensured_for = base_dir


func _flush_web_fs_if_needed() -> void:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js := Engine.get_singleton("JavaScriptBridge")
		if js != null:
			js.call("eval", "if (typeof FS !== 'undefined' && FS.syncfs) {\nFS.syncfs(false, function(err) {})\n}")


# ==================== 原子写入（.tmp 校验 + .bak 轮换）与三级损坏自愈 ====================

func _wait_worker_if_needed() -> void:
	if _worker_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_worker_task_id)
		_worker_task_id = -1


func flush_pending_writes() -> void:
	_wait_worker_if_needed()
	if _pending_live_dirty:
		_pending_live_dirty = false
		var eng := _pending_live_engine
		var mid := _pending_live_match_id
		var uctx := _pending_live_ui_ctx
		_pending_live_engine = null
		if eng != null:
			save_live_autosave(mid, eng, uctx)


func schedule_live_autosave(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}, delay_sec: float = 0.45) -> void:
	if engine == null:
		return
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return
	_pending_live_match_id = match_id
	_pending_live_engine = engine
	_pending_live_ui_ctx = ui_ctx
	_pending_live_dirty = true
	_pending_live_timer = maxf(0.05, delay_sec)
	set_process(true)


func _process(delta: float) -> void:
	if _worker_task_id >= 0 and WorkerThreadPool.is_task_completed(_worker_task_id):
		WorkerThreadPool.wait_for_task_completion(_worker_task_id)
		_worker_task_id = -1
	if not _pending_live_dirty:
		if _worker_task_id < 0:
			set_process(false)
		return
	_pending_live_timer -= delta
	if _pending_live_timer > 0.0 or _worker_task_id >= 0:
		return
	_pending_live_dirty = false
	var eng := _pending_live_engine
	var mid := _pending_live_match_id
	var uctx := _pending_live_ui_ctx
	_pending_live_engine = null
	if eng == null:
		return
	var ph := eng.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return
	ensure_directories()
	var env := build_envelope("autosave_live", mid, eng, uctx, "离开前自动记录", false, 3)
	var raw_bytes := JSON.stringify(env).to_utf8_buffer()
	var target := _live_path()
	if OS.has_feature("web"):
		_write_bytes_atomic_sync(target, raw_bytes, false)
		_flush_web_fs_if_needed()
	else:
		_worker_task_id = WorkerThreadPool.add_task(func() -> void:
			_write_bytes_atomic_sync(target, raw_bytes, false)
		)


func _write_bytes_atomic_sync(target_path: String, raw_bytes: PackedByteArray, verify_readback: bool) -> bool:
	_io_mutex.lock()
	var ok := _write_bytes_atomic_unlocked(target_path, raw_bytes, verify_readback)
	_io_mutex.unlock()
	return ok


func _write_bytes_atomic_unlocked(target_path: String, raw_bytes: PackedByteArray, verify_readback: bool) -> bool:
	var tmp_path := target_path + ".tmp"
	var bak_path := target_path + ".bak"

	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(raw_bytes)
	f.flush()
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return false

	if verify_readback:
		var verify_bytes := FileAccess.get_file_as_bytes(tmp_path)
		if verify_bytes.size() != raw_bytes.size():
			DirAccess.remove_absolute(tmp_path)
			return false
		var verify_parsed: Variant = JSON.parse_string(verify_bytes.get_string_from_utf8())
		if typeof(verify_parsed) != TYPE_DICTIONARY:
			DirAccess.remove_absolute(tmp_path)
			return false

	if FileAccess.file_exists(target_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		var ren_bak := DirAccess.rename_absolute(target_path, bak_path)
		if ren_bak != OK:
			var old_bytes := FileAccess.get_file_as_bytes(target_path)
			var bf := FileAccess.open(bak_path, FileAccess.WRITE)
			if bf != null:
				bf.store_buffer(old_bytes)
				bf.flush()
				bf.close()
			DirAccess.remove_absolute(target_path)

	var ren_main := DirAccess.rename_absolute(tmp_path, target_path)
	if ren_main != OK:
		var mf := FileAccess.open(target_path, FileAccess.WRITE)
		if mf == null:
			return false
		mf.store_buffer(raw_bytes)
		mf.flush()
		mf.close()
		DirAccess.remove_absolute(tmp_path)
	return true


func _write_json_atomic(target_path: String, dict_data: Dictionary, verify_readback: bool = true, compact_json: bool = false) -> bool:
	_wait_worker_if_needed()
	ensure_directories()
	var json_text := JSON.stringify(dict_data) if compact_json else JSON.stringify(dict_data, "\t")
	var raw_bytes := json_text.to_utf8_buffer()
	var ok := _write_bytes_atomic_sync(target_path, raw_bytes, verify_readback)
	if ok:
		_flush_web_fs_if_needed()
	return ok


func _read_raw_envelope_file(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "reason": "文件不存在"}
	var bytes := FileAccess.get_file_as_bytes(file_path)
	if bytes.is_empty():
		return {"ok": false, "reason": "病历文件为空"}
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "病历 JSON 解析失败"}
	var env: Dictionary = parsed
	if String(env.get("magic", "")) != SerializerScript.SAVE_MAGIC:
		return {"ok": false, "reason": "病历文件头标识不匹配"}

	var raw_state: Variant = env.get("canonical_state", null)
	if typeof(raw_state) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "病历缺少核心状态"}

	var san := SerializerScript.sanitize_canonical_state(raw_state)
	if not bool(san.get("ok", false)):
		return san
	var clean_state: Dictionary = san["state"]

	var expected_crc := String(env.get("crc32", ""))
	if not expected_crc.is_empty():
		var state_bytes := JSON.stringify(clean_state).to_utf8_buffer()
		var actual_crc := SerializerScript.compute_crc32_hex(state_bytes)
		if actual_crc != expected_crc and not (raw_state as Dictionary).has("aiDifficulty"):
			var legacy_state: Dictionary = clean_state.duplicate()
			legacy_state.erase("aiDifficulty")
			actual_crc = SerializerScript.compute_crc32_hex(JSON.stringify(legacy_state).to_utf8_buffer())
		if actual_crc != expected_crc:
			return {"ok": false, "reason": "病历 CRC32 校验和不匹配"}

	var out_env := env.duplicate(true)
	out_env["canonical_state"] = clean_state
	return {"ok": true, "envelope": out_env}


func _read_envelope_with_recovery(target_path: String, allow_morning_fallback: bool = false) -> Dictionary:
	flush_pending_writes()
	last_notice = ""
	var primary := _read_raw_envelope_file(target_path)
	if bool(primary.get("ok", false)):
		return primary

	var bak_path := target_path + ".bak"
	var backup := _read_raw_envelope_file(bak_path)
	if bool(backup.get("ok", false)):
		var env_b: Dictionary = backup["envelope"]
		_write_json_atomic(target_path, env_b)
		last_notice = "主病历受损，已自动从备份恢复"
		return {"ok": true, "envelope": env_b, "recovered_from": "backup", "notice": last_notice}

	if allow_morning_fallback:
		var latest_m := _find_latest_morning_envelope()
		if bool(latest_m.get("ok", false)):
			last_notice = "实时记录异常，已自动回溯至当日清晨起点"
			return {"ok": true, "envelope": latest_m["envelope"], "recovered_from": "morning", "notice": last_notice}

	return primary


func _find_latest_morning_envelope() -> Dictionary:
	var best_day := -1
	var best_env: Dictionary = {}
	for d in range(12, 0, -1):
		var mp := _morning_path(d)
		var res := _read_raw_envelope_file(mp)
		if not bool(res.get("ok", false)):
			res = _read_raw_envelope_file(mp + ".bak")
		if bool(res.get("ok", false)):
			var env: Dictionary = res["envelope"]
			var eday := int((env.get("meta", {}) as Dictionary).get("day", d))
			if eday > best_day:
				best_day = eday
				best_env = env
				break
	if best_day > 0:
		return {"ok": true, "envelope": best_env}
	return {"ok": false, "reason": "无可用清晨起点备份"}


# ==================== 路径映射与摘要元数据提取 ====================

func _live_path() -> String:
	return base_dir.path_join("autosave_live.json")


func _before_load_path() -> String:
	return base_dir.path_join("autosave_before_load.json")


func _quicksave_path() -> String:
	return base_dir.path_join("quicksave.json")


func _morning_path(day_num: int) -> String:
	return base_dir.path_join("morning").path_join("morning_d%02d.json" % clampi(day_num, 1, 99))


func _manual_slot_path(slot_idx: int) -> String:
	return base_dir.path_join("manual").path_join("slot_%02d.json" % clampi(slot_idx, 1, MANUAL_SLOT_COUNT))


func _history_index_path() -> String:
	return base_dir.path_join("history").path_join("history_index.json")


static func format_phase_short(ph: String) -> String:
	match ph:
		"setup_draft_hand_1", "setup_draft_hand_2":
			return "起始手牌轮抽"
		"setup_draft_talent":
			return "天赋轮抽"
		"setup_draft_role":
			return "角色轮抽"
		"setup_select":
			return "开局准备"
		"morning_draft":
			return "晨间轮抽"
		"morning_buy":
			return "晨间买牌"
		"day_action":
			return "日间阶段"
		"game_over":
			return "终局结案"
		_:
			return "病房待命"


static func format_mode_short(mode_str: String, dual_role: bool = false) -> String:
	var base := "单人模式"
	if mode_str == "vs_ai":
		base = "人机对战"
	elif mode_str == "pvp":
		base = "联机对战"
	if dual_role:
		base += " · 双角色"
	return base


static func format_unix_time(unix_sec: int) -> String:
	if unix_sec <= 0:
		return ""
	var dt := Time.get_datetime_dict_from_unix_time(unix_sec)
	return "%04d-%02d-%02d %02d:%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0))
	]


func build_envelope(
	save_kind: String,
	match_id: String,
	engine: WhiteRoomEngine,
	ui_ctx: Dictionary = {},
	note: String = "",
	pinned: bool = false,
	include_undo: int = 0
) -> Dictionary:
	var bundle := engine.export_canonical_bundle(include_undo)
	var san_res := SerializerScript.sanitize_canonical_state(bundle["canonical_state"])
	var canon: Dictionary = san_res.get("state", bundle["canonical_state"])
	var undo_tail: Array = bundle["undo_tail"]
	var state_bytes := JSON.stringify(canon).to_utf8_buffer()
	var crc_hex := SerializerScript.compute_crc32_hex(state_bytes)

	var players: Array = canon.get("players", [])
	var p1: Dictionary = players[0] if not players.is_empty() else {}
	var r_ids: Array = p1.get("roleIds", [])
	if r_ids.is_empty():
		var sel_r: Array = (p1.get("setupSelection", {}) as Dictionary).get("roleIds", [])
		r_ids = sel_r
	var prim_rid := String(r_ids[0]) if not r_ids.is_empty() else "R01"
	var sec_rid := String(r_ids[1]) if r_ids.size() > 1 else ""

	var scores := engine.compute_all_scores()
	var karma_v := int(p1.get("expValue", 20))
	var rank_s := "C"
	var winner_id := ""
	for sc in scores:
		if String(sc.get("player_id", "p1")) == "p1":
			karma_v = int(sc.get("total_vp", karma_v))
			rank_s = String(sc.get("rank", "C"))
			winner_id = String(sc.get("winner_id", ""))
			break

	var now_ts := int(Time.get_unix_time_from_system())
	var m_cfg: Dictionary = ui_ctx.get("last_match_config", {}) if typeof(ui_ctx.get("last_match_config")) == TYPE_DICTIONARY else {}
	var ch_keys: Array = m_cfg.get("chapters", canon.get("enabledMemoryIds", []))

	var meta := {
		"mode": String(canon.get("mode", "solo")),
		"dual_role": bool(canon.get("dualRoleMode", false)),
		"day": int(canon.get("day", 1)),
		"max_days": 10,
		"phase": String(canon.get("phase", "day_action")),
		"primary_role_id": prim_rid,
		"secondary_role_id": sec_rid,
		"player_name": String(p1.get("name", "新入院者")),
		"karma_score": karma_v,
		"solo_rank": rank_s,
		"winner_id": winner_id,
		"escaped": bool(canon.get("escapeSucceeded") == true),
		"sanity": int(p1.get("sanity", 70)),
		"bond": int(p1.get("bond", 25)),
		"exp_value": int(p1.get("expValue", 20)),
		"resources": (p1.get("resources", {}) as Dictionary).duplicate(true),
		"tracks": (canon.get("tracks", {}) as Dictionary).duplicate(true),
		"seed": int(canon.get("seed", 0)),
		"note": note.strip_edges().substr(0, 28),
		"pinned": pinned,
		"saved_at_unix": now_ts,
		"saved_at_text": format_unix_time(now_ts),
		"enabled_chapter_keys": ch_keys.duplicate()
	}

	return {
		"magic": SerializerScript.SAVE_MAGIC,
		"schema_version": SerializerScript.SCHEMA_VERSION,
		"app_version": SerializerScript.APP_VERSION,
		"save_kind": save_kind,
		"match_id": match_id,
		"saved_at_unix": now_ts,
		"crc32": crc_hex,
		"meta": meta,
		"scores": scores,
		"canonical_state": canon,
		"ui_context": ui_ctx.duplicate(true),
		"undo_tail": undo_tail
	}


# ==================== 四层存取核心公共 API ====================

func save_live_autosave(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> bool:
	_pending_live_dirty = false
	_pending_live_engine = null
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return false
	var env := build_envelope("autosave_live", match_id, engine, ui_ctx, "离开前自动记录", false, 4)
	return _write_json_atomic(_live_path(), env, false, true)


func save_before_load_backup(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> bool:
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return false
	var env := build_envelope("before_load", match_id, engine, ui_ctx, "读档前自动保护点", false, 4)
	return _write_json_atomic(_before_load_path(), env)


func clear_live_autosave() -> void:
	_pending_live_dirty = false
	_pending_live_engine = null
	_wait_worker_if_needed()
	for p in [_live_path(), _live_path() + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_flush_web_fs_if_needed()


func clear_morning_checkpoints_for_new_match() -> void:
	for d in range(1, 15):
		var mp := _morning_path(d)
		if FileAccess.file_exists(mp):
			DirAccess.remove_absolute(mp)
		if FileAccess.file_exists(mp + ".bak"):
			DirAccess.remove_absolute(mp + ".bak")
	_flush_web_fs_if_needed()


func has_live_autosave() -> bool:
	var res := _read_envelope_with_recovery(_live_path(), false)
	return bool(res.get("ok", false))


func get_live_autosave_meta() -> Dictionary:
	var res := _read_envelope_with_recovery(_live_path(), false)
	if not bool(res.get("ok", false)):
		return {}
	var env: Dictionary = res["envelope"]
	return env.get("meta", {})


func save_morning_checkpoint(match_id: String, day_num: int, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> bool:
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return false
	var env := build_envelope("morning_node", match_id, engine, ui_ctx, "第 %d 天清晨起点" % day_num, false, 0)
	return _write_json_atomic(_morning_path(day_num), env)


func save_quicksave(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> Dictionary:
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return {"ok": false, "reason": "当前不在可保存的对局阶段"}
	var env := build_envelope("quicksave", match_id, engine, ui_ctx, "快速病历记录", false, 4)
	var ok := _write_json_atomic(_quicksave_path(), env)
	return {"ok": ok, "meta": env["meta"], "reason": "" if ok else "写入快速病历失败"}


func save_manual_slot(slot_idx: int, note: String, match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> Dictionary:
	if slot_idx < 1 or slot_idx > MANUAL_SLOT_COUNT:
		return {"ok": false, "reason": "无效的病历槽位编号"}
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return {"ok": false, "reason": "当前不在可保存的对局阶段"}
	var existing := _read_envelope_with_recovery(_manual_slot_path(slot_idx), false)
	var keep_pin := false
	if bool(existing.get("ok", false)):
		keep_pin = bool(((existing["envelope"] as Dictionary).get("meta", {}) as Dictionary).get("pinned", false))
	var env := build_envelope("manual", match_id, engine, ui_ctx, note, keep_pin, 0)
	var ok := _write_json_atomic(_manual_slot_path(slot_idx), env)
	return {"ok": ok, "meta": env["meta"], "reason": "" if ok else "写入手动病历槽失败"}


func save_decoded_bundle_to_slot(slot_idx: int, decoded_bundle: Dictionary, custom_note: String = "") -> Dictionary:
	if slot_idx < 1 or slot_idx > MANUAL_SLOT_COUNT:
		return {"ok": false, "reason": "无效的病历槽位编号"}
	var canon: Dictionary = decoded_bundle.get("canonical_state", {})
	var san := SerializerScript.sanitize_canonical_state(canon)
	if not bool(san.get("ok", false)):
		return san
	var tmp_eng := WhiteRoomEngine.new()
	if not tmp_eng.load_canonical_state(san["state"], []):
		return {"ok": false, "reason": "病历状态载入校验未通过"}
	var u_ctx: Dictionary = decoded_bundle.get("ui_context", {})
	var orig_meta: Dictionary = decoded_bundle.get("meta", {})
	var note_str := custom_note if not custom_note.is_empty() else String(orig_meta.get("note", "外部导入病历"))
	var mid := "m_import_%d" % int(Time.get_unix_time_from_system())
	return save_manual_slot(slot_idx, note_str, mid, tmp_eng, u_ctx)


func _resolve_record_path(record_key: String) -> String:
	if record_key == "autosave_live":
		return _live_path()
	if record_key == "before_load":
		return _before_load_path()
	if record_key == "quicksave":
		return _quicksave_path()
	if record_key.begins_with("manual_"):
		var idx := int(record_key.substr(7))
		return _manual_slot_path(idx)
	if record_key.begins_with("morning_"):
		var d := int(record_key.substr(8))
		return _morning_path(d)
	if record_key.begins_with("history:"):
		var fname := record_key.substr(8)
		return base_dir.path_join("history").path_join(fname)
	return ""


func load_record_bundle(record_key: String) -> Dictionary:
	var path := _resolve_record_path(record_key)
	if path.is_empty():
		return {"ok": false, "reason": "未知的病历槽位标识"}
	var allow_m := record_key == "autosave_live"
	var res := _read_envelope_with_recovery(path, allow_m)
	if not bool(res.get("ok", false)):
		return res
	var env: Dictionary = res["envelope"]
	return {
		"ok": true,
		"record_key": record_key,
		"match_id": String(env.get("match_id", "")),
		"save_kind": String(env.get("save_kind", "")),
		"meta": env.get("meta", {}),
		"scores": env.get("scores", []),
		"canonical_state": env["canonical_state"],
		"ui_context": env.get("ui_context", {}),
		"undo_tail": env.get("undo_tail", []),
		"notice": String(res.get("notice", ""))
	}


func update_record_note(record_key: String, new_note: String) -> bool:
	var path := _resolve_record_path(record_key)
	if path.is_empty():
		return false
	var res := _read_envelope_with_recovery(path, false)
	if not bool(res.get("ok", false)):
		return false
	var env: Dictionary = res["envelope"]
	var meta: Dictionary = env.get("meta", {})
	meta["note"] = new_note.strip_edges().substr(0, 28)
	env["meta"] = meta
	var ok := _write_json_atomic(path, env)
	if ok and record_key.begins_with("history:"):
		_sync_history_index_item(record_key.substr(8), meta)
	return ok


func toggle_record_pin(record_key: String) -> Dictionary:
	var path := _resolve_record_path(record_key)
	if path.is_empty():
		return {"ok": false}
	var res := _read_envelope_with_recovery(path, false)
	if not bool(res.get("ok", false)):
		return {"ok": false}
	var env: Dictionary = res["envelope"]
	var meta: Dictionary = env.get("meta", {})
	var next_pin := not bool(meta.get("pinned", false))
	meta["pinned"] = next_pin
	env["meta"] = meta
	var ok := _write_json_atomic(path, env)
	if ok and record_key.begins_with("history:"):
		_sync_history_index_item(record_key.substr(8), meta)
	return {"ok": ok, "pinned": next_pin}


func delete_record(record_key: String) -> Dictionary:
	var path := _resolve_record_path(record_key)
	if path.is_empty():
		return {"ok": false, "reason": "无效槽位"}
	var res := _read_envelope_with_recovery(path, false)
	if bool(res.get("ok", false)):
		var meta: Dictionary = (res["envelope"] as Dictionary).get("meta", {})
		if bool(meta.get("pinned", false)):
			return {"ok": false, "reason": "该病历已星标锁定，请先取消星标再删除"}
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
	if record_key.begins_with("history:"):
		_remove_from_history_index(record_key.substr(8))
	_flush_web_fs_if_needed()
	return {"ok": true}


# ==================== 列表查询（供病历档案室三页签极速渲染） ====================

func list_active_and_manual_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []

	var special_defs := [
		{"key": "autosave_live", "title": "实时自动病历", "path": _live_path(), "always_show": false},
		{"key": "quicksave", "title": "快速病历 · F5", "path": _quicksave_path(), "always_show": true},
		{"key": "before_load", "title": "读档前保护点", "path": _before_load_path(), "always_show": false}
	]
	for sd in special_defs:
		var sp := String(sd["path"])
		var r := _read_envelope_with_recovery(sp, false)
		if bool(r.get("ok", false)):
			var env: Dictionary = r["envelope"]
			out.append({
				"record_key": String(sd["key"]),
				"slot_title": String(sd["title"]),
				"is_empty": false,
				"is_corrupted": false,
				"can_overwrite": String(sd["key"]) == "quicksave",
				"can_delete": true,
				"match_id": String(env.get("match_id", "")),
				"meta": env.get("meta", {})
			})
		elif bool(sd["always_show"]):
			out.append({
				"record_key": String(sd["key"]),
				"slot_title": String(sd["title"]),
				"is_empty": true,
				"is_corrupted": false,
				"can_overwrite": true,
				"can_delete": false,
				"match_id": "",
				"meta": {}
			})

	for idx in range(1, MANUAL_SLOT_COUNT + 1):
		var rk := "manual_%02d" % idx
		var mp := _manual_slot_path(idx)
		var title := "手动病历 %02d" % idx
		var exists_any := FileAccess.file_exists(mp) or FileAccess.file_exists(mp + ".bak")
		if not exists_any:
			out.append({
				"record_key": rk,
				"slot_title": title,
				"slot_index": idx,
				"is_empty": true,
				"is_corrupted": false,
				"can_overwrite": true,
				"can_delete": false,
				"match_id": "",
				"meta": {}
			})
		else:
			var mr := _read_envelope_with_recovery(mp, false)
			if bool(mr.get("ok", false)):
				var menv: Dictionary = mr["envelope"]
				out.append({
					"record_key": rk,
					"slot_title": title,
					"slot_index": idx,
					"is_empty": false,
					"is_corrupted": false,
					"can_overwrite": true,
					"can_delete": true,
					"match_id": String(menv.get("match_id", "")),
					"meta": menv.get("meta", {})
				})
			else:
				out.append({
					"record_key": rk,
					"slot_title": title,
					"slot_index": idx,
					"is_empty": false,
					"is_corrupted": true,
					"can_overwrite": true,
					"can_delete": true,
					"match_id": "",
					"meta": {"note": "档案受损，可覆盖或清除"}
				})
	return out


func list_morning_nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in range(12, 0, -1):
		var mp := _morning_path(d)
		if not FileAccess.file_exists(mp) and not FileAccess.file_exists(mp + ".bak"):
			continue
		var r := _read_envelope_with_recovery(mp, false)
		if bool(r.get("ok", false)):
			var env: Dictionary = r["envelope"]
			out.append({
				"record_key": "morning_%02d" % d,
				"slot_title": "第 %d 天清晨起点" % d,
				"day": d,
				"is_empty": false,
				"is_corrupted": false,
				"can_overwrite": false,
				"can_delete": true,
				"match_id": String(env.get("match_id", "")),
				"meta": env.get("meta", {})
			})
	return out


# ==================== 往期结案病历馆（自动归档与历史三页复盘） ====================

func _load_history_index() -> Array:
	var idx_p := _history_index_path()
	if not FileAccess.file_exists(idx_p):
		return []
	var txt := FileAccess.get_file_as_string(idx_p)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY and typeof((parsed as Dictionary).get("items")) == TYPE_ARRAY:
		return (parsed as Dictionary)["items"]
	return []


func _save_history_index(items: Array) -> void:
	_write_json_atomic(_history_index_path(), {"version": 1, "items": items})


func _sync_history_index_item(file_name: String, new_meta: Dictionary) -> void:
	var items := _load_history_index()
	for i in range(items.size()):
		if typeof(items[i]) == TYPE_DICTIONARY and String(items[i].get("file", "")) == file_name:
			items[i]["meta"] = new_meta.duplicate(true)
			_save_history_index(items)
			return


func _remove_from_history_index(file_name: String) -> void:
	var items := _load_history_index()
	var kept: Array = []
	for it in items:
		if typeof(it) == TYPE_DICTIONARY and String(it.get("file", "")) != file_name:
			kept.append(it)
	_save_history_index(kept)


func archive_finished_match_once(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}) -> Dictionary:
	if engine.get_phase() != "game_over":
		return {"ok": false, "reason": "对局尚未结束"}
	ensure_directories()
	var eff_mid := match_id if not match_id.is_empty() else ("m_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 0))])
	var items := _load_history_index()
	for it in items:
		if typeof(it) == TYPE_DICTIONARY and String(it.get("match_id", "")) == eff_mid:
			return {"ok": true, "already_archived": true, "record_key": "history:" + String(it.get("file", ""))}

	var now_ts := int(Time.get_unix_time_from_system())
	var safe_mid := eff_mid.replace(":", "_").replace("/", "_").replace("\\", "_")
	var fname := "case_%d_%s.json" % [now_ts, safe_mid]
	var fpath := base_dir.path_join("history").path_join(fname)

	var escaped_ok := bool(engine.state.get("escapeSucceeded", false))
	var default_note := "逃出圣心医院" if escaped_ok else "未能逃出"
	if String(engine.state.get("mode", "solo")) != "solo":
		var scs := engine.compute_all_scores()
		if not scs.is_empty():
			var wid := String(scs[0].get("winner_id", ""))
			default_note = "双方平局" if wid == "tie" else ("%s 获胜" % String(scs[0].get("player_name", "病患")))

	var env := build_envelope("history_case", eff_mid, engine, ui_ctx, default_note, false, 0)
	if not _write_json_atomic(fpath, env):
		return {"ok": false, "reason": "往期结案病历写入失败"}

	items.push_front({
		"file": fname,
		"match_id": eff_mid,
		"saved_at_unix": now_ts,
		"meta": env["meta"]
	})

	while items.size() > MAX_HISTORY_CASES:
		var removed := false
		for i in range(items.size() - 1, -1, -1):
			var cand: Dictionary = items[i]
			var cmeta: Dictionary = cand.get("meta", {})
			if not bool(cmeta.get("pinned", false)):
				var old_f := String(cand.get("file", ""))
				if not old_f.is_empty():
					var old_p := base_dir.path_join("history").path_join(old_f)
					if FileAccess.file_exists(old_p):
						DirAccess.remove_absolute(old_p)
					if FileAccess.file_exists(old_p + ".bak"):
						DirAccess.remove_absolute(old_p + ".bak")
				items.remove_at(i)
				removed = true
				break
		if not removed:
			break

	_save_history_index(items)
	return {"ok": true, "already_archived": false, "record_key": "history:" + fname}


func list_history_cases() -> Array[Dictionary]:
	var raw_items := _load_history_index()
	var out: Array[Dictionary] = []
	for it in raw_items:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var fname := String(it.get("file", ""))
		if fname.is_empty():
			continue
		var fpath := base_dir.path_join("history").path_join(fname)
		if not FileAccess.file_exists(fpath) and not FileAccess.file_exists(fpath + ".bak"):
			continue
		var meta: Dictionary = it.get("meta", {})
		var rkey := "history:" + fname
		var title := "逃出圣心医院" if bool(meta.get("escaped", false)) else "滞留圣心医院"
		if String(meta.get("mode", "solo")) != "solo":
			title = format_mode_short(String(meta.get("mode", "solo")), bool(meta.get("dual_role", false))) + "结案"
		out.append({
			"record_key": rkey,
			"slot_title": title,
			"is_empty": false,
			"is_corrupted": false,
			"can_overwrite": false,
			"can_delete": true,
			"is_history": true,
			"match_id": String(it.get("match_id", "")),
			"meta": meta
		})
	return out


# ==================== 跨网页端与桌面端存档码导出导入 ====================

func export_engine_save_code(match_id: String, engine: WhiteRoomEngine, ui_ctx: Dictionary = {}, note: String = "") -> String:
	var env := build_envelope("code_export", match_id, engine, ui_ctx, note, false, 0)
	return SerializerScript.encode_save_code(env["meta"], env["canonical_state"], env["ui_context"])


func export_record_save_code(record_key: String) -> Dictionary:
	var loaded := load_record_bundle(record_key)
	if not bool(loaded.get("ok", false)):
		return loaded
	var code := SerializerScript.encode_save_code(
		loaded.get("meta", {}),
		loaded["canonical_state"],
		loaded.get("ui_context", {})
	)
	return {"ok": true, "code": code}


func import_save_code(code_str: String) -> Dictionary:
	return SerializerScript.decode_save_code(code_str)
