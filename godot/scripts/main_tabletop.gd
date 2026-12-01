extends Control

## 《白屋 · 逃离圣心医院》Godot 4 v2.1 实体卡牌牌桌总控场脚本
## 完整串联：
## 1. 叙事化全流程转场（首页心电睁眼苏醒 ➔ 选配舞台 ➔ 病房气密门滑开 ➔ 昼夜熄灯 ➔ 破晓/封锁终局帷幕）
## 2. 八角色局内专属涂装光晕、手牌悬停与左侧金库双向抵扣共鸣、三环地图实时三态前线直点探路
## 3. 平复思绪 1~30+ 张手牌可取消批量多选舍弃、话事人体力交谈、F11 全屏/窗口一键切换与三页式终局回顾

const TraysLib := preload("res://scripts/ui/board/tabletop_trays.gd")
const TutorialOverlayScript := preload("res://scripts/ui/screens/tutorial_overlay.gd")
const TabletopShader := preload("res://shaders/tabletop_bg.gdshader")

const LEFT_PANEL_IDS: Array[String] = ["nurse", "kishimoto", "yangdai", "teacher_ye"]
const RIGHT_PANEL_IDS: Array[String] = ["liulan", "sky_tree", "wooden_cabin"]

var engine: WhiteRoomEngine
var ai_bot: WhiteRoomAiBot

var bg_rect: ColorRect
var bg_mat: ShaderMaterial
var table_root: Control

var top_bar: TopTracksBar
var hud: PlayerMonitorHud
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
var codex_overlay: CodexOverlay
var quick_guide: QuickGuideOverlay
var tutorial_overlay: TutorialOverlay
var vfx: VfxDirector

var viewed_player_id: String = "p1"
var hovered_hand_card_id: String = ""
var selected_hand_card_id: String = ""
var selected_card_target_mode: String = "none"
var current_payment_plan: Dictionary = {}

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
var _last_match_config: Dictionary = {"mode": "solo", "chapters": [], "dual": false}
var _hint_title: String = ""
var _hint_cancelable: bool = false
var _hint_cancel_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GameDB.clinical_theme

	engine = WhiteRoomEngine.new()
	ai_bot = WhiteRoomAiBot.new()

	var capture_dir := _find_capture_arg()
	_in_capture_tour = not capture_dir.is_empty()

	_build_scene_hierarchy()
	_connect_all_signals()
	_sync_all_views(false)

	if _in_capture_tour:
		call_deferred("_run_screenshot_capture_tour", capture_dir)


func _find_capture_arg() -> String:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		if all_args[i] == "--capture-screenshots" and i + 1 < all_args.size():
			return String(all_args[i + 1])
	return ""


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
	hud.size = Vector2(344, 584)
	table_root.add_child(hud)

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

	hand_fan = HandFan.new()
	hand_fan.position = Vector2(390, 740)
	hand_fan.size = Vector2(1140, 340)
	hand_fan.z_index = 40
	table_root.add_child(hand_fan)

	map_hint_bar = Control.new()
	map_hint_bar.position = Vector2(710, 526)
	map_hint_bar.size = Vector2(500, 36)
	map_hint_bar.z_index = 95
	map_hint_bar.visible = false
	map_hint_bar.draw.connect(_draw_map_hint_bar)
	map_hint_bar.gui_input.connect(_on_map_hint_input)
	table_root.add_child(map_hint_bar)

	# 全屏苏醒选配舞台（1920 × 1080 居中对齐）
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

	tutorial_overlay = TutorialOverlayScript.new()
	tutorial_overlay.z_index = 245
	tutorial_overlay.visible = false
	add_child(tutorial_overlay)


