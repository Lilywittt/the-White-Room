extends Node

signal stat_changed(stat_key: String, delta: int, new_value: int)
signal fragment_unlocked(frag_id: String, is_new: bool)
signal progress_changed(ep_idx: int, scene_idx: int, beat_idx: int)
signal saves_updated()

const SLOT_COUNT: int = 6

const INIT_EXP_VALUE: int = 20
const INIT_AUTHORITY: int = 0
const INIT_SANITY: int = 70
const INIT_BOND: int = 25
const INIT_TRUTH: int = 0

var exp_value: int = INIT_EXP_VALUE
var authority: int = INIT_AUTHORITY
var sanity: int = INIT_SANITY
var bond: int = INIT_BOND
var truth: int = INIT_TRUTH

var current_episode_idx: int = 0
var current_scene_idx: int = 0
var current_beat_idx: int = 0

var visited_hotspots: Dictionary = {}
var choice_history: Dictionary = {}
var read_episodes: Dictionary = {}
var chapter_snapshots: Dictionary = {}
var unlocked_fragments: Array[String] = []
var manual_slots: Array = []
var autosave_data: Dictionary = {}
var has_active_run: bool = false

var _save_dir: String = "user://"


func _ready() -> void:
	_init_empty_slots()
	load_all_persistent_data()


func _init_empty_slots() -> void:
	manual_slots.clear()
	for _i in range(SLOT_COUNT):
		manual_slots.append({})


func set_save_dir_for_test(dir_path: String) -> void:
	var clean := dir_path.strip_edges()
	if clean.is_empty():
		_save_dir = "user://"
	else:
		_save_dir = clean
		var abs_dir := _resolve_dir_abs(_save_dir)
		DirAccess.make_dir_recursive_absolute(abs_dir)

	unlocked_fragments.clear()
	visited_hotspots.clear()
	choice_history.clear()
	read_episodes.clear()
	chapter_snapshots.clear()
	autosave_data.clear()
	has_active_run = false
	_init_empty_slots()
	reset_stats_only()
	load_all_persistent_data()


func get_shared_memory_file_path() -> String:
	return _join_save_path("memory_fragments_unlocked.json")


func get_rpg_save_file_path() -> String:
	return _join_save_path("rpg_story_saves.json")


func _join_save_path(filename: String) -> String:
	if _save_dir == "user://" or _save_dir == "res://":
		return _save_dir + filename
	if _save_dir.ends_with("/") or _save_dir.ends_with("\\"):
		return _save_dir + filename
	return _save_dir.path_join(filename)


func _resolve_dir_abs(dir_p: String) -> String:
	if dir_p.begins_with("user://") or dir_p.begins_with("res://"):
		return ProjectSettings.globalize_path(dir_p)
	return dir_p


func reset_stats_only() -> void:
	exp_value = INIT_EXP_VALUE
	authority = INIT_AUTHORITY
	sanity = INIT_SANITY
	bond = INIT_BOND
	truth = INIT_TRUTH
	current_episode_idx = 0
	current_scene_idx = 0
	current_beat_idx = 0


func reset_for_new_game() -> void:
	reset_stats_only()
	visited_hotspots.clear()
	choice_history.clear()
	has_active_run = true
	record_chapter_snapshot(0)
	save_autosave()
	progress_changed.emit(current_episode_idx, current_scene_idx, current_beat_idx)


func get_stats_dict() -> Dictionary:
	return {
		"exp_value": exp_value,
		"authority": authority,
		"sanity": sanity,
		"bond": bond,
		"truth": truth,
	}


func set_stats_from_dict(d: Dictionary) -> void:
	exp_value = maxi(0, int(d.get("exp_value", INIT_EXP_VALUE)))
	authority = maxi(0, int(d.get("authority", INIT_AUTHORITY)))
	sanity = clampi(int(d.get("sanity", INIT_SANITY)), 0, 100)
	bond = clampi(int(d.get("bond", INIT_BOND)), 0, 100)
	truth = maxi(0, int(d.get("truth", INIT_TRUTH)))


func get_stat_value(stat_key: String) -> int:
	var norm := RpgDB.normalize_stat_key(stat_key)
	match norm:
		"exp_value":
			return exp_value
		"authority":
			return authority
		"sanity":
			return sanity
		"bond":
			return bond
		"truth":
			return truth
	return 0


