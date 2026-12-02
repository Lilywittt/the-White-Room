extends Control

## 《白屋 · 逃离圣心医院》Godot 4 v2.1.1 实体卡牌牌桌总控场脚本
## 完整串联：
## 1. 四层原子化病历存档（SaveManager + CaseArchiveOverlay + F5/F9 快捷存取 + 往期结案复盘）
## 2. 全量对局遥测（MatchTelemetry 逐日收支与单卡漏斗双写）
## 3. WebSocket 1v1 联机对战（NetMatchManager 房主权威同步 + 暗牌严格脱敏 + 同步轮抽）
## 4. 本机视角恒定锁定 + 左下对手概览舱/展开抽屉 + 右下行动记录舱 + 钴蓝圆章/朱红菱形敌我识别
## 5. 手牌快捷排序条与 Tab 一键零重叠平铺网格、176 张四方会签卡池与高辨识双层珐琅图标

const TraysLib := preload("res://scripts/ui/board/tabletop_trays.gd")
const TutorialOverlayScript := preload("res://scripts/ui/screens/tutorial_overlay.gd")
const OpponentHudLib := preload("res://scripts/ui/hud/opponent_overview_hud.gd")
const TabletopShader := preload("res://shaders/tabletop_bg.gdshader")

const LEFT_PANEL_IDS: Array[String] = ["nurse", "kishimoto", "yangdai", "teacher_ye"]
const RIGHT_PANEL_IDS: Array[String] = ["liulan", "sky_tree", "wooden_cabin"]

var engine: WhiteRoomEngine
var ai_bot: WhiteRoomAiBot
var net_mgr: NetMatchManager

var bg_rect: ColorRect
var bg_mat: ShaderMaterial
var table_root: Control

var top_bar: TopTracksBar
var hud: PlayerMonitorHud
var opponent_pod: Control
var opponent_drawer: Control
var action_feed: Control
var map_board: HospitalMapBoard
var mat_slots: Dictionary = {}
var blue_dock: BlueTableauDock
var right_rail: RightTacticalRail
var hand_fan: HandFan
var map_hint_bar: Control

var bezier_arrow: BezierArrow
var payment_bar: Control
var batch_discard_bar: Control
var autonomy_popover: Control
var prompt_tray: Control
var archive_drawer: Control
var setup_view: SetupDraftView
var deck_box_view: DeckBoxView
var endgame_view: EndgameView
var case_archive: CaseArchiveOverlay
var codex_overlay: CodexOverlay
var quick_guide: QuickGuideOverlay
var tutorial_overlay: TutorialOverlay
var vfx: VfxDirector

var viewed_player_id: String = "p1"
var hovered_hand_card_id: String = ""
var selected_hand_card_id: String = ""
var selected_card_target_mode: String = "none"
var current_payment_plan: Dictionary = {}
var locked_tag_filter: String = ""

var _batch_discard_mode: bool = false
var _batch_discard_ids: Array[String] = []

var _board_pick_mode: String = "none"
var _dragging_chip_res: String = ""
var _targeting_card_id: String = ""
var _targeting_anchor_pos: Vector2 = Vector2.ZERO
var _targeting_mode: String = "none"

var _night_animating: bool = false
var _endgame_transitioning: bool = false
var _in_capture_tour: bool = false
var _ai_cooldown: float = 0.0
var _current_match_id: String = ""
var _history_replay_mode: bool = false
var _last_opp_lit_node_id: String = ""
var _last_match_config: Dictionary = {"mode": "solo", "chapters": [], "dual": false}
var _hint_title: String = ""
var _hint_cancelable: bool = false
var _hint_cancel_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GameDB.clinical_theme
	get_tree().set_auto_accept_quit(false)

	engine = WhiteRoomEngine.new()
	ai_bot = WhiteRoomAiBot.new()
	net_mgr = NetMatchManager.new()
	net_mgr.name = "NetMatchManager"
	add_child(net_mgr)

	var capture_dir := _find_capture_arg()
	_in_capture_tour = not capture_dir.is_empty()

	_build_scene_hierarchy()
	_connect_all_signals()
	_sync_all_views(false)

	if _in_capture_tour:
		call_deferred("_run_screenshot_capture_tour", capture_dir)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_persist_before_leave("window_closed")
		if net_mgr != null:
			net_mgr.stop_session()
		get_tree().quit()


func _find_capture_arg() -> String:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		if all_args[i] == "--capture-screenshots" and i + 1 < all_args.size():
			return String(all_args[i + 1])
	return ""


func _get_local_player_id() -> String:
	if net_mgr != null and net_mgr.is_online():
		return net_mgr.local_player_id
	return "p1"


func _get_opponent_player_id() -> String:
	return "p2" if _get_local_player_id() == "p1" else "p1"


func _build_ui_context() -> Dictionary:
	return {
		"viewed_player_id": _get_local_player_id(),
		"last_match_config": _last_match_config.duplicate(true),
		"hand_sort_mode": hand_fan.get_sort_mode() if hand_fan != null else "default"
	}


func _persist_before_leave(reason: String) -> void:
	if _in_capture_tour or _history_replay_mode or engine == null:
		return
	var ph := engine.get_phase()
	if ph != "deck_box" and ph != "game_over":
		if net_mgr == null or not net_mgr.is_online():
			SaveManager.save_live_autosave(_current_match_id, engine, _build_ui_context())
		if MatchTelemetry.has_active_match():
			MatchTelemetry.finalize_match(engine, reason)


func _save_live_if_offline() -> void:
	if _in_capture_tour or _history_replay_mode or engine == null:
		return
	if net_mgr != null and net_mgr.is_online():
		return
	var ph := engine.get_phase()
	if ph != "deck_box" and ph != "game_over":
		SaveManager.save_live_autosave(_current_match_id, engine, _build_ui_context())


func _build_scene_hierarchy() -> void:
	bg_rect = ColorRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = TabletopShader
	bg_mat.set_shader_parameter("night_blend", 0.0)
	bg_mat.set_shader_parameter("chaos_pulse", 0.0)
	bg_mat.set_shader_parameter("role_aura_color", Color("#3B6480"))
	bg_rect.material = bg_mat
	add_child(bg_rect)

	table_root = Control.new()
	table_root.position = Vector2.ZERO
	table_root.size = Vector2(1920, 1080)
	table_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(table_root)

	top_bar = TopTracksBar.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1920, 68)
	top_bar.z_index = 50
	table_root.add_child(top_bar)

	hud = PlayerMonitorHud.new()
	hud.position = Vector2(18, 76)
	hud.size = Vector2(344, 620)
	table_root.add_child(hud)

	opponent_pod = OpponentHudLib.OpponentOverviewPod.new()
	opponent_pod.position = Vector2(18, 706)
	opponent_pod.size = Vector2(344, 358)
	opponent_pod.visible = false
	table_root.add_child(opponent_pod)

	for i in range(LEFT_PANEL_IDS.size()):
		var pid := LEFT_PANEL_IDS[i]
		var slot := AutonomyMatSlot.new()
		slot.position = Vector2(390, 80 + float(i) * 108.0)
		slot.size = Vector2(186, 96)
		table_root.add_child(slot)
		slot.setup_panel(pid)
		mat_slots[pid] = slot

	map_board = HospitalMapBoard.new()
	map_board.position = Vector2(592, 74)
	map_board.size = Vector2(736, 476)
	table_root.add_child(map_board)

	for i in range(RIGHT_PANEL_IDS.size()):
		var pid2 := RIGHT_PANEL_IDS[i]
		var slot2 := AutonomyMatSlot.new()
		slot2.position = Vector2(1344, 80 + float(i) * 108.0)
		slot2.size = Vector2(186, 96)
		table_root.add_child(slot2)
		slot2.setup_panel(pid2)
		mat_slots[pid2] = slot2

	blue_dock = BlueTableauDock.new()
	blue_dock.position = Vector2(390, 556)
	blue_dock.size = Vector2(1140, 120)
	table_root.add_child(blue_dock)

	right_rail = RightTacticalRail.new()
	right_rail.position = Vector2(1558, 76)
	right_rail.size = Vector2(344, 724)
	table_root.add_child(right_rail)

	action_feed = OpponentHudLib.ActionFeedPod.new()
	action_feed.position = Vector2(1558, 810)
	action_feed.size = Vector2(344, 254)
	action_feed.visible = false
	table_root.add_child(action_feed)

	hand_fan = HandFan.new()
	hand_fan.position = Vector2(390, 740)
	hand_fan.size = Vector2(1140, 340)
	hand_fan.z_index = 40
	table_root.add_child(hand_fan)

	opponent_drawer = OpponentHudLib.OpponentTableauDrawer.new()
	opponent_drawer.position = Vector2(384, 80)
	opponent_drawer.size = Vector2(1158, 604)
	opponent_drawer.z_index = 175
	opponent_drawer.visible = false
	table_root.add_child(opponent_drawer)

	map_hint_bar = Control.new()
	map_hint_bar.position = Vector2(710, 526)
	map_hint_bar.size = Vector2(500, 36)
	map_hint_bar.z_index = 95
	map_hint_bar.visible = false
	map_hint_bar.draw.connect(_draw_map_hint_bar)
	map_hint_bar.gui_input.connect(_on_map_hint_input)
	table_root.add_child(map_hint_bar)

	setup_view = SetupDraftView.new()
	setup_view.position = Vector2.ZERO
	setup_view.size = Vector2(1920, 1080)
	setup_view.z_index = 110
	setup_view.visible = false
	add_child(setup_view)

	prompt_tray = TraysLib.ClinicalPromptTray.new()
	add_child(prompt_tray)

	payment_bar = TraysLib.FloatingPaymentBar.new()
	payment_bar.z_index = 152
	add_child(payment_bar)

	batch_discard_bar = TraysLib.BatchDiscardBar.new()
	batch_discard_bar.z_index = 154
	add_child(batch_discard_bar)

	autonomy_popover = TraysLib.AutonomyPopover.new()
	add_child(autonomy_popover)

	bezier_arrow = BezierArrow.new()
	bezier_arrow.z_index = 156
	add_child(bezier_arrow)

	vfx = VfxDirector.new()
	add_child(vfx)
	vfx.bind_targets(bg_mat, table_root)

	archive_drawer = TraysLib.MilestonesAndArchiveDrawer.new()
	archive_drawer.z_index = 180
	add_child(archive_drawer)

	deck_box_view = DeckBoxView.new()
	deck_box_view.z_index = 190
	add_child(deck_box_view)

	endgame_view = EndgameView.new()
	endgame_view.z_index = 200
	endgame_view.visible = false
	add_child(endgame_view)

	codex_overlay = CodexOverlay.new()
	codex_overlay.z_index = 220
	codex_overlay.visible = false
	add_child(codex_overlay)

	quick_guide = QuickGuideOverlay.new()
	quick_guide.z_index = 235
	quick_guide.visible = false
	add_child(quick_guide)

	case_archive = CaseArchiveOverlay.new()
	case_archive.z_index = 238
	case_archive.visible = false
	add_child(case_archive)

	tutorial_overlay = TutorialOverlayScript.new()
	tutorial_overlay.z_index = 245
	tutorial_overlay.visible = false
	add_child(tutorial_overlay)


