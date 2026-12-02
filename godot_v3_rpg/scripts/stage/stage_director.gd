extends Node

signal episode_started(ep_idx: int, chapter_title: String)
signal scene_started(ep_idx: int, scene_idx: int, scene_id: String)
signal mode_changed(new_mode: String)
signal fast_mode_changed(enabled: bool)
signal all_episodes_completed()

const MODE_IDLE: String = "idle"
const MODE_LINE: String = "line"
const MODE_CHOICE: String = "choice"
const MODE_WALK_INTERACT: String = "walk_interact"
const MODE_FREE_ROAM: String = "free_roam"
const MODE_HOTSPOT_QUOTE: String = "hotspot_quote"

const FAST_AUTO_DELAY: float = 0.16

const FALLBACK_ANCHORS: Dictionary = {
	"left_bed": Vector2(88.0, 108.0),
	"left_center": Vector2(140.0, 138.0),
	"left_door": Vector2(140.0, 68.0),
	"left_wall_edge": Vector2(218.0, 136.0),
	"left_pod": Vector2(72.0, 176.0),
	"left_device": Vector2(204.0, 84.0),
	"left_corner": Vector2(68.0, 86.0),
	"right_bed": Vector2(392.0, 108.0),
	"right_center": Vector2(340.0, 138.0),
	"right_door": Vector2(340.0, 68.0),
	"right_wall_edge": Vector2(262.0, 136.0),
	"right_corner": Vector2(408.0, 184.0),
	"right_far_wall": Vector2(418.0, 136.0),
	"door_51": Vector2(132.0, 98.0),
	"door_52": Vector2(224.0, 98.0),
	"door_53": Vector2(316.0, 98.0),
	"corridor_mid": Vector2(240.0, 142.0),
	"passage_left": Vector2(56.0, 142.0),
	"passage_right": Vector2(424.0, 142.0),
	"op_bed": Vector2(240.0, 132.0),
	"op_side": Vector2(204.0, 132.0),
	"op_console": Vector2(316.0, 104.0),
	"op_door": Vector2(120.0, 176.0),
	"test_desk": Vector2(168.0, 148.0),
	"brain_vat": Vector2(232.0, 136.0),
	"glass_wall_left": Vector2(298.0, 148.0),
	"glass_cell_center": Vector2(368.0, 148.0),
	"glass_cell_wall": Vector2(322.0, 148.0),
	"upper_gallery_1": Vector2(160.0, 54.0),
	"upper_gallery_2": Vector2(220.0, 54.0),
	"upper_gallery_3": Vector2(280.0, 54.0),
	"water_tank": Vector2(136.0, 124.0),
	"tank_side": Vector2(176.0, 134.0),
	"e3_corridor_corner": Vector2(74.0, 182.0),
	"e3_chart_desk": Vector2(208.0, 98.0),
	"e3_room_center": Vector2(340.0, 144.0),
	"e3_clean_pod": Vector2(282.0, 104.0),
	"e3_corner": Vector2(406.0, 182.0),
	"tunnel_mouth": Vector2(96.0, 148.0),
	"sunlight_edge": Vector2(220.0, 148.0),
	"grass_fall": Vector2(328.0, 154.0),
	"limo_pos": Vector2(116.0, 156.0),
	"crosswalk": Vector2(224.0, 156.0),
	"cafe_window": Vector2(308.0, 120.0),
	"playground_rail": Vector2(392.0, 148.0),
	"lost_kid_pos": Vector2(256.0, 174.0),
}

var stage: Node = null
var hud: Control = null
var toast: Control = null
var ui_blocked: bool = false

var current_mode: String = MODE_IDLE
var fast_forward: bool = false

var _ep_idx: int = 0
var _scene_idx: int = 0
var _beat_idx: int = 0
var _scene_dict: Dictionary = {}
var _scene_beats: Array = []
var _injected_beats: Array[Dictionary] = []
var _scene_free_roam_done: bool = false

var _current_stage_id: String = "ward_dual"
var _current_protagonist: String = "xiaolin"
var _active_choice_options: Array = []

var _walk_target_pos: Vector2 = Vector2.ZERO
var _walk_trigger_radius: float = 22.0
var _walk_beat_data: Dictionary = {}

var _roam_hotspots: Array[Dictionary] = []
var _roam_advance_pos: Vector2 = Vector2.ZERO
var _roam_from_beat: bool = false
var _roam_grace_timer: float = 0.0
var _roam_player_moved: bool = false

var _auto_walk_active: bool = false
var _auto_walk_dest: Vector2 = Vector2.ZERO
var _pending_click_action: String = ""
var _pending_hotspot_idx: int = -1
var _fast_wait_timer: float = 0.0
var _skip_next_beat_grants: bool = false


func setup(p_stage: Node, p_hud: Control, p_toast: Control) -> void:
	stage = p_stage
	hud = p_hud
	toast = p_toast
	if hud != null:
		if not hud.advance_requested.is_connected(_on_hud_advance_requested):
			hud.advance_requested.connect(_on_hud_advance_requested)
		if not hud.choice_selected.is_connected(_on_hud_choice_selected):
			hud.choice_selected.connect(_on_hud_choice_selected)


func set_fast_forward(enabled: bool) -> void:
	fast_forward = enabled
	_fast_wait_timer = 0.0
	if hud != null:
		hud.fast_mode = enabled
	fast_mode_changed.emit(fast_forward)


func toggle_fast_forward() -> bool:
	set_fast_forward(not fast_forward)
	return fast_forward


func stop_to_idle() -> void:
	_injected_beats.clear()
	_active_choice_options.clear()
	_auto_walk_active = false
	_pending_click_action = ""
	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])
	if hud != null:
		hud.hide_all()
	_set_mode(MODE_IDLE)


