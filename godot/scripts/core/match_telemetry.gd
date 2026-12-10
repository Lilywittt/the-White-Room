extends Node

## 《白屋 · 逃离圣心医院》全量对局遥测与 AI 平衡分析记录器（Autoload: MatchTelemetry）
## 为玩家游玩的每一局（含中途返回菜单、重开、关窗退出与正常结案）完整记录：
## 1. 开局发牌、轮抽取舍、角色/天赋/起始手牌购买漏斗与剩余体力
## 2. 逐动作时间线（含出牌混合支付配比、溢出点数、外围面板游标、每次结束行动时手中卡死牌及具体未满足原因）
## 3. 逐日经济收支台账（晨间买牌、日间体力支出、夜间六维产出、理智与羁绊曲线）
## 4. 单卡全生命周期转化漏斗（见到 / 留下 / 打出 / 舍弃换体力 / 终局卡手）
## 自动双写至 user://saves/telemetry/ 与本地开发目录 F:/苍白有瑕的囚笼/match_telemetry/（若存在），方便后续 AI 直接读取分析！

const USER_TELEMETRY_DIR := "user://saves/telemetry"
const DEV_WORKSPACE_TELEMETRY_DIR := "F:/苍白有瑕的囚笼/match_telemetry"
const APP_VERSION := "2.4.3"

var enabled: bool = true
var force_enable_in_headless: bool = false
var _active_record: Dictionary = {}
var _card_funnel: Dictionary = {}
var _current_day_ledger: Dictionary = {}
var _has_dev_dir_cached: int = -1
var _live_dirty: bool = false
var _live_flush_timer: float = 0.0
var _io_mutex: Mutex = Mutex.new()
var _worker_task_id: int = -1


func _ready() -> void:
	set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_TELEMETRY_DIR))
	if _has_dev_workspace():
		DirAccess.make_dir_recursive_absolute(DEV_WORKSPACE_TELEMETRY_DIR)


func _exit_tree() -> void:
	flush_pending_writes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush_pending_writes()


func _is_recording_allowed() -> bool:
	if not enabled:
		return false
	if DisplayServer.get_name() == "headless" and not force_enable_in_headless:
		return false
	for arg in OS.get_cmdline_args():
		if arg == "--capture-screenshots":
			return false
	for uarg in OS.get_cmdline_user_args():
		if uarg == "--capture-screenshots":
			return false
	return true


func _has_dev_workspace() -> bool:
	if _has_dev_dir_cached < 0:
		_has_dev_dir_cached = 1 if DirAccess.dir_exists_absolute("F:/苍白有瑕的囚笼/godot") else 0
	return _has_dev_dir_cached == 1


func _wait_worker_if_needed() -> void:
	if _worker_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_worker_task_id)
		_worker_task_id = -1


func flush_pending_writes() -> void:
	_wait_worker_if_needed()
	if _live_dirty and not _active_record.is_empty():
		_live_dirty = false
		_flush_live_snapshot_now()


func _process(delta: float) -> void:
	if _worker_task_id >= 0 and WorkerThreadPool.is_task_completed(_worker_task_id):
		WorkerThreadPool.wait_for_task_completion(_worker_task_id)
		_worker_task_id = -1
	if not _live_dirty:
		if _worker_task_id < 0:
			set_process(false)
		return
	_live_flush_timer -= delta
	if _live_flush_timer > 0.0 or _worker_task_id >= 0:
		return
	_live_dirty = false
	if _active_record.is_empty():
		return
	_active_record["card_funnel"] = _card_funnel.duplicate(true)
	var txt := JSON.stringify(_active_record)
	var user_live := ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join("live_current_match.json"))
	var has_dev := _has_dev_workspace()
	if OS.has_feature("web"):
		_write_live_dual_sync(user_live, txt, has_dev)
	else:
		_worker_task_id = WorkerThreadPool.add_task(func() -> void:
			_write_live_dual_sync(user_live, txt, has_dev)
		)


