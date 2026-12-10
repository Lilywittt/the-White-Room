class_name DeckBoxView
extends Control

## 《白屋 · 逃离圣心医院》v2.2.0 圣心走廊主画面、牌池配置与联机对战房间面板
## 1. 去墨绿纯石墨暗调渐晕、暖银微尘光影与弹性过渡动画
## 2. 模式选择：单人模式 / 人机对战 / 联机对战（内置创建房间与加入房间直连大厅）

signal start_match_requested(mode: String, selected_chapters: Array, dual_role: bool)
signal start_tutorial_requested()
signal open_story_mode_requested()
signal continue_match_requested()
signal open_archive_requested()
signal open_codex_requested()
signal open_guide_requested()
signal toggle_fullscreen_requested()
signal host_online_requested(port: int, selected_chapters: Array, dual_role: bool)
signal join_online_requested(address: String)
signal cancel_online_requested()
signal launch_online_match_requested()

const TUTORIAL_DONE_PATH := "user://whiteroom_tutorial_v23.cfg"
const FIRST_ENTER_PROMPT_PATH := "user://whiteroom_first_enter_v23.cfg"
const AI_DIFF_PREF_PATH := "user://whiteroom_ai_diff.cfg"

var selected_mode: String = "solo"
var ai_difficulty: String = "master"
var dual_role_mode: bool = false
var show_story_mode_entry: bool = false
var active_preset: String = "s1_standard"
var enabled_chapters: Dictionary = {}

var _stage: String = "root"
var _custom_modal_open: bool = false
var _online_modal_open: bool = false
var _first_prompt_open: bool = false
var _online_tab: String = "host"
var _online_state: Dictionary = {
	"active": false,
	"is_host": true,
	"address": "127.0.0.1:27410",
	"status": "",
	"peer_connected": false
}

var _stage_blend: float = 0.0
var _custom_anim: float = 0.0
var _online_anim: float = 0.0
var _first_prompt_anim: float = 0.0
var _first_prompt_guard_t: float = 0.0
var _copy_flash: float = 0.0

var _port_input: LineEdit = null
var _join_addr_input: LineEdit = null

var _root_btn_rects: Dictionary = {}
var _mode_card_rects: Dictionary = {}
var _ai_diff_rects: Dictionary = {}
var _win_mode_rect: Rect2 = Rect2()
var _back_rect: Rect2 = Rect2()
var _custom_btn_rect: Rect2 = Rect2()
var _mode_tut_rect: Rect2 = Rect2()

var _first_prompt_box_rect: Rect2 = Rect2()
var _first_skip_rect: Rect2 = Rect2()
var _first_tut_rect: Rect2 = Rect2()

var _modal_box_rect: Rect2 = Rect2()
var _modal_close_rect: Rect2 = Rect2()
var _dual_toggle_rect: Rect2 = Rect2()
var _preset_rects: Dictionary = {}
var _chap_rects: Dictionary = {}

var _online_box_rect: Rect2 = Rect2()
var _online_close_rect: Rect2 = Rect2()
var _online_tab_rects: Dictionary = {}
var _online_btn_rects: Dictionary = {}

var _hover_id: String = ""
var _anim_t: float = 0.0
var _hover_lifts: Dictionary = {}
var _dust_motes: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_ai_diff_pref()
	_apply_preset("s1_standard")
	_init_dust_motes()
	_init_online_inputs()


func _load_ai_diff_pref() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(AI_DIFF_PREF_PATH) == OK:
		if cfg.has_section_key("ai", "difficulty_v244"):
			var saved := String(cfg.get_value("ai", "difficulty_v244", "master"))
			ai_difficulty = "master" if saved == "master" else ("hard" if saved == "hard" else "normal")
		else:
			ai_difficulty = "master"


func _save_ai_diff_pref() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ai", "difficulty_v244", ai_difficulty)
	cfg.save(AI_DIFF_PREF_PATH)


func _init_online_inputs() -> void:
	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color("#0E131C")
	sb_norm.border_color = Color("#475569")
	sb_norm.set_border_width_all(2)
	sb_norm.set_corner_radius_all(10)
	sb_norm.content_margin_left = 14
	sb_norm.content_margin_right = 14

	var sb_focus := StyleBoxFlat.new()
	sb_focus.bg_color = Color("#0E131C")
	sb_focus.border_color = Color("#60A5FA")
	sb_focus.set_border_width_all(2)
	sb_focus.set_corner_radius_all(10)
	sb_focus.content_margin_left = 14
	sb_focus.content_margin_right = 14

	_port_input = LineEdit.new()
	_port_input.visible = false
	_port_input.text = "27410"
	_port_input.max_length = 6
	_port_input.placeholder_text = "27410"
	_port_input.add_theme_font_override("font", GameDB.font_num)
	_port_input.add_theme_font_size_override("font_size", 18)
	_port_input.add_theme_stylebox_override("normal", sb_norm)
	_port_input.add_theme_stylebox_override("focus", sb_focus)
	_port_input.add_theme_color_override("font_color", Color("#F8FAFC"))
	_port_input.text_submitted.connect(func(_t: String): _trigger_host_room())
	add_child(_port_input)

	_join_addr_input = LineEdit.new()
	_join_addr_input.visible = false
	_join_addr_input.placeholder_text = "输入房主地址，如 127.0.0.1:27410"
	_join_addr_input.add_theme_font_override("font", GameDB.font_sans)
	_join_addr_input.add_theme_font_size_override("font_size", 17)
	_join_addr_input.add_theme_stylebox_override("normal", sb_norm)
	_join_addr_input.add_theme_stylebox_override("focus", sb_focus)
	_join_addr_input.add_theme_color_override("font_color", Color("#F8FAFC"))
	_join_addr_input.text_submitted.connect(func(_t: String): _trigger_join_room())
	add_child(_join_addr_input)


func has_completed_tutorial() -> bool:
	return FileAccess.file_exists(TUTORIAL_DONE_PATH)


func has_seen_first_enter_prompt() -> bool:
	return FileAccess.file_exists(FIRST_ENTER_PROMPT_PATH)