func apply_stat_deltas(deltas: Dictionary) -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if deltas.is_empty():
		return applied

	var order := ["exp_value", "expValue", "authority", "sanity", "bond", "truth"]
	var processed: Dictionary = {}

	for raw_k in order:
		if not deltas.has(raw_k):
			continue
		var norm := RpgDB.normalize_stat_key(raw_k)
		if processed.has(norm):
			continue
		processed[norm] = true
		var delta_val := int(deltas[raw_k])
		if delta_val == 0:
			continue
		var new_val := _add_single_stat(norm, delta_val)
		stat_changed.emit(norm, delta_val, new_val)
		applied.append({
			"key": norm,
			"delta": delta_val,
			"value": new_val,
		})

	for extra_k in deltas.keys():
		var norm_e := RpgDB.normalize_stat_key(str(extra_k))
		if processed.has(norm_e):
			continue
		if not ["exp_value", "authority", "sanity", "bond", "truth"].has(norm_e):
			continue
		processed[norm_e] = true
		var dv := int(deltas[extra_k])
		if dv == 0:
			continue
		var nv := _add_single_stat(norm_e, dv)
		stat_changed.emit(norm_e, dv, nv)
		applied.append({
			"key": norm_e,
			"delta": dv,
			"value": nv,
		})

	if not applied.is_empty():
		save_autosave()
	return applied


func _add_single_stat(norm_key: String, delta_val: int) -> int:
	match norm_key:
		"exp_value":
			exp_value = maxi(0, exp_value + delta_val)
			return exp_value
		"authority":
			authority = maxi(0, authority + delta_val)
			return authority
		"sanity":
			sanity = clampi(sanity + delta_val, 0, 100)
			return sanity
		"bond":
			bond = clampi(bond + delta_val, 0, 100)
			return bond
		"truth":
			truth = maxi(0, truth + delta_val)
			return truth
	return 0


func unlock_fragment(frag_id: String) -> bool:
	var clean_id := frag_id.strip_edges()
	if clean_id.is_empty():
		return false
	var is_new := not unlocked_fragments.has(clean_id)
	if is_new:
		unlocked_fragments.append(clean_id)
	_write_shared_memory_atomic()
	if is_new:
		_write_rpg_saves_atomic()
	fragment_unlocked.emit(clean_id, is_new)
	return is_new


func is_fragment_unlocked(frag_id: String) -> bool:
	return unlocked_fragments.has(frag_id)


func get_unlocked_count_for_episode(ep_key: String) -> int:
	var ep_frags := RpgDB.get_episode_fragments(ep_key)
	var cnt := 0
	for f in ep_frags:
		var fid := str(f.get("id", ""))
		if unlocked_fragments.has(fid):
			cnt += 1
	return cnt


func set_progress(ep_idx: int, scene_idx: int, beat_idx: int) -> void:
	current_episode_idx = clampi(ep_idx, 0, 6)
	current_scene_idx = maxi(0, scene_idx)
	current_beat_idx = maxi(0, beat_idx)
	read_episodes[str(current_episode_idx)] = true
	has_active_run = true
	progress_changed.emit(current_episode_idx, current_scene_idx, current_beat_idx)


func mark_hotspot_visited(hotspot_uid: String) -> void:
	if hotspot_uid.is_empty():
		return
	visited_hotspots[hotspot_uid] = true
	save_autosave()


func is_hotspot_visited(hotspot_uid: String) -> bool:
	return bool(visited_hotspots.get(hotspot_uid, false))


func record_choice(ep_idx: int, scene_idx: int, beat_idx: int, opt_idx: int) -> void:
	var key := "%d_%d_%d" % [ep_idx, scene_idx, beat_idx]
	choice_history[key] = opt_idx


func record_chapter_snapshot(ep_idx: int) -> void:
	var clean_ep := clampi(ep_idx, 0, 6)
	read_episodes[str(clean_ep)] = true
	chapter_snapshots[str(clean_ep)] = {
		"episode_idx": clean_ep,
		"stats": get_stats_dict(),
		"visited_hotspots": visited_hotspots.duplicate(true),
		"choice_history": choice_history.duplicate(true),
		"saved_unix": int(Time.get_unix_time_from_system()),
	}
	_write_rpg_saves_atomic()
	saves_updated.emit()