func start_from_progress(
	ep_idx: int,
	scene_idx: int = 0,
	beat_idx: int = 0,
	instant_line: bool = false,
	is_restoring_save: bool = false
) -> void:
	RpgDB.ensure_episodes_loaded()
	_ep_idx = clampi(ep_idx, 0, RpgDB.get_episode_count() - 1)
	var ep_data := RpgDB.get_episode(_ep_idx)
	var scenes: Array = ep_data.get("scenes", [])

	if scenes.is_empty():
		stop_to_idle()
		return

	_scene_idx = clampi(scene_idx, 0, scenes.size() - 1)
	if _scene_idx == 0 and beat_idx == 0 and not StoryState.has_chapter_snapshot(_ep_idx):
		StoryState.record_chapter_snapshot(_ep_idx)

	_skip_next_beat_grants = is_restoring_save
	episode_started.emit(_ep_idx, RpgDB.get_episode_title(_ep_idx))
	_enter_scene(_scene_idx, beat_idx, instant_line)


func _enter_scene(scene_idx: int, start_beat_idx: int = 0, instant_line: bool = false) -> void:
	var ep_data := RpgDB.get_episode(_ep_idx)
	var scenes: Array = ep_data.get("scenes", [])
	if scene_idx < 0 or scene_idx >= scenes.size():
		_advance_to_next_episode()
		return

	_scene_idx = scene_idx
	_scene_dict = scenes[_scene_idx] if scenes[_scene_idx] is Dictionary else {}
	_scene_beats = _scene_dict.get("beats", [])
	_injected_beats.clear()
	_scene_free_roam_done = false
	_auto_walk_active = false
	_pending_click_action = ""

	_setup_scene_stage(_scene_dict)
	if hud != null:
		hud.hide_all()

	var clamped_beat := maxi(0, start_beat_idx)
	if clamped_beat > 0 and clamped_beat <= _scene_beats.size():
		if toast != null:
			toast.suppress_toasts = true
		for i in range(mini(clamped_beat, _scene_beats.size())):
			var prev_b = _scene_beats[i]
			if prev_b is Dictionary:
				_replay_beat_stage_only(prev_b)
		if stage != null and stage.has_method("clear_transient_fx"):
			stage.clear_transient_fx()
		if clamped_beat < _scene_beats.size() and hud != null:
			var target_b = _scene_beats[clamped_beat]
			var prev_line = _scene_beats[clamped_beat - 1]
			if target_b is Dictionary and prev_line is Dictionary:
				if str(target_b.get("type", "")) == "choice" and not target_b.has("prompt") and not target_b.has("text"):
					if str(prev_line.get("type", "line")) == "line":
						var p_spk := str(prev_line.get("speaker", ""))
						var p_lbl := str(prev_line.get("speaker_label", ""))
						var p_exp := str(prev_line.get("portrait", "normal"))
						var p_mod := str(prev_line.get("mode", "normal"))
						if bool(prev_line.get("telepathy", false)):
							p_mod = "telepathy"
						hud.show_line(str(prev_line.get("text", "")), p_spk, p_lbl, p_exp, p_mod, true)
		if toast != null:
			toast.suppress_toasts = false

	_beat_idx = clamped_beat
	StoryState.set_progress(_ep_idx, _scene_idx, _beat_idx)
	StoryState.save_autosave()
	scene_started.emit(_ep_idx, _scene_idx, str(_scene_dict.get("scene_id", "scene_%d" % _scene_idx)))

	_play_current_step(instant_line)


func _setup_scene_stage(sc: Dictionary) -> void:
	_current_stage_id = str(sc.get("stage_id", sc.get("stage", "ward_dual")))
	var lighting := str(sc.get("lighting", "clinical_bright"))
	_current_protagonist = str(
		sc.get("protagonist", sc.get("protagonist_id", sc.get("control_actor", "xiaolin")))
	)
	if _current_protagonist.is_empty():
		_current_protagonist = "xiaolin"

	if stage == null:
		return

	if stage.has_method("clear_actors"):
		stage.clear_actors()
	if stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])
	if stage.has_method("load_stage"):
		stage.load_stage(_current_stage_id, lighting)

	var init_actors = sc.get("setup_actors", sc.get("initial_actors", sc.get("actors", sc.get("cast", []))))
	if init_actors is Array:
		for entry in init_actors:
			if entry is Dictionary:
				_spawn_actor_from_spec(entry)
	elif init_actors is Dictionary:
		for k in init_actors.keys():
			var spec_val = init_actors[k]
			if spec_val is Dictionary:
				var merged: Dictionary = spec_val.duplicate()
				if not merged.has("actor_id") and not merged.has("id") and not merged.has("actor"):
					merged["actor_id"] = str(k)
				_spawn_actor_from_spec(merged)
			elif spec_val is String or spec_val is Array:
				_spawn_actor_from_spec({"actor_id": str(k), "at": spec_val})

	var init_fx = sc.get("initial_fx", sc.get("fx", null))
	if init_fx is String and not init_fx.is_empty():
		_trigger_stage_fx(init_fx, {})
	elif init_fx is Dictionary and not init_fx.is_empty():
		var fn := str(init_fx.get("fx", init_fx.get("name", init_fx.get("effect", ""))))
		if not fn.is_empty():
			_trigger_stage_fx(fn, init_fx)
	elif init_fx is Array:
		for fx_item in init_fx:
			if fx_item is String and not fx_item.is_empty():
				_trigger_stage_fx(fx_item, {})
			elif fx_item is Dictionary:
				var fn2 := str(fx_item.get("fx", fx_item.get("name", fx_item.get("effect", ""))))
				if not fn2.is_empty():
					_trigger_stage_fx(fn2, fx_item)


func _spawn_actor_from_spec(spec: Dictionary) -> Node2D:
	if stage == null or not stage.has_method("spawn_or_get_actor"):
		return null
	var aid := str(spec.get("actor_id", spec.get("actor", spec.get("id", "")))).strip_edges()
	if aid.is_empty():
		return null
	var actor: Node2D = stage.spawn_or_get_actor(aid) as Node2D
	if actor == null:
		return null
	if spec.has("visible"):
		actor.visible = bool(spec["visible"])
	var pos_raw = spec.get("at", spec.get("anchor", spec.get("pos", spec.get("position", null))))
	var facing := str(spec.get("facing", spec.get("dir", "")))
	var pose := str(spec.get("pose", spec.get("state", "stand")))
	if pos_raw != null and actor.has_method("snap_to"):
		actor.snap_to(resolve_pos(pos_raw), facing)
	if not pose.is_empty() and actor.has_method("set_pose"):
		actor.set_pose(pose, facing)
	return actor