func mark_first_enter_prompt_seen() -> void:
	var f := FileAccess.open(FIRST_ENTER_PROMPT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("seen=1\n")
		f.close()


func _open_first_enter_prompt() -> void:
	_first_prompt_open = true
	_first_prompt_anim = 1.0 if DisplayServer.get_name() == "headless" else 0.0
	_first_prompt_guard_t = 0.0 if DisplayServer.get_name() == "headless" else 0.35
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	var x := (w - 448.0) * 0.5
	var y := (h - 164.0) * 0.5
	_first_prompt_box_rect = Rect2(x, y, 448.0, 164.0)
	_first_skip_rect = Rect2(x + 144.0, y + 108.0, 116.0, 36.0)
	_first_tut_rect = Rect2(x + 270.0, y + 108.0, 154.0, 36.0)


func reset_to_root() -> void:
	_stage = "root"
	_custom_modal_open = false
	_online_modal_open = false
	_first_prompt_open = false
	_stage_blend = 0.0
	_custom_anim = 0.0
	_online_anim = 0.0
	_first_prompt_anim = 0.0
	_first_prompt_guard_t = 0.0
	_hover_id = ""
	_sync_online_input_visibility()
	queue_redraw()


func set_online_lobby_state(state_dict: Dictionary) -> void:
	for k in state_dict.keys():
		_online_state[k] = state_dict[k]
	if bool(_online_state.get("active", false)):
		_online_tab = "host" if bool(_online_state.get("is_host", true)) else "join"
	_sync_online_input_visibility()
	queue_redraw()


func _sync_online_input_visibility() -> void:
	if _port_input == null or _join_addr_input == null:
		return
	if not _online_modal_open or not visible:
		_port_input.visible = false
		_join_addr_input.visible = false
		return
	var is_active := bool(_online_state.get("active", false))
	_port_input.visible = (_online_tab == "host" and not is_active)
	_join_addr_input.visible = (_online_tab == "join")


func _init_dust_motes() -> void:
	_dust_motes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	for _i in range(44):
		_dust_motes.append({
			"x": rng.randf_range(0.0, 1920.0),
			"y": rng.randf_range(0.0, 1080.0),
			"vx": rng.randf_range(-9.0, 11.0),
			"vy": rng.randf_range(-18.0, -5.5),
			"r": rng.randf_range(1.4, 3.6),
			"phase": rng.randf_range(0.0, TAU),
			"alpha": rng.randf_range(0.16, 0.52)
		})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	var target_b := 1.0 if _stage == "mode_select" else 0.0
	_stage_blend = lerpf(_stage_blend, target_b, minf(1.0, delta * 10.5))
	_custom_anim = lerpf(_custom_anim, 1.0 if _custom_modal_open else 0.0, minf(1.0, delta * 14.0))
	_online_anim = lerpf(_online_anim, 1.0 if _online_modal_open else 0.0, minf(1.0, delta * 14.0))
	if _first_prompt_open:
		_first_prompt_anim = minf(1.0, _first_prompt_anim + delta / 0.18)
	elif _first_prompt_anim > 0.0:
		_first_prompt_anim = maxf(0.0, _first_prompt_anim - delta / 0.14)
	if _first_prompt_guard_t > 0.0:
		_first_prompt_guard_t = maxf(0.0, _first_prompt_guard_t - delta)
	if _copy_flash > 0.0:
		_copy_flash = maxf(0.0, _copy_flash - delta)

	for m in _dust_motes:
		var nx := float(m["x"]) + float(m["vx"]) * delta + sin(_anim_t * 0.7 + float(m["phase"])) * 4.0 * delta
		var ny := float(m["y"]) + float(m["vy"]) * delta
		if ny < -12.0:
			ny = 1092.0
		if nx < -12.0:
			nx = 1932.0
		elif nx > 1932.0:
			nx = -12.0
		m["x"] = nx
		m["y"] = ny

	for k in ["continue", "story", "enter", "tutorial", "archive", "codex", "guide", "quit", "solo", "vs_ai", "pvp"]:
		var ks: String = String(k)
		var is_hov: bool = (_hover_id == ks) or (ks == "vs_ai" and _hover_id.begins_with("diff:"))
		var want: float = 1.0 if is_hov else 0.0
		_hover_lifts[ks] = lerpf(float(_hover_lifts.get(ks, 0.0)), want, minf(1.0, delta * 14.0))

	queue_redraw()


func _apply_preset(preset: String) -> void:
	active_preset = preset
	enabled_chapters.clear()
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		var grp := String(ch["group"])
		match preset:
			"base_only":
				enabled_chapters[k] = false
			"s1_standard":
				enabled_chapters[k] = (grp == "season1")
			"full_148":
				enabled_chapters[k] = true
	queue_redraw()


func get_s1_standard_chapter_keys() -> Array:
	var out: Array = []
	for ch in GameDB.memory_chapters:
		if String(ch.get("group", "")) == "season1":
			out.append(String(ch["key"]))
	return out


func get_selected_chapter_keys() -> Array:
	var out: Array = []
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		if bool(enabled_chapters.get(k, false)):
			out.append(k)
	return out


func _count_selected_memory_cards() -> int:
	var sel_set: Dictionary = {}
	for k in get_selected_chapter_keys():
		sel_set[String(k)] = true
	if sel_set.is_empty():
		return 0
	var cnt := 0
	for c in GameDB.cards_list:
		if typeof(c) == TYPE_DICTIONARY and String((c as Dictionary).get("pack", "")) == "memory":
			if sel_set.has(String((c as Dictionary).get("storyEpisode", ""))):
				cnt += 1
	return cnt


func _close_online_modal() -> void:
	if bool(_online_state.get("active", false)):
		_online_state["active"] = false
		_online_state["peer_connected"] = false
		_online_state["status"] = ""
		cancel_online_requested.emit()
	_online_modal_open = false
	_sync_online_input_visibility()
	queue_redraw()


func _trigger_host_room() -> void:
	var port_val := int(_port_input.text.strip_edges()) if _port_input != null else 27410
	if port_val < 1024 or port_val > 65535:
		port_val = 27410
		if _port_input != null:
			_port_input.text = "27410"
	Sfx.play_stamp()
	_online_state["active"] = true
	_online_state["is_host"] = true
	_online_state["address"] = "127.0.0.1:%d" % port_val
	if String(_online_state.get("status", "")).is_empty():
		_online_state["status"] = "房间已开启，等待对手连接..."
	_sync_online_input_visibility()
	host_online_requested.emit(port_val, get_selected_chapter_keys(), dual_role_mode)
	queue_redraw()


func _trigger_join_room() -> void:
	if _join_addr_input == null:
		return
	var addr := _join_addr_input.text.strip_edges()
	if addr.is_empty():
		addr = "127.0.0.1:27410"
		_join_addr_input.text = addr
	Sfx.play_stamp()
	_online_state["active"] = true
	_online_state["is_host"] = false
	_online_state["status"] = "正在连接 %s ..." % addr
	_sync_online_input_visibility()
	join_online_requested.emit(addr)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _first_prompt_open:
			get_viewport().set_input_as_handled()
			if _first_prompt_guard_t <= 0.0:
				Sfx.play_button()
				_first_prompt_open = false
				queue_redraw()
		elif _online_modal_open:
			Sfx.play_button()
			_close_online_modal()
			get_viewport().set_input_as_handled()
		elif _custom_modal_open:
			Sfx.play_button()
			_custom_modal_open = false
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif _stage == "mode_select":
			Sfx.play_button()
			_stage = "root"
			get_viewport().set_input_as_handled()
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hid := _hit_test(mpos)
		if hid != _hover_id:
			_hover_id = hid
			if not hid.is_empty():
				Sfx.play_card_hover(0.045)
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if _first_prompt_open:
				if _first_prompt_guard_t <= 0.0:
					Sfx.play_button()
					_first_prompt_open = false
					queue_redraw()
			elif _online_modal_open:
				Sfx.play_button()
				_close_online_modal()
			elif _custom_modal_open:
				Sfx.play_button()
				_custom_modal_open = false
				queue_redraw()
			elif _stage == "mode_select":
				Sfx.play_button()
				_stage = "root"
				queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position

		if _first_prompt_open:
			if _first_prompt_guard_t > 0.0:
				return
			if _first_tut_rect.has_point(mpos):
				Sfx.play_stamp()
				mark_first_enter_prompt_seen()
				_first_prompt_open = false
				_first_prompt_anim = 0.0
				start_tutorial_requested.emit()
				queue_redraw()
				return
			if _first_skip_rect.has_point(mpos):
				Sfx.play_stamp()
				mark_first_enter_prompt_seen()
				_first_prompt_open = false
				_first_prompt_anim = 0.0
				_stage = "mode_select"
				queue_redraw()
				return
			if not _first_prompt_box_rect.has_point(mpos):
				Sfx.play_button()
				_first_prompt_open = false
				queue_redraw()
			return

		if not _custom_modal_open and not _online_modal_open and _win_mode_rect.has_point(mpos):
			Sfx.play_button()
			toggle_fullscreen_requested.emit()
			queue_redraw()
			return

		if _online_modal_open:
			_handle_online_modal_click(mpos)
			return

		if _custom_modal_open:
			if _modal_close_rect.has_point(mpos) or not _modal_box_rect.has_point(mpos):
				Sfx.play_button()
				_custom_modal_open = false
				queue_redraw()
				return
			if _dual_toggle_rect.has_point(mpos):
				Sfx.play_button()
				dual_role_mode = not dual_role_mode
				queue_redraw()
				return
			for pk in _preset_rects.keys():
				if _preset_rects[pk].has_point(mpos):
					Sfx.play_button()
					_apply_preset(String(pk))
					return
			for ck in _chap_rects.keys():
				if _chap_rects[ck].has_point(mpos):
					Sfx.play_button()
					active_preset = "custom"
					enabled_chapters[ck] = not bool(enabled_chapters.get(ck, false))
					queue_redraw()
					return
			return

		if _stage == "root":
			for rk in _root_btn_rects.keys():
				if _root_btn_rects[rk].has_point(mpos):
					match String(rk):
						"continue":
							Sfx.play_stamp()
							continue_match_requested.emit()
						"story":
							Sfx.play_stamp()
							open_story_mode_requested.emit()
						"enter":
							if not has_completed_tutorial() and not has_seen_first_enter_prompt():
								Sfx.play_button()
								_open_first_enter_prompt()
							else:
								Sfx.play_stamp()
								_stage = "mode_select"
							queue_redraw()
						"tutorial":
							Sfx.play_stamp()
							mark_first_enter_prompt_seen()
							start_tutorial_requested.emit()
						"archive":
							Sfx.play_button()
							open_archive_requested.emit()
						"codex":
							Sfx.play_button()
							open_codex_requested.emit()
						"guide":
							Sfx.play_button()
							open_guide_requested.emit()
						"quit":
							Sfx.play_button()
							get_tree().quit()
					return
		else:
			if _back_rect.has_point(mpos):
				Sfx.play_button()
				_stage = "root"
				queue_redraw()
				return
			if _custom_btn_rect.has_point(mpos):
				Sfx.play_button()
				_custom_modal_open = true
				queue_redraw()
				return
			if _mode_tut_rect.has_point(mpos):
				Sfx.play_stamp()
				mark_first_enter_prompt_seen()
				start_tutorial_requested.emit()
				return
			for dk in _ai_diff_rects.keys():
				if (_ai_diff_rects[dk] as Rect2).has_point(mpos):
					var dks := String(dk)
					var next_diff := "master" if dks == "master" else ("hard" if dks == "hard" else "normal")
					if ai_difficulty != next_diff:
						ai_difficulty = next_diff
						_save_ai_diff_pref()
					Sfx.play_button()
					queue_redraw()
					return
			for mk in _mode_card_rects.keys():
				if _mode_card_rects[mk].has_point(mpos):
					selected_mode = String(mk)
					if selected_mode == "pvp":
						Sfx.play_button()
						_online_modal_open = true
						_sync_online_input_visibility()
						queue_redraw()
					else:
						Sfx.play_stamp()
						start_match_requested.emit(selected_mode, get_selected_chapter_keys(), dual_role_mode)
					return


func _handle_online_modal_click(mpos: Vector2) -> void:
	if _online_close_rect.has_point(mpos) or not _online_box_rect.has_point(mpos):
		Sfx.play_button()
		_close_online_modal()
		return

	for tk in _online_tab_rects.keys():
		if _online_tab_rects[tk].has_point(mpos):
			if _online_tab != String(tk):
				Sfx.play_button()
				if bool(_online_state.get("active", false)):
					_online_state["active"] = false
					_online_state["peer_connected"] = false
					_online_state["status"] = ""
					cancel_online_requested.emit()
				_online_tab = String(tk)
				_sync_online_input_visibility()
				if _online_tab == "join" and _join_addr_input != null:
					_join_addr_input.grab_focus()
				queue_redraw()
			return

	for bk in _online_btn_rects.keys():
		if _online_btn_rects[bk].has_point(mpos):
			match String(bk):
				"host_start":
					_trigger_host_room()
				"copy_addr":
					var addr_s := String(_online_state.get("address", "127.0.0.1:27410"))
					DisplayServer.clipboard_set(addr_s)
					Sfx.play_button()
					_copy_flash = 2.0
					queue_redraw()
				"launch_match":
					if bool(_online_state.get("peer_connected", false)):
						Sfx.play_stamp()
						_online_modal_open = false
						_sync_online_input_visibility()
						launch_online_match_requested.emit()
					else:
						Sfx.play_error()
				"cancel_online":
					Sfx.play_button()
					_online_state["active"] = false
					_online_state["peer_connected"] = false
					_online_state["status"] = "已取消连接"
					_sync_online_input_visibility()
					cancel_online_requested.emit()
					queue_redraw()
				"paste_addr":
					if _join_addr_input != null:
						Sfx.play_button()
						_join_addr_input.text = DisplayServer.clipboard_get().strip_edges()
						_join_addr_input.grab_focus()
						_join_addr_input.caret_column = _join_addr_input.text.length()
				"join_connect":
					_trigger_join_room()
			return


func _hit_test(mpos: Vector2) -> String:
	if _first_prompt_open:
		if _first_tut_rect.has_point(mpos):
			return "fp_tut"
		if _first_skip_rect.has_point(mpos):
			return "fp_skip"
		return ""

	if _online_modal_open:
		if _online_close_rect.has_point(mpos):
			return "on_close"
		for tk in _online_tab_rects.keys():
			if _online_tab_rects[tk].has_point(mpos):
				return "ontab:" + String(tk)
		for bk in _online_btn_rects.keys():
			if _online_btn_rects[bk].has_point(mpos):
				return "onbtn:" + String(bk)
		return ""

	if _custom_modal_open:
		if _modal_close_rect.has_point(mpos):
			return "modal_close"
		if _dual_toggle_rect.has_point(mpos):
			return "dual"
		for pk in _preset_rects.keys():
			if _preset_rects[pk].has_point(mpos):
				return "pre:" + String(pk)
		for ck in _chap_rects.keys():
			if _chap_rects[ck].has_point(mpos):
				return "ch:" + String(ck)
		return ""

	if _win_mode_rect.has_point(mpos):
		return "win_mode"

	if _stage == "root":
		for rk in _root_btn_rects.keys():
			if _root_btn_rects[rk].has_point(mpos):
				return String(rk)
	else:
		if _back_rect.has_point(mpos):
			return "back"
		if _custom_btn_rect.has_point(mpos):
			return "custom"
		if _mode_tut_rect.has_point(mpos):
			return "mode_tut"
		for dk in _ai_diff_rects.keys():
			if (_ai_diff_rects[dk] as Rect2).has_point(mpos):
				return "diff:" + String(dk)
		for mk in _mode_card_rects.keys():
			if _mode_card_rects[mk].has_point(mpos):
				return String(mk)
	return ""


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_root_btn_rects.clear()
	_mode_card_rects.clear()
	_ai_diff_rects.clear()
	_preset_rects.clear()
	_chap_rects.clear()
	_online_tab_rects.clear()
	_online_btn_rects.clear()
	_mode_tut_rect = Rect2()

	draw_rect(Rect2(0, 0, w, h), Color("#0D1016"), true)
	var bg_tex := GameDB.get_title_art()
	var lamp_flicker := 0.97 + 0.03 * sin(_anim_t * 2.1) * cos(_anim_t * 5.7)
	if bg_tex != null:
		var zoom := 1.03 + 0.018 * sin(_anim_t * 0.42) + _stage_blend * 0.035
		var dw := w * zoom
		var dh := h * zoom
		var dx := (w - dw) * 0.5 + (1.0 - _stage_blend) * 42.0
		var dy := (h - dh) * 0.5
		var tint_v := lerpf(0.96, 0.50, _stage_blend) * lamp_flicker
		draw_texture_rect(bg_tex, Rect2(dx, dy, dw, dh), false, Color(tint_v * 0.96, tint_v * 0.97, tint_v, 1.0))

	var tree_glow_a := (0.09 + 0.04 * sin(_anim_t * 1.6)) * (1.0 - _stage_blend * 0.45)
	draw_circle(Vector2(w * 0.54, h * 0.54), 240.0, Color(0.75, 0.85, 0.98, tree_glow_a))
	draw_circle(Vector2(w * 0.54, h * 0.54), 120.0, Color(0.95, 0.92, 0.82, tree_glow_a * 0.65))

	for m in _dust_motes:
		var pulse_a := float(m["alpha"]) * (0.65 + 0.35 * sin(_anim_t * 1.9 + float(m["phase"])))
		draw_circle(Vector2(float(m["x"]), float(m["y"])), float(m["r"]), Color(0.92, 0.95, 1.0, pulse_a))

	var grad_alpha_scale := 1.0 - _stage_blend * 0.55
	for step_i in range(24):
		var u := float(step_i) / 24.0
		var u_next := float(step_i + 1) / 24.0
		var x0 := u * 900.0
		var bw := (u_next - u) * 900.0 + 1.5
		var a := pow(1.0 - u, 1.65) * 0.90 * grad_alpha_scale
		draw_rect(Rect2(x0, 0, bw, h), Color(0.05, 0.06, 0.09, a), true)

	if _stage_blend > 0.01:
		draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.06, 0.09, 0.66 * _stage_blend), true)

	var is_fs := DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	_win_mode_rect = Rect2(w - 134.0, 26.0, 104.0, 38.0)
	GameDB.draw_pill(self, _win_mode_rect, Color("#286684") if _hover_id == "win_mode" else Color(0.09, 0.11, 0.15, 0.82), Color("#60A5FA") if _hover_id == "win_mode" else Color(0.35, 0.42, 0.52, 0.72), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_win_mode_rect.position.x, _win_mode_rect.position.y + 25.0), "窗口模式" if is_fs else "全屏显示", HORIZONTAL_ALIGNMENT_CENTER, 104.0, 14, Color("#F8FAFC"))

	if _stage_blend < 0.98:
		var root_a := clampf(1.0 - _stage_blend * 1.35, 0.0, 1.0)
		var shift_x := -72.0 * _stage_blend
		_draw_root_menu(shift_x, root_a)

	if _stage_blend > 0.02:
		var mode_a := clampf((_stage_blend - 0.08) / 0.92, 0.0, 1.0)
		_draw_mode_cards_stage(w, h, mode_a)

	if not _custom_modal_open and not _online_modal_open and not _first_prompt_open:
		var ver_txt := "v" + String(GameDB.raw_data.get("version", "2.2.0"))
		draw_string(GameDB.font_num, Vector2(w - 156.0, h - 24.0), ver_txt, HORIZONTAL_ALIGNMENT_RIGHT, 126.0, 14, Color(0.76, 0.83, 0.92, 0.68))

	if _custom_modal_open or _custom_anim > 0.02:
		_draw_custom_modal(w, h, _custom_anim)

	if _online_modal_open or _online_anim > 0.02:
		_draw_online_lobby_modal(w, h, _online_anim)

	if _first_prompt_open or _first_prompt_anim > 0.01:
		_draw_first_enter_prompt(w, h, _first_prompt_anim)