func _connect_all_signals() -> void:
	deck_box_view.start_match_requested.connect(_on_start_match_requested)
	deck_box_view.open_codex_requested.connect(func(): codex_overlay.open_codex())
	deck_box_view.open_guide_requested.connect(func(): quick_guide.open_guide())
	deck_box_view.toggle_fullscreen_requested.connect(_toggle_window_fullscreen)

	setup_view.draft_card_picked.connect(_on_setup_draft_picked)
	setup_view.loadout_changed.connect(_on_setup_loadout_changed)
	setup_view.loadout_confirmed.connect(_on_setup_loadout_confirmed)
	setup_view.peek_board_toggled.connect(func(_p: bool): _sync_all_views(false))
	setup_view.back_to_title_requested.connect(_on_back_to_box)

	top_bar.quick_scout_route_pressed.connect(_on_quick_clue_scout_pressed)
	top_bar.quick_advance_chaos_pressed.connect(_on_quick_hazard_chaos_pressed)
	top_bar.open_milestones_pressed.connect(func(): _open_archive_drawer("milestones"))
	top_bar.open_played_pile_pressed.connect(func(): _open_archive_drawer("played"))
	top_bar.open_guide_pressed.connect(func(): quick_guide.open_guide())
	top_bar.undo_pressed.connect(_on_undo_pressed)
	top_bar.toggle_mute_pressed.connect(_on_toggle_mute)
	top_bar.toggle_fullscreen_pressed.connect(_toggle_window_fullscreen)
	top_bar.open_codex_pressed.connect(func(): codex_overlay.open_codex())
	top_bar.back_to_box_pressed.connect(_on_back_to_box)

	hud.switch_viewed_player.connect(func(pid: String):
		viewed_player_id = pid
		_sync_all_views(false)
	)
	hud.role_skill_requested.connect(_on_role_skill_requested)
	hud.resource_chip_clicked.connect(_on_resource_chip_clicked)
	hud.resource_chip_drag_started.connect(_on_resource_chip_drag_started)
	hud.resource_chip_drag_updated.connect(_on_resource_chip_drag_updated)
	hud.resource_chip_drag_released.connect(_on_resource_chip_drag_released)
	hud.open_played_pile_requested.connect(func(): _open_archive_drawer("played"))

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

	quick_guide.open_tutorial_requested.connect(func():
		tutorial_overlay.open_tutorial(true)
		_update_hand_input_gate()
	)
	tutorial_overlay.finished.connect(func(): _update_hand_input_gate())

	endgame_view.play_again_requested.connect(func():
		_on_start_match_requested(
			String(_last_match_config["mode"]),
			_last_match_config["chapters"],
			bool(_last_match_config["dual"])
		)
	)
	endgame_view.back_to_box_requested.connect(_on_back_to_box)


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

	if _night_animating or _endgame_transitioning:
		return

	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_step_ai_if_needed(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		_toggle_window_fullscreen()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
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
		elif quick_guide.visible:
			quick_guide.visible = false
		elif codex_overlay.visible:
			codex_overlay.visible = false
		elif archive_drawer.visible:
			archive_drawer.visible = false
		elif autonomy_popover.visible:
			autonomy_popover.visible = false
		elif _batch_discard_mode:
			_exit_batch_discard_mode()
		elif _board_pick_mode == "clue_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			_clear_selection_and_targeting()
			_sync_all_views(false)


# ==================== 开局、苏醒演出与病房门转场 ====================

func _on_start_match_requested(mode: String, selected_chapters: Array, dual_role: bool) -> void:
	_last_match_config = {
		"mode": mode,
		"chapters": selected_chapters.duplicate(),
		"dual": dual_role
	}
	viewed_player_id = "p1"
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false

	var do_switch := func() -> void:
		engine.start_new_match(mode, selected_chapters, dual_role)
		engine.pop_visual_events()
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
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	endgame_view.visible = false
	setup_view.visible = false
	prompt_tray.visible = false
	archive_drawer.visible = false
	deck_box_view.reset_to_root()
	deck_box_view.visible = true
	_update_hand_input_gate()


func _get_human_setup_actor_id() -> String:
	var mode := String(engine.state.get("mode", "solo"))
	if mode == "pvp":
		var phase := engine.get_phase()
		for p in engine.state.get("players", []):
			var pid := String(p["id"])
			if phase == "setup_select":
				if not bool(p["setupSelection"]["confirmed"]):
					return pid
			else:
				if p["draftPickedId"] == null and not (p["draftPack"] as Array).is_empty():
					return pid
	return "p1"


func _on_setup_draft_picked(item_id: String) -> void:
	var actor_id := _get_human_setup_actor_id()
	var res := engine.submit_draft_pick(actor_id, item_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "无法选择")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	_consume_visual_events()
	_sync_all_views(true)


func _on_setup_loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> void:
	var actor_id := _get_human_setup_actor_id()
	var prev := engine.preview_setup_loadout(actor_id, role_ids, talent_ids, keep_card_ids)
	setup_view.update_preview_result(prev)
	if prev.has("player") and typeof(prev["player"]) == TYPE_DICTIONARY:
		var preview_p: Dictionary = prev["player"]
		var other_p := engine.get_player("p2") if actor_id == "p1" else engine.get_player("p1")
		hud.update_hud(preview_p, other_p, actor_id, actor_id, String(engine.state.get("mode", "solo")) != "solo", {
			"psy_rate": 2,
			"trust_rate": 3,
			"autonomy_limit": 2
		})


func _on_setup_loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> void:
	var actor_id := _get_human_setup_actor_id()
	var res := engine.confirm_setup_loadout(actor_id, role_ids, talent_ids, keep_card_ids)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "尚未选定身份与特质")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	viewed_player_id = "p1"
	var next_ph := engine.get_phase()

	if not _in_capture_tour and DisplayServer.get_name() != "headless" and not next_ph.begins_with("setup_"):
		var on_door_mid := func() -> void:
			_consume_visual_events()
			_sync_all_views(true)
		var on_door_done := func() -> void:
			if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null:
				tutorial_overlay.open_tutorial(false)
				_update_hand_input_gate()
		vfx.play_ward_door_transition(int(engine.state.get("day", 1)), on_door_mid, on_door_done)
	else:
		_consume_visual_events()
		_sync_all_views(true)


# ==================== 晨间与待决子步骤交互 ====================

func _get_human_morning_actor_id() -> String:
	var mode := String(engine.state.get("mode", "solo"))
	var phase := engine.get_phase()
	if mode == "pvp":
		for p in engine.state.get("players", []):
			var pid := String(p["id"])
			if phase == "morning_draft":
				if p["draftPickedId"] == null and not (p["draftPack"] as Array).is_empty():
					return pid
			elif phase == "morning_buy":
				if not bool(p["morningSelection"]["confirmed"]):
					return pid
	return "p1"


func _on_morning_draft_submitted(card_id: String) -> void:
	var actor_id := _get_human_morning_actor_id()
	var res := engine.submit_morning_draft_pick(actor_id, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	_consume_visual_events()
	_sync_all_views(true)


func _on_morning_buy_submitted(card_ids: Array) -> void:
	var actor_id := _get_human_morning_actor_id()
	var res := engine.submit_morning_buy(actor_id, card_ids)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "体力不足")), GameDB.COL_HAZARD)
		return
	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_flush_ai_simultaneous_steps()
	_consume_visual_events()
	_sync_all_views(true)