func _replay_beat_stage_only(beat: Dictionary) -> void:
	if beat.has("lighting"):
		_set_stage_lighting(str(beat["lighting"]))
	if beat.has("protagonist"):
		_current_protagonist = str(beat["protagonist"])
	if beat.has("actions"):
		_execute_actions(beat["actions"], true)
	var btype := str(beat.get("type", "line"))
	if btype == "walk_interact":
		var mover_id := str(beat.get("actor", beat.get("protagonist", _current_protagonist)))
		var target_raw = beat.get("target", beat.get("target_anchor", beat.get("anchor", beat.get("to", null))))
		if target_raw != null and stage != null and stage.has_method("spawn_or_get_actor"):
			var a: Node = stage.spawn_or_get_actor(mover_id)
			if a != null and a.has_method("snap_to"):
				a.snap_to(resolve_pos(target_raw), "")
		if beat.has("on_reach_fx"):
			_apply_fx_field(beat["on_reach_fx"])


func _play_current_step(instant_line: bool = false) -> void:
	if not _injected_beats.is_empty():
		var next_inj: Dictionary = _injected_beats.pop_front()
		_run_single_beat(next_inj, instant_line)
		return

	if _beat_idx < _scene_beats.size():
		StoryState.set_progress(_ep_idx, _scene_idx, _beat_idx)
		var raw_beat = _scene_beats[_beat_idx]
		if raw_beat is Dictionary:
			_run_single_beat(raw_beat, instant_line)
		else:
			_beat_idx += 1
			_play_current_step(instant_line)
		return

	var fr_cfg = _scene_dict.get("free_roam", {})
	if not _scene_free_roam_done and fr_cfg is Dictionary and bool(fr_cfg.get("enabled", false)):
		_scene_free_roam_done = true
		_start_free_roam(fr_cfg, false)
		return

	_enter_scene(_scene_idx + 1, 0, false)


func _run_single_beat(beat: Dictionary, instant_line: bool = false) -> void:
	var skip_grants := _skip_next_beat_grants
	_skip_next_beat_grants = false

	if beat.has("protagonist"):
		_current_protagonist = str(beat["protagonist"])
	if beat.has("lighting"):
		_set_stage_lighting(str(beat["lighting"]))
	if beat.has("fx"):
		_apply_fx_field(beat["fx"])
	if beat.has("sfx"):
		var top_sfx := str(beat["sfx"])
		if not top_sfx.is_empty():
			RpgSfx.play_sfx(top_sfx)
	if not skip_grants and beat.has("grant_fragment"):
		var top_frag := str(beat["grant_fragment"])
		if not top_frag.is_empty():
			StoryState.unlock_fragment(top_frag)
			RpgSfx.play_sfx("pickup")
	if not skip_grants and beat.has("stat_delta") and beat["stat_delta"] is Dictionary:
		StoryState.apply_stat_deltas(beat["stat_delta"])
	if beat.has("actions"):
		_execute_actions(beat["actions"], false, skip_grants)

	var btype := str(beat.get("type", "line")).strip_edges()
	if btype.is_empty():
		btype = "line"

	match btype:
		"line":
			_start_line_beat(beat, instant_line)
		"choice":
			_start_choice_beat(beat)
		"walk_interact":
			_start_walk_interact_beat(beat)
		"free_roam":
			_start_free_roam(beat, true)
		_:
			if beat.has("text"):
				_start_line_beat(beat, instant_line)
			else:
				_advance_after_current_beat()


func _start_line_beat(beat: Dictionary, instant_line: bool = false) -> void:
	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])

	var spk_id := str(beat.get("speaker", beat.get("character_id", beat.get("actor_id", ""))))
	var spk_lbl := str(beat.get("speaker_label", ""))
	var expr := str(beat.get("portrait", beat.get("expr", beat.get("expression", "normal"))))
	var mode := str(beat.get("mode", beat.get("style", beat.get("channel", "normal"))))
	if bool(beat.get("telepathy", beat.get("is_telepathy", false))):
		mode = "telepathy"
	elif bool(beat.get("monologue", beat.get("is_thought", false))):
		mode = "monologue"

	var txt := str(beat.get("text", ""))
	_fast_wait_timer = 0.0
	_set_mode(MODE_LINE)
	if hud != null:
		hud.show_line(txt, spk_id, spk_lbl, expr, mode, instant_line)


func _start_choice_beat(beat: Dictionary) -> void:
	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])

	if beat.has("prompt") or beat.has("text"):
		var p_txt := str(beat.get("prompt", beat.get("text", "")))
		if not p_txt.is_empty() and hud != null:
			var spk_id := str(beat.get("speaker", ""))
			var spk_lbl := str(beat.get("speaker_label", ""))
			var expr := str(beat.get("portrait", "normal"))
			var mode := str(beat.get("mode", "monologue"))
			hud.show_line(p_txt, spk_id, spk_lbl, expr, mode, true)

	_active_choice_options = beat.get("options", [])
	_set_mode(MODE_CHOICE)
	if hud != null:
		hud.show_choices(_active_choice_options, StoryState.sanity)


func _start_walk_interact_beat(beat: Dictionary) -> void:
	_walk_beat_data = beat
	if hud != null:
		hud.hide_all()

	var actor_id := str(beat.get("actor", beat.get("protagonist", _current_protagonist)))
	if not actor_id.is_empty():
		_current_protagonist = actor_id

	var actor := _ensure_protagonist_ready(_current_protagonist)
	var raw_target = beat.get(
		"target",
		beat.get("target_anchor", beat.get("anchor", beat.get("pos", beat.get("to", "left_wall_edge"))))
	)
	_walk_target_pos = resolve_pos(raw_target)
	_walk_trigger_radius = maxf(14.0, float(beat.get("radius", 24.0)))
	_auto_walk_active = false
	_pending_click_action = ""

	if actor != null and actor.position.distance_to(_walk_target_pos) <= _walk_trigger_radius * 0.65:
		_walk_trigger_radius = maxf(12.0, actor.position.distance_to(_walk_target_pos) - 2.0)

	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([
			{"pos": _walk_target_pos, "kind": "walk_target", "active": true},
		])
	_set_mode(MODE_WALK_INTERACT)


