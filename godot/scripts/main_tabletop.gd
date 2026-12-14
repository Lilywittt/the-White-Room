extends Control

## 《白屋 · 硬核模式》Godot 4 v2.2.0 白瓷长桌面总控脚本
## 1. 左侧固定悬浮列（监控台 + 对手概览舱 + 抽弃牌与结束回合舱） + 右侧纵向自由滚动的白瓷长桌面
## 2. 第一区放大版三环平面图（884×552）、7 张外围面板（272×126）、横向 6 项标准行动（含越狱解锁【贴贴】）与双联里程碑奖项铭牌台
## 3. 第二区无框双形态物理手牌（7 列原尺寸白瓷平铺无限延伸 ⇄ 底部无框开放弧形扇面，支持按钮或 Tab 随时自由切换）
## 4. 第三区 7 列原尺寸（188×268）在场蓝牌、常驻绿牌与已结算红牌陈列区
## 5. 原位零弹窗摸弃牌（新摸牌冷青银微光 + 手牌直接点选或拖入弃牌堆弧线抽离）与全局顶层恒定字号悬停中文详情框

const TraysLib := preload("res://scripts/ui/board/tabletop_trays.gd")
const StripsLib := preload("res://scripts/ui/board/tabletop_strips.gd")
const TutorialOverlayScript := preload("res://scripts/ui/screens/tutorial_overlay.gd")
const OpponentHudLib := preload("res://scripts/ui/hud/opponent_overview_hud.gd")
const TabletopShader := preload("res://shaders/tabletop_bg.gdshader")
const HoverOverlayScript := preload("res://scripts/ui/cards/card_hover_detail_overlay.gd")
const HardPlannerLib := preload("res://scripts/core/ai_hard_planner.gd")
const MasterPlannerLib := preload("res://scripts/core/ai_master_planner.gd")

const UI_PREFS_PATH := "user://whiteroom_ui_prefs.cfg"
const LEFT_PANEL_IDS: Array[String] = ["nurse", "kishimoto", "yangdai", "teacher_ye"]
const RIGHT_PANEL_IDS: Array[String] = ["liulan", "sky_tree", "wooden_cabin"]

const ZONE1_CANVAS_X := 28.0
const ZONE_CONTENT_W := 1472.0
const ZONE2_START_Y := 520.0

var engine: WhiteRoomEngine
var ai_bot: WhiteRoomAiBot
var net_mgr: NetMatchManager

var bg_rect: ColorRect
var bg_mat: ShaderMaterial
var table_root: Control

var top_bar: TopTracksBar
var hud: PlayerMonitorHud
var opponent_pod: Control
var sticky_deck_pod: StripsLib.StickyTurnDeckPod

var tabletop_scroll: ScrollContainer
var tabletop_canvas: Control
var floating_hand_layer: Control

var sandtable_tray: StripsLib.SandtableBoardTray
var map_board: HospitalMapBoard
var mat_slots: Dictionary = {}
var action_feed: Control
var std_action_strip: StripsLib.StandardActionStrip
var blue_strip: StripsLib.FirstScreenBlueStrip
var plaques_strip: StripsLib.MilestonesAwardsPlaqueStrip
var hand_fan: HandFan
var tableau_zone: StripsLib.TabletopTableauZone

var opponent_drawer: Control
var map_hint_bar: Control
var map_micro_toast: Control
var tabletop_play_ring: Control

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
var card_hover_overlay: CardHoverDetailOverlay
var tutorial_overlay: TutorialOverlay
var context_tip_bubble: TutorialOverlayScript.ContextTipBubble
var vfx: VfxDirector

var viewed_player_id: String = "p1"
var hovered_hand_card_id: String = ""
var selected_hand_card_id: String = ""
var selected_card_target_mode: String = "none"
var current_payment_plan: Dictionary = {}
var locked_tag_filter: String = ""
var active_target_filter: String = ""

var _batch_discard_mode: bool = false
var _batch_discard_ids: Array[String] = []

var _board_pick_mode: String = "none"
var _dragging_chip_res: String = ""
var _targeting_card_id: String = ""
var _targeting_anchor_pos: Vector2 = Vector2.ZERO
var _targeting_mode: String = "none"

var _scroll_tween: Tween = null
var _saved_scroll_before_target: int = -1
var _last_inline_discard_sig: String = ""
var _last_item_target_sig: String = ""
var _preferred_hand_mode: String = "table_spread"
var _plaques_expanded_before_peek: bool = false
var _setup_peek_active: bool = false

var _night_animating: bool = false
var _endgame_transitioning: bool = false
var _in_capture_tour: bool = false
var _in_tutorial_match: bool = false
var _match_session_seq: int = 0
var _ai_cooldown: float = 0.0
var _ai_undo_grace_total: float = 2.2
var _ai_undo_grace_active: bool = false
var _prev_active_player_id: String = "p1"
var _ai_worker_bot: WhiteRoomAiBot = null
var _ai_worker_task_id: int = -1
var _ai_worker_sig: String = ""
var _ai_worker_box: Dictionary = {}
var _hot_reload_timer: float = 0.0
var _current_match_id: String = ""
var _history_replay_mode: bool = false
var _last_opp_lit_node_id: String = ""
var _last_match_config: Dictionary = {"mode": "solo", "chapters": [], "dual": false, "ai_difficulty": "master"}
var _hint_title: String = ""
var _hint_cancelable: bool = false
var _hint_cancel_rect: Rect2 = Rect2()
var _amber_no_item_mode: bool = false
var _play_ring_active: bool = false
var _play_ring_in_zone: bool = false
var _play_ring_t: float = 0.0
var _map_toast_timer: float = 0.0
var _map_toast_base_pos: Vector2 = Vector2.ZERO
var _map_toast_text: String = "线索不足 4"
var _tritrack_burst_played_this_match: bool = false
var _last_synced_scroll_y: float = -9999.0
var _last_hover_poll_mouse: Vector2 = Vector2(-9999.0, -9999.0)
var _last_hover_poll_scroll: int = -9999


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GameDB.clinical_theme
	get_tree().set_auto_accept_quit(false)

	_load_ui_prefs()

	engine = WhiteRoomEngine.new()
	ai_bot = WhiteRoomAiBot.new()
	_ai_worker_bot = WhiteRoomAiBot.new()
	_ai_worker_bot.difficulty_override = "master"
	net_mgr = NetMatchManager.new()
	net_mgr.name = "NetMatchManager"
	add_child(net_mgr)

	var capture_dir := _find_capture_arg()
	var tut_capture_dir := _find_tutorial_capture_arg()
	_in_capture_tour = (not capture_dir.is_empty()) or (not tut_capture_dir.is_empty())

	_build_scene_hierarchy()
	_connect_all_signals()
	_reparent_hand_for_mode(false)
	_sync_all_views(false)

	if not tut_capture_dir.is_empty():
		call_deferred("_run_tutorial_capture_tour", tut_capture_dir)
	elif _in_capture_tour:
		call_deferred("_run_screenshot_capture_tour", capture_dir)


func _exit_tree() -> void:
	_wait_and_reset_ai_worker()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_wait_and_reset_ai_worker()
		_persist_before_leave("window_closed")
		if net_mgr != null:
			net_mgr.stop_session()
		get_tree().quit()


func _load_ui_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(UI_PREFS_PATH) == OK:
		var saved_mode := String(cfg.get_value("tabletop", "hand_view_mode", "table_spread"))
		_preferred_hand_mode = "fan" if saved_mode == "fan" else "table_spread"


func _save_ui_prefs() -> void:
	if _in_capture_tour:
		return
	var cfg := ConfigFile.new()
	cfg.load(UI_PREFS_PATH)
	cfg.set_value("tabletop", "hand_view_mode", _preferred_hand_mode)
	cfg.save(UI_PREFS_PATH)


func _find_capture_arg() -> String:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		if all_args[i] == "--capture-screenshots" and i + 1 < all_args.size():
			return String(all_args[i + 1])
	return ""


func _find_tutorial_capture_arg() -> String:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		if all_args[i] == "--capture-tutorial" and i + 1 < all_args.size():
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
		"hand_sort_mode": hand_fan.get_sort_mode() if hand_fan != null else "default",
		"hand_view_mode": hand_fan.get_hand_view_mode() if hand_fan != null else _preferred_hand_mode
	}


func _persist_before_leave(reason: String) -> void:
	if _in_capture_tour or _history_replay_mode or _in_tutorial_match or engine == null:
		return
	var ph := engine.get_phase()
	if ph != "deck_box" and ph != "game_over":
		if net_mgr == null or not net_mgr.is_online():
			SaveManager.save_live_autosave(_current_match_id, engine, _build_ui_context())
		if MatchTelemetry.has_active_match():
			MatchTelemetry.finalize_match(engine, reason)
	SaveManager.flush_pending_writes()
	MatchTelemetry.flush_pending_writes()


func _save_live_if_offline() -> void:
	if _in_capture_tour or _history_replay_mode or _in_tutorial_match or engine == null:
		return
	if net_mgr != null and net_mgr.is_online():
		return
	var ph := engine.get_phase()
	if ph != "deck_box" and ph != "game_over":
		SaveManager.schedule_live_autosave(_current_match_id, engine, _build_ui_context(), 0.45)


func _style_tabletop_scrollbar() -> void:
	if tabletop_scroll == null:
		return
	var vbar := tabletop_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size = Vector2(9.0, 0.0)
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.76, 0.81, 0.87, 0.28)
	sb_bg.set_corner_radius_all(4)
	sb_bg.content_margin_left = 2.0
	sb_bg.content_margin_right = 2.0

	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color("#64748B", 0.58)
	sb_grab.set_corner_radius_all(4)

	var sb_hov := StyleBoxFlat.new()
	sb_hov.bg_color = Color("#286684", 0.85)
	sb_hov.set_corner_radius_all(4)

	vbar.add_theme_stylebox_override("scroll", sb_bg)
	vbar.add_theme_stylebox_override("grabber", sb_grab)
	vbar.add_theme_stylebox_override("grabber_highlight", sb_hov)
	vbar.add_theme_stylebox_override("grabber_pressed", sb_hov)


func _build_scene_hierarchy() -> void:
	bg_rect = ColorRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = TabletopShader
	bg_mat.set_shader_parameter("night_blend", 0.0)
	bg_mat.set_shader_parameter("chaos_pulse", 0.0)
	bg_mat.set_shader_parameter("role_aura_color", Color("#3B6480"))
	bg_mat.set_shader_parameter("scroll_y", 0.0)
	bg_mat.set_shader_parameter("hand_zone_world_y", 68.0 + ZONE2_START_Y)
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
	top_bar.z_index = 60
	table_root.add_child(top_bar)

	# ==================== 左侧固定悬浮列（x = 16, width = 344） ====================
	hud = PlayerMonitorHud.new()
	hud.position = Vector2(16, 76)
	hud.size = Vector2(344, 668)
	hud.z_index = 45
	table_root.add_child(hud)

	opponent_pod = OpponentHudLib.OpponentOverviewPod.new()
	opponent_pod.position = Vector2(16, 752)
	opponent_pod.size = Vector2(344, 116)
	opponent_pod.z_index = 45
	opponent_pod.visible = false
	table_root.add_child(opponent_pod)

	sticky_deck_pod = StripsLib.StickyTurnDeckPod.new()
	sticky_deck_pod.position = Vector2(16, 876)
	sticky_deck_pod.size = Vector2(344, 192)
	sticky_deck_pod.z_index = 48
	table_root.add_child(sticky_deck_pod)

	# ==================== 右侧纵向自由滚动的白瓷长桌面（x = 376..1920, y = 68..1080） ====================
	tabletop_scroll = ScrollContainer.new()
	tabletop_scroll.name = "TabletopScroll"
	tabletop_scroll.position = Vector2(376, 68)
	tabletop_scroll.size = Vector2(1544, 1012)
	tabletop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabletop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tabletop_scroll.follow_focus = false
	tabletop_scroll.clip_contents = true
	tabletop_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	tabletop_scroll.z_index = 10
	table_root.add_child(tabletop_scroll)
	_style_tabletop_scrollbar()

	tabletop_canvas = Control.new()
	tabletop_canvas.name = "TabletopCanvas"
	tabletop_canvas.custom_minimum_size = Vector2(1528, 1580)
	tabletop_canvas.size = Vector2(1528, 1580)
	tabletop_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	tabletop_canvas.clip_contents = false
	tabletop_scroll.add_child(tabletop_canvas)

	# 第一区：一体式阳极氧化铝与深石板镶嵌沙盘托盘 + 7 张微暖骨瓷外围面板（268×102） + 硫酸建筑平面图（896×438）
	sandtable_tray = StripsLib.SandtableBoardTray.new()
	sandtable_tray.position = Vector2(20.0, 4.0)
	sandtable_tray.size = Vector2(1488.0, 452.0)
	sandtable_tray.z_index = 2
	tabletop_canvas.add_child(sandtable_tray)

	for i in range(LEFT_PANEL_IDS.size()):
		var pid := LEFT_PANEL_IDS[i]
		var slot := AutonomyMatSlot.new()
		slot.position = Vector2(ZONE1_CANVAS_X, 10.0 + float(i) * 112.0)
		slot.size = Vector2(268.0, 102.0)
		slot.z_index = 8
		tabletop_canvas.add_child(slot)
		slot.setup_panel(pid)
		mat_slots[pid] = slot

	map_board = HospitalMapBoard.new()
	map_board.position = Vector2(316.0, 10.0)
	map_board.size = Vector2(896.0, 438.0)
	map_board.z_index = 8
	tabletop_canvas.add_child(map_board)

	for i in range(RIGHT_PANEL_IDS.size()):
		var pid2 := RIGHT_PANEL_IDS[i]
		var slot2 := AutonomyMatSlot.new()
		slot2.position = Vector2(1232.0, 52.0 + float(i) * 126.0)
		slot2.size = Vector2(268.0, 102.0)
		slot2.z_index = 8
		tabletop_canvas.add_child(slot2)
		slot2.setup_panel(pid2)
		mat_slots[pid2] = slot2

	action_feed = OpponentHudLib.ActionFeedPod.new()
	action_feed.position = Vector2(484.0, 14.0)
	action_feed.size = Vector2(560.0, 38.0)
	action_feed.z_index = 26
	action_feed.visible = false
	tabletop_canvas.add_child(action_feed)

	# 沙盘托盘正下方：6 枚立体斜切标准行动机械按键槽（含越狱解锁【贴贴】）
	std_action_strip = StripsLib.StandardActionStrip.new()
	std_action_strip.position = Vector2(ZONE1_CANVAS_X, 460.0)
	std_action_strip.size = Vector2(ZONE_CONTENT_W, 50.0)
	std_action_strip.z_index = 18
	tabletop_canvas.add_child(std_action_strip)

	# 首屏直达：8 列 172×108 五态非黑即白在场蓝牌仪器台（0 张时高度为 0 零占位）
	blue_strip = StripsLib.FirstScreenBlueStrip.new()
	blue_strip.position = Vector2(ZONE1_CANVAS_X, 518.0)
	blue_strip.size = Vector2(ZONE_CONTENT_W, 0.0)
	blue_strip.z_index = 24
	blue_strip.use_external_hover_overlay = true
	blue_strip.visible = false
	tabletop_canvas.add_child(blue_strip)

	# 第二区 / 底部悬浮层：无框双形态物理手牌（首屏零滚动完整露出第 1 整排 7 张大手牌）
	floating_hand_layer = Control.new()
	floating_hand_layer.name = "FloatingHandLayer"
	floating_hand_layer.position = Vector2(376.0, 748.0)
	floating_hand_layer.size = Vector2(1528.0, 332.0)
	floating_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floating_hand_layer.clip_contents = false
	floating_hand_layer.z_index = 55
	floating_hand_layer.visible = false
	table_root.add_child(floating_hand_layer)

	hand_fan = HandFan.new()
	hand_fan.position = Vector2(ZONE1_CANVAS_X, ZONE2_START_Y)
	hand_fan.size = Vector2(ZONE_CONTENT_W, 332.0)
	hand_fan.z_index = 32
	hand_fan.set_use_external_hover_overlay(true)
	hand_fan.set_hand_view_mode(_preferred_hand_mode, false)
	tabletop_canvas.add_child(hand_fan)

	# 第三区：已打出常驻绿牌与已结算红牌归档陈列区（0 张时高度为 0 零占位）
	tableau_zone = StripsLib.TabletopTableauZone.new()
	tableau_zone.position = Vector2(ZONE1_CANVAS_X, ZONE2_START_Y + 344.0)
	tableau_zone.size = Vector2(ZONE_CONTENT_W, 0.0)
	tableau_zone.z_index = 22
	tableau_zone.use_external_hover_overlay = true
	tableau_zone.visible = false
	tabletop_canvas.add_child(tableau_zone)

	# 桌面最末端次级收纳：默认折叠 42px 深钢里程碑与奖项铭牌匣
	plaques_strip = StripsLib.MilestonesAwardsPlaqueStrip.new()
	plaques_strip.position = Vector2(ZONE1_CANVAS_X, ZONE2_START_Y + 360.0)
	plaques_strip.size = Vector2(ZONE_CONTENT_W, 42.0)
	plaques_strip.z_index = 18
	tabletop_canvas.add_child(plaques_strip)

	opponent_drawer = OpponentHudLib.OpponentTableauDrawer.new()
	opponent_drawer.position = Vector2(560.0, 84.0)
	opponent_drawer.size = Vector2(1158.0, 604.0)
	opponent_drawer.z_index = 175
	opponent_drawer.visible = false
	table_root.add_child(opponent_drawer)

	map_hint_bar = Control.new()
	map_hint_bar.position = Vector2(960.0, 464.0)
	map_hint_bar.size = Vector2(360.0, 34.0)
	map_hint_bar.z_index = 95
	map_hint_bar.visible = false
	map_hint_bar.draw.connect(_draw_map_hint_bar)
	map_hint_bar.gui_input.connect(_on_map_hint_input)
	table_root.add_child(map_hint_bar)

	tabletop_play_ring = Control.new()
	tabletop_play_ring.name = "TabletopPlayRing"
	tabletop_play_ring.position = Vector2(888.0, 370.0)
	tabletop_play_ring.size = Vector2(520.0, 196.0)
	tabletop_play_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabletop_play_ring.z_index = 36
	tabletop_play_ring.visible = false
	tabletop_play_ring.draw.connect(_draw_tabletop_play_ring)
	table_root.add_child(tabletop_play_ring)

	map_micro_toast = Control.new()
	map_micro_toast.name = "MapMicroToast"
	map_micro_toast.size = Vector2(104.0, 28.0)
	map_micro_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_micro_toast.z_index = 96
	map_micro_toast.visible = false
	map_micro_toast.draw.connect(_draw_map_micro_toast)
	table_root.add_child(map_micro_toast)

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

	context_tip_bubble = TutorialOverlayScript.ContextTipBubble.new()
	context_tip_bubble.z_index = 210
	context_tip_bubble.visible = false
	add_child(context_tip_bubble)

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

	card_hover_overlay = HoverOverlayScript.new()
	card_hover_overlay.z_index = 282
	add_child(card_hover_overlay)

	tutorial_overlay = TutorialOverlayScript.new()
	tutorial_overlay.z_index = 272
	tutorial_overlay.visible = false
	add_child(tutorial_overlay)

	vfx = VfxDirector.new()
	add_child(vfx)
	vfx.bind_targets(bg_mat, table_root, hud, [tabletop_scroll, floating_hand_layer, opponent_pod])


func _connect_all_signals() -> void:
	deck_box_view.start_match_requested.connect(_on_start_match_requested)
	if deck_box_view.has_signal("start_tutorial_requested"):
		deck_box_view.start_tutorial_requested.connect(_start_interactive_tutorial_match)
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
	setup_view.peek_board_toggled.connect(func(peeking: bool):
		if plaques_strip != null:
			if peeking and not _setup_peek_active:
				_plaques_expanded_before_peek = plaques_strip.expanded
				_setup_peek_active = true
				plaques_strip.set_expanded(true)
			elif not peeking and _setup_peek_active:
				_setup_peek_active = false
				plaques_strip.set_expanded(_plaques_expanded_before_peek)
		_sync_all_views(false)
	)
	setup_view.back_to_title_requested.connect(_on_back_to_box)
	setup_view.open_archive_requested.connect(func(): _open_case_archive())

	top_bar.quick_scout_route_pressed.connect(_on_quick_clue_scout_pressed)
	top_bar.quick_advance_chaos_pressed.connect(_on_quick_hazard_chaos_pressed)
	top_bar.open_milestones_pressed.connect(func(): _open_archive_drawer("milestones"))
	top_bar.open_played_pile_pressed.connect(func(): _open_archive_drawer("milestones"))
	top_bar.open_guide_pressed.connect(func(): quick_guide.open_guide(true))
	top_bar.open_archive_pressed.connect(func(): _open_case_archive())
	top_bar.undo_pressed.connect(_on_undo_pressed)
	top_bar.toggle_mute_pressed.connect(_on_toggle_mute)
	top_bar.toggle_fullscreen_pressed.connect(_toggle_window_fullscreen)
	top_bar.open_codex_pressed.connect(func(): codex_overlay.open_codex())
	if top_bar.has_signal("reset_context_tips_pressed"):
		top_bar.reset_context_tips_pressed.connect(_on_reset_context_tips_pressed)
	top_bar.back_to_box_pressed.connect(_on_back_to_box)
	if top_bar.has_signal("filter_target_clicked"):
		top_bar.filter_target_clicked.connect(_on_global_filter_target_clicked)
	if top_bar.has_signal("jump_section_requested"):
		top_bar.jump_section_requested.connect(_jump_to_tabletop_section)

	hud.role_skill_requested.connect(_on_role_skill_requested)
	hud.resource_chip_clicked.connect(_on_resource_chip_clicked)
	hud.resource_chip_drag_started.connect(_on_resource_chip_drag_started)
	hud.resource_chip_drag_updated.connect(_on_resource_chip_drag_updated)
	hud.resource_chip_drag_released.connect(_on_resource_chip_drag_released)
	hud.open_played_pile_requested.connect(func(): _jump_to_tabletop_section("tableau"))
	hud.tag_filter_toggled.connect(_on_hud_tag_filter_toggled)
	hud.tag_hovered_changed.connect(_on_hud_tag_hovered_changed)
	if hud.has_signal("filter_target_clicked"):
		hud.filter_target_clicked.connect(_on_global_filter_target_clicked)

	opponent_pod.inspect_tableau_requested.connect(_on_inspect_opponent_tableau)
	opponent_drawer.closed.connect(func(): _update_hand_input_gate())

	sticky_deck_pod.open_discard_viewer.connect(func(): _open_archive_drawer("discard"))
	sticky_deck_pod.shred_clicked.connect(func(): _on_standard_action_clicked("discard_card"))
	sticky_deck_pod.pass_turn_clicked.connect(_on_pass_turn_clicked)
	sticky_deck_pod.filter_target_clicked.connect(_on_global_filter_target_clicked)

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
	map_board.map_node_hovered.connect(_on_map_node_hovered)

	std_action_strip.standard_action_clicked.connect(_on_standard_action_clicked)

	plaques_strip.milestone_claim_requested.connect(_on_milestone_claim_requested)
	plaques_strip.award_fund_requested.connect(_on_award_fund_requested)
	plaques_strip.open_full_drawer_requested.connect(func(): _open_archive_drawer("milestones"))
	if plaques_strip.has_signal("layout_height_changed"):
		plaques_strip.layout_height_changed.connect(func(_h: float): _relayout_tabletop_zones())

	blue_strip.blue_card_action_clicked.connect(_on_blue_card_action_clicked)
	blue_strip.item_tokens_redeem_clicked.connect(_on_item_tokens_redeem_clicked)
	blue_strip.item_token_target_clicked.connect(_on_item_token_target_clicked)
	blue_strip.layout_height_changed.connect(func(_h: float): _relayout_tabletop_zones())
	blue_strip.card_hover_changed.connect(_on_tableau_card_hover_changed)

	tableau_zone.blue_card_action_clicked.connect(_on_blue_card_action_clicked)
	tableau_zone.item_tokens_redeem_clicked.connect(_on_item_tokens_redeem_clicked)
	tableau_zone.item_token_target_clicked.connect(_on_item_token_target_clicked)
	tableau_zone.layout_height_changed.connect(func(_h: float): _relayout_tabletop_zones())
	tableau_zone.card_hover_changed.connect(_on_tableau_card_hover_changed)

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
	hand_fan.target_filter_cleared.connect(_on_hand_target_filter_cleared)
	hand_fan.view_mode_changed.connect(_on_hand_view_mode_changed)
	hand_fan.layout_height_changed.connect(func(_h: float): _relayout_tabletop_zones())
	hand_fan.inline_discard_confirmed.connect(_on_inline_discard_confirmed)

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
	if prompt_tray.has_signal("burst_cancel_requested"):
		prompt_tray.burst_cancel_requested.connect(_on_burst_prompt_cancelled)
	if prompt_tray.has_signal("morning_card_toggled"):
		prompt_tray.morning_card_toggled.connect(_on_morning_card_toggled)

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

	quick_guide.open_tutorial_requested.connect(_start_interactive_tutorial_match)
	quick_guide.closed.connect(func(): _update_hand_input_gate())
	codex_overlay.closed.connect(func(): _update_hand_input_gate())
	tutorial_overlay.finished.connect(func(): _update_hand_input_gate())
	tutorial_overlay.exit_to_menu_requested.connect(func():
		tutorial_overlay.close_tutorial_silently()
		_on_back_to_box()
	)
	tutorial_overlay.continue_playing_requested.connect(func():
		tutorial_overlay.close_tutorial_silently()
		_in_tutorial_match = false
		if deck_box_view != null and deck_box_view.has_method("mark_first_enter_prompt_seen"):
			deck_box_view.call("mark_first_enter_prompt_seen")
		var std_chaps: Array = ["all"]
		if deck_box_view != null:
			if deck_box_view.has_method("get_s1_standard_chapter_keys"):
				std_chaps = deck_box_view.call("get_s1_standard_chapter_keys")
			elif deck_box_view.has_method("get_selected_chapter_keys"):
				std_chaps = deck_box_view.call("get_selected_chapter_keys")
		_last_match_config = {
			"mode": "solo",
			"chapters": std_chaps.duplicate(),
			"dual": false
		}
		_current_match_id = "m_%d_%d" % [int(Time.get_unix_time_from_system()), int(engine.state.get("seed", 20261206))]
		MatchTelemetry.begin_match(engine)
		SaveManager.clear_morning_checkpoints_for_new_match()
		SaveManager.save_morning_checkpoint(_current_match_id, int(engine.state.get("day", 2)), engine, _build_ui_context())
		_save_live_if_offline()
		if autonomy_popover != null and "tutorial_restrict_seat_stamina_only" in autonomy_popover:
			autonomy_popover.set("tutorial_restrict_seat_stamina_only", false)
		if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
			prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)
		_update_hand_input_gate()
		_sync_all_views(false)
	)

	endgame_view.play_again_requested.connect(func():
		_history_replay_mode = false
		if net_mgr != null and net_mgr.is_online():
			net_mgr.stop_session()
		if _last_match_config.has("ai_difficulty") and deck_box_view != null:
			deck_box_view.ai_difficulty = WhiteRoomAiBot.normalize_difficulty(String(_last_match_config["ai_difficulty"]))
		_on_start_match_requested(
			String(_last_match_config["mode"]),
			_last_match_config["chapters"],
			bool(_last_match_config["dual"])
		)
	)
	endgame_view.back_to_box_requested.connect(_on_back_to_box)
	if endgame_view.has_signal("start_first_standard_match_requested"):
		endgame_view.start_first_standard_match_requested.connect(_on_start_first_standard_match_from_tutorial)
	endgame_view.back_to_archive_requested.connect(func():
		_history_replay_mode = false
		endgame_view.visible = false
		deck_box_view.visible = true
		_open_case_archive("history")
	)