func _write_live_dual_sync(user_live_path: String, txt: String, has_dev: bool) -> void:
	_io_mutex.lock()
	_write_text_atomic(user_live_path, txt)
	if has_dev:
		_write_text_atomic(DEV_WORKSPACE_TELEMETRY_DIR.path_join("live_current_match.json"), txt)
	_io_mutex.unlock()


func has_active_match() -> bool:
	return not _active_record.is_empty()


func _get_app_version() -> String:
	if is_inside_tree():
		var gdb := get_node_or_null("/root/GameDB")
		if gdb != null and gdb.get("raw_data") != null and typeof(gdb.get("raw_data")) == TYPE_DICTIONARY:
			var raw_d: Dictionary = gdb.get("raw_data")
			var v := String(raw_d.get("version", "")).strip_edges()
			if not v.is_empty():
				return v
	return APP_VERSION


func begin_match(engine: WhiteRoomEngine) -> void:
	if not _is_recording_allowed() or engine == null:
		return
	if not _active_record.is_empty():
		finalize_match(null, "restarted")

	var s: Dictionary = engine.state
	var now_iso := Time.get_datetime_string_from_system(false, true)
	var unix_ts := int(Time.get_unix_time_from_system())
	var seed_v := int(s.get("seed", 0))
	var match_id := "M_%d_%d" % [unix_ts, absi(seed_v % 100000)]
	var mode_str := String(s.get("mode", "solo"))
	var ai_diff := String(s.get("aiDifficulty", "normal")) if mode_str == "vs_ai" else ""
	var app_ver := _get_app_version()

	_card_funnel.clear()
	_current_day_ledger = _make_day_ledger(1, engine)

	var p1: Dictionary = engine.get_player("p1")
	for cid in p1.get("draftedCards", []):
		_touch_card_funnel(String(cid), "seen_setup", 0)
	for cid2 in p1.get("draftPack", []):
		_touch_card_funnel(String(cid2), "seen_setup", 0)

	_active_record = {
		"schema": "whiteroom.telemetry.v240",
		"app_version": app_ver,
		"match_id": match_id,
		"started_at": now_iso,
		"updated_at": now_iso,
		"ended_at": "",
		"status": "in_progress",
		"end_reason": "",
		"mode": mode_str,
		"ai_difficulty": ai_diff,
		"seed": seed_v,
		"dual_role_mode": bool(s.get("dualRoleMode", false)),
		"enabled_memory_count": (s.get("enabledMemoryIds", []) as Array).size(),
		"active_outside_nodes": (s.get("activeOutsideNodeIds", []) as Array).duplicate(),
		"setup_Choices": {
			"initial_roles": (p1.get("initialDealtRoles", []) as Array).duplicate(),
			"initial_talents": (p1.get("initialDealtTalents", []) as Array).duplicate(),
			"chosen_roles": [],
			"chosen_talents": [],
			"dealt_setup_cards": (p1.get("draftedCards", []) as Array).duplicate(),
			"bought_setup_cards": [],
			"skipped_setup_cards": [],
			"starting_stamina_after_buy": 0
		},
		"action_stream": [],
		"daily_ledgers": [],
		"card_funnel": {},
		"summary_metrics": {}
	}
	_flush_live_snapshot()


func resume_from_loaded_save(engine: WhiteRoomEngine, slot_id: String) -> void:
	if not _is_recording_allowed() or engine == null:
		return
	if not _active_record.is_empty():
		finalize_match(engine, "switched_save_slot")
	begin_match(engine)
	record_action(engine, "load_save", {"slot_id": slot_id})