func _start_free_roam(fr_data: Dictionary, from_beat: bool) -> void:
	_roam_from_beat = from_beat
	_roam_grace_timer = 0.45
	_roam_player_moved = false
	_auto_walk_active = false
	_pending_click_action = ""
	_pending_hotspot_idx = -1

	if hud != null:
		hud.hide_all()

	if fr_data.has("protagonist"):
		_current_protagonist = str(fr_data["protagonist"])
	elif fr_data.has("actor"):
		_current_protagonist = str(fr_data["actor"])

	var actor := _ensure_protagonist_ready(_current_protagonist)
	var actor_pos := actor.position if actor != null else Vector2(140.0, 138.0)

	_roam_hotspots.clear()
	var raw_list: Array = fr_data.get("hotspots", [])
	for i in range(raw_list.size()):
		var hs_raw = raw_list[i]
		if not (hs_raw is Dictionary):
			continue
		var hs: Dictionary = hs_raw.duplicate(true)
		var hid := str(hs.get("id", "hs_%d_%d_%d" % [_ep_idx, _scene_idx, i]))
		var uid := "%d_%d_%s" % [_ep_idx, _scene_idx, hid]
		hs["_uid"] = uid
		var p_raw = hs.get("anchor", hs.get("pos", hs.get("at", hs.get("position", "left_center"))))
		hs["_pos"] = resolve_pos(p_raw)
		_roam_hotspots.append(hs)

	var adv_raw = fr_data.get(
		"advance_point",
		fr_data.get(
			"advance_anchor",
			fr_data.get("exit_anchor", fr_data.get("advance_pos", fr_data.get("next_anchor", null)))
		)
	)
	if adv_raw != null:
		_roam_advance_pos = resolve_pos(adv_raw)
	else:
		_roam_advance_pos = _pick_default_advance_pos(actor_pos)

	_refresh_roam_markers()
	_set_mode(MODE_FREE_ROAM)


func _pick_default_advance_pos(actor_pos: Vector2) -> Vector2:
	var candidates: Array[String] = []
	match _current_stage_id:
		"ward_dual":
			if _current_protagonist == "xiaoyi":
				candidates = ["right_bed", "right_wall_edge", "right_door", "right_center"]
			else:
				candidates = ["left_bed", "left_door", "left_wall_edge", "left_center"]
		"corridor_ring":
			candidates = ["door_51", "passage_right", "passage_left", "corridor_mid"]
		"surgery_room":
			candidates = ["op_door", "op_side", "op_console"]
		"atrium_center":
			candidates = ["test_desk", "glass_wall_left", "brain_vat"]
		"e3_water_tank":
			candidates = ["e3_room_center", "e3_corner", "e3_clean_pod"]
		"exit_sunlight":
			candidates = ["grass_fall", "sunlight_edge"]
		"sky_tree":
			candidates = ["playground_rail", "crosswalk", "cafe_window", "limo_pos"]

	for anc in candidates:
		var cand_pos := resolve_pos(anc)
		if cand_pos.distance_to(actor_pos) < 22.0:
			continue
		var overlaps_hs := false
		for hs in _roam_hotspots:
			var hp: Vector2 = hs.get("_pos", Vector2.ZERO)
			if cand_pos.distance_to(hp) < 22.0:
				overlaps_hs = true
				break
		if not overlaps_hs:
			return cand_pos

	if not candidates.is_empty():
		return resolve_pos(candidates[0])
	return Vector2(240.0, 140.0)


func _refresh_roam_markers() -> void:
	if stage == null or not stage.has_method("set_interactive_markers"):
		return
	var markers: Array = []
	for hs in _roam_hotspots:
		var uid := str(hs.get("_uid", ""))
		if not StoryState.is_hotspot_visited(uid):
			markers.append({
				"pos": hs.get("_pos", Vector2.ZERO),
				"kind": "hotspot",
				"active": true,
			})
	markers.append({
		"pos": _roam_advance_pos,
		"kind": "advance",
		"active": true,
	})
	stage.set_interactive_markers(markers)


func _process(delta: float) -> void:
	if ui_blocked:
		return

	if current_mode == MODE_LINE:
		if fast_forward and hud != null and not hud.is_typing():
			_fast_wait_timer += delta
			if _fast_wait_timer >= FAST_AUTO_DELAY:
				_fast_wait_timer = 0.0
				_advance_after_current_beat()
		return

	if current_mode == MODE_WALK_INTERACT:
		_tick_walk_interact(delta)
	elif current_mode == MODE_FREE_ROAM:
		_tick_free_roam(delta)


func _tick_walk_interact(delta: float) -> void:
	var actor := _get_protagonist_actor()
	if actor == null:
		_complete_walk_interact()
		return

	var moved := _drive_protagonist_movement(actor, delta)
	var dist := actor.position.distance_to(_walk_target_pos)
	if dist <= _walk_trigger_radius:
		_complete_walk_interact()
		return

	if not moved and _auto_walk_active and actor.position.distance_to(_auto_walk_dest) <= 4.0:
		_auto_walk_active = false
		if dist <= _walk_trigger_radius + 14.0:
			_complete_walk_interact()


func _complete_walk_interact() -> void:
	_auto_walk_active = false
	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])

	var b := _walk_beat_data
	if b.has("on_reach_pose"):
		var actor := _get_protagonist_actor()
		var p_facing := str(b.get("on_reach_facing", ""))
		if actor != null and actor.has_method("set_pose"):
			actor.set_pose(str(b["on_reach_pose"]), p_facing)
	if b.has("on_reach_fx"):
		_apply_fx_field(b["on_reach_fx"])
	if b.has("on_reach_sfx"):
		var rsfx := str(b["on_reach_sfx"])
		if not rsfx.is_empty():
			RpgSfx.play_sfx(rsfx)
	if b.has("on_reach_actions"):
		_execute_actions(b["on_reach_actions"], false)
	if b.has("on_reach_fragment"):
		var rf := str(b["on_reach_fragment"])
		if not rf.is_empty():
			StoryState.unlock_fragment(rf)
			RpgSfx.play_sfx("pickup")

	_advance_after_current_beat()


