class_name CaseArchiveOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1.1 病历档案室（存档 · 读档 · 每日回溯 · 结案复盘 · 存档码互通）

signal closed()
signal load_record_requested(record_key: String)
signal replay_history_requested(record_key: String)
signal saved_notice(message: String)

var active_tab: String = "manual"
var page_index: int = 0
var can_save_current: bool = false
var current_match_id: String = ""
var current_engine: WhiteRoomEngine = null
var current_ui_ctx: Dictionary = {}

var _records: Array[Dictionary] = []
var _tab_rects: Dictionary = {}
var _top_btn_rects: Dictionary = {}
var _row_btn_rects: Array[Dictionary] = []
var _prev_rect: Rect2 = Rect2()
var _next_rect: Rect2 = Rect2()
var _close_rect: Rect2 = Rect2()
var _hover_id: String = ""
var _status_msg: String = ""
var _status_col: Color = Color("#6EE7B7")
var _confirm_key: String = ""
var _confirm_timer: float = 0.0

# 弹窗输入模式："" | "note" | "import_code"
var _modal_mode: String = ""
var _modal_target_key: String = ""
var _modal_input: LineEdit = null
var _modal_ok_rect: Rect2 = Rect2()
var _modal_cancel_rect: Rect2 = Rect2()
var _modal_paste_rect: Rect2 = Rect2()
var _row_anim_prog: float = 1.0
var _closing: bool = false
var _panel_tween: Tween = null

const PER_PAGE: int = 5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pivot_offset = Vector2(960.0, 540.0)
	z_index = 238
	visible = false

	_modal_input = LineEdit.new()
	_modal_input.visible = false
	_modal_input.position = Vector2(610, 496)
	_modal_input.size = Vector2(700, 46)
	_modal_input.add_theme_font_override("font", GameDB.font_sans)
	_modal_input.add_theme_font_size_override("font_size", 17)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0F141D")
	sb.border_color = Color("#60A5FA")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	_modal_input.add_theme_stylebox_override("normal", sb)
	_modal_input.add_theme_stylebox_override("focus", sb)
	_modal_input.add_theme_color_override("font_color", Color("#F8FAFC"))
	_modal_input.text_submitted.connect(func(_txt: String):
		_submit_modal()
	)
	add_child(_modal_input)


func _process(delta: float) -> void:
	if not visible:
		return
	if _confirm_timer > 0.0:
		_confirm_timer = maxf(0.0, _confirm_timer - delta)
		if _confirm_timer <= 0.0:
			_confirm_key = ""
			queue_redraw()