func _connect_all_signals() -> void:
	deck_box_view.start_match_requested.connect(_on_start_match_requested)
	deck_box_view.continue_match_requested.connect(func(): _load_and_enter_record("autosave_live"))
	deck_box_view.open_archive_requested.connect(func(): _open_case_archive())
	deck_box_view.open_codex_requested.connect(func(): codex_overlay.open_codex())
	deck_box_view.open_guide_requested.connect(func(): quick_guide.open_guide(false))
	deck_box_view.toggle_fullscreen_requested.connect(_toggle_window_fullscreen)
	deck_box_view.host_online_requested.connect(_on_host_online_requested)
	deck_box_view.join_online_requested.connect(_on_join_online_requested)
	deck_box_view.cancel_online_requested.connect(_on_cancel_online_requested)
	deck_box_view.launch_online_match_requested.connect(_on_launch_online_match_requested)

	net_mgr.lobby_state_changed.connect(func(st: Dictionary):
		deck_box_view.set_online_lobby_state(st)
	)
	net_mgr.match_started_on_client.connect(_on_online_match_started_on_client)
	net_mgr.client_state_received.connect(_on_online_client_state_received)
	net_mgr.remote_action_received.connect(_on_online_remote_action_received)
	net_mgr.connection_closed.connect(func(reason: String):
		vfx.spawn_floating_text(Vector2(960, 128), reason, GameDB.COL_HAZARD)
		deck_box_view.set_online_lobby_state(net_mgr.get_lobby_state_dict())
	)

	setup_view.draft_card_picked.connect(_on_setup_draft_picked)
	setup_view.loadout_changed.connect(_on_setup_loadout_changed)
	setup_view.loadout_confirmed.connect(_on_setup_loadout_confirmed)
	setup_view.peek_board_toggled.connect(func(_p: bool): _sync_all_views(false))
	setup_view.back_to_title_requested.connect(_on_back_to_box)
	setup_view.open_archive_requested.connect(func(): _open_case_archive())

	top_bar.quick_scout_route_pressed.connect(_on_quick_clue_scout_pressed)
	top_bar.quick_advance_chaos_pressed.connect(_on_quick_hazard_chaos_pressed)
	top_bar.open_milestones_pressed.connect(func(): _open_archive_drawer("milestones"))
	top_bar.open_played_pile_pressed.connect(func(): _open_archive_drawer("played"))
	top_bar.open_guide_pressed.connect(func(): quick_guide.open_guide(true))
	top_bar.open_archive_pressed.connect(func(): _open_case_archive())
	top_bar.undo_pressed.connect(_on_undo_pressed)
	top_bar.toggle_mute_pressed.connect(_on_toggle_mute)
	top_bar.toggle_fullscreen_pressed.connect(_toggle_window_fullscreen)
	top_bar.open_codex_pressed.connect(func(): codex_overlay.open_codex())
	top_bar.back_to_box_pressed.connect(_on_back_to_box)

	hud.role_skill_requested.connect(_on_role_skill_requested)
	hud.resource_chip_clicked.connect(_on_resource_chip_clicked)
	hud.resource_chip_drag_started.connect(_on_resource_chip_drag_started)
	hud.resource_chip_drag_updated.connect(_on_resource_chip_drag_updated)
	hud.resource_chip_drag_released.connect(_on_resource_chip_drag_released)
	hud.open_played_pile_requested.connect(func(): _open_archive_drawer("played"))
	hud.tag_filter_toggled.connect(_on_hud_tag_filter_toggled)
	hud.tag_hovered_changed.connect(_on_hud_tag_hovered_changed)

	opponent_pod.inspect_tableau_requested.connect(_on_inspect_opponent_tableau)
	opponent_drawer.closed.connect(func(): _update_hand_input_gate())

	for pid in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pid]
		slot.mat_clicked.connect(_on_autonomy_mat_clicked)

	autonomy_popover.visit_requested.connect(_on_autonomy_visit_requested)
	autonomy_popover.build_seat_requested.connect(_on_autonomy_build_seat_requested)
	autonomy_popover.closed.connect(func():
		for mk in mat_slots.keys():
			(mat_slots[mk] as AutonomyMatSlot).set_highlight("none")
	)

	map_board.map_node_clicked.connect(_on_map_node_clicked)

	blue_dock.blue_card_action_clicked.connect(_on_blue_card_action_clicked)
	blue_dock.item_tokens_redeem_clicked.connect(_on_item_tokens_redeem_clicked)

	right_rail.standard_action_clicked.connect(_on_standard_action_clicked)
	right_rail.open_milestones_drawer.connect(func(): _open_archive_drawer("milestones"))
	right_rail.open_discard_viewer.connect(func(): _open_archive_drawer("discard"))
	right_rail.pass_turn_clicked.connect(_on_pass_turn_clicked)

	hand_fan.card_hovered_changed.connect(_on_hand_card_hovered)
	hand_fan.card_clicked.connect(_on_hand_card_clicked)
	hand_fan.card_dropped_to_play.connect(_on_hand_card_dropped_to_play)
	hand_fan.card_dropped_to_discard.connect(_on_hand_card_dropped_to_discard)
	hand_fan.card_targeting_started.connect(_on_card_targeting_started)
	hand_fan.card_targeting_updated.connect(_on_card_targeting_updated)
	hand_fan.card_targeting_released.connect(_on_card_targeting_released)
	hand_fan.card_drag_state_changed.connect(_on_hand_card_drag_state_changed)
	hand_fan.card_interaction_cancelled.connect(func(_cid: String):
		vfx.set_drag_drop_zone(false)
		_clear_selection_and_targeting()
	)

	payment_bar.payment_adjusted.connect(_on_payment_adjusted)
	payment_bar.preset_requested.connect(_on_payment_preset_requested)
	payment_bar.confirm_play.connect(_on_payment_confirmed)
	payment_bar.cancel_play.connect(_clear_selection_and_targeting)

	batch_discard_bar.select_all_requested.connect(_on_batch_select_all)
	batch_discard_bar.clear_all_requested.connect(_on_batch_clear_all)
	batch_discard_bar.confirm_batch_discard.connect(_on_batch_confirm_discard)
	batch_discard_bar.cancel_batch_discard.connect(_exit_batch_discard_mode)

	prompt_tray.morning_draft_submitted.connect(_on_morning_draft_submitted)
	prompt_tray.morning_buy_submitted.connect(_on_morning_buy_submitted)
	prompt_tray.prompt_resolved.connect(_on_prompt_resolved)

	archive_drawer.milestone_claim_requested.connect(_on_milestone_claim_requested)
	archive_drawer.award_fund_requested.connect(_on_award_fund_requested)

	case_archive.load_record_requested.connect(_load_and_enter_record)
	case_archive.replay_history_requested.connect(_open_history_case_replay)
	case_archive.saved_notice.connect(func(msg: String):
		vfx.spawn_floating_text(Vector2(960, 108), msg, GameDB.COL_TEAL_BRIGHT)
	)
	case_archive.closed.connect(func():
		deck_box_view.queue_redraw()
		_update_hand_input_gate()
	)

	quick_guide.open_tutorial_requested.connect(func():
		tutorial_overlay.open_tutorial(true)
		_update_hand_input_gate()
	)
	quick_guide.closed.connect(func(): _update_hand_input_gate())
	codex_overlay.closed.connect(func(): _update_hand_input_gate())
	tutorial_overlay.finished.connect(func(): _update_hand_input_gate())

	endgame_view.play_again_requested.connect(func():
		_history_replay_mode = false
		if net_mgr != null and net_mgr.is_online():
			net_mgr.stop_session()
		_on_start_match_requested(
			String(_last_match_config["mode"]),
			_last_match_config["chapters"],
			bool(_last_match_config["dual"])
		)
	)
	endgame_view.back_to_box_requested.connect(_on_back_to_box)
	endgame_view.back_to_archive_requested.connect(func():
		_history_replay_mode = false
		endgame_view.visible = false
		deck_box_view.visible = true
		_open_case_archive("history")
	)


func _on_hud_tag_filter_toggled(tag_key: String) -> void:
	locked_tag_filter = tag_key
	var eff := locked_tag_filter
	hand_fan.set_highlighted_tag(eff)
	blue_dock.set_highlighted_tag(eff)


func _on_hud_tag_hovered_changed(tag_key: String) -> void:
	var eff := tag_key if not tag_key.is_empty() else locked_tag_filter
	hand_fan.set_highlighted_tag(eff)
	blue_dock.set_highlighted_tag(eff)


func _on_inspect_opponent_tableau() -> void:
	var opp_id := _get_opponent_player_id()
	var opp_p := engine.get_player(opp_id)
	if opp_p.is_empty():
		return
	if opponent_drawer.visible:
		opponent_drawer.call("close_drawer")
	else:
		opponent_drawer.call("open_for_opponent", opp_p)
	_update_hand_input_gate()


func _toggle_window_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cur_mode := DisplayServer.window_get_mode()
	if cur_mode >= DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var scr := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(scr)
		var target_w := mini(1600, usable.size.x - 40)
		var target_h := int(round(float(target_w) * 9.0 / 16.0))
		if target_h > usable.size.y - 48:
			target_h = usable.size.y - 48
			target_w = int(round(float(target_h) * 16.0 / 9.0))
		DisplayServer.window_set_size(Vector2i(target_w, target_h))
		DisplayServer.window_set_position(usable.position + (usable.size - Vector2i(target_w, target_h)) / 2)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	top_bar.sync_bar({"is_fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN})
	_sync_board_and_hud_only()
	deck_box_view.queue_redraw()


func _update_hand_input_gate() -> void:
	if hand_fan == null:
		return
	var tray_blocking := false
	if prompt_tray != null and prompt_tray.visible:
		tray_blocking = not bool(prompt_tray.call("is_minimized"))
	var modal_blocking: bool = (
		deck_box_view.visible
		or (setup_view.visible and not setup_view.peeking_board)
		or tray_blocking
		or archive_drawer.visible
		or case_archive.visible
		or codex_overlay.visible
		or endgame_view.visible
		or quick_guide.visible
		or tutorial_overlay.visible
		or autonomy_popover.visible
	)
	hand_fan.input_enabled = not modal_blocking


func _process(delta: float) -> void:
	_update_hand_input_gate()
	if right_rail != null and hand_fan != null:
		var srect := right_rail.get_shred_global_rect()
		hand_fan.set_shred_rect(srect)
		var mpos := get_global_mouse_position()
		right_rail.set_shred_hovered(hand_fan.input_enabled and (not _batch_discard_mode) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and srect.has_point(mpos))

	if _night_animating or _endgame_transitioning or _history_replay_mode:
		return

	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_step_ai_if_needed(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			_toggle_window_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F5:
			if not deck_box_view.visible and not endgame_view.visible and (net_mgr == null or not net_mgr.is_online()):
				var qres := SaveManager.save_quicksave(_current_match_id, engine, _build_ui_context())
				if bool(qres.get("ok", false)):
					Sfx.play_stamp()
					vfx.spawn_floating_text(Vector2(960, 108), "已保存快速病历 · F5", GameDB.COL_TEAL_BRIGHT)
				else:
					Sfx.play_error()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F9:
			if net_mgr == null or not net_mgr.is_online():
				_load_and_enter_record("quicksave")
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_TAB:
			if hand_fan != null and hand_fan.visible and hand_fan.input_enabled:
				Sfx.play_card_hover(0.08)
				hand_fan.set_grid_expanded(not hand_fan.is_grid_expanded())
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if opponent_drawer != null and opponent_drawer.visible:
			Sfx.play_button()
			opponent_drawer.call("close_drawer")
			return
		if _batch_discard_mode:
			Sfx.play_button()
			_exit_batch_discard_mode()
			return
		if _board_pick_mode == "clue_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			Sfx.play_button()
			_clear_selection_and_targeting()
			_sync_all_views(false)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if tutorial_overlay.visible:
			tutorial_overlay.mark_completed()
			tutorial_overlay.visible = false
		elif case_archive.visible:
			case_archive.visible = false
			deck_box_view.queue_redraw()
		elif quick_guide.visible:
			quick_guide.close_guide()
		elif codex_overlay.visible:
			codex_overlay.visible = false
		elif archive_drawer.visible:
			archive_drawer.visible = false
		elif opponent_drawer != null and opponent_drawer.visible:
			opponent_drawer.call("close_drawer")
		elif autonomy_popover.visible:
			autonomy_popover.visible = false
		elif hand_fan != null and hand_fan.is_grid_expanded():
			hand_fan.close_grid_view()
		elif _batch_discard_mode:
			_exit_batch_discard_mode()
		elif _board_pick_mode == "clue_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			_clear_selection_and_targeting()
			_sync_all_views(false)


# ==================== 病历存取与历史结案回放 ====================

func _open_case_archive(default_tab: String = "") -> void:
	var eng_ref: WhiteRoomEngine = null if (deck_box_view.visible or _history_replay_mode or (net_mgr != null and net_mgr.is_online())) else engine
	case_archive.open_archive(eng_ref, _current_match_id, _build_ui_context(), default_tab)
	_update_hand_input_gate()


func _load_and_enter_record(record_key: String) -> void:
	var loaded := SaveManager.load_record_bundle(record_key)
	if not bool(loaded.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 128), String(loaded.get("reason", "病历不存在")), GameDB.COL_HAZARD)
		return

	if not deck_box_view.visible and engine.get_phase() != "deck_box" and engine.get_phase() != "game_over":
		SaveManager.save_before_load_backup(_current_match_id, engine, _build_ui_context())

	if net_mgr != null and net_mgr.is_online():
		net_mgr.stop_session()

	var canon: Dictionary = loaded["canonical_state"]
	var undo_t: Array = loaded.get("undo_tail", [])
	if not engine.load_canonical_state(canon, undo_t):
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 128), "病历状态恢复失败", GameDB.COL_HAZARD)
		return

	_history_replay_mode = false
	_current_match_id = String(loaded.get("match_id", ""))
	if _current_match_id.is_empty():
		_current_match_id = "m_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 0))]

	var u_ctx: Dictionary = loaded.get("ui_context", {})
	if u_ctx.has("last_match_config") and typeof(u_ctx["last_match_config"]) == TYPE_DICTIONARY:
		_last_match_config = (u_ctx["last_match_config"] as Dictionary).duplicate(true)
	else:
		_last_match_config = {
			"mode": String(engine.state.get("mode", "solo")),
			"chapters": (loaded.get("meta", {}) as Dictionary).get("enabled_chapter_keys", []),
			"dual": bool(engine.state.get("dualRoleMode", false))
		}

	viewed_player_id = "p1"
	_last_opp_lit_node_id = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	case_archive.visible = false
	deck_box_view.visible = false
	endgame_view.visible = false
	if opponent_drawer != null:
		opponent_drawer.visible = false
	vfx.clear_transient_fx()

	MatchTelemetry.resume_from_loaded_save(engine, record_key)
	var notice := String(loaded.get("notice", ""))
	if not notice.is_empty():
		vfx.spawn_floating_text(Vector2(960, 108), notice, GameDB.COL_AMBER)
	else:
		Sfx.play_stamp()
		vfx.spawn_floating_text(Vector2(960, 108), "已载入病历档案", GameDB.COL_TEAL_BRIGHT)
	_sync_all_views(false)


func _open_history_case_replay(record_key: String) -> void:
	var loaded := SaveManager.load_record_bundle(record_key)
	if not bool(loaded.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 128), String(loaded.get("reason", "无法打开结案档案")), GameDB.COL_HAZARD)
		return
	var hist_eng := WhiteRoomEngine.new()
	if not hist_eng.load_canonical_state(loaded["canonical_state"], []):
		Sfx.play_error()
		return
	case_archive.visible = false
	_history_replay_mode = true
	var p1_roles: Array = hist_eng.get_player("p1").get("roleIds", ["R01"])
	var escaped_ok := bool(hist_eng.state.get("escapeSucceeded", false))
	var result_payload := {
		"mode": String(hist_eng.state.get("mode", "solo")),
		"escaped": escaped_ok,
		"day": int(hist_eng.state.get("day", 1)),
		"tracks": hist_eng.state.get("tracks", {}),
		"primary_role_id": String(p1_roles[0]) if not p1_roles.is_empty() else "R01"
	}
	var all_sc := hist_eng.compute_all_scores()
	endgame_view.show_results(result_payload, all_sc, hist_eng.state, {
		"is_history": true,
		"record_key": record_key,
		"meta": loaded.get("meta", {})
	})
	_update_hand_input_gate()


# ==================== 联机对战大厅与权威同步 ====================

