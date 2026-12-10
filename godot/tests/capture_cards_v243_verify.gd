extends Node

## 《白屋 · 逃离圣心医院》v2.4.3 223卡牌纯图标零文字卡面 1920x1080 离屏渲染截图核验脚本

const PhysicalCardLib := preload("res://scripts/ui/cards/physical_card.gd")

var _step: int = 0
var _wait_left: int = 0
var _sub_vp: SubViewport = null
var _canvas_root: Control = null
var _out_dir: String = "F:/苍白有瑕的囚笼/godot/screenshots/verify_cards_v243"
var _tmp_save_dir: String = ""


func _enter_tree() -> void:
	MatchTelemetry.enabled = false
	MatchTelemetry.force_enable_in_headless = false
	_tmp_save_dir = ProjectSettings.globalize_path("user://tmp_verify_cards_v243_" + str(Time.get_ticks_usec()))
	SaveManager.set_base_dir_for_test(_tmp_save_dir)
	Sfx.muted = true


func _ready() -> void:
	for uarg in OS.get_cmdline_user_args():
		if uarg.begins_with("--out-dir="):
			_out_dir = uarg.substr("--out-dir=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)

	_assert_all_223_cards_pure_icons()

	_sub_vp = SubViewport.new()
	_sub_vp.size = Vector2i(1920, 1080)
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_sub_vp.transparent_bg = false
	add_child(_sub_vp)

	var bg := ColorRect.new()
	bg.color = Color("#DCE4EE")
	bg.position = Vector2.ZERO
	bg.size = Vector2(1920.0, 1080.0)
	_sub_vp.add_child(bg)

	_canvas_root = Control.new()
	_canvas_root.position = Vector2.ZERO
	_canvas_root.size = Vector2(1920.0, 1080.0)
	_sub_vp.add_child(_canvas_root)

	_wait_left = 6


func _assert_all_223_cards_pure_icons() -> void:
	var cards_arr: Array = GameDB.cards_list
	if cards_arr.size() != 223:
		push_error("Expected 223 cards in GameDB, got %d" % cards_arr.size())
		get_tree().quit(1)
		return

	var probe := PhysicalCardLib.new()
	add_child(probe)
	for raw_c in cards_arr:
		var cdef: Dictionary = raw_c
		var cid := String(cdef.get("id", ""))
		probe.set_compact_mode(false)
		probe.setup_card(cdef, {"playable": true, "tokens": 2})
		var box_top := probe._compute_rules_top_y()
		var max_avail_h := 240.0 - box_top + 2.5
		if probe._rules_total_h > max_avail_h:
			push_error("Card %s rule blocks overflowed vertically: %.1f > %.1f" % [cid, probe._rules_total_h, max_avail_h])
			get_tree().quit(1)
			return
		var expected_blk_chips: Array[int] = []
		var imm_c := probe._extract_effect_chips(cdef.get("immediateEffect", {}), false)
		if not imm_c.is_empty():
			expected_blk_chips.append(imm_c.size())
		var pas_c := probe._extract_passive_chips(cdef.get("passive", {}), false)
		if not pas_c.is_empty():
			expected_blk_chips.append(pas_c.size())
		var act_c := probe._extract_action_chips(cdef.get("blueAction", {}), false)
		if not act_c.is_empty():
			expected_blk_chips.append(act_c.size())
		if typeof(cdef.get("tokenRedeem", null)) == TYPE_DICTIONARY and not (cdef["tokenRedeem"] as Dictionary).is_empty():
			expected_blk_chips.append(probe._extract_redeem_chips(cdef["tokenRedeem"]).size())
		var vp_d_chk: Dictionary = cdef.get("vp", {}) if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY else {}
		if PhysicalCardLib._has_dynamic_vp(vp_d_chk) and expected_blk_chips.size() < 3:
			expected_blk_chips.append(probe._extract_vp_chips(vp_d_chk, false).size())
		if probe._rule_blocks.size() != expected_blk_chips.size():
			push_error("Card %s rule block count mismatch: %d vs %d" % [cid, probe._rule_blocks.size(), expected_blk_chips.size()])
			get_tree().quit(1)
			return
		for bi in range(probe._rule_blocks.size()):
			var blk: Dictionary = probe._rule_blocks[bi]
			if blk.get("tp", null) != null:
				push_error("Card %s still rendered explanatory text paragraph on standard face" % cid)
				get_tree().quit(1)
				return
			var rendered_cnt := 0
			for crow in blk.get("chip_rows", []):
				for ch_raw in crow.get("items", []):
					rendered_cnt += 1
					var ch: Dictionary = ch_raw
					var k := String(ch.get("kind", ""))
					if k == "pill_badge" or k == "other_tags":
						push_error("Card %s still used text chip kind %s" % [cid, k])
						get_tree().quit(1)
						return
			if rendered_cnt != expected_blk_chips[bi]:
				push_error("Card %s block %d sliced chips: rendered %d vs expected %d" % [cid, bi, rendered_cnt, expected_blk_chips[bi]])
				get_tree().quit(1)
				return
		if String(cdef.get("type", "")) == "blue":
			probe.set_compact_mode(true)
			probe.setup_card(cdef, {"playable": true, "tokens": 2, "blue_ready": true})
			probe.set_compact_mode(true)
			if probe._compact_paragraph != null:
				push_error("Blue card %s fell back to text paragraph in compact mode" % cid)
				get_tree().quit(1)
				return
			for crow_c in probe._compact_chip_rows:
				for ch_c_raw in crow_c.get("items", []):
					var ch_c: Dictionary = ch_c_raw
					var kc := String(ch_c.get("kind", ""))
					if kc == "pill_badge" or kc == "other_tags":
						push_error("Compact blue card %s still used text chip kind %s" % [cid, kc])
						get_tree().quit(1)
						return
	probe.queue_free()
	print("[PASS] 全部 223 张卡牌标准态与紧凑蓝牌态 100% 零文字说明、纯矢量图标校验通过")


func _clear_canvas() -> void:
	for ch in _canvas_root.get_children():
		ch.queue_free()


func _spawn_grid_standard(ids: Array, state_overrides: Dictionary = {}) -> void:
	_clear_canvas()
	var cols := 8
	var start_x := 36.0
	var start_y := 54.0
	var step_x := 235.0
	var step_y := 336.0
	for idx in range(ids.size()):
		var cid := String(ids[idx])
		var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
		if cdef.is_empty():
			continue
		var st: Dictionary = {"playable": true}
		if state_overrides.has(cid):
			var ov: Dictionary = state_overrides[cid]
			for k in ov.keys():
				st[k] = ov[k]
		var pc := PhysicalCardLib.new()
		_canvas_root.add_child(pc)
		pc.set_compact_mode(false)
		pc.setup_card(cdef, st)
		var col := idx % cols
		var row := int(idx / cols)
		pc.position = Vector2(start_x + float(col) * step_x, start_y + float(row) * step_y)


func _spawn_sheet_3_compact_and_zoomed() -> void:
	_clear_canvas()
	var compact_specs: Array[Dictionary] = [
		{"id": "C103", "st": {"playable": true, "blue_ready": true}},
		{"id": "C183", "st": {"playable": true, "tokens": 2, "blue_ready": true, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}}},
		{"id": "C206", "st": {"playable": true, "tokens": 3, "blue_ready": true}},
		{"id": "C206", "st": {"playable": true, "tokens": 2, "blue_ready": false, "missing_res": "token", "missing_amt": 1}},
		{"id": "C197", "st": {"playable": true, "blue_ready": true}},
		{"id": "C143", "st": {"playable": true, "blue_ready": true}},
		{"id": "C54", "st": {"playable": true, "tokens": 3, "blue_ready": true, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}}},
		{"id": "C215", "st": {"playable": true, "tokens": 2, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}}},
		{"id": "C53", "st": {"playable": true, "tokens": 2, "blue_ready": false, "blue_used": true, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}}},
		{"id": "C152", "st": {"playable": true, "blue_ready": true}},
		{"id": "C42", "st": {"playable": true}},
		{"id": "C89", "st": {"playable": true}},
		{"id": "C86", "st": {"playable": true}},
		{"id": "C104", "st": {"playable": true}},
		{"id": "C194", "st": {"playable": true}},
		{"id": "C203", "st": {"playable": true}},
		{"id": "C205", "st": {"playable": true}},
		{"id": "C207", "st": {"playable": true}},
		{"id": "C208", "st": {"playable": true}},
		{"id": "C209", "st": {"playable": true, "tokens": 1}},
		{"id": "C210", "st": {"playable": true}},
		{"id": "C212", "st": {"playable": true}},
		{"id": "C216", "st": {"playable": true}},
		{"id": "C217", "st": {"playable": true, "tokens": 1}},
		{"id": "C218", "st": {"playable": true}},
		{"id": "C220", "st": {"playable": true}},
		{"id": "C221", "st": {"playable": true, "tokens": 1}},
		{"id": "C223", "st": {"playable": true}}
	]

	var c_cols := 10
	for i in range(compact_specs.size()):
		var sp: Dictionary = compact_specs[i]
		var cid := String(sp["id"])
		var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
		var pc := PhysicalCardLib.new()
		_canvas_root.add_child(pc)
		pc.set_compact_mode(true)
		pc.setup_card(cdef, sp["st"])
		pc.set_compact_mode(true)
		var col := i % c_cols
		var row := int(i / c_cols)
		pc.position = Vector2(30.0 + float(col) * 187.0, 28.0 + float(row) * 124.0)

	var zoom_ids := ["C103", "C183", "C206", "C207", "C208", "C211", "C215"]
	for zi in range(zoom_ids.size()):
		var zcid := String(zoom_ids[zi])
		var zdef: Dictionary = GameDB.cards_by_id.get(zcid, {})
		var zst := {"playable": true, "req_met": true}
		if zcid == "C215":
			zst["tokens"] = 2
			zst["can_redeem"] = true
			zst["player_context"] = {"token_redeem_bonus": 1}
		elif zcid == "C183" or zcid == "C206":
			zst["tokens"] = 2
		var zpc := PhysicalCardLib.new()
		_canvas_root.add_child(zpc)
		zpc.set_compact_mode(false)
		zpc.setup_card(zdef, zst)
		zpc.pivot_offset = Vector2.ZERO
		zpc.scale = Vector2(1.34, 1.34)
		zpc.position = Vector2(32.0 + float(zi) * 268.0, 446.0)