func _tick_free_roam(delta: float) -> void:
	if _roam_grace_timer > 0.0:
		_roam_grace_timer = maxf(0.0, _roam_grace_timer - delta)

	var actor := _get_protagonist_actor()
	if actor == null:
		_finish_free_roam()
		return

	var moved := _drive_protagonist_movement(actor, delta)
	if moved:
		_roam_player_moved = true

	if _pending_click_action == "hotspot" and _pending_hotspot_idx >= 0 and _pending_hotspot_idx < _roam_hotspots.size():
		var hs := _roam_hotspots[_pending_hotspot_idx]
		var hpos: Vector2 = hs.get("_pos", Vector2.ZERO)
		if actor.position.distance_to(hpos) <= 26.0 or not _auto_walk_active:
			var idx_to_open := _pending_hotspot_idx
			_pending_click_action = ""
			_pending_hotspot_idx = -1
			_auto_walk_active = false
			_trigger_hotspot(idx_to_open)
			return

	if _pending_click_action == "advance":
		if actor.position.distance_to(_roam_advance_pos) <= 26.0 or not _auto_walk_active:
			_pending_click_action = ""
			_auto_walk_active = false
			_finish_free_roam()
			return

	if _roam_grace_timer <= 0.0 and _roam_player_moved and _pending_click_action.is_empty():
		if actor.position.distance_to(_roam_advance_pos) <= 16.0:
			_finish_free_roam()


func try_interact_nearby() -> bool:
	if ui_blocked:
		return false
	if current_mode == MODE_WALK_INTERACT:
		var actor := _get_protagonist_actor()
		if actor != null and actor.position.distance_to(_walk_target_pos) <= _walk_trigger_radius + 16.0:
			_complete_walk_interact()
			return true
		return false

	if current_mode == MODE_FREE_ROAM:
		var actor := _get_protagonist_actor()
		if actor == null:
			return false
		var best_idx := -1
		var best_dist := 28.0
		for i in range(_roam_hotspots.size()):
			var hs := _roam_hotspots[i]
			var uid := str(hs.get("_uid", ""))
			if StoryState.is_hotspot_visited(uid):
				continue
			var d := actor.position.distance_to(hs.get("_pos", Vector2.ZERO))
			if d <= best_dist:
				best_dist = d
				best_idx = i
		if best_idx >= 0:
			_trigger_hotspot(best_idx)
			return true
		if actor.position.distance_to(_roam_advance_pos) <= 28.0:
			_finish_free_roam()
			return true
	return false


func _trigger_hotspot(hs_idx: int) -> void:
	if hs_idx < 0 or hs_idx >= _roam_hotspots.size():
		return
	var hs := _roam_hotspots[hs_idx]
	var uid := str(hs.get("_uid", ""))
	StoryState.mark_hotspot_visited(uid)

	var fid := str(hs.get("fragment_id", hs.get("grant_fragment", "")))
	if not fid.is_empty():
		StoryState.unlock_fragment(fid)
		RpgSfx.play_sfx("pickup")
	else:
		RpgSfx.play_sfx("click")

	if hs.has("sfx"):
		var hs_sfx := str(hs["sfx"])
		if not hs_sfx.is_empty():
			RpgSfx.play_sfx(hs_sfx)
	if hs.has("fx"):
		_apply_fx_field(hs["fx"])
	if hs.has("stat_delta") and hs["stat_delta"] is Dictionary:
		StoryState.apply_stat_deltas(hs["stat_delta"])

	_refresh_roam_markers()

	var q_txt := str(hs.get("quote_text", hs.get("text", "")))
	if not q_txt.is_empty() and hud != null:
		var spk := str(hs.get("speaker", _current_protagonist))
		var spk_lbl := str(hs.get("speaker_label", ""))
		var expr := str(hs.get("portrait", "normal"))
		_set_mode(MODE_HOTSPOT_QUOTE)
		hud.show_line(q_txt, spk, spk_lbl, expr, "monologue", false)


func _finish_free_roam() -> void:
	_auto_walk_active = false
	_pending_click_action = ""
	if stage != null and stage.has_method("set_interactive_markers"):
		stage.set_interactive_markers([])
	RpgSfx.play_sfx("door")
	if _roam_from_beat:
		_advance_after_current_beat()
	else:
		_enter_scene(_scene_idx + 1, 0, false)


func handle_world_click(stage_pos: Vector2) -> void:
	if ui_blocked:
		return
	if current_mode == MODE_WALK_INTERACT:
		_auto_walk_dest = _clamp_to_walkable(stage_pos)
		if stage_pos.distance_to(_walk_target_pos) <= 24.0:
			_auto_walk_dest = _clamp_to_walkable(_walk_target_pos)
		_auto_walk_active = true
		return

	if current_mode == MODE_FREE_ROAM:
		for i in range(_roam_hotspots.size()):
			var hs := _roam_hotspots[i]
			var uid := str(hs.get("_uid", ""))
			if StoryState.is_hotspot_visited(uid):
				continue
			var hpos: Vector2 = hs.get("_pos", Vector2.ZERO)
			if stage_pos.distance_to(hpos) <= 20.0:
				_pending_click_action = "hotspot"
				_pending_hotspot_idx = i
				_auto_walk_dest = _clamp_to_walkable(hpos)
				_auto_walk_active = true
				_roam_player_moved = true
				return

		if stage_pos.distance_to(_roam_advance_pos) <= 20.0:
			_pending_click_action = "advance"
			_pending_hotspot_idx = -1
			_auto_walk_dest = _clamp_to_walkable(_roam_advance_pos)
			_auto_walk_active = true
			_roam_player_moved = true
			return

		_pending_click_action = ""
		_pending_hotspot_idx = -1
		_auto_walk_dest = _clamp_to_walkable(stage_pos)
		_auto_walk_active = true
		_roam_player_moved = true


func _drive_protagonist_movement(actor: Node2D, delta: float) -> bool:
	var kb_dir := _read_keyboard_move_dir()
	var walk_rects := get_walkable_rects(_current_protagonist)

	if kb_dir.length_squared() > 0.001:
		_auto_walk_active = false
		_pending_click_action = ""
		_ensure_standing_for_walk(actor)
		if actor.has_method("step_manual"):
			actor.step_manual(kb_dir, delta, walk_rects)
		else:
			actor.position = _clamp_to_walkable(actor.position + kb_dir * 78.0 * delta)
		return true

	if _auto_walk_active:
		var diff: Vector2 = _auto_walk_dest - actor.position
		if diff.length() <= 3.0:
			_auto_walk_active = false
			return false
		var dir := diff.normalized()
		_ensure_standing_for_walk(actor)
		var before_pos: Vector2 = actor.position
		if actor.has_method("step_manual"):
			actor.step_manual(dir, delta, walk_rects)
		else:
			actor.position = _clamp_to_walkable(actor.position + dir * 82.0 * delta)
		if actor.position.distance_to(before_pos) < 0.05:
			_auto_walk_active = false
			return false
		return true

	return false