func _on_host_online_requested(port: int, selected_chapters: Array, dual_role: bool) -> void:
	_last_match_config = {
		"mode": "pvp",
		"chapters": selected_chapters.duplicate(),
		"dual": dual_role
	}
	net_mgr.host_room(port, selected_chapters, dual_role)
	deck_box_view.set_online_lobby_state(net_mgr.get_lobby_state_dict())


func _on_join_online_requested(address: String) -> void:
	net_mgr.join_room(address)
	deck_box_view.set_online_lobby_state(net_mgr.get_lobby_state_dict())


func _on_cancel_online_requested() -> void:
	net_mgr.stop_session("已关闭联机房间")
	deck_box_view.set_online_lobby_state(net_mgr.get_lobby_state_dict())


func _on_launch_online_match_requested() -> void:
	if not net_mgr.is_host() or not net_mgr.peer_connected:
		Sfx.play_error()
		return
	var chaps: Array = net_mgr.match_config.get("chapters", _last_match_config.get("chapters", []))
	var dual: bool = bool(net_mgr.match_config.get("dual", _last_match_config.get("dual", false)))
	_last_match_config = {"mode": "pvp", "chapters": chaps.duplicate(), "dual": dual}
	viewed_player_id = "p1"
	_history_replay_mode = false
	_last_opp_lit_node_id = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false

	engine.start_new_match("pvp", chaps, dual)
	engine.pop_visual_events()
	_current_match_id = "m_online_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 0))]
	MatchTelemetry.begin_match(engine)
	net_mgr.broadcast_match_start_from_host(engine, _last_match_config)

	vfx.clear_transient_fx()
	deck_box_view.visible = false
	endgame_view.visible = false
	_sync_all_views(false)


func _on_online_match_started_on_client(redacted_state: Dictionary, cfg: Dictionary) -> void:
	_last_match_config = cfg.duplicate(true)
	_history_replay_mode = false
	viewed_player_id = "p2"
	_last_opp_lit_node_id = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	engine.load_canonical_state(redacted_state, [])
	_current_match_id = "m_client_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 0))]
	vfx.clear_transient_fx()
	deck_box_view.visible = false
	endgame_view.visible = false
	_sync_all_views(false)


func _on_online_client_state_received(redacted_state: Dictionary, visual_events: Array, action_result: Dictionary) -> void:
	if not bool(action_result.get("ok", true)) and String(action_result.get("actor_id", "")) == "p2":
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 420), String(action_result.get("reason", "操作未生效")), GameDB.COL_HAZARD)
	engine.load_canonical_state(redacted_state, [])
	_play_event_list(visual_events, Vector2(960, 360))
	if not _night_animating:
		_sync_all_views(true)


func _on_online_remote_action_received(player_id: String, action_name: String, payload: Dictionary) -> void:
	if not net_mgr.is_host():
		return
	var res := _dispatch_engine_action(player_id, action_name, payload)
	res["actor_id"] = player_id
	var evs := engine.pop_visual_events()
	net_mgr.broadcast_state_from_host(engine, evs, res)
	_play_event_list(evs, opponent_pod.global_position + opponent_pod.size * 0.5)
	if not _night_animating:
		_sync_all_views(true)


func _dispatch_engine_action(pid: String, action_name: String, payload: Dictionary) -> Dictionary:
	match action_name:
		"submit_draft_pick":
			return engine.submit_draft_pick(pid, String(payload.get("item_id", "")))
		"confirm_setup_loadout":
			return engine.confirm_setup_loadout(pid, payload.get("role_ids", []), payload.get("talent_ids", []), payload.get("keep_card_ids", []))
		"submit_morning_draft_pick":
			return engine.submit_morning_draft_pick(pid, String(payload.get("card_id", "")))
		"submit_morning_buy":
			return engine.submit_morning_buy(pid, payload.get("card_ids", []))
		"resolve_pending_prompt":
			return engine.resolve_pending_prompt(payload)
		"perform_batch_discard_cards":
			return engine.perform_batch_discard_cards(pid, payload.get("card_ids", []))
		"play_card":
			return engine.play_card(pid, String(payload.get("card_id", "")), payload.get("plan", {}))
		"advance_route_with_clues":
			return engine.advance_route_with_clues(pid, String(payload.get("node_id", "")))
		"advance_chaos_with_hazards":
			return engine.advance_chaos_with_hazards(pid)
		"visit_autonomy_panel":
			return engine.visit_autonomy_panel(pid, String(payload.get("panel_id", "")), String(payload.get("pay_mode", "opp")))
		"build_panel_seat":
			return engine.build_panel_seat(pid, String(payload.get("panel_id", "")), String(payload.get("pay_mode", "primary")))
		"activate_role_action":
			return engine.activate_role_action(pid, String(payload.get("role_id", "")))
		"activate_blue_card":
			return engine.activate_blue_card(pid, String(payload.get("card_id", "")))
		"redeem_item_tokens":
			return engine.redeem_item_tokens(pid, String(payload.get("card_id", "")))
		"perform_standard_action":
			return engine.perform_standard_action(pid, String(payload.get("action_key", "")), String(payload.get("node_id", "")))
		"pass_turn":
			return engine.pass_turn(pid)
		"claim_milestone":
			return engine.claim_milestone(pid, String(payload.get("ms_id", "")))
		"fund_award":
			return engine.fund_award(pid, String(payload.get("aw_id", "")))
	return {"ok": false, "reason": "未知联机动作"}


# ==================== 开局、苏醒演出与病房门转场 ====================

func _on_start_match_requested(mode: String, selected_chapters: Array, dual_role: bool) -> void:
	if net_mgr != null and net_mgr.is_online() and mode != "pvp":
		net_mgr.stop_session()
	_last_match_config = {
		"mode": mode,
		"chapters": selected_chapters.duplicate(),
		"dual": dual_role
	}
	_history_replay_mode = false
	viewed_player_id = "p1"
	_last_opp_lit_node_id = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	if opponent_drawer != null:
		opponent_drawer.visible = false

	var do_switch := func() -> void:
		SaveManager.clear_morning_checkpoints_for_new_match()
		engine.start_new_match(mode, selected_chapters, dual_role)
		engine.pop_visual_events()
		_current_match_id = "m_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 0))]
		MatchTelemetry.begin_match(engine)
		_save_live_if_offline()
		vfx.clear_transient_fx()
		deck_box_view.visible = false
		endgame_view.visible = false
		_sync_all_views(false)

	if _in_capture_tour or DisplayServer.get_name() == "headless":
		do_switch.call()
	else:
		vfx.play_hospital_awakening(do_switch)


func _on_back_to_box() -> void:
	Sfx.play_button()
	_persist_before_leave("returned_to_menu")
	if net_mgr != null and net_mgr.is_online():
		net_mgr.stop_session()
	_history_replay_mode = false
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	endgame_view.visible = false
	setup_view.visible = false
	prompt_tray.visible = false
	archive_drawer.visible = false
	case_archive.visible = false
	if opponent_drawer != null:
		opponent_drawer.visible = false
	deck_box_view.reset_to_root()
	deck_box_view.visible = true
	_update_hand_input_gate()


func _get_human_setup_actor_id() -> String:
	return _get_local_player_id()


func _on_setup_draft_picked(item_id: String) -> void:
	var actor_id := _get_human_setup_actor_id()
	if net_mgr != null and net_mgr.is_client():
		setup_view.set_waiting_opponent(true)
		net_mgr.send_action_to_host("submit_draft_pick", {"item_id": item_id})
		return

	var res := engine.submit_draft_pick(actor_id, item_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "无法选择")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "setup_draft_pick", {"player_id": actor_id, "item_id": item_id})
	_save_live_if_offline()
	_play_event_list(evs)
	_sync_all_views(true)


func _on_setup_loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> void:
	var actor_id := _get_human_setup_actor_id()
	var prev := engine.preview_setup_loadout(actor_id, role_ids, talent_ids, keep_card_ids)
	setup_view.update_preview_result(prev)
	if prev.has("player") and typeof(prev["player"]) == TYPE_DICTIONARY:
		var preview_p: Dictionary = prev["player"]
		var other_p := engine.get_player(_get_opponent_player_id())
		hud.update_hud(preview_p, other_p, actor_id, actor_id, String(engine.state.get("mode", "solo")) != "solo", {
			"psy_rate": 2,
			"trust_rate": 3,
			"autonomy_limit": 2
		})


func _on_setup_loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> void:
	var actor_id := _get_human_setup_actor_id()
	if net_mgr != null and net_mgr.is_client():
		setup_view.set_waiting_opponent(true)
		net_mgr.send_action_to_host("confirm_setup_loadout", {
			"role_ids": role_ids,
			"talent_ids": talent_ids,
			"keep_card_ids": keep_card_ids
		})
		return

	var res := engine.confirm_setup_loadout(actor_id, role_ids, talent_ids, keep_card_ids)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "尚未选定角色与天赋")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()

	viewed_player_id = _get_local_player_id()
	MatchTelemetry.record_setup_confirmed(engine, actor_id, role_ids, talent_ids, keep_card_ids)
	var next_ph := engine.get_phase()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not next_ph.begins_with("setup_") and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour:
		SaveManager.save_morning_checkpoint(_current_match_id, 1, engine, _build_ui_context())
	_save_live_if_offline()

	if not _in_capture_tour and DisplayServer.get_name() != "headless" and not next_ph.begins_with("setup_"):
		var on_door_mid := func() -> void:
			_play_event_list(evs)
			_sync_all_views(true)
		var on_door_done := func() -> void:
			if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null:
				tutorial_overlay.open_tutorial(false)
				_update_hand_input_gate()
		vfx.play_ward_door_transition(int(engine.state.get("day", 1)), on_door_mid, on_door_done)
	else:
		_play_event_list(evs)
		_sync_all_views(true)


# ==================== 晨间与待决子步骤交互 ====================

func _get_human_morning_actor_id() -> String:
	return _get_local_player_id()


func _on_morning_draft_submitted(card_id: String) -> void:
	var actor_id := _get_human_morning_actor_id()
	if net_mgr != null and net_mgr.is_client():
		prompt_tray.visible = false
		net_mgr.send_action_to_host("submit_morning_draft_pick", {"card_id": card_id})
		return

	var res := engine.submit_morning_draft_pick(actor_id, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "morning_draft_pick", {"player_id": actor_id, "card_id": card_id})
	_save_live_if_offline()
	_play_event_list(evs)
	_sync_all_views(true)


func _on_morning_buy_submitted(card_ids: Array) -> void:
	var actor_id := _get_human_morning_actor_id()
	var pre_cands: Array = (engine.get_player(actor_id).get("morningCandidates", []) as Array).duplicate()
	if net_mgr != null and net_mgr.is_client():
		prompt_tray.visible = false
		net_mgr.send_action_to_host("submit_morning_buy", {"card_ids": card_ids})
		return

	var res := engine.submit_morning_buy(actor_id, card_ids)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "体力不足")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_morning_buy(engine, actor_id, pre_cands, card_ids)
	if engine.get_phase() == "day_action" and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour:
		SaveManager.save_morning_checkpoint(_current_match_id, int(engine.state.get("day", 1)), engine, _build_ui_context())
	_save_live_if_offline()
	_play_event_list(evs)
	_sync_all_views(true)


func _on_prompt_resolved(payload: Dictionary) -> void:
	if net_mgr != null and net_mgr.is_client():
		prompt_tray.visible = false
		net_mgr.send_action_to_host("resolve_pending_prompt", payload)
		return

	var res := engine.resolve_pending_prompt(payload)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "选择无效")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "resolve_prompt", payload)
	_save_live_if_offline()
	_play_event_list(evs)
	_sync_all_views(true)


# ==================== 批量多选舍弃手牌 ====================

func _enter_batch_discard_mode() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		Sfx.play_error()
		return
	var p := engine.get_player(pid)
	var hand_arr: Array = p.get("hand", [])
	if hand_arr.is_empty():
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), "当前没有手牌可舍弃", GameDB.COL_HAZARD)
		return

	_clear_selection_and_targeting()
	_batch_discard_mode = true
	_batch_discard_ids.clear()
	_sync_batch_discard_ui()


func _exit_batch_discard_mode() -> void:
	if not _batch_discard_mode and (batch_discard_bar == null or not batch_discard_bar.visible):
		return
	_batch_discard_mode = false
	_batch_discard_ids.clear()
	if batch_discard_bar != null:
		batch_discard_bar.visible = false
	if hand_fan != null:
		hand_fan.set_batch_select_mode(false, [])
	_sync_board_and_hud_only()


func _sync_batch_discard_ui() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		_exit_batch_discard_mode()
		return
	var p := engine.get_player(pid)
	var hand_arr: Array = p.get("hand", [])
	var std_cfg: Dictionary = GameDB.balance.get("standardActions", {})
	var sta_per := int(std_cfg.get("discardCardStaminaGain", GameDB.balance.get("discardCardStaminaGain", 1)))
	hand_fan.set_batch_select_mode(true, _batch_discard_ids)
	batch_discard_bar.open_bar(_batch_discard_ids.size(), hand_arr.size(), sta_per)
	right_rail.batch_discard_active = true
	right_rail.queue_redraw()


func _on_batch_select_all() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		return
	_batch_discard_ids.clear()
	for cid in engine.get_player(pid).get("hand", []):
		_batch_discard_ids.append(String(cid))
	_sync_batch_discard_ui()


func _on_batch_clear_all() -> void:
	_batch_discard_ids.clear()
	_sync_batch_discard_ui()