func _on_prompt_resolved(payload: Dictionary) -> void:
	var res := engine.resolve_pending_prompt(payload)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(get_global_mouse_position(), String(res.get("reason", "选择无效")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	_consume_visual_events()
	_sync_all_views(true)


# ==================== 平复思绪：1~30+ 张手牌可取消批量多选舍弃 ====================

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
	var sta_per := int(GameDB.balance.get("discardCardStaminaGain", 1))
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
	var res := engine.perform_batch_discard_cards(pid, chosen)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), String(res.get("reason", "无法舍弃")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	_consume_visual_events(right_rail.get_shred_global_rect().get_center())
	_sync_all_views(true)


# ==================== 手牌悬停双向抵扣共鸣、拖牌与混合支付 ====================

func _current_human_turn_player_id() -> String:
	var act := engine.get_active_player_id()
	if String(engine.state.get("mode", "solo")) == "vs_ai" and act == "p2":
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


func _on_payment_adjusted(psy_units: int, trust_units: int) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or selected_hand_card_id.is_empty():
		return
	var plan_res := engine.compute_payment_plan(pid, selected_hand_card_id, psy_units, trust_units)
	current_payment_plan = plan_res
	payment_bar.update_plan(plan_res)
	var cdef: Dictionary = GameDB.cards_by_id.get(selected_hand_card_id, {})
	hud.set_hovered_card_payment_preview(cdef.get("tags", []), plan_res.get("plan", {}))


func _on_payment_confirmed(card_id: String, plan_wrapper: Dictionary) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		return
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
	var res := engine.perform_batch_discard_cards(pid, [card_id])
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), String(res.get("reason", "无法平复")), GameDB.COL_HAZARD)
		_sync_all_views(false)
		return
	Sfx.play_stamp()
	_consume_visual_events(right_rail.get_shred_global_rect().get_center())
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
	_clear_selection_and_targeting()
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
		dest_pos = hud.global_position + Vector2(240, 700)

	Sfx.play_card_slap(ctype)
	vfx.spawn_card_flight(cdef, from_pos, dest_pos)
	_consume_visual_events(dest_pos)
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
		var res := engine.resolve_pending_prompt({"node_id": node_id})
		if bool(res.get("ok", false)):
			_consume_visual_events(map_board.get_node_global_pos(node_id))
			_sync_all_views(true)
		else:
			Sfx.play_error()
		return

	if _board_pick_mode == "clue_scout":
		_board_pick_mode = "none"
		map_hint_bar.visible = false
		var res2 := engine.advance_route_with_clues(pid, node_id)
		if bool(res2.get("ok", false)):
			_consume_visual_events(map_board.get_node_global_pos(node_id))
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

	# 默认日间自由态：直接点击发光前线房间即可优先花 4 线索探路，若线索不足且体力足够则执行日常探查路线
	if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null:
		var legal := engine.get_legal_map_nodes(pid, false)
		if legal.has(node_id):
			if bool(engine.can_advance_route_with_clues(pid).get("ok", false)):
				var rc := engine.advance_route_with_clues(pid, node_id)
				if bool(rc.get("ok", false)):
					_consume_visual_events(map_board.get_node_global_pos(node_id))
					_sync_all_views(true)
					return
			var rs := engine.perform_standard_action(pid, "scout", node_id)
			if bool(rs.get("ok", false)):
				if engine.get_pending_prompt() != null and String((engine.get_pending_prompt() as Dictionary).get("kind", "")) == "light_map_node":
					engine.resolve_pending_prompt({"node_id": node_id})
				_consume_visual_events(map_board.get_node_global_pos(node_id))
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
	var res := engine.advance_chaos_with_hazards(pid)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.get_res_slot_global_pos("hazard"), String(res.get("reason", "隐患不足")), GameDB.COL_HAZARD)
		return
	Sfx.play_chaos_alarm()
	vfx.flash_chaos_alarm(0.65)
	_consume_visual_events(hud.get_res_slot_global_pos("hazard"))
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
				ok = bool(info.get("can_visit_stamina", false))
			else:
				ok = bool(info.get("can_visit_trust", false)) or bool(info.get("can_build_seat", false))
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
			var res := engine.advance_route_with_clues(pid, hit_nid)
			if bool(res.get("ok", false)):
				_consume_visual_events(map_board.get_node_global_pos(hit_nid))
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
			elif rk == "stamina" and bool(info.get("can_visit_stamina", false)):
				_on_autonomy_visit_requested(hit_pan, "stamina")
				return
			elif rk == "trust":
				if bool(info.get("can_visit_trust", false)):
					_on_autonomy_visit_requested(hit_pan, "trust")
					return
				elif bool(info.get("can_build_seat", false)):
					_on_autonomy_build_seat_requested(hit_pan)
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
		var valid_p: Array = pr.get("valid_panel_ids", [])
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
	var slot: AutonomyMatSlot = mat_slots.get(panel_id, null)
	var origin := slot.get_center_global_pos() if slot != null else Vector2(960, 360)
	var res := engine.visit_autonomy_panel(pid, panel_id, pay_mode)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(origin, String(res.get("reason", "无法接触")), GameDB.COL_HAZARD)
		return
	_consume_visual_events(origin)
	_sync_all_views(true)