func _ensure_standing_for_walk(actor: Node2D) -> void:
	if actor == null:
		return
	actor.visible = true
	var cur_pose := str(actor.get("pose")) if "pose" in actor else "stand"
	if cur_pose != "stand" and cur_pose != "idle" and cur_pose != "walk":
		if actor.has_method("set_pose"):
			actor.set_pose("stand", "")


func _read_keyboard_move_dir() -> Vector2:
	var dx := 0.0
	var dy := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dx -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dx += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dy -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dy += 1.0
	var v := Vector2(dx, dy)
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v


func skip_to_next_interactive() -> void:
	if current_mode == MODE_IDLE or current_mode == MODE_CHOICE or current_mode == MODE_WALK_INTERACT or current_mode == MODE_FREE_ROAM:
		return

	if current_mode == MODE_HOTSPOT_QUOTE:
		if hud != null:
			hud.hide_all()
		_set_mode(MODE_FREE_ROAM)
		return

	var safety := 0
	while safety < 400:
		safety += 1
		if not _injected_beats.is_empty():
			var inj: Dictionary = _injected_beats.pop_front()
			var itype := str(inj.get("type", "line"))
			if itype == "choice" or itype == "walk_interact" or itype == "free_roam":
				_run_single_beat(inj, true)
				return
			_execute_beat_effects_headless(inj)
			continue

		if _beat_idx < _scene_beats.size():
			var next_idx := _beat_idx + 1
			if next_idx >= _scene_beats.size():
				_beat_idx = next_idx
				_play_current_step(false)
				return
			_beat_idx = next_idx
			var raw_b = _scene_beats[_beat_idx]
			if not (raw_b is Dictionary):
				continue
			var b: Dictionary = raw_b
			var bt := str(b.get("type", "line"))
			if bt == "choice" or bt == "walk_interact" or bt == "free_roam":
				_run_single_beat(b, false)
				return
			_execute_beat_effects_headless(b)
		else:
			_play_current_step(false)
			return


func _execute_beat_effects_headless(beat: Dictionary) -> void:
	if beat.has("protagonist"):
		_current_protagonist = str(beat["protagonist"])
	if beat.has("lighting"):
		_set_stage_lighting(str(beat["lighting"]))
	if beat.has("fx"):
		_apply_fx_field(beat["fx"])
	if beat.has("grant_fragment"):
		var gf := str(beat["grant_fragment"])
		if not gf.is_empty():
			StoryState.unlock_fragment(gf)
	if beat.has("stat_delta") and beat["stat_delta"] is Dictionary:
		StoryState.apply_stat_deltas(beat["stat_delta"])
	if beat.has("actions"):
		_execute_actions(beat["actions"], true)
		var acts = beat["actions"]
		if acts is Array:
			for a in acts:
				if a is Dictionary:
					var op := str(a.get("op", a.get("type", "")))
					if op == "grant_fragment" or op == "unlock_fragment":
						var fid := str(a.get("fragment_id", a.get("id", "")))
						if not fid.is_empty():
							StoryState.unlock_fragment(fid)
					elif op == "stat_delta" or op == "stats":
						_apply_action_stat_delta(a)


func force_advance_step() -> Dictionary:
	match current_mode:
		MODE_LINE:
			if hud != null and hud.is_typing():
				hud.complete_typing()
			_advance_after_current_beat()
		MODE_HOTSPOT_QUOTE:
			if hud != null:
				hud.hide_all()
			_set_mode(MODE_FREE_ROAM)
		MODE_CHOICE:
			var pick := 0
			for i in range(_active_choice_options.size()):
				var opt = _active_choice_options[i]
				if opt is Dictionary:
					var min_s := int(opt.get("min_sanity", 0))
					if StoryState.sanity >= min_s:
						pick = i
						break
			_on_hud_choice_selected(pick)
		MODE_WALK_INTERACT:
			var actor := _get_protagonist_actor()
			if actor != null and actor.has_method("snap_to"):
				actor.snap_to(_walk_target_pos, "")
			_complete_walk_interact()
		MODE_FREE_ROAM:
			var found_hs := -1
			for i in range(_roam_hotspots.size()):
				var uid := str(_roam_hotspots[i].get("_uid", ""))
				if not StoryState.is_hotspot_visited(uid):
					found_hs = i
					break
			if found_hs >= 0:
				var hs_pos: Vector2 = _roam_hotspots[found_hs].get("_pos", Vector2.ZERO)
				var a1 := _get_protagonist_actor()
				if a1 != null and a1.has_method("snap_to"):
					a1.snap_to(hs_pos, "")
				_trigger_hotspot(found_hs)
			else:
				_finish_free_roam()

	return {
		"mode": current_mode,
		"episode_idx": _ep_idx,
		"scene_idx": _scene_idx,
		"beat_idx": _beat_idx,
	}


func select_choice_index(opt_idx: int) -> bool:
	if current_mode != MODE_CHOICE:
		return false
	if opt_idx < 0 or opt_idx >= _active_choice_options.size():
		return false
	_on_hud_choice_selected(opt_idx)
	return true


func _on_hud_advance_requested() -> void:
	if ui_blocked:
		return
	if current_mode == MODE_HOTSPOT_QUOTE:
		if hud != null:
			hud.hide_all()
		_set_mode(MODE_FREE_ROAM)
		return
	if current_mode == MODE_LINE:
		_advance_after_current_beat()