func _on_batch_confirm_discard() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or _batch_discard_ids.is_empty():
		Sfx.play_error()
		return
	var chosen := _batch_discard_ids.duplicate()
	_exit_batch_discard_mode()
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_batch_discard_cards", {"card_ids": chosen})
		return

	var res := engine.perform_batch_discard_cards(pid, chosen)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), String(res.get("reason", "无法舍弃")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	var std_cfg: Dictionary = GameDB.balance.get("standardActions", {})
	var sta_per := int(std_cfg.get("discardCardStaminaGain", 1))
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_cards_discarded_for_stamina(engine, pid, chosen, chosen.size() * sta_per)
	_save_live_if_offline()
	_play_event_list(evs, right_rail.get_shred_global_rect().get_center())
	_sync_all_views(true)


# ==================== 手牌悬停双向抵扣共鸣、拖牌与混合支付 ====================

func _current_human_turn_player_id() -> String:
	var act := engine.get_active_player_id()
	var local_id := _get_local_player_id()
	var mode := String(engine.state.get("mode", "solo"))
	if mode == "vs_ai" and act == "p2":
		return ""
	if net_mgr != null and net_mgr.is_online() and act != local_id:
		return ""
	return act


func _on_hand_card_hovered(card_id: String) -> void:
	hovered_hand_card_id = card_id
	if hud == null:
		return
	if card_id.is_empty():
		if selected_hand_card_id.is_empty():
			hud.clear_hovered_card_payment_preview()
		return
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	if cdef.is_empty():
		hud.clear_hovered_card_payment_preview()
		return
	var chk := engine.can_play_card(viewed_player_id, card_id)
	var plan: Dictionary = chk.get("auto_plan", {})
	if selected_hand_card_id == card_id and not current_payment_plan.is_empty():
		plan = current_payment_plan.get("plan", plan)
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), plan)


func _on_hand_card_drag_state_changed(card_id: String, dragging: bool, _pointer_pos: Vector2, in_play_zone: bool, in_shred_zone: bool) -> void:
	if not dragging or card_id.is_empty():
		vfx.set_drag_drop_zone(false)
		return
	var pid := _current_human_turn_player_id()
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var cname := String(cdef.get("name", card_id))
	var cost_txt := "消耗 %d 体力" % int(cdef.get("cost", 0))
	if not pid.is_empty():
		var chk := engine.can_play_card(pid, card_id)
		if bool(chk.get("ok", false)):
			var ap: Dictionary = chk.get("auto_plan", {})
			var psy_u := int(ap.get("psy", 0))
			var tr_u := int(ap.get("trust", 0))
			cost_txt = "实付 %d 体力" % int(ap.get("stamina", chk.get("effective_cost", 0)))
			if psy_u > 0:
				cost_txt += " + %d 异能" % psy_u
			if tr_u > 0:
				cost_txt += " + %d 信任" % tr_u
		else:
			cost_txt = String(chk.get("reason", "条件未满足"))
	vfx.set_drag_drop_zone(true, cname, cost_txt, in_play_zone, in_shred_zone)


func _on_hand_card_clicked(card_id: String, card_global_pos: Vector2) -> void:
	if _batch_discard_mode:
		Sfx.play_chip_clink(0)
		if _batch_discard_ids.has(card_id):
			_batch_discard_ids.erase(card_id)
		else:
			_batch_discard_ids.append(card_id)
		_sync_batch_discard_ui()
		return

	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		Sfx.play_error()
		return

	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(card_global_pos + Vector2(0, -40), String(chk.get("reason", "当前不可打出")), GameDB.COL_HAZARD)
		return

	var t_mode := String(chk.get("target_mode", "none"))
	if selected_hand_card_id == card_id and (t_mode == "none" or t_mode.is_empty()):
		var cur_p: Dictionary = current_payment_plan.get("plan", chk.get("auto_plan", {}))
		if hand_fan.is_grid_expanded():
			hand_fan.close_grid_view()
		_execute_play_card(pid, card_id, cur_p, card_global_pos, Vector2(960, 520))
		return

	selected_hand_card_id = card_id
	selected_card_target_mode = t_mode
	hand_fan.set_selected_card(card_id)

	var auto_p: Dictionary = chk.get("auto_plan", {"stamina": 0, "psy": 0, "trust": 0})
	var plan_res := engine.compute_payment_plan(pid, card_id, int(auto_p.get("psy", 0)), int(auto_p.get("trust", 0)))
	current_payment_plan = plan_res

	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), plan_res.get("plan", auto_p))
	payment_bar.open_for_card(
		card_id,
		String(cdef.get("name", card_id)),
		chk,
		plan_res
	)

	if selected_card_target_mode != "none":
		if hand_fan.is_grid_expanded():
			hand_fan.close_grid_view()
		_board_pick_mode = "card_target"
		var outer_only := (selected_card_target_mode == "map_outer" or selected_card_target_mode == "outer_map_node")
		var legal := engine.get_legal_map_nodes(pid, outer_only)
		var auth_boost := int(cdef.get("immediateEffect", {}).get("advanceAuthority", 0))
		map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]) + auth_boost)
		_show_map_hint("已选中《%s》 · 点击发光房间直接打出" % String(cdef.get("name", "")), true)
	else:
		if _board_pick_mode == "card_target":
			_board_pick_mode = "none"
			map_board.clear_selectable_nodes()
			map_hint_bar.visible = false


func _on_payment_adjusted(psy_units: int, trust_units: int, _prefer_changed: String = "psy") -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or selected_hand_card_id.is_empty():
		return
	var plan_res := engine.compute_payment_plan(pid, selected_hand_card_id, psy_units, trust_units)
	current_payment_plan = plan_res
	payment_bar.update_plan(plan_res)
	var cdef: Dictionary = GameDB.cards_by_id.get(selected_hand_card_id, {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), plan_res.get("plan", {}))


func _on_payment_preset_requested(preset_mode: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or selected_hand_card_id.is_empty():
		return
	var plan_res: Dictionary = {}
	if preset_mode == "pure_stamina":
		plan_res = engine.compute_payment_plan(pid, selected_hand_card_id, 0, 0)
	else:
		var chk := engine.can_play_card(pid, selected_hand_card_id)
		var ap: Dictionary = chk.get("auto_plan", {})
		plan_res = engine.compute_payment_plan(pid, selected_hand_card_id, int(ap.get("psy", 0)), int(ap.get("trust", 0)))
	current_payment_plan = plan_res
	payment_bar.update_plan(plan_res)
	var cdef: Dictionary = GameDB.cards_by_id.get(selected_hand_card_id, {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), plan_res.get("plan", {}))


func _on_payment_confirmed(card_id: String, plan_wrapper: Dictionary) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		return
	if hand_fan.is_grid_expanded():
		hand_fan.close_grid_view()
	var from_pos := hand_fan.get_card_global_pos(card_id)
	var clean_plan: Dictionary = plan_wrapper.get("plan", plan_wrapper)
	_execute_play_card(pid, card_id, clean_plan, from_pos, Vector2(960, 520))


func _on_hand_card_dropped_to_play(card_id: String, drop_global_pos: Vector2) -> void:
	vfx.set_drag_drop_zone(false)
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		_sync_all_views(false)
		return
	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(drop_global_pos, String(chk.get("reason", "当前不可打出")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	var plan: Dictionary = chk.get("auto_plan", {})
	if selected_hand_card_id == card_id and not current_payment_plan.is_empty() and bool(current_payment_plan.get("valid", false)):
		plan = current_payment_plan.get("plan", plan)
	_execute_play_card(pid, card_id, plan, drop_global_pos, Vector2(960, 500))


func _on_hand_card_dropped_to_discard(card_id: String) -> void:
	vfx.set_drag_drop_zone(false)
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		_sync_all_views(false)
		return
	_clear_selection_and_targeting()
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_batch_discard_cards", {"card_ids": [card_id]})
		return

	var res := engine.perform_batch_discard_cards(pid, [card_id])
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), String(res.get("reason", "无法舍弃")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	Sfx.play_stamp()
	var std_cfg: Dictionary = GameDB.balance.get("standardActions", {})
	var sta_per := int(std_cfg.get("discardCardStaminaGain", 1))
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_cards_discarded_for_stamina(engine, pid, [card_id], sta_per)
	_save_live_if_offline()
	_play_event_list(evs, right_rail.get_shred_global_rect().get_center())
	_sync_all_views(true)


func _on_card_targeting_started(card_id: String, anchor_global_pos: Vector2, target_mode: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		hand_fan.cancel_interaction()
		return
	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(anchor_global_pos, String(chk.get("reason", "当前不可打出")), GameDB.COL_HAZARD)
		hand_fan.cancel_interaction()
		return

	_targeting_card_id = card_id
	_targeting_anchor_pos = anchor_global_pos
	_targeting_mode = target_mode
	var outer_only := (target_mode == "map_outer" or target_mode == "outer_map_node")
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var auth_boost := int(cdef.get("immediateEffect", {}).get("advanceAuthority", 0))
	var legal := engine.get_legal_map_nodes(pid, outer_only)
	map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]) + auth_boost)
	bezier_arrow.show_arrow(anchor_global_pos, get_global_mouse_position(), false, "拖至发光房间点亮")


func _on_card_targeting_updated(_card_id: String, pointer_global_pos: Vector2) -> void:
	if _targeting_card_id.is_empty():
		return
	var hit_nid := map_board.get_node_at_global_pos(pointer_global_pos)
	if not hit_nid.is_empty() and map_board.is_node_selectable(hit_nid):
		var snap_pos := map_board.get_node_global_pos(hit_nid)
		var summary := map_board.get_node_summary_text(hit_nid)
		bezier_arrow.show_arrow(_targeting_anchor_pos, snap_pos, true, summary)
	else:
		bezier_arrow.show_arrow(_targeting_anchor_pos, pointer_global_pos, false, "瞄准发光房间节点")


func _on_card_targeting_released(card_id: String, pointer_global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	bezier_arrow.hide_arrow()
	var hit_nid := map_board.get_node_at_global_pos(pointer_global_pos)
	var start_pt := _targeting_anchor_pos
	_targeting_card_id = ""
	if pid.is_empty() or hit_nid.is_empty() or not map_board.is_node_selectable(hit_nid):
		map_board.clear_selectable_nodes()
		_sync_all_views(false)
		return

	var chk := engine.can_play_card(pid, card_id)
	var plan: Dictionary = chk.get("auto_plan", {}).duplicate()
	if selected_hand_card_id == card_id and not current_payment_plan.is_empty() and bool(current_payment_plan.get("valid", false)):
		plan = current_payment_plan.get("plan", plan).duplicate()
	plan["target_node_id"] = hit_nid
	_execute_play_card(pid, card_id, plan, start_pt, map_board.get_node_global_pos(hit_nid))


func _execute_play_card(pid: String, card_id: String, plan: Dictionary, from_pos: Vector2, landing_pos: Vector2) -> void:
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var ctype := String(cdef.get("type", "green"))
	var pre_chk := engine.can_play_card(pid, card_id)
	var eff_cost := int(pre_chk.get("effective_cost", cdef.get("cost", 0)))
	var over_v := int(current_payment_plan.get("overpaid", 0))
	_clear_selection_and_targeting()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("play_card", {"card_id": card_id, "plan": plan})
		return

	var res := engine.play_card(pid, card_id, plan)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(landing_pos, String(res.get("reason", "打出失败")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return

	var dest_pos := landing_pos
	if ctype == "blue":
		dest_pos = blue_dock.global_position + blue_dock.size * 0.5
	elif ctype == "red":
		dest_pos = hud.global_position + Vector2(240, 580)

	Sfx.play_card_slap(ctype)
	vfx.spawn_card_flight(cdef, from_pos, dest_pos)
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_card_played(engine, pid, card_id, plan, eff_cost, over_v)
	_save_live_if_offline()
	_play_event_list(evs, dest_pos)
	_sync_all_views(true)


func _clear_selection_and_targeting() -> void:
	selected_hand_card_id = ""
	selected_card_target_mode = "none"
	current_payment_plan.clear()
	_targeting_card_id = ""
	_dragging_chip_res = ""
	if hud != null:
		hud.clear_hovered_card_payment_preview()
	if vfx != null:
		vfx.set_drag_drop_zone(false)
	if payment_bar != null:
		payment_bar.visible = false
	if bezier_arrow != null:
		bezier_arrow.hide_arrow()
	if hand_fan != null:
		hand_fan.set_selected_card("")
	if _board_pick_mode == "card_target" or _board_pick_mode == "clue_scout":
		_board_pick_mode = "none"
	if _board_pick_mode != "prompt_map":
		if map_board != null:
			map_board.clear_selectable_nodes()
		if map_hint_bar != null:
			map_hint_bar.visible = false


# ==================== 地图直点前线探路、筹码拖拽、话事人与日常行动 ====================

func _on_map_node_clicked(node_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		return

	if _board_pick_mode == "prompt_map":
		if net_mgr != null and net_mgr.is_client():
			net_mgr.send_action_to_host("resolve_pending_prompt", {"node_id": node_id})
			return
		var res := engine.resolve_pending_prompt({"node_id": node_id})
		if bool(res.get("ok", false)):
			var evs := engine.pop_visual_events()
			if net_mgr != null and net_mgr.is_host():
				net_mgr.broadcast_state_from_host(engine, evs, res)
			MatchTelemetry.record_action(engine, "light_map_prompt", {"node_id": node_id})
			_save_live_if_offline()
			_play_event_list(evs, map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
		return

	if _board_pick_mode == "clue_scout":
		_board_pick_mode = "none"
		map_hint_bar.visible = false
		if net_mgr != null and net_mgr.is_client():
			net_mgr.send_action_to_host("advance_route_with_clues", {"node_id": node_id})
			return
		var res2 := engine.advance_route_with_clues(pid, node_id)
		if bool(res2.get("ok", false)):
			var evs2 := engine.pop_visual_events()
			if net_mgr != null and net_mgr.is_host():
				net_mgr.broadcast_state_from_host(engine, evs2, res2)
			MatchTelemetry.record_action(engine, "scout_with_clues", {"node_id": node_id})
			_save_live_if_offline()
			_play_event_list(evs2, map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
			_sync_all_views(false)
		return

	if _board_pick_mode == "card_target" and not selected_hand_card_id.is_empty():
		var plan: Dictionary = current_payment_plan.get("plan", {}).duplicate()
		plan["target_node_id"] = node_id
		var from_pt := hand_fan.get_card_global_pos(selected_hand_card_id)
		_execute_play_card(pid, selected_hand_card_id, plan, from_pt, map_board.get_node_global_pos(node_id))
		return

	if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null:
		var legal := engine.get_legal_map_nodes(pid, false)
		if legal.has(node_id):
			if bool(engine.can_advance_route_with_clues(pid).get("ok", false)):
				if net_mgr != null and net_mgr.is_client():
					net_mgr.send_action_to_host("advance_route_with_clues", {"node_id": node_id})
					return
				var rc := engine.advance_route_with_clues(pid, node_id)
				if bool(rc.get("ok", false)):
					var ev_c := engine.pop_visual_events()
					if net_mgr != null and net_mgr.is_host():
						net_mgr.broadcast_state_from_host(engine, ev_c, rc)
					MatchTelemetry.record_action(engine, "scout_with_clues", {"node_id": node_id})
					_save_live_if_offline()
					_play_event_list(ev_c, map_board.get_node_global_pos(node_id))
					_sync_all_views(true)
					return
			if net_mgr != null and net_mgr.is_client():
				net_mgr.send_action_to_host("perform_standard_action", {"action_key": "scout", "node_id": node_id})
				return
			var rs := engine.perform_standard_action(pid, "scout", node_id)
			if bool(rs.get("ok", false)):
				if engine.get_pending_prompt() != null and String((engine.get_pending_prompt() as Dictionary).get("kind", "")) == "light_map_node":
					engine.resolve_pending_prompt({"node_id": node_id})
				var ev_s := engine.pop_visual_events()
				if net_mgr != null and net_mgr.is_host():
					net_mgr.broadcast_state_from_host(engine, ev_s, rs)
				MatchTelemetry.record_action(engine, "std_scout", {"node_id": node_id})
				_save_live_if_offline()
				_play_event_list(ev_s, map_board.get_node_global_pos(node_id))
				_sync_all_views(true)


func _on_quick_clue_scout_pressed() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var chk := engine.can_advance_route_with_clues(pid)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.get_res_slot_global_pos("clue"), String(chk.get("reason", "线索不足")), GameDB.COL_HAZARD)
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_board_pick_mode = "clue_scout"
	var legal := engine.get_legal_map_nodes(pid, false)
	map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]))
	_show_map_hint("消耗 4 点线索探路 · 点击发光房间点亮", true)


func _on_quick_hazard_chaos_pressed() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("advance_chaos_with_hazards", {})
		return
	var res := engine.advance_chaos_with_hazards(pid)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.get_res_slot_global_pos("hazard"), String(res.get("reason", "隐患不足")), GameDB.COL_HAZARD)
		return
	Sfx.play_chaos_alarm()
	vfx.flash_chaos_alarm(0.65)
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "chaos_with_hazards", {})
	_save_live_if_offline()
	_play_event_list(evs, hud.get_res_slot_global_pos("hazard"))
	_sync_all_views(true)


func _on_resource_chip_clicked(res_key: String, global_pos: Vector2) -> void:
	match res_key:
		"clue":
			_on_quick_clue_scout_pressed()
		"hazard":
			_on_quick_hazard_chaos_pressed()
		"opp", "trust", "stamina":
			var pid := _current_human_turn_player_id()
			if not pid.is_empty():
				vfx.spawn_floating_text(global_pos, "可拖向话事人或点击话事人卡槽交谈", GameDB.COL_TEAL_BRIGHT)


func _on_resource_chip_drag_started(res_key: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		return
	if res_key == "clue":
		if not bool(engine.can_advance_route_with_clues(pid).get("ok", false)):
			return
		_dragging_chip_res = "clue"
		var legal := engine.get_legal_map_nodes(pid, false)
		map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]))
		bezier_arrow.show_arrow(hud.get_res_slot_global_pos("clue"), global_pos, false, "拖至发光房间花 4 线索点亮")
	elif res_key == "opp" or res_key == "trust" or res_key == "stamina":
		_dragging_chip_res = res_key
		for pan_id in mat_slots.keys():
			var info := engine.get_panel_action_info(pid, String(pan_id))
			var ok := false
			if res_key == "opp":
				ok = bool(info.get("can_visit_opp", false))
			elif res_key == "stamina":
				ok = bool(info.get("can_visit_stamina", false)) or bool(info.get("can_build_seat_stamina", false))
			else:
				ok = bool(info.get("can_visit_trust", false)) or bool(info.get("can_build_seat_primary", info.get("can_build_seat", false)))
			(mat_slots[pan_id] as AutonomyMatSlot).set_highlight("selectable" if ok else "none")
		bezier_arrow.show_arrow(hud.get_res_slot_global_pos(res_key), global_pos, false, "拖至发光话事人或地点面板")
	elif res_key == "hazard":
		if bool(engine.can_advance_chaos_with_hazards(pid).get("ok", false)):
			_dragging_chip_res = "hazard"
			bezier_arrow.show_arrow(hud.get_res_slot_global_pos("hazard"), global_pos, false, "松手引爆 4 点隐患推进混乱")