# ==================== 长桌面三分区动态排布与顺滑滚动 ====================

func _reparent_hand_for_mode(play_sound: bool = false) -> void:
	if hand_fan == null or tabletop_canvas == null or floating_hand_layer == null:
		return
	var in_spread := hand_fan.is_table_spread_mode()
	if in_spread:
		floating_hand_layer.visible = false
		if hand_fan.get_parent() != tabletop_canvas:
			if hand_fan.get_parent() != null:
				hand_fan.get_parent().remove_child(hand_fan)
			tabletop_canvas.add_child(hand_fan)
		hand_fan.position = Vector2(ZONE1_CANVAS_X, ZONE2_START_Y)
		hand_fan.z_index = 32
		if play_sound:
			Sfx.play_fan_spread(hand_fan.get_card_count())
	else:
		floating_hand_layer.visible = true
		if hand_fan.get_parent() != floating_hand_layer:
			if hand_fan.get_parent() != null:
				hand_fan.get_parent().remove_child(hand_fan)
			floating_hand_layer.add_child(hand_fan)
		hand_fan.position = Vector2.ZERO
		hand_fan.z_index = 55
		if play_sound:
			Sfx.play_fan_gather()
	_relayout_tabletop_zones()


func _relayout_tabletop_zones() -> void:
	if tabletop_canvas == null or hand_fan == null or tableau_zone == null:
		return
	var cur_y := ZONE2_START_Y
	if blue_strip != null and blue_strip.visible and blue_strip.size.y > 1.0:
		blue_strip.position = Vector2(ZONE1_CANVAS_X, 518.0)
		cur_y = 518.0 + blue_strip.size.y + 12.0

	var hand_top_y := cur_y
	var bottom_pad := 36.0
	if hand_fan.is_table_spread_mode():
		hand_fan.position = Vector2(ZONE1_CANVAS_X, hand_top_y)
		cur_y = hand_top_y + hand_fan.size.y + 36.0
	else:
		cur_y = maxf(cur_y, 708.0)
		bottom_pad = 328.0

	var z3_top_y := cur_y
	tableau_zone.position = Vector2(ZONE1_CANVAS_X, z3_top_y)
	if tableau_zone.visible and tableau_zone.size.y > 1.0:
		cur_y = z3_top_y + tableau_zone.size.y + 18.0

	if plaques_strip != null:
		plaques_strip.position = Vector2(ZONE1_CANVAS_X, cur_y)
		cur_y += plaques_strip.size.y

	var total_h := maxf(1012.0, cur_y + bottom_pad)
	tabletop_canvas.custom_minimum_size = Vector2(1528.0, total_h)
	tabletop_canvas.size = Vector2(1528.0, total_h)
	if bg_mat != null:
		bg_mat.set_shader_parameter("hand_zone_world_y", 68.0 + hand_top_y)


func _smooth_scroll_to(target_y: float, dur: float = 0.24) -> void:
	if tabletop_scroll == null or tabletop_canvas == null:
		return
	var max_scr := maxf(0.0, tabletop_canvas.custom_minimum_size.y - tabletop_scroll.size.y)
	var clamped := int(round(clampf(target_y, 0.0, max_scr)))
	if _scroll_tween != null and _scroll_tween.is_valid():
		_scroll_tween.kill()
	if _in_capture_tour or DisplayServer.get_name() == "headless" or dur <= 0.01:
		tabletop_scroll.scroll_vertical = clamped
		if bg_mat != null:
			bg_mat.set_shader_parameter("scroll_y", float(clamped))
		return
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(tabletop_scroll, "scroll_vertical", clamped, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _jump_to_tabletop_section(section_key: String) -> void:
	Sfx.play_button()
	match section_key:
		"board":
			_smooth_scroll_to(0.0)
		"hand":
			if hand_fan != null and hand_fan.is_table_spread_mode():
				_smooth_scroll_to(maxf(0.0, hand_fan.position.y - 20.0))
			elif hand_fan != null:
				hand_fan.set_hand_view_mode("table_spread", true)
				_smooth_scroll_to(maxf(0.0, hand_fan.position.y - 20.0))
		"tableau":
			if tableau_zone != null and tableau_zone.visible and tableau_zone.size.y > 1.0:
				_smooth_scroll_to(maxf(0.0, tableau_zone.position.y - 24.0))
			elif blue_strip != null and blue_strip.visible:
				_smooth_scroll_to(0.0)
			elif plaques_strip != null:
				_smooth_scroll_to(maxf(0.0, plaques_strip.position.y - 24.0))


func _clear_hover_card_and_preview() -> void:
	hovered_hand_card_id = ""
	if hand_fan != null:
		hand_fan.set_hovered_card_by_id("")
	if card_hover_overlay != null:
		card_hover_overlay.hide_detail()
	if blue_strip != null:
		blue_strip.set_synergy_cards([])
	if selected_hand_card_id.is_empty() and hud != null:
		hud.clear_hovered_card_payment_preview()


func _on_hand_view_mode_changed(new_mode: String) -> void:
	_clear_hover_card_and_preview()
	_preferred_hand_mode = "fan" if new_mode == "fan" else "table_spread"
	_save_ui_prefs()
	_reparent_hand_for_mode(true)
	if batch_discard_bar != null:
		if batch_discard_bar.has_method("set_drawer_expanded"):
			batch_discard_bar.call("set_drawer_expanded", _preferred_hand_mode == "table_spread")
	_save_live_if_offline()


func _sync_scroll_parallax_and_active_section() -> void:
	if tabletop_scroll == null:
		return
	var sy := float(tabletop_scroll.scroll_vertical)
	if absf(sy - _last_synced_scroll_y) > 0.01:
		_last_synced_scroll_y = sy
		if bg_mat != null:
			bg_mat.set_shader_parameter("scroll_y", sy)
	if top_bar != null:
		var sec := "board"
		if hand_fan != null and hand_fan.is_table_spread_mode():
			var z3_top := tableau_zone.position.y if tableau_zone != null else 1300.0
			if sy >= z3_top - 280.0:
				sec = "tableau"
			elif sy >= 360.0:
				sec = "hand"
		else:
			if sy >= 420.0:
				sec = "tableau"
		top_bar.set_active_section(sec)


# ==================== 全局恒定字号悬停详情框联动 ====================

func _on_tableau_card_hover_changed(card_node: Control, hov: bool) -> void:
	if card_hover_overlay == null:
		return
	if hov and card_node is PhysicalCard:
		card_hover_overlay.show_for_card(card_node as PhysicalCard, 76.0)
	elif not hov and card_hover_overlay.get_tracked_card() == card_node:
		card_hover_overlay.hide_detail()


func _poll_global_hovered_physical_card() -> void:
	if _in_capture_tour or card_hover_overlay == null or DisplayServer.get_name() == "headless":
		return
	if not hovered_hand_card_id.is_empty() and hand_fan != null and hand_fan.visible:
		var hc := hand_fan.get_card_node(hovered_hand_card_id)
		if hc != null and is_instance_valid(hc) and hc.is_visible_in_tree():
			if card_hover_overlay.get_tracked_card() != hc:
				card_hover_overlay.show_for_card(hc, 76.0)
			return

	var cur_m := get_global_mouse_position()
	var cur_scr := tabletop_scroll.scroll_vertical if tabletop_scroll != null else 0
	var tracked_prev := card_hover_overlay.get_tracked_card()
	var tracked_invalid := tracked_prev != null and (not is_instance_valid(tracked_prev) or not tracked_prev.is_visible_in_tree())
	if not tracked_invalid and cur_scr == _last_hover_poll_scroll and cur_m.distance_squared_to(_last_hover_poll_mouse) < 0.25:
		return
	_last_hover_poll_mouse = cur_m
	_last_hover_poll_scroll = cur_scr

	var vp := get_viewport()
	if vp == null:
		return
	var ctrl: Control = vp.gui_get_hovered_control()
	var found_pc: PhysicalCard = null
	while ctrl != null:
		if ctrl is PhysicalCard:
			found_pc = ctrl as PhysicalCard
			break
		ctrl = ctrl.get_parent_control()

	if found_pc != null and is_instance_valid(found_pc) and found_pc.is_visible_in_tree() and not found_pc.is_face_down():
		found_pc.use_external_hover_overlay = true
		var safe_y := 20.0 if (setup_view.visible or codex_overlay.visible or endgame_view.visible or prompt_tray.visible or archive_drawer.visible) else 76.0
		if card_hover_overlay.get_tracked_card() != found_pc or not card_hover_overlay.is_detail_visible():
			card_hover_overlay.show_for_card(found_pc, safe_y)
	else:
		var tracked := card_hover_overlay.get_tracked_card()
		if tracked != null and hovered_hand_card_id.is_empty():
			card_hover_overlay.hide_detail()


# ==================== 寻源筛选高亮 ====================

func _on_hud_tag_filter_toggled(tag_key: String) -> void:
	locked_tag_filter = tag_key
	if tag_key.is_empty():
		if active_target_filter.begins_with("tag:"):
			active_target_filter = ""
			_apply_global_target_filter_highlights()
	else:
		active_target_filter = "tag:" + tag_key
		_apply_global_target_filter_highlights()


func _on_hud_tag_hovered_changed(tag_key: String) -> void:
	var eff := tag_key if not tag_key.is_empty() else locked_tag_filter
	hand_fan.set_highlighted_tag(eff)
	if blue_strip != null:
		blue_strip.set_highlighted_tag(eff)
	tableau_zone.set_highlighted_tag(eff)


func _on_global_filter_target_clicked(target_key: String) -> void:
	Sfx.play_button()
	if active_target_filter == target_key:
		active_target_filter = ""
		locked_tag_filter = ""
	else:
		active_target_filter = target_key
		if target_key.begins_with("tag:"):
			locked_tag_filter = target_key.substr(4)
		else:
			locked_tag_filter = ""
	_apply_global_target_filter_highlights()


func _on_hand_target_filter_cleared() -> void:
	active_target_filter = ""
	locked_tag_filter = ""
	_apply_global_target_filter_highlights()


func _apply_global_target_filter_highlights() -> void:
	var tk := active_target_filter
	if top_bar != null and top_bar.has_method("set_active_filter_target"):
		top_bar.call("set_active_filter_target", tk)
	if hud != null and hud.has_method("set_active_filter_target"):
		hud.call("set_active_filter_target", tk)
	var hand_matches := 0
	if hand_fan != null and hand_fan.has_method("set_target_filter"):
		hand_matches = int(hand_fan.call("set_target_filter", tk))
	if blue_strip != null:
		blue_strip.set_active_filter_target(tk)
	if tableau_zone != null:
		tableau_zone.set_active_filter_target(tk)

	for pan_id in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pan_id]
		if slot.has_method("set_filter_highlighted"):
			slot.call("set_filter_highlighted", false)
	if std_action_strip != null:
		std_action_strip.set_highlighted_actions([])
	if sticky_deck_pod != null:
		sticky_deck_pod.sync_pod({"active_filter_target": tk, "highlighted_actions": []})
	if hud != null and hud.has_method("set_hero_skill_filter_highlight"):
		hud.call("set_hero_skill_filter_highlight", false)

	if tk.is_empty():
		return

	var col := GameDB.target_color(tk)
	var std_keys: Array = []
	var panel_keys: Array = []
	match tk:
		"authority":
			std_keys = ["cooperate_exp"]
			panel_keys = ["teacher_ye"]
		"sanity":
			std_keys = ["meditate"]
			panel_keys = ["sky_tree"]
		"bond":
			std_keys = ["cuddle"]
			panel_keys = ["sky_tree"]
		"route":
			std_keys = ["scout_route"]
			panel_keys = ["wooden_cabin"]
		"chaos":
			std_keys = ["sabotage"]
			panel_keys = ["liulan"]
		"stamina":
			if hand_matches == 0:
				std_keys = ["discard_card"]
			panel_keys = ["nurse"]
		"psy":
			panel_keys = ["kishimoto"]
		"trust":
			panel_keys = ["yangdai"]
		"opp", "opportunity":
			std_keys = ["act_cute"]
			panel_keys = ["sky_tree"]
		"clue":
			panel_keys = ["wooden_cabin"]
		"hazard":
			panel_keys = ["liulan"]
		"card", "draw":
			panel_keys = ["teacher_ye"]
		"expValue":
			std_keys = ["cooperate_exp", "scout_route", "sabotage"]

	if std_action_strip != null:
		std_action_strip.set_highlighted_actions(std_keys)
	if sticky_deck_pod != null:
		sticky_deck_pod.sync_pod({"active_filter_target": tk, "highlighted_actions": std_keys})
	for pk in panel_keys:
		if mat_slots.has(pk):
			var p_slot: AutonomyMatSlot = mat_slots[pk]
			if p_slot.has_method("set_filter_highlighted"):
				p_slot.call("set_filter_highlighted", true, col)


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
		or tutorial_overlay.should_block_hand_gate()
		or autonomy_popover.visible
		or _night_animating
		or (opponent_drawer != null and opponent_drawer.visible)
	)
	hand_fan.input_enabled = not modal_blocking
	hand_fan.set_modal_input_blocked(modal_blocking)


func _get_last_undo_action_label() -> String:
	var logs: Array = engine.state.get("logs", [])
	if logs.is_empty():
		return "上一步行动"
	var tail := String(logs[logs.size() - 1])
	if tail.length() > 14:
		return tail.substr(0, 14)
	return tail


func _process(delta: float) -> void:
	if tutorial_overlay != null and tutorial_overlay.should_lock_first_screen_scroll():
		if tabletop_scroll != null:
			if tabletop_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_SHOW_NEVER:
				tabletop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
			if tabletop_scroll.scroll_vertical != 0:
				tabletop_scroll.scroll_vertical = 0
	elif tabletop_scroll != null and tabletop_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER:
		tabletop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

	_sync_tutorial_zone_reveals()
	_update_hand_input_gate()
	_sync_scroll_parallax_and_active_section()
	_poll_global_hovered_physical_card()

	if _play_ring_active and tabletop_play_ring != null and tabletop_play_ring.visible:
		_play_ring_t += delta
		tabletop_play_ring.queue_redraw()

	if _map_toast_timer > 0.0 and map_micro_toast != null:
		_map_toast_timer = maxf(0.0, _map_toast_timer - delta)
		var prog_t := 1.0 - (_map_toast_timer / 1.20)
		map_micro_toast.position = _map_toast_base_pos - Vector2(0.0, prog_t * 14.0)
		map_micro_toast.modulate.a = clampf(_map_toast_timer / 0.30, 0.0, 1.0)
		if _map_toast_timer <= 0.001:
			map_micro_toast.visible = false
		else:
			map_micro_toast.queue_redraw()

	if context_tip_bubble != null:
		context_tip_bubble.evaluate_for_tabletop(self, delta)

	if OS.has_feature("editor"):
		_hot_reload_timer += delta
		if _hot_reload_timer >= 2.5:
			_hot_reload_timer = 0.0
			if GameDB.poll_hot_reload():
				engine.reload_definitions_from_db()
				_sync_all_views(false)
				vfx.spawn_floating_text(Vector2(960, 108), "已热更新卡牌数据", GameDB.COL_TEAL_BRIGHT)

	if sticky_deck_pod != null and hand_fan != null:
		var srect := sticky_deck_pod.get_shred_global_rect()
		var drect := sticky_deck_pod.get_discard_global_rect()
		hand_fan.set_shred_rect(srect)
		hand_fan.set_discard_pile_rect(drect)
		var mpos := get_global_mouse_position()
		var lmb_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		sticky_deck_pod.set_shred_hovered(
			hand_fan.input_enabled
			and (not _batch_discard_mode)
			and (not hand_fan.is_inline_discard_active())
			and lmb_down
			and srect.has_point(mpos)
		)

	if batch_discard_bar != null and batch_discard_bar.visible and hand_fan != null:
		var bar_r: Rect2 = hand_fan.get_sort_bar_global_rect()
		batch_discard_bar.position = Vector2(404.0, clampf(bar_r.position.y - 3.0, 72.0, 1032.0))

	if _night_animating or _endgame_transitioning or _history_replay_mode:
		return

	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_step_ai_if_needed(delta)


func _input(event: InputEvent) -> void:
	if vfx != null:
		if event is InputEventMouseMotion:
			if (event as InputEventMouseMotion).relative.length_squared() >= 4.0:
				vfx.notify_pointer_activity()
		elif event is InputEventMouseButton:
			vfx.notify_pointer_activity()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			vfx.notify_pointer_activity()

	if tutorial_overlay != null and tutorial_overlay.should_lock_first_screen_scroll():
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if tabletop_scroll != null:
					tabletop_scroll.scroll_vertical = 0
				get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_F5 or event.keycode == KEY_F9:
				get_viewport().set_input_as_handled()
				return
			if event.keycode == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
				if tutorial_overlay.is_undo_allowed():
					_on_undo_pressed()
				get_viewport().set_input_as_handled()
				return
			if event.keycode == KEY_TAB:
				if (
					hand_fan != null
					and hand_fan.visible
					and not _night_animating
					and not tutorial_overlay.is_confirm_modal_open()
					and (prompt_tray == null or not prompt_tray.visible)
					and (autonomy_popover == null or not autonomy_popover.visible)
				):
					hand_fan.toggle_hand_view_mode()
				get_viewport().set_input_as_handled()
				return
			if event.keycode == KEY_ESCAPE:
				if autonomy_popover != null and autonomy_popover.visible:
					Sfx.play_button()
					autonomy_popover.visible = false
					autonomy_popover.closed.emit()
				elif payment_bar != null and payment_bar.visible or _board_pick_mode != "none":
					Sfx.play_button()
					_clear_selection_and_targeting(true)
					_sync_all_views(false)
				else:
					_clear_hover_card_and_preview()
					tutorial_overlay.request_escape_prompt()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if autonomy_popover != null and autonomy_popover.visible:
				Sfx.play_button()
				autonomy_popover.visible = false
				autonomy_popover.closed.emit()
				get_viewport().set_input_as_handled()
				return
			if payment_bar != null and payment_bar.visible or _board_pick_mode != "none":
				Sfx.play_button()
				_clear_selection_and_targeting(true)
				_sync_all_views(false)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Z and (event.ctrl_pressed or event.meta_pressed):
			_on_undo_pressed()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F8 and OS.has_feature("editor"):
			if GameDB.poll_hot_reload():
				engine.reload_definitions_from_db()
				_sync_all_views(false)
				Sfx.play_stamp()
				vfx.spawn_floating_text(Vector2(960, 108), "已热重载最新数据 · F8", GameDB.COL_TEAL_BRIGHT)
			else:
				engine.reload_definitions_from_db()
				_sync_all_views(false)
				Sfx.play_button()
				vfx.spawn_floating_text(Vector2(960, 108), "当前已是最新数据 · F8", GameDB.COL_TEAL_BRIGHT)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F11:
			_toggle_window_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F5:
			if not _in_tutorial_match and not deck_box_view.visible and not endgame_view.visible and (net_mgr == null or not net_mgr.is_online()):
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
				hand_fan.toggle_hand_view_mode()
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
		if _board_pick_mode == "clue_scout" or _board_pick_mode == "std_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			Sfx.play_button()
			_clear_selection_and_targeting(true)
			_sync_all_views(false)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if tutorial_overlay.visible:
			tutorial_overlay.request_escape_prompt()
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
		elif not active_target_filter.is_empty():
			active_target_filter = ""
			locked_tag_filter = ""
			_apply_global_target_filter_highlights()
		elif _batch_discard_mode:
			_exit_batch_discard_mode()
		elif _board_pick_mode == "clue_scout" or _board_pick_mode == "std_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			_clear_selection_and_targeting(true)
			_sync_all_views(false)


# ==================== 病历存取与历史结案回放 ====================

func _open_case_archive(default_tab: String = "") -> void:
	var eng_ref: WhiteRoomEngine = null if (deck_box_view.visible or _history_replay_mode or _in_tutorial_match or (net_mgr != null and net_mgr.is_online())) else engine
	case_archive.open_archive(eng_ref, _current_match_id, _build_ui_context(), default_tab)
	_update_hand_input_gate()