func _on_hud_choice_selected(opt_idx: int) -> void:
	if opt_idx < 0 or opt_idx >= _active_choice_options.size():
		_advance_after_current_beat()
		return

	var opt_raw = _active_choice_options[opt_idx]
	if opt_raw is Dictionary:
		var opt: Dictionary = opt_raw
		StoryState.record_choice(_ep_idx, _scene_idx, _beat_idx, opt_idx)
		if opt.has("stat_delta") and opt["stat_delta"] is Dictionary:
			StoryState.apply_stat_deltas(opt["stat_delta"])
		var gfrag := str(opt.get("grant_fragment", ""))
		if not gfrag.is_empty():
			StoryState.unlock_fragment(gfrag)
			RpgSfx.play_sfx("pickup")
		if opt.has("sfx") and not str(opt["sfx"]).is_empty():
			RpgSfx.play_sfx(str(opt["sfx"]))
		if opt.has("fx"):
			_apply_fx_field(opt["fx"])
		if opt.has("actions"):
			_execute_actions(opt["actions"], false)

		var branch: Array = opt.get("branch_lines", [])
		if not branch.is_empty():
			var converted: Array[Dictionary] = []
			for bl in branch:
				if bl is Dictionary:
					var bcopy: Dictionary = bl.duplicate(true)
					if not bcopy.has("type"):
						bcopy["type"] = "line"
					converted.append(bcopy)
			for k in range(converted.size() - 1, -1, -1):
				_injected_beats.push_front(converted[k])

	_advance_after_current_beat()


func _advance_after_current_beat() -> void:
	if _injected_beats.is_empty() and _beat_idx < _scene_beats.size():
		_beat_idx += 1
	_play_current_step(false)


func _advance_to_next_episode() -> void:
	if _ep_idx + 1 < RpgDB.get_episode_count():
		_ep_idx += 1
		StoryState.current_episode_idx = _ep_idx
		StoryState.current_scene_idx = 0
		StoryState.current_beat_idx = 0
		StoryState.record_chapter_snapshot(_ep_idx)
		episode_started.emit(_ep_idx, RpgDB.get_episode_title(_ep_idx))
		_enter_scene(0, 0, false)
	else:
		stop_to_idle()
		all_episodes_completed.emit()


func _execute_actions(actions_raw: Variant, silent_replay: bool, skip_grants: bool = false) -> void:
	var list: Array = []
	if actions_raw is Array:
		list = actions_raw
	elif actions_raw is Dictionary:
		list = [actions_raw]
	else:
		return

	for item in list:
		if not (item is Dictionary):
			continue
		var act: Dictionary = item
		var op := str(act.get("op", act.get("type", act.get("action", "")))).strip_edges()
		var aid := str(act.get("actor", act.get("actor_id", act.get("id", "")))).strip_edges()

		match op:
			"spawn":
				_spawn_actor_from_spec(act)
			"remove", "despawn", "hide":
				if not aid.is_empty() and stage != null and stage.has_method("remove_actor"):
					stage.remove_actor(aid)
			"move", "walk", "walk_to", "snap", "snap_to":
				if aid.is_empty():
					aid = _current_protagonist
				var a := _ensure_actor(aid)
				if a != null and a is CanvasItem:
					if act.has("visible"):
						a.visible = bool(act["visible"])
					else:
						a.visible = true
				var dest_raw = act.get("to", act.get("target", act.get("anchor", act.get("pos", act.get("at", null)))))
				if a != null and dest_raw != null:
					var dest := resolve_pos(dest_raw)
					var facing := str(act.get("facing", act.get("dir", "")))
					var is_instant := silent_replay or op == "snap" or op == "snap_to" or bool(act.get("instant", act.get("snap", false)))
					if is_instant:
						if a.has_method("snap_to"):
							a.snap_to(dest, facing)
					else:
						var spd := float(act.get("speed", 72.0))
						if a.has_method("walk_to"):
							a.walk_to(dest, spd)
						elif a.has_method("snap_to"):
							a.snap_to(dest, facing)
			"pose", "set_pose":
				if aid.is_empty():
					aid = _current_protagonist
				var a2 := _ensure_actor(aid)
				if a2 != null and act.has("visible") and a2 is CanvasItem:
					a2.visible = bool(act["visible"])
				var pose_name := str(act.get("pose", act.get("name", act.get("value", "stand"))))
				var facing2 := str(act.get("facing", act.get("dir", "")))
				if a2 != null and a2.has_method("set_pose"):
					a2.set_pose(pose_name, facing2)
			"micro", "micro_act", "play_micro_act":
				if not silent_replay:
					if aid.is_empty():
						aid = _current_protagonist
					var a3 := _ensure_actor(aid)
					var micro_name := str(act.get("act", act.get("motion", act.get("micro", act.get("name", act.get("value", ""))))))
					if a3 != null and not micro_name.is_empty() and a3.has_method("play_micro_act"):
						a3.play_micro_act(micro_name)
			"emote", "show_emote":
				if not silent_replay:
					if aid.is_empty():
						aid = _current_protagonist
					var a4 := _ensure_actor(aid)
					var em := str(act.get("emote", act.get("icon", act.get("kind", act.get("name", act.get("value", "exclaim"))))))
					var dur := float(act.get("duration", 1.4))
					if a4 != null and a4.has_method("show_emote"):
						a4.show_emote(em, dur)
			"lighting", "set_lighting":
				var lm := str(act.get("lighting", act.get("mode", act.get("value", "clinical_bright"))))
				_set_stage_lighting(lm)
			"fx", "trigger_fx":
				var fx_n := str(act.get("fx", act.get("name", act.get("fx_name", act.get("effect", "")))))
				var p_dict: Dictionary = act.get("params", act) if act.get("params", null) is Dictionary else act
				if not fx_n.is_empty():
					_trigger_stage_fx(fx_n, p_dict)
			"sfx", "play_sfx":
				if not silent_replay:
					var sfx_n := str(act.get("sfx", act.get("name", act.get("sound", ""))))
					if not sfx_n.is_empty():
						RpgSfx.play_sfx(sfx_n)
			"grant_fragment", "unlock_fragment":
				if not silent_replay and not skip_grants:
					var fid := str(act.get("fragment_id", act.get("id", act.get("card_id", ""))))
					if not fid.is_empty():
						StoryState.unlock_fragment(fid)
						RpgSfx.play_sfx("pickup")
			"stat_delta", "stats":
				if not silent_replay and not skip_grants:
					_apply_action_stat_delta(act)
			"set_protagonist", "switch_protagonist", "control":
				var new_p := str(act.get("protagonist", act.get("actor", act.get("actor_id", ""))))
				if not new_p.is_empty():
					_current_protagonist = new_p