func _on_resource_chip_drag_updated(res_key: String, global_pos: Vector2) -> void:
	if _dragging_chip_res.is_empty():
		return
	var origin := hud.get_res_slot_global_pos(res_key)
	if _dragging_chip_res == "clue":
		var hit_nid := map_board.get_node_at_global_pos(global_pos)
		if not hit_nid.is_empty() and map_board.is_node_selectable(hit_nid):
			bezier_arrow.show_arrow(origin, map_board.get_node_global_pos(hit_nid), true, map_board.get_node_summary_text(hit_nid))
		else:
			bezier_arrow.show_arrow(origin, global_pos, false, "拖至发光房间花 4 线索点亮")
	elif _dragging_chip_res == "opp" or _dragging_chip_res == "trust" or _dragging_chip_res == "stamina":
		var hit_pid := _find_mat_at_pos(global_pos)
		if not hit_pid.is_empty():
			var slot: AutonomyMatSlot = mat_slots[hit_pid]
			var pdef: Dictionary = GameDB.panels_by_id.get(hit_pid, {})
			bezier_arrow.show_arrow(origin, slot.get_center_global_pos(), true, String(pdef.get("name", hit_pid)))
		else:
			bezier_arrow.show_arrow(origin, global_pos, false, "拖至话事人或地点面板")
	elif _dragging_chip_res == "hazard":
		bezier_arrow.show_arrow(origin, top_bar.get_track_global_pos("chaos"), true, "引爆 4 隐患 ➔ 混乱 +1 · 价值 +1")


func _on_resource_chip_drag_released(_res_key: String, global_pos: Vector2) -> void:
	if _dragging_chip_res.is_empty():
		return
	var rk := _dragging_chip_res
	_dragging_chip_res = ""
	bezier_arrow.hide_arrow()
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		_sync_all_views(false)
		return

	if rk == "clue":
		var hit_nid := map_board.get_node_at_global_pos(global_pos)
		map_board.clear_selectable_nodes()
		if not hit_nid.is_empty():
			if net_mgr != null and net_mgr.is_client():
				net_mgr.send_action_to_host("advance_route_with_clues", {"node_id": hit_nid})
				return
			var res := engine.advance_route_with_clues(pid, hit_nid)
			if bool(res.get("ok", false)):
				var evs := engine.pop_visual_events()
				if net_mgr != null and net_mgr.is_host():
					net_mgr.broadcast_state_from_host(engine, evs, res)
				MatchTelemetry.record_action(engine, "scout_with_clues", {"node_id": hit_nid})
				_save_live_if_offline()
				_play_event_list(evs, map_board.get_node_global_pos(hit_nid))
				_sync_all_views(true)
				return
		_sync_all_views(false)
	elif rk == "opp" or rk == "trust" or rk == "stamina":
		var hit_pan := _find_mat_at_pos(global_pos)
		if not hit_pan.is_empty():
			var info := engine.get_panel_action_info(pid, hit_pan)
			if rk == "opp" and bool(info.get("can_visit_opp", false)):
				_on_autonomy_visit_requested(hit_pan, "opp")
				return
			elif rk == "stamina":
				if bool(info.get("can_visit_stamina", false)):
					_on_autonomy_visit_requested(hit_pan, "stamina")
					return
				elif bool(info.get("can_build_seat_stamina", false)):
					_on_autonomy_build_seat_requested(hit_pan, "stamina")
					return
			elif rk == "trust":
				if bool(info.get("can_visit_trust", false)):
					_on_autonomy_visit_requested(hit_pan, "trust")
					return
				elif bool(info.get("can_build_seat_primary", info.get("can_build_seat", false))):
					_on_autonomy_build_seat_requested(hit_pan, "primary")
					return
		_sync_all_views(false)
	elif rk == "hazard":
		_on_quick_hazard_chaos_pressed()


func _find_mat_at_pos(gpos: Vector2) -> String:
	for pid in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pid]
		if Rect2(slot.global_position, slot.size).has_point(gpos):
			return String(pid)
	return ""


func _on_autonomy_mat_clicked(panel_id: String, global_rect: Rect2) -> void:
	var pr: Variant = engine.get_pending_prompt()
	if pr != null and typeof(pr) == TYPE_DICTIONARY and String(pr.get("kind", "")) == "free_relation":
		var valid_p: Array = pr.get("valid_panel_ids", pr.get("candidatePanelIds", []))
		if valid_p.has(panel_id):
			prompt_tray.visible = false
			_on_prompt_resolved({"panel_id": panel_id})
			return

	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		pid = viewed_player_id
	for mk in mat_slots.keys():
		(mat_slots[mk] as AutonomyMatSlot).set_highlight("active" if mk == panel_id else "none")
	var info := engine.get_panel_action_info(pid, panel_id)
	autonomy_popover.open_near(panel_id, global_rect, info)


func _on_autonomy_visit_requested(panel_id: String, pay_mode: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("visit_autonomy_panel", {"panel_id": panel_id, "pay_mode": pay_mode})
		return

	var slot: AutonomyMatSlot = mat_slots.get(panel_id, null)
	var origin := slot.get_center_global_pos() if slot != null else Vector2(960, 360)
	var res := engine.visit_autonomy_panel(pid, panel_id, pay_mode)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(origin, String(res.get("reason", "无法接触")), GameDB.COL_HAZARD)
		return
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "visit_panel", {"panel_id": panel_id, "pay_mode": pay_mode})
	_save_live_if_offline()
	_play_event_list(evs, origin)
	_sync_all_views(true)


func _on_autonomy_build_seat_requested(panel_id: String, pay_mode: String = "primary") -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("build_panel_seat", {"panel_id": panel_id, "pay_mode": pay_mode})
		return

	var slot: AutonomyMatSlot = mat_slots.get(panel_id, null)
	var origin := slot.get_seat_global_pos(0) if slot != null else Vector2(960, 360)
	var res := engine.build_panel_seat(pid, panel_id, pay_mode)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(origin, String(res.get("reason", "无法建立常驻")), GameDB.COL_HAZARD)
		return
	Sfx.play_stamp()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "build_seat", {"panel_id": panel_id, "pay_mode": pay_mode})
	_save_live_if_offline()
	_play_event_list(evs, origin)
	_sync_all_views(true)


func _on_role_skill_requested(role_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("activate_role_action", {"role_id": role_id})
		return

	var res := engine.activate_role_action(pid, role_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.global_position + Vector2(180, 96), String(res.get("reason", "无法发动角色技能")), GameDB.COL_HAZARD)
		return
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "role_skill", {"role_id": role_id})
	_save_live_if_offline()
	_play_event_list(evs, hud.global_position + Vector2(180, 96))
	_sync_all_views(true)


func _on_blue_card_action_clicked(card_id: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("activate_blue_card", {"card_id": card_id})
		return

	var res := engine.activate_blue_card(pid, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(global_pos, String(res.get("reason", "今日无法发动")), GameDB.COL_HAZARD)
		return
	vfx.spawn_card_play_burst(global_pos, "blue")
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "blue_action", {"card_id": card_id})
	_save_live_if_offline()
	_play_event_list(evs, global_pos)
	_sync_all_views(true)


func _on_item_tokens_redeem_clicked(card_id: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("redeem_item_tokens", {"card_id": card_id})
		return

	var res := engine.redeem_item_tokens(pid, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(global_pos, String(res.get("reason", "标记不足")), GameDB.COL_HAZARD)
		return
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "redeem_tokens", {"card_id": card_id})
	_save_live_if_offline()
	_play_event_list(evs, global_pos)
	_sync_all_views(true)


func _on_standard_action_clicked(action_key: String) -> void:
	if action_key == "discard_card":
		if _batch_discard_mode:
			_exit_batch_discard_mode()
		else:
			_enter_batch_discard_mode()
		return

	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_standard_action", {"action_key": action_key})
		return

	var res := engine.perform_standard_action(pid, action_key)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.global_position + Vector2(170, 260), String(res.get("reason", "条件不足")), GameDB.COL_HAZARD)
		return
	Sfx.play_stamp()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "std_" + action_key, {})
	_save_live_if_offline()
	_play_event_list(evs, right_rail.global_position + Vector2(170, 260))
	_sync_all_views(true)


func _on_pass_turn_clicked() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	var p_pre := engine.get_player(pid)
	var pre_hand: Array = (p_pre.get("hand", []) as Array).duplicate()
	var pre_res: Dictionary = (p_pre.get("resources", {}) as Dictionary).duplicate()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("pass_turn", {})
		return

	var res := engine.pass_turn(pid)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		return
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_pass_with_hand_diagnosis(engine, pid, pre_hand, pre_res)
	_save_live_if_offline()
	_play_event_list(evs, right_rail.global_position + Vector2(170, 660))
	if not _night_animating:
		_sync_all_views(true)


func _open_archive_drawer(tab_key: String) -> void:
	var local_id := _get_local_player_id()
	var p := engine.get_player(local_id)
	var played_gb: Array = []
	played_gb.append_array(p.get("inPlayBlues", []))
	played_gb.append_array(p.get("inPlayGreens", []))
	var red_ev: Array = p.get("settledEvents", [])
	var act_id := _current_human_turn_player_id()
	if act_id.is_empty():
		act_id = local_id
	archive_drawer.set_perspective(local_id, String(engine.state.get("mode", "solo")) != "solo")
	archive_drawer.open_drawer(
		tab_key,
		engine.get_milestones_status(act_id),
		engine.get_awards_status(act_id),
		played_gb,
		engine.state.get("discardPile", []),
		engine.state.get("logs", []),
		red_ev
	)
	_update_hand_input_gate()