func record_setup_confirmed(engine: WhiteRoomEngine, player_id: String, role_ids: Array, talent_ids: Array, bought_cards: Array) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	if player_id == "p1":
		var p1 := engine.get_player("p1")
		var dealt: Array = _active_record["setup_Choices"].get("dealt_setup_cards", [])
		if dealt.is_empty():
			dealt = (p1.get("hand", []) as Array).duplicate()
		var skipped: Array = []
		for c in dealt:
			var cs := String(c)
			_touch_card_funnel(cs, "seen_setup", 1)
			if bought_cards.has(cs):
				_touch_card_funnel(cs, "bought_setup", 1)
			else:
				skipped.append(cs)
				_touch_card_funnel(cs, "skipped_setup", 1)
		_active_record["setup_Choices"] = {
			"initial_roles": (p1.get("initialDealtRoles", []) as Array).duplicate(),
			"initial_talents": (p1.get("initialDealtTalents", []) as Array).duplicate(),
			"chosen_roles": role_ids.duplicate(),
			"chosen_talents": talent_ids.duplicate(),
			"dealt_setup_cards": dealt,
			"bought_setup_cards": bought_cards.duplicate(),
			"skipped_setup_cards": skipped,
			"starting_stamina_after_buy": int(p1.get("resources", {}).get("stamina", 0))
		}
		_current_day_ledger = _make_day_ledger(int(engine.state.get("day", 1)), engine)
	record_action(engine, "confirm_setup", {
		"player_id": player_id,
		"roles": role_ids.duplicate(),
		"talents": talent_ids.duplicate(),
		"bought_cards": bought_cards.duplicate()
	})


func record_morning_buy(engine: WhiteRoomEngine, player_id: String, candidate_ids: Array, bought_ids: Array) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	var cur_day := int(engine.state.get("day", 1))
	var skipped: Array = []
	if player_id == "p1":
		for raw_c in candidate_ids:
			var cs := String(raw_c)
			_touch_card_funnel(cs, "seen_morning", cur_day)
			if bought_ids.has(cs):
				_touch_card_funnel(cs, "bought_morning", cur_day)
			else:
				skipped.append(cs)
				_touch_card_funnel(cs, "skipped_morning", cur_day)
		_current_day_ledger["morning_candidates"] = candidate_ids.duplicate()
		_current_day_ledger["morning_bought"] = bought_ids.duplicate()
		_current_day_ledger["morning_skipped"] = skipped.duplicate()
	record_action(engine, "morning_buy", {
		"player_id": player_id,
		"candidates": candidate_ids.duplicate(),
		"bought": bought_ids.duplicate(),
		"skipped": skipped
	})


func _lookup_card_def(card_id: String, engine: WhiteRoomEngine = null) -> Dictionary:
	if engine != null and engine._cards_by_id.has(card_id):
		return engine._cards_by_id[card_id]
	if is_inside_tree():
		var gdb := get_node_or_null("/root/GameDB")
		if gdb != null and gdb.get("cards_by_id") != null:
			var cmap: Dictionary = gdb.get("cards_by_id")
			if cmap.has(card_id):
				return cmap[card_id]
	return {}


func record_card_played(engine: WhiteRoomEngine, player_id: String, card_id: String, plan: Dictionary, eff_cost: int, overpaid: int = 0) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	var cur_day := int(engine.state.get("day", 1))
	var cdef: Dictionary = _lookup_card_def(card_id, engine)
	if player_id == "p1":
		_touch_card_funnel(card_id, "played", cur_day)
		(_current_day_ledger["cards_played"] as Array).append(card_id)
	record_action(engine, "play_card", {
		"player_id": player_id,
		"card_id": card_id,
		"card_name": String(cdef.get("name", card_id)),
		"card_type": String(cdef.get("type", "")),
		"printed_cost": int(cdef.get("cost", 0)),
		"effective_cost": eff_cost,
		"payment": plan.duplicate(),
		"overpaid": overpaid
	})