func _load_and_enter_record(record_key: String) -> void:
	_wait_and_reset_ai_worker()
	var loaded := SaveManager.load_record_bundle(record_key)
	if not bool(loaded.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 128), String(loaded.get("reason", "病历不存在")), GameDB.COL_HAZARD)
		return

	if not _in_tutorial_match and not deck_box_view.visible and engine.get_phase() != "deck_box" and engine.get_phase() != "game_over":
		SaveManager.save_before_load_backup(_current_match_id, engine, _build_ui_context())

	if net_mgr != null and net_mgr.is_online():
		net_mgr.stop_session()

	var canon: Dictionary = loaded["canonical_state"]
	var undo_t: Array = loaded.get("undo_tail", [])
	if not engine.load_canonical_state(canon, undo_t):
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 128), "病历状态恢复失败", GameDB.COL_HAZARD)
		return

	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_match_session_seq += 1
	_in_tutorial_match = false
	_night_animating = false
	_history_replay_mode = false
	if autonomy_popover != null and "tutorial_restrict_seat_stamina_only" in autonomy_popover:
		autonomy_popover.set("tutorial_restrict_seat_stamina_only", false)
	if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
		prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)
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
			"dual": bool(engine.state.get("dualRoleMode", false)),
			"ai_difficulty": String(engine.state.get("aiDifficulty", "normal"))
		}
	if not _last_match_config.has("ai_difficulty"):
		_last_match_config["ai_difficulty"] = String(engine.state.get("aiDifficulty", "normal"))
	if u_ctx.has("hand_view_mode"):
		var rec_mode := String(u_ctx["hand_view_mode"])
		_preferred_hand_mode = "fan" if rec_mode == "fan" else "table_spread"
		hand_fan.set_hand_view_mode(_preferred_hand_mode, false)
		_reparent_hand_for_mode(false)

	viewed_player_id = "p1"
	_last_opp_lit_node_id = ""
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	case_archive.visible = false
	deck_box_view.visible = false
	endgame_view.visible = false
	if opponent_drawer != null:
		opponent_drawer.visible = false
	hand_fan.clear_newly_drawn_cards()
	hand_fan.end_inline_discard_prompt()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	vfx.clear_transient_fx()
	_smooth_scroll_to(0.0, 0.0)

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
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_match_session_seq += 1
	_in_tutorial_match = false
	_night_animating = false
	viewed_player_id = "p1"
	_history_replay_mode = false
	_last_opp_lit_node_id = ""
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	hand_fan.clear_newly_drawn_cards()
	hand_fan.end_inline_discard_prompt()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	_smooth_scroll_to(0.0, 0.0)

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
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_match_session_seq += 1
	_in_tutorial_match = false
	_night_animating = false
	_history_replay_mode = false
	viewed_player_id = "p2"
	_last_opp_lit_node_id = ""
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	hand_fan.clear_newly_drawn_cards()
	hand_fan.end_inline_discard_prompt()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	_smooth_scroll_to(0.0, 0.0)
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
		"explore_outside_node":
			return engine.explore_outside_node(pid, String(payload.get("node_id", "")))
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

func _start_interactive_tutorial_match() -> void:
	_wait_and_reset_ai_worker()
	if not deck_box_view.visible and not _in_tutorial_match:
		_persist_before_leave("enter_tutorial")
	if net_mgr != null and net_mgr.is_online():
		net_mgr.stop_session()
	if deck_box_view != null and deck_box_view.has_method("mark_first_enter_prompt_seen"):
		deck_box_view.call("mark_first_enter_prompt_seen")

	_match_session_seq += 1
	var tut_seq := _match_session_seq
	_night_animating = false
	_endgame_transitioning = false
	vfx.clear_transient_fx()

	var switch_cb := func() -> void:
		if tut_seq != _match_session_seq:
			return
		_in_tutorial_match = true
		_history_replay_mode = false
		viewed_player_id = "p1"
		_last_opp_lit_node_id = ""
		_last_inline_discard_sig = ""
		_last_item_target_sig = ""
		active_target_filter = ""
		locked_tag_filter = ""
		_exit_batch_discard_mode()
		_clear_selection_and_targeting()
		_clear_hover_card_and_preview()
		_endgame_transitioning = false
		_night_animating = false
		if autonomy_popover != null and "tutorial_restrict_seat_stamina_only" in autonomy_popover:
			autonomy_popover.set("tutorial_restrict_seat_stamina_only", false)
		if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
			prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)

		deck_box_view.visible = false
		setup_view.visible = false
		quick_guide.visible = false
		endgame_view.visible = false
		codex_overlay.visible = false
		case_archive.visible = false
		archive_drawer.visible = false
		autonomy_popover.visible = false
		prompt_tray.visible = false
		if opponent_drawer != null:
			opponent_drawer.visible = false
		if card_hover_overlay != null:
			card_hover_overlay.hide_detail()

		hand_fan.clear_newly_drawn_cards()
		hand_fan.end_inline_discard_prompt()
		hand_fan.set_sort_mode("default", false)
		hand_fan.set_hand_view_mode("table_spread", false)
		_reparent_hand_for_mode(false)
		if blue_strip != null:
			blue_strip.clear_targetable_item_cards()
		tableau_zone.clear_targetable_item_cards()
		sticky_deck_pod.set_discard_target_active(false)

		engine.start_tutorial_v247_match()
		engine.pop_visual_events()
		_tritrack_burst_played_this_match = false
		_current_match_id = "m_tutorial_%d" % int(Time.get_unix_time_from_system())

		_smooth_scroll_to(0.0, 0.0)
		_sync_all_views(false)
		tutorial_overlay.start_interactive_tutorial(self)
		_sync_tutorial_zone_reveals()
		_update_hand_input_gate()

	if _in_capture_tour or DisplayServer.get_name() == "headless":
		switch_cb.call()
	else:
		var awake_done_cb := func() -> void:
			if tut_seq != _match_session_seq:
				return
			_update_hand_input_gate()
		vfx.play_hospital_awakening(switch_cb, awake_done_cb)


func _on_start_match_requested(mode: String, selected_chapters: Array, dual_role: bool) -> void:
	_wait_and_reset_ai_worker()
	if net_mgr != null and net_mgr.is_online() and mode != "pvp":
		net_mgr.stop_session()
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_match_session_seq += 1
	_in_tutorial_match = false
	_night_animating = false
	if autonomy_popover != null and "tutorial_restrict_seat_stamina_only" in autonomy_popover:
		autonomy_popover.set("tutorial_restrict_seat_stamina_only", false)
	if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
		prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)
	var chosen_ai_diff: String = deck_box_view.ai_difficulty if deck_box_view != null else "normal"
	_last_match_config = {
		"mode": mode,
		"chapters": selected_chapters.duplicate(),
		"dual": dual_role,
		"ai_difficulty": chosen_ai_diff
	}
	_history_replay_mode = false
	viewed_player_id = "p1"
	_last_opp_lit_node_id = ""
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_clear_hover_card_and_preview()
	_endgame_transitioning = false
	if opponent_drawer != null:
		opponent_drawer.visible = false
	hand_fan.clear_newly_drawn_cards()
	hand_fan.end_inline_discard_prompt()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	_smooth_scroll_to(0.0, 0.0)

	var start_seq := _match_session_seq
	var do_switch := func() -> void:
		if start_seq != _match_session_seq:
			return
		SaveManager.clear_morning_checkpoints_for_new_match()
		_tritrack_burst_played_this_match = false
		engine.start_new_match(mode, selected_chapters, dual_role, -1, chosen_ai_diff)
		if mode == "vs_ai":
			ai_bot.step_ai(engine, "p2")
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
	_wait_and_reset_ai_worker()
	_persist_before_leave("returned_to_menu")
	_match_session_seq += 1
	if net_mgr != null and net_mgr.is_online():
		net_mgr.stop_session()
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_in_tutorial_match = false
	_night_animating = false
	_history_replay_mode = false
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""
	if autonomy_popover != null:
		autonomy_popover.visible = false
		if "tutorial_restrict_seat_stamina_only" in autonomy_popover:
			autonomy_popover.set("tutorial_restrict_seat_stamina_only", false)
	if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
		prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_clear_hover_card_and_preview()
	_endgame_transitioning = false
	hand_fan.clear_newly_drawn_cards()
	hand_fan.end_inline_discard_prompt()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	if vfx != null:
		vfx.force_abort_all_transitions()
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
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("setup_confirm")
	MatchTelemetry.record_setup_confirmed(engine, actor_id, role_ids, talent_ids, keep_card_ids)
	var next_ph := engine.get_phase()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not next_ph.begins_with("setup_") and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour and not _in_tutorial_match:
		SaveManager.save_morning_checkpoint(_current_match_id, 1, engine, _build_ui_context())
	_save_live_if_offline()

	if not _in_capture_tour and DisplayServer.get_name() != "headless" and not next_ph.begins_with("setup_"):
		var door_seq := _match_session_seq
		var on_door_mid := func() -> void:
			if door_seq != _match_session_seq or deck_box_view.visible:
				return
			_play_event_list(evs)
			_sync_all_views(true)
		var on_door_done := func() -> void:
			if door_seq != _match_session_seq or deck_box_view.visible:
				return
			_update_hand_input_gate()
		vfx.play_ward_door_transition(int(engine.state.get("day", 1)), on_door_mid, on_door_done)
	else:
		_play_event_list(evs)
		_sync_all_views(true)


# ==================== 晨间与原位零弹窗子步骤交互 ====================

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
	if tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.should_require_all_morning_candidates() and card_ids.size() < 4:
		Sfx.play_quiet_clue_tap()
		vfx.spawn_floating_text(Vector2(1140, 620), "请先勾选全部 4 张新牌", GameDB.COL_TEAL_BRIGHT)
		_sync_all_views(false)
		return

	var actor_id := _get_human_morning_actor_id()
	var pre_cands: Array = (engine.get_player(actor_id).get("morningCandidates", []) as Array).duplicate()
	hand_fan.clear_newly_drawn_cards()
	if net_mgr != null and net_mgr.is_client():
		prompt_tray.visible = false
		net_mgr.send_action_to_host("submit_morning_buy", {"card_ids": card_ids})
		return

	var res := engine.submit_morning_buy(actor_id, card_ids)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "体力不足")), GameDB.COL_HAZARD)
		return
	if vfx != null:
		vfx.consume_morning_parked_stamina_chips(not card_ids.is_empty())
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("morning_buy")
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
		MatchTelemetry.record_morning_buy(engine, actor_id, pre_cands, card_ids)
	if engine.get_phase() == "day_action" and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour and not _in_tutorial_match:
		SaveManager.save_morning_checkpoint(_current_match_id, int(engine.state.get("day", 1)), engine, _build_ui_context())
	_save_live_if_offline()
	if not card_ids.is_empty():
		hand_fan.set_newly_drawn_cards(card_ids)
	_play_event_list(evs)
	_sync_all_views(true)


func _on_inline_discard_confirmed(selected_ids: Array, card_positions: Dictionary) -> void:
	if selected_ids.is_empty():
		return
	var dest_disc := sticky_deck_pod.get_discard_global_pos() if sticky_deck_pod != null else Vector2(188, 940)
	for i in range(selected_ids.size()):
		var cid := String(selected_ids[i])
		var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
		var from_pt: Vector2 = card_positions.get(cid, Vector2(960, 780))
		var is_last := (i == selected_ids.size() - 1)
		vfx.spawn_card_discard_flight(
			cdef,
			from_pt,
			dest_disc,
			func():
				if is_last and sticky_deck_pod != null:
					sticky_deck_pod.pulse_discard_pile(),
			float(i) * 0.055
		)
	hand_fan.end_inline_discard_prompt()
	if sticky_deck_pod != null:
		sticky_deck_pod.set_discard_target_active(false)
	_last_inline_discard_sig = ""
	_on_prompt_resolved({"card_ids": selected_ids})


func _on_item_token_target_clicked(card_id: String, global_pos: Vector2) -> void:
	var pr: Variant = engine.get_pending_prompt()
	if pr == null or typeof(pr) != TYPE_DICTIONARY or String((pr as Dictionary).get("kind", "")) != "place_item_token":
		return
	vfx.spawn_ripple(global_pos, Color("#10B981"), 78.0, 0.40)
	tableau_zone.clear_targetable_item_cards()
	_last_item_target_sig = ""
	_on_prompt_resolved({"card_id": card_id})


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
	if tutorial_overlay != null and tutorial_overlay.visible:
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		Sfx.play_error()
		return
	var p := engine.get_player(pid)
	var hand_arr: Array = p.get("hand", [])
	if hand_arr.is_empty():
		Sfx.play_error()
		vfx.spawn_floating_text(sticky_deck_pod.get_shred_global_rect().get_center(), "当前没有手牌可舍弃", GameDB.COL_HAZARD)
		return

	_clear_selection_and_targeting()
	_batch_discard_mode = true
	_batch_discard_ids.clear()
	if hand_fan.is_table_spread_mode() and tabletop_scroll.scroll_vertical < 260:
		_smooth_scroll_to(maxf(0.0, ZONE2_START_Y - 120.0))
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
		hand_fan.set_batch_discard_mode(false)
	_sync_board_and_hud_only()


func _sync_batch_discard_ui() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		_exit_batch_discard_mode()
		return
	var p := engine.get_player(pid)
	var hand_arr: Array = p.get("hand", [])
	var sta_per := engine.get_player_discard_stamina_gain(pid)
	hand_fan.set_batch_select_mode(true, _batch_discard_ids)
	hand_fan.set_batch_discard_mode(true)
	if batch_discard_bar.has_method("set_drawer_expanded"):
		batch_discard_bar.call("set_drawer_expanded", hand_fan.is_table_spread_mode())
	batch_discard_bar.open_bar(_batch_discard_ids.size(), hand_arr.size(), sta_per)
	var bar_r2: Rect2 = hand_fan.get_sort_bar_global_rect()
	batch_discard_bar.position = Vector2(404.0, clampf(bar_r2.position.y - 3.0, 72.0, 1032.0))
	sticky_deck_pod.batch_discard_active = true
	sticky_deck_pod.queue_redraw()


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
	var pos_map: Dictionary = {}
	for cid in chosen:
		pos_map[cid] = hand_fan.get_card_global_pos(cid)
	_exit_batch_discard_mode()

	var dest_disc := sticky_deck_pod.get_discard_global_pos()
	for idx in range(mini(chosen.size(), 6)):
		var dc := String(chosen[idx])
		vfx.spawn_card_discard_flight(GameDB.cards_by_id.get(dc, {}), pos_map.get(dc, Vector2(960, 780)), dest_disc, Callable(), float(idx) * 0.045)
	sticky_deck_pod.pulse_discard_pile()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_batch_discard_cards", {"card_ids": chosen})
		return

	var res := engine.perform_batch_discard_cards(pid, chosen)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(sticky_deck_pod.get_shred_global_rect().get_center(), String(res.get("reason", "无法舍弃")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	var sta_per := engine.get_player_discard_stamina_gain(pid)
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_cards_discarded_for_stamina(engine, pid, chosen, chosen.size() * sta_per)
	_save_live_if_offline()
	_play_event_list(evs, sticky_deck_pod.get_shred_global_rect().get_center())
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
	if card_hover_overlay != null:
		if card_id.is_empty():
			card_hover_overlay.hide_detail()
		else:
			var hc := hand_fan.get_card_node(card_id)
			if hc != null:
				card_hover_overlay.show_for_card(hc, 76.0)

	if blue_strip != null:
		if card_id.is_empty():
			blue_strip.set_synergy_cards([])
		else:
			var syn_ids := engine.get_synergy_blue_card_ids_for_hand_card(viewed_player_id, card_id)
			blue_strip.set_synergy_cards(syn_ids)
			if not syn_ids.is_empty() and vfx != null:
				var h_pos := hand_fan.get_card_global_pos(card_id)
				for bid in syn_ids:
					vfx.spawn_synergy_tether(h_pos, blue_strip.get_blue_card_global_pos(bid), Color("#38BDF8"), 0.28)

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


func _is_card_amber_no_item_mode(pid: String, card_id: String) -> bool:
	if pid.is_empty() or card_id.is_empty() or engine == null or engine.get_phase() != "day_action":
		return false
	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		return false
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if int(imm.get("addAnyItemTokens", 0)) <= 0:
		return false
	return engine._get_chargeable_item_blue_ids(engine.get_player(pid)).is_empty()


func _apply_amber_reminder_visuals(active: bool) -> void:
	_amber_no_item_mode = active
	if hand_fan != null and hand_fan.has_method("set_amber_reminder_mode"):
		hand_fan.set_amber_reminder_mode(active)
	if payment_bar != null and payment_bar.has_method("set_amber_no_item_notice"):
		payment_bar.call("set_amber_no_item_notice", active)
	if tabletop_play_ring != null:
		tabletop_play_ring.queue_redraw()


func _set_play_ring_state(active: bool, in_zone: bool) -> void:
	_play_ring_active = active
	_play_ring_in_zone = in_zone
	if tabletop_play_ring != null:
		tabletop_play_ring.visible = active
		if active:
			tabletop_play_ring.queue_redraw()


func _trigger_card_offset_preview_if_needed(pid: String, card_id: String, plan: Dictionary) -> void:
	if vfx == null or hand_fan == null or pid.is_empty() or card_id.is_empty():
		return
	var card_node := hand_fan.get_card_node(card_id)
	if card_node == null or not is_instance_valid(card_node):
		return
	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		return
	var eff_c := int(chk.get("effective_cost", GameDB.cards_by_id.get(card_id, {}).get("cost", 0)))
	var psy_u := int(plan.get("psy", 0))
	var tr_u := int(plan.get("trust", 0))
	if psy_u + tr_u > 0:
		vfx.start_hand_card_offset_preview(
			card_node,
			eff_c,
			plan,
			int(chk.get("psy_rate", 2)),
			int(chk.get("trust_rate", 3))
		)
	else:
		if card_node.has_method("reset_cost_roller"):
			card_node.call("reset_cost_roller")
		vfx.clear_hand_card_offset_preview()


func _on_hand_card_drag_state_changed(card_id: String, dragging: bool, _pointer_pos: Vector2, in_play_zone: bool, in_shred_zone: bool) -> void:
	if hand_fan.is_inline_discard_active():
		if sticky_deck_pod != null:
			sticky_deck_pod.set_discard_target_active(true)
		vfx.set_drag_drop_zone(false)
		_set_play_ring_state(false, false)
		return
	if not dragging or card_id.is_empty():
		vfx.set_drag_drop_zone(false)
		if selected_hand_card_id.is_empty():
			_set_play_ring_state(false, false)
			_apply_amber_reminder_visuals(false)
			if vfx != null:
				vfx.clear_hand_card_offset_preview()
		else:
			_set_play_ring_state(true, false)
		return

	var pid := _current_human_turn_player_id()
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var cname := String(cdef.get("name", card_id))
	var cost_txt := "消耗 %d 体力" % int(cdef.get("cost", 0))
	var playable_now := false
	if not pid.is_empty():
		var chk := engine.can_play_card(pid, card_id)
		playable_now = bool(chk.get("ok", false))
		var is_amber := _is_card_amber_no_item_mode(pid, card_id)
		_apply_amber_reminder_visuals(is_amber)
		if playable_now:
			var ap: Dictionary = chk.get("auto_plan", {})
			if selected_hand_card_id == card_id and not current_payment_plan.is_empty():
				ap = current_payment_plan.get("plan", ap)
			if is_amber and not payment_bar.visible:
				var plan_res_d := engine.compute_payment_plan(pid, card_id, int(ap.get("psy", 0)), int(ap.get("trust", 0)))
				current_payment_plan = plan_res_d
				payment_bar.open_for_card(card_id, cname, chk, plan_res_d)
				_apply_amber_reminder_visuals(true)
			_trigger_card_offset_preview_if_needed(pid, card_id, ap)
			var psy_u := int(ap.get("psy", 0))
			var tr_u := int(ap.get("trust", 0))
			cost_txt = "实付 %d 体力" % int(ap.get("stamina", chk.get("effective_cost", 0)))
			if psy_u > 0:
				cost_txt += " + %d 异能" % psy_u
			if tr_u > 0:
				cost_txt += " + %d 信任" % tr_u
		else:
			cost_txt = String(chk.get("reason", "条件未满足"))
	_set_play_ring_state(playable_now and not in_shred_zone, in_play_zone)
	vfx.set_drag_drop_zone(true, cname, cost_txt, in_play_zone, in_shred_zone)


func _on_hand_card_clicked(card_id: String, card_global_pos: Vector2) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_hand_card_allowed(card_id):
		tutorial_overlay.on_non_target_clicked("hand_card", card_id, card_global_pos)
		return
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
		_execute_play_card(pid, card_id, cur_p, card_global_pos, Vector2(1140, 480))
		return

	if _board_pick_mode == "std_scout":
		_board_pick_mode = "none"
		std_action_strip.set_active_action("")
		map_board.set_std_scout_mode(false)
		map_board.clear_selectable_nodes()
		map_hint_bar.visible = false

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
	var is_amber := _is_card_amber_no_item_mode(pid, card_id)
	_apply_amber_reminder_visuals(is_amber)
	_set_play_ring_state(selected_card_target_mode == "none", false)
	_trigger_card_offset_preview_if_needed(pid, card_id, plan_res.get("plan", auto_p))

	if selected_card_target_mode != "none":
		if tabletop_scroll.scroll_vertical > 80:
			_saved_scroll_before_target = tabletop_scroll.scroll_vertical
			_smooth_scroll_to(0.0, 0.22)
		_board_pick_mode = "card_target"
		var outer_only := (selected_card_target_mode == "map_outer" or selected_card_target_mode == "outer_map_node")
		var legal := engine.get_legal_map_nodes(pid, outer_only)
		var auth_boost := int(cdef.get("immediateEffect", {}).get("advanceAuthority", 0))
		map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]) + auth_boost)
		_show_map_hint(String(cdef.get("name", "")), true)
	else:
		if _board_pick_mode == "card_target":
			_board_pick_mode = "none"
			map_board.clear_selectable_nodes()
			map_hint_bar.visible = false
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.sync_from_tabletop()


func _on_payment_adjusted(psy_units: int, trust_units: int, _prefer_changed: String = "psy") -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or selected_hand_card_id.is_empty():
		return
	if tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.is_payment_adjustment_locked():
		var chk_t := engine.can_play_card(pid, selected_hand_card_id)
		var ap_t: Dictionary = chk_t.get("auto_plan", {})
		psy_units = int(ap_t.get("psy", psy_units))
		trust_units = int(ap_t.get("trust", trust_units))
		vfx.spawn_floating_text(Vector2(220, 690), "请先用异能把费用抵到 0 再打出", GameDB.COL_TEAL_BRIGHT)
	var plan_res := engine.compute_payment_plan(pid, selected_hand_card_id, psy_units, trust_units)
	current_payment_plan = plan_res
	payment_bar.update_plan(plan_res)
	_apply_amber_reminder_visuals(_amber_no_item_mode)
	var cdef: Dictionary = GameDB.cards_by_id.get(selected_hand_card_id, {})
	var clean_p: Dictionary = plan_res.get("plan", {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), clean_p)
	_trigger_card_offset_preview_if_needed(pid, selected_hand_card_id, clean_p)