func _on_milestone_claim_requested(ms_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("claim_milestone", {"ms_id": ms_id})
		return

	var res := engine.claim_milestone(pid, ms_id)
	if bool(res.get("ok", false)):
		Sfx.play_stamp()
		var evs := engine.pop_visual_events()
		if net_mgr != null and net_mgr.is_host():
			net_mgr.broadcast_state_from_host(engine, evs, res)
		MatchTelemetry.record_action(engine, "claim_milestone", {"ms_id": ms_id})
		_save_live_if_offline()
		_play_event_list(evs, right_rail.global_position + Vector2(170, 96))
		_sync_all_views(true)
	else:
		Sfx.play_error()


func _on_award_fund_requested(aw_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("fund_award", {"aw_id": aw_id})
		return

	var res := engine.fund_award(pid, aw_id)
	if bool(res.get("ok", false)):
		Sfx.play_stamp()
		var evs := engine.pop_visual_events()
		if net_mgr != null and net_mgr.is_host():
			net_mgr.broadcast_state_from_host(engine, evs, res)
		MatchTelemetry.record_action(engine, "fund_award", {"aw_id": aw_id})
		_save_live_if_offline()
		_play_event_list(evs, right_rail.global_position + Vector2(170, 96))
		_sync_all_views(true)
	else:
		Sfx.play_error()


func _on_undo_pressed() -> void:
	if net_mgr != null and net_mgr.is_online():
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 108), "联机对战期间不可回退", GameDB.COL_HAZARD)
		return
	if not engine.can_undo():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	var res := engine.undo()
	if bool(res.get("ok", false)):
		engine.pop_visual_events()
		MatchTelemetry.record_action(engine, "undo", {})
		_save_live_if_offline()
		vfx.spawn_floating_text(Vector2(960, 108), "已回退上一步行动", GameDB.COL_TEAL_BRIGHT)
		_sync_all_views(false)


func _on_toggle_mute() -> void:
	Sfx.muted = not Sfx.muted
	var msg := "已静音" if Sfx.muted else "音效已开启"
	vfx.spawn_floating_text(Vector2(1720, 86), msg, GameDB.COL_TEAL_BRIGHT)
	top_bar.queue_redraw()


# ==================== AI 自动推进控制（0.75 秒清晰节奏 + 实体出牌飞入） ====================

func _flush_ai_simultaneous_steps() -> void:
	var guard := 0
	while guard < 12:
		guard += 1
		var ph := engine.get_phase()
		if ph.begins_with("setup_draft") or ph == "setup_select" or ph == "morning_draft" or ph == "morning_buy":
			var r := ai_bot.step_ai(engine, "p2")
			if not bool(r.get("acted", false)):
				break
		else:
			break


func _step_ai_if_needed(delta: float) -> void:
	var ph := engine.get_phase()
	if ph == "deck_box" or ph == "game_over":
		return

	if ph.begins_with("setup_draft") or ph == "setup_select" or ph == "morning_draft" or ph == "morning_buy":
		var p2 := engine.get_player("p2")
		var need_ai := false
		if ph == "setup_select":
			need_ai = not bool(p2.get("setupSelection", {}).get("confirmed", true))
		elif ph == "morning_buy":
			need_ai = not bool(p2.get("morningSelection", {}).get("confirmed", true))
		else:
			need_ai = p2.get("draftPickedId", null) == null and not (p2.get("draftPack", []) as Array).is_empty()
		if need_ai:
			ai_bot.step_ai(engine, "p2")
			_consume_visual_events()
			if engine.get_phase() == "day_action" and not _in_capture_tour:
				SaveManager.save_morning_checkpoint(_current_match_id, int(engine.state.get("day", 1)), engine, _build_ui_context())
			_save_live_if_offline()
			_sync_all_views(true)
		return

	if engine.get_active_player_id() == "p2":
		_ai_cooldown -= delta
		if _ai_cooldown > 0.0:
			return
		_ai_cooldown = 0.75

		var p2_pre := engine.get_player("p2")
		var pre_greens: Array = (p2_pre.get("inPlayGreens", []) as Array).duplicate()
		var pre_blues: Array = (p2_pre.get("inPlayBlues", []) as Array).duplicate()
		var pre_reds: Array = (p2_pre.get("settledEvents", []) as Array).duplicate()

		var res := ai_bot.step_ai(engine, "p2")
		if bool(res.get("acted", false)):
			var p2_post := engine.get_player("p2")
			var opp_origin := opponent_pod.global_position + Vector2(172, 60)
			for cid_g in p2_post.get("inPlayGreens", []):
				if not pre_greens.has(cid_g) and GameDB.cards_by_id.has(String(cid_g)):
					var cd_g: Dictionary = GameDB.cards_by_id[String(cid_g)]
					Sfx.play_card_slap("green")
					vfx.spawn_card_flight(cd_g, opp_origin, Vector2(960, 320))
			for cid_b in p2_post.get("inPlayBlues", []):
				if not pre_blues.has(cid_b) and GameDB.cards_by_id.has(String(cid_b)):
					var cd_b: Dictionary = GameDB.cards_by_id[String(cid_b)]
					Sfx.play_card_slap("blue")
					vfx.spawn_card_flight(cd_b, opp_origin, Vector2(960, 320))
			for cid_r in p2_post.get("settledEvents", []):
				if not pre_reds.has(cid_r) and GameDB.cards_by_id.has(String(cid_r)):
					var cd_r: Dictionary = GameDB.cards_by_id[String(cid_r)]
					Sfx.play_card_slap("red")
					vfx.spawn_card_flight(cd_r, opp_origin, Vector2(960, 320))

			_consume_visual_events(opp_origin)
			_save_live_if_offline()
			if not _night_animating:
				_sync_all_views(true)


# ==================== 视觉事件消费与弧线筹码动画 ====================

func _consume_visual_events(origin_hint: Vector2 = Vector2(960, 420)) -> void:
	var evs := engine.pop_visual_events()
	_play_event_list(evs, origin_hint)


func _play_event_list(evs: Array, origin_hint: Vector2 = Vector2(960, 420)) -> void:
	if evs.is_empty():
		return

	var local_id := _get_local_player_id()
	var res_idx := 0
	for ev in evs:
		var etype := String(ev.get("type", ""))
		match etype:
			"res_delta":
				var pid := String(ev.get("player_id", "p1"))
				var rkey := String(ev.get("res", "stamina"))
				var d := int(ev.get("delta", 0))
				if d == 0:
					continue
				if pid == local_id:
					var slot_pos := hud.get_res_slot_global_pos(rkey)
					var from_p := origin_hint if d > 0 else slot_pos
					var to_p := slot_pos if d > 0 else origin_hint
					var captured_key := rkey
					vfx.spawn_chip_flight(rkey, d, from_p, to_p, float(res_idx) * 0.05, func(): hud.pop_slot(captured_key))
					res_idx += 1
				elif opponent_pod != null and opponent_pod.visible:
					var o_pos: Vector2 = opponent_pod.call("get_res_slot_global_pos", rkey)
					var from_o := origin_hint if d > 0 else o_pos
					var to_o := o_pos if d > 0 else origin_hint
					var cap_o := rkey
					vfx.spawn_chip_flight(rkey, d, from_o, to_o, float(res_idx) * 0.05, func(): opponent_pod.call("pop_slot", cap_o))
					res_idx += 1

			"vital_delta":
				var pid2 := String(ev.get("player_id", "p1"))
				var vkey := String(ev.get("vital", "sanity"))
				var d2 := int(ev.get("delta", 0))
				if d2 == 0:
					continue
				if pid2 == local_id:
					var v_pos := hud.get_vital_slot_global_pos(vkey)
					vfx.spawn_chip_flight(vkey, d2, origin_hint if d2 > 0 else v_pos, v_pos, float(res_idx) * 0.05)
					res_idx += 1
				elif opponent_pod != null and opponent_pod.visible:
					var ov_pos: Vector2 = opponent_pod.call("get_vital_slot_global_pos", vkey)
					vfx.spawn_chip_flight(vkey, d2, origin_hint if d2 > 0 else ov_pos, ov_pos, float(res_idx) * 0.05)
					res_idx += 1

			"track_advance":
				var tkey := String(ev.get("track", "route"))
				var to_v := int(ev.get("to", 1))
				var from_v := int(ev.get("from", 0))
				var t_pos := top_bar.get_track_global_pos(tkey)
				vfx.spawn_chip_flight(tkey, to_v - from_v, origin_hint, t_pos, 0.04)
				if tkey == "chaos":
					Sfx.play_chaos_alarm()
					vfx.flash_chaos_alarm(0.55)

			"map_lit":
				var nid := String(ev.get("node_id", ""))
				var ring_i := int(ev.get("ring", 1))
				var lit_by := String(ev.get("player_id", ""))
				if not nid.is_empty():
					if not lit_by.is_empty() and lit_by != local_id:
						_last_opp_lit_node_id = nid
					Sfx.play_map_unlock(ring_i)
					map_board.play_node_unlock_fx(nid)
					var rip_col := Color("#10B981") if (lit_by.is_empty() or lit_by == local_id) else Color("#F97316")
					vfx.spawn_ripple(map_board.get_node_global_pos(nid), rip_col, 82.0, 0.45)

			"night_transition":
				var summary: Dictionary = ev.get("summary", {})
				var f_day := int(ev.get("from_day", 1))
				var t_day := int(ev.get("to_day", 2))
				MatchTelemetry.record_night_summary(engine, f_day, summary)
				if bool(summary.get("game_over", false)):
					continue
				var p_sum: Dictionary = summary.get("players", {}).get(local_id, {})
				var sub_line := "闲置机会恢复 +%d 理智 · 夜间产出 +%d 体力" % [
					int(p_sum.get("sanity_recovered", 0)),
					int(p_sum.get("stamina_gain", 0))
				]
				_night_animating = true
				prompt_tray.visible = false
				var mid_cb := func() -> void:
					_sync_board_and_hud_only()
					for rk: String in ["stamina", "psy", "trust", "opp", "clue", "hazard"]:
						var gain_k: String = "new_opp" if rk == "opp" else (rk + "_gain")
						var gv := int(p_sum.get(gain_k, 0))
						if gv > 0:
							var sp := hud.get_res_slot_global_pos(rk)
							vfx.spawn_chip_flight(rk, gv, sp - Vector2(125, 0), sp, 0.04)
				var end_cb := func() -> void:
					_night_animating = false
					if engine.get_phase() == "day_action" and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour:
						SaveManager.save_morning_checkpoint(_current_match_id, t_day, engine, _build_ui_context())
					_save_live_if_offline()
					_sync_all_views(true)
				vfx.play_night_transition(f_day, t_day, sub_line, mid_cb, end_cb)


# ==================== 全视图状态同步 ====================