func restore_or_init_chapter(ep_idx: int) -> void:
	var clean_ep := clampi(ep_idx, 0, 6)
	var key := str(clean_ep)
	if chapter_snapshots.has(key) and chapter_snapshots[key] is Dictionary:
		var snap: Dictionary = chapter_snapshots[key]
		set_stats_from_dict(snap.get("stats", {}))
		var vh = snap.get("visited_hotspots", {})
		visited_hotspots = vh.duplicate(true) if vh is Dictionary else {}
		var ch = snap.get("choice_history", {})
		choice_history = ch.duplicate(true) if ch is Dictionary else {}
	else:
		if clean_ep == 0:
			reset_stats_only()
			visited_hotspots.clear()
			choice_history.clear()
	current_episode_idx = clean_ep
	current_scene_idx = 0
	current_beat_idx = 0
	has_active_run = true
	record_chapter_snapshot(clean_ep)
	save_autosave()
	progress_changed.emit(current_episode_idx, current_scene_idx, current_beat_idx)


func is_episode_read(ep_idx: int) -> bool:
	return bool(read_episodes.get(str(ep_idx), false))


func has_chapter_snapshot(ep_idx: int) -> bool:
	return chapter_snapshots.has(str(ep_idx))


func build_current_state_bundle() -> Dictionary:
	var now_str := Time.get_datetime_string_from_system(false, true).substr(0, 16)
	return {
		"episode_idx": current_episode_idx,
		"scene_idx": current_scene_idx,
		"beat_idx": current_beat_idx,
		"chapter_title": RpgDB.get_episode_title(current_episode_idx),
		"stats": get_stats_dict(),
		"visited_hotspots": visited_hotspots.duplicate(true),
		"choice_history": choice_history.duplicate(true),
		"unlocked_count": unlocked_fragments.size(),
		"saved_at": now_str,
		"saved_unix": int(Time.get_unix_time_from_system()),
	}


func apply_state_bundle(bundle: Dictionary) -> bool:
	if bundle.is_empty() or not bundle.has("episode_idx"):
		return false
	current_episode_idx = clampi(int(bundle.get("episode_idx", 0)), 0, 6)
	current_scene_idx = maxi(0, int(bundle.get("scene_idx", 0)))
	current_beat_idx = maxi(0, int(bundle.get("beat_idx", 0)))
	var st = bundle.get("stats", {})
	if st is Dictionary:
		set_stats_from_dict(st)
	var vh = bundle.get("visited_hotspots", {})
	visited_hotspots = vh.duplicate(true) if vh is Dictionary else {}
	var ch = bundle.get("choice_history", {})
	choice_history = ch.duplicate(true) if ch is Dictionary else {}
	read_episodes[str(current_episode_idx)] = true
	has_active_run = true
	progress_changed.emit(current_episode_idx, current_scene_idx, current_beat_idx)
	return true


func save_autosave() -> void:
	autosave_data = build_current_state_bundle()
	has_active_run = true
	_write_rpg_saves_atomic()


func load_autosave() -> bool:
	if autosave_data.is_empty():
		return false
	return apply_state_bundle(autosave_data)


func has_continue_data() -> bool:
	return not autosave_data.is_empty() and autosave_data.has("episode_idx")


func save_to_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return false
	manual_slots[slot_idx] = build_current_state_bundle()
	_write_rpg_saves_atomic()
	saves_updated.emit()
	return true


func load_from_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return false
	var slot_bundle = manual_slots[slot_idx]
	if not (slot_bundle is Dictionary) or slot_bundle.is_empty():
		return false
	var ok := apply_state_bundle(slot_bundle)
	if ok:
		save_autosave()
	return ok