func _on_payment_preset_requested(preset_mode: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or selected_hand_card_id.is_empty():
		return
	if tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.is_payment_adjustment_locked() and preset_mode == "pure_stamina":
		Sfx.play_quiet_clue_tap()
		vfx.spawn_floating_text(Vector2(220, 690), "请先用异能把费用抵到 0 再打出", GameDB.COL_TEAL_BRIGHT)
		preset_mode = "max_offset"
	var plan_res: Dictionary = {}
	if preset_mode == "pure_stamina":
		plan_res = engine.compute_payment_plan(pid, selected_hand_card_id, 0, 0)
	else:
		var chk := engine.can_play_card(pid, selected_hand_card_id)
		var ap: Dictionary = chk.get("auto_plan", {})
		plan_res = engine.compute_payment_plan(pid, selected_hand_card_id, int(ap.get("psy", 0)), int(ap.get("trust", 0)))
	current_payment_plan = plan_res
	payment_bar.update_plan(plan_res)
	_apply_amber_reminder_visuals(_amber_no_item_mode)
	var cdef: Dictionary = GameDB.cards_by_id.get(selected_hand_card_id, {})
	var clean_p2: Dictionary = plan_res.get("plan", {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), clean_p2)
	_trigger_card_offset_preview_if_needed(pid, selected_hand_card_id, clean_p2)


func _on_payment_confirmed(card_id: String, plan_wrapper: Dictionary) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		return
	var from_pos := hand_fan.get_card_global_pos(card_id)
	var clean_plan: Dictionary = plan_wrapper.get("plan", plan_wrapper)
	_execute_play_card(pid, card_id, clean_plan, from_pos, Vector2(1140, 480))


func _on_hand_card_dropped_to_play(card_id: String, drop_global_pos: Vector2) -> void:
	vfx.set_drag_drop_zone(false)
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_hand_card_allowed(card_id):
		tutorial_overlay.on_non_target_clicked("hand_card", card_id, drop_global_pos)
		_clear_selection_and_targeting()
		_sync_all_views(false)
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		_clear_selection_and_targeting()
		_sync_all_views(false)
		return
	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(drop_global_pos, String(chk.get("reason", "当前不可打出")), GameDB.COL_HAZARD)
		_clear_selection_and_targeting()
		_sync_all_views(false)
		return

	# 场上无物品牌时拖放通用放标牌：严禁松手直接结算，停靠在确认栏并脉冲琥珀提醒条等待二次确认
	if _is_card_amber_no_item_mode(pid, card_id):
		var cdef_amb: Dictionary = GameDB.cards_by_id.get(card_id, {})
		selected_hand_card_id = card_id
		selected_card_target_mode = String(chk.get("target_mode", "none"))
		hand_fan.set_selected_card(card_id)
		var auto_amb: Dictionary = chk.get("auto_plan", {"stamina": 0, "psy": 0, "trust": 0})
		var plan_amb := engine.compute_payment_plan(pid, card_id, int(auto_amb.get("psy", 0)), int(auto_amb.get("trust", 0)))
		current_payment_plan = plan_amb
		hud.set_hovered_card_payment_preview(cdef_amb.get("tags", []), plan_amb.get("plan", auto_amb))
		payment_bar.open_for_card(card_id, String(cdef_amb.get("name", card_id)), chk, plan_amb)
		_apply_amber_reminder_visuals(true)
		if payment_bar.has_method("pulse_amber_no_item_notice"):
			payment_bar.call("pulse_amber_no_item_notice")
		_set_play_ring_state(true, false)
		Sfx.play_quiet_clue_tap()
		_sync_board_and_hud_only(false)
		return

	var plan: Dictionary = chk.get("auto_plan", {})
	if selected_hand_card_id == card_id and not current_payment_plan.is_empty() and bool(current_payment_plan.get("valid", false)):
		plan = current_payment_plan.get("plan", plan)
	_execute_play_card(pid, card_id, plan, drop_global_pos, Vector2(1140, 460))


func _on_hand_card_dropped_to_discard(card_id: String) -> void:
	vfx.set_drag_drop_zone(false)
	if tutorial_overlay != null and tutorial_overlay.visible:
		_sync_all_views(false)
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		_sync_all_views(false)
		return
	var from_pt := hand_fan.get_card_global_pos(card_id)
	_clear_selection_and_targeting()
	vfx.spawn_card_discard_flight(GameDB.cards_by_id.get(card_id, {}), from_pt, sticky_deck_pod.get_discard_global_pos())
	sticky_deck_pod.pulse_discard_pile()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_batch_discard_cards", {"card_ids": [card_id]})
		return

	var res := engine.perform_batch_discard_cards(pid, [card_id])
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(sticky_deck_pod.get_shred_global_rect().get_center(), String(res.get("reason", "无法舍弃")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	Sfx.play_stamp()
	var sta_per := engine.get_player_discard_stamina_gain(pid)
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_cards_discarded_for_stamina(engine, pid, [card_id], sta_per)
	_save_live_if_offline()
	_play_event_list(evs, sticky_deck_pod.get_shred_global_rect().get_center())
	_sync_all_views(true)


func _on_card_targeting_started(card_id: String, anchor_global_pos: Vector2, target_mode: String) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_hand_card_allowed(card_id):
		hand_fan.cancel_interaction()
		return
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

	if tabletop_scroll.scroll_vertical > 80:
		_saved_scroll_before_target = tabletop_scroll.scroll_vertical
		_smooth_scroll_to(0.0, 0.18)

	_targeting_card_id = card_id
	_targeting_anchor_pos = anchor_global_pos
	_targeting_mode = target_mode
	var outer_only := (target_mode == "map_outer" or target_mode == "outer_map_node")
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var auth_boost := int(cdef.get("immediateEffect", {}).get("advanceAuthority", 0))
	var legal := engine.get_legal_map_nodes(pid, outer_only)
	map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]) + auth_boost)
	bezier_arrow.show_arrow(anchor_global_pos, get_global_mouse_position(), false, "")


func _on_card_targeting_updated(_card_id: String, pointer_global_pos: Vector2) -> void:
	if _targeting_card_id.is_empty():
		return
	var hit_nid := map_board.get_node_at_global_pos(pointer_global_pos)
	if not hit_nid.is_empty() and map_board.is_node_selectable(hit_nid):
		var snap_pos := map_board.get_node_global_pos(hit_nid)
		var summary := map_board.get_node_summary_text(hit_nid)
		bezier_arrow.show_arrow(_targeting_anchor_pos, snap_pos, true, summary)
	else:
		bezier_arrow.show_arrow(_targeting_anchor_pos, pointer_global_pos, false, "")