func _on_autonomy_build_seat_requested(panel_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var slot: AutonomyMatSlot = mat_slots.get(panel_id, null)
	var origin := slot.get_seat_global_pos(0) if slot != null else Vector2(960, 360)
	var res := engine.build_panel_seat(pid, panel_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(origin, String(res.get("reason", "无法建立常驻")), GameDB.COL_HAZARD)
		return
	Sfx.play_stamp()
	_consume_visual_events(origin)
	_sync_all_views(true)


func _on_role_skill_requested(role_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var res := engine.activate_role_action(pid, role_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(hud.global_position + Vector2(180, 96), String(res.get("reason", "无法发动角色技能")), GameDB.COL_HAZARD)
		return
	_consume_visual_events(hud.global_position + Vector2(180, 96))
	_sync_all_views(true)


func _on_blue_card_action_clicked(card_id: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var res := engine.activate_blue_card(pid, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(global_pos, String(res.get("reason", "今日无法发动")), GameDB.COL_HAZARD)
		return
	vfx.spawn_card_play_burst(global_pos, "blue")
	_consume_visual_events(global_pos)
	_sync_all_views(true)


func _on_item_tokens_redeem_clicked(card_id: String, global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var res := engine.redeem_item_tokens(pid, card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(global_pos, String(res.get("reason", "标记不足")), GameDB.COL_HAZARD)
		return
	_consume_visual_events(global_pos)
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
	var res := engine.perform_standard_action(pid, action_key)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.global_position + Vector2(170, 260), String(res.get("reason", "条件不足")), GameDB.COL_HAZARD)
		return
	Sfx.play_stamp()
	_consume_visual_events(right_rail.global_position + Vector2(170, 260))
	_sync_all_views(true)


func _on_pass_turn_clicked() -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	var res := engine.pass_turn(pid)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		return
	_consume_visual_events(right_rail.global_position + Vector2(170, 660))
	if not _night_animating:
		_sync_all_views(true)


func _open_archive_drawer(tab_key: String) -> void:
	var p := engine.get_player(viewed_player_id)
	var played_gb: Array = []
	played_gb.append_array(p.get("inPlayBlues", []))
	played_gb.append_array(p.get("inPlayGreens", []))
	var red_ev: Array = p.get("settledEvents", [])
	var act_id := _current_human_turn_player_id()
	if act_id.is_empty():
		act_id = viewed_player_id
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
	var res := engine.claim_milestone(pid, ms_id)
	if bool(res.get("ok", false)):
		Sfx.play_stamp()
		_consume_visual_events(right_rail.global_position + Vector2(170, 96))
		_sync_all_views(true)
	else:
		Sfx.play_error()


func _on_award_fund_requested(aw_id: String) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
	var res := engine.fund_award(pid, aw_id)
	if bool(res.get("ok", false)):
		Sfx.play_stamp()
		_consume_visual_events(right_rail.global_position + Vector2(170, 96))
		_sync_all_views(true)
	else:
		Sfx.play_error()


func _on_undo_pressed() -> void:
	if not engine.can_undo():
		Sfx.play_error()
		return
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	var res := engine.undo()
	if bool(res.get("ok", false)):
		engine.pop_visual_events()
		vfx.spawn_floating_text(Vector2(960, 108), "已回退上一步行动", GameDB.COL_TEAL_BRIGHT)
		_sync_all_views(false)


func _on_toggle_mute() -> void:
	Sfx.muted = not Sfx.muted
	var msg := "已静音" if Sfx.muted else "音效已开启"
	vfx.spawn_floating_text(Vector2(1720, 86), msg, GameDB.COL_TEAL_BRIGHT)
	top_bar.queue_redraw()


# ==================== AI 自动推进控制 ====================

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
			_sync_all_views(true)
		return

	if engine.get_active_player_id() == "p2":
		_ai_cooldown -= delta
		if _ai_cooldown > 0.0:
			return
		_ai_cooldown = 0.46
		var res := ai_bot.step_ai(engine, "p2")
		if bool(res.get("acted", false)):
			_consume_visual_events(Vector2(960, 220))
			if not _night_animating:
				_sync_all_views(true)


# ==================== 视觉事件消费与弧线筹码动画 ====================

func _consume_visual_events(origin_hint: Vector2 = Vector2(960, 420)) -> void:
	var evs := engine.pop_visual_events()
	if evs.is_empty():
		return

	var res_idx := 0
	for ev in evs:
		var etype := String(ev.get("type", ""))
		match etype:
			"res_delta":
				var pid := String(ev.get("player_id", "p1"))
				var rkey := String(ev.get("res", "stamina"))
				var d := int(ev.get("delta", 0))
				if pid == viewed_player_id and d != 0:
					var slot_pos := hud.get_res_slot_global_pos(rkey)
					var from_p := origin_hint if d > 0 else slot_pos
					var to_p := slot_pos if d > 0 else origin_hint
					var captured_key := rkey
					var arrive_cb := func() -> void:
						hud.pop_slot(captured_key)
					vfx.spawn_chip_flight(rkey, d, from_p, to_p, float(res_idx) * 0.05, arrive_cb)
					res_idx += 1

			"vital_delta":
				var pid2 := String(ev.get("player_id", "p1"))
				var vkey := String(ev.get("vital", "sanity"))
				var d2 := int(ev.get("delta", 0))
				if pid2 == viewed_player_id and d2 != 0:
					var v_pos := hud.get_vital_slot_global_pos(vkey)
					vfx.spawn_chip_flight(vkey, d2, origin_hint if d2 > 0 else v_pos, v_pos, float(res_idx) * 0.05)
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
				if not nid.is_empty():
					Sfx.play_map_unlock(ring_i)
					map_board.play_node_unlock_fx(nid)
					vfx.spawn_ripple(map_board.get_node_global_pos(nid), Color("#10B981"), 82.0, 0.45)

			"night_transition":
				var summary: Dictionary = ev.get("summary", {})
				if bool(summary.get("game_over", false)):
					continue
				var f_day := int(ev.get("from_day", 1))
				var t_day := int(ev.get("to_day", 2))
				var p1_sum: Dictionary = summary.get("players", {}).get("p1", {})
				var sub_line := "闲置机会恢复 +%d 理智 · 夜间产出 +%d 体力" % [
					int(p1_sum.get("sanity_recovered", 0)),
					int(p1_sum.get("stamina_gain", 0))
				]
				_night_animating = true
				prompt_tray.visible = false
				var mid_cb := func() -> void:
					_sync_board_and_hud_only()
					for rk: String in ["stamina", "psy", "trust", "opp", "clue", "hazard"]:
						var gain_k: String = "new_opp" if rk == "opp" else (rk + "_gain")
						var gv := int(p1_sum.get(gain_k, 0))
						if gv > 0:
							var sp := hud.get_res_slot_global_pos(rk)
							vfx.spawn_chip_flight(rk, gv, sp - Vector2(125, 0), sp, 0.04)
				var end_cb := func() -> void:
					_night_animating = false
					_sync_all_views(true)
				vfx.play_night_transition(f_day, t_day, sub_line, mid_cb, end_cb)


# ==================== 全视图状态同步 ====================

func _sync_board_and_hud_only(animate_deals: bool = false) -> void:
	var s: Dictionary = engine.state
	var mode := String(s.get("mode", "solo"))
	var is_multi := mode != "solo"
	var act_id := engine.get_active_player_id()

	if mode == "pvp" and (act_id == "p1" or act_id == "p2"):
		viewed_player_id = act_id

	var p_view := engine.get_player(viewed_player_id)
	var p_other := engine.get_player("p2" if viewed_player_id == "p1" else "p1")
	if p_view.is_empty():
		return

	# 同步八名角色局内专属领地微光与地图归属色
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

	var tracks: Dictionary = s.get("tracks", {})
	var can_clue := bool(engine.can_advance_route_with_clues(viewed_player_id).get("ok", false))
	var can_haz := bool(engine.can_advance_chaos_with_hazards(viewed_player_id).get("ok", false))
	var ms_list := engine.get_milestones_status(viewed_player_id)
	var aw_list := engine.get_awards_status(viewed_player_id)
	var std_list := engine.get_standard_actions_status(viewed_player_id)

	var can_std_scout := false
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
	var ph_label := "白昼行动"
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
		"can_undo": engine.can_undo(),
		"is_fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN,
		"scores": engine.compute_all_scores()
	})

	var can_visit_any := false
	var panels_st: Dictionary = s.get("autonomyPanels", {})
	for pan_id in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pan_id]
		var pst: Dictionary = panels_st.get(pan_id, {})
		var pinfo := engine.get_panel_action_info(viewed_player_id, String(pan_id))
		if bool(pinfo.get("can_visit", false)):
			can_visit_any = true
		var vis_by := "" if pst.get("visitedTodayBy", null) == null else String(pst["visitedTodayBy"])
		slot.update_state(
			pst.get("seats", []),
			int(pst.get("cursorIndex", 1)),
			vis_by,
			maxi(0, int(pinfo.get("effective_cursor", 0)) - int(pst.get("cursorIndex", 0))),
			true
		)
		slot.set_highlight("none")

	hud.update_hud(p_view, p_other, viewed_player_id, act_id, is_multi, {
		"psy_rate": engine.get_psy_rate(viewed_player_id),
		"trust_rate": engine.get_trust_rate(viewed_player_id),
		"autonomy_limit": engine.get_player_autonomy_limit(viewed_player_id),
		"tag_counts": engine.count_player_tags(viewed_player_id),
		"can_scout_clue": can_clue,
		"can_chaos_hazard": can_haz,
		"can_visit_any": can_visit_any
	})

	map_board.sync_board_state(
		s.get("mapNodeOwners", {}),
		int(tracks.get("route", 0)),
		int(tracks.get("authority", 0)),
		int(tracks.get("chaos", 0)),
		s.get("claimedChaosSteps", [])
	)
	var frontier_nodes := engine.get_legal_map_nodes(viewed_player_id, false)
	map_board.set_frontier_nodes(frontier_nodes, ph == "day_action" and (can_clue or can_std_scout))

	var skills := engine.get_activatable_skills(viewed_player_id)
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
		var can_red := bool(red_info.get("ok", false))
		blue_entries.append({
			"id": cid,
			"name": String(cdef.get("name", cid)),
			"tags": cdef.get("tags", []),
			"action_text": String(ui_t.get("blueActionText", "")),
			"passive_text": String(ui_t.get("passiveText", "")),
			"tokens": toks,
			"token_name": String(cdef.get("tokenName", "标记")),
			"can_act": bool(sk_info.get("ok", sk_info.get("can_activate", false))),
			"used_today": used_blues.has(cid),
			"can_redeem": can_red
		})
	blue_dock.sync_dock(blue_entries)

	var can_pass_now := ph == "day_action" and engine.get_pending_prompt() == null and act_id == viewed_player_id and not bool(p_view.get("passedToday", false))
	if mode == "vs_ai" and viewed_player_id == "p2":
		can_pass_now = false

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
		"madness": int(p_view.get("sanity", 70)) <= 0,
		"batch_discard_active": _batch_discard_mode
	})

	var hand_models: Array = []
	for cid_h in p_view.get("hand", []):
		var cs := String(cid_h)
		var cdata: Dictionary = GameDB.cards_by_id.get(cs, {})
		if cdata.is_empty():
			continue
		var p_chk := engine.can_play_card(viewed_player_id, cs)
		hand_models.append({
			"card": cdata,
			"state": {
				"playable": bool(p_chk.get("ok", false)) and not (mode == "vs_ai" and viewed_player_id == "p2"),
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

		if ph == "setup_select":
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
			var sum_str := "已留下：记忆 %d 张 · 特质 %d 项 · 身份 %d 名" % [
				(actor_p.get("draftedCards", []) as Array).size(),
				(actor_p.get("draftedTalents", []) as Array).size(),
				(actor_p.get("draftedRoles", []) as Array).size()
			]
			setup_view.show_draft_step(ph, p_name, kind, pack_objs, sum_str)
		_update_hand_input_gate()
		return

	setup_view.visible = false
	hand_fan.visible = true

	# 2. 终局电影感帷幕转场与三页式复盘展开
	if ph == "game_over":
		_exit_batch_discard_mode()
		prompt_tray.visible = false
		map_hint_bar.visible = false
		var p1_roles: Array = engine.get_player("p1").get("roleIds", ["R01"])
		var escaped_ok := bool(engine.state.get("escapeSucceeded", false))
		var result_payload := {
			"mode": String(engine.state.get("mode", "solo")),
			"escaped": escaped_ok,
			"day": int(engine.state.get("day", 1)),
			"tracks": engine.state.get("tracks", {}),
			"primary_role_id": String(p1_roles[0]) if not p1_roles.is_empty() else "R01"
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

	# 3. 待决子步骤
	var pr: Variant = engine.get_pending_prompt()
	if pr != null and typeof(pr) == TYPE_DICTIONARY:
		var pr_dict: Dictionary = pr
		var pr_pid := String(pr_dict.get("player_id", pr_dict.get("playerId", "p1")))
		if String(engine.state.get("mode", "solo")) == "vs_ai" and pr_pid == "p2":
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
			_show_map_hint("【%s】点击医院平面图上的发光房间点亮" % src_lbl, false)
			_update_hand_input_gate()
			return

		if p_kind == "free_relation":
			for v_pan in pr_dict.get("valid_panel_ids", []):
				if mat_slots.has(String(v_pan)):
					(mat_slots[String(v_pan)] as AutonomyMatSlot).set_highlight("selectable")

		map_hint_bar.visible = false
		prompt_tray.open_prompt(pr_dict, engine.get_player(pr_pid))
		_update_hand_input_gate()
		return

	# 4. 晨间轮抽与晨间买牌
	if ph == "morning_draft":
		map_hint_bar.visible = false
		var m_actor := _get_human_morning_actor_id()
		var mp := engine.get_player(m_actor)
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


# ==================== v2.1 实机 GPU 高清全场景审片巡检管线（14 幕全覆盖） ====================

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

	# 01. 主视觉标题界面首屏（零解释废话 + 去墨绿纯石墨暗角 + 窗口模式开关）
	await _save_shot(out_dir, "01_title_root.png")

	# 02. 二级入局模式选择页（平实日常语言：单人模式 / 人机对战 / 双人同屏）
	deck_box_view._stage = "mode_select"
	deck_box_view._stage_blend = 1.0
	deck_box_view.queue_redraw()
	await _save_shot(out_dir, "02_title_modes.png")

	# 03. 开局苏醒选配第 1 步：4 名角色独立故事涂装立绘卡（R01 单小林 / R02 单小伊 / R03 单小喵 / R06 小丑面具）
	var s1_chaps := deck_box_view.get_selected_chapter_keys()
	viewed_player_id = "p1"
	_exit_batch_discard_mode()
	_clear_selection_and_targeting()
	_endgame_transitioning = false
	engine.start_new_match("solo", s1_chaps, false, 20260520)
	engine.pop_visual_events()
	vfx.clear_transient_fx()
	deck_box_view.visible = false
	endgame_view.visible = false
	var p1_setup: Dictionary = (engine.state["players"] as Array)[0]
	var tour_roles := ["R02", "R01", "R03", "R06"]
	var tour_talents := ["T01", "T02", "T03", "T04"]
	var tour_cards := ["C03", "C13", "C08", "C24", "C96", "C54", "C15", "C33", "C89", "C52"]
	p1_setup["draftedRoles"] = tour_roles.duplicate()
	p1_setup["initialDealtRoles"] = tour_roles.duplicate()
	p1_setup["draftedTalents"] = tour_talents.duplicate()
	p1_setup["initialDealtTalents"] = tour_talents.duplicate()
	p1_setup["draftedCards"] = tour_cards.duplicate()
	var p1_sel: Dictionary = p1_setup["setupSelection"]
	p1_sel["roleIds"] = ["R02"]
	p1_sel["roleId"] = "R02"
	p1_sel["talentIds"] = ["T01", "T02"]
	_sync_all_views(false)
	_on_setup_loadout_changed(["R02"], ["T01", "T02"], [])
	await _wait_frames(10)
	await _save_shot(out_dir, "03_setup_roles_livery.png")

	# 04. 开局选配第 3 步：10 张初始候选记忆卡（绿 / 蓝 / 红高区分度廓形 + 绿勾/红叹号实时条件校验）
	setup_view.selected_cards = ["C03", "C13", "C08"]
	_on_setup_loadout_changed(["R02"], ["T01", "T02"], setup_view.selected_cards)
	setup_view.set_select_step(3)
	await _wait_frames(10)
	await _save_shot(out_dir, "04_setup_starting_hand.png")

	# 进入第 1 天牌桌（以 R02 52号·单小伊 专属涂装演示）
	_on_setup_loadout_confirmed(["R02"], ["T01", "T02"], ["C03", "C13"])
	await _wait_frames(5)
	var guard_pr := 0
	while engine.get_pending_prompt() != null and guard_pr < 16:
		guard_pr += 1
		var r_pr := ai_bot.step_ai(engine, "p1")
		if not bool(r_pr.get("acted", false)):
			break
	engine.pop_visual_events()
	setup_view.visible = false

	var p_mut: Dictionary = (engine.state["players"] as Array)[0]
	p_mut["sanity"] = 86
	p_mut["bond"] = 62
	p_mut["expValue"] = 38
	p_mut["resources"]["stamina"] = 14
	p_mut["resources"]["psy"] = 12
	p_mut["resources"]["trust"] = 5
	p_mut["resources"]["opp"] = 2
	p_mut["resources"]["clue"] = 4
	p_mut["resources"]["hazard"] = 5
	p_mut["inPlayGreens"] = ["C03", "C11", "C19"]
	p_mut["settledEvents"] = ["C08", "C15"]

	# 装配 8 张不同领域常驻蓝牌（重现用户反馈的 8 蓝牌场景：储物柜 C89、熟面孔 C13、玛茵之脑 C103、隔壁星光 C95、调光笔 C54、记事本 C36、做白日梦 C86、冲向阳光 C51）
	p_mut["inPlayBlues"] = ["C89", "C13", "C103", "C95", "C54", "C36", "C86", "C51"]
	p_mut["cardTokens"]["C54"] = 2
	p_mut["cardTokens"]["C36"] = 1

	# 装配包含绿牌、蓝牌、红牌，且同时包含「条件已满足（绿勾）」与「条件未满足（红叹号）」的真实对照手牌
	p_mut["hand"] = ["C30", "C41", "C52", "C91", "C08", "C100"]
	(engine.state["mapNodeOwners"] as Dictionary)["o_nw"] = "p1"
	(engine.state["mapNodeOwners"] as Dictionary)["m_nw"] = "p1"
	(engine.state["mapNodeOwners"] as Dictionary)["o_sw"] = "p1"
	engine.state["tracks"]["route"] = 3
	engine.state["tracks"]["authority"] = 3
	engine.state["tracks"]["chaos"] = 4
	engine.state["claimedChaosSteps"] = [3]
	(engine.state["autonomyPanels"]["nurse"]["seats"] as Array).append("p1")
	(engine.state["autonomyPanels"]["yangdai"]["seats"] as Array).append("p1")
	vfx.clear_transient_fx()
	_sync_all_views(false)
	await _wait_frames(24)

	# 05. 日间完整牌桌全景（R02 单小伊专属涂装 HUD + 三态地图 + 8 张蓝牌零重叠分页 + 绿/蓝/红手牌与绿勾/红叹号同屏对比）
	await _save_shot(out_dir, "05_tabletop_day_R02.png")

	# 06. 悬停并点选带金色八边形【信任】标志的手牌《回家》（C52），实拍双向抵扣共鸣 + 混合支付调节条 + 侧置台词气泡 + 零遮挡蓝牌台
	var hover_cid := "C52"
	hand_fan.set_hovered_card_by_id(hover_cid)
	_on_hand_card_hovered(hover_cid)
	_on_hand_card_clicked(hover_cid, hand_fan.get_card_global_pos(hover_cid))
	var c52_node := hand_fan.get_card_node(hover_cid)
	if c52_node != null:
		c52_node._show_quote = true
		c52_node.queue_redraw()
	await _wait_frames(22)
	await _save_shot(out_dir, "06_card_hover_offset_resonance.png")

	# 07. 蓝牌常驻台「全部 8 张」展开抽屉态
	if c52_node != null:
		c52_node._show_quote = false
	hand_fan.set_hovered_card_by_id("")
	_on_hand_card_hovered("")
	_clear_selection_and_targeting()
	blue_dock._open_drawer()
	await _wait_frames(10)
	await _save_shot(out_dir, "07_blue_dock_drawer_8cards.png")
	blue_dock._close_drawer()

	# 08. 话事人弹窗：清晰支持「花 1 机会交谈 / 花 8 体力交谈 / 花 3 信任交谈」与「已建立常驻关系」状态
	var yang_slot: AutonomyMatSlot = mat_slots["yangdai"]
	_on_autonomy_mat_clicked("yangdai", Rect2(yang_slot.global_position, yang_slot.size))
	await _wait_frames(8)
	await _save_shot(out_dir, "08_autonomy_stamina_talk.png")
	autonomy_popover.visible = false
	for mk_reset in mat_slots.keys():
		(mat_slots[mk_reset] as AutonomyMatSlot).set_highlight("none")

	# 09. 22 张超多手牌扇面避让 + 平复思绪可取消批量多选舍弃模式（顶部醒目已选角标）
	var big_hand: Array = ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08", "C09", "C10", "C11", "C12", "C14", "C15", "C16", "C17", "C18", "C19", "C20", "C21", "C22", "C23"]
	p_mut["hand"] = big_hand
	_sync_all_views(false)
	_enter_batch_discard_mode()
	_batch_discard_ids = ["C03", "C06", "C09", "C12", "C16"]
	_sync_batch_discard_ui()
	hand_fan.set_hovered_card_by_id("C09")
	await _wait_frames(22)
	await _save_shot(out_dir, "09_hand_22cards_batch_discard.png")
	hand_fan.set_hovered_card_by_id("")
	_exit_batch_discard_mode()

	# 恢复清爽 6 张手牌用于抽屉与引导演示
	p_mut["hand"] = ["C30", "C41", "C52", "C91", "C08", "C100"]
	engine.state["discardPile"] = ["C24", "C25", "C27", "C28"]
	_sync_all_views(false)
	await _wait_frames(6)

	# 10. 档案抽屉：个人事件红卡与公共遗忘堆彻底分离（与桌面遗忘 4 完全同步）
	_open_archive_drawer("played_red")
	await _wait_frames(8)
	await _save_shot(out_dir, "10_archive_personal_red_cards.png")
	archive_drawer.visible = false

	# 11. 可选三步聚光灯新手引导
	tutorial_overlay.open_tutorial(true)
	tutorial_overlay.step_index = 1
	tutorial_overlay.queue_redraw()
	await _wait_frames(8)
	await _save_shot(out_dir, "11_tutorial_spotlight.png")
	tutorial_overlay.visible = false

	# 12~14. 电影感终局结算破晓主视觉 + 三页式本局深度复盘画廊（100% 自洽 S 级通关状态）
	p_mut["expValue"] = 58
	p_mut["sanity"] = 88
	p_mut["bond"] = 86
	p_mut["bonusTags"] = ["outside", "item", "truth"]
	var full_lit_rooms := ["o_nw", "o_n", "o_ne", "o_sw", "o_s", "o_se", "m_nw", "m_n", "m_ne", "m_sw", "c_n", "c_s"]
	(engine.state["mapNodeOwners"] as Dictionary).clear()
	for rn in full_lit_rooms:
		(engine.state["mapNodeOwners"] as Dictionary)[rn] = "p1"
	engine.state["day"] = 9
	engine.state["phase"] = "game_over"
	engine.state["escapeSucceeded"] = true
	engine.state["tracks"] = {"route": 12, "authority": 7, "chaos": 9}
	engine.state["claimedChaosSteps"] = [3, 6, 8]
	engine.state["claimedMilestones"] = [
		{"milestoneId": "ms_route", "playerId": "p1"},
		{"milestoneId": "ms_cards", "playerId": "p1"},
		{"milestoneId": "ms_bond", "playerId": "p1"}
	]
	engine.state["fundedAwards"] = [
		{"awardId": "aw_bond", "fundedByPlayerId": "p1"},
		{"awardId": "aw_sanity", "fundedByPlayerId": "p1"},
		{"awardId": "aw_items", "fundedByPlayerId": "p1"}
	]
	engine.state["logs"] = [
		"第 1 天开始，单小伊在东侧病房苏醒并留存 3 段初始记忆",
		"单小伊打出【储物柜】，建立病房内随身器物储藏点",
		"第 2 天单小伊与【杨代】建立常驻关系，获得稳定信任渠道",
		"单小伊点亮房间【配餐走廊】与【观察甬道】，推进外环路线",
		"第 3 天单小伊打出【调光笔】并累积涂鸦标记，理智回升至 80",
		"单小伊推进混乱至 3/9，获得首达体力补给",
		"第 4 天单小伊推进权限至 3/7，解锁圣心医院中环门禁",
		"单小伊点亮房间【心感评估厅】与【档案阅览室】，实验价值稳步上升",
		"第 5 天单小伊花 8 点体力宣告里程碑【摸清外围】与【筹码齐备】",
		"单小伊打出【隔壁星光】，隔墙羁绊提升至 65",
		"第 6 天单小伊资助终局奖项【生死相托】与【精神砥柱】",
		"第 7 天单小伊推进权限至 5/7，无损突入【玛茵之脑机房】",
		"第 8 天单小伊打出【冲向阳光】，羁绊升至 86 并宣告里程碑【隔墙交心】",
		"第 9 天单小伊点亮【地底升降闸门】，路线推进至 12/12",
		"第 9 天入夜，路线、权限、混乱三轨全部推满，成功逃离圣心医院"
	]
	var real_end_sc := engine.compute_all_scores()
	var s_final_vp := int(real_end_sc[0].get("total_vp", 100)) if not real_end_sc.is_empty() else 100
	engine.state["dailySnapshots"] = [
		{"day": 1, "players": {"p1": {"karma": 24, "sanity": 76, "bond": 28}}},
		{"day": 2, "players": {"p1": {"karma": 34, "sanity": 72, "bond": 35}}},
		{"day": 3, "players": {"p1": {"karma": 45, "sanity": 80, "bond": 44}}},
		{"day": 4, "players": {"p1": {"karma": 56, "sanity": 78, "bond": 52}}},
		{"day": 5, "players": {"p1": {"karma": 68, "sanity": 82, "bond": 65}}},
		{"day": 6, "players": {"p1": {"karma": 79, "sanity": 84, "bond": 73}}},
		{"day": 7, "players": {"p1": {"karma": 89, "sanity": 85, "bond": 79}}},
		{"day": 8, "players": {"p1": {"karma": maxi(94, s_final_vp - 7), "sanity": 86, "bond": 84}}},
		{"day": 9, "players": {"p1": {"karma": s_final_vp, "sanity": 88, "bond": 86}}}
	]
	engine.state["keyMoments"] = [
		{"day": 2, "text": "与杨代建立常驻信任关系，打通话事人情报网"},
		{"day": 4, "text": "权限升至 3 级，无损踏入圣心医院中环区域"},
		{"day": 5, "text": "连夺两项里程碑并开启终局奖项资助"},
		{"day": 7, "text": "权限突破 5 级深入玛茵之脑机房"},
		{"day": 9, "text": "三轨全满冲破白屋封锁，迎着破晓逃离圣心医院"}
	]
	engine.state["playerStats"]["p1"] = {
		"actionsTaken": 36,
		"staminaSpent": 182,
		"autonomyVisits": 12,
		"relationsBuilt": 4
	}
	_sync_all_views(false)
	endgame_view._entrance_prog = 1.0
	endgame_view._stamp_scale = 1.0
	endgame_view._stamp_alpha = 1.0
	endgame_view.queue_redraw()
	await _wait_frames(10)
	await _save_shot(out_dir, "12_endgame_recap_overview.png")

	endgame_view.active_tab = "deck"
	endgame_view._rebuild_sub_views()
	endgame_view.queue_redraw()
	await _wait_frames(10)
	await _save_shot(out_dir, "13_endgame_recap_deck.png")

	endgame_view.active_tab = "map_logs"
	endgame_view._rebuild_sub_views()
	endgame_view.queue_redraw()
	await _wait_frames(10)
	await _save_shot(out_dir, "14_endgame_recap_map_logs.png")

	get_tree().quit(0)