func _count_unlocked_memory_fragments() -> int:
	var p := "user://memory_fragments_unlocked.json"
	if not FileAccess.file_exists(p):
		return 0
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return 0
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		return (parsed as Array).size()
	if typeof(parsed) == TYPE_DICTIONARY:
		var d := parsed as Dictionary
		if d.has("unlocked") and typeof(d["unlocked"]) == TYPE_ARRAY:
			return (d["unlocked"] as Array).size()
		return d.size()
	return 0


func _draw_root_menu(shift_x: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var base_x := 112.0 + shift_x

	var tree_tex := GameDB.get_icon("tree_emblem")
	var badge_rect := Rect2(base_x, 134, 76, 76)
	GameDB.draw_panel_pod(self, badge_rect, Color(0.09, 0.11, 0.16, 0.94 * alpha), Color(0.88, 0.72, 0.35, 0.88 * alpha), 18, 16, 0.38 * alpha, 2)
	if tree_tex != null:
		draw_texture_rect(tree_tex, Rect2(base_x + 12, 146, 52, 52), false, Color(1, 1, 1, alpha))

	draw_string(GameDB.font_bold, Vector2(base_x + 96, 194), "白屋", HORIZONTAL_ALIGNMENT_LEFT, 480, 64, Color(0.98, 0.99, 1.0, alpha))
	draw_string(GameDB.font_bold, Vector2(base_x + 244, 190), "逃离圣心医院", HORIZONTAL_ALIGNMENT_LEFT, 480, 28, Color(0.90, 0.80, 0.56, alpha))

	var ecg := PackedVector2Array()
	var scan := fmod(_anim_t * 210.0, 440.0)
	for ix in range(0, 410, 4):
		var rel := float(ix) - scan
		var p := sin(rel * 0.34) * exp(-absf(rel) * 0.08) * 11.0 if absf(rel) < 26.0 else 0.0
		ecg.append(Vector2(base_x + float(ix), 238.0 + p))
	draw_polyline(ecg, Color(0.58, 0.76, 0.96, 0.56 * alpha), 1.8, true)

	var has_live := SaveManager.has_live_autosave()
	var live_sub := ""
	if has_live:
		var lmeta := SaveManager.get_live_autosave_meta()
		live_sub = "第 %d 天" % int(lmeta.get("day", 1))
	var mem_cnt := _count_unlocked_memory_fragments()
	var mem_sub := ("记忆 %d" % mem_cnt) if mem_cnt > 0 else ""

	var items: Array[Dictionary] = []
	if has_live:
		items.append({"id": "continue", "label": "继续游戏", "sub": live_sub, "primary": true, "accent": Color("#38BDF8")})
	if show_story_mode_entry:
		items.append({"id": "story", "label": "剧情模式", "sub": "", "primary": false, "hero": true, "accent": Color("#F59E0B")})
	items.append({"id": "enter", "label": "硬核模式" if show_story_mode_entry else "进入病房", "sub": "", "primary": not has_live, "hero": true, "accent": Color("#34D399")})
	items.append({"id": "tutorial", "label": "新手教学", "sub": "", "primary": false, "accent": Color("#38BDF8")})
	items.append({"id": "archive", "label": "病历档案", "sub": "", "primary": false, "divider_before": true, "accent": Color("#93C5FD")})
	items.append({"id": "codex", "label": "记忆图鉴", "sub": mem_sub, "primary": false, "accent": Color("#FDE047")})
	items.append({"id": "guide", "label": "规则说明", "sub": "", "primary": false, "accent": Color("#93C5FD")})
	items.append({"id": "quit", "label": "离开医院", "sub": "", "primary": false, "accent": Color("#FB7185")})

	var tut_done := has_completed_tutorial()
	var dense_menu := items.size() >= 7
	var by := 266.0 if dense_menu else 278.0
	var bw := 376.0
	var bh := 52.0 if dense_menu else 56.0
	var b_gap := 10.0 if dense_menu else 12.0
	for it in items:
		if bool(it.get("divider_before", false)):
			draw_line(Vector2(base_x + 8.0, by + 1.0), Vector2(base_x + bw - 16.0, by + 1.0), Color(0.55, 0.68, 0.85, 0.24 * alpha), 1.0)
			by += 10.0

		var bid := String(it["id"])
		var lift := float(_hover_lifts.get(bid, 0.0))
		var is_pri := bool(it["primary"])
		var is_hero := bool(it.get("hero", false))
		var is_tut_active := (bid == "tutorial" and not tut_done)
		var has_bar := is_pri or is_hero or is_tut_active
		var acc: Color = it.get("accent", Color("#60A5FA"))
		var r := Rect2(base_x + lift * 12.0, by, bw, bh)
		if _stage == "root" and not _first_prompt_open:
			_root_btn_rects[bid] = r

		var pulse := 0.84 + 0.16 * sin(_anim_t * 3.4)
		var bg := Color(0.09, 0.11, 0.16, (0.86 + 0.10 * lift) * alpha)
		var bd := Color(0.32, 0.40, 0.52, 0.86 * alpha).lerp(Color(acc.r, acc.g, acc.b, 0.92 * alpha), lift)
		var pod_shadow := 16 if (is_pri or lift > 0.2) else 8
		var pod_bw := 2 if (is_pri or lift > 0.2) else 1

		if has_live:
			if is_pri:
				bg = Color(0.14, 0.36, 0.48, 0.96 * alpha).lerp(Color(0.18, 0.45, 0.58, 0.98 * alpha), lift)
				bd = Color(0.95, 0.84, 0.50, pulse * alpha)
				pod_shadow = 18
				pod_bw = 2
			elif has_bar:
				bg = Color(0.09, 0.11, 0.16, 0.88 * alpha).lerp(Color(0.14, 0.19, 0.27, 0.95 * alpha), lift)
				bd = Color(0.32, 0.40, 0.52, 0.86 * alpha).lerp(Color(acc.r, acc.g, acc.b, 0.94 * alpha), lift)
			elif lift > 0.05:
				bg = Color(0.14, 0.18, 0.25, 0.95 * alpha)
		else:
			if is_pri:
				bg = Color(0.10, 0.26, 0.24, 0.94 * alpha).lerp(Color(0.14, 0.34, 0.31, 0.98 * alpha), lift)
				bd = Color("#34D399", (0.76 + 0.18 * pulse) * alpha).lerp(Color("#6EE7B7", alpha), lift)
				pod_shadow = 18
				pod_bw = 2
			elif is_tut_active:
				bg = Color(0.11, 0.19, 0.27, 0.90 * alpha).lerp(Color(0.15, 0.25, 0.35, 0.96 * alpha), lift)
				bd = Color(0.36, 0.52, 0.68, 0.88 * alpha).lerp(Color("#38BDF8", 0.95 * alpha), lift)
			elif bid == "story":
				bg = Color(0.09, 0.11, 0.16, 0.88 * alpha).lerp(Color(0.22, 0.18, 0.12, 0.95 * alpha), lift)
				bd = Color(0.32, 0.40, 0.52, 0.86 * alpha).lerp(Color("#F59E0B", 0.94 * alpha), lift)
			elif lift > 0.05:
				bg = Color(0.14, 0.18, 0.25, 0.95 * alpha)

		GameDB.draw_panel_pod(self, r, bg, bd, 14, pod_shadow, 0.36 * alpha, pod_bw)

		var bar_a := 1.0 if has_bar else lift
		if bar_a > 0.02:
			var bar_col := acc * Color(1, 1, 1, bar_a * alpha)
			GameDB.draw_pill(self, Rect2(r.position.x + 12, r.position.y + 13, 5, bh - 26), bar_col, Color.TRANSPARENT, 0, 3)

		var ty_off := bh * 0.5 + 8.5
		draw_string(
			GameDB.font_bold,
			Vector2(r.position.x + 34, r.position.y + ty_off),
			String(it["label"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			bw - 124,
			22 if is_pri else (21 if has_bar else 20),
			Color(1.0, 1.0, 1.0, alpha) if (is_pri or lift > 0.1) else Color(0.92, 0.95, 0.99, alpha)
		)
		var sub_s := String(it.get("sub", ""))
		if not sub_s.is_empty():
			draw_string(GameDB.font_bold, Vector2(r.end.x - 138, r.position.y + ty_off - 1.0), sub_s, HORIZONTAL_ALIGNMENT_RIGHT, 88, 14, Color(0.99, 0.91, 0.58, alpha))
		draw_string(
			GameDB.font_bold,
			Vector2(r.end.x - 44, r.position.y + ty_off - 1.0),
			"▸",
			HORIZONTAL_ALIGNMENT_CENTER,
			28,
			19,
			acc * Color(1, 1, 1, (0.92 if is_pri else (0.68 + 0.32 * lift if has_bar else 0.35 + 0.65 * lift)) * alpha)
		)
		by += bh + b_gap


func _draw_mode_cards_stage(w: float, _h: float, alpha: float) -> void:
	draw_string(GameDB.font_bold, Vector2(0, 152), "选择游戏模式", HORIZONTAL_ALIGNMENT_CENTER, w, 38, Color(0.97, 0.99, 1.0, alpha))

	var cards := [
		{"id": "solo", "icon": "route", "title": "单人模式", "accent": Color("#34D399")},
		{"id": "vs_ai", "icon": "psy", "title": "人机对战", "accent": Color("#60A5FA")},
		{"id": "pvp", "icon": "trust", "title": "联机对战", "accent": Color("#F59E0B")}
	]

	var cw := 336.0
	var ch := 364.0
	var gap := 42.0
	var tot_w := cw * 3.0 + gap * 2.0
	var sx := (w - tot_w) * 0.5
	var sy := 238.0 + (1.0 - alpha) * 26.0

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var mid := String(c["id"])
		var lift := float(_hover_lifts.get(mid, 0.0))
		var accent: Color = c["accent"]
		var rect := Rect2(sx + float(i) * (cw + gap), sy - lift * 16.0, cw, ch)
		if _stage == "mode_select" and not _custom_modal_open and not _online_modal_open:
			_mode_card_rects[mid] = rect

		var bg := Color(0.10, 0.12, 0.17, 0.95 * alpha).lerp(Color(accent.r * 0.20, accent.g * 0.22, accent.b * 0.28, 0.97 * alpha), lift)
		var bd := Color(0.28, 0.34, 0.44, 0.85 * alpha).lerp(Color(accent.r, accent.g, accent.b, alpha), 0.35 + 0.65 * lift)
		GameDB.draw_panel_pod(self, rect, bg, bd, 20, int(14 + lift * 14), 0.42 * alpha, 2 if lift > 0.15 else 1)

		var center_pt := Vector2(rect.get_center().x, rect.position.y + 138.0)
		draw_circle(center_pt, 68.0 + lift * 6.0, Color(accent.r, accent.g, accent.b, (0.12 + 0.14 * lift) * alpha))
		draw_arc(center_pt, 62.0, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, (0.45 + 0.45 * lift) * alpha), 2.2, true)

		var ic := GameDB.get_res_icon(String(c["icon"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(center_pt - Vector2(36, 36), Vector2(72, 72)), false, Color(1, 1, 1, alpha))

		draw_string(GameDB.font_bold, Vector2(rect.position.x, rect.position.y + 266.0), String(c["title"]), HORIZONTAL_ALIGNMENT_CENTER, cw, 32, Color(1.0, 1.0, 1.0, alpha))

		if mid == "vs_ai":
			var track_w := 246.0
			var track_h := 32.0
			var track_x := rect.position.x + (cw - track_w) * 0.5
			var track_y := rect.position.y + 281.0
			var track_r := Rect2(track_x, track_y, track_w, track_h)
			GameDB.draw_pill(self, track_r, Color(0.06, 0.08, 0.12, 0.92 * alpha), Color(0.24, 0.31, 0.42, 0.84 * alpha), 1, 16)

			var pill_gap := 4.0
			var pill_w := (track_w - 6.0 - pill_gap * 2.0) / 3.0
			var pill_h := 26.0
			var pill_y := track_y + 3.0
			var seg_hw := track_w / 3.0
			var diff_defs := [
				{"id": "normal", "label": "常规", "px": track_x + 3.0, "hx": track_x},
				{"id": "hard", "label": "高难", "px": track_x + 3.0 + pill_w + pill_gap, "hx": track_x + seg_hw},
				{"id": "master", "label": "大师", "px": track_x + 3.0 + (pill_w + pill_gap) * 2.0, "hx": track_x + seg_hw * 2.0}
			]
			for dd in diff_defs:
				var dk := String(dd["id"])
				var p_rect := Rect2(float(dd["px"]), pill_y, pill_w, pill_h)
				var h_rect := Rect2(float(dd["hx"]), track_y, seg_hw, track_h)
				if _stage == "mode_select" and not _custom_modal_open and not _online_modal_open:
					_ai_diff_rects[dk] = h_rect
				var is_sel := ai_difficulty == dk
				var is_dhov := _hover_id == ("diff:" + dk)
				var sel_fill := Color("#8B5CF6", 0.94 * alpha) if dk == "master" else Color("#286684", 0.98 * alpha)
				var sel_hov := Color("#9D74F7", alpha) if dk == "master" else Color("#327B9E", alpha)
				var sel_bd := Color("#DDD6FE", alpha) if dk == "master" else Color("#7DD3FC", alpha)
				var p_bg := (sel_hov if is_dhov else sel_fill) if is_sel else (Color("#1B2433", 0.92 * alpha) if is_dhov else Color("#111620", 0.55 * alpha))
				var p_bd := sel_bd if is_sel else (Color("#475569", 0.78 * alpha) if is_dhov else Color.TRANSPARENT)
				var p_bw := 1 if (is_sel or is_dhov) else 0
				GameDB.draw_pill(self, p_rect, p_bg, p_bd, p_bw, 13)
				var t_col := Color("#FFFFFF", alpha) if is_sel else (Color("#E2E8F0", alpha) if is_dhov else Color("#94A3B8", 0.90 * alpha))
				draw_string(GameDB.font_bold, Vector2(p_rect.position.x, p_rect.position.y + 18.5), String(dd["label"]), HORIZONTAL_ALIGNMENT_CENTER, pill_w, 15, t_col)

		var act_hint := "创建或加入房间 ▸" if mid == "pvp" else "进入 ▸"
		draw_string(
			GameDB.font_bold,
			Vector2(rect.position.x, rect.end.y - 28.0),
			act_hint,
			HORIZONTAL_ALIGNMENT_CENTER,
			cw,
			17,
			Color(1.0, 1.0, 1.0, (0.45 + 0.55 * lift) * alpha)
		)

	var bottom_y := 676.0
	var custom_badge := "双角色" if dual_role_mode else ""
	if active_preset == "base_only":
		custom_badge = (custom_badge + " · 基础牌") if not custom_badge.is_empty() else "仅基础牌"
	elif active_preset == "full_148":
		custom_badge = (custom_badge + " · 全部") if not custom_badge.is_empty() else "全部记忆"
	elif active_preset == "custom":
		custom_badge = (custom_badge + " · 自选") if not custom_badge.is_empty() else "自选记忆"

	var clbl := "牌池与设置" if custom_badge.is_empty() else ("设置 · " + custom_badge)
	var back_w := 184.0
	var custom_w := maxf(248.0, GameDB.font_bold.get_string_size(clbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 20).x + 56.0)
	var tut_w := 176.0
	var btn_gap := 20.0
	var row_w := back_w + custom_w + tut_w + btn_gap * 2.0
	var row_x := (w - row_w) * 0.5

	_back_rect = Rect2(row_x, bottom_y, back_w, 56.0)
	var bhov := _hover_id == "back"
	GameDB.draw_panel_pod(self, _back_rect, Color(0.16, 0.20, 0.28, 0.95 * alpha) if bhov else Color(0.10, 0.12, 0.17, 0.92 * alpha), Color(0.55, 0.72, 0.92, alpha) if bhov else Color(0.28, 0.34, 0.44, alpha), 14, 10, 0.3 * alpha, 1)
	draw_string(GameDB.font_bold, Vector2(_back_rect.position.x, _back_rect.position.y + 36.0), "◂ 返回", HORIZONTAL_ALIGNMENT_CENTER, _back_rect.size.x, 20, Color(0.94, 0.97, 1.0, alpha))

	_custom_btn_rect = Rect2(_back_rect.end.x + btn_gap, bottom_y, custom_w, 56.0)
	var chov := _hover_id == "custom"
	var has_mod := not custom_badge.is_empty()
	GameDB.draw_panel_pod(
		self,
		_custom_btn_rect,
		Color(0.16, 0.40, 0.52, 0.96 * alpha) if (chov or has_mod) else Color(0.10, 0.12, 0.17, 0.92 * alpha),
		Color("#60A5FA") if (chov or has_mod) else Color(0.28, 0.34, 0.44, alpha),
		14,
		10,
		0.3 * alpha,
		1
	)
	draw_string(GameDB.font_bold, Vector2(_custom_btn_rect.position.x, _custom_btn_rect.position.y + 36.0), clbl, HORIZONTAL_ALIGNMENT_CENTER, _custom_btn_rect.size.x, 20, Color(0.98, 1.0, 1.0, alpha))

	_mode_tut_rect = Rect2(_custom_btn_rect.end.x + btn_gap, bottom_y, tut_w, 56.0)
	var thov := _hover_id == "mode_tut"
	GameDB.draw_panel_pod(
		self,
		_mode_tut_rect,
		Color("#1E3A4C", 0.96 * alpha) if thov else Color(0.10, 0.12, 0.17, 0.92 * alpha),
		Color("#38BDF8", alpha) if thov else Color(0.28, 0.34, 0.44, alpha),
		14,
		10,
		0.3 * alpha,
		1
	)
	draw_string(GameDB.font_bold, Vector2(_mode_tut_rect.position.x, _mode_tut_rect.position.y + 36.0), "新手教学", HORIZONTAL_ALIGNMENT_CENTER, _mode_tut_rect.size.x, 20, Color("#FFFFFF", alpha) if thov else Color(0.94, 0.97, 1.0, alpha))


func _draw_first_enter_prompt(w: float, h: float, raw_anim: float) -> void:
	var t := clampf(raw_anim, 0.0, 1.0)
	var a := 1.0 - pow(1.0 - t, 3.0)
	if a <= 0.005:
		return
	var sc := lerpf(0.96, 1.0, a)
	var y_off := (1.0 - a) * 10.0
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.06, 0.09, 0.68 * a), true)

	var x := (w - 448.0) * 0.5
	var y := (h - 164.0) * 0.5 + y_off
	_first_prompt_box_rect = Rect2(x, y, 448.0, 164.0)
	_first_skip_rect = Rect2(x + 144.0, y + 108.0, 116.0, 36.0)
	_first_tut_rect = Rect2(x + 270.0, y + 108.0, 154.0, 36.0)

	var center := _first_prompt_box_rect.get_center()
	draw_set_transform(center * (1.0 - sc), 0.0, Vector2(sc, sc))

	GameDB.draw_panel_pod(self, _first_prompt_box_rect, Color("#161B24", 0.97 * a), Color("#3B82B6", a), 16, 24, 0.46 * a, 2)
	GameDB.draw_pill(self, Rect2(x + 24.0, y + 20.0, 4.0, 18.0), Color("#38BDF8", a), Color.TRANSPARENT, 0, 2)
	draw_string(GameDB.font_bold, Vector2(x + 38.0, y + 36.5), "初次来到圣心医院？", HORIZONTAL_ALIGNMENT_LEFT, 386.0, 20, Color("#F8FAFC", a))

	var body_tp := TextParagraph.new()
	body_tp.width = 400.0
	body_tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	body_tp.add_string(PhysicalCard.bind_cjk_punctuation_static("建议先花 3 分钟体验新手教学，走完第一天的核心流程。"), GameDB.font_sans, 15)
	body_tp.draw(get_canvas_item(), Vector2(x + 24.0, y + 58.0), Color("#CBD5E1", a))

	var skip_hov := _hover_id == "fp_skip"
	GameDB.draw_pill(self, _first_skip_rect, (Color("#2B3548") if skip_hov else Color("#202736")) * Color(1, 1, 1, a), Color("#475569", a), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_first_skip_rect.position.x, _first_skip_rect.position.y + 24.0), "直接开始", HORIZONTAL_ALIGNMENT_CENTER, 116.0, 15, Color("#F8FAFC", a) if skip_hov else Color("#CBD5E1", a))

	var tut_hov := _hover_id == "fp_tut"
	GameDB.draw_pill(self, _first_tut_rect, (Color("#327B9E") if tut_hov else Color("#286684")) * Color(1, 1, 1, a), Color("#7DD3FC", a), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_first_tut_rect.position.x, _first_tut_rect.position.y + 24.0), "开始新手教学 ▸", HORIZONTAL_ALIGNMENT_CENTER, 154.0, 15, Color("#FFFFFF", a))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_custom_modal(w: float, h: float, anim_a: float) -> void:
	var a := clampf(anim_a, 0.0, 1.0)
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.07, 0.80 * a), true)
	var mw := 860.0
	var mh := 640.0
	var y_off := (1.0 - a) * 24.0
	_modal_box_rect = Rect2((w - mw) * 0.5, (h - mh) * 0.5 + y_off, mw, mh)
	var r := _modal_box_rect
	GameDB.draw_panel_pod(self, r, Color(0.08, 0.10, 0.14, 0.98 * a), Color(0.38, 0.65, 0.98, a), 18, 24, 0.52 * a, 2)

	draw_string(GameDB.font_bold, Vector2(r.position.x + 34, r.position.y + 50), "牌池与设置", HORIZONTAL_ALIGNMENT_LEFT, 360, 26, Color(0.97, 0.98, 0.99, a))

	_modal_close_rect = Rect2(r.end.x - 124, r.position.y + 18, 94, 42)
	var close_hov := _hover_id == "modal_close"
	GameDB.draw_pill(self, _modal_close_rect, (Color("#286684") if close_hov else Color("#232A38")) * Color(1, 1, 1, a), Color("#93C5FD", a), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_modal_close_rect.position.x, _modal_close_rect.position.y + 28), "完成", HORIZONTAL_ALIGNMENT_CENTER, 94, 18, Color(1, 1, 1, a))

	var y := r.position.y + 82.0
	_dual_toggle_rect = Rect2(r.position.x + 32, y, mw - 64, 62)
	var dhov := _hover_id == "dual"
	GameDB.draw_panel_pod(self, _dual_toggle_rect, (Color("#1E2C3A") if dual_role_mode else Color("#1D222E")) * Color(1, 1, 1, a), Color("#60A5FA", a) if (dual_role_mode or dhov) else Color("#364153", a), 12, 0, 0.0, 1)
	var sw := Rect2(_dual_toggle_rect.position.x + 22, _dual_toggle_rect.position.y + 17, 52, 28)
	GameDB.draw_pill(self, sw, (Color("#1F7A5C") if dual_role_mode else Color("#334155")) * Color(1, 1, 1, a))
	draw_circle(Vector2(sw.position.x + (37.0 if dual_role_mode else 15.0), sw.get_center().y), 10.0, Color(1, 1, 1, a))
	draw_string(GameDB.font_bold, Vector2(_dual_toggle_rect.position.x + 92, _dual_toggle_rect.position.y + 39), "双角色模式", HORIZONTAL_ALIGNMENT_LEFT, 280, 20, Color("#6EE7B7", a) if dual_role_mode else Color("#F1F5F9", a))

	y += 82.0
	var presets := [
		{"id": "s1_standard", "label": "第一卷记忆"},
		{"id": "base_only", "label": "仅基础牌"},
		{"id": "full_148", "label": "全部记忆"}
	]
	var pw := (mw - 64.0 - 24.0) / 3.0
	for idx in range(presets.size()):
		var pr: Dictionary = presets[idx]
		var pid := String(pr["id"])
		var prect := Rect2(r.position.x + 32.0 + float(idx) * (pw + 12.0), y, pw, 52.0)
		_preset_rects[pid] = prect
		var psel := active_preset == pid
		var phov := _hover_id == ("pre:" + pid)
		GameDB.draw_panel_pod(self, prect, (Color("#286684") if psel else (Color("#252F40") if phov else Color("#1D222E"))) * Color(1, 1, 1, a), Color("#93C5FD", a) if psel else Color("#364153", a), 10, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(prect.position.x, prect.position.y + 33), String(pr["label"]), HORIZONTAL_ALIGNMENT_CENTER, pw, 19, Color(1, 1, 1, a) if psel else Color("#CBD5E1", a))

	y += 72.0
	var cw := (mw - 64.0 - 16.0) * 0.5
	var ch_h := 66.0
	for ci in range(GameDB.memory_chapters.size()):
		var ch_def: Dictionary = GameDB.memory_chapters[ci]
		var ckey := String(ch_def["key"])
		var on := bool(enabled_chapters.get(ckey, false))
		var rx := r.position.x + 32.0 + float(ci % 2) * (cw + 16.0)
		var ry := y + float(ci / 2) * (ch_h + 12.0)
		var cr := Rect2(rx, ry, cw, ch_h)
		_chap_rects[ckey] = cr
		var ch_hov := _hover_id == ("ch:" + ckey)
		GameDB.draw_panel_pod(self, cr, (Color("#1D332B") if on else (Color("#242C3B") if ch_hov else Color("#1B202B"))) * Color(1, 1, 1, a), Color("#34D399", a) if on else Color("#333D4F", a), 10, 0, 0.0, 1)
		var cbox := Rect2(rx + 18, ry + 20, 26, 26)
		GameDB.draw_pill(self, cbox, (Color("#1F7A5C") if on else Color("#1E293B")) * Color(1, 1, 1, a), Color("#6EE7B7", a) if on else Color("#64748B", a), 1, 6)
		if on:
			draw_string(GameDB.font_bold, Vector2(cbox.position.x, cbox.position.y + 20), "✓", HORIZONTAL_ALIGNMENT_CENTER, 26, 17, Color(1, 1, 1, a))
		draw_string(GameDB.font_bold, Vector2(rx + 56, ry + 40), String(ch_def["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 72, 18, Color(1, 1, 1, a) if on else Color("#CBD5E1", a))


func _draw_online_lobby_modal(w: float, h: float, anim_a: float) -> void:
	var a := clampf(anim_a, 0.0, 1.0)
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.07, 0.82 * a), true)

	var mw := 760.0
	var mh := 456.0
	var y_off := (1.0 - a) * 24.0
	_online_box_rect = Rect2((w - mw) * 0.5, (h - mh) * 0.5 + y_off, mw, mh)
	var r := _online_box_rect
	GameDB.draw_panel_pod(self, r, Color(0.08, 0.10, 0.15, 0.98 * a), Color("#F59E0B", a), 18, 28, 0.54 * a, 2)

	var head := Rect2(r.position.x, r.position.y, mw, 72.0)
	GameDB.draw_panel_pod(self, head, Color("#0C1017", a), Color("#2A3446", a), 16, 0, 0.0, 1)
	draw_line(Vector2(r.position.x + 16, head.end.y), Vector2(r.end.x - 16, head.end.y), Color("#F59E0B", 0.75 * a), 2.0)

	draw_string(GameDB.font_bold, Vector2(r.position.x + 30, r.position.y + 45), "联机对战", HORIZONTAL_ALIGNMENT_LEFT, 180, 24, Color(0.98, 0.99, 1.0, a))

	var tabs := [
		{"k": "host", "l": "创建房间"},
		{"k": "join", "l": "加入房间"}
	]
	var tx := r.position.x + 196.0
	for tb in tabs:
		var tk := String(tb["k"])
		var tl := String(tb["l"])
		var tw_t := 142.0
		var tr := Rect2(tx, r.position.y + 16.0, tw_t, 40.0)
		_online_tab_rects[tk] = tr
		var sel := _online_tab == tk
		var hov := _hover_id == ("ontab:" + tk)
		GameDB.draw_pill(self, tr, (Color("#D97706") if sel else (Color("#253042") if hov else Color("#181E2A"))) * Color(1, 1, 1, a), Color("#FEF08A", a) if sel else Color("#3E4C63", a), 2 if sel else 1, 10)
		draw_string(GameDB.font_bold, Vector2(tx, tr.position.y + 26.0), tl, HORIZONTAL_ALIGNMENT_CENTER, tw_t, 15, Color(1, 1, 1, a) if sel else Color("#CBD5E1", a))
		tx += tw_t + 10.0

	_online_close_rect = Rect2(r.end.x - 108.0, r.position.y + 16.0, 82.0, 40.0)
	GameDB.draw_pill(self, _online_close_rect, (Color("#BE344B") if _hover_id == "on_close" else Color("#232B3A")) * Color(1, 1, 1, a), Color("#93C5FD", a), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_online_close_rect.position.x, _online_close_rect.position.y + 26.0), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 82.0, 15, Color(1, 1, 1, a))

	var is_active := bool(_online_state.get("active", false))
	var peer_ok := bool(_online_state.get("peer_connected", false))
	var status_txt := String(_online_state.get("status", ""))
	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.5)

	if _online_tab == "host":
		var mode_desc := ("双角色模式" if dual_role_mode else "标准单角色") + "  ·  已选 %d 张额外记忆章节牌" % _count_selected_memory_cards()
		draw_string(GameDB.font_sans, Vector2(r.position.x + 36.0, head.end.y + 38.0), "房主牌池配置：" + mode_desc, HORIZONTAL_ALIGNMENT_LEFT, mw - 72.0, 15, Color("#93C5FD", a))

		if not is_active or not bool(_online_state.get("is_host", true)):
			draw_string(GameDB.font_bold, Vector2(r.position.x + 36.0, head.end.y + 98.0), "监听端口", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 17, Color("#E2E8F0", a))
			if _port_input != null and _online_modal_open:
				_port_input.position = Vector2(r.position.x + 142.0, head.end.y + 68.0)
				_port_input.size = Vector2(210.0, 46.0)
			draw_string(GameDB.font_sans, Vector2(r.position.x + 368.0, head.end.y + 97.0), "默认 27410，开启后将地址发给对手即可连入", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 14, Color("#94A3B8", a))

			var host_btn := Rect2(r.get_center().x - 140.0, r.end.y - 96.0, 280.0, 56.0)
			_online_btn_rects["host_start"] = host_btn
			var h_hov := _hover_id == "onbtn:host_start"
			GameDB.draw_pill(self, host_btn, (Color("#D97706") if h_hov else Color("#1F7A5C")) * Color(1, 1, 1, a), Color("#FEF08A", a) if h_hov else Color("#6EE7B7", a), 2, 14)
			draw_string(GameDB.font_bold, Vector2(host_btn.position.x, host_btn.position.y + 36.0), "创建房间 ▸", HORIZONTAL_ALIGNMENT_CENTER, 280.0, 20, Color(1, 1, 1, a))
		else:
			var addr_box := Rect2(r.position.x + 36.0, head.end.y + 64.0, mw - 210.0, 58.0)
			GameDB.draw_pill(self, addr_box, Color("#0E141F", a), Color("#60A5FA", a), 1, 12)
			draw_string(GameDB.font_sans, Vector2(addr_box.position.x + 18.0, addr_box.position.y + 35.0), "房间地址", HORIZONTAL_ALIGNMENT_LEFT, 90.0, 14, Color("#94A3B8", a))
			var shown_addr := String(_online_state.get("address", "127.0.0.1:27410"))
			draw_string(GameDB.font_num, Vector2(addr_box.position.x + 106.0, addr_box.position.y + 37.0), shown_addr, HORIZONTAL_ALIGNMENT_LEFT, addr_box.size.x - 120.0, 21, Color("#FDE047", a))

			var copy_r := Rect2(addr_box.end.x + 12.0, addr_box.position.y, 126.0, 58.0)
			_online_btn_rects["copy_addr"] = copy_r
			var c_hov := _hover_id == "onbtn:copy_addr"
			GameDB.draw_pill(self, copy_r, (Color("#286684") if c_hov else Color("#1E2838")) * Color(1, 1, 1, a), Color("#93C5FD", a), 1, 12)
			var copy_lbl := "已复制 ✓" if _copy_flash > 0.0 else "复制地址"
			draw_string(GameDB.font_bold, Vector2(copy_r.position.x, copy_r.position.y + 36.0), copy_lbl, HORIZONTAL_ALIGNMENT_CENTER, 126.0, 16, Color("#6EE7B7", a) if _copy_flash > 0.0 else Color(1, 1, 1, a))

			var st_box := Rect2(r.position.x + 36.0, addr_box.end.y + 24.0, mw - 72.0, 54.0)
			GameDB.draw_pill(self, st_box, Color("#131C28", a), Color("#34D399", a) if peer_ok else Color("#475569", a), 1, 12)
			var dot_col := Color("#34D399", a) if peer_ok else Color("#FBBF24", pulse * a)
			draw_circle(Vector2(st_box.position.x + 24.0, st_box.get_center().y), 6.0, dot_col)
			var st_disp := status_txt if not status_txt.is_empty() else ("对手已连入，随时可以开始对局" if peer_ok else "等待对手输入地址连入房间...")
			draw_string(GameDB.font_bold, Vector2(st_box.position.x + 42.0, st_box.position.y + 33.0), st_disp, HORIZONTAL_ALIGNMENT_LEFT, st_box.size.x - 56.0, 16, Color("#ECFDF5", a) if peer_ok else Color("#FDE68A", a))

			var cancel_r := Rect2(r.get_center().x - 246.0, r.end.y - 84.0, 176.0, 52.0)
			var launch_r := Rect2(r.get_center().x - 52.0, r.end.y - 84.0, 298.0, 52.0)
			_online_btn_rects["cancel_online"] = cancel_r
			_online_btn_rects["launch_match"] = launch_r

			GameDB.draw_pill(self, cancel_r, (Color("#BE344B") if _hover_id == "onbtn:cancel_online" else Color("#232B3A")) * Color(1, 1, 1, a), Color("#64748B", a), 1, 12)
			draw_string(GameDB.font_bold, Vector2(cancel_r.position.x, cancel_r.position.y + 33.0), "取消房间", HORIZONTAL_ALIGNMENT_CENTER, cancel_r.size.x, 16, Color(1, 1, 1, a))

			var l_hov := _hover_id == "onbtn:launch_match" and peer_ok
			var l_bg := (Color("#D97706") if l_hov else Color("#1F7A5C")) if peer_ok else Color("#28303E")
			GameDB.draw_pill(self, launch_r, l_bg * Color(1, 1, 1, a), Color("#FEF08A", a) if peer_ok else Color("#475569", a), 2 if peer_ok else 1, 12)
			draw_string(GameDB.font_bold, Vector2(launch_r.position.x, launch_r.position.y + 33.0), "开始对局 ▸" if peer_ok else "等待对手加入...", HORIZONTAL_ALIGNMENT_CENTER, launch_r.size.x, 18, Color(1, 1, 1, a) if peer_ok else Color("#94A3B8", a))

	else:
		draw_string(GameDB.font_bold, Vector2(r.position.x + 36.0, head.end.y + 46.0), "房主连接地址", HORIZONTAL_ALIGNMENT_LEFT, 220.0, 17, Color("#E2E8F0", a))
		if _join_addr_input != null and _online_modal_open:
			_join_addr_input.position = Vector2(r.position.x + 36.0, head.end.y + 62.0)
			_join_addr_input.size = Vector2(mw - 196.0, 48.0)

		var paste_r := Rect2(r.end.x - 148.0, head.end.y + 62.0, 112.0, 48.0)
		_online_btn_rects["paste_addr"] = paste_r
		GameDB.draw_pill(self, paste_r, (Color("#286684") if _hover_id == "onbtn:paste_addr" else Color("#1E2838")) * Color(1, 1, 1, a), Color("#93C5FD", a), 1, 10)
		draw_string(GameDB.font_bold, Vector2(paste_r.position.x, paste_r.position.y + 31.0), "粘贴", HORIZONTAL_ALIGNMENT_CENTER, 112.0, 16, Color(1, 1, 1, a))

		var j_status := status_txt if not status_txt.is_empty() else "输入房主 IP 与端口后点击连接房间"
		var j_box := Rect2(r.position.x + 36.0, head.end.y + 132.0, mw - 72.0, 52.0)
		GameDB.draw_pill(self, j_box, Color("#131C28", a), Color("#34D399", a) if peer_ok else Color("#3B475C", a), 1, 12)
		var j_dot := Color("#34D399", a) if peer_ok else (Color("#FBBF24", pulse * a) if is_active else Color("#64748B", a))
		draw_circle(Vector2(j_box.position.x + 22.0, j_box.get_center().y), 5.5, j_dot)
		draw_string(GameDB.font_sans, Vector2(j_box.position.x + 40.0, j_box.position.y + 32.0), j_status, HORIZONTAL_ALIGNMENT_LEFT, j_box.size.x - 52.0, 15, Color("#ECFDF5", a) if peer_ok else Color("#CBD5E1", a))

		if is_active and not bool(_online_state.get("is_host", false)):
			var disc_r := Rect2(r.get_center().x - 230.0, r.end.y - 84.0, 176.0, 52.0)
			var recon_r := Rect2(r.get_center().x - 38.0, r.end.y - 84.0, 268.0, 52.0)
			_online_btn_rects["cancel_online"] = disc_r
			_online_btn_rects["join_connect"] = recon_r
			GameDB.draw_pill(self, disc_r, (Color("#BE344B") if _hover_id == "onbtn:cancel_online" else Color("#232B3A")) * Color(1, 1, 1, a), Color("#64748B", a), 1, 12)
			draw_string(GameDB.font_bold, Vector2(disc_r.position.x, disc_r.position.y + 33.0), "断开连接", HORIZONTAL_ALIGNMENT_CENTER, disc_r.size.x, 16, Color(1, 1, 1, a))
			GameDB.draw_pill(self, recon_r, (Color("#286684") if _hover_id == "onbtn:join_connect" else Color("#1F7A5C")) * Color(1, 1, 1, a), Color("#6EE7B7", a), 1, 12)
			draw_string(GameDB.font_bold, Vector2(recon_r.position.x, recon_r.position.y + 33.0), "等待房主开局..." if peer_ok else "重新连接 ▸", HORIZONTAL_ALIGNMENT_CENTER, recon_r.size.x, 17, Color(1, 1, 1, a))
		else:
			var conn_r := Rect2(r.get_center().x - 140.0, r.end.y - 84.0, 280.0, 54.0)
			_online_btn_rects["join_connect"] = conn_r
			var jc_hov := _hover_id == "onbtn:join_connect"
			GameDB.draw_pill(self, conn_r, (Color("#D97706") if jc_hov else Color("#286684")) * Color(1, 1, 1, a), Color("#FEF08A", a) if jc_hov else Color("#93C5FD", a), 2, 14)
			draw_string(GameDB.font_bold, Vector2(conn_r.position.x, conn_r.position.y + 34.0), "连接房间 ▸", HORIZONTAL_ALIGNMENT_CENTER, 280.0, 19, Color(1, 1, 1, a))