func _process(_delta: float) -> void:
	MatchTelemetry.enabled = false
	if _wait_left > 0:
		_wait_left -= 1
		return

	_step += 1
	match _step:
		1:
			_spawn_grid_standard([
				"C24", "C82", "C42", "C41", "C66", "C176", "C32", "C89",
				"C86", "C97", "C203", "C43", "C54", "C103", "C104", "C143",
				"C170", "C180", "C183", "C188", "C189", "C194", "C195", "C197"
			], {
				"C54": {"tokens": 2},
				"C183": {"tokens": 2}
			})
			_wait_left = 6
		2:
			_capture_png("01_standard_reworked_cards_v243.png")
			_spawn_grid_standard([
				"C200", "C201", "C205", "C206", "C207", "C208", "C209", "C210",
				"C211", "C212", "C213", "C214", "C215", "C216", "C217", "C218",
				"C219", "C220", "C221", "C222", "C223", "C53", "C152", "C44"
			], {
				"C206": {"tokens": 2},
				"C209": {"tokens": 1},
				"C215": {"tokens": 2, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}},
				"C217": {"tokens": 1},
				"C221": {"tokens": 1},
				"C53": {"tokens": 2, "can_redeem": true, "player_context": {"token_redeem_bonus": 1}}
			})
			_wait_left = 6
		3:
			_capture_png("02_standard_new_cards_v243.png")
			_spawn_sheet_3_compact_and_zoomed()
			_wait_left = 6
		4:
			_capture_png("03_compact_blues_and_zoomed_v243.png")
			SaveManager.flush_pending_writes()
			_cleanup_temp_dir(_tmp_save_dir)
			print("[PASS] 全部 3 张 1920x1080 卡面验收大图（覆盖 45+ 张标准卡态与 28 张紧凑蓝卡态）已输出至: " + _out_dir)
			get_tree().quit(0)


func _capture_png(file_name: String) -> void:
	var tex: ViewportTexture = _sub_vp.get_texture()
	if tex == null:
		push_error("Viewport texture is null for " + file_name)
		return
	var img := tex.get_image()
	if img == null:
		push_error("Viewport image is null for " + file_name)
		return
	var full_p := _out_dir.path_join(file_name)
	var err := img.save_png(full_p)
	if err != OK:
		push_error("Failed saving PNG: " + full_p)
	else:
		print("[SHOT] " + full_p + " (%dx%d)" % [img.get_width(), img.get_height()])


func _cleanup_temp_dir(abs_dir: String) -> void:
	if abs_dir.is_empty() or not DirAccess.dir_exists_absolute(abs_dir):
		return
	var da := DirAccess.open(abs_dir)
	if da != null:
		da.list_dir_begin()
		var fn := da.get_next()
		while not fn.is_empty():
			if fn != "." and fn != "..":
				var child := abs_dir.path_join(fn)
				if da.current_is_dir():
					_cleanup_temp_dir(child)
				else:
					DirAccess.remove_absolute(child)
			fn = da.get_next()
		da.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