func _on_card_targeting_released(card_id: String, pointer_global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	bezier_arrow.hide_arrow()
	var hit_nid := map_board.get_node_at_global_pos(pointer_global_pos)
	var start_pt := _targeting_anchor_pos
	_targeting_card_id = ""
	if pid.is_empty() or hit_nid.is_empty() or not map_board.is_node_selectable(hit_nid):
		map_board.clear_selectable_nodes()
		if _saved_scroll_before_target > 0:
			_smooth_scroll_to(float(_saved_scroll_before_target), 0.20)
			_saved_scroll_before_target = -1
		_sync_all_views(false)
		return

	_saved_scroll_before_target = -1
	var chk := engine.can_play_card(pid, card_id)
	var plan: Dictionary = chk.get("auto_plan", {}).duplicate()
	if selected_hand_card_id == card_id and not current_payment_plan.is_empty() and bool(current_payment_plan.get("valid", false)):
		plan = current_payment_plan.get("plan", plan).duplicate()
	plan["target_node_id"] = hit_nid
	_execute_play_card(pid, card_id, plan, start_pt, map_board.get_node_global_pos(hit_nid))


func _build_green_stream_targets(cdef: Dictionary, evs: Array, local_id: String) -> Array:
	var targets: Array = []
	if hud == null:
		return targets
	var attr_res_map := {"physique": "stamina", "compute": "psy", "charm": "trust", "freedom": "opp", "perception": "clue", "scheme": "hazard"}
	for raw_ev in evs:
		if typeof(raw_ev) != TYPE_DICTIONARY:
			continue
		var ev := raw_ev as Dictionary
		if String(ev.get("player_id", local_id)) != local_id:
			continue
		var et := String(ev.get("type", ""))
		if et == "attr_delta" and int(ev.get("delta", 0)) > 0:
			var ak := String(ev.get("attr", "physique"))
			var rk := String(attr_res_map.get(ak, "stamina"))
			targets.append({
				"kind": "attr",
				"key": ak,
				"to_pos": hud.get_attr_slot_global_pos(ak),
				"color": GameDB.res_color(rk)
			})
		elif et == "res_delta" and int(ev.get("delta", 0)) > 0:
			var rk2 := String(ev.get("res", "stamina"))
			targets.append({
				"kind": "res",
				"key": rk2,
				"to_pos": hud.get_res_slot_global_pos(rk2),
				"color": GameDB.res_color(rk2)
			})
		elif et == "vital_delta" and int(ev.get("delta", 0)) > 0:
			var vk := String(ev.get("vital", "expValue"))
			targets.append({
				"kind": "vital",
				"key": vk,
				"to_pos": hud.get_vital_slot_global_pos(vk),
				"color": GameDB.res_color(vk)
			})
	for raw_tg in cdef.get("tags", []):
		var tg_s := String(raw_tg)
		if tg_s != "event":
			targets.append({
				"kind": "tag",
				"key": tg_s,
				"to_pos": hud.get_tag_slot_global_pos(tg_s),
				"color": GameDB.tag_color(tg_s)
			})
	return targets


func _execute_play_card(pid: String, card_id: String, plan: Dictionary, from_pos: Vector2, landing_pos: Vector2) -> void:
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var ctype := String(cdef.get("type", "green"))
	var pre_chk := engine.can_play_card(pid, card_id)
	var base_cost := int(cdef.get("cost", 0))
	var eff_cost := int(pre_chk.get("effective_cost", base_cost))
	var pre_syn_ids := engine.get_synergy_blue_card_ids_for_hand_card(pid, card_id)
	var sub_cov := int(plan.get("psy", 0)) * int(pre_chk.get("psy_rate", 2)) + int(plan.get("trust", 0)) * int(pre_chk.get("trust_rate", 3))
	var over_v := maxi(0, sub_cov - eff_cost)
	var sta_paid := maxi(0, int(plan.get("stamina", 0)))
	_saved_scroll_before_target = -1
	_clear_selection_and_targeting()
	hand_fan.clear_newly_drawn_cards()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("play_card", {"card_id": card_id, "plan": plan})
		return

	var res := engine.play_card(pid, card_id, plan)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(landing_pos, String(res.get("reason", "打出失败")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return

	if sta_paid > 0 and hud != null and vfx != null:
		vfx.spawn_chip_flight("stamina", -sta_paid, hud.get_res_slot_global_pos("stamina"), from_pos, 0.0, Callable(), "", false)

	if eff_cost < base_cost and blue_strip != null and not pre_syn_ids.is_empty():
		for bid in pre_syn_ids:
			var bpos := blue_strip.get_blue_card_global_pos(bid)
			blue_strip.pulse_card_trigger(bid)
			vfx.spawn_synergy_tether(bpos, from_pos, Color("#34D399"), 0.36)

	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.notify_tutorial_card_played(card_id)
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("play_card")

	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
		MatchTelemetry.record_card_played(engine, pid, card_id, plan, eff_cost, over_v)
	_save_live_if_offline()
	_sync_all_views(true)

	var dest_pos := landing_pos
	if ctype == "blue":
		var slot_pos := blue_strip.get_blue_card_global_pos(card_id) if blue_strip != null else Vector2(clampf(from_pos.x, 480.0, 1740.0), 638.0)
		dest_pos = slot_pos
		var blue_tag_targets: Array = []
		if hud != null:
			for raw_tg_b in cdef.get("tags", []):
				var tg_b := String(raw_tg_b)
				if tg_b != "event":
					blue_tag_targets.append({
						"to_pos": hud.get_tag_slot_global_pos(tg_b),
						"color": GameDB.tag_color(tg_b)
					})
		if blue_strip != null and DisplayServer.get_name() != "headless" and not _in_capture_tour:
			blue_strip.set_card_hidden_for_latch(card_id, true)
		var cap_bcid := card_id
		vfx.play_blue_card_resolution(cdef, from_pos, slot_pos, blue_tag_targets, func() -> void:
			if blue_strip != null:
				blue_strip.set_card_hidden_for_latch(cap_bcid, false)
				blue_strip.pulse_card_trigger(cap_bcid)
		)
	elif ctype == "red":
		dest_pos = Vector2(1060.0, 430.0)
		var red_pill := hud.get_personal_card_pill_global_pos("red") if hud != null else Vector2(290.0, 687.0)
		vfx.play_red_card_resolution(cdef, from_pos, dest_pos, red_pill)
	else:
		dest_pos = Vector2(clampf(from_pos.x, 680.0, 1420.0), 470.0)
		var green_pill := hud.get_personal_card_pill_global_pos("green") if hud != null else Vector2(144.0, 687.0)
		var g_streams := _build_green_stream_targets(cdef, evs, pid)
		vfx.play_green_card_resolution(cdef, from_pos, dest_pos, g_streams, green_pill)

	_play_event_list(evs, dest_pos)


func _clear_selection_and_targeting(restore_scroll: bool = false) -> void:
	selected_hand_card_id = ""
	selected_card_target_mode = "none"
	current_payment_plan.clear()
	_targeting_card_id = ""
	_dragging_chip_res = ""
	_apply_amber_reminder_visuals(false)
	_set_play_ring_state(false, false)
	if blue_strip != null:
		blue_strip.set_synergy_cards([])
	if hud != null:
		hud.clear_hovered_card_payment_preview()
	if vfx != null:
		vfx.set_drag_drop_zone(false)
		vfx.clear_hand_card_offset_preview()
	if payment_bar != null:
		payment_bar.visible = false
	if bezier_arrow != null:
		bezier_arrow.hide_arrow()
	if hand_fan != null:
		hand_fan.reset_all_card_cost_rollers()
		hand_fan.set_selected_card("")
	if _board_pick_mode == "card_target" or _board_pick_mode == "clue_scout" or _board_pick_mode == "std_scout":
		_board_pick_mode = "none"
	if std_action_strip != null:
		std_action_strip.set_active_action("")
	if map_board != null:
		map_board.set_std_scout_mode(false)
	if _board_pick_mode != "prompt_map":
		if map_board != null:
			map_board.clear_selectable_nodes()
		if map_hint_bar != null:
			map_hint_bar.visible = false
	if restore_scroll and _saved_scroll_before_target > 0:
		_smooth_scroll_to(float(_saved_scroll_before_target), 0.20)
	if restore_scroll:
		_saved_scroll_before_target = -1


# ==================== 地图直点前线探路、筹码拖拽、话事人与日常行动 ====================

func _show_map_micro_toast(node_id: String, text: String = "线索不足 4") -> void:
	if map_micro_toast == null or map_board == null:
		return
	var npos := map_board.get_node_global_pos(node_id)
	_map_toast_text = text
	var tw := GameDB.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if GameDB.font_bold != null else 66.0
	var box_w := maxf(104.0, tw + 38.0)
	map_micro_toast.size = Vector2(box_w, 28.0)
	_map_toast_base_pos = Vector2(
		clampf(npos.x - box_w * 0.5, 384.0, 1900.0 - box_w),
		maxf(74.0, npos.y - 54.0)
	)
	map_micro_toast.position = _map_toast_base_pos
	map_micro_toast.modulate = Color.WHITE
	map_micro_toast.visible = true
	_map_toast_timer = 1.20
	map_micro_toast.queue_redraw()


func is_map_micro_toast_visible() -> bool:
	return map_micro_toast != null and map_micro_toast.visible and _map_toast_timer > 0.0


func get_map_micro_toast_text() -> String:
	return _map_toast_text if is_map_micro_toast_visible() else ""


func _on_map_node_clicked(node_id: String) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible:
		if not tutorial_overlay.is_map_node_allowed(node_id):
			tutorial_overlay.on_non_target_clicked("map_node", node_id, map_board.get_node_global_pos(node_id))
			return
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
			if not _in_tutorial_match:
				MatchTelemetry.record_action(engine, "light_map_prompt", {"node_id": node_id})
			_save_live_if_offline()
			_play_event_list(evs, map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
		return

	if _board_pick_mode == "std_scout":
		var legal_std := engine.get_legal_map_nodes(pid, false)
		if not legal_std.has(node_id):
			Sfx.play_quiet_clue_tap()
			return
		_board_pick_mode = "none"
		std_action_strip.set_active_action("")
		map_board.set_std_scout_mode(false)
		map_board.clear_selectable_nodes()
		map_hint_bar.visible = false
		if net_mgr != null and net_mgr.is_client():
			net_mgr.send_action_to_host("perform_standard_action", {"action_key": "scout_route", "node_id": node_id})
			return
		var rs_std := engine.perform_standard_action(pid, "scout_route", node_id)
		if bool(rs_std.get("ok", false)):
			if engine.get_pending_prompt() != null and String((engine.get_pending_prompt() as Dictionary).get("kind", "")) == "light_map_node":
				engine.resolve_pending_prompt({"node_id": node_id})
			if context_tip_bubble != null:
				context_tip_bubble.notify_player_action("std_action")
			var ev_std := engine.pop_visual_events()
			if net_mgr != null and net_mgr.is_host():
				net_mgr.broadcast_state_from_host(engine, ev_std, rs_std)
			if not _in_tutorial_match:
				MatchTelemetry.record_action(engine, "std_scout", {"node_id": node_id})
			_save_live_if_offline()
			_play_event_list(ev_std, map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
			_sync_all_views(false)
		return

	if _board_pick_mode == "clue_scout":
		_board_pick_mode = "none"
		map_hint_bar.visible = false
		if not engine.is_tutorial_v247() and engine.is_outside_node_id(node_id):
			_execute_explore_outside_node(pid, node_id)
			return
		if net_mgr != null and net_mgr.is_client():
			net_mgr.send_action_to_host("advance_route_with_clues", {"node_id": node_id})
			return
		var res2 := engine.advance_route_with_clues(pid, node_id)
		if bool(res2.get("ok", false)):
			if context_tip_bubble != null:
				context_tip_bubble.notify_player_action("map_move")
			var evs2 := engine.pop_visual_events()
			if net_mgr != null and net_mgr.is_host():
				net_mgr.broadcast_state_from_host(engine, evs2, res2)
			if not _in_tutorial_match:
				MatchTelemetry.record_action(engine, "scout_with_clues", {"node_id": node_id})
			_save_live_if_offline()
			_play_event_list(evs2, map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
			_sync_all_views(false)
		return

	if _board_pick_mode == "card_target" and not selected_hand_card_id.is_empty():
		if engine.is_outside_node_id(node_id):
			Sfx.play_error()
			return
		var plan: Dictionary = current_payment_plan.get("plan", {}).duplicate()
		plan["target_node_id"] = node_id
		var from_pt := hand_fan.get_card_global_pos(selected_hand_card_id)
		_execute_play_card(pid, selected_hand_card_id, plan, from_pt, map_board.get_node_global_pos(node_id))
		return

	if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null:
		if not engine.is_tutorial_v247() and engine.is_outside_node_id(node_id):
			_execute_explore_outside_node(pid, node_id)
			return
		var legal := engine.get_legal_map_nodes(pid, false)
		if legal.has(node_id):
			var clue_chk := engine.can_advance_route_with_clues(pid)
			if bool(clue_chk.get("ok", false)):
				if net_mgr != null and net_mgr.is_client():
					net_mgr.send_action_to_host("advance_route_with_clues", {"node_id": node_id})
					return
				var rc := engine.advance_route_with_clues(pid, node_id)
				if bool(rc.get("ok", false)):
					if context_tip_bubble != null:
						context_tip_bubble.notify_player_action("map_move")
					var ev_c := engine.pop_visual_events()
					if net_mgr != null and net_mgr.is_host():
						net_mgr.broadcast_state_from_host(engine, ev_c, rc)
					if not _in_tutorial_match:
						MatchTelemetry.record_action(engine, "scout_with_clues", {"node_id": node_id})
					_save_live_if_offline()
					_play_event_list(ev_c, map_board.get_node_global_pos(node_id))
					_sync_all_views(true)
				return
			# 常态线索不足时点击相邻安静房间：仅轻播提示音与 1.20s 线索不足 4 微浮层，绝不自动扣体力触发标准行动
			Sfx.play_quiet_clue_tap()
			var clue_need := int(GameDB.balance.get("cluePerRoute", 4))
			var cur_clue := int(engine.get_player(pid).get("resources", {}).get("clue", 0))
			if cur_clue < clue_need:
				_show_map_micro_toast(node_id, "线索不足 %d" % clue_need)
			else:
				_show_map_micro_toast(node_id, String(clue_chk.get("reason", "当前不可探路")))


func _on_map_node_hovered(node_id: String, _global_pos: Vector2) -> void:
	if hud == null:
		return
	if node_id != "" and engine != null and engine.is_outside_node_id(node_id):
		var nd: Dictionary = engine.get_outside_node_def(node_id)
		hud.set_external_hint_tag(String(nd.get("reqTag", "")))
	else:
		hud.set_external_hint_tag("")


func _execute_explore_outside_node(pid: String, node_id: String) -> void:
	var chk := engine.can_explore_outside_node(pid, node_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(map_board.get_node_global_pos(node_id), String(chk.get("reason", "条件未满足")), GameDB.COL_HAZARD)
		return
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("explore_outside_node", {"node_id": node_id})
		return
	var res := engine.explore_outside_node(pid, node_id)
	if bool(res.get("ok", false)):
		if context_tip_bubble != null:
			context_tip_bubble.notify_player_action("outside_explore")
		var evs := engine.pop_visual_events()
		if net_mgr != null and net_mgr.is_host():
			net_mgr.broadcast_state_from_host(engine, evs, res)
		MatchTelemetry.record_outside_explored(engine, pid, node_id)
		_save_live_if_offline()
		_play_event_list(evs, map_board.get_node_global_pos(node_id))
		_sync_all_views(true)
	else:
		Sfx.play_error()
		_sync_all_views(false)


func _collect_combined_clue_targets(pid: String) -> Array[String]:
	var combined: Array[String] = []
	var route_chk := engine.can_advance_route_with_clues(pid)
	if bool(route_chk.get("ok", false)):
		for nid in engine.get_legal_map_nodes(pid, false):
			combined.append(String(nid))
	var out_chk := engine.can_explore_any_outside_node(pid)
	if bool(out_chk.get("ok", false)):
		for oid in out_chk.get("valid_node_ids", []):
			combined.append(String(oid))
	return combined


func _on_quick_clue_scout_pressed() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var chk := engine.can_advance_route_with_clues(pid)
	var out_chk := engine.can_explore_any_outside_node(pid)
	if not bool(chk.get("ok", false)) and not bool(out_chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.get_res_slot_global_pos("clue"), String(chk.get("reason", "线索不足")), GameDB.COL_HAZARD)
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	if tabletop_scroll.scroll_vertical > 60:
		_saved_scroll_before_target = tabletop_scroll.scroll_vertical
		_smooth_scroll_to(0.0, 0.20)
	_board_pick_mode = "clue_scout"
	var legal := _collect_combined_clue_targets(pid)
	map_board.set_selectable_nodes(legal, int(engine.state["tracks"]["authority"]))
	_show_map_hint("探路", true)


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
				if tabletop_scroll.scroll_vertical > 160:
					_smooth_scroll_to(0.0, 0.22)


func _on_resource_chip_drag_started(res_key: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		return
	if tabletop_scroll.scroll_vertical > 80 and (res_key == "clue" or res_key == "opp" or res_key == "trust" or res_key == "stamina"):
		_smooth_scroll_to(0.0, 0.18)
	if res_key == "clue":
		var combined_clue := _collect_combined_clue_targets(pid)
		if combined_clue.is_empty():
			return
		_dragging_chip_res = "clue"
		map_board.set_selectable_nodes(combined_clue, int(engine.state["tracks"]["authority"]))
		bezier_arrow.show_arrow(hud.get_res_slot_global_pos("clue"), global_pos, false, "")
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
		bezier_arrow.show_arrow(hud.get_res_slot_global_pos(res_key), global_pos, false, "")
	elif res_key == "hazard":
		if bool(engine.can_advance_chaos_with_hazards(pid).get("ok", false)):
			_dragging_chip_res = "hazard"
			bezier_arrow.show_arrow(hud.get_res_slot_global_pos("hazard"), global_pos, false, "")


func _on_resource_chip_drag_updated(res_key: String, global_pos: Vector2) -> void:
	if _dragging_chip_res.is_empty():
		return
	var origin := hud.get_res_slot_global_pos(res_key)
	if _dragging_chip_res == "clue":
		var hit_nid := map_board.get_node_at_global_pos(global_pos)
		if not hit_nid.is_empty() and map_board.is_node_selectable(hit_nid):
			bezier_arrow.show_arrow(origin, map_board.get_node_global_pos(hit_nid), true, map_board.get_node_summary_text(hit_nid))
		else:
			bezier_arrow.show_arrow(origin, global_pos, false, "")
	elif _dragging_chip_res == "opp" or _dragging_chip_res == "trust" or _dragging_chip_res == "stamina":
		var hit_pid := _find_mat_at_pos(global_pos)
		if not hit_pid.is_empty():
			var slot: AutonomyMatSlot = mat_slots[hit_pid]
			var pdef: Dictionary = GameDB.panels_by_id.get(hit_pid, {})
			bezier_arrow.show_arrow(origin, slot.get_center_global_pos(), true, String(pdef.get("name", hit_pid)))
		else:
			bezier_arrow.show_arrow(origin, global_pos, false, "")
	elif _dragging_chip_res == "hazard":
		bezier_arrow.show_arrow(origin, top_bar.get_track_global_pos("chaos"), true, "混乱 +1")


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
			if engine.is_outside_node_id(hit_nid):
				_execute_explore_outside_node(pid, hit_nid)
				return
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
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_autonomy_panel_allowed(panel_id):
		return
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
	if autonomy_popover != null and "tutorial_restrict_seat_stamina_only" in autonomy_popover:
		autonomy_popover.set("tutorial_restrict_seat_stamina_only", tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.step_index == 6)
	autonomy_popover.open_near(panel_id, global_rect, info)


func _on_autonomy_visit_requested(panel_id: String, pay_mode: String) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible:
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	hand_fan.clear_newly_drawn_cards()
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
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("autonomy")
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "visit_panel", {"panel_id": panel_id, "pay_mode": pay_mode})
	_save_live_if_offline()
	_play_event_list(evs, origin)
	_sync_all_views(true)


func _on_autonomy_build_seat_requested(panel_id: String, pay_mode: String = "primary") -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and (panel_id != "teacher_ye" or pay_mode != "stamina"):
		return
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
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("autonomy")
	Sfx.play_stamp()
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	MatchTelemetry.record_action(engine, "build_seat", {"panel_id": panel_id, "pay_mode": pay_mode})
	_save_live_if_offline()
	_play_event_list(evs, origin)
	_sync_all_views(true)


func _on_role_skill_requested(role_id: String) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible:
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	hand_fan.clear_newly_drawn_cards()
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
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_blue_card_allowed(card_id):
		tutorial_overlay.on_non_target_clicked("blue_card", card_id, global_pos)
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	hand_fan.clear_newly_drawn_cards()
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("activate_blue_card", {"card_id": card_id})
		return

	var res := engine.activate_blue_card(pid, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(global_pos, String(res.get("reason", "今日无法发动")), GameDB.COL_HAZARD)
		return
	if blue_strip != null:
		blue_strip.pulse_card_trigger(card_id)
	vfx.spawn_blue_trigger_flare(global_pos, Color("#10B981"))
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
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
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("redeem")
	if blue_strip != null:
		blue_strip.pulse_card_trigger(card_id)
	vfx.spawn_blue_trigger_flare(global_pos, Color("#F59E0B"))
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
		MatchTelemetry.record_action(engine, "redeem_tokens", {"card_id": card_id})
	_save_live_if_offline()
	_play_event_list(evs, global_pos)
	_sync_all_views(true)


func _on_standard_action_clicked(action_key: String) -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_standard_action_allowed(action_key):
		tutorial_overlay.on_non_target_clicked("std_action", action_key)
		return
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

	var origin := std_action_strip.global_position + Vector2(std_action_strip.size.x * 0.5, 34.0)
	if std_action_strip != null and std_action_strip.has_method("get_action_button_global_rect"):
		origin = (std_action_strip.call("get_action_button_global_rect", action_key) as Rect2).get_center()

	# 主动花体力侦查：先进入 std_scout 琥珀双层虚线瞄准选点态，点击目标房间才扣体力，右键零损耗退出
	if action_key == "scout_route" or action_key == "scout":
		if _board_pick_mode == "std_scout":
			Sfx.play_button()
			_clear_selection_and_targeting(true)
			_sync_all_views(false)
			return
		var scout_st: Dictionary = {}
		for st_it in engine.get_standard_actions_status(pid):
			if String((st_it as Dictionary).get("key", "")) == "scout_route":
				scout_st = st_it as Dictionary
				break
		if not bool(scout_st.get("ok", false)):
			Sfx.play_error()
			vfx.spawn_floating_text(origin, String(scout_st.get("reason", "条件不足")), GameDB.COL_HAZARD)
			return
		Sfx.play_button()
		_exit_batch_discard_mode()
		_clear_selection_and_targeting()
		if tabletop_scroll.scroll_vertical > 60:
			_saved_scroll_before_target = tabletop_scroll.scroll_vertical
			_smooth_scroll_to(0.0, 0.20)
		_board_pick_mode = "std_scout"
		std_action_strip.set_active_action("scout_route")
		var eff_sc := int(scout_st.get("cost", 18))
		var base_sc := int(scout_st.get("base_cost", 18))
		var legal_sc := engine.get_legal_map_nodes(pid, false)
		map_board.set_std_scout_mode(true, eff_sc, base_sc)
		map_board.set_selectable_nodes(legal_sc, int(engine.state["tracks"]["authority"]))
		_show_map_hint("侦查路线 · 点选目标房间", true)
		if tutorial_overlay != null and tutorial_overlay.visible:
			tutorial_overlay.sync_from_tabletop()
		return

	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("perform_standard_action", {"action_key": action_key})
		return

	var res := engine.perform_standard_action(pid, action_key)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(origin, String(res.get("reason", "条件不足")), GameDB.COL_HAZARD)
		return
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("std_action")
	Sfx.play_stamp()
	if action_key == "cuddle":
		vfx.spawn_ripple(hud.get_vital_slot_global_pos("bond"), Color("#EC4899"), 92.0, 0.48)
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
		MatchTelemetry.record_action(engine, "std_" + action_key, {})
	_save_live_if_offline()
	_play_event_list(evs, origin)
	_sync_all_views(true)


func _tutorial_auto_pass_turn() -> void:
	if engine == null or engine.get_phase() != "day_action":
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	hand_fan.clear_newly_drawn_cards()
	var res := engine.pass_turn("p1")
	if not bool(res.get("ok", false)):
		return
	var evs := engine.pop_visual_events()
	_play_event_list(evs, sticky_deck_pod.global_position + Vector2(172.0, 155.0))
	if not _night_animating:
		_sync_all_views(true)


func _on_pass_turn_clicked() -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_pass_turn_allowed():
		tutorial_overlay.on_non_target_clicked("pass_turn", "pass_turn", sticky_deck_pod.get_pass_button_global_rect().get_center())
		return
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	hand_fan.clear_newly_drawn_cards()
	var p_pre := engine.get_player(pid)
	var pre_hand: Array = (p_pre.get("hand", []) as Array).duplicate()
	var pre_res: Dictionary = (p_pre.get("resources", {}) as Dictionary).duplicate()

	if net_mgr != null and net_mgr.is_client():
		net_mgr.send_action_to_host("pass_turn", {})
		return

	var pre_diag: Array = MatchTelemetry.capture_hand_diagnosis(engine, pid, pre_hand) if not _in_tutorial_match else []
	var res := engine.pass_turn(pid)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		return
	if context_tip_bubble != null:
		context_tip_bubble.notify_player_action("pass_turn")
	var evs := engine.pop_visual_events()
	if net_mgr != null and net_mgr.is_host():
		net_mgr.broadcast_state_from_host(engine, evs, res)
	if not _in_tutorial_match:
		MatchTelemetry.record_pass_with_hand_diagnosis(engine, pid, pre_hand, pre_res, pre_diag)
	_save_live_if_offline()
	_play_event_list(evs, sticky_deck_pod.global_position + Vector2(172.0, 155.0))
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

	var origin := plaques_strip.get_milestone_global_pos(ms_id) if plaques_strip != null else Vector2(860.0, 940.0)
	var res := engine.claim_milestone(pid, ms_id)
	if bool(res.get("ok", false)):
		if context_tip_bubble != null:
			context_tip_bubble.notify_player_action("milestone")
		var evs := engine.pop_visual_events()
		if net_mgr != null and net_mgr.is_host():
			net_mgr.broadcast_state_from_host(engine, evs, res)
		MatchTelemetry.record_action(engine, "claim_milestone", {"ms_id": ms_id})
		_save_live_if_offline()
		_play_event_list(evs, origin)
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

	var origin := plaques_strip.get_award_global_pos(aw_id) if plaques_strip != null else Vector2(1140.0, 940.0)
	var res := engine.fund_award(pid, aw_id)
	if bool(res.get("ok", false)):
		var evs := engine.pop_visual_events()
		if net_mgr != null and net_mgr.is_host():
			net_mgr.broadcast_state_from_host(engine, evs, res)
		MatchTelemetry.record_action(engine, "fund_award", {"aw_id": aw_id})
		_save_live_if_offline()
		_play_event_list(evs, origin)
		_sync_all_views(true)
	else:
		Sfx.play_error()


func _on_undo_pressed() -> void:
	if tutorial_overlay != null and tutorial_overlay.visible and not tutorial_overlay.is_undo_allowed():
		tutorial_overlay.on_non_target_clicked("undo", "undo")
		return
	if net_mgr != null and net_mgr.is_online():
		Sfx.play_error()
		vfx.spawn_floating_text(Vector2(960, 108), "联机对战期间不可撤回", GameDB.COL_HAZARD)
		return
	if not engine.can_undo():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_wait_and_reset_ai_worker()
	var res := engine.undo()
	if bool(res.get("ok", false)):
		Sfx.play_undo()
		_ai_undo_grace_active = false
		_prev_active_player_id = engine.get_active_player_id()
		_last_inline_discard_sig = ""
		_last_item_target_sig = ""
		hand_fan.clear_newly_drawn_cards()
		hand_fan.end_inline_discard_prompt()
		tableau_zone.clear_targetable_item_cards()
		sticky_deck_pod.set_discard_target_active(false)
		engine.pop_visual_events()
		MatchTelemetry.record_action(engine, "undo", {})
		_save_live_if_offline()
		vfx.spawn_floating_text(Vector2(960, 108), "已撤回上一步行动", GameDB.COL_TEAL_BRIGHT)
		_sync_all_views(false)


func _on_toggle_mute() -> void:
	Sfx.muted = not Sfx.muted
	var msg := "已静音" if Sfx.muted else "音效已开启"
	vfx.spawn_floating_text(Vector2(1720, 86), msg, GameDB.COL_TEAL_BRIGHT)
	top_bar.queue_redraw()


# ==================== AI 自动推进控制 ====================

func _compute_ai_state_sig() -> String:
	if engine == null or engine.state.is_empty():
		return ""
	var p2: Dictionary = engine.get_player("p2")
	var logs_sz: int = (engine.state.get("logs", []) as Array).size()
	var pr: Variant = engine.get_pending_prompt()
	var pr_tag: String = String((pr as Dictionary).get("kind", "pr")) if typeof(pr) == TYPE_DICTIONARY else "none"
	return "%d|%d|%s|%s|%d|%d|%d|%s" % [
		_match_session_seq,
		int(engine.state.get("day", 1)),
		engine.get_phase(),
		engine.get_active_player_id(),
		int(p2.get("actionsTakenThisTurn", 0)),
		logs_sz,
		engine.get_undo_depth(),
		pr_tag
	]


func _wait_and_reset_ai_worker() -> void:
	if _ai_worker_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_ai_worker_task_id)
		_ai_worker_task_id = -1
	_ai_worker_sig = ""
	_ai_worker_box = {}


func _can_use_async_hard_worker() -> bool:
	if engine == null or _ai_worker_bot == null:
		return false
	var diff_now := String(engine.state.get("aiDifficulty", "normal"))
	if diff_now != "hard" and diff_now != "master":
		return false
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return false
	return true


func _dispatch_ai_worker_if_idle(cur_sig: String) -> void:
	if _ai_worker_task_id >= 0:
		if _ai_worker_sig == cur_sig:
			return
		if not WorkerThreadPool.is_task_completed(_ai_worker_task_id):
			return
		WorkerThreadPool.wait_for_task_completion(_ai_worker_task_id)
		_ai_worker_task_id = -1
	if not _ai_worker_box.is_empty() and _ai_worker_sig == cur_sig and _ai_worker_box.has("decision"):
		return
	var diff_now := String(engine.state.get("aiDifficulty", "hard"))
	_ai_worker_bot.difficulty_override = diff_now
	var sim_eng: WhiteRoomEngine = MasterPlannerLib.make_worker_redacted_engine(engine, "p2") if diff_now == "master" else HardPlannerLib.make_worker_redacted_engine(engine, "p2")
	var box := {}
	var worker_ref: WhiteRoomAiBot = _ai_worker_bot
	_ai_worker_sig = cur_sig
	_ai_worker_box = box
	_ai_worker_task_id = WorkerThreadPool.add_task(func() -> void:
		box["decision"] = worker_ref.compute_decision(sim_eng, "p2")
	)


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
			if engine.get_phase() == "day_action" and not _in_capture_tour and not _in_tutorial_match:
				SaveManager.save_morning_checkpoint(_current_match_id, int(engine.state.get("day", 1)), engine, _build_ui_context())
			_save_live_if_offline()
			_sync_all_views(true)
		return

	var pr_now: Variant = engine.get_pending_prompt()
	var pr_belongs_other := false
	if pr_now != null and typeof(pr_now) == TYPE_DICTIONARY:
		var pr_pid_chk := String((pr_now as Dictionary).get("player_id", (pr_now as Dictionary).get("playerId", "")))
		if pr_pid_chk != "p2":
			pr_belongs_other = true

	var cur_act := engine.get_active_player_id()
	if cur_act != "p2" or pr_belongs_other:
		if not pr_belongs_other:
			_prev_active_player_id = cur_act
			_ai_undo_grace_active = false
		return

	if _prev_active_player_id != "p2":
		_prev_active_player_id = "p2"
		if engine.can_undo():
			_ai_cooldown = _ai_undo_grace_total
			_ai_undo_grace_active = true
		else:
			_ai_cooldown = 0.65
			_ai_undo_grace_active = false

	var use_async_worker := _can_use_async_hard_worker()
	var cur_sig := _compute_ai_state_sig() if use_async_worker else ""
	if use_async_worker:
		_dispatch_ai_worker_if_idle(cur_sig)

	_ai_cooldown -= delta
	if _ai_cooldown > 0.0:
		if _ai_undo_grace_active and engine.can_undo() and top_bar != null and top_bar.has_method("set_undo_state"):
			top_bar.call(
				"set_undo_state",
				true,
				engine.get_undo_depth(),
				_get_last_undo_action_label(),
				"",
				clampf(_ai_cooldown / _ai_undo_grace_total, 0.0, 1.0)
			)
		return

	var async_decision: Dictionary = {}
	var has_async_decision := false
	if use_async_worker:
		if _ai_worker_task_id >= 0:
			if not WorkerThreadPool.is_task_completed(_ai_worker_task_id):
				return
			WorkerThreadPool.wait_for_task_completion(_ai_worker_task_id)
			_ai_worker_task_id = -1
		if _ai_worker_sig == cur_sig and _ai_worker_box.has("decision") and typeof(_ai_worker_box["decision"]) == TYPE_DICTIONARY:
			async_decision = _ai_worker_box["decision"]
			has_async_decision = true
			_ai_worker_sig = ""
			_ai_worker_box = {}
		else:
			_ai_worker_sig = ""
			_ai_worker_box = {}
			_dispatch_ai_worker_if_idle(cur_sig)
			return

	_ai_undo_grace_active = false
	_ai_cooldown = 0.75

	if engine.get_active_player_id() == "p2":
		var p2_pre := engine.get_player("p2")
		var pre_greens: Array = (p2_pre.get("inPlayGreens", []) as Array).duplicate()
		var pre_blues: Array = (p2_pre.get("inPlayBlues", []) as Array).duplicate()
		var pre_reds: Array = (p2_pre.get("settledEvents", []) as Array).duplicate()

		var res: Dictionary = ai_bot.apply_decision(engine, "p2", async_decision) if has_async_decision else ai_bot.step_ai(engine, "p2")
		if bool(res.get("acted", false)):
			var p2_post := engine.get_player("p2")
			var opp_origin := opponent_pod.global_position + Vector2(172, 60)
			for cid_g in p2_post.get("inPlayGreens", []):
				if not pre_greens.has(cid_g) and GameDB.cards_by_id.has(String(cid_g)):
					var cd_g: Dictionary = GameDB.cards_by_id[String(cid_g)]
					Sfx.play_card_slap("green")
					vfx.spawn_card_flight(cd_g, opp_origin, Vector2(1140, 320))
			for cid_b in p2_post.get("inPlayBlues", []):
				if not pre_blues.has(cid_b) and GameDB.cards_by_id.has(String(cid_b)):
					var cd_b: Dictionary = GameDB.cards_by_id[String(cid_b)]
					Sfx.play_card_slap("blue")
					vfx.spawn_card_flight(cd_b, opp_origin, Vector2(1140, 320))
			for cid_r in p2_post.get("settledEvents", []):
				if not pre_reds.has(cid_r) and GameDB.cards_by_id.has(String(cid_r)):
					var cd_r: Dictionary = GameDB.cards_by_id[String(cid_r)]
					Sfx.play_card_slap("red")
					vfx.spawn_card_flight(cd_r, opp_origin, Vector2(1140, 320))

			_consume_visual_events(opp_origin)
			_save_live_if_offline()
			if not _night_animating:
				_sync_all_views(true)


# ==================== 视觉事件消费与抽弃牌丝带动画 ====================

func _consume_visual_events(origin_hint: Vector2 = Vector2(960, 420)) -> void:
	var evs := engine.pop_visual_events()
	_play_event_list(evs, origin_hint)


func _play_event_list(evs: Array, origin_hint: Vector2 = Vector2(960, 420)) -> void:
	if evs.is_empty():
		return

	var has_live_night := false
	for pre_ev in evs:
		if typeof(pre_ev) == TYPE_DICTIONARY and String((pre_ev as Dictionary).get("type", "")) == "night_transition":
			var pre_sum: Dictionary = (pre_ev as Dictionary).get("summary", {})
			if not bool(pre_sum.get("game_over", false)):
				has_live_night = true
				break

	var local_id := _get_local_player_id()
	var res_idx := 0
	var draw_idx := 0
	var gathered_drawn_ids: Array[String] = []
	var blue_passive_entries: Array[Dictionary] = []
	var passive_drawn_defs: Array[Dictionary] = []

	for pre_d in evs:
		if typeof(pre_d) == TYPE_DICTIONARY and String((pre_d as Dictionary).get("type", "")) == "card_drawn":
			if String((pre_d as Dictionary).get("player_id", "p1")) == local_id:
				for raw_dc in (pre_d as Dictionary).get("card_ids", []):
					if GameDB.cards_by_id.has(String(raw_dc)):
						passive_drawn_defs.append(GameDB.cards_by_id[String(raw_dc)])
	var has_blue_auto_draw := false
	for pre_bp in evs:
		if typeof(pre_bp) == TYPE_DICTIONARY and String((pre_bp as Dictionary).get("type", "")) == "blue_passive_triggered":
			if String((pre_bp as Dictionary).get("player_id", "p1")) == local_id and int((pre_bp as Dictionary).get("auto_drew", 0)) > 0:
				has_blue_auto_draw = true
				break

	for ev in evs:
		var etype := String(ev.get("type", ""))
		match etype:
			"card_drawn":
				var pid_d := String(ev.get("player_id", "p1"))
				var cnt_d := maxi(1, int(ev.get("count", 1)))
				var cids_d: Array = ev.get("card_ids", [])
				if pid_d == local_id:
					for raw_cid in cids_d:
						var scid := String(raw_cid)
						if not scid.is_empty() and not gathered_drawn_ids.has(scid):
							gathered_drawn_ids.append(scid)
					if not has_blue_auto_draw:
						var from_deck := sticky_deck_pod.get_deck_global_pos() if sticky_deck_pod != null else Vector2(72.0, 940.0)
						var hand_target := Vector2(880.0, clampf(hand_fan.global_position.y + 160.0, 620.0, 920.0)) if hand_fan != null else Vector2(880.0, 820.0)
						var arc_n := mini(cnt_d, 4)
						for k in range(arc_n):
							var c_def_arc: Dictionary = {}
							if k < cids_d.size() and GameDB.cards_by_id.has(String(cids_d[k])):
								c_def_arc = GameDB.cards_by_id[String(cids_d[k])]
							var dest_k := hand_target + Vector2(float(k - arc_n / 2) * 140.0, 0.0)
							vfx.spawn_card_draw_arc(c_def_arc, from_deck, dest_k, Callable(), float(draw_idx) * 0.065)
							draw_idx += 1

			"res_delta":
				if has_live_night:
					continue
				var pid := String(ev.get("player_id", "p1"))
				var rkey := String(ev.get("res", "stamina"))
				var d := int(ev.get("delta", 0))
				if d == 0:
					continue
				if pid == local_id:
					var slot_pos := hud.get_res_slot_global_pos(rkey)
					if d < 0:
						hud.pop_slot(rkey)
						vfx.spawn_floating_text(slot_pos, "%d %s" % [d, GameDB.res_label(rkey)], GameDB.res_color(rkey), float(res_idx) * 0.04)
					else:
						var captured_key := rkey
						vfx.spawn_chip_flight(rkey, d, origin_hint, slot_pos, float(res_idx) * 0.05, func(): hud.pop_slot(captured_key))
					res_idx += 1
				elif opponent_pod != null and opponent_pod.visible:
					var o_pos: Vector2 = opponent_pod.call("get_res_slot_global_pos", rkey)
					var from_o := origin_hint if d > 0 else o_pos
					var to_o := o_pos if d > 0 else origin_hint
					var cap_o := rkey
					vfx.spawn_chip_flight(rkey, d, from_o, to_o, float(res_idx) * 0.05, func(): opponent_pod.call("pop_slot", cap_o))
					res_idx += 1

			"vital_delta":
				if has_live_night:
					continue
				var pid2 := String(ev.get("player_id", "p1"))
				var vkey := String(ev.get("vital", "sanity"))
				var d2 := int(ev.get("delta", 0))
				if d2 == 0:
					continue
				if pid2 == local_id:
					var v_pos := hud.get_vital_slot_global_pos(vkey)
					if d2 < 0:
						if hud.has_method("pop_slot"):
							hud.pop_slot(vkey)
						vfx.spawn_floating_text(v_pos, "%d %s" % [d2, GameDB.res_label(vkey)], GameDB.res_color(vkey), float(res_idx) * 0.04)
					else:
						vfx.spawn_chip_flight(vkey, d2, origin_hint, v_pos, float(res_idx) * 0.05)
					res_idx += 1
				elif opponent_pod != null and opponent_pod.visible:
					var ov_pos: Vector2 = opponent_pod.call("get_vital_slot_global_pos", vkey)
					vfx.spawn_chip_flight(vkey, d2, origin_hint if d2 > 0 else ov_pos, ov_pos, float(res_idx) * 0.05)
					res_idx += 1

			"attr_delta":
				var pid_a := String(ev.get("player_id", "p1"))
				var akey := String(ev.get("attr", "physique"))
				var da := int(ev.get("delta", 0))
				if da == 0:
					continue
				if pid_a == local_id and hud != null:
					var attr_res_map := {"physique": "stamina", "compute": "psy", "charm": "trust", "freedom": "opp", "perception": "clue", "scheme": "hazard"}
					var attr_lbl_map := {"physique": "体质", "compute": "算力", "charm": "魅力", "freedom": "自由", "perception": "感知", "scheme": "筹谋"}
					var mapped_r := String(attr_res_map.get(akey, "stamina"))
					var a_lbl := GameDB.attr_label(akey) if GameDB != null else ""
					if a_lbl.is_empty() or a_lbl == akey:
						a_lbl = String(attr_lbl_map.get(akey, akey))
					var a_pos := hud.get_attr_slot_global_pos(akey)
					var cap_r := mapped_r
					vfx.spawn_chip_flight(mapped_r, da, origin_hint if da > 0 else a_pos, a_pos, float(res_idx) * 0.05, func(): hud.pop_slot(cap_r), a_lbl)
					res_idx += 1

			"blue_passive_triggered":
				var pid_bp := String(ev.get("player_id", "p1"))
				var src_cid := String(ev.get("source_card_id", ""))
				var tok_added_bp := int(ev.get("tokens_added", 0))
				var auto_dr := int(ev.get("auto_drew", 0))
				if pid_bp == local_id and not src_cid.is_empty() and blue_strip != null:
					var b_pos := blue_strip.get_blue_card_global_pos(src_cid)
					var cdef_bp: Dictionary = GameDB.cards_by_id.get(src_cid, {})
					var pas_bp: Dictionary = cdef_bp.get("passive", {}) if typeof(cdef_bp.get("passive", null)) == TYPE_DICTIONARY else {}
					var cur_tok_bp := int(engine.get_player(local_id).get("cardTokens", {}).get(src_cid, 0))
					var max_tok_bp := int(cdef_bp.get("autoDrawThreshold", 2)) if bool(cdef_bp.get("isAutoDrawCounter", false)) else maxi(3, cur_tok_bp)
					var ad_list: Array = []
					for _ai in range(auto_dr):
						var ad_cdef: Dictionary = passive_drawn_defs.pop_front() if not passive_drawn_defs.is_empty() else {}
						ad_list.append({
							"card_def": ad_cdef,
							"to_pos": Vector2(880.0, clampf(hand_fan.global_position.y + 150.0, 620.0, 920.0))
						})
					var refunds_bp: Array = []
					var wall_b := int(pas_bp.get("dailyFirstItemRedeemBonus", 0))
					if wall_b > 0 and hud != null:
						refunds_bp.append({
							"res_key": "stamina",
							"delta": wall_b,
							"to_pos": hud.get_res_slot_global_pos("stamina"),
							"on_arrive": func() -> void:
								if hud != null:
									hud.pop_slot("stamina")
						})
					elif pas_bp.has("onCardPlay") and typeof(pas_bp["onCardPlay"]) == TYPE_DICTIONARY:
						var ocp: Dictionary = pas_bp["onCardPlay"]
						var ocp_sta := int(ocp.get("staminaGain", 0))
						if ocp_sta > 0 and hud != null:
							refunds_bp.append({
								"res_key": "stamina",
								"delta": ocp_sta,
								"to_pos": hud.get_res_slot_global_pos("stamina"),
								"on_arrive": func() -> void:
									if hud != null:
										hud.pop_slot("stamina")
							})
					blue_passive_entries.append({
						"card_id": src_cid,
						"blue_pos": b_pos,
						"trigger_origin_pos": origin_hint,
						"token_added": tok_added_bp,
						"token_current": cur_tok_bp,
						"token_threshold": max_tok_bp,
						"auto_draw_cards": ad_list,
						"refund_chips": refunds_bp
					})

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

			"outside_lit":
				var onid := String(ev.get("node_id", ""))
				var olit_by := String(ev.get("player_id", ""))
				var ovp_gained := int(ev.get("vp", 2))
				if not onid.is_empty():
					if not olit_by.is_empty() and olit_by != local_id:
						_last_opp_lit_node_id = onid
					Sfx.play_stamp()
					map_board.play_outside_expose_fx(onid)
					var o_pos := map_board.get_node_global_pos(onid)
					var orip_col := Color("#3B82B6") if (olit_by.is_empty() or olit_by == local_id) else Color("#F97316")
					vfx.spawn_ripple(o_pos, orip_col, 92.0, 0.48)
					if ovp_gained > 0 and top_bar != null:
						var sc_pos_out := top_bar.get_score_global_pos()
						vfx.spawn_chip_flight("karma", ovp_gained, o_pos, sc_pos_out, 0.05, func() -> void:
							if top_bar != null and top_bar.has_method("pulse_score_capsule"):
								top_bar.pulse_score_capsule()
						)

			"milestone_claimed":
				var ms_id_ev := String(ev.get("milestone_id", ""))
				var ms_pid_ev := String(ev.get("player_id", ""))
				var ms_vp_ev := maxi(1, int(ev.get("vp", 6)))
				if GameDB.milestones_by_id.has(ms_id_ev):
					ms_vp_ev = maxi(1, int((GameDB.milestones_by_id[ms_id_ev] as Dictionary).get("vp", ms_vp_ev)))
				Sfx.play_stamp()
				var ms_launch := Vector2(860.0, 940.0)
				if plaques_strip != null:
					var cand_ms_pos := plaques_strip.get_milestone_global_pos(ms_id_ev)
					if cand_ms_pos.y >= 72.0 and cand_ms_pos.y <= 1068.0:
						ms_launch = cand_ms_pos
					elif ms_pid_ev != local_id and opponent_pod != null and opponent_pod.visible:
						ms_launch = opponent_pod.global_position + Vector2(172.0, 58.0)
				var ms_rip_col := Color("#10B981") if (ms_pid_ev.is_empty() or ms_pid_ev == local_id) else Color("#F97316")
				vfx.spawn_ripple(ms_launch, Color("#F59E0B"), 106.0, 0.46, 3.6)
				vfx.spawn_ripple(ms_launch, ms_rip_col, 66.0, 0.32, 2.4)
				var sc_dest_ms := top_bar.get_score_global_pos() if top_bar != null else Vector2(292.0, 34.0)
				vfx.spawn_chip_flight("karma", ms_vp_ev, ms_launch, sc_dest_ms, 0.04, func() -> void:
					if top_bar != null and top_bar.has_method("pulse_score_capsule"):
						top_bar.pulse_score_capsule()
					vfx.spawn_ripple(sc_dest_ms, Color("#FBBF24"), 78.0, 0.42, 3.2)
					vfx.spawn_ripple(sc_dest_ms, Color("#FEF08A"), 46.0, 0.28, 2.2)
				)

			"award_funded":
				var aw_id_ev := String(ev.get("award_id", ""))
				var aw_pid_ev := String(ev.get("player_id", ""))
				var aw_vp_ev := maxi(1, int(ev.get("vp", 6)))
				if GameDB.awards_by_id.has(aw_id_ev):
					aw_vp_ev = maxi(1, int((GameDB.awards_by_id[aw_id_ev] as Dictionary).get("firstPlaceVp", aw_vp_ev)))
				Sfx.play_stamp()
				var aw_launch := Vector2(1140.0, 940.0)
				if plaques_strip != null:
					var cand_aw_pos := plaques_strip.get_award_global_pos(aw_id_ev)
					if cand_aw_pos.y >= 72.0 and cand_aw_pos.y <= 1068.0:
						aw_launch = cand_aw_pos
					elif aw_pid_ev != local_id and opponent_pod != null and opponent_pod.visible:
						aw_launch = opponent_pod.global_position + Vector2(172.0, 58.0)
				var aw_rip_col := Color("#3B82F6") if (aw_pid_ev.is_empty() or aw_pid_ev == local_id) else Color("#F97316")
				vfx.spawn_ripple(aw_launch, Color("#F59E0B"), 106.0, 0.46, 3.6)
				vfx.spawn_ripple(aw_launch, aw_rip_col, 66.0, 0.32, 2.4)
				var sc_dest_aw := top_bar.get_score_global_pos() if top_bar != null else Vector2(292.0, 34.0)
				vfx.spawn_chip_flight("karma", aw_vp_ev, aw_launch, sc_dest_aw, 0.04, func() -> void:
					if top_bar != null and top_bar.has_method("pulse_score_capsule"):
						top_bar.pulse_score_capsule()
					vfx.spawn_ripple(sc_dest_aw, Color("#FBBF24"), 78.0, 0.42, 3.2)
					vfx.spawn_ripple(sc_dest_aw, Color("#FEF08A"), 46.0, 0.28, 2.2)
				)

			"night_transition":
				var summary: Dictionary = ev.get("summary", {})
				var f_day := int(ev.get("from_day", 1))
				var t_day := int(ev.get("to_day", 2))
				if not _in_tutorial_match:
					MatchTelemetry.record_night_summary(engine, f_day, summary)
				if bool(summary.get("game_over", false)):
					continue
				var p_sum: Dictionary = summary.get("players", {}).get(local_id, {})
				var unused_opp_v := int(p_sum.get("unused_opp", 0))
				var san_rec_v := int(p_sum.get("sanity_recovered", 0))
				var post_p := engine.get_player(local_id)
				var post_res: Dictionary = post_p.get("resources", {})

				var beat_order := [
					{"rk": "stamina", "ak": "physique"},
					{"rk": "psy", "ak": "compute"},
					{"rk": "trust", "ak": "charm"},
					{"rk": "clue", "ak": "perception"},
					{"rk": "opp", "ak": "freedom"},
					{"rk": "hazard", "ak": "scheme"}
				]
				var beat_entries: Array = []
				for b_cfg in beat_order:
					var rk := String(b_cfg["rk"])
					var ak := String(b_cfg["ak"])
					var gain_k := "new_opp" if rk == "opp" else (rk + "_gain")
					var gv := int(p_sum.get(gain_k, 0))
					var new_st := int(post_res.get(rk, 0))
					var old_st := 0 if rk == "opp" else maxi(0, new_st - gv)
					var unlocked_rk := not vfx.is_zone_locked("res_" + rk) if vfx != null else true
					var cap_rk := rk
					var cap_old := old_st
					var cap_new := new_st
					beat_entries.append({
						"res_key": rk,
						"unlocked": unlocked_rk,
						"gain": gv,
						"old_stock": old_st,
						"new_stock": new_st,
						"attr_box_rect": hud.get_attr_box_global_rect(ak) if hud != null else Rect2(),
						"stock_num_pos": hud.get_res_number_global_pos(rk) if hud != null else Vector2.ZERO,
						"on_stock_roll": func() -> void:
							if hud != null:
								hud.roll_res_display_value(cap_rk, cap_old, cap_new, 0.16)
								hud.pop_slot(cap_rk)
					})

				_night_animating = true
				prompt_tray.visible = false
				_update_hand_input_gate()
				if tutorial_overlay != null and tutorial_overlay.visible:
					tutorial_overlay.sync_from_tabletop()

				var night_seq := _match_session_seq
				var opp_slot_pt := hud.get_res_slot_global_pos("opp") if hud != null else Vector2(82.0, 498.0)
				var san_bar_pt := hud.get_vital_slot_global_pos("sanity") if hud != null else Vector2(242.0, 256.0)
				var exp_rect_v := hud.get_vital_global_rect("expValue") if hud != null else Rect2(32.0, 240.0, 102.0, 70.0)

				var dawn_cb := func() -> void:
					if night_seq != _match_session_seq or deck_box_view.visible:
						return
					_smooth_scroll_to(0.0, 0.0)
					_sync_board_and_hud_only()
				var end_cb := func() -> void:
					if night_seq != _match_session_seq or deck_box_view.visible:
						_night_animating = false
						return
					_night_animating = false
					if engine.get_phase() == "day_action" and (net_mgr == null or not net_mgr.is_online()) and not _in_capture_tour and not _in_tutorial_match:
						SaveManager.save_morning_checkpoint(_current_match_id, t_day, engine, _build_ui_context())
					_save_live_if_offline()
					_sync_all_views(true)

				var run_night_seq := func() -> void:
					if night_seq != _match_session_seq or deck_box_view.visible:
						_night_animating = false
						return
					vfx.play_night_production_sequence(
						f_day,
						t_day,
						unused_opp_v,
						san_rec_v,
						opp_slot_pt,
						san_bar_pt,
						exp_rect_v,
						beat_entries,
						dawn_cb,
						end_cb
					)

				if engine.is_tutorial_v247() and f_day == 1 and DisplayServer.get_name() != "headless" and not _in_capture_tour:
					vfx.play_tutorial_corridor_patrol_pre_night(run_night_seq)
				else:
					run_night_seq.call()

	if not blue_passive_entries.is_empty() and vfx != null:
		var deck_pt := sticky_deck_pod.get_deck_global_pos() if sticky_deck_pod != null else Vector2(78.0, 941.0)
		vfx.play_blue_passive_chain(blue_passive_entries, deck_pt, 0.105, func(_idx: int, entry_d: Dictionary) -> void:
			var bcid := String(entry_d.get("card_id", ""))
			if not bcid.is_empty() and blue_strip != null:
				blue_strip.pulse_card_trigger(bcid)
		)

	if not gathered_drawn_ids.is_empty() and hand_fan != null:
		hand_fan.set_newly_drawn_cards(gathered_drawn_ids)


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

	var is_tut_247 := engine.is_tutorial_v247()
	var tracks: Dictionary = s.get("tracks", {})
	var r_max := engine.get_route_max()
	var a_max := engine.get_authority_max()
	var c_max := engine.get_chaos_max()
	var mid_req := engine.get_mid_ring_authority_req()
	map_board.set_track_caps_and_locks(r_max, a_max, c_max, mid_req, is_tut_247)

	var r_cur := int(tracks.get("route", 0))
	var a_cur := int(tracks.get("authority", 0))
	var c_cur := int(tracks.get("chaos", 0))
	var breakout_ready := (r_cur >= r_max and a_cur >= a_max and c_cur >= c_max)
	if not breakout_ready:
		_tritrack_burst_played_this_match = false
	elif not _tritrack_burst_played_this_match and engine.get_phase() == "day_action":
		_tritrack_burst_played_this_match = true
		if vfx != null:
			vfx.play_tritrack_max_convergence_burst(
				top_bar.get_track_global_pos("route"),
				top_bar.get_track_global_pos("authority"),
				top_bar.get_track_global_pos("chaos"),
				map_board.global_position + map_board.size * 0.5
			)

	var can_clue_inner := bool(engine.can_advance_route_with_clues(local_id).get("ok", false)) and act_id == local_id
	var can_clue_outside := (not is_tut_247) and bool(engine.can_explore_any_outside_node(local_id).get("ok", false)) and act_id == local_id
	var can_clue := can_clue_inner or can_clue_outside
	var can_haz := bool(engine.can_advance_chaos_with_hazards(local_id).get("ok", false)) and act_id == local_id
	var ms_list := engine.get_milestones_status(local_id)
	var aw_list := engine.get_awards_status(local_id)
	var std_list := engine.get_standard_actions_status(local_id)
	var all_scores := engine.compute_all_scores()

	var can_std_scout := false
	var eff_std_scout_cost := 18
	var base_std_scout_cost := 18
	if act_id == local_id:
		for st_it in std_list:
			if String(st_it.get("key", "")) == "scout_route":
				eff_std_scout_cost = int(st_it.get("cost", 18))
				base_std_scout_cost = int(st_it.get("base_cost", 18))
				if bool(st_it.get("ok", false)):
					can_std_scout = true
				break

	var claimable_ms := 0
	for m in ms_list:
		if bool(m.get("can_claim", false)):
			claimable_ms += 1

	var hand_cnt := (p_view.get("hand", []) as Array).size()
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

	var can_undo_now := engine.can_undo() and (net_mgr == null or not net_mgr.is_online())
	var undo_depth_now := engine.get_undo_depth() if can_undo_now else 0
	var undo_lbl_now := _get_last_undo_action_label() if can_undo_now else ""
	var undo_blk_now := engine.get_undo_block_reason() if not can_undo_now else ""
	var undo_grace_now := clampf(_ai_cooldown / _ai_undo_grace_total, 0.0, 1.0) if (_ai_undo_grace_active and can_undo_now) else 0.0

	var max_days_bar := 3 if is_tut_247 else int(GameDB.balance.get("soloMaxDays", 10))
	top_bar.sync_bar({
		"day": int(s.get("day", 1)),
		"max_days": max_days_bar,
		"is_tutorial_v247": is_tut_247,
		"mode": mode,
		"phase_label": ph_label,
		"actions_remaining_dots": rem_dots,
		"route": r_cur,
		"route_max": r_max,
		"authority": a_cur,
		"authority_max": a_max,
		"chaos": c_cur,
		"chaos_max": c_max,
		"can_scout_clue": can_clue,
		"can_chaos_hazard": can_haz,
		"claimable_milestones": claimable_ms,
		"hand_count": hand_cnt,
		"played_count": played_cnt,
		"can_undo": can_undo_now,
		"undo_depth": undo_depth_now,
		"undo_last_label": undo_lbl_now,
		"undo_block_reason": undo_blk_now,
		"undo_grace_ratio": undo_grace_now,
		"active_filter_target": active_target_filter,
		"is_fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN,
		"scores": all_scores
	})
	if top_bar.has_method("set_undo_state"):
		top_bar.call("set_undo_state", can_undo_now, undo_depth_now, undo_lbl_now, undo_blk_now, undo_grace_now)

	var can_visit_any := false
	var panels_st: Dictionary = s.get("autonomyPanels", {})
	for pan_id in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pan_id]
		slot.visible = not is_tut_247
		if is_tut_247:
			continue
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
		"can_visit_any": can_visit_any,
		"is_tutorial_v247": is_tut_247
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
		r_cur,
		a_cur,
		c_cur,
		s.get("claimedChaosSteps", [])
	)
	map_board.sync_outside_nodes(
		engine.get_outside_nodes_status(local_id),
		s.get("outsideNodeOwners", {})
	)
	var frontier_nodes := engine.get_legal_map_nodes(local_id, false)
	map_board.set_frontier_nodes(frontier_nodes, ph == "day_action" and act_id == local_id and can_clue_inner)
	if _board_pick_mode == "std_scout":
		if ph == "day_action" and act_id == local_id and can_std_scout and not frontier_nodes.is_empty():
			std_action_strip.set_active_action("scout_route")
			map_board.set_std_scout_mode(true, eff_std_scout_cost, base_std_scout_cost)
			map_board.set_selectable_nodes(frontier_nodes, a_cur)
		else:
			_board_pick_mode = "none"
			std_action_strip.set_active_action("")
			map_board.set_std_scout_mode(false)
			map_board.clear_selectable_nodes()
			map_hint_bar.visible = false
	else:
		std_action_strip.set_active_action("")
		map_board.set_std_scout_mode(false)

	if tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.get_required_map_node() != "":
		var req_map_nid := tutorial_overlay.get_required_map_node()
		map_board.set_selectable_nodes([req_map_nid], a_cur)
		map_board.set_frontier_nodes([req_map_nid], ph == "day_action" and can_clue_inner)
	elif _board_pick_mode == "none" and tutorial_overlay != null and tutorial_overlay.visible:
		map_board.clear_selectable_nodes()

	# 同步第一区下方：6 项公共标准行动瓷砖 + 里程碑与奖项双联铭牌台（序章全程隐藏牌匾条）
	std_action_strip.sync_strip(std_list, int(p_view.get("sanity", 55)) <= 0, breakout_ready and not is_tut_247)
	plaques_strip.visible = not is_tut_247
	if not is_tut_247:
		plaques_strip.sync_plaques(ms_list, aw_list, local_id, is_multi)

	# 同步左侧底部固定舱：抽牌堆、弃牌堆、舍弃槽与结束今日行动
	var can_pass_now := ph == "day_action" and engine.get_pending_prompt() == null and act_id == local_id and not bool(p_view.get("passedToday", false))
	sticky_deck_pod.sync_pod({
		"deck_count": (s.get("drawPile", s.get("deck", [])) as Array).size(),
		"discard_count": (s.get("discardPile", []) as Array).size(),
		"discard_stamina_gain": engine.get_player_discard_stamina_gain(local_id),
		"can_pass": can_pass_now,
		"actions_taken_in_turn": int(p_view.get("actionsTakenThisTurn", 0)),
		"unused_opp": int(p_view.get("resources", {}).get("opp", 0)),
		"batch_discard_active": _batch_discard_mode,
		"discard_target_active": hand_fan.is_inline_discard_active()
	})

	# 构建上下文供手牌与在场牌面渲染实时门槛与悬停说明
	var p_ctx_tags := engine.count_player_tags(local_id)
	var p_ctx_res: Dictionary = p_view.get("resources", {})
	var p_ctx_psy_rate := engine.get_psy_rate(local_id)
	var p_ctx_trust_rate := engine.get_trust_rate(local_id)
	var p_ctx_token_redeem_bonus := engine.get_player_token_redeem_bonus(local_id)
	var p_ctx_daily_redeem_bonus := engine.get_player_daily_first_item_redeem_bonus(local_id)
	var player_ctx := {
		"player_id": local_id,
		"sanity": int(p_view.get("sanity", 70)),
		"bond": int(p_view.get("bond", 25)),
		"expValue": int(p_view.get("expValue", 20)),
		"authority": a_cur,
		"route": r_cur,
		"chaos": c_cur,
		"tags": p_ctx_tags,
		"tag_counts": p_ctx_tags,
		"resources": p_ctx_res,
		"stamina": int(p_ctx_res.get("stamina", 0)),
		"psy": int(p_ctx_res.get("psy", 0)),
		"trust": int(p_ctx_res.get("trust", 0)),
		"psy_rate": p_ctx_psy_rate,
		"trust_rate": p_ctx_trust_rate,
		"token_redeem_bonus": p_ctx_token_redeem_bonus,
		"daily_first_item_redeem_bonus": p_ctx_daily_redeem_bonus,
		"redeemed_wall_bonus_cards_today": (p_view.get("redeemedWallBonusCardsToday", []) as Array).duplicate(),
		"person_relations": engine.count_player_panel_seats_by_category(local_id, "person") if engine.has_method("count_player_panel_seats_by_category") else 0,
		"own_lit_nodes": engine._count_player_own_lit_nodes(s, local_id)
	}

	# 同步第三区：7 列原尺寸在场蓝牌、常驻绿牌与已结算红牌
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
		var has_act := cdef.has("blueAction") and typeof(cdef["blueAction"]) == TYPE_DICTIONARY and not (cdef["blueAction"] as Dictionary).is_empty()
		var miss_res := String(sk_info.get("missing_res", ""))
		var miss_amt := int(sk_info.get("missing_amt", 0))
		var lock_tag := ""
		if has_act and not used_blues.has(cid) and not (bool(sk_info.get("ok", sk_info.get("can_activate", false))) and act_id == local_id):
			if int(p_view.get("sanity", 70)) <= 0:
				lock_tag = "疯狂"
			elif act_id != local_id or ph != "day_action":
				lock_tag = "待机"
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
			"can_redeem": can_red,
			"token_redeem_bonus": p_ctx_token_redeem_bonus,
			"daily_redeem_bonus": p_ctx_daily_redeem_bonus,
			"can_claim_daily_redeem_bonus": bool(red_info.get("can_claim_daily_redeem_bonus", engine.can_card_claim_daily_redeem_bonus(local_id, cid))),
			"missing_res": miss_res,
			"missing_amt": miss_amt,
			"lock_tag": lock_tag
		})
	if blue_strip != null:
		blue_strip.sync_blues(blue_entries, player_ctx)
	if is_tut_247:
		tableau_zone.sync_tableau([], [], [], player_ctx)
		tableau_zone.visible = false
	else:
		tableau_zone.sync_tableau(
			[],
			p_view.get("inPlayGreens", []),
			p_view.get("settledEvents", []),
			player_ctx
		)

	# 同步第二区 / 悬浮扇形：物理手牌
	var hand_models: Array = []
	for cid_h in p_view.get("hand", []):
		var cs := String(cid_h)
		var cdata: Dictionary = GameDB.cards_by_id.get(cs, {})
		if cdata.is_empty():
			continue
		var p_chk := engine.can_play_card(local_id, cs)
		var c_tags_h: Array = cdata.get("tags", [])
		var avail_for_card := int(p_ctx_res.get("stamina", 0))
		if c_tags_h.has("psy"):
			avail_for_card += int(p_ctx_res.get("psy", 0)) * p_ctx_psy_rate
		if c_tags_h.has("trust"):
			avail_for_card += int(p_ctx_res.get("trust", 0)) * p_ctx_trust_rate
		var card_p_ctx := player_ctx.duplicate()
		card_p_ctx["available_for_card"] = avail_for_card
		card_p_ctx["available_stamina"] = avail_for_card
		hand_models.append({
			"card": cdata,
			"state": {
				"playable": bool(p_chk.get("ok", false)) and act_id == local_id,
				"req_met": bool(p_chk.get("req_met", true)),
				"effective_cost": int(p_chk.get("effective_cost", cdata.get("cost", 0))),
				"pay_plan": p_chk.get("auto_plan", {}),
				"reason": String(p_chk.get("reason", "")),
				"target_mode": String(p_chk.get("target_mode", "none")),
				"selected": cs == selected_hand_card_id,
				"player_context": card_p_ctx
			}
		})

	if animate_deals and not _in_capture_tour and DisplayServer.get_name() != "headless" and not hand_models.is_empty() and hand_fan.get_card_count() < hand_models.size():
		hand_fan.deal_cards_from(sticky_deck_pod.get_deck_global_pos(), hand_models, 0.05)
	else:
		hand_fan.set_hand(hand_models)

	if _batch_discard_mode:
		hand_fan.set_batch_select_mode(true, _batch_discard_ids)
		hand_fan.set_batch_discard_mode(true)

	_relayout_tabletop_zones()
	_apply_global_target_filter_highlights()
	_sync_tutorial_zone_reveals()


func _sync_tutorial_zone_reveals() -> void:
	if vfx == null:
		return
	var is_tut := engine != null and engine.is_tutorial_v247()
	if sandtable_tray != null:
		var target_pos := Vector2(308.0, 3.0) if is_tut else Vector2(20.0, 4.0)
		var target_sz := Vector2(912.0, 452.0) if is_tut else Vector2(1488.0, 452.0)
		var target_l_rib := -1.0 if is_tut else 282.0
		var target_r_rib := -1.0 if is_tut else 1206.0
		if sandtable_tray.position != target_pos or sandtable_tray.size != target_sz or sandtable_tray.left_rib_x != target_l_rib:
			sandtable_tray.position = target_pos
			sandtable_tray.custom_minimum_size = target_sz
			sandtable_tray.size = target_sz
			sandtable_tray.left_rib_x = target_l_rib
			sandtable_tray.right_rib_x = target_r_rib
			sandtable_tray.queue_redraw()
	var map_a := vfx.get_zone_reveal_alpha("map_board")
	if map_board != null:
		map_board.modulate.a = map_a
		map_board.mouse_filter = Control.MOUSE_FILTER_STOP if map_a >= 0.98 else Control.MOUSE_FILTER_IGNORE
	if sandtable_tray != null:
		sandtable_tray.modulate.a = map_a
	var std_a := vfx.get_zone_reveal_alpha("std_action_strip")
	if std_action_strip != null:
		std_action_strip.modulate.a = std_a
		std_action_strip.mouse_filter = Control.MOUSE_FILTER_STOP if std_a >= 0.98 else Control.MOUSE_FILTER_IGNORE
	var blue_a := vfx.get_zone_reveal_alpha("blue_strip")
	if blue_strip != null:
		blue_strip.modulate.a = blue_a
	if sticky_deck_pod != null:
		sticky_deck_pod.set_zone_reveal_alphas(
			vfx.get_zone_reveal_alpha("deck_discard_pod"),
			vfx.get_zone_reveal_alpha("pass_turn_btn")
		)
	if top_bar != null and top_bar.has_method("set_zone_reveal_alphas"):
		top_bar.set_zone_reveal_alphas({
			"day_pod": vfx.get_zone_reveal_alpha("day_pod"),
			"score_capsule": vfx.get_zone_reveal_alpha("score_capsule"),
			"track_route": vfx.get_zone_reveal_alpha("track_route"),
			"track_authority": vfx.get_zone_reveal_alpha("track_authority"),
			"track_chaos": vfx.get_zone_reveal_alpha("track_chaos"),
			"top_nav_bar": vfx.get_zone_reveal_alpha("top_nav_bar")
		})
	if hud != null and hud.has_method("set_zone_reveal_alphas"):
		hud.set_zone_reveal_alphas({
			"vital_exp": vfx.get_zone_reveal_alpha("vital_exp"),
			"vital_sanity": vfx.get_zone_reveal_alpha("vital_sanity"),
			"vital_bond": vfx.get_zone_reveal_alpha("vital_bond"),
			"res_trust": vfx.get_zone_reveal_alpha("res_trust"),
			"res_opp": vfx.get_zone_reveal_alpha("res_opp"),
			"res_hazard": vfx.get_zone_reveal_alpha("res_hazard"),
			"attr_physique": vfx.get_zone_reveal_alpha("attr_physique"),
			"attr_compute": vfx.get_zone_reveal_alpha("attr_compute"),
			"attr_charm": vfx.get_zone_reveal_alpha("attr_charm"),
			"attr_freedom": vfx.get_zone_reveal_alpha("attr_freedom"),
			"attr_perception": vfx.get_zone_reveal_alpha("attr_perception"),
			"attr_scheme": vfx.get_zone_reveal_alpha("attr_scheme"),
			"tag_matrix": vfx.get_zone_reveal_alpha("tag_matrix"),
			"personal_cards_bar": vfx.get_zone_reveal_alpha("personal_cards_bar")
		})


func _build_setup_context_pools(actor_p: Dictionary) -> Dictionary:
	var init_r_objs: Array = []
	for rid0 in actor_p.get("initialDealtRoles", []):
		if GameDB.roles_by_id.has(String(rid0)):
			init_r_objs.append(GameDB.roles_by_id[String(rid0)])

	var drafted_r_objs: Array = []
	for rid1 in actor_p.get("draftedRoles", []):
		if GameDB.roles_by_id.has(String(rid1)):
			drafted_r_objs.append(GameDB.roles_by_id[String(rid1)])

	var r_objs: Array = drafted_r_objs if not drafted_r_objs.is_empty() else init_r_objs

	var init_t_objs: Array = []
	for tid0 in actor_p.get("initialDealtTalents", []):
		if GameDB.talents_by_id.has(String(tid0)):
			init_t_objs.append(GameDB.talents_by_id[String(tid0)])

	var drafted_t_objs: Array = []
	for tid1 in actor_p.get("draftedTalents", []):
		if GameDB.talents_by_id.has(String(tid1)):
			drafted_t_objs.append(GameDB.talents_by_id[String(tid1)])

	var t_objs: Array = drafted_t_objs if not drafted_t_objs.is_empty() else init_t_objs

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
		"initial_roles": init_r_objs,
		"drafted_roles": drafted_r_objs,
		"talents": t_objs,
		"initial_talents": init_t_objs,
		"drafted_talents": drafted_t_objs,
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
		floating_hand_layer.visible = false
		_update_hand_input_gate()
		return

	deck_box_view.visible = false
	_sync_board_and_hud_only(animate_deals)

	if ph.begins_with("setup_draft") or ph == "setup_select":
		prompt_tray.visible = false
		endgame_view.visible = false
		map_hint_bar.visible = false
		hand_fan.visible = false
		floating_hand_layer.visible = false
		var actor_id := _get_human_setup_actor_id()
		viewed_player_id = actor_id
		var actor_p := engine.get_player(actor_id)
		var p_name := String(actor_p.get("name", "51号病患"))
		var ctx_pools := _build_setup_context_pools(actor_p)
		setup_view.set_outside_preview_nodes(engine.get_outside_nodes_status(actor_id))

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

	if _setup_peek_active and plaques_strip != null:
		_setup_peek_active = false
		plaques_strip.set_expanded(_plaques_expanded_before_peek)
	setup_view.visible = false
	hand_fan.visible = true
	floating_hand_layer.visible = not hand_fan.is_table_spread_mode()

	if ph == "game_over":
		_exit_batch_discard_mode()
		hand_fan.end_inline_discard_prompt()
		tableau_zone.clear_targetable_item_cards()
		sticky_deck_pod.set_discard_target_active(false)
		prompt_tray.visible = false
		map_hint_bar.visible = false
		if opponent_drawer != null:
			opponent_drawer.visible = false
		if not _in_capture_tour and not _history_replay_mode and not _in_tutorial_match:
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
		if tutorial_overlay != null and tutorial_overlay.visible:
			tutorial_overlay.mark_completed()
			tutorial_overlay.close_tutorial_silently()
			tutorial_overlay.finished.emit()
		if not endgame_view.visible and not _endgame_transitioning and not _in_capture_tour and DisplayServer.get_name() != "headless":
			_endgame_transitioning = true
			var end_seq := _match_session_seq
			if escaped_ok:
				vfx.play_three_track_breakout_door(
					top_bar.get_track_global_pos("route"),
					top_bar.get_track_global_pos("authority"),
					top_bar.get_track_global_pos("chaos"),
					map_board.global_position + map_board.size * 0.5,
					func() -> void:
						if end_seq != _match_session_seq or deck_box_view.visible:
							return
						endgame_view.show_results(result_payload, all_sc, engine.state)
						_update_hand_input_gate(),
					func() -> void:
						_endgame_transitioning = false
						_update_hand_input_gate()
				)
			else:
				vfx.play_endgame_curtain(false, func():
					if end_seq != _match_session_seq or deck_box_view.visible:
						_endgame_transitioning = false
						return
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
			hand_fan.end_inline_discard_prompt()
			tableau_zone.clear_targetable_item_cards()
			sticky_deck_pod.set_discard_target_active(false)
			_last_inline_discard_sig = ""
			_last_item_target_sig = ""
			prompt_tray.visible = false
			_update_hand_input_gate()
			return

		var p_kind := String(pr_dict.get("kind", ""))

		# 1. 原位零弹窗摸弃牌（如叶老师常驻、单张舍弃）
		if p_kind == "discard_hand":
			prompt_tray.visible = false
			tableau_zone.clear_targetable_item_cards()
			_last_item_target_sig = ""
			map_hint_bar.visible = false

			var req_cnt := maxi(1, int(pr_dict.get("count", 1)))
			var src_lbl := String(pr_dict.get("sourceLabel", pr_dict.get("source_label", "")))
			var new_ids: Array = pr_dict.get("newly_drawn_ids", pr_dict.get("newlyDrawnIds", []))
			var sig := "%d|%s|%d|%s" % [req_cnt, src_lbl, hand_fan.get_card_count(), ",".join(PackedStringArray(new_ids))]
			if not hand_fan.is_inline_discard_active() or sig != _last_inline_discard_sig:
				_last_inline_discard_sig = sig
				hand_fan.begin_inline_discard_prompt(req_cnt, src_lbl, new_ids)
				if hand_fan.is_table_spread_mode():
					var cur_scr := tabletop_scroll.scroll_vertical
					if cur_scr < 220 or float(cur_scr) > ZONE2_START_Y + hand_fan.size.y - 200.0:
						_smooth_scroll_to(maxf(0.0, ZONE2_START_Y - 120.0), 0.24)
			sticky_deck_pod.set_discard_target_active(true)
			_update_hand_input_gate()
			return

		hand_fan.end_inline_discard_prompt()
		sticky_deck_pod.set_discard_target_active(false)
		_last_inline_discard_sig = ""

		# 2. 原位点选首屏在场物品蓝牌放置标记（零黑框弹窗）
		if p_kind == "place_item_token":
			prompt_tray.visible = false
			var cand_blues: Array = pr_dict.get("valid_card_ids", pr_dict.get("validCardIds", []))
			var add_n := int(pr_dict.get("tokens_to_add", pr_dict.get("tokensToAdd", 1)))
			var src_it := String(pr_dict.get("sourceLabel", pr_dict.get("source_label", "标记")))
			if blue_strip != null:
				blue_strip.set_targetable_item_cards(cand_blues)
			tableau_zone.set_targetable_item_cards(cand_blues)
			_show_map_hint("%s · 标记 +%d" % [src_it, add_n], false)
			var it_sig := "%s|%d|%s" % [src_it, add_n, ",".join(PackedStringArray(cand_blues))]
			if it_sig != _last_item_target_sig:
				_last_item_target_sig = it_sig
				_smooth_scroll_to(0.0, 0.22)
			_update_hand_input_gate()
			return

		if blue_strip != null:
			blue_strip.clear_targetable_item_cards()
		tableau_zone.clear_targetable_item_cards()
		_last_item_target_sig = ""

		# 3. 地图房间直接点亮
		if p_kind == "light_map_node":
			prompt_tray.visible = false
			_board_pick_mode = "prompt_map"
			if tabletop_scroll.scroll_vertical > 60:
				_smooth_scroll_to(0.0, 0.20)
			var v_nodes: Array = pr_dict.get("valid_node_ids", [])
			map_board.set_selectable_from_array(v_nodes, int(engine.state["tracks"]["authority"]))
			var src_lbl2 := String(pr_dict.get("sourceLabel", "点亮房间"))
			_show_map_hint(src_lbl2, false)
			_update_hand_input_gate()
			return

		# 4. 免费常驻席位选择（同时高亮桌面外围面板，可直接点击面板或托盘按钮）
		if p_kind == "free_relation":
			if tabletop_scroll.scroll_vertical > 80:
				_smooth_scroll_to(0.0, 0.20)
			for v_pan in pr_dict.get("valid_panel_ids", pr_dict.get("candidatePanelIds", [])):
				if mat_slots.has(String(v_pan)):
					(mat_slots[String(v_pan)] as AutonomyMatSlot).set_highlight("selectable")

		map_hint_bar.visible = false
		prompt_tray.open_prompt(pr_dict, engine.get_player(pr_pid))
		_update_hand_input_gate()
		return

	# 无待决子步骤：清理原位弃牌与物品牌目标态
	hand_fan.end_inline_discard_prompt()
	if blue_strip != null:
		blue_strip.clear_targetable_item_cards()
	tableau_zone.clear_targetable_item_cards()
	sticky_deck_pod.set_discard_target_active(false)
	_last_inline_discard_sig = ""
	_last_item_target_sig = ""

	if ph == "morning_draft":
		map_hint_bar.visible = false
		var m_actor := _get_human_morning_actor_id()
		var mp := engine.get_player(m_actor)
		if mp.get("draftPickedId", null) != null:
			prompt_tray.visible = false
			_show_map_hint("等待对手", false)
			_update_hand_input_gate()
			return
		var pack_c: Array = []
		for cid in mp.get("draftPack", []):
			if GameDB.cards_by_id.has(String(cid)):
				pack_c.append(GameDB.cards_by_id[String(cid)])
		if vfx != null:
			vfx.hide_phase_banner()
		if prompt_tray != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray:
			prompt_tray.set("tutorial_lock_minimize_and_require_pick", false)
		prompt_tray.open_morning_draft(String(mp.get("name", "病患")), pack_c)
		_update_hand_input_gate()
		return

	if ph == "morning_buy":
		map_hint_bar.visible = false
		var b_actor := _get_human_morning_actor_id()
		var bp := engine.get_player(b_actor)
		if bool(bp.get("morningSelection", {}).get("confirmed", false)):
			prompt_tray.visible = false
			_show_map_hint("等待对手", false)
			_update_hand_input_gate()
			return
		var cand_c: Array = []
		for cid in bp.get("morningCandidates", []):
			if GameDB.cards_by_id.has(String(cid)):
				cand_c.append(GameDB.cards_by_id[String(cid)])
		if vfx != null:
			vfx.hide_phase_banner()
		var req_all_tut := tutorial_overlay != null and tutorial_overlay.visible and tutorial_overlay.should_require_all_morning_candidates()
		prompt_tray.tutorial_require_all_candidates = req_all_tut
		prompt_tray.tutorial_lock_minimize_and_require_pick = false
		prompt_tray.open_morning_buy(
			String(bp.get("name", "病患")),
			cand_c,
			int(bp.get("resources", {}).get("stamina", 0)),
			int(GameDB.balance.get("cardBuyCost", 3))
		)
		if tutorial_overlay != null and tutorial_overlay.visible:
			tutorial_overlay.sync_from_tabletop()
		_update_hand_input_gate()
		return

	prompt_tray.visible = false
	if _board_pick_mode == "prompt_map":
		_board_pick_mode = "none"
		map_board.clear_selectable_nodes()
		map_hint_bar.visible = false
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.sync_from_tabletop()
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
			_clear_selection_and_targeting(true)
			_sync_all_views(false)


func _draw_tabletop_play_ring() -> void:
	if tabletop_play_ring == null or not _play_ring_active:
		return
	var w := tabletop_play_ring.size.x
	var h := tabletop_play_ring.size.y
	var col := Color("#F59E0B") if _amber_no_item_mode else Color("#38BDF8")
	var pulse := 0.5 + 0.5 * sin(_play_ring_t * 4.8)
	var fill_a := (0.14 if _play_ring_in_zone else 0.06) + 0.04 * pulse
	var bd_a := (0.94 if _play_ring_in_zone else 0.62) + 0.14 * pulse
	var rad := int(round(h * 0.5))
	GameDB.draw_pill(tabletop_play_ring, Rect2(0.0, 0.0, w, h), Color(col.r, col.g, col.b, fill_a), Color.TRANSPARENT, 0, rad)

	var r_half := h * 0.5 - 3.0
	var left_c := Vector2(3.0 + r_half, h * 0.5)
	var right_c := Vector2(w - 3.0 - r_half, h * 0.5)
	var straight := maxf(10.0, right_c.x - left_c.x)
	var perim := 2.0 * straight + TAU * r_half
	var seg_cnt := 28
	var stroke_c := Color(col.r, col.g, col.b, clampf(bd_a, 0.0, 1.0))
	var phase_shift := fmod(_play_ring_t * 36.0, perim)
	for si in range(seg_cnt):
		var d0 := fmod(float(si) * (perim / float(seg_cnt)) + phase_shift, perim)
		var d1 := d0 + (perim / float(seg_cnt)) * 0.58
		var pts := PackedVector2Array()
		for k in range(5):
			var dk := fmod(lerpf(d0, d1, float(k) / 4.0), perim)
			pts.append(_stadium_perimeter_point(left_c, right_c, r_half, straight, dk))
		tabletop_play_ring.draw_polyline(pts, stroke_c, 2.6 if _play_ring_in_zone else 2.0, true)


func _stadium_perimeter_point(left_c: Vector2, right_c: Vector2, r: float, straight: float, dist: float) -> Vector2:
	var arc_len := PI * r
	if dist < straight:
		return Vector2(left_c.x + dist, left_c.y - r)
	var d2 := dist - straight
	if d2 < arc_len:
		var ang := -PI * 0.5 + (d2 / arc_len) * PI
		return right_c + Vector2(cos(ang), sin(ang)) * r
	var d3 := d2 - arc_len
	if d3 < straight:
		return Vector2(right_c.x - d3, right_c.y + r)
	var d4 := d3 - straight
	var ang2 := PI * 0.5 + (d4 / arc_len) * PI
	return left_c + Vector2(cos(ang2), sin(ang2)) * r


func _draw_map_micro_toast() -> void:
	if map_micro_toast == null:
		return
	var r := Rect2(Vector2.ZERO, map_micro_toast.size)
	GameDB.draw_pill(map_micro_toast, r, Color("#161B24", 0.94), Color("#334155"), 1, 14)
	var ic := GameDB.get_res_icon("clue")
	if ic != null:
		map_micro_toast.draw_texture_rect(ic, Rect2(11.0, 7.0, 14.0, 14.0), false)
	map_micro_toast.draw_string(
		GameDB.font_bold,
		Vector2(30.0, 19.0),
		_map_toast_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		r.size.x - 38.0,
		13,
		Color("#E2E8F0")
	)


func _on_burst_prompt_cancelled() -> void:
	if engine != null and engine.can_undo() and (net_mgr == null or not net_mgr.is_online()):
		_on_undo_pressed()
	else:
		Sfx.play_quiet_clue_tap()
		vfx.spawn_floating_text(Vector2(1148.0, 316.0), "请确认本次兑换数量", GameDB.COL_AMBER)


func _on_morning_card_toggled(card_id: String, selected: bool, card_bottom_center: Vector2) -> void:
	if vfx == null or hud == null:
		return
	var sta_pos := hud.get_res_slot_global_pos("stamina")
	var buy_c := int(GameDB.balance.get("cardBuyCost", 3))
	vfx.set_morning_card_stamina_chips(card_id, selected, card_bottom_center, sta_pos, buy_c)


func _on_reset_context_tips_pressed() -> void:
	TutorialOverlayScript.reset_context_tips()
	if context_tip_bubble != null:
		context_tip_bubble.reset_runtime_timers()
	vfx.spawn_floating_text(Vector2(1680.0, 86.0), "已重置新手情境提示", GameDB.COL_TEAL_BRIGHT)


func _on_start_first_standard_match_from_tutorial() -> void:
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.close_tutorial_silently()
	_in_tutorial_match = false
	_history_replay_mode = false
	endgame_view.visible = false
	var std_chaps: Array = ["all"]
	if deck_box_view != null and deck_box_view.has_method("get_s1_standard_chapter_keys"):
		std_chaps = deck_box_view.call("get_s1_standard_chapter_keys")
	_on_start_match_requested("solo", std_chaps, false)


# ==================== v2.2.0 实机 GPU 高清全场景审片巡检管线 ====================

func _wait_frames(count: int = 4) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _save_shot(out_dir: String, filename: String) -> void:
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := out_dir.path_join(filename)
	img.save_png(full_path)
	print("[SHOT] Saved: ", full_path)


func _run_screenshot_capture_tour(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx.muted = true

	# 00. 圣心走廊主视觉入口（体验入口）
	deck_box_view.visible = true
	await _wait_frames(14)
	await _save_shot(out_dir, "01_deck_box.png")

	# 01. 开局选配页悬停纯数值天赋 T01 自愈体质与起始记忆留存
	engine.start_new_match("solo", ["all"], false, 20261203)
	engine.pop_visual_events()
	deck_box_view.visible = false
	var p1_setup: Dictionary = engine.get_player("p1")
	p1_setup["draftedRoles"] = ["R01", "R02", "R06", "R07"]
	p1_setup["initialDealtRoles"] = ["R01", "R02", "R06", "R07"]
	p1_setup["draftedTalents"] = ["T01", "T13", "T06", "T09"]
	p1_setup["initialDealtTalents"] = ["T01", "T13", "T06", "T09"]
	p1_setup["draftedCards"] = ["C51", "C52", "C40", "C184", "C194", "C149", "C150", "C89", "C177", "C43"]
	engine.state["phase"] = "setup_select"
	_sync_all_views(false)
	setup_view.set_select_step(2)
	await _wait_frames(12)
	for child in setup_view._card_container.get_children():
		if child is PhysicalCard and (child as PhysicalCard).get_card_id() == "T01":
			var t_card := child as PhysicalCard
			t_card.use_external_hover_overlay = true
			t_card.set_hovered_visual(true)
			card_hover_overlay.show_for_card(t_card, 24.0)
			break
	await _save_shot(out_dir, "01_setup_talent_hover_complete.png")
	card_hover_overlay.hide_detail()
	setup_view.set_select_step(3)
	await _wait_frames(12)
	await _save_shot(out_dir, "04_setup_starting_hand.png")

	# 02a. 开局无在场蓝牌、仅 1 张已出绿牌态（验证零「暂无在场蓝牌」空灰框、零首屏里程碑表格、首屏直接完整露出一整排手牌）
	engine.start_new_match("vs_ai", ["all"], false, 20261203)
	engine.pop_visual_events()
	var p1_s: Dictionary = engine.get_player("p1")
	var p2_s: Dictionary = engine.get_player("p2")
	p1_s["draftedRoles"] = ["R02", "R01", "R06", "R07"]
	p1_s["draftedTalents"] = ["T01", "T09", "T06", "T13"]
	p1_s["draftedCards"] = ["C51", "C52", "C40"]
	p2_s["draftedRoles"] = ["R06", "R03", "R04", "R08"]
	p2_s["draftedTalents"] = ["T06", "T08", "T04", "T10"]
	p2_s["draftedCards"] = ["C32", "C154"]
	engine.state["phase"] = "setup_select"
	engine.confirm_setup_loadout("p1", ["R02"], ["T01", "T09"], ["C51", "C52", "C40"])
	engine.confirm_setup_loadout("p2", ["R06"], ["T06", "T08"], ["C32", "C154"])
	var g_pr := 0
	while engine.get_pending_prompt() != null and g_pr < 16:
		g_pr += 1
		if not bool(ai_bot.step_ai(engine, "p1").get("acted", false)):
			break
	engine.pop_visual_events()
	setup_view.visible = false

	var p1_m: Dictionary = engine.get_player("p1")
	var p2_m: Dictionary = engine.get_player("p2")
	p1_m["resources"] = {"stamina": 24, "psy": 0, "trust": 1, "opp": 2, "clue": 2, "hazard": 0}
	p1_m["inPlayBlues"] = []
	p1_m["inPlayGreens"] = ["C06"]
	p1_m["settledEvents"] = []
	p1_m["hand"] = ["C51", "C40", "C87", "C194", "C43", "C90", "C203"]
	hand_fan.set_hand_view_mode("table_spread", false)
	_reparent_hand_for_mode(false)
	_smooth_scroll_to(0.0, 0.0)
	_sync_all_views(false)
	await _wait_frames(16)
	await _save_shot(out_dir, "02a_early_zero_blues_clean_screen1.png")

	# 02b. 中后期黄金首屏（scroll == 0）：沙盘底座 + 立体标准行动 + 首屏五态分明的在场蓝牌（▶发动 / 兑+9 / 缺异能 / ✓已用 / 常驻） + 第 1 整排 7 张大手牌零滚动完整展示
	p1_m["sanity"] = 62
	p1_m["bond"] = 68
	p1_m["expValue"] = 36
	p1_m["bonusTags"] = ["truth", "truth", "truth", "truth", "truth", "truth", "truth", "bond", "bond", "bond", "bond", "bond", "bond"]
	p1_m["resources"] = {"stamina": 28, "psy": 3, "trust": 4, "opp": 3, "clue": 5, "hazard": 2}
	p1_m["inPlayGreens"] = ["C52", "C79", "C155", "C180", "C192"]
	p1_m["inPlayBlues"] = ["C196", "C87", "C05", "C183", "C50", "C40", "C89", "C177"]
	p1_m["activatedBluesToday"] = ["C183"]
	p1_m["cardTokens"] = {"C40": 1, "C87": 3, "C183": 1}
	p1_m["settledEvents"] = ["C149", "C150", "C161"]
	p1_m["hand"] = [
		"C51", "C184", "C194", "C43", "C90", "C157", "C203",
		"C64", "C68", "C71", "C33", "C91", "C165", "C170",
		"C159", "C29", "C172", "C97", "C168", "C160"
	]
	p2_m["name"] = "小丑"
	p2_m["roleId"] = "R06"
	p2_m["roleIds"] = ["R06"]
	p2_m["sanity"] = 58
	p2_m["bond"] = 35
	p2_m["expValue"] = 34
	p2_m["resources"] = {"stamina": 19, "psy": 4, "trust": 2, "opp": 1, "clue": 3, "hazard": 4}
	p2_m["inPlayGreens"] = ["C154", "C32", "C166", "C168", "C80", "C96"]
	p2_m["inPlayBlues"] = ["C156", "C103", "C195", "C23", "C57"]
	p2_m["settledEvents"] = ["C158", "C174", "C75", "C162"]
	p2_m["hand"] = ["C01", "C04", "C12", "C19", "C42", "C65"]

	engine.state["day"] = 7
	engine.state["mapNodeOwners"] = {"o_nw": "p1", "m_nw": "p1", "o_sw": "p1", "c_hub": "p1", "o_ne": "p2", "m_ne": "p2"}
	engine.state["tracks"] = {"route": 8, "authority": 5, "chaos": 9}
	(engine.state["autonomyPanels"]["teacher_ye"]["seats"] as Array).assign(["p1", "p1"])
	(engine.state["autonomyPanels"]["yangdai"]["seats"] as Array).assign(["p1"])
	(engine.state["autonomyPanels"]["nurse"]["seats"] as Array).assign(["p2"])
	var ms_keys := GameDB.milestones_by_id.keys()
	if ms_keys.size() >= 2:
		engine.state["claimedMilestones"] = [
			{"milestoneId": String(ms_keys[0]), "playerId": "p1"},
			{"milestoneId": String(ms_keys[1]), "playerId": "p2"}
		]
	var aw_keys := GameDB.awards_by_id.keys()
	if aw_keys.size() >= 1:
		engine.state["fundedAwards"] = [{"awardId": String(aw_keys[0]), "fundedByPlayerId": "p1"}]

	hand_fan.set_hand_view_mode("table_spread", false)
	_reparent_hand_for_mode(false)
	_smooth_scroll_to(0.0, 0.0)
	_sync_all_views(false)
	await _wait_frames(18)
	await _save_shot(out_dir, "02_zone1_enlarged_board_and_plaques.png")
	await _save_shot(out_dir, "05_tabletop_day.png")

	# 03. 向下滚动查看 20 张平铺手牌阵列（亚光矿物石板桌面衬托微暖骨瓷卡牌）
	_smooth_scroll_to(hand_fan.position.y - 24.0, 0.0)
	await _wait_frames(16)
	await _save_shot(out_dir, "03_zone2_table_spread_20cards_frameless.png")

	# 04a. 首屏（scroll == 0）悬停手牌 C194 正交曲线（同时验证首屏悬停详情 + 在场蓝牌 C40 青色共鸣光圈与能量牵引丝线）
	_smooth_scroll_to(0.0, 0.0)
	await _wait_frames(10)
	var c194_node := hand_fan.get_card_node("C194")
	if c194_node != null:
		hovered_hand_card_id = "C194"
		c194_node.set_hovered_visual(true)
		_on_hand_card_hovered("C194")
		card_hover_overlay.show_for_card(c194_node, 76.0)
	await _wait_frames(6)
	await _save_shot(out_dir, "04a_hover_c51_bond_payoff.png")
	await _save_shot(out_dir, "06_card_hover_and_payment.png")
	if c194_node != null:
		c194_node.set_hovered_visual(false)
	blue_strip.set_synergy_cards([])

	# 04b. 悬停第 7 列最右侧卡牌 C203 奥卡姆剃刀（验证右侧越界自动向左翻转，零截断）
	var c203_node := hand_fan.get_card_node("C203")
	if c203_node != null:
		hovered_hand_card_id = "C203"
		c203_node.set_hovered_visual(true)
		card_hover_overlay.show_for_card(c203_node, 76.0)
	await _wait_frames(10)
	await _save_shot(out_dir, "04b_hover_col7_auto_flip_left.png")
	if c203_node != null:
		c203_node.set_hovered_visual(false)
	hovered_hand_card_id = ""
	card_hover_overlay.hide_detail()

	# 05a. 切换至底部无框悬浮扇面首屏（scroll == 0：上方在场蓝牌与底部扇面留有充裕净空零重叠，底角磨砂微胶囊，零全宽白横梁）
	p1_m["hand"] = [
		"C51", "C184", "C194", "C43", "C90", "C157", "C203",
		"C64", "C68", "C71", "C33", "C91", "C165", "C149"
	]
	hand_fan.set_hand_view_mode("fan", false)
	_reparent_hand_for_mode(false)
	_smooth_scroll_to(0.0, 0.0)
	_sync_all_views(false)
	await _wait_frames(18)
	await _save_shot(out_dir, "05_fan_mode_14cards_frameless.png")

	# 05b. 扇形模式下向下滚过已打出绿牌区（专项复测原 bug 场景：零 212px 空白断层、零全宽白条拦腰切碎绿牌、柔和深石板光学景深）
	_smooth_scroll_to(420.0, 0.0)
	await _wait_frames(14)
	await _save_shot(out_dir, "05b_fan_scrolled_over_greens_no_slice.png")

	# 06. 切回桌面平铺并滚动至已打出绿红牌归档区与末端折叠深钢里程碑匣（验证在场态隐去过期费用与门槛、零雷霆说明文字、下沉卡位凹槽）
	hand_fan.set_hand_view_mode("table_spread", false)
	_reparent_hand_for_mode(false)
	_sync_all_views(false)
	await _wait_frames(12)
	_smooth_scroll_to(tableau_zone.position.y - 24.0, 0.0)
	await _wait_frames(16)
	await _save_shot(out_dir, "06_zone3_tableau_fullsize_cards.png")

	# 07. 拜访【叶老师】触发双席位合并「摸 2 弃 2」原位零弹窗弃牌（极简弃牌胶囊，零教学赘句）
	(engine.state["autonomyPanels"]["teacher_ye"] as Dictionary)["visitedTodayBy"] = null
	(engine.state["autonomyPanels"]["teacher_ye"] as Dictionary)["cursorIndex"] = 2
	engine.visit_autonomy_panel("p1", "teacher_ye", "opp")
	var ev_ye := engine.pop_visual_events()
	_play_event_list(ev_ye, mat_slots["teacher_ye"].get_center_global_pos())
	_sync_all_views(false)
	_smooth_scroll_to(0.0, 0.0)
	await _wait_frames(16)
	var cur_hand_ye: Array = engine.get_player("p1").get("hand", [])
	if not cur_hand_ye.is_empty():
		hand_fan._handle_inline_discard_card_click(String(cur_hand_ye[0]))
	await _wait_frames(10)
	await _save_shot(out_dir, "07_inline_discard_ye_merged_zero_popup.png")
	await _save_shot(out_dir, "08_batch_discard_22cards.png")

	# 解决该原位弃牌，恢复日间空闲态
	if engine.get_pending_prompt() != null:
		var req_n := int((engine.get_pending_prompt() as Dictionary).get("count", 2))
		var disc_pick := cur_hand_ye.slice(0, mini(req_n, cur_hand_ye.size()))
		engine.resolve_pending_prompt({"card_ids": disc_pick})
		engine.pop_visual_events()
		hand_fan.end_inline_discard_prompt()
		sticky_deck_pod.set_discard_target_active(false)

	# 08. 三轨推满（12 / 8 / 14）逃出医院后解锁公共标准行动【贴贴】并展示悬停说明
	engine.state["tracks"] = {"route": 12, "authority": 8, "chaos": 14}
	p1_m = engine.get_player("p1")
	p1_m["actionsTakenThisTurn"] = 0
	p1_m["resources"]["stamina"] = 26
	p1_m["bond"] = 67
	_smooth_scroll_to(0.0, 0.0)
	_sync_all_views(false)
	await _wait_frames(12)
	std_action_strip._hover_ak = "cuddle"
	std_action_strip.queue_redraw()
	if std_action_strip._tip_overlay != null:
		std_action_strip._tip_overlay.queue_redraw()
	await _wait_frames(8)
	await _save_shot(out_dir, "08_breakout_unlocked_cuddle_action.png")
	std_action_strip._hover_ak = ""

	# 执行一次【贴贴】（67 -> 82 羁绊），并把 C51 冲向阳光与 C184 失去了会伤心放入在场牌面进入终局结算
	engine.perform_standard_action("p1", "cuddle")
	engine.pop_visual_events()
	p1_m = engine.get_player("p1")
	(p1_m["inPlayBlues"] as Array).append("C51")
	(p1_m["inPlayGreens"] as Array).append("C184")
	engine.state["phase"] = "game_over"
	engine.state["escapeSucceeded"] = true
	_sync_all_views(false)
	endgame_view._entrance_prog = 1.0
	endgame_view._chart_prog = 1.0
	endgame_view._stamp_scale = 1.0
	endgame_view._stamp_alpha = 1.0
	endgame_view.queue_redraw()
	await _wait_frames(12)
	await _save_shot(out_dir, "09_endgame_bond_cards_high_vp.png")
	await _save_shot(out_dir, "10_endgame_escape_overview.png")

	endgame_view.active_tab = "deck"
	endgame_view._rebuild_sub_views()
	endgame_view.queue_redraw()
	await _wait_frames(12)
	await _save_shot(out_dir, "11_endgame_recap_deck.png")

	endgame_view.active_tab = "map_logs"
	endgame_view._rebuild_sub_views()
	endgame_view.queue_redraw()
	await _wait_frames(12)
	await _save_shot(out_dir, "12_endgame_recap_map_logs.png")

	get_tree().quit(0)


# ==================== v2.3 交互式新手教学 GPU 端到端巡检管线 ====================

func _rect_to_arr(r: Rect2) -> Array:
	return [
		snappedf(r.position.x, 0.1),
		snappedf(r.position.y, 0.1),
		snappedf(r.size.x, 0.1),
		snappedf(r.size.y, 0.1)
	]


func _intersection_area(a: Rect2, b: Rect2) -> float:
	if a.size.x <= 0.0 or a.size.y <= 0.0 or b.size.x <= 0.0 or b.size.y <= 0.0:
		return 0.0
	if not a.intersects(b):
		return 0.0
	var inter := a.intersection(b)
	return maxf(0.0, inter.size.x) * maxf(0.0, inter.size.y)


func _record_tutorial_audit(records: Array, step_tag: String, shot_file: String) -> Dictionary:
	var coach_r := tutorial_overlay.get_coach_card_global_rect()
	var spot_r := tutorial_overlay.get_current_spot_global_rect()
	var pay_r := Rect2()
	if payment_bar != null and payment_bar.visible and payment_bar.has_method("get_bar_global_rect"):
		pay_r = payment_bar.call("get_bar_global_rect")
	var hov_r := Rect2()
	if card_hover_overlay != null and card_hover_overlay.has_method("get_current_pod_rect"):
		hov_r = card_hover_overlay.call("get_current_pod_rect")
	var pop_r := Rect2()
	if autonomy_popover != null and autonomy_popover.visible and autonomy_popover.has_method("get_box_global_rect"):
		pop_r = autonomy_popover.call("get_box_global_rect")

	var ov_spot := _intersection_area(coach_r, spot_r)
	var ov_pay := _intersection_area(coach_r, pay_r)
	var ov_hov := _intersection_area(coach_r, hov_r)
	var ov_pop := _intersection_area(coach_r, pop_r)
	var max_ov := maxf(maxf(ov_spot, ov_pay), maxf(ov_hov, ov_pop))

	var entry := {
		"tag": step_tag,
		"step_index": tutorial_overlay.step_index,
		"shot": shot_file,
		"coach_card_rect": _rect_to_arr(coach_r),
		"spot_rect": _rect_to_arr(spot_r),
		"payment_bar_rect": _rect_to_arr(pay_r) if pay_r.size.x > 1.0 else [],
		"hover_pod_rect": _rect_to_arr(hov_r) if hov_r.size.x > 1.0 else [],
		"autonomy_popover_rect": _rect_to_arr(pop_r) if pop_r.size.x > 1.0 else [],
		"overlap_spot_px2": snappedf(ov_spot, 0.01),
		"overlap_payment_px2": snappedf(ov_pay, 0.01),
		"overlap_hover_pod_px2": snappedf(ov_hov, 0.01),
		"overlap_popover_px2": snappedf(ov_pop, 0.01),
		"max_overlap_px2": snappedf(max_ov, 0.01)
	}
	records.append(entry)
	return entry


func _push_mouse_move(gpos: Vector2) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	vp.warp_mouse(gpos)
	var mm := InputEventMouseMotion.new()
	mm.position = gpos
	mm.global_position = gpos
	vp.push_input(mm)


func _push_left_click(gpos: Vector2) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	_push_mouse_move(gpos)
	await _wait_frames(2)

	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = gpos
	mb_down.global_position = gpos
	vp.push_input(mb_down)
	await _wait_frames(1)

	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = gpos
	mb_up.global_position = gpos
	vp.push_input(mb_up)
	await _wait_frames(4)


func _push_key_press(keycode: Key) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var kd := InputEventKey.new()
	kd.keycode = keycode
	kd.physical_keycode = keycode
	kd.pressed = true
	vp.push_input(kd)
	await _wait_frames(1)
	var ku := InputEventKey.new()
	ku.keycode = keycode
	ku.physical_keycode = keycode
	ku.pressed = false
	vp.push_input(ku)
	await _wait_frames(4)


func _wait_seconds(sec: float) -> void:
	var elapsed := 0.0
	var guard := 0
	while elapsed < sec and guard < 600:
		guard += 1
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _wait_tutorial_dwell_and_settle(max_frames: int = 420) -> void:
	await _wait_frames(3)
	var g := 0
	while g < max_frames:
		var busy := false
		if tutorial_overlay != null and (tutorial_overlay.is_in_transition_or_dwell() or tutorial_overlay.is_input_guarded()):
			busy = true
		if vfx != null and (vfx.has_pending_zone_unlocks() or vfx.has_active_transient_card_fx()):
			busy = true
		if not busy:
			break
		g += 1
		await _wait_frames(1)
	_sync_tutorial_zone_reveals()
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.snap_visuals_immediate()
	await _wait_frames(12)


func _wait_tutorial_input_unguarded(max_frames: int = 180) -> void:
	var g := 0
	while g < max_frames and tutorial_overlay != null and tutorial_overlay.is_input_guarded():
		g += 1
		await _wait_frames(1)


func _capture_tutorial_play_card(card_id: String, target_node_id: String = "") -> void:
	var sp := hand_fan.get_card_spotlight_global_rect(card_id)
	_on_hand_card_clicked(card_id, sp.get_center())
	await _wait_frames(4)
	if String(_board_pick_mode) == "card_target" and not target_node_id.is_empty():
		_on_map_node_clicked(target_node_id)
		await _wait_frames(6)
		if payment_bar != null and payment_bar.visible and String(selected_hand_card_id) == card_id:
			_on_payment_confirmed(card_id, current_payment_plan)
			await _wait_frames(8)
		return
	if payment_bar != null and payment_bar.visible and String(selected_hand_card_id) == card_id:
		_on_payment_confirmed(card_id, current_payment_plan)
		await _wait_frames(8)
	if String(_board_pick_mode) == "prompt_map" and not target_node_id.is_empty():
		_on_map_node_clicked(target_node_id)
		await _wait_frames(8)


func _snap_tutorial_frame(out_dir: String, audit_records: Array, step_tag: String, file_name: String) -> void:
	_push_mouse_move(Vector2(24.0, 24.0))
	if card_hover_overlay != null:
		card_hover_overlay.hide_detail()
	_sync_tutorial_zone_reveals()
	if tutorial_overlay != null and tutorial_overlay.visible:
		tutorial_overlay.snap_visuals_immediate()
	await _wait_frames(6)
	await _save_shot(out_dir, file_name)
	_record_tutorial_audit(audit_records, step_tag, file_name)


func _run_tutorial_capture_tour(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx.muted = true
	var audit_records: Array = []
	_push_mouse_move(Vector2(24.0, 24.0))

	# 第 1 步 A：未选牌态（纯白病房长桌 + 手牌《缸中之脑》）
	_start_interactive_tutorial_match()
	await _wait_tutorial_dwell_and_settle()
	await _snap_tutorial_frame(out_dir, audit_records, "step_01a_wake_up_unselected", "step_01a_wake_up_unselected.png")

	# 第 1 步 B：点选《缸中之脑》弹出确认打出栏（双焦点聚光）
	var c165_spot := hand_fan.get_card_spotlight_global_rect("C165")
	_on_hand_card_clicked("C165", c165_spot.get_center())
	await _wait_frames(10)
	await _snap_tutorial_frame(out_dir, audit_records, "step_01b_wake_up_selected_confirm", "step_01b_wake_up_selected_confirm.png")

	_on_payment_confirmed("C165", current_payment_plan)
	await _wait_tutorial_dwell_and_settle()

	# 第 2 步：医院平面图与路线轨显影解锁
	await _snap_tutorial_frame(out_dir, audit_records, "step_02_first_door", "step_02_first_door.png")
	_on_map_node_clicked("o_nw")
	await _wait_tutorial_dwell_and_settle()

	# 第 3 步 A：常驻蓝牌《敲击墙壁》在手牌中
	await _snap_tutorial_frame(out_dir, audit_records, "step_03a_play_blue_card", "step_03a_play_blue_card.png")
	var c48_spot := hand_fan.get_card_spotlight_global_rect("C48")
	_on_hand_card_clicked("C48", c48_spot.get_center())
	await _wait_frames(8)
	_on_payment_confirmed("C48", current_payment_plan)
	await _wait_tutorial_dwell_and_settle()

	# 第 3 步 B：蓝牌铺入常驻区，指引点击发动技能
	await _snap_tutorial_frame(out_dir, audit_records, "step_03b_activate_blue_card", "step_03b_activate_blue_card.png")
	_on_blue_card_action_clicked("C48", blue_strip.get_blue_card_global_pos("C48"))
	await _wait_tutorial_dwell_and_settle()

	# 第 4 步：属性条与左下角结束今日行动显影解锁
	await _snap_tutorial_frame(out_dir, audit_records, "step_04_lights_out", "step_04_lights_out.png")
	_on_pass_turn_clicked()
	var ng := 0
	while _night_animating and ng < 1200:
		ng += 1
		await _wait_frames(1)
	await _wait_tutorial_dwell_and_settle()

	# 第 5 步：第 2 天清晨留牌托盘
	await _snap_tutorial_frame(out_dir, audit_records, "step_05_morning_keep", "step_05_morning_keep.png")
	_on_morning_buy_submitted(["C108", "C61", "C11", "C77"])
	await _wait_tutorial_dwell_and_settle()

	# 第 6 步：《记忆碎片》属性达标增益
	await _snap_tutorial_frame(out_dir, audit_records, "step_06_memory_fragment", "step_06_memory_fragment.png")
	await _capture_tutorial_play_card("C108")
	await _wait_tutorial_dwell_and_settle()

	# 第 7 步 A/B：《精神共振》异能抵扣体力（未选态 + 点选待确认态）
	await _snap_tutorial_frame(out_dir, audit_records, "step_07a_psy_offset_hand", "step_07a_psy_offset_hand.png")
	var c61_spot := hand_fan.get_card_spotlight_global_rect("C61")
	_on_hand_card_clicked("C61", c61_spot.get_center())
	await _wait_frames(8)
	await _snap_tutorial_frame(out_dir, audit_records, "step_07b_psy_offset_confirm", "step_07b_psy_offset_confirm.png")
	_on_payment_confirmed("C61", current_payment_plan)
	await _wait_tutorial_dwell_and_settle()

	# 第 8 步：权限轨与理智解锁，中环红电子锁与《配合测试》
	await _snap_tutorial_frame(out_dir, audit_records, "step_08_authority_lock", "step_08_authority_lock.png")
	await _capture_tutorial_play_card("C11")
	await _wait_tutorial_dwell_and_settle()

	# 第 9 步：混乱轨与已出卡牌条解锁，红牌《医闹》
	await _snap_tutorial_frame(out_dir, audit_records, "step_09_chaos_red", "step_09_chaos_red.png")
	await _capture_tutorial_play_card("C77")
	var ng2 := 0
	while (tutorial_overlay.step_num < 10 or _night_animating) and ng2 < 1200:
		ng2 += 1
		await _wait_frames(1)
	await _wait_tutorial_dwell_and_settle()

	# 第 10 步：第 3 天清晨留牌托盘与标志矩阵解锁高亮
	await _snap_tutorial_frame(out_dir, audit_records, "step_10_three_truths", "step_10_three_truths.png")
	_on_morning_buy_submitted(["C40", "C216", "C43", "C168"])
	await _wait_tutorial_dwell_and_settle()

	# 第 11 步：全桌面完全显影解锁，自由连击破门
	await _snap_tutorial_frame(out_dir, audit_records, "step_11_free_combo", "step_11_free_combo.png")
	await _capture_tutorial_play_card("C40")
	await _capture_tutorial_play_card("C216")
	await _capture_tutorial_play_card("C43")
	_on_map_node_clicked("o_n")
	await _wait_frames(8)
	await _capture_tutorial_play_card("C69", "m_nw")
	await _capture_tutorial_play_card("C168")
	await _capture_tutorial_play_card("C22")
	await _wait_tutorial_dwell_and_settle()

	# 第 12 步：三轨全满破门就绪，聚光结束今日行动
	await _snap_tutorial_frame(out_dir, audit_records, "step_12_breakout_ready", "step_12_breakout_ready.png")

	var audit_f := FileAccess.open(out_dir.path_join("tutorial_v247_audit.json"), FileAccess.WRITE)
	if audit_f != null:
		audit_f.store_string(JSON.stringify(audit_records, "\t"))
		audit_f.close()

	get_tree().quit(0)