func record_cards_discarded_for_stamina(engine: WhiteRoomEngine, player_id: String, card_ids: Array, stamina_gained: int) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	var cur_day := int(engine.state.get("day", 1))
	if player_id == "p1":
		for cid in card_ids:
			_touch_card_funnel(String(cid), "discarded_for_stamina", cur_day)
		_current_day_ledger["cards_sold_count"] = int(_current_day_ledger.get("cards_sold_count", 0)) + card_ids.size()
	record_action(engine, "discard_for_stamina", {
		"player_id": player_id,
		"card_ids": card_ids.duplicate(),
		"stamina_gained": stamina_gained
	})


func record_outside_explored(engine: WhiteRoomEngine, player_id: String, node_id: String) -> void:
	if _active_record.is_empty() or not _is_recording_allowed() or engine == null:
		return
	var nd: Dictionary = engine.get_outside_node_def(node_id)
	if player_id == "p1":
		if not _current_day_ledger.has("outside_explored"):
			_current_day_ledger["outside_explored"] = []
		(_current_day_ledger["outside_explored"] as Array).append(node_id)
	record_action(engine, "explore_outside", {
		"player_id": player_id,
		"node_id": node_id,
		"node_name": String(nd.get("name", node_id)),
		"req_tag": String(nd.get("reqTag", "")),
		"req_count": int(nd.get("reqCount", 0)),
		"clue_cost": int(nd.get("clueCost", 0)),
		"vp": int(nd.get("vp", 0))
	})


func capture_hand_diagnosis(engine: WhiteRoomEngine, player_id: String, pre_pass_hand: Array) -> Array:
	var stuck_cards: Array = []
	for raw_cid in pre_pass_hand:
		var cid := String(raw_cid)
		var cdef: Dictionary = _lookup_card_def(cid, engine)
		var chk := engine.can_play_card(player_id, cid)
		stuck_cards.append({
			"card_id": cid,
			"name": String(cdef.get("name", cid)),
			"cost": int(cdef.get("cost", 0)),
			"effective_cost": int(chk.get("effective_cost", cdef.get("cost", 0))),
			"req_met": bool(chk.get("req_met", true)),
			"reason": String(chk.get("reason", ""))
		})
	return stuck_cards


func record_pass_with_hand_diagnosis(engine: WhiteRoomEngine, player_id: String, pre_pass_hand: Array, pre_pass_res: Dictionary, pre_captured_diagnosis: Array = []) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	var stuck_cards: Array = pre_captured_diagnosis.duplicate(true) if not pre_captured_diagnosis.is_empty() else capture_hand_diagnosis(engine, player_id, pre_pass_hand)
	if player_id == "p1":
		_current_day_ledger["end_day_unspent_resources"] = pre_pass_res.duplicate()
		_current_day_ledger["end_day_hand_diagnosis"] = stuck_cards.duplicate(true)
	record_action(engine, "pass_day", {
		"player_id": player_id,
		"unspent_resources": pre_pass_res.duplicate(),
		"remaining_hand": stuck_cards
	})


func record_night_summary(engine: WhiteRoomEngine, from_day: int, night_summary: Dictionary) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	_current_day_ledger["day"] = from_day
	_current_day_ledger["night_summary"] = night_summary.duplicate(true)
	_current_day_ledger["tracks_after_day"] = (engine.state.get("tracks", {}) as Dictionary).duplicate()
	(_active_record["daily_ledgers"] as Array).append(_current_day_ledger.duplicate(true))
	_current_day_ledger = _make_day_ledger(int(engine.state.get("day", from_day + 1)), engine)
	_flush_live_snapshot()


