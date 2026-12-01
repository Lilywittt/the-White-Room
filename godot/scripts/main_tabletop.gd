extends Control

## 《白屋 · 逃离圣心医院》Godot 4 v2.0 实体卡牌牌桌总控场脚本
## 严格对称留白构图：移除四角冗余监控框，打通真实原画立绘、实体卡牌双层图标排版、拖牌上桌光环与物理飞行落桌表现

const TraysLib := preload("res://scripts/ui/board/tabletop_trays.gd")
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
var autonomy_popover: Control
var prompt_tray: Control
var archive_drawer: Control
var setup_view: SetupDraftView
var deck_box_view: DeckBoxView
var endgame_view: EndgameView
var codex_overlay: CodexOverlay
var quick_guide: QuickGuideOverlay
var vfx: VfxDirector

var viewed_player_id: String = "p1"
var hovered_hand_card_id: String = ""
var selected_hand_card_id: String = ""
var selected_card_target_mode: String = "none"
var current_payment_plan: Dictionary = {}

var _board_pick_mode: String = "none" # "none" | "prompt_map" | "clue_scout" | "card_target"
var _dragging_chip_res: String = ""
var _targeting_card_id: String = ""
var _targeting_anchor_pos: Vector2 = Vector2.ZERO
var _targeting_mode: String = "none"

var _night_animating: bool = false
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

	_build_scene_hierarchy()
	_connect_all_signals()
	_sync_all_views(false)

	var capture_dir := _find_capture_arg()
	if not capture_dir.is_empty():
		call_deferred("_run_screenshot_capture_tour", capture_dir)


func _find_capture_arg() -> String:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for i in range(all_args.size()):
		if all_args[i] == "--capture-screenshots" and i + 1 < all_args.size():
			return String(all_args[i + 1])
	return ""


func _build_scene_hierarchy() -> void:
	# 1. 浅冷冰蓝建筑坐标台面与昼夜灯光 Shader 背景
	bg_rect = ColorRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = TabletopShader
	bg_mat.set_shader_parameter("night_blend", 0.0)
	bg_mat.set_shader_parameter("chaos_pulse", 0.0)
	bg_rect.material = bg_mat
	add_child(bg_rect)

	# 2. 对称留白牌桌主层（1920 × 1080 严格中轴对称网格）
	table_root = Control.new()
	table_root.position = Vector2.ZERO
	table_root.size = Vector2(1920, 1080)
	table_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(table_root)

	top_bar = TopTracksBar.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1920, 62)
	top_bar.z_index = 50
	table_root.add_child(top_bar)

	# 左侧病患监护舱（18..362，底部 800 以下完全留白）
	hud = PlayerMonitorHud.new()
	hud.position = Vector2(18, 76)
	hud.size = Vector2(344, 724)
	table_root.add_child(hud)

	# 左侧 4 块话事人卡槽（390..576）
	for i in range(LEFT_PANEL_IDS.size()):
		var pid := LEFT_PANEL_IDS[i]
		var slot := AutonomyMatSlot.new()
		slot.position = Vector2(390, 80 + float(i) * 108.0)
		slot.size = Vector2(186, 96)
		table_root.add_child(slot)
		slot.setup_panel(pid)
		mat_slots[pid] = slot

	# 正中央三环圣心医院平面图（592..1328，中轴线精确 = 960）
	map_board = HospitalMapBoard.new()
	map_board.position = Vector2(592, 76)
	map_board.size = Vector2(736, 492)
	table_root.add_child(map_board)

	# 右侧 3 块话事人与特殊地点卡槽（1344..1530）
	for i in range(RIGHT_PANEL_IDS.size()):
		var pid2 := RIGHT_PANEL_IDS[i]
		var slot2 := AutonomyMatSlot.new()
		slot2.position = Vector2(1344, 80 + float(i) * 108.0)
		slot2.size = Vector2(186, 96)
		table_root.add_child(slot2)
		slot2.setup_panel(pid2)
		mat_slots[pid2] = slot2

	# 中央在场常驻蓝牌停驻台（390..1530，中轴线 = 960）
	blue_dock = BlueTableauDock.new()
	blue_dock.position = Vector2(390, 574)
	blue_dock.size = Vector2(1140, 122)
	table_root.add_child(blue_dock)

	# 右侧公共标准行动与牌叠操控舱（1558..1902，与左侧 HUD 镜像对称）
	right_rail = RightTacticalRail.new()
	right_rail.position = Vector2(1558, 76)
	right_rail.size = Vector2(344, 724)
	table_root.add_child(right_rail)

	# 底部圆弧弹簧扇形实体手牌（390..1530，中轴线 = 960）
	hand_fan = HandFan.new()
	hand_fan.position = Vector2(390, 762)
	hand_fan.size = Vector2(1140, 318)
	hand_fan.z_index = 40
	table_root.add_child(hand_fan)

	# 地图点选非遮挡圆角提示条
	map_hint_bar = Control.new()
	map_hint_bar.position = Vector2(710, 526)
	map_hint_bar.size = Vector2(500, 36)
	map_hint_bar.z_index = 95
	map_hint_bar.visible = false
	map_hint_bar.draw.connect(_draw_map_hint_bar)
	map_hint_bar.gui_input.connect(_on_map_hint_input)
	table_root.add_child(map_hint_bar)

	# 3. 浮层、瞄准箭头、特效导演与全屏视图层
	setup_view = SetupDraftView.new()
	setup_view.position = Vector2(380, 74)
	setup_view.size = Vector2(1522, 990)
	setup_view.z_index = 110
	setup_view.visible = false
	add_child(setup_view)

	prompt_tray = TraysLib.ClinicalPromptTray.new()
	add_child(prompt_tray)

	payment_bar = TraysLib.FloatingPaymentBar.new()
	payment_bar.z_index = 152
	add_child(payment_bar)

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