func open_archive(engine_ref: WhiteRoomEngine, match_id_str: String = "", ui_ctx: Dictionary = {}, default_tab: String = "") -> void:
	_closing = false
	current_engine = engine_ref
	current_match_id = match_id_str
	current_ui_ctx = ui_ctx.duplicate(true)
	var ph := engine_ref.get_phase() if engine_ref != null else "deck_box"
	can_save_current = engine_ref != null and ph != "deck_box" and ph != "game_over"
	if not default_tab.is_empty():
		active_tab = default_tab
	page_index = 0
	_confirm_key = ""
	_status_msg = ""
	_close_modal()
	visible = true
	pivot_offset = (size if size.x > 400.0 else Vector2(1920.0, 1080.0)) * 0.5
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		scale = Vector2.ONE
		modulate = Color.WHITE
		_row_anim_prog = 1.0
	else:
		scale = Vector2(0.96, 0.96)
		modulate = Color(1, 1, 1, 0.0)
		_row_anim_prog = 0.0
		_panel_tween = create_tween()
		_panel_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_panel_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.16)
		_panel_tween.parallel().tween_method(func(v: float):
			_row_anim_prog = v
			queue_redraw()
		, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	refresh_records()


func close_archive() -> void:
	if not visible or _closing:
		return
	_closing = true
	_close_modal()
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		visible = false
		_closing = false
		closed.emit()
		return
	_panel_tween = create_tween()
	_panel_tween.tween_property(self, "scale", Vector2(0.96, 0.96), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_panel_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.13)
	_panel_tween.tween_callback(func():
		visible = false
		_closing = false
		scale = Vector2.ONE
		modulate = Color.WHITE
		closed.emit()
	)


func refresh_records() -> void:
	_records.clear()
	match active_tab:
		"manual":
			_records = SaveManager.list_active_and_manual_slots()
		"morning":
			_records = SaveManager.list_morning_nodes()
		"history":
			_records = SaveManager.list_history_cases()
	var max_p := maxi(0, (_records.size() - 1) / PER_PAGE)
	page_index = clampi(page_index, 0, max_p)
	queue_redraw()


func _set_status(msg: String, ok: bool = true) -> void:
	_status_msg = msg
	_status_col = Color("#6EE7B7") if ok else Color("#FDA4AF")
	queue_redraw()


func _open_modal(mode: String, target_key: String, initial_text: String, placeholder: String) -> void:
	_modal_mode = mode
	_modal_target_key = target_key
	_modal_input.max_length = 28 if mode == "note" else 0
	_modal_input.placeholder_text = placeholder
	_modal_input.text = initial_text
	_modal_input.visible = true
	_modal_input.grab_focus()
	_modal_input.caret_column = _modal_input.text.length()
	queue_redraw()


func _close_modal() -> void:
	_modal_mode = ""
	_modal_target_key = ""
	if _modal_input != null:
		_modal_input.visible = false
	queue_redraw()


func _submit_modal() -> void:
	if _modal_mode == "note":
		var txt := _modal_input.text.strip_edges()
		if SaveManager.update_record_note(_modal_target_key, txt):
			Sfx.play_button()
			_set_status("已更新病历备注", true)
		else:
			Sfx.play_error()
			_set_status("更新备注失败", false)
		_close_modal()
		refresh_records()
	elif _modal_mode == "import_code":
		var code := _modal_input.text.strip_edges()
		if code.is_empty():
			Sfx.play_error()
			_set_status("请先粘贴 WR21. 开头的存档码", false)
			return
		var dec := SaveManager.import_save_code(code)
		if not bool(dec.get("ok", false)):
			Sfx.play_error()
			_set_status(String(dec.get("reason", "存档码无效")), false)
			return
		var target_slot := _find_best_import_slot()
		var saved := SaveManager.save_decoded_bundle_to_slot(target_slot, dec, "导入存档码")
		if bool(saved.get("ok", false)):
			Sfx.play_stamp()
			active_tab = "manual"
			_close_modal()
			refresh_records()
			_set_status("存档码已导入手动病历 %02d" % target_slot, true)
			saved_notice.emit("已导入至手动病历 %02d" % target_slot)
		else:
			Sfx.play_error()
			_set_status(String(saved.get("reason", "导入失败")), false)


func _find_best_import_slot() -> int:
	var slots := SaveManager.list_active_and_manual_slots()
	for it in slots:
		var rk := String(it.get("record_key", ""))
		if rk.begins_with("manual_") and bool(it.get("is_empty", false)):
			return int(it.get("slot_index", 8))
	return 8


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Sfx.play_button()
		if not _modal_mode.is_empty():
			_close_modal()
		else:
			close_archive()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := _hit_test(mpos)
		if h != _hover_id:
			_hover_id = h
			queue_redraw()
		return

	if event is InputEventMouseButton and event.pressed:
		if not _modal_mode.is_empty():
			if event.button_index == MOUSE_BUTTON_LEFT:
				var mp: Vector2 = event.position
				if _modal_ok_rect.has_point(mp):
					_submit_modal()
				elif _modal_cancel_rect.has_point(mp):
					Sfx.play_button()
					_close_modal()
				elif _modal_mode == "import_code" and _modal_paste_rect.has_point(mp):
					Sfx.play_button()
					_modal_input.text = DisplayServer.clipboard_get().strip_edges()
			return

		var max_p := maxi(0, (_records.size() - 1) / PER_PAGE)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and page_index < max_p:
			page_index += 1
			queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and page_index > 0:
			page_index -= 1
			queue_redraw()
			return

		if event.button_index == MOUSE_BUTTON_RIGHT:
			Sfx.play_button()
			close_archive()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position
		var box := Rect2(140, 56, 1640, 968)
		if _close_rect.has_point(mpos) or not box.has_point(mpos):
			Sfx.play_button()
			close_archive()
			return

		if _prev_rect.has_point(mpos) and page_index > 0:
			Sfx.play_button()
			page_index -= 1
			queue_redraw()
			return
		if _next_rect.has_point(mpos) and page_index < max_p:
			Sfx.play_button()
			page_index += 1
			queue_redraw()
			return

		for tk in _tab_rects.keys():
			if _tab_rects[tk].has_point(mpos):
				Sfx.play_button()
				active_tab = String(tk)
				page_index = 0
				_confirm_key = ""
				refresh_records()
				return

		for bk in _top_btn_rects.keys():
			if _top_btn_rects[bk].has_point(mpos):
				_handle_top_button(String(bk))
				return

		for rb in _row_btn_rects:
			var r: Rect2 = rb["rect"]
			if r.has_point(mpos):
				_handle_row_action(String(rb["action"]), rb["record"] as Dictionary)
				return


func _hit_test(mpos: Vector2) -> String:
	if not _modal_mode.is_empty():
		if _modal_ok_rect.has_point(mpos):
			return "m_ok"
		if _modal_cancel_rect.has_point(mpos):
			return "m_cancel"
		if _modal_mode == "import_code" and _modal_paste_rect.has_point(mpos):
			return "m_paste"
		return ""
	if _close_rect.has_point(mpos):
		return "close"
	if _prev_rect.has_point(mpos):
		return "prev"
	if _next_rect.has_point(mpos):
		return "next"
	for tk in _tab_rects.keys():
		if _tab_rects[tk].has_point(mpos):
			return "tab:" + String(tk)
	for bk in _top_btn_rects.keys():
		if _top_btn_rects[bk].has_point(mpos):
			return "top:" + String(bk)
	for rb in _row_btn_rects:
		if (rb["rect"] as Rect2).has_point(mpos):
			return String(rb["id"])
	return ""


func _handle_top_button(btn_key: String) -> void:
	match btn_key:
		"quicksave_now":
			if not can_save_current or current_engine == null:
				Sfx.play_error()
				_set_status("当前不在对局中，无法保存", false)
				return
			var res := SaveManager.save_quicksave(current_match_id, current_engine, current_ui_ctx)
			if bool(res.get("ok", false)):
				Sfx.play_stamp()
				active_tab = "manual"
				refresh_records()
				_set_status("已写入快速病历（按 F9 可随时快速读取）", true)
				saved_notice.emit("已保存快速病历")
			else:
				Sfx.play_error()
				_set_status(String(res.get("reason", "保存失败")), false)
		"export_current":
			if not can_save_current or current_engine == null:
				Sfx.play_error()
				_set_status("当前无进行中对局，可在下方单条病历点【复制码】", false)
				return
			var code := SaveManager.export_engine_save_code(current_match_id, current_engine, current_ui_ctx, "当前对局导出")
			DisplayServer.clipboard_set(code)
			Sfx.play_button()
			_set_status("当前对局存档码已复制到剪贴板", true)
		"import_code":
			Sfx.play_button()
			var clip := DisplayServer.clipboard_get().strip_edges()
			var init_txt := clip if clip.begins_with("WR21.") else ""
			_open_modal("import_code", "", init_txt, "粘贴 WR21. 开头的存档码")


func _handle_row_action(act: String, rec: Dictionary) -> void:
	var rkey := String(rec.get("record_key", ""))
	var is_empty := bool(rec.get("is_empty", false))
	var meta: Dictionary = rec.get("meta", {})

	match act:
		"load":
			if is_empty:
				Sfx.play_error()
				return
			Sfx.play_stamp()
			load_record_requested.emit(rkey)
		"replay":
			Sfx.play_button()
			replay_history_requested.emit(rkey)
		"save":
			if not can_save_current or current_engine == null:
				Sfx.play_error()
				_set_status("当前不在进行中对局，无法写入该槽位", false)
				return
			if not is_empty and _confirm_key != ("save:" + rkey):
				Sfx.play_button()
				_confirm_key = "save:" + rkey
				_confirm_timer = 3.2
				_set_status("再次点击【确认覆盖】以覆盖该槽位", true)
				return
			_confirm_key = ""
			var ok_res: Dictionary = {}
			if rkey == "quicksave":
				ok_res = SaveManager.save_quicksave(current_match_id, current_engine, current_ui_ctx)
			elif rkey.begins_with("manual_"):
				var idx := int(rec.get("slot_index", int(rkey.substr(7))))
				var prev_note := String(meta.get("note", ""))
				var note_use := prev_note if not prev_note.is_empty() else ("第 %d 天手动记录" % int(current_engine.state.get("day", 1)))
				ok_res = SaveManager.save_manual_slot(idx, note_use, current_match_id, current_engine, current_ui_ctx)
			if bool(ok_res.get("ok", false)):
				Sfx.play_stamp()
				refresh_records()
				_set_status("已保存至 %s" % String(rec.get("slot_title", rkey)), true)
				saved_notice.emit("已保存至 %s" % String(rec.get("slot_title", rkey)))
			else:
				Sfx.play_error()
				_set_status(String(ok_res.get("reason", "保存失败")), false)
		"note":
			if is_empty:
				return
			Sfx.play_button()
			_open_modal("note", rkey, String(meta.get("note", "")), "输入简短备注（最多 28 字）")
		"code":
			if is_empty:
				return
			var exp_res := SaveManager.export_record_save_code(rkey)
			if bool(exp_res.get("ok", false)):
				DisplayServer.clipboard_set(String(exp_res["code"]))
				Sfx.play_button()
				_set_status("已复制 %s 的存档码至剪贴板" % String(rec.get("slot_title", "病历")), true)
			else:
				Sfx.play_error()
				_set_status("导出存档码失败", false)
		"pin":
			if is_empty:
				return
			var pin_res := SaveManager.toggle_record_pin(rkey)
			if bool(pin_res.get("ok", false)):
				Sfx.play_button()
				refresh_records()
				_set_status("已锁定保护该病历" if bool(pin_res.get("pinned", false)) else "已解除病历锁定", true)
		"delete":
			if is_empty:
				return
			if bool(meta.get("pinned", false)):
				Sfx.play_error()
				_set_status("该病历已星标锁定，请先点击 ★ 解锁", false)
				return
			if _confirm_key != ("del:" + rkey):
				Sfx.play_button()
				_confirm_key = "del:" + rkey
				_confirm_timer = 3.2
				_set_status("再次点击【确认删除】永久移除该记录", false)
				return
			_confirm_key = ""
			var del_res := SaveManager.delete_record(rkey)
			if bool(del_res.get("ok", false)):
				Sfx.play_button()
				refresh_records()
				_set_status("已删除记录", true)
			else:
				Sfx.play_error()
				_set_status(String(del_res.get("reason", "删除失败")), false)


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_tab_rects.clear()
	_top_btn_rects.clear()
	_row_btn_rects.clear()
	_prev_rect = Rect2()
	_next_rect = Rect2()

	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.08, 0.84), true)
	var box := Rect2(140, 56, 1640, 968)
	GameDB.draw_panel_pod(self, box, Color("#141923", 0.98), Color("#60A5FA"), 18, 28, 0.48, 2)

	var head := Rect2(box.position.x, box.position.y, box.size.x, 76)
	GameDB.draw_panel_pod(self, head, Color("#0D1118"), Color("#293446"), 16, 0, 0.0, 1)
	draw_line(Vector2(box.position.x + 16, head.end.y), Vector2(box.end.x - 16, head.end.y), Color("#3B82F6"), 2.0)

	draw_string(GameDB.font_bold, Vector2(box.position.x + 30, box.position.y + 48), "病历档案", HORIZONTAL_ALIGNMENT_LEFT, 200, 25, Color("#F8FAFC"))

	var tabs := [
		{"k": "manual", "l": "手动与自动"},
		{"k": "morning", "l": "每日清晨"},
		{"k": "history", "l": "结案记录"}
	]
	var tx := box.position.x + 196.0
	for tb in tabs:
		var tk := String(tb["k"])
		var tl := String(tb["l"])
		var tw := 148.0
		var tr := Rect2(tx, box.position.y + 18, tw, 40)
		_tab_rects[tk] = tr
		var sel := active_tab == tk
		var hov := _hover_id == ("tab:" + tk)
		GameDB.draw_pill(self, tr, Color("#286684") if sel else (Color("#232D3F") if hov else Color("#181E2A")), Color("#93C5FD") if sel else Color("#3B475C"), 2 if sel else 1, 10)
		draw_string(GameDB.font_bold, Vector2(tr.position.x, tr.position.y + 26), tl, HORIZONTAL_ALIGNMENT_CENTER, tw, 15, Color("#FFFFFF") if sel else Color("#CBD5E1"))
		tx += tw + 10.0

	var top_btns := [
		{"k": "import_code", "l": "导入存档码", "w": 124.0, "en": true},
		{"k": "export_current", "l": "复制当前码", "w": 124.0, "en": can_save_current},
		{"k": "quicksave_now", "l": "快速保存 F5", "w": 136.0, "en": can_save_current}
	]
	var bx := box.end.x - 126.0
	_close_rect = Rect2(box.end.x - 108, box.position.y + 18, 82, 40)
	GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#242C3B"), Color("#93C5FD"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 82, 15, Color("#FFFFFF"))

	bx = _close_rect.position.x - 12.0
	for tb2 in top_btns:
		var bw := float(tb2["w"])
		bx -= bw
		var bk := String(tb2["k"])
		var en := bool(tb2["en"])
		var br := Rect2(bx, box.position.y + 18, bw, 40)
		_top_btn_rects[bk] = br
		var hov2 := en and _hover_id == ("top:" + bk)
		var fill := (Color("#1F7A5C") if bk == "quicksave_now" else Color("#233044")) if en else Color("#161B24")
		if hov2:
			fill = fill.lightened(0.14)
		GameDB.draw_pill(self, br, fill, Color("#6EE7B7") if (en and bk == "quicksave_now") else (Color("#60A5FA") if hov2 else Color("#334155")), 1, 10)
		draw_string(GameDB.font_bold, Vector2(br.position.x, br.position.y + 26), String(tb2["l"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color("#FFFFFF") if en else Color("#475569"))
		bx -= 10.0

	if not _status_msg.is_empty():
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32, head.end.y + 30), _status_msg, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 64, 15, _status_col)
	else:
		var hint := "支持 F5 快速保存、F9 快速读取。读取任意档案前会自动备份当前进度。"
		if active_tab == "morning":
			hint = "每天清晨自动留存起点，随时可回退到任意一天的早晨重新规划。"
		elif active_tab == "history":
			hint = "所有已结束的对局自动归档于此，点击【复盘】可完整查看得分、牌面与版图。"
		draw_string(GameDB.font_sans, Vector2(box.position.x + 32, head.end.y + 30), hint, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 64, 14, Color("#94A3B8"))

	if _records.is_empty():
		draw_string(GameDB.font_bold, Vector2(box.position.x, box.get_center().y), "暂无记录", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 20, Color("#64748B"))
	else:
		var start_i := page_index * PER_PAGE
		var end_i := mini(_records.size(), start_i + PER_PAGE)
		var ry := head.end.y + 46.0 + (1.0 - _row_anim_prog) * 18.0
		var rh := 146.0
		for idx in range(start_i, end_i):
			var rec: Dictionary = _records[idx]
			_draw_record_row(Rect2(box.position.x + 28, ry, box.size.x - 56, rh), rec, idx)
			ry += rh + 12.0

	var max_p := maxi(0, (_records.size() - 1) / PER_PAGE)
	if max_p > 0:
		var ny := box.end.y - 50.0
		_prev_rect = Rect2(w * 0.5 - 156, ny, 96, 34)
		_next_rect = Rect2(w * 0.5 + 60, ny, 96, 34)
		GameDB.draw_pill(self, _prev_rect, Color("#286684") if page_index > 0 else Color("#1C222E"), Color("#60A5FA") if page_index > 0 else Color("#334155"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x, _prev_rect.position.y + 23), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#FFFFFF") if page_index > 0 else Color("#64748B"))
		draw_string(GameDB.font_num, Vector2(w * 0.5 - 48, ny + 24), "%d / %d" % [page_index + 1, max_p + 1], HORIZONTAL_ALIGNMENT_CENTER, 96, 15, Color("#E2E8F0"))
		GameDB.draw_pill(self, _next_rect, Color("#286684") if page_index < max_p else Color("#1C222E"), Color("#60A5FA") if page_index < max_p else Color("#334155"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 23), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#FFFFFF") if page_index < max_p else Color("#64748B"))

	if not _modal_mode.is_empty():
		_draw_modal_overlay(w, h)


func _draw_record_row(r: Rect2, rec: Dictionary, idx: int) -> void:
	var rkey := String(rec.get("record_key", ""))
	var is_empty := bool(rec.get("is_empty", false))
	var is_hist := bool(rec.get("is_history", false))
	var meta: Dictionary = rec.get("meta", {})
	var pinned := bool(meta.get("pinned", false))

	var bg := Color("#1B2230", 0.96) if not is_empty else Color("#131822", 0.82)
	var bd := Color("#FBBF24") if pinned else (Color("#475569") if not is_empty else Color("#283142"))
	GameDB.draw_panel_pod(self, r, bg, bd, 14, 8 if not is_empty else 0, 0.22, 2 if pinned else 1)

	var port_box := Rect2(r.position.x + 18, r.position.y + 18, 110, 110)
	GameDB.draw_pill(self, port_box, Color("#0E131B"), Color("#3B475C"), 1, 12)

	if is_empty:
		draw_string(GameDB.font_bold, Vector2(port_box.position.x, port_box.get_center().y + 7), "空槽", HORIZONTAL_ALIGNMENT_CENTER, port_box.size.x, 18, Color("#475569"))
		draw_string(GameDB.font_bold, Vector2(r.position.x + 148, r.position.y + 58), String(rec.get("slot_title", "手动病历")), HORIZONTAL_ALIGNMENT_LEFT, 360, 21, Color("#94A3B8"))
		draw_string(GameDB.font_sans, Vector2(r.position.x + 148, r.position.y + 92), "尚无记录" if not can_save_current else "点击右侧【保存】将当前进度写入此槽位", HORIZONTAL_ALIGNMENT_LEFT, 540, 15, Color("#64748B"))
		if can_save_current and bool(rec.get("can_overwrite", false)):
			var s_rect := Rect2(r.end.x - 134, r.get_center().y - 21, 112, 42)
			var sid := "row:%d:save" % idx
			_row_btn_rects.append({"id": sid, "action": "save", "rect": s_rect, "record": rec})
			var shov := _hover_id == sid
			GameDB.draw_pill(self, s_rect, Color("#1F7A5C").lightened(0.12 if shov else 0.0), Color("#6EE7B7"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(s_rect.position.x, s_rect.position.y + 27), "保存", HORIZONTAL_ALIGNMENT_CENTER, 112, 16, Color("#FFFFFF"))
		return

	var prim_role := String(meta.get("primary_role_id", "R01"))
	var ptex := GameDB.get_role_portrait(prim_role)
	if ptex != null:
		draw_texture_rect(ptex, Rect2(port_box.position + Vector2(4, 4), Vector2(102, 102)), false)

	var rdef: Dictionary = GameDB.roles_by_id.get(prim_role, {})
	var rname := String(rdef.get("name", meta.get("player_name", "病患")))
	var raw_m := String(meta.get("mode", "solo"))
	var mode_txt := ("联机对战" + (" · 双角色" if bool(meta.get("dual_role", false)) else "")) if raw_m.begins_with("pvp") else SaveManager.format_mode_short(raw_m, bool(meta.get("dual_role", false)))
	var day_num := int(meta.get("day", 1))
	var ph_txt := SaveManager.format_phase_short(String(meta.get("phase", "day_action")))
	var title_line := "%s  ·  %s  ·  第 %d 天（%s）" % [String(rec.get("slot_title", "病历")), rname, day_num, ph_txt]
	draw_string(GameDB.font_bold, Vector2(r.position.x + 146, r.position.y + 42), title_line, HORIZONTAL_ALIGNMENT_LEFT, 820, 20, Color("#F8FAFC"))

	var trks: Dictionary = meta.get("tracks", {})
	var res: Dictionary = meta.get("resources", {})
	var score_v := int(meta.get("karma_score", 20))
	var detail_line := "%s  ·  %d 分  ·  路线 %d/12  权限 %d/7  混乱 %d/9  ·  体力 %d  理智 %d  羁绊 %d" % [
		mode_txt,
		score_v,
		int(trks.get("route", 0)),
		int(trks.get("authority", 0)),
		int(trks.get("chaos", 0)),
		int(res.get("stamina", 0)),
		int(meta.get("sanity", 70)),
		int(meta.get("bond", 25))
	]
	draw_string(GameDB.font_sans, Vector2(r.position.x + 146, r.position.y + 76), detail_line, HORIZONTAL_ALIGNMENT_LEFT, 900, 15, Color("#CBD5E1"))

	var note_s := String(meta.get("note", ""))
	var time_s := String(meta.get("saved_at_text", ""))
	var foot_line := ("备注：%s    ·    %s" % [note_s if not note_s.is_empty() else "无", time_s])
	draw_string(GameDB.font_sans, Vector2(r.position.x + 146, r.position.y + 110), foot_line, HORIZONTAL_ALIGNMENT_LEFT, 860, 14, Color("#93C5FD") if not note_s.is_empty() else Color("#94A3B8"))

	var btns: Array[Dictionary] = []
	if bool(rec.get("can_delete", false)):
		var del_confirm := _confirm_key == ("del:" + rkey)
		btns.append({"a": "delete", "l": "确认删除" if del_confirm else "删除", "w": 88.0 if del_confirm else 68.0, "c": Color("#BE123C") if del_confirm else Color("#2A1F28"), "bd": Color("#FDA4AF")})
	btns.append({"a": "pin", "l": "★" if pinned else "☆", "w": 46.0, "c": Color("#B45309") if pinned else Color("#222B3A"), "bd": Color("#FDE68A") if pinned else Color("#475569")})
	btns.append({"a": "code", "l": "复制码", "w": 78.0, "c": Color("#222B3A"), "bd": Color("#475569")})
	btns.append({"a": "note", "l": "备注", "w": 68.0, "c": Color("#222B3A"), "bd": Color("#475569")})
	if can_save_current and bool(rec.get("can_overwrite", false)):
		var sv_confirm := _confirm_key == ("save:" + rkey)
		btns.append({"a": "save", "l": "确认覆盖" if sv_confirm else "覆盖", "w": 92.0 if sv_confirm else 72.0, "c": Color("#D97706") if sv_confirm else Color("#1E3A5F"), "bd": Color("#FDE68A") if sv_confirm else Color("#60A5FA")})
	if is_hist:
		btns.append({"a": "replay", "l": "复盘", "w": 96.0, "c": Color("#1F7A5C"), "bd": Color("#6EE7B7")})
	else:
		btns.append({"a": "load", "l": "读取", "w": 96.0, "c": Color("#286684"), "bd": Color("#93C5FD")})

	var rx := r.end.x - 20.0
	var by := r.get_center().y - 20.0
	for b in btns:
		var bw := float(b["w"])
		rx -= bw
		var brect := Rect2(rx, by, bw, 40.0)
		var bid := "row:%d:%s" % [idx, String(b["a"])]
		_row_btn_rects.append({"id": bid, "action": String(b["a"]), "rect": brect, "record": rec})
		var bhov := _hover_id == bid
		var bcol: Color = b["c"]
		if bhov:
			bcol = bcol.lightened(0.15)
		GameDB.draw_pill(self, brect, bcol, b["bd"] as Color, 1, 10)
		draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 26), String(b["l"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color("#FFFFFF"))
		rx -= 8.0


func _draw_modal_overlay(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.03, 0.06, 0.76), true)
	var mbox := Rect2(570, 410, 780, 236)
	GameDB.draw_panel_pod(self, mbox, Color("#161D29"), Color("#60A5FA"), 16, 24, 0.50, 2)
	var mtitle := "修改病历备注" if _modal_mode == "note" else "导入 WR21. 病历存档码"
	draw_string(GameDB.font_bold, Vector2(mbox.position.x + 32, mbox.position.y + 52), mtitle, HORIZONTAL_ALIGNMENT_LEFT, 480, 22, Color("#F8FAFC"))

	if _modal_mode == "import_code":
		_modal_paste_rect = Rect2(mbox.end.x - 156, mbox.position.y + 22, 124, 36)
		GameDB.draw_pill(self, _modal_paste_rect, Color("#286684") if _hover_id == "m_paste" else Color("#222C3D"), Color("#93C5FD"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(_modal_paste_rect.position.x, _modal_paste_rect.position.y + 24), "从剪贴板粘贴", HORIZONTAL_ALIGNMENT_CENTER, 124, 13, Color("#FFFFFF"))
	else:
		_modal_paste_rect = Rect2()

	_modal_cancel_rect = Rect2(mbox.end.x - 252, mbox.end.y - 62, 102, 42)
	_modal_ok_rect = Rect2(mbox.end.x - 136, mbox.end.y - 62, 104, 42)
	GameDB.draw_pill(self, _modal_cancel_rect, Color("#2D3748") if _hover_id == "m_cancel" else Color("#1F2633"), Color("#64748B"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_modal_cancel_rect.position.x, _modal_cancel_rect.position.y + 27), "取消", HORIZONTAL_ALIGNMENT_CENTER, 102, 15, Color("#E2E8F0"))
	GameDB.draw_pill(self, _modal_ok_rect, Color("#1F7A5C").lightened(0.12 if _hover_id == "m_ok" else 0.0), Color("#6EE7B7"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_modal_ok_rect.position.x, _modal_ok_rect.position.y + 27), "确定", HORIZONTAL_ALIGNMENT_CENTER, 104, 15, Color("#FFFFFF"))