func record_action(engine: WhiteRoomEngine, action_type: String, detail: Dictionary = {}) -> void:
	if _active_record.is_empty() or not _is_recording_allowed() or engine == null:
		return
	var s: Dictionary = engine.state
	var p1 := engine.get_player("p1")
	var entry := {
		"seq": (_active_record["action_stream"] as Array).size() + 1,
		"day": int(s.get("day", 1)),
		"phase": String(s.get("phase", "")),
		"action": action_type,
		"detail": detail,
		"p1_snapshot": {
			"expValue": int(p1.get("expValue", 20)),
			"sanity": int(p1.get("sanity", 70)),
			"bond": int(p1.get("bond", 25)),
			"resources": (p1.get("resources", {}) as Dictionary).duplicate(),
			"attributes": (p1.get("attributes", {}) as Dictionary).duplicate(),
			"hand_count": (p1.get("hand", []) as Array).size(),
			"in_play_blues": (p1.get("inPlayBlues", []) as Array).size(),
			"in_play_greens": (p1.get("inPlayGreens", []) as Array).size(),
			"settled_events": (p1.get("settledEvents", []) as Array).size()
		},
		"tracks": (s.get("tracks", {}) as Dictionary).duplicate()
	}
	(_active_record["action_stream"] as Array).append(entry)
	_active_record["updated_at"] = Time.get_datetime_string_from_system(false, true)
	if String(s.get("phase", "")) == "game_over":
		var escaped: bool = (s.get("escapeSucceeded") == true)
		var reason := "escaped" if escaped else "day_limit_failed"
		if String(s.get("mode", "solo")) != "solo":
			reason = "multiplayer_finished"
		finalize_match(engine, reason)
	else:
		_flush_live_snapshot()


