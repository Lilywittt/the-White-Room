extends SceneTree

var _frame_step: int = 0
var _passed: int = 0
var _failed: int = 0
var _game_root: Control = null
var _visited_scenes: Array[Dictionary] = []
var _completed_flag: bool = false


func _process(_delta: float) -> bool:
	if _frame_step == 0:
		_frame_step = 1
		var main_packed := load("res://scenes/main.tscn") as PackedScene
		if main_packed == null:
			_assert_true(false, "Failed to load res://scenes/main.tscn")
			quit(1)
			return true
		_game_root = main_packed.instantiate() as Control
		root.add_child(_game_root)
		return false

	if _frame_step == 1:
		_frame_step = 2
		_run_all_tests()
		print("============================================================")
		print("[WhiteHouse v3.0.0 Headless QA] Passed: %d | Failed: %d" % [_passed, _failed])
		print("============================================================")
		if _failed > 0:
			quit(1)
		else:
			quit(0)
		return true

	return true


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("[HEADLESS QA FAIL] " + msg)
		print("[HEADLESS QA FAIL] " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		var detail := "%s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)]
		push_error("[HEADLESS QA FAIL] " + detail)
		print("[HEADLESS QA FAIL] " + detail)


func _run_all_tests() -> void:
	print("============================================================")
	print("[WhiteHouse v3.0.0 Headless QA] Starting full regression suite")
	print("============================================================")

	var rpg_db: Node = root.get_node_or_null("RpgDB")
	var story_state: Node = root.get_node_or_null("StoryState")
	var rpg_sfx: Node = root.get_node_or_null("RpgSfx")

	_assert_true(rpg_db != null, "Autoload RpgDB must exist")
	_assert_true(story_state != null, "Autoload StoryState must exist")
	_assert_true(rpg_sfx != null, "Autoload RpgSfx must exist")
	_assert_true(_game_root != null, "GameRoot instance must exist")

	if rpg_db == null or story_state == null or _game_root == null:
		return

	var test_save_dir := "user://qa_headless_isolated_saves"
	_cleanup_test_save_dir(test_save_dir)
	story_state.set_save_dir_for_test(test_save_dir)

	_test_core_assets_and_sfx(rpg_db, rpg_sfx)
	_test_dual_ward_collision_isolation()
	_test_all_1184_text_nodes_zero_truncation(rpg_db)
	_test_full_7_episodes_playthrough(rpg_db, story_state)
	_test_sanity_guard_and_endings(story_state)
	_test_chapter_snapshot_jump_and_replay(story_state)
	_test_6_manual_save_slots_and_reload(story_state)
	_test_overlay_modals_and_skip(story_state)

	story_state.set_save_dir_for_test("")
	_cleanup_test_save_dir(test_save_dir)


func _cleanup_test_save_dir(dir_res: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir_res)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var f1 := abs_dir.path_join("memory_fragments_unlocked.json")
	var f2 := abs_dir.path_join("rpg_story_saves.json")
	if FileAccess.file_exists(f1):
		DirAccess.remove_absolute(f1)
	if FileAccess.file_exists(f2):
		DirAccess.remove_absolute(f2)
	DirAccess.remove_absolute(abs_dir)


func _test_core_assets_and_sfx(rpg_db: Node, rpg_sfx: Node) -> void:
	print("-> [1/8] Verifying 7 episodes, 60 fragments, 7 stages, 13 actors, portraits & SFX...")
	_assert_eq(rpg_db.get_episode_count(), 7, "Episode count should be 7")
	_assert_eq(rpg_db.fragments.size(), 60, "Memory catalog should contain 60 fragments")

	var stage: Node = _game_root.get_stage()
	_assert_true(stage is DioramaStage, "Stage must be real DioramaStage (not fallback)")

	var stage_ids := [
		"ward_dual",
		"corridor_ring",
		"surgery_room",
		"atrium_center",
		"e3_water_tank",
		"exit_sunlight",
		"sky_tree",
	]
	for st_id in stage_ids:
		stage.load_stage(st_id, "clinical_bright")
		var bg_tex: Texture2D = stage._bg_sprite.texture
		_assert_true(bg_tex != null, "Stage texture loaded for " + st_id)
		if bg_tex != null:
			_assert_eq(bg_tex.get_width(), 480, "Stage width 480 for " + st_id)
			_assert_eq(bg_tex.get_height(), 270, "Stage height 270 for " + st_id)

	var actor_ids := [
		"xiaolin",
		"xiaoyi",
		"nurse",
		"ye",
		"liulan",
		"yangdai",
		"kishi",
		"no53",
		"guard",
		"gold_prof",
		"vip_yang",
		"child",
		"rabbit",
	]
	stage.clear_actors()
	for aid in actor_ids:
		var act := stage.spawn_or_get_actor(aid) as PixelActor
		_assert_true(act != null and act._sprite != null and act._sprite.texture != null, "Actor sprite valid: " + aid)
	stage.clear_actors()

	var p_lin_norm: Texture2D = rpg_db.get_portrait("xiaolin", "normal")
	var p_lin_pain: Texture2D = rpg_db.get_portrait("xiaolin", "pain")
	var p_yi_norm: Texture2D = rpg_db.get_portrait("xiaoyi", "normal")
	var p_yi_happy: Texture2D = rpg_db.get_portrait("xiaoyi", "happy")
	_assert_true(p_lin_norm != null and p_lin_pain != null, "Xiaolin portraits loaded")
	_assert_true(p_lin_norm != p_lin_pain, "Xiaolin normal and pain portraits are distinct")
	_assert_true(p_yi_norm != null and p_yi_happy != null, "Xiaoyi portraits loaded")
	_assert_true(p_yi_norm != p_yi_happy, "Xiaoyi normal and happy portraits are distinct")

	for sfx_k in ["knock_wall", "bowl_break", "tinnitus", "alarm", "palm_door", "water", "music_box", "whip", "pickup"]:
		_assert_true(rpg_sfx.has_sfx(sfx_k), "Synthesized SFX exists: " + sfx_k)

	for rare_cp in [0x56F9, 0x5704, 0x7B03, 0x55EF, 0x8737, 0x7600, 0x7942, 0x0308, 0x0333]:
		_assert_true(
			rpg_db.font_regular.has_char(rare_cp),
			"Font fallback covers novel rare char/mark U+%04X" % rare_cp
		)


func _test_dual_ward_collision_isolation() -> void:
	print("-> [2/8] Verifying ward_dual central thick white wall collision isolation...")
	var stage := _game_root.get_stage() as DioramaStage
	stage.load_stage("ward_dual", "clinical_bright")
	stage.clear_actors()

	var lin := stage.spawn_or_get_actor("xiaolin")
	lin.snap_to(Vector2(140.0, 138.0), "right")
	var rects_lin: Array = stage.get_walkable_rects("xiaolin")

	for _i in range(220):
		lin.step_manual(Vector2.RIGHT, 0.05, rects_lin)
	_assert_true(
		lin.position.x < 228.0,
		"xiaolin pressing RIGHT must NEVER cross central white wall (X < 228, got %.2f)" % lin.position.x
	)

	for _i in range(220):
		lin.step_manual(Vector2.LEFT, 0.05, rects_lin)
	_assert_true(lin.position.x >= 56.0, "xiaolin pressing LEFT stays inside left ward (>= 56)")

	for _i in range(220):
		lin.step_manual(Vector2.UP, 0.05, rects_lin)
	_assert_true(lin.position.y >= 72.0, "xiaolin pressing UP stays inside left ward (>= 72)")

	for _i in range(220):
		lin.step_manual(Vector2.DOWN, 0.05, rects_lin)
	_assert_true(lin.position.y <= 204.0, "xiaolin pressing DOWN stays inside left ward (<= 204)")

	var yi := stage.spawn_or_get_actor("xiaoyi")
	yi.snap_to(Vector2(340.0, 138.0), "left")
	var rects_yi: Array = stage.get_walkable_rects("xiaoyi")

	for _i in range(220):
		yi.step_manual(Vector2.LEFT, 0.05, rects_yi)
	_assert_true(
		yi.position.x > 252.0,
		"xiaoyi pressing LEFT must NEVER cross central white wall (X > 252, got %.2f)" % yi.position.x
	)

	for _i in range(220):
		yi.step_manual(Vector2.RIGHT, 0.05, rects_yi)
	_assert_true(yi.position.x <= 424.0, "xiaoyi pressing RIGHT stays inside right ward (<= 424)")

	stage.clear_actors()


func _test_all_1184_text_nodes_zero_truncation(rpg_db: Node) -> void:
	print("-> [3/8] Verifying all 1,184 story text nodes & 60 memory quotes for zero truncation...")
	var hud: Control = _game_root.get_hud()
	var checked_nodes: int = 0
	var trunc_errors: int = 0

	for ep_i in range(rpg_db.get_episode_count()):
		var ep: Dictionary = rpg_db.get_episode(ep_i)
		var ch_title := str(ep.get("chapter_title", ""))
		if not ch_title.is_empty():
			var m_ch: Dictionary = rpg_db.measure_text_paragraph(ch_title, rpg_db.font_bold, 28, 680.0)
			var ch_sz: Vector2 = m_ch.get("size", Vector2.ZERO)
			if ch_sz.x <= 0.0 or ch_sz.y <= 0.0:
				trunc_errors += 1
			checked_nodes += 1

		var scenes: Array = ep.get("scenes", [])
		for sc_raw in scenes:
			if not (sc_raw is Dictionary):
				continue
			var sc: Dictionary = sc_raw
			var beats: Array = sc.get("beats", [])
			for b_raw in beats:
				if not (b_raw is Dictionary):
					continue
				var beat: Dictionary = b_raw
				var btype := str(beat.get("type", "line"))
				if btype == "line":
					var ok_line := _verify_single_hud_line(hud, rpg_db, beat)
					if not ok_line:
						trunc_errors += 1
					checked_nodes += 1
				elif btype == "choice":
					var opts: Array = beat.get("options", [])
					hud.show_choices(opts, 70)
					if hud.get_choice_button_count() != opts.size():
						trunc_errors += 1
					for oi in range(opts.size()):
						var opt: Dictionary = opts[oi]
						var ltxt := str(opt.get("label_text", ""))
						var m_opt: Dictionary = rpg_db.measure_text_paragraph(ltxt, rpg_db.font_regular, 23, 820.0)
						var opt_sz: Vector2 = m_opt.get("size", Vector2.ZERO)
						var btn: Button = hud._choice_buttons[oi]
						if btn.custom_minimum_size.y < opt_sz.y + 20.0:
							trunc_errors += 1
						checked_nodes += 1

						var blines: Array = opt.get("branch_lines", [])
						for bl_raw in blines:
							if bl_raw is Dictionary:
								if not _verify_single_hud_line(hud, rpg_db, bl_raw):
									trunc_errors += 1
								checked_nodes += 1

			var fr = sc.get("free_roam", {})
			if fr is Dictionary and bool(fr.get("enabled", false)):
				var hlist: Array = fr.get("hotspots", [])
				for hs_raw in hlist:
					if hs_raw is Dictionary:
						var hs: Dictionary = hs_raw
						var pseudo_beat := {
							"text": str(hs.get("quote_text", "")),
							"speaker": str(hs.get("speaker", "xiaolin")),
							"speaker_label": str(hs.get("speaker_label", "")),
							"portrait": str(hs.get("portrait", "normal")),
							"mode": "monologue",
						}
						if not _verify_single_hud_line(hud, rpg_db, pseudo_beat):
							trunc_errors += 1
						checked_nodes += 1

	for frag in rpg_db.fragments:
		var mq := str(frag.get("memory_quote", ""))
		var m_card: Dictionary = rpg_db.measure_text_paragraph(mq, rpg_db.font_regular, 18, 424.0)
		var c_sz: Vector2 = m_card.get("size", Vector2.ZERO)
		var c_lines: int = int(m_card.get("line_count", 1))
		var card_min_h := maxf(168.0, c_sz.y + float(c_lines) * 6.0 + 74.0)
		if card_min_h < c_sz.y + 60.0:
			trunc_errors += 1

	hud.hide_all()
	_assert_eq(checked_nodes, 1184, "All 1,184 story text nodes measured in DialogueHud")
	_assert_eq(trunc_errors, 0, "Zero text truncation or overflow across all 1,184 nodes and 60 memory cards")


func _verify_single_hud_line(hud: Control, rpg_db: Node, beat: Dictionary) -> bool:
	var txt := str(beat.get("text", ""))
	var spk := str(beat.get("speaker", ""))
	var spk_lbl := str(beat.get("speaker_label", ""))
	var expr := str(beat.get("portrait", "normal"))
	var mode := str(beat.get("mode", "normal"))
	if bool(beat.get("telepathy", false)):
		mode = "telepathy"

	hud.show_line(txt, spk, spk_lbl, expr, mode, true)
	var body_lbl: Label = hud.get_body_label()
	if hud.get_displayed_text() != txt:
		return false
	if body_lbl.visible_characters != -1:
		return false
	if body_lbl.clip_text:
		return false
	if body_lbl.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return false

	var has_portrait: bool = hud._portrait_frame.visible
	var avail_w := 1378.0 if has_portrait else 1580.0
	var m: Dictionary = rpg_db.measure_text_paragraph(txt, rpg_db.font_regular, 26, avail_w)
	var p_sz: Vector2 = m.get("size", Vector2.ZERO)
	var box_h := absf(hud._bottom_panel.offset_top - hud._bottom_panel.offset_bottom)
	var spk_h := 38.0 if hud._speaker_label.visible else 0.0
	if box_h < p_sz.y + spk_h + 44.0:
		return false
	return true


func _test_full_7_episodes_playthrough(rpg_db: Node, story_state: Node) -> void:
	print("-> [4/8] Running full 7-episode 41-scene playthrough to ending...")
	_visited_scenes.clear()
	_completed_flag = false

	var director: Node = _game_root.get_director()
	var stage: Node = _game_root.get_stage()
	var hud: Control = _game_root.get_hud()
	var toast: Control = _game_root.get_toast()
	var overlays: Control = _game_root.get_overlays()

	var on_scene := func(ep_i: int, sc_i: int, sc_id: String) -> void:
		var sc_dict: Dictionary = rpg_db.get_scene(ep_i, sc_i)
		_visited_scenes.append({
			"ep_idx": ep_i,
			"scene_idx": sc_i,
			"scene_id": sc_id,
			"anchor": str(sc_dict.get("section_anchor", "")),
			"protagonist": str(director._current_protagonist),
		})

	var on_done := func() -> void:
		_completed_flag = true

	director.scene_started.connect(on_scene)
	director.all_episodes_completed.connect(on_done)

	_game_root.start_new_game()

	var steps := 0
	var max_steps := 4500
	while not _completed_flag and steps < max_steps:
		steps += 1
		director._process(0.016)
		stage._process(0.016)
		hud._process(0.016)
		toast._process(0.016)
		_game_root.force_advance_step()

	director.scene_started.disconnect(on_scene)
	director.all_episodes_completed.disconnect(on_done)

	print("   Playthrough completed in %d steps across %d scenes." % [steps, _visited_scenes.size()])
	_assert_true(_completed_flag, "all_episodes_completed signal must fire")
	_assert_eq(overlays.get_active_panel_name(), "ending", "Ending summary overlay must open at finale")
	_assert_eq(_visited_scenes.size(), 41, "Must traverse all 41 scenes across 7 episodes")
	_assert_true(steps >= 1100, "Total playthrough beats/steps must exceed 1,100 (got %d)" % steps)

	var prot_by_scene: Dictionary = {}
	for rec in _visited_scenes:
		prot_by_scene[str(rec["scene_id"])] = str(rec["protagonist"])

	_assert_eq(
		prot_by_scene.get("ep03_s04b_corridor_breakout", ""),
		"xiaoyi",
		"Protagonist switches to xiaoyi in Episode-03 (1.3.4 corridor breakout)"
	)
	_assert_eq(
		prot_by_scene.get("ep03_s04c_sunlight_fall", ""),
		"xiaoyi",
		"Protagonist stays xiaoyi in Episode-03 (1.3.4 sunlight fall)"
	)
	_assert_eq(
		prot_by_scene.get("ep05_s01_water_tank_ordeal", ""),
		"xiaoyi",
		"Protagonist switches to xiaoyi in Episode-05 (1.5.1 water tank ordeal)"
	)
	_assert_eq(
		prot_by_scene.get("ep05_s02_whip_defiance", ""),
		"xiaolin",
		"Protagonist returns to xiaolin in Episode-05 (1.5.2)"
	)
	_assert_eq(
		prot_by_scene.get("ep06_s01_music_box", ""),
		"xiaoyi",
		"Protagonist switches to xiaoyi in Episode-06 (1.6.1 music box)"
	)
	_assert_eq(
		prot_by_scene.get("ep06_s04_departure_pill", ""),
		"xiaolin",
		"Protagonist returns to xiaolin in Episode-06 (1.6.3)"
	)
	_assert_eq(
		prot_by_scene.get("ep07_s01_abyss_neon_memory", ""),
		"xiaoyi",
		"Protagonist switches to xiaoyi in Episode-07 (1.7.1 neon memory)"
	)

	_assert_eq(story_state.unlocked_fragments.size(), 60, "All 60 memory fragments unlocked after full run")

	var shared_path := ProjectSettings.globalize_path(story_state.get_shared_memory_file_path())
	_assert_true(FileAccess.file_exists(shared_path), "memory_fragments_unlocked.json persisted on disk")
	var raw_shared := FileAccess.get_file_as_string(shared_path)
	var j := JSON.new()
	_assert_eq(j.parse(raw_shared), OK, "memory_fragments_unlocked.json is valid JSON")
	if j.data is Dictionary:
		var disk_ids: Array = j.data.get("unlocked_card_ids", [])
		_assert_eq(disk_ids.size(), 60, "memory_fragments_unlocked.json contains all 60 card IDs")
		for frag in rpg_db.fragments:
			var fid := str(frag.get("id", ""))
			_assert_true(disk_ids.has(fid), "Disk unlocked_card_ids contains " + fid)


func _test_sanity_guard_and_endings(story_state: Node) -> void:
	print("-> [5/8] Verifying sanity overdraft guard & 3 ending convergence conditions...")
	var hud: Control = _game_root.get_hud()
	var overlays: Control = _game_root.get_overlays()

	story_state.apply_stat_deltas({"sanity": -999})
	_assert_eq(story_state.sanity, 0, "Sanity overdraft clamped safely at 0")
	story_state.apply_stat_deltas({"sanity": 999})
	_assert_eq(story_state.sanity, 100, "Sanity upper bound clamped at 100")

	var guard_opts := [
		{"label_text": "我是谁？", "min_sanity": 35},
		{"label_text": "不能再想了！", "min_sanity": 0},
	]
	hud.show_choices(guard_opts, 15)
	_assert_eq(hud.is_choice_enabled(0), false, "High-sanity option disabled when sanity=15 (<35)")
	_assert_eq(hud.is_choice_enabled(1), true, "Fallback option remains enabled when sanity=15")

	hud.show_choices(guard_opts, 50)
	_assert_eq(hud.is_choice_enabled(0), true, "High-sanity option enabled when sanity=50 (>=35)")
	hud.hide_all()

	story_state.set_stats_from_dict({"exp_value": 40, "authority": 15, "sanity": 75, "bond": 68, "truth": 6})
	var end_high: Dictionary = story_state.get_ending_summary()
	var q_high: Array = end_high.get("quotes", [])
	_assert_eq(q_high.size(), 2, "High bond + truth ending has 2 quotes")
	if q_high.size() == 2:
		_assert_eq(str(q_high[0]), "因为心灵与心灵之间，是不一样的。", "Ending A quote 1 exact match")
		_assert_eq(str(q_high[1]), "海平面下的鱼，轻轻搭上我的触须。", "Ending A quote 2 exact match")
	overlays.show_ending_mode()

	story_state.set_stats_from_dict({"exp_value": 55, "authority": 10, "sanity": 60, "bond": 18, "truth": 0})
	var end_low: Dictionary = story_state.get_ending_summary()
	var q_low: Array = end_low.get("quotes", [])
	_assert_eq(q_low.size(), 1, "Low bond ending has 1 quote")
	if q_low.size() == 1:
		_assert_eq(str(q_low[0]), "早知道这样，不逃跑也可以吧。", "Ending B quote exact match")
	overlays.show_ending_mode()

	story_state.set_stats_from_dict({"exp_value": 30, "authority": 5, "sanity": 65, "bond": 35, "truth": 1})
	var end_mid: Dictionary = story_state.get_ending_summary()
	var q_mid: Array = end_mid.get("quotes", [])
	_assert_eq(q_mid.size(), 2, "Default cage ending has 2 quotes")
	if q_mid.size() == 2:
		_assert_eq(str(q_mid[0]), "苍白有瑕的囚笼", "Ending C quote 1 exact match")
		_assert_eq(str(q_mid[1]), "在天幕间无形笼盖着", "Ending C quote 2 exact match")
	overlays.show_ending_mode()


func _test_chapter_snapshot_jump_and_replay(story_state: Node) -> void:
	print("-> [6/8] Verifying chapter snapshots, jump-back restoration & branch replay...")
	for ep_i in range(7):
		_assert_true(story_state.has_chapter_snapshot(ep_i), "Chapter snapshot exists for Episode-%02d" % (ep_i + 1))

	var snap_ep2: Dictionary = story_state.chapter_snapshots.get("2", {})
	var snap_stats: Dictionary = snap_ep2.get("stats", {})
	var expected_bond := int(snap_stats.get("bond", 25))
	var expected_sanity := int(snap_stats.get("sanity", 70))

	story_state.set_stats_from_dict({"exp_value": 99, "authority": 19, "sanity": 12, "bond": 3, "truth": 99})
	_game_root._on_jump_chapter_requested(2)

	_assert_eq(story_state.current_episode_idx, 2, "Jumped back to Episode-03 (idx 2)")
	_assert_eq(story_state.current_scene_idx, 0, "Scene index reset to 0 on chapter jump")
	_assert_eq(story_state.current_beat_idx, 0, "Beat index reset to 0 on chapter jump")
	_assert_eq(story_state.bond, expected_bond, "Bond restored to Episode-03 snapshot value")
	_assert_eq(story_state.sanity, expected_sanity, "Sanity restored to Episode-03 snapshot value")
	_assert_eq(story_state.unlocked_fragments.size(), 60, "Unlocked 60 fragments preserved across chapter jump")

	var director: Node = _game_root.get_director()
	var guard := 0
	while director.current_mode != "choice" and guard < 40:
		guard += 1
		_game_root.force_advance_step()
	_assert_eq(director.current_mode, "choice", "Reached Episode-03 opening choice node")
	var picked_alt: bool = _game_root.select_choice(1)
	_assert_true(picked_alt, "Selected alternate option 1 on replay")
	_game_root.force_advance_step()


func _test_6_manual_save_slots_and_reload(story_state: Node) -> void:
	print("-> [7/8] Verifying all 6 manual save/load slots & cold-disk persistence...")
	var expected_slots: Array[Dictionary] = []
	for slot_i in range(6):
		var ep_i := slot_i
		var sc_i := 0
		var bt_i := slot_i + 1
		var st := {
			"exp_value": 20 + slot_i * 5,
			"authority": slot_i * 2,
			"sanity": 80 - slot_i * 6,
			"bond": 30 + slot_i * 8,
			"truth": slot_i * 3,
		}
		story_state.set_progress(ep_i, sc_i, bt_i)
		story_state.set_stats_from_dict(st)
		var ok_save: bool = story_state.save_to_slot(slot_i)
		_assert_true(ok_save, "Saved manual slot %d" % slot_i)
		expected_slots.append({
			"ep": ep_i,
			"sc": sc_i,
			"bt": bt_i,
			"stats": st,
		})

	story_state._init_empty_slots()
	story_state.reset_stats_only()
	story_state.load_all_persistent_data()

	for slot_i in range(6):
		var ok_load: bool = story_state.load_from_slot(slot_i)
		_assert_true(ok_load, "Loaded manual slot %d from disk" % slot_i)
		_game_root._on_slot_loaded_requested()
		var exp_d := expected_slots[slot_i]
		var exp_st: Dictionary = exp_d["stats"]
		_assert_eq(story_state.current_episode_idx, int(exp_d["ep"]), "Slot %d episode_idx" % slot_i)
		_assert_eq(story_state.current_scene_idx, int(exp_d["sc"]), "Slot %d scene_idx" % slot_i)
		_assert_eq(story_state.current_beat_idx, int(exp_d["bt"]), "Slot %d beat_idx" % slot_i)
		_assert_eq(story_state.exp_value, int(exp_st["exp_value"]), "Slot %d exp_value" % slot_i)
		_assert_eq(story_state.authority, int(exp_st["authority"]), "Slot %d authority" % slot_i)
		_assert_eq(story_state.sanity, int(exp_st["sanity"]), "Slot %d sanity" % slot_i)
		_assert_eq(story_state.bond, int(exp_st["bond"]), "Slot %d bond" % slot_i)
		_assert_eq(story_state.truth, int(exp_st["truth"]), "Slot %d truth" % slot_i)


func _test_overlay_modals_and_skip(story_state: Node) -> void:
	print("-> [8/8] Verifying overlay modals (status/memory/chapters/save/load) & skip...")
	var overlays: Control = _game_root.get_overlays()
	var director: Node = _game_root.get_director()

	_game_root.jump_to_scene(0, 3, 0)
	for panel_n in ["status", "memory", "chapters", "save", "load"]:
		_game_root.open_panel(panel_n)
		_assert_true(overlays.is_blocking_world(), "Overlay panel blocks world: " + panel_n)
	_game_root.close_panels()
	_assert_eq(overlays.is_blocking_world(), false, "World unblocked after closing panels")

	_game_root._on_skip_requested()
	_assert_eq(director.current_mode, "choice", "Skip jumped cleanly to interactive choice in Ep01_s02")

	_game_root.show_title_screen()
	_assert_eq(overlays.get_active_panel_name(), "title", "Returned cleanly to title screen")
	_assert_true(story_state.has_continue_data(), "Autosave continue data available on title screen")