func _sync_board_and_hud_only(animate_deals: bool = false) -> void:
	var s: Dictionary = engine.state
	var mode := String(s.get("mode", "solo"))
	var is_multi := mode != "solo"
	var act_id := engine.get_active_player_id()
	var local_id := _get_local_player_id()
	var opp_id := _get_opponent_player_id()

	viewed_player_id = local_id

	var p_view := engine.get_player(local_id)
	var p_other := engine.get_player(opp_id)
	if p_view.is_empty():
		return

	var p1_roles: Array = engine.get_player("p1").get("roleIds", [])
	var p2_roles: Array = engine.get_player("p2").get("roleIds", []) if is_multi else []
	var p1_rid := String(p1_roles[0]) if not p1_roles.is_empty() else "R01"
	var p2_rid := String(p2_roles[0]) if not p2_roles.is_empty() else "R03"
	var view_roles: Array = p_view.get("roleIds", [])
	var view_rid := String(view_roles[0]) if not view_roles.is_empty() else p1_rid
	var view_liv := GameDB.get_role_livery(view_rid)
	if bg_mat != null:
		bg_mat.set_shader_parameter("role_aura_color", view_liv["primary"])
	map_board.set_player_roles(p1_rid, p2_rid)
	map_board.set_perspective(local_id, is_multi, _last_opp_lit_node_id)

	var tracks: Dictionary = s.get("tracks", {})
	var can_clue := bool(engine.can_advance_route_with_clues(local_id).get("ok", false)) and act_id == local_id
	var can_haz := bool(engine.can_advance_chaos_with_hazards(local_id).get("ok", false)) and act_id == local_id
	var ms_list := engine.get_milestones_status(local_id)
	var aw_list := engine.get_awards_status(local_id)
	var std_list := engine.get_standard_actions_status(local_id)
	var all_scores := engine.compute_all_scores()

	var can_std_scout := false
	if act_id == local_id:
		for st_it in std_list:
			if String(st_it.get("key", "")) == "scout" and bool(st_it.get("ok", false)):
				can_std_scout = true
				break

	var claimable_ms := 0
	for m in ms_list:
		if bool(m.get("can_claim", false)):
			claimable_ms += 1

	var played_cnt := (
		(p_view.get("inPlayGreens", []) as Array).size()
		+ (p_view.get("inPlayBlues", []) as Array).size()
		+ (p_view.get("settledEvents", []) as Array).size()
	)

	var ph := engine.get_phase()
	var ph_label := "日间阶段"
	var rem_dots := 2
	if ph == "day_action":
		var act_p := engine.get_player(act_id)
		rem_dots = maxi(0, 2 - int(act_p.get("actionsTakenThisTurn", 0)))
		ph_label = String(act_p.get("name", "病患"))

	top_bar.sync_bar({
		"day": int(s.get("day", 1)),
		"max_days": int(GameDB.balance.get("soloMaxDays", 10)),
		"mode": mode,
		"phase_label": ph_label,
		"actions_remaining_dots": rem_dots,
		"route": int(tracks.get("route", 0)),
		"route_max": int(GameDB.balance.get("routeMax", 12)),
		"authority": int(tracks.get("authority", 0)),
		"authority_max": int(GameDB.balance.get("authorityMax", 7)),
		"chaos": int(tracks.get("chaos", 0)),
		"chaos_max": int(GameDB.balance.get("chaosMax", 9)),
		"can_scout_clue": can_clue,
		"can_chaos_hazard": can_haz,
		"claimable_milestones": claimable_ms,
		"played_count": played_cnt,
		"can_undo": engine.can_undo() and (net_mgr == null or not net_mgr.is_online()),
		"is_fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN,
		"scores": all_scores
	})

	var can_visit_any := false
	var panels_st: Dictionary = s.get("autonomyPanels", {})
	for pan_id in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pan_id]
		var pst: Dictionary = panels_st.get(pan_id, {})
		var pinfo := engine.get_panel_action_info(local_id, String(pan_id))
		if bool(pinfo.get("can_visit", false)) and act_id == local_id:
			can_visit_any = true
		var vis_by := "" if pst.get("visitedTodayBy", null) == null else String(pst["visitedTodayBy"])
		slot.set_perspective(local_id, is_multi)
		slot.update_state(
			pst.get("seats", []),
			int(pst.get("cursorIndex", 1)),
			vis_by,
			maxi(0, int(pinfo.get("effective_cursor", 0)) - int(pst.get("cursorIndex", 0))),
			true
		)
		slot.set_highlight("none")

	hud.update_hud(p_view, p_other, local_id, act_id, is_multi, {
		"psy_rate": engine.get_psy_rate(local_id),
		"trust_rate": engine.get_trust_rate(local_id),
		"autonomy_limit": engine.get_player_autonomy_limit(local_id),
		"tag_counts": engine.count_player_tags(local_id),
		"can_scout_clue": can_clue,
		"can_chaos_hazard": can_haz,
		"can_visit_any": can_visit_any
	})

	if is_multi and not p_other.is_empty():
		opponent_pod.visible = true
		action_feed.visible = true
		var opp_score: Dictionary = {}
		for sc_entry in all_scores:
			if String(sc_entry.get("player_id", "")) == opp_id:
				opp_score = sc_entry
				break
		var first_pid := String(s.get("firstPlayerId", "p1"))
		opponent_pod.call(
			"update_opponent",
			p_other,
			opp_score,
			ph == "day_action" and act_id == opp_id,
			first_pid == opp_id,
			{
				"psy_rate": engine.get_psy_rate(opp_id),
				"trust_rate": engine.get_trust_rate(opp_id),
				"autonomy_limit": engine.get_player_autonomy_limit(opp_id),
				"tag_counts": engine.count_player_tags(opp_id)
			}
		)
		if opponent_drawer.visible:
			opponent_drawer.call("sync_if_open", p_other)
		action_feed.call("set_perspective", local_id)
		action_feed.call("sync_feed", s.get("logs", []), local_id)
	else:
		opponent_pod.visible = false
		action_feed.visible = false
		if opponent_drawer != null:
			opponent_drawer.visible = false

	map_board.sync_board_state(
		s.get("mapNodeOwners", {}),
		int(tracks.get("route", 0)),
		int(tracks.get("authority", 0)),
		int(tracks.get("chaos", 0)),
		s.get("claimedChaosSteps", [])
	)
	var frontier_nodes := engine.get_legal_map_nodes(local_id, false)
	map_board.set_frontier_nodes(frontier_nodes, ph == "day_action" and act_id == local_id and (can_clue or can_std_scout))

	var skills := engine.get_activatable_skills(local_id)
	var skill_map: Dictionary = {}
	var redeem_map: Dictionary = {}
	for sk in skills:
		var sk_kind := String(sk.get("kind", ""))
		var sk_cid := String(sk.get("card_id", sk.get("id", "")))
		if sk_kind == "blue_action" or sk_kind == "blue_card":
			skill_map[sk_cid] = sk
		elif sk_kind == "token_redeem":
			redeem_map[sk_cid] = sk

	var blue_entries: Array = []
	var used_blues: Array = p_view.get("activatedBluesToday", [])
	var c_toks: Dictionary = p_view.get("cardTokens", {})
	for cid_v in p_view.get("inPlayBlues", []):
		var cid := String(cid_v)
		var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
		if cdef.is_empty():
			continue
		var ui_t: Dictionary = cdef.get("uiText", {})
		var sk_info: Dictionary = skill_map.get(cid, {})
		var red_info: Dictionary = redeem_map.get(cid, {})
		var has_toks := bool(cdef.get("hasItemTokens", false))
		var toks := int(c_toks.get(cid, 0)) if has_toks else -1
		var can_red := bool(red_info.get("ok", false)) and act_id == local_id
		blue_entries.append({
			"id": cid,
			"name": String(cdef.get("name", cid)),
			"tags": cdef.get("tags", []),
			"action_text": String(ui_t.get("blueActionText", "")),
			"passive_text": String(ui_t.get("passiveText", "")),
			"tokens": toks,
			"token_name": String(cdef.get("tokenName", "标记")),
			"can_act": bool(sk_info.get("ok", sk_info.get("can_activate", false))) and act_id == local_id,
			"used_today": used_blues.has(cid),
			"can_redeem": can_red
		})
	blue_dock.sync_dock(blue_entries)

	var can_pass_now := ph == "day_action" and engine.get_pending_prompt() == null and act_id == local_id and not bool(p_view.get("passedToday", false))

	right_rail.set_perspective(local_id, is_multi)
	right_rail.sync_rail({
		"milestones": ms_list,
		"awards": aw_list,
		"std_actions": std_list,
		"deck_count": (s.get("drawPile", s.get("deck", [])) as Array).size(),
		"discard_count": (s.get("discardPile", []) as Array).size(),
		"event_count": (p_view.get("settledEvents", []) as Array).size(),
		"can_pass": can_pass_now,
		"actions_taken_in_turn": int(p_view.get("actionsTakenThisTurn", 0)),
		"unused_opp": int(p_view.get("resources", {}).get("opp", 0)),
		"madness": int(p_view.get("sanity", 55)) <= 0,
		"batch_discard_active": _batch_discard_mode
	})

	var hand_models: Array = []
	for cid_h in p_view.get("hand", []):
		var cs := String(cid_h)
		var cdata: Dictionary = GameDB.cards_by_id.get(cs, {})
		if cdata.is_empty():
			continue
		var p_chk := engine.can_play_card(local_id, cs)
		hand_models.append({
			"card": cdata,
			"state": {
				"playable": bool(p_chk.get("ok", false)) and act_id == local_id,
				"req_met": bool(p_chk.get("req_met", true)),
				"effective_cost": int(p_chk.get("effective_cost", cdata.get("cost", 0))),
				"pay_plan": p_chk.get("auto_plan", {}),
				"reason": String(p_chk.get("reason", "")),
				"target_mode": String(p_chk.get("target_mode", "none")),
				"selected": cs == selected_hand_card_id
			}
		})

	if animate_deals and not _in_capture_tour and DisplayServer.get_name() != "headless" and not hand_models.is_empty() and hand_fan.get_card_count() < hand_models.size():
		hand_fan.deal_cards_from(right_rail.get_deck_global_pos(), hand_models, 0.055)
	else:
		hand_fan.set_hand(hand_models)

	if _batch_discard_mode:
		hand_fan.set_batch_select_mode(true, _batch_discard_ids)


func _build_setup_context_pools(actor_p: Dictionary) -> Dictionary:
	var r_objs: Array = []
	var r_src: Array = actor_p.get("draftedRoles", [])
	if r_src.is_empty():
		r_src = actor_p.get("initialDealtRoles", [])
	for rid in r_src:
		if GameDB.roles_by_id.has(String(rid)):
			r_objs.append(GameDB.roles_by_id[String(rid)])

	var t_objs: Array = []
	var t_src: Array = actor_p.get("draftedTalents", [])
	if t_src.is_empty():
		t_src = actor_p.get("initialDealtTalents", [])
	for tid in t_src:
		if GameDB.talents_by_id.has(String(tid)):
			t_objs.append(GameDB.talents_by_id[String(tid)])

	var c_objs: Array = []
	for cid in actor_p.get("draftedCards", []):
		if GameDB.cards_by_id.has(String(cid)):
			c_objs.append(GameDB.cards_by_id[String(cid)])

	var waiting := false
	if String(engine.state.get("mode", "solo")) == "pvp":
		var ph := engine.get_phase()
		if ph == "setup_select":
			waiting = bool(actor_p.get("setupSelection", {}).get("confirmed", false))
		else:
			waiting = actor_p.get("draftPickedId", null) != null

	return {
		"roles": r_objs,
		"talents": t_objs,
		"drafted_cards": c_objs,
		"waiting_opponent": waiting
	}


func _sync_all_views(animate_deals: bool = false) -> void:
	var ph := engine.get_phase()
	if ph == "deck_box":
		deck_box_view.visible = true
		setup_view.visible = false
		prompt_tray.visible = false
		endgame_view.visible = false
		_update_hand_input_gate()
		return

	deck_box_view.visible = false
	_sync_board_and_hud_only(animate_deals)

	if ph.begins_with("setup_draft") or ph == "setup_select":
		prompt_tray.visible = false
		endgame_view.visible = false
		map_hint_bar.visible = false
		hand_fan.visible = false
		var actor_id := _get_human_setup_actor_id()
		viewed_player_id = actor_id
		var actor_p := engine.get_player(actor_id)
		var p_name := String(actor_p.get("name", "51号病患"))
		var ctx_pools := _build_setup_context_pools(actor_p)

		if ph == "setup_select":
			var r_objs: Array = ctx_pools["roles"]
			var t_objs: Array = ctx_pools["talents"]
			var c_objs: Array = ctx_pools["drafted_cards"]
			if not setup_view.visible or setup_view.phase != "setup_select" or setup_view.active_player_name != p_name:
				var init_r: Array = []
				var need_r := 2 if bool(engine.state.get("dualRoleMode", false)) else 1
				for i in range(mini(need_r, r_objs.size())):
					init_r.append(String(r_objs[i]["id"]))
				var init_t: Array = []
				for i in range(mini(2, t_objs.size())):
					init_t.append(String(t_objs[i]["id"]))
				var init_prev := engine.preview_setup_loadout(actor_id, init_r, init_t, [])
				setup_view.show_final_select(p_name, bool(engine.state.get("dualRoleMode", false)), r_objs, t_objs, c_objs, init_prev)
			setup_view.set_waiting_opponent(bool(ctx_pools["waiting_opponent"]))
		else:
			var kind := "card"
			if ph == "setup_draft_talent":
				kind = "talent"
			elif ph == "setup_draft_role":
				kind = "role"
			var pack_objs: Array = []
			for raw_id in actor_p.get("draftPack", []):
				var sid := String(raw_id)
				if kind == "card" and GameDB.cards_by_id.has(sid):
					pack_objs.append(GameDB.cards_by_id[sid])
				elif kind == "talent" and GameDB.talents_by_id.has(sid):
					pack_objs.append(GameDB.talents_by_id[sid])
				elif kind == "role" and GameDB.roles_by_id.has(sid):
					pack_objs.append(GameDB.roles_by_id[sid])
			var sum_str := "已留：手牌 %d 张 · 天赋 %d 项 · 角色 %d 名" % [
				(actor_p.get("draftedCards", []) as Array).size(),
				(actor_p.get("draftedTalents", []) as Array).size(),
				(actor_p.get("draftedRoles", []) as Array).size()
			]
			setup_view.show_draft_step(ph, p_name, kind, pack_objs, sum_str, ctx_pools)
		_update_hand_input_gate()
		return

	setup_view.visible = false
	hand_fan.visible = true

	if ph == "game_over":
		_exit_batch_discard_mode()
		prompt_tray.visible = false
		map_hint_bar.visible = false
		if opponent_drawer != null:
			opponent_drawer.visible = false
		if not _in_capture_tour and not _history_replay_mode:
			SaveManager.archive_finished_match_once(_current_match_id, engine, _build_ui_context())
			SaveManager.clear_live_autosave()
		var local_id := _get_local_player_id()
		var p_loc_roles: Array = engine.get_player(local_id).get("roleIds", ["R01"])
		var escaped_ok := bool(engine.state.get("escapeSucceeded", false))
		var result_payload := {
			"mode": String(engine.state.get("mode", "solo")),
			"escaped": escaped_ok,
			"day": int(engine.state.get("day", 1)),
			"tracks": engine.state.get("tracks", {}),
			"primary_role_id": String(p_loc_roles[0]) if not p_loc_roles.is_empty() else "R01"
		}
		var all_sc := engine.compute_all_scores()
		if not endgame_view.visible and not _endgame_transitioning and not _in_capture_tour and DisplayServer.get_name() != "headless":
			_endgame_transitioning = true
			vfx.play_endgame_curtain(escaped_ok, func():
				_endgame_transitioning = false
				endgame_view.show_results(result_payload, all_sc, engine.state)
				_update_hand_input_gate()
			)
		else:
			endgame_view.show_results(result_payload, all_sc, engine.state)
			_update_hand_input_gate()
		return

	endgame_view.visible = false

	var pr: Variant = engine.get_pending_prompt()
	if pr != null and typeof(pr) == TYPE_DICTIONARY:
		var pr_dict: Dictionary = pr
		var pr_pid := String(pr_dict.get("player_id", pr_dict.get("playerId", "p1")))
		if pr_pid != _get_local_player_id():
			prompt_tray.visible = false
			_update_hand_input_gate()
			return

		var p_kind := String(pr_dict.get("kind", ""))
		if p_kind == "light_map_node":
			prompt_tray.visible = false
			_board_pick_mode = "prompt_map"
			var v_nodes: Array = pr_dict.get("valid_node_ids", [])
			map_board.set_selectable_from_array(v_nodes, int(engine.state["tracks"]["authority"]))
			var src_lbl := String(pr_dict.get("sourceLabel", "点亮房间"))
			_show_map_hint("【%s】点击平面图发光房间点亮" % src_lbl, false)
			_update_hand_input_gate()
			return

		if p_kind == "free_relation":
			for v_pan in pr_dict.get("valid_panel_ids", pr_dict.get("candidatePanelIds", [])):
				if mat_slots.has(String(v_pan)):
					(mat_slots[String(v_pan)] as AutonomyMatSlot).set_highlight("selectable")

		map_hint_bar.visible = false
		prompt_tray.open_prompt(pr_dict, engine.get_player(pr_pid))
		_update_hand_input_gate()
		return

	if ph == "morning_draft":
		map_hint_bar.visible = false
		var m_actor := _get_human_morning_actor_id()
		var mp := engine.get_player(m_actor)
		if mp.get("draftPickedId", null) != null:
			prompt_tray.visible = false
			_show_map_hint("已选好晨间轮抽牌，正在等待对手…", false)
			_update_hand_input_gate()
			return
		var pack_c: Array = []
		for cid in mp.get("draftPack", []):
			if GameDB.cards_by_id.has(String(cid)):
				pack_c.append(GameDB.cards_by_id[String(cid)])
		prompt_tray.open_morning_draft(String(mp.get("name", "病患")), pack_c)
		_update_hand_input_gate()
		return

	if ph == "morning_buy":
		map_hint_bar.visible = false
		var b_actor := _get_human_morning_actor_id()
		var bp := engine.get_player(b_actor)
		if bool(bp.get("morningSelection", {}).get("confirmed", false)):
			prompt_tray.visible = false
			_show_map_hint("已确认晨间买牌，正在等待对手…", false)
			_update_hand_input_gate()
			return
		var cand_c: Array = []
		for cid in bp.get("morningCandidates", []):
			if GameDB.cards_by_id.has(String(cid)):
				cand_c.append(GameDB.cards_by_id[String(cid)])
		prompt_tray.open_morning_buy(
			String(bp.get("name", "病患")),
			cand_c,
			int(bp.get("resources", {}).get("stamina", 0)),
			int(GameDB.balance.get("cardBuyCost", 3))
		)
		_update_hand_input_gate()
		return

	prompt_tray.visible = false
	if _board_pick_mode == "prompt_map":
		_board_pick_mode = "none"
		map_board.clear_selectable_nodes()
		map_hint_bar.visible = false
	_update_hand_input_gate()