func finalize_match(engine: WhiteRoomEngine, end_reason: String) -> void:
	if _active_record.is_empty() or not _is_recording_allowed():
		return
	_live_dirty = false
	_wait_worker_if_needed()

	var is_completed := end_reason in ["escaped", "day_limit_failed", "multiplayer_finished"]
	if not is_completed:
		var substantive_actions := 0
		for raw_act in _active_record.get("action_stream", []):
			if typeof(raw_act) == TYPE_DICTIONARY and String((raw_act as Dictionary).get("action", "")) != "load_save":
				substantive_actions += 1
				break
		if substantive_actions == 0:
			_remove_file_if_exists(ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join("live_current_match.json")))
			if _has_dev_workspace():
				_remove_file_if_exists(DEV_WORKSPACE_TELEMETRY_DIR.path_join("live_current_match.json"))
			_active_record.clear()
			_card_funnel.clear()
			_current_day_ledger.clear()
			return

	var s: Dictionary = engine.state if engine != null else {}
	var p1: Dictionary = engine.get_player("p1") if engine != null else {}
	var p2: Dictionary = engine.get_player("p2") if engine != null else {}
	var fallback_day := maxi(1, int(_current_day_ledger.get("day", 1)))
	var final_day := int(s.get("day", fallback_day))

	for raw_cid in p1.get("hand", []):
		_touch_card_funnel(String(raw_cid), "stuck_in_hand_at_end", final_day)

	var scores: Array = engine.compute_all_scores() if engine != null else []
	var p1_score: Dictionary = {}
	var p2_score: Dictionary = {}
	for raw_sc in scores:
		if typeof(raw_sc) == TYPE_DICTIONARY:
			var sc_d: Dictionary = raw_sc
			var sc_pid := String(sc_d.get("player_id", sc_d.get("playerId", "")))
			if sc_pid == "p1":
				p1_score = sc_d
			elif sc_pid == "p2":
				p2_score = sc_d
	if p1_score.is_empty() and not scores.is_empty():
		p1_score = scores[0]

	var winner_id := String(scores[0].get("winner_id", "")) if not scores.is_empty() else ""
	var esc_flag: bool = (s.get("escapeSucceeded") == true)
	var mode_now := String(s.get("mode", _active_record.get("mode", "solo")))
	var ai_diff_now := String(s.get("aiDifficulty", _active_record.get("ai_difficulty", "normal"))) if mode_now == "vs_ai" else String(_active_record.get("ai_difficulty", ""))
	var app_ver := _get_app_version()

	_active_record["app_version"] = app_ver
	_active_record["ai_difficulty"] = ai_diff_now
	_active_record["ended_at"] = Time.get_datetime_string_from_system(false, true)
	_active_record["updated_at"] = _active_record["ended_at"]
	_active_record["status"] = "completed" if is_completed else "abandoned"
	_active_record["end_reason"] = end_reason
	_active_record["card_funnel"] = _card_funnel.duplicate(true)
	_active_record["summary_metrics"] = {
		"final_day": final_day,
		"escaped": esc_flag,
		"ai_difficulty": ai_diff_now,
		"winner_id": winner_id,
		"total_vp": int(p1_score.get("total_vp", 0)),
		"p2_total_vp": int(p2_score.get("total_vp", 0)),
		"rank": String(p1_score.get("rank", "")),
		"score_breakdown": p1_score.duplicate(true),
		"p2_score_breakdown": p2_score.duplicate(true),
		"all_scores": scores.duplicate(true),
		"final_tracks": (s.get("tracks", {}) as Dictionary).duplicate(),
		"active_outside_nodes": (s.get("activeOutsideNodeIds", []) as Array).duplicate(),
		"outside_node_owners": (s.get("outsideNodeOwners", {}) as Dictionary).duplicate(true),
		"p1_outside_vp": int(p1_score.get("outside_vp", 0)),
		"p2_outside_vp": int(p2_score.get("outside_vp", 0)),
		"p1_remaining_clues": int((p1.get("resources", {}) as Dictionary).get("clue", 0)),
		"p2_remaining_clues": int((p2.get("resources", {}) as Dictionary).get("clue", 0)),
		"p1_stats": ((s.get("playerStats", {}) as Dictionary).get("p1", {}) as Dictionary).duplicate(),
		"p2_stats": ((s.get("playerStats", {}) as Dictionary).get("p2", {}) as Dictionary).duplicate(),
		"total_cards_played": (p1.get("inPlayGreens", []) as Array).size() + (p1.get("inPlayBlues", []) as Array).size() + (p1.get("settledEvents", []) as Array).size(),
		"p2_total_cards_played": (p2.get("inPlayGreens", []) as Array).size() + (p2.get("inPlayBlues", []) as Array).size() + (p2.get("settledEvents", []) as Array).size(),
		"greens_played": (p1.get("inPlayGreens", []) as Array).size(),
		"blues_played": (p1.get("inPlayBlues", []) as Array).size(),
		"reds_played": (p1.get("settledEvents", []) as Array).size(),
		"final_hand_size": (p1.get("hand", []) as Array).size(),
		"final_tag_counts": engine.count_player_tags("p1") if engine != null else {}
	}

	var match_id := String(_active_record.get("match_id", "M_unknown"))
	var fname := "%s_%s_D%02d_%s.json" % [
		match_id,
		String(_active_record.get("mode", "solo")),
		final_day,
		end_reason
	]
	var json_txt := JSON.stringify(_active_record, "  ")
	_write_text_atomic(ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join(fname)), json_txt)
	_remove_file_if_exists(ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join("live_current_match.json")))

	var index_line := JSON.stringify({
		"match_id": match_id,
		"app_version": app_ver,
		"ended_at": _active_record["ended_at"],
		"mode": _active_record["mode"],
		"ai_difficulty": ai_diff_now,
		"roles": _active_record["setup_Choices"].get("chosen_roles", []),
		"talents": _active_record["setup_Choices"].get("chosen_talents", []),
		"end_reason": end_reason,
		"final_day": final_day,
		"escaped": esc_flag,
		"winner_id": winner_id,
		"total_vp": int(p1_score.get("total_vp", 0)),
		"p2_vp": int(p2_score.get("total_vp", 0)),
		"total_cards_played": _active_record["summary_metrics"]["total_cards_played"],
		"tracks": _active_record["summary_metrics"]["final_tracks"],
		"file": fname
	}) + "\n"
	_append_line(ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join("telemetry_index.jsonl")), index_line)

	if _has_dev_workspace():
		DirAccess.make_dir_recursive_absolute(DEV_WORKSPACE_TELEMETRY_DIR)
		_write_text_atomic(DEV_WORKSPACE_TELEMETRY_DIR.path_join(fname), json_txt)
		_remove_file_if_exists(DEV_WORKSPACE_TELEMETRY_DIR.path_join("live_current_match.json"))
		_append_line(DEV_WORKSPACE_TELEMETRY_DIR.path_join("telemetry_index.jsonl"), index_line)

	_active_record.clear()
	_card_funnel.clear()
	_current_day_ledger.clear()