func _connect_all_signals() -> void:
	deck_box_view.start_match_requested.connect(_on_start_match_requested)
	deck_box_view.open_codex_requested.connect(func(): codex_overlay.open_codex())
	deck_box_view.open_guide_requested.connect(func(): quick_guide.open_guide())

	setup_view.draft_card_picked.connect(_on_setup_draft_picked)
	setup_view.loadout_changed.connect(_on_setup_loadout_changed)
	setup_view.loadout_confirmed.connect(_on_setup_loadout_confirmed)
	setup_view.peek_board_toggled.connect(func(_p: bool): _sync_all_views(false))

	top_bar.quick_scout_route_pressed.connect(_on_quick_clue_scout_pressed)
	top_bar.quick_advance_chaos_pressed.connect(_on_quick_hazard_chaos_pressed)
	top_bar.open_milestones_pressed.connect(func(): _open_archive_drawer("milestones"))
	top_bar.open_played_pile_pressed.connect(func(): _open_archive_drawer("played"))
	top_bar.open_guide_pressed.connect(func(): quick_guide.open_guide())
	top_bar.undo_pressed.connect(_on_undo_pressed)
	top_bar.toggle_mute_pressed.connect(_on_toggle_mute)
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

	for pid in mat_slots.keys():
		var slot: AutonomyMatSlot = mat_slots[pid]
		slot.mat_clicked.connect(_on_autonomy_mat_clicked)

	autonomy_popover.visit_requested.connect(_on_autonomy_visit_requested)
	autonomy_popover.build_seat_requested.connect(_on_autonomy_build_seat_requested)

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

	prompt_tray.morning_draft_submitted.connect(_on_morning_draft_submitted)
	prompt_tray.morning_buy_submitted.connect(_on_morning_buy_submitted)
	prompt_tray.prompt_resolved.connect(_on_prompt_resolved)

	archive_drawer.milestone_claim_requested.connect(_on_milestone_claim_requested)
	archive_drawer.award_fund_requested.connect(_on_award_fund_requested)

	endgame_view.play_again_requested.connect(func():
		_on_start_match_requested(
			String(_last_match_config["mode"]),
			_last_match_config["chapters"],
			bool(_last_match_config["dual"])
		)
	)
	endgame_view.back_to_box_requested.connect(_on_back_to_box)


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
		or autonomy_popover.visible
	)
	hand_fan.input_enabled = not modal_blocking