func get_slot_info(slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= SLOT_COUNT:
		return {}
	var d = manual_slots[slot_idx]
	if d is Dictionary:
		return d
	return {}


func get_ending_summary() -> Dictionary:
	var quotes: Array[String] = []
	if bond >= 50 and truth >= 2:
		quotes = [
			"因为心灵与心灵之间，是不一样的。",
			"海平面下的鱼，轻轻搭上我的触须。",
		]
	elif bond < 25:
		quotes = [
			"早知道这样，不逃跑也可以吧。",
		]
	else:
		quotes = [
			"苍白有瑕的囚笼",
			"在天幕间无形笼盖着",
		]

	return {
		"quotes": quotes,
		"stats": get_stats_dict(),
		"unlocked_count": unlocked_fragments.size(),
		"total_fragments": RpgDB.fragments.size(),
	}


func load_all_persistent_data() -> void:
	_load_shared_memory_file()
	_load_rpg_saves_file()


func _load_shared_memory_file() -> void:
	var p := get_shared_memory_file_path()
	var parsed := _read_json_any(p)
	if parsed.is_empty():
		return
	var arr = parsed.get("unlocked_card_ids", [])
	if arr is Array:
		for item in arr:
			var s := str(item).strip_edges()
			if not s.is_empty() and not unlocked_fragments.has(s):
				unlocked_fragments.append(s)


func _load_rpg_saves_file() -> void:
	var p := get_rpg_save_file_path()
	var parsed := _read_json_any(p)
	if parsed.is_empty():
		return

	var frags = parsed.get("unlocked_fragments", [])
	if frags is Array:
		for item in frags:
			var s := str(item).strip_edges()
			if not s.is_empty() and not unlocked_fragments.has(s):
				unlocked_fragments.append(s)

	var re = parsed.get("read_episodes", {})
	if re is Dictionary:
		read_episodes = re.duplicate(true)

	var snaps = parsed.get("chapter_snapshots", {})
	if snaps is Dictionary:
		chapter_snapshots = snaps.duplicate(true)

	var slots = parsed.get("manual_slots", [])
	if slots is Array:
		for i in range(mini(SLOT_COUNT, slots.size())):
			if slots[i] is Dictionary:
				manual_slots[i] = slots[i].duplicate(true)

	var auto_d = parsed.get("autosave_data", {})
	if auto_d is Dictionary and not auto_d.is_empty():
		autosave_data = auto_d.duplicate(true)
		has_active_run = true


func _write_shared_memory_atomic() -> void:
	var sorted_ids: Array[String] = unlocked_fragments.duplicate()
	sorted_ids.sort()
	var payload := {
		"version": "3.0.0",
		"unlocked_card_ids": sorted_ids,
		"updated_unix": int(Time.get_unix_time_from_system()),
	}
	_write_json_atomic(get_shared_memory_file_path(), payload)


func _write_rpg_saves_atomic() -> void:
	var payload := {
		"version": "3.0.0",
		"unlocked_fragments": unlocked_fragments,
		"read_episodes": read_episodes,
		"chapter_snapshots": chapter_snapshots,
		"manual_slots": manual_slots,
		"autosave_data": autosave_data,
	}
	_write_json_atomic(get_rpg_save_file_path(), payload)


func _write_json_atomic(target_path: String, payload: Dictionary) -> bool:
	var abs_target := target_path
	if target_path.begins_with("user://") or target_path.begins_with("res://"):
		abs_target = ProjectSettings.globalize_path(target_path)

	var base_dir := abs_target.get_base_dir()
	if not base_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(base_dir)

	var json_text := JSON.stringify(payload, "  ")
	var tmp_path := abs_target + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f != null:
		f.store_string(json_text)
		f.flush()
		f.close()
		if FileAccess.file_exists(abs_target):
			DirAccess.remove_absolute(abs_target)
		var rn_err := DirAccess.rename_absolute(tmp_path, abs_target)
		if rn_err == OK:
			return true

	var direct_f := FileAccess.open(abs_target, FileAccess.WRITE)
	if direct_f != null:
		direct_f.store_string(json_text)
		direct_f.flush()
		direct_f.close()
		return true
	return false


func _read_json_any(target_path: String) -> Dictionary:
	var abs_target := target_path
	if target_path.begins_with("user://") or target_path.begins_with("res://"):
		abs_target = ProjectSettings.globalize_path(target_path)

	var txt := ""
	if FileAccess.file_exists(abs_target):
		txt = FileAccess.get_file_as_string(abs_target)
	elif FileAccess.file_exists(target_path):
		txt = FileAccess.get_file_as_string(target_path)
	if txt.is_empty():
		return {}
	var j := JSON.new()
	if j.parse(txt) == OK and j.data is Dictionary:
		return j.data
	return {}