func _show_map_hint(txt: String, allow_cancel: bool) -> void:
	_hint_title = txt
	_hint_cancelable = allow_cancel
	map_hint_bar.visible = true
	map_hint_bar.queue_redraw()


func _draw_map_hint_bar() -> void:
	var w := map_hint_bar.size.x
	var h := map_hint_bar.size.y
	GameDB.draw_pill(map_hint_bar, Rect2(0, 0, w, h), Color("#161A22", 0.96), Color("#10B981"), 2, 18)
	map_hint_bar.draw_string(GameDB.font_bold, Vector2(18, 23), _hint_title, HORIZONTAL_ALIGNMENT_LEFT, w - (88.0 if _hint_cancelable else 28.0), 12, Color("#6EE7B7"))
	if _hint_cancelable:
		_hint_cancel_rect = Rect2(w - 72, 5, 62, 26)
		GameDB.draw_pill(map_hint_bar, _hint_cancel_rect, Color("#263042"), Color("#64748B"), 1, 13)
		map_hint_bar.draw_string(GameDB.font_bold, Vector2(_hint_cancel_rect.position.x, 22), "取消", HORIZONTAL_ALIGNMENT_CENTER, 62, 11, Color("#FFFFFF"))
	else:
		_hint_cancel_rect = Rect2()


func _on_map_hint_input(event: InputEvent) -> void:
	if _hint_cancelable and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _hint_cancel_rect.has_point(event.position):
			Sfx.play_button()
			_clear_selection_and_targeting()
			_sync_all_views(false)


# ==================== v2.1.1 实机 GPU 高清全场景审片巡检管线 ====================

func _wait_frames(count: int = 4) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _save_shot(out_dir: String, filename: String) -> void:
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := out_dir.path_join(filename)
	img.save_png(full_path)
	print("[SHOT] Saved: ", full_path)


func _run_screenshot_capture_tour(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx.muted = true

	# 01. 主视觉首屏
	await _save_shot(out_dir, "01_title_root.png")

	# 02. 模式选择页（单人模式 / 人机对战 / 联机对战）与联机房间面板
	deck_box_view._stage = "mode_select"
	deck_box_view._stage_blend = 1.0
	deck_box_view.queue_redraw()
	await _save_shot(out_dir, "02_title_modes.png")

	deck_box_view._online_modal_open = true
	deck_box_view._online_anim = 1.0
	deck_box_view._sync_online_input_visibility()
	deck_box_view.queue_redraw()
	await _save_shot(out_dir, "03_online_lobby.png")
	deck_box_view._close_online_modal()

	# 04. 双人开局轮抽（底部常驻对照自己的 4 角色 + 4 天赋，彻底杜绝盲抽）
	var s1_chaps := deck_box_view.get_selected_chapter_keys()
	engine.start_new_match("vs_ai", s1_chaps, false, 20261202)
	engine.pop_visual_events()
	deck_box_view.visible = false
	_sync_all_views(false)
	await _wait_frames(10)
	await _save_shot(out_dir, "04_vs_ai_draft_with_context.png")

	# 05. 同屏三合一开局选配（1 选择角色 + 2 选择天赋 + 3 购买起始手牌 + 实时排序）
	engine.start_new_match("vs_ai", ["all"], false, 20260520)
	engine.pop_visual_events()
	var p1_s: Dictionary = engine.get_player("p1")
	p1_s["draftedRoles"] = ["R02", "R01", "R03", "R06"]
	p1_s["initialDealtRoles"] = ["R02", "R01", "R03", "R06"]
	p1_s["draftedTalents"] = ["T01", "T02", "T05", "T09"]
	p1_s["initialDealtTalents"] = ["T01", "T02", "T05", "T09"]
	p1_s["draftedCards"] = ["C52", "C149", "C155", "C161", "C165", "C157", "C89", "C50", "C173", "C08"]
	engine.state["phase"] = "setup_select"
	_sync_all_views(false)
	setup_view.selected_cards = ["C149", "C155", "C89"]
	_on_setup_loadout_changed(["R02"], ["T01", "T02"], setup_view.selected_cards)
	await _wait_frames(10)
	await _save_shot(out_dir, "05_unified_setup_select.png")

	# 06. 进入 1v1 人机对战牌桌：展示新珐琅图标、左下对手概览舱、右下行动记录舱、蓝圆与橙菱形敌我区分
	var p2_s: Dictionary = engine.get_player("p2")
	p2_s["draftedRoles"] = ["R06", "R03", "R04", "R08"]
	p2_s["draftedTalents"] = ["T06", "T08", "T04", "T10"]
	p2_s["draftedCards"] = ["C32", "C154", "C170"]
	engine.confirm_setup_loadout("p1", ["R02"], ["T01", "T02"], ["C149", "C155", "C89"])
	engine.confirm_setup_loadout("p2", ["R06"], ["T06", "T08"], ["C32", "C154"])
	var guard_pr := 0
	while engine.get_pending_prompt() != null and guard_pr < 16:
		guard_pr += 1
		var r_pr := ai_bot.step_ai(engine, "p1")
		if not bool(r_pr.get("acted", false)):
			break
	engine.pop_visual_events()
	setup_view.visible = false

	var p1_m: Dictionary = engine.get_player("p1")
	var p2_m: Dictionary = engine.get_player("p2")
	p1_m["sanity"] = 34
	p1_m["bond"] = 62
	p1_m["expValue"] = 32
	p1_m["resources"] = {"stamina": 16, "psy": 6, "trust": 4, "opp": 2, "clue": 5, "hazard": 2}
	p1_m["inPlayGreens"] = ["C155", "C165", "C151", "C79"]
	p1_m["inPlayBlues"] = ["C89", "C152", "C163", "C160", "C51", "C169"]
	p1_m["settledEvents"] = ["C149", "C137"]
	p1_m["hand"] = ["C52", "C50", "C157", "C161", "C168", "C170", "C173", "C175"]

	p2_m["name"] = "小丑"
	p2_m["roleId"] = "R06"
	p2_m["roleIds"] = ["R06"]
	p2_m["sanity"] = 41
	p2_m["bond"] = 18
	p2_m["expValue"] = 29
	p2_m["resources"] = {"stamina": 11, "psy": 3, "trust": 2, "opp": 1, "clue": 3, "hazard": 5}
	p2_m["inPlayGreens"] = ["C154", "C161", "C174"]
	p2_m["inPlayBlues"] = ["C156", "C103"]
	p2_m["settledEvents"] = ["C158", "C34"]

	engine.state["day"] = 6
	engine.state["mapNodeOwners"] = {"o_nw": "p1", "m_nw": "p1", "o_sw": "p1", "o_ne": "p2", "m_ne": "p2", "o_se": "p2"}
	_last_opp_lit_node_id = "m_ne"
	engine.state["tracks"] = {"route": 6, "authority": 4, "chaos": 5}
	engine.state["claimedChaosSteps"] = [3]
	(engine.state["autonomyPanels"]["nurse"]["seats"] as Array).assign(["p1", "p2"])
	(engine.state["autonomyPanels"]["nurse"] as Dictionary)["visitedTodayBy"] = "p2"
	(engine.state["autonomyPanels"]["yangdai"]["seats"] as Array).assign(["p1"])
	(engine.state["autonomyPanels"]["yangdai"] as Dictionary)["visitedTodayBy"] = "p1"
	engine.state["claimedMilestones"] = [{"milestoneId": "ms_route", "playerId": "p1"}, {"milestoneId": "ms_chaos", "playerId": "p2"}]
	engine.state["logs"] = [
		"第 6 天单小伊打出了【强迫观念】，获得算力与滤牌",
		"小丑拜访了【护士】，游标停驻在当前格",
		"小丑点亮了中环房间【档案室】，推进路线至 6/12",
		"单小伊与【杨代】交谈获得信任度"
	]
	vfx.clear_transient_fx()
	_sync_all_views(false)
	await _wait_frames(18)
	await _save_shot(out_dir, "06_tabletop_vs_ai_enamel_icons.png")

	# 07. 点击左下牌叠展开对手在场牌面抽屉（不挡本机监控台与本机手牌）
	opponent_drawer.call("open_for_opponent", p2_m)
	await _wait_frames(12)
	await _save_shot(out_dir, "07_opponent_tableau_drawer.png")
	opponent_drawer.call("close_drawer")
	await _wait_frames(10)

	# 08. 24 张手牌按【牌标】自动分簇排序 + 一键展开零重叠平铺网格（Tab）
	p1_m["hand"] = [
		"C52", "C50", "C51", "C149", "C150", "C151", "C152", "C153",
		"C154", "C155", "C156", "C157", "C158", "C159", "C160", "C161",
		"C162", "C163", "C164", "C165", "C166", "C167", "C168", "C173"
	]
	_sync_all_views(false)
	hand_fan.set_sort_mode("tag", false)
	await _wait_frames(18)
	await _save_shot(out_dir, "08_hand_24cards_tag_sorted.png")

	hand_fan.set_grid_expanded(true)
	await _wait_frames(12)
	await _save_shot(out_dir, "09_hand_expanded_grid_zero_overlap.png")
	hand_fan.close_grid_view()
	await _wait_frames(6)

	# 10. 记忆图鉴（176 张全卡池 + 美术原画鉴赏页签）
	codex_overlay.open_codex()
	await _wait_frames(12)
	await _save_shot(out_dir, "10_codex_176_cards.png")
	codex_overlay.visible = false

	# 11. 生存守则（局内打开带聚光灯引导按钮，零壁纸空框 Bug）
	quick_guide.open_guide(true)
	await _wait_frames(12)
	await _save_shot(out_dir, "11_quick_guide_clean.png")
	quick_guide.visible = false

	# 12. 病历档案室（手动病历 · 每日清晨回溯 · 往期结案馆 · 存档码互通）
	SaveManager.save_manual_slot(1, "第6天真相羁绊双核验证", _current_match_id, engine, _build_ui_context())
	SaveManager.save_morning_checkpoint(_current_match_id, 6, engine, _build_ui_context())
	_open_case_archive("manual")
	await _wait_frames(12)
	await _save_shot(out_dir, "12_case_archive_overlay.png")
	case_archive.visible = false

	# 13. 终局结算横向双人对比、三轨贡献与单卡高分明细
	p1_m["expValue"] = 52
	p1_m["sanity"] = 44
	p1_m["bond"] = 96
	p1_m["inPlayGreens"] = ["C52", "C151", "C161", "C79", "C165", "C168"]
	p1_m["inPlayBlues"] = ["C50", "C51", "C160", "C152", "C163", "C89"]
	engine.state["day"] = 8
	engine.state["phase"] = "game_over"
	engine.state["escapeSucceeded"] = true
	engine.state["tracks"] = {"route": 12, "authority": 7, "chaos": 9}
	engine.state["fundedAwards"] = [
		{"awardId": "aw_bond", "fundedByPlayerId": "p1"},
		{"awardId": "aw_sanity", "fundedByPlayerId": "p2"}
	]
	_sync_all_views(false)
	endgame_view._entrance_prog = 1.0
	endgame_view._stamp_scale = 1.0
	endgame_view._stamp_alpha = 1.0
	endgame_view.queue_redraw()
	await _wait_frames(12)
	await _save_shot(out_dir, "13_endgame_tm_comparison.png")

	endgame_view.active_tab = "deck"
	endgame_view._rebuild_sub_views()
	endgame_view.queue_redraw()
	await _wait_frames(10)
	await _save_shot(out_dir, "14_endgame_zero_clutter_deck.png")

	get_tree().quit(0)