func _process(delta: float) -> void:
	_update_hand_input_gate()
	if right_rail != null and hand_fan != null:
		var srect := right_rail.get_shred_global_rect()
		hand_fan.set_shred_rect(srect)
		var mpos := get_global_mouse_position()
		right_rail.set_shred_hovered(hand_fan.input_enabled and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and srect.has_point(mpos))

	if _night_animating:
		return

	if String(engine.state.get("mode", "solo")) == "vs_ai":
		_step_ai_if_needed(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _board_pick_mode == "clue_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			Sfx.play_button()
			_clear_selection_and_targeting()
			_sync_all_views(false)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if quick_guide.visible:
			quick_guide.visible = false
		elif codex_overlay.visible:
			codex_overlay.visible = false
		elif archive_drawer.visible:
			archive_drawer.visible = false
		elif autonomy_popover.visible:
			autonomy_popover.visible = false
		elif _board_pick_mode == "clue_scout" or _board_pick_mode == "card_target" or payment_bar.visible:
			_clear_selection_and_targeting()
			_sync_all_views(false)


# ==================== 开局与选配交互 ====================

func _on_start_match_requested(mode: String, selected_chapters: Array, dual_role: bool) -> void:
	_last_match_config = {
		"mode": mode,
		"chapters": selected_chapters.duplicate(),
		"dual": dual_role
	}
	viewed_player_id = "p1"
	_clear_selection_and_targeting()
	engine.start_new_match(mode, selected_chapters, dual_role)
	engine.pop_visual_events()
	vfx.clear_transient_fx()
	deck_box_view.visible = false
	endgame_view.visible = false
	_sync_all_views(false)


func _on_back_to_box() -> void:
	Sfx.play_button()
	_clear_selection_and_targeting()
	endgame_view.visible = false
	setup_view.visible = false
	prompt_tray.visible = false
	archive_drawer.visible = false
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


# ==================== 手牌、拖牌上桌光环、瞄准箭头与混合支付交互 ====================

func _current_human_turn_player_id() -> String:
	var act := engine.get_active_player_id()
	if String(engine.state.get("mode", "solo")) == "vs_ai" and act == "p2":
		return ""
	return act


func _on_hand_card_hovered(card_id: String) -> void:
	hovered_hand_card_id = card_id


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
			cost_txt = "实付 %d 体力" % int(ap.get("stamina", chk.get("effective_cost", 0)))
		else:
			cost_txt = String(chk.get("reason", "条件未满足"))
	vfx.set_drag_drop_zone(true, cname, cost_txt, in_play_zone, in_shred_zone)


func _on_hand_card_clicked(card_id: String, card_global_pos: Vector2) -> void:
	var pid := _current_human_turn_player_id()
	if pid.is_empty() or engine.get_phase() != "day_action" or engine.get_pending_prompt() != null:
		Sfx.play_error()
		return

	var chk := engine.can_play_card(pid, card_id)
	if not bool(chk.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(card_global_pos + Vector2(0, -40), String(chk.get("reason", "当前不可打出")), GameDB.COL_HAZARD)
		return

	# 零摩擦双击/二次点击直出：已抬起选中的非选点牌再次点击立即打出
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
	var res := engine.perform_standard_action(pid, "discard_card", card_id)
	if not bool(res.get("ok", false)):
		Sfx.play_error()
		vfx.spawn_floating_text(right_rail.get_shred_global_rect().get_center(), String(res.get("reason", "无法回收")), GameDB.COL_HAZARD)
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
		dest_pos = Vector2(960, 420)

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


# ==================== 地图、资源筹码拖拽、话事人与标准行动 ====================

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
		"opp", "trust":
			var pid := _current_human_turn_player_id()
			if not pid.is_empty():
				vfx.spawn_floating_text(global_pos, "可拖拽此槽或点击话事人面板外出", GameDB.COL_TEAL_BRIGHT)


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
	elif res_key == "opp" or res_key == "trust":
		_dragging_chip_res = res_key
		for pan_id in mat_slots.keys():
			var info := engine.get_panel_action_info(pid, String(pan_id))
			var ok := bool(info.get("can_visit_opp", false)) if res_key == "opp" else (bool(info.get("can_visit_trust", false)) or bool(info.get("can_build_seat", false)))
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
	elif _dragging_chip_res == "opp" or _dragging_chip_res == "trust":
		var hit_pid := _find_mat_at_pos(global_pos)
		if not hit_pid.is_empty():
			var slot: AutonomyMatSlot = mat_slots[hit_pid]
			var pdef: Dictionary = GameDB.panels_by_id.get(hit_pid, {})
			bezier_arrow.show_arrow(origin, slot.get_center_global_pos(), true, String(pdef.get("name", hit_pid)))
		else:
			bezier_arrow.show_arrow(origin, global_pos, false, "拖至话事人或地点面板")
	elif _dragging_chip_res == "hazard":
		bezier_arrow.show_arrow(origin, top_bar.get_track_global_pos("chaos"), true, "引爆 4 隐患 → 混乱 +1 · 价值 +1")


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
	elif rk == "opp" or rk == "trust":
		var hit_pan := _find_mat_at_pos(global_pos)
		if not hit_pan.is_empty():
			var info := engine.get_panel_action_info(pid, hit_pan)
			if rk == "opp" and bool(info.get("can_visit_opp", false)):
				_on_autonomy_visit_requested(hit_pan, "opp")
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
		vfx.spawn_floating_text(origin, String(res.get("reason", "无法访问")), GameDB.COL_HAZARD)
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
	var pid := _current_human_turn_player_id()
	if pid.is_empty():
		Sfx.play_error()
		return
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
	var played: Array = []
	played.append_array(p.get("inPlayBlues", []))
	played.append_array(p.get("inPlayGreens", []))
	played.append_array(p.get("settledEvents", []))
	var act_id := _current_human_turn_player_id()
	if act_id.is_empty():
		act_id = viewed_player_id
	archive_drawer.open_drawer(
		tab_key,
		engine.get_milestones_status(act_id),
		engine.get_awards_status(act_id),
		played,
		engine.state.get("discardPile", []),
		engine.state.get("logs", [])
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
	_clear_selection_and_targeting()
	var res := engine.undo()
	if bool(res.get("ok", false)):
		engine.pop_visual_events()
		vfx.spawn_floating_text(Vector2(960, 108), "已回退上一步行动", GameDB.COL_TEAL_BRIGHT)
		_sync_all_views(false)


func _on_toggle_mute() -> void:
	Sfx.muted = not Sfx.muted
	var msg := "已静音" if Sfx.muted else "声音已开启"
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
					vfx.spawn_ripple(map_board.get_node_global_pos(nid), Color("#2dd4bf"), 82.0, 0.45)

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

func _sync_board_and_hud_only() -> void:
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

	var tracks: Dictionary = s.get("tracks", {})
	var can_clue := bool(engine.can_advance_route_with_clues(viewed_player_id).get("ok", false))
	var can_haz := bool(engine.can_advance_chaos_with_hazards(viewed_player_id).get("ok", false))
	var ms_list := engine.get_milestones_status(viewed_player_id)
	var aw_list := engine.get_awards_status(viewed_player_id)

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
	match ph:
		"setup_draft_hand_1", "setup_draft_hand_2", "setup_draft_talent", "setup_draft_role":
			ph_label = "记忆回溯"
		"setup_select":
			ph_label = "苏醒前夕"
		"morning_draft":
			ph_label = "清晨传阅"
		"morning_buy":
			ph_label = "清晨查房"
		"day_action":
			ph_label = "%s" % String(engine.get_player(act_id).get("name", "病患"))
		"game_over":
			ph_label = "病历归档"

	var step_txt := ""
	if ph == "day_action":
		var act_p := engine.get_player(act_id)
		var rem_acts := maxi(0, 2 - int(act_p.get("actionsTakenThisTurn", 0)))
		step_txt = "本轮还可行动 %d 次" % rem_acts

	top_bar.sync_bar({
		"day": int(s.get("day", 1)),
		"max_days": int(GameDB.balance.get("soloMaxDays", 10)),
		"mode": mode,
		"phase_label": ph_label,
		"action_step_text": step_txt,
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
		"std_actions": engine.get_standard_actions_status(viewed_player_id),
		"deck_count": (s.get("drawPile", s.get("deck", [])) as Array).size(),
		"discard_count": (s.get("discardPile", []) as Array).size(),
		"event_count": (p_view.get("settledEvents", []) as Array).size(),
		"can_pass": can_pass_now,
		"actions_taken_in_turn": int(p_view.get("actionsTakenThisTurn", 0)),
		"unused_opp": int(p_view.get("resources", {}).get("opp", 0)),
		"madness": int(p_view.get("sanity", 70)) <= 0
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
				"effective_cost": int(p_chk.get("effective_cost", cdata.get("cost", 0))),
				"reason": String(p_chk.get("reason", "")),
				"target_mode": String(p_chk.get("target_mode", "none")),
				"selected": cs == selected_hand_card_id
			}
		})
	hand_fan.set_hand(hand_models)


func _sync_all_views(_animate_deals: bool = false) -> void:
	var ph := engine.get_phase()
	if ph == "deck_box":
		deck_box_view.visible = true
		setup_view.visible = false
		prompt_tray.visible = false
		endgame_view.visible = false
		_update_hand_input_gate()
		return

	deck_box_view.visible = false
	_sync_board_and_hud_only()

	# 1. 开局轮抽与选配阶段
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

	# 2. 终局阶段
	if ph == "game_over":
		prompt_tray.visible = false
		map_hint_bar.visible = false
		var p1_roles: Array = engine.get_player("p1").get("roleIds", ["R01"])
		endgame_view.show_results({
			"mode": String(engine.state.get("mode", "solo")),
			"escaped": bool(engine.state.get("escapeSucceeded", false)),
			"day": int(engine.state.get("day", 1)),
			"tracks": engine.state.get("tracks", {}),
			"primary_role_id": String(p1_roles[0]) if not p1_roles.is_empty() else "R01"
		}, engine.compute_all_scores())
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
			_show_map_hint("【%s】请点击医院平面图上的发光房间点亮" % src_lbl, false)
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


# ==================== 地图点选提示条绘制 ====================

func _show_map_hint(txt: String, allow_cancel: bool) -> void:
	_hint_title = txt
	_hint_cancelable = allow_cancel
	map_hint_bar.visible = true
	map_hint_bar.queue_redraw()


func _draw_map_hint_bar() -> void:
	var w := map_hint_bar.size.x
	var h := map_hint_bar.size.y
	GameDB.draw_pill(map_hint_bar, Rect2(0, 0, w, h), Color(0.05, 0.12, 0.17, 0.96), Color("#2dd4bf"), 2, 18)
	map_hint_bar.draw_string(GameDB.font_bold, Vector2(18, 23), _hint_title, HORIZONTAL_ALIGNMENT_LEFT, w - (88.0 if _hint_cancelable else 28.0), 12, Color("#5eead4"))
	if _hint_cancelable:
		_hint_cancel_rect = Rect2(w - 72, 5, 62, 26)
		GameDB.draw_pill(map_hint_bar, _hint_cancel_rect, Color("#243b4a"), Color("#475569"), 1, 13)
		map_hint_bar.draw_string(GameDB.font_bold, Vector2(_hint_cancel_rect.position.x, 22), "取消", HORIZONTAL_ALIGNMENT_CENTER, 62, 11, Color("#ffffff"))
	else:
		_hint_cancel_rect = Rect2()


func _on_map_hint_input(event: InputEvent) -> void:
	if _hint_cancelable and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _hint_cancel_rect.has_point(event.position):
			Sfx.play_button()
			_clear_selection_and_targeting()
			_sync_all_views(false)


# ==================== 实机 GPU 高清截图巡检管线（v2.0 9大场景） ====================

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

	# 1. 主视觉标题界面与模式入口
	await _save_shot(out_dir, "01_deck_box.png")

	# 2. 一页式临床视觉上手指南
	quick_guide.open_guide()
	await _wait_frames(5)
	await _save_shot(out_dir, "02_quick_guide.png")
	quick_guide.visible = false

	# 3. 开局选配第 1 步：实体角色立绘卡与天赋卡 + 左侧监护仪联动
	var s1_chaps := deck_box_view.get_selected_chapter_keys()
	_on_start_match_requested("solo", s1_chaps, false)
	var p1_setup := engine.get_player("p1")
	if not (p1_setup["initialDealtRoles"] as Array).has("R01"):
		(p1_setup["initialDealtRoles"] as Array)[0] = "R01"
	setup_view.show_final_select(
		String(p1_setup.get("name", "51号病患")),
		false,
		[GameDB.roles_by_id["R01"], GameDB.roles_by_id["R02"], GameDB.roles_by_id["R04"], GameDB.roles_by_id["R08"]],
		[GameDB.talents_by_id[String(p1_setup["initialDealtTalents"][0])], GameDB.talents_by_id[String(p1_setup["initialDealtTalents"][1])], GameDB.talents_by_id[String(p1_setup["initialDealtTalents"][2])], GameDB.talents_by_id[String(p1_setup["initialDealtTalents"][3])]],
		setup_view.hand_pool,
		engine.preview_setup_loadout("p1", ["R01"], [String(p1_setup["initialDealtTalents"][0]), String(p1_setup["initialDealtTalents"][1])], [])
	)
	await _wait_frames(6)
	await _save_shot(out_dir, "03_setup_roles_talents.png")

	# 4. 开局选配第 2 步：10 张实体原画起手牌买留预算台（展示勾选 4 张的实时体力扣算）
	setup_view.selected_cards.clear()
	for hi in range(mini(4, setup_view.hand_pool.size())):
		setup_view.selected_cards.append(String(setup_view.hand_pool[hi]["id"]))
	_on_setup_loadout_changed(setup_view.selected_roles, setup_view.selected_talents, setup_view.selected_cards)
	setup_view.set_select_step(2)
	await _wait_frames(6)
	await _save_shot(out_dir, "04_setup_starting_hand.png")

	# 确认选配进入第 1 天日间实体牌桌
	var p1 := engine.get_player("p1")
	(engine.state["players"] as Array)[0]["initialDealtRoles"][0] = "R01"
	var r_ids: Array = ["R01"]
	var t_ids: Array = [String(p1["initialDealtTalents"][0]), String(p1["initialDealtTalents"][1])]
	var d_cards: Array = p1.get("draftedCards", [])
	var keep_ids: Array = d_cards.slice(0, mini(5, d_cards.size()))
	_on_setup_loadout_confirmed(r_ids, t_ids, keep_ids)
	await _wait_frames(5)
	while engine.get_pending_prompt() != null:
		ai_bot.step_ai(engine, "p1")
	engine.pop_visual_events()

	var p_mut: Dictionary = (engine.state["players"] as Array)[0]
	p_mut["resources"]["psy"] = 3
	p_mut["resources"]["trust"] = 4
	p_mut["resources"]["clue"] = 5
	p_mut["resources"]["hazard"] = 4
	p_mut["resources"]["opp"] = 2
	p_mut["resources"]["stamina"] = 28
	var cur_hand: Array = p_mut["hand"]
	for sample_cid in ["C01", "C06", "C14", "C22"]:
		if GameDB.cards_by_id.has(sample_cid) and not cur_hand.has(sample_cid) and cur_hand.size() < 7:
			cur_hand.append(sample_cid)
	(p_mut["inPlayBlues"] as Array).clear()
	var pick_tok := ""
	var pick_act := ""
	var pick_disc := ""
	for bcid in GameDB.cards_list:
		var b_type := String(bcid.get("type", ""))
		var bid := String(bcid.get("id", ""))
		if b_type != "blue" or cur_hand.has(bid):
			continue
		if pick_tok.is_empty() and bool(bcid.get("hasItemTokens", false)) and bcid.has("tokenRedeem"):
			pick_tok = bid
		elif pick_act.is_empty() and bcid.has("blueAction") and bid != pick_tok:
			pick_act = bid
		elif pick_disc.is_empty() and bcid.has("passive") and not bcid.has("blueAction") and bid != pick_tok and bid != pick_act:
			pick_disc = bid
	for chosen_bid in [pick_tok, pick_act, pick_disc]:
		if not chosen_bid.is_empty():
			(p_mut["inPlayBlues"] as Array).append(chosen_bid)
			if bool(GameDB.cards_by_id[chosen_bid].get("hasItemTokens", false)):
				p_mut["cardTokens"][chosen_bid] = 3
	(engine.state["mapNodeOwners"] as Dictionary)["o_n"] = "p1"
	(engine.state["mapNodeOwners"] as Dictionary)["o_ne"] = "p1"
	engine.state["tracks"]["route"] = 2
	engine.state["tracks"]["authority"] = 2
	engine.state["tracks"]["chaos"] = 1
	(engine.state["autonomyPanels"]["nurse"]["seats"] as Array).append("p1")
	(engine.state["autonomyPanels"]["kishimoto"]["seats"] as Array).append("p1")
	vfx.clear_transient_fx()
	_sync_all_views(false)
	await _wait_frames(24)

	# 5. 对称留白日间完整牌桌全景（含角色立绘 HUD、紧凑蓝卡槽与扇形原画手牌）
	await _save_shot(out_dir, "05_tabletop_day.png")

	# 6. 手牌弹簧悬停放大、邻牌推开与混合抵扣条展开态
	if not cur_hand.is_empty():
		var test_cid := String(cur_hand[0])
		for c_try in cur_hand:
			var c_str := String(c_try)
			var c_obj: Dictionary = GameDB.cards_by_id.get(c_str, {})
			var c_tags: Array = c_obj.get("tags", [])
			var chk_try := engine.can_play_card("p1", c_str)
			if bool(chk_try.get("ok", false)) and (c_tags.has("psy") or c_tags.has("trust")):
				test_cid = c_str
				break
		hand_fan.set_hovered_card_by_id(test_cid)
		_on_hand_card_hovered(test_cid)
		_on_hand_card_clicked(test_cid, hand_fan.get_card_global_pos(test_cid))
		await _wait_frames(22)
	await _save_shot(out_dir, "06_card_hover_and_payment.png")

	# 7. 贝塞尔发光瞄准箭头磁吸锁定医院房间态
	hand_fan.set_hovered_card_by_id("")
	_on_hand_card_hovered("")
	_clear_selection_and_targeting()
	var legal_nodes := engine.get_legal_map_nodes("p1", false)
	map_board.set_selectable_nodes(legal_nodes, int(engine.state["tracks"]["authority"]))
	if not legal_nodes.is_empty():
		var tgt_nid := legal_nodes[0]
		var from_pt := hud.get_res_slot_global_pos("clue")
		var to_pt := map_board.get_node_global_pos(tgt_nid)
		bezier_arrow.show_arrow(from_pt, to_pt, true, map_board.get_node_summary_text(tgt_nid))
		_show_map_hint("消耗 4 点线索探路 · 点击发光房间即可点亮", true)
	await _wait_frames(12)
	await _save_shot(out_dir, "07_bezier_targeting_map.png")

	# 8. 22:00 圣心医院熄灯入夜光影切换与弧线飞行筹码态
	_clear_selection_and_targeting()
	vfx.night_blend = 0.90
	vfx.show_phase_banner("22:00 · 圣心医院熄灯入夜", "闲置机会恢复 +2 理智 · 夜间产出 +22 体力", true, 3.0)
	for rk: String in ["stamina", "psy", "trust", "clue"]:
		var sp := hud.get_res_slot_global_pos(rk)
		vfx.spawn_chip_flight(rk, 3, Vector2(960, 340), sp, 0.0)
	await _wait_frames(12)
	await _save_shot(out_dir, "08_night_lights_out_vfx.png")

	# 9. 全实体卡牌 148 卡档案图鉴画廊
	vfx.night_blend = 0.0
	vfx.clear_transient_fx()
	codex_overlay.open_codex()
	await _wait_frames(8)
	await _save_shot(out_dir, "09_codex_overlay.png")

	get_tree().quit(0)