func _make_day_ledger(day_num: int, engine: WhiteRoomEngine) -> Dictionary:
	var p1 := engine.get_player("p1") if engine != null else {}
	return {
		"day": day_num,
		"start_resources": (p1.get("resources", {}) as Dictionary).duplicate(),
		"start_sanity": int(p1.get("sanity", 70)),
		"start_bond": int(p1.get("bond", 25)),
		"morning_candidates": [],
		"morning_bought": [],
		"morning_skipped": [],
		"cards_played": [],
		"outside_explored": [],
		"cards_sold_count": 0,
		"end_day_unspent_resources": {},
		"end_day_hand_diagnosis": [],
		"night_summary": {},
		"tracks_after_day": {}
	}


func _touch_card_funnel(card_id: String, stage_key: String, day_num: int) -> void:
	if card_id.is_empty():
		return
	if not _card_funnel.has(card_id):
		var cdef: Dictionary = _lookup_card_def(card_id)
		_card_funnel[card_id] = {
			"name": String(cdef.get("name", card_id)),
			"type": String(cdef.get("type", "")),
			"cost": int(cdef.get("cost", 0)),
			"events": []
		}
	((_card_funnel[card_id] as Dictionary)["events"] as Array).append({"stage": stage_key, "day": day_num})


func _flush_live_snapshot() -> void:
	if _active_record.is_empty():
		return
	_live_dirty = true
	_live_flush_timer = 1.2
	set_process(true)


func _flush_live_snapshot_now() -> void:
	if _active_record.is_empty():
		return
	_active_record["card_funnel"] = _card_funnel.duplicate(true)
	var txt := JSON.stringify(_active_record)
	_io_mutex.lock()
	_write_text_atomic(ProjectSettings.globalize_path(USER_TELEMETRY_DIR.path_join("live_current_match.json")), txt)
	if _has_dev_workspace():
		DirAccess.make_dir_recursive_absolute(DEV_WORKSPACE_TELEMETRY_DIR)
		_write_text_atomic(DEV_WORKSPACE_TELEMETRY_DIR.path_join("live_current_match.json"), txt)
	_io_mutex.unlock()


func _write_text_atomic(abs_path: String, content: String) -> void:
	var tmp := abs_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(content)
	f.flush()
	f.close()
	var dir_p := abs_path.get_base_dir()
	var d := DirAccess.open(dir_p)
	if d != null:
		if FileAccess.file_exists(abs_path):
			d.remove(abs_path.get_file())
		d.rename(tmp.get_file(), abs_path.get_file())


func _append_line(abs_path: String, line: String) -> void:
	if FileAccess.file_exists(abs_path):
		var fa := FileAccess.open(abs_path, FileAccess.READ_WRITE)
		if fa != null:
			fa.seek_end()
			fa.store_string(line)
			fa.flush()
			fa.close()
			return
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(line)
		f.flush()
		f.close()


func _remove_file_if_exists(abs_path: String) -> void:
	if FileAccess.file_exists(abs_path):
		var d := DirAccess.open(abs_path.get_base_dir())
		if d != null:
			d.remove(abs_path.get_file())