func _apply_action_stat_delta(act: Dictionary) -> void:
	if act.has("deltas") and act["deltas"] is Dictionary:
		StoryState.apply_stat_deltas(act["deltas"])
		return
	if act.has("stat") and act.has("delta"):
		var d_single := {}
		d_single[str(act["stat"])] = int(act["delta"])
		StoryState.apply_stat_deltas(d_single)
		return
	var extracted := {}
	for k in ["exp_value", "expValue", "authority", "sanity", "bond", "truth"]:
		if act.has(k):
			extracted[k] = int(act[k])
	if not extracted.is_empty():
		StoryState.apply_stat_deltas(extracted)


func _apply_fx_field(fx_val: Variant) -> void:
	if fx_val is String and not str(fx_val).is_empty():
		_trigger_stage_fx(str(fx_val), {})
	elif fx_val is Dictionary:
		var fn := str(fx_val.get("fx", fx_val.get("name", fx_val.get("fx_name", ""))))
		if not fn.is_empty():
			_trigger_stage_fx(fn, fx_val)
	elif fx_val is Array:
		for sub in fx_val:
			_apply_fx_field(sub)


func _set_stage_lighting(lighting_mode: String) -> void:
	if stage != null and stage.has_method("set_lighting"):
		stage.set_lighting(lighting_mode)


func _trigger_stage_fx(fx_name: String, params: Dictionary) -> void:
	if stage != null and stage.has_method("trigger_fx"):
		stage.trigger_fx(fx_name, params)


func _ensure_actor(actor_id: String) -> Node2D:
	if actor_id.is_empty() or stage == null or not stage.has_method("spawn_or_get_actor"):
		return null
	return stage.spawn_or_get_actor(actor_id) as Node2D


func _get_protagonist_actor() -> Node2D:
	return _ensure_actor(_current_protagonist)


func _ensure_protagonist_ready(protagonist_id: String) -> Node2D:
	var a := _ensure_actor(protagonist_id)
	if a == null:
		return null
	if a.position.length_squared() < 1.0:
		var def_anchor := "right_center" if (_current_stage_id == "ward_dual" and protagonist_id == "xiaoyi") else "left_center"
		if _current_stage_id != "ward_dual":
			var rects := get_walkable_rects(protagonist_id)
			if not rects.is_empty() and rects[0] is Rect2:
				var r: Rect2 = rects[0]
				if a.has_method("snap_to"):
					a.snap_to(r.get_center(), "down")
		else:
			if a.has_method("snap_to"):
				a.snap_to(resolve_pos(def_anchor), "down")
	_ensure_standing_for_walk(a)
	return a


func resolve_pos(anchor_or_pos: Variant) -> Vector2:
	if anchor_or_pos is Vector2:
		return anchor_or_pos
	if anchor_or_pos is Array and anchor_or_pos.size() >= 2:
		return Vector2(float(anchor_or_pos[0]), float(anchor_or_pos[1]))
	if anchor_or_pos is Dictionary:
		if anchor_or_pos.has("x") and anchor_or_pos.has("y"):
			return Vector2(float(anchor_or_pos["x"]), float(anchor_or_pos["y"]))
		var sub = anchor_or_pos.get("at", anchor_or_pos.get("anchor", anchor_or_pos.get("pos", null)))
		if sub != null:
			return resolve_pos(sub)

	if stage != null and stage.has_method("get_anchor"):
		var sp = stage.get_anchor(anchor_or_pos)
		if sp is Vector2 and sp.length_squared() > 0.01:
			return sp

	var key := str(anchor_or_pos).strip_edges()
	if FALLBACK_ANCHORS.has(key):
		return FALLBACK_ANCHORS[key]
	if key.contains(","):
		var parts := key.split(",")
		if parts.size() >= 2:
			return Vector2(float(parts[0].strip_edges()), float(parts[1].strip_edges()))
	return Vector2(140.0, 138.0)


func get_walkable_rects(protagonist_id: String) -> Array:
	if stage != null and stage.has_method("get_walkable_rects"):
		var sr: Array = stage.get_walkable_rects(protagonist_id)
		if not sr.is_empty():
			return sr

	match _current_stage_id:
		"ward_dual":
			if protagonist_id == "xiaoyi":
				return [Rect2(256.0, 72.0, 168.0, 132.0)]
			return [Rect2(56.0, 72.0, 168.0, 132.0)]
		"corridor_ring":
			return [Rect2(44.0, 96.0, 392.0, 96.0)]
		"surgery_room":
			return [Rect2(96.0, 84.0, 288.0, 120.0)]
		"atrium_center":
			if protagonist_id == "xiaoyi":
				return [Rect2(316.0, 96.0, 108.0, 110.0), Rect2(64.0, 92.0, 236.0, 118.0)]
			return [Rect2(64.0, 92.0, 236.0, 118.0)]
		"e3_water_tank":
			return [Rect2(256.0, 80.0, 176.0, 128.0), Rect2(48.0, 80.0, 188.0, 128.0)]
		"exit_sunlight":
			return [Rect2(64.0, 96.0, 352.0, 112.0)]
		"sky_tree":
			return [Rect2(48.0, 98.0, 384.0, 112.0)]
	return [Rect2(48.0, 72.0, 384.0, 136.0)]


func _clamp_to_walkable(pt: Vector2) -> Vector2:
	var rects := get_walkable_rects(_current_protagonist)
	if rects.is_empty():
		return pt
	var actor := _get_protagonist_actor()
	var ref_pos := actor.position if actor != null else pt
	var chosen: Rect2 = rects[0]
	for r in rects:
		if r is Rect2 and r.grow(4.0).has_point(ref_pos):
			chosen = r
			break
	var pad := 4.0
	return Vector2(
		clampf(pt.x, chosen.position.x + pad, chosen.end.x - pad),
		clampf(pt.y, chosen.position.y + pad, chosen.end.y - pad)
	)


func _set_mode(m: String) -> void:
	if current_mode == m:
		return
	current_mode = m
	mode_changed.emit(current_mode)
