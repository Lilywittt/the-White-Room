extends Node

## 《白屋 · 逃离圣心医院》v2.4.7 完整桌面场景交互与三日十二步新手序章无头集成校验脚本
## 运行在完整 Autoload 场景树下，实例化真实 res://scenes/main.tscn 逐项验证：
## 1. 滑条兑换仪器面板（choose_burst_amount）与 ≥ 6 项双列紧凑网格防溢出弹窗
## 2. 地图直点（线索不足零扣体力 + 微浮层）与【侦查路线】标准行动（std_scout 瞄准与右键取消）彻底分流
## 3. 场上无物品牌时拖放通用放标牌的琥珀提醒与松手停靠二次确认
## 4. 《荧光漆墙》每日首次兑现 +2 小盾徽章、休眠小圆点、撤回恢复与跨日清晨重亮生命周期
## 5. 三天十二步渐进式新手序章全流程走通、第 3 天未满轨自动顺延第 4 天兜底与最优下一手决策器
## 6. 正式对局首次遇到的 7 条情境提示持久化与六组全局视觉动画无头绘制自检

const MainScene := preload("res://scenes/main.tscn")
const MainTabletopScript := preload("res://scripts/main_tabletop.gd")

var _tabletop: MainTabletopScript = null
var _frame_step: int = 0
var _passed_count: int = 0
var _failures: Array[String] = []
var _tmp_dir: String = ""
var _tmp_tut_cfg: String = ""
var _tmp_tips_cfg: String = ""
var _tmp_saves_dir: String = ""


func _enter_tree() -> void:
	_tmp_dir = OS.get_temp_dir().path_join("whiteroom_v247_flow_verify_" + str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(_tmp_dir)
	_tmp_tut_cfg = _tmp_dir.path_join("tutorial_v247.cfg")
	_tmp_tips_cfg = _tmp_dir.path_join("context_tips_v247.cfg")
	_tmp_saves_dir = _tmp_dir.path_join("saves")

	MatchTelemetry.enabled = false
	MatchTelemetry.force_enable_in_headless = false
	SaveManager.set_base_dir_for_test(_tmp_saves_dir)
	TutorialOverlay.save_path_override = _tmp_tut_cfg
	TutorialOverlay.context_tips_path_override = _tmp_tips_cfg
	Sfx.muted = true


func _ready() -> void:
	_tabletop = MainScene.instantiate() as MainTabletopScript
	add_child(_tabletop)
	set_process(true)


func _process(_delta: float) -> void:
	_frame_step += 1

	if _frame_step == 1:
		_test_burst_slider_and_two_column_modals()
		_test_map_direct_vs_std_scout()
		_test_amber_no_item_reminder()
		_test_fluorescent_wall_redeem_badge()
		_test_tutorial_12_steps_and_grace_fallback()
		_test_context_tips_and_vfx_painters()
		return

	if _frame_step == 2:
		_tabletop._process(0.016)
		_pulse_all_canvas_draws(_tabletop)
		return

	if _frame_step >= 3:
		set_process(false)
		_cleanup_temp_files()
		if _failures.is_empty():
			print("[PASS] v247_full_flow_verify: 全部 %d 项桌面交互与三日十二步新手序章集成断言 100%% 通过！" % _passed_count)
			get_tree().quit(0)
		else:
			for f in _failures:
				push_error("[FAIL] " + f)
				print("[FAIL] " + f)
			get_tree().quit(1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed_count += 1
	else:
		_failures.append(msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed_count += 1
	else:
		_failures.append(msg + " (期望=" + str(expected) + " 实际=" + str(actual) + ")")


func _remove_file_if_exists(abs_path: String) -> void:
	if not abs_path.is_empty() and FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)


func _remove_dir_recursive(abs_dir: String) -> void:
	if abs_dir.is_empty() or not DirAccess.dir_exists_absolute(abs_dir):
		return
	var da := DirAccess.open(abs_dir)
	if da != null:
		da.list_dir_begin()
		var item := da.get_next()
		while not item.is_empty():
			if item != "." and item != "..":
				var child_p := abs_dir.path_join(item)
				if da.current_is_dir():
					_remove_dir_recursive(child_p)
				else:
					DirAccess.remove_absolute(child_p)
			item = da.get_next()
		da.list_dir_end()
	DirAccess.remove_absolute(abs_dir)


func _cleanup_temp_files() -> void:
	SaveManager.flush_pending_writes()
	TutorialOverlay.save_path_override = ""
	TutorialOverlay.context_tips_path_override = ""
	_remove_dir_recursive(_tmp_dir)


func _pulse_all_canvas_draws(node: Node) -> void:
	if node is CanvasItem and (node as CanvasItem).visible:
		(node as CanvasItem).queue_redraw()
	for ch in node.get_children():
		_pulse_all_canvas_draws(ch)


func _prepare_standard_day_action_sandbox() -> WhiteRoomEngine:
	var eng: WhiteRoomEngine = _tabletop.engine
	if _tabletop.tutorial_overlay != null and _tabletop.tutorial_overlay.visible:
		_tabletop.tutorial_overlay.close_tutorial_silently()
	_tabletop._in_tutorial_match = false
	_tabletop._history_replay_mode = false
	_tabletop._night_animating = false
	_tabletop._endgame_transitioning = false
	_tabletop.deck_box_view.visible = false
	_tabletop.setup_view.visible = false
	_tabletop.endgame_view.visible = false
	_tabletop._clear_selection_and_targeting()

	eng.start_tutorial_v247_match()
	eng.state["isTutorialV247"] = false
	eng.state["tutorialGraceExtended"] = false
	eng.state["day"] = 1
	eng.state["phase"] = "day_action"
	eng.state["pendingPrompt"] = null
	eng.state["mapNodeOwners"] = {}
	eng.state["outsideNodeOwners"] = {}
	eng.state["claimedMilestones"] = []
	eng.state["tracks"] = {"route": 0, "authority": 0, "chaos": 0}

	var p1: Dictionary = (eng.state["players"] as Array)[0]
	p1["roleId"] = "R01"
	p1["roleIds"] = ["R01"]
	p1["talentIds"] = []
	p1["sanity"] = 70
	p1["bond"] = 25
	p1["expValue"] = 20
	p1["hand"] = []
	p1["inPlayBlues"] = []
	p1["inPlayGreens"] = []
	p1["settledEvents"] = []
	p1["activatedBluesToday"] = []
	p1["redeemedWallBonusCardsToday"] = []
	p1["cardTokens"] = {}
	p1["autonomyUsedToday"] = 0
	p1["passedToday"] = false
	p1["resources"] = {
		"stamina": 30,
		"psy": 0,
		"trust": 0,
		"opp": 1,
		"clue": 0,
		"hazard": 0
	}
	eng._undo_stack.clear()
	eng.pop_visual_events()
	_tabletop._sync_all_views(false)
	return eng


func _play_card_via_tabletop_ui(card_id: String, target_node_id: String = "") -> void:
	_tabletop._on_hand_card_clicked(card_id, Vector2(960.0, 820.0))
	if String(_tabletop._board_pick_mode) == "card_target" and not target_node_id.is_empty():
		_tabletop._on_map_node_clicked(target_node_id)
		return
	if _tabletop.payment_bar.visible and String(_tabletop.selected_hand_card_id) == card_id:
		_tabletop._on_payment_confirmed(card_id, _tabletop.current_payment_plan)
	if String(_tabletop._board_pick_mode) == "prompt_map" and not target_node_id.is_empty():
		_tabletop._on_map_node_clicked(target_node_id)


func _send_right_click_to_tabletop() -> void:
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	rmb.position = Vector2(960.0, 540.0)
	rmb.global_position = Vector2(960.0, 540.0)
	_tabletop._unhandled_input(rmb)


# 1. 滑条兑换仪器面板 + ≥ 6 项双列紧凑网格防溢出校验
func _test_burst_slider_and_two_column_modals() -> void:
	var eng := _prepare_standard_day_action_sandbox()
	var p1: Dictionary = (eng.state["players"] as Array)[0]
	p1["hand"] = ["C75"]
	(p1["resources"] as Dictionary)["stamina"] = 20
	(p1["resources"] as Dictionary)["hazard"] = 6
	_tabletop._sync_all_views(false)

	_play_card_via_tabletop_ui("C75")
	var tray: Control = _tabletop.prompt_tray
	_assert_true(tray.visible, "打出《制造骚乱》后弹出滑条兑换面板")
	_assert_eq(String(tray.get("mode")), "burst_slider", "choose_burst_amount 启用 burst_slider 仪器模式")
	_assert_eq(tray.position, Vector2(856.0, 342.0), "滑条兑换面板锚定坐标 (856, 342)")
	_assert_eq(tray.size, Vector2(584.0, 356.0), "滑条兑换面板紧凑尺寸 584x356")
	_assert_eq(int(tray.call("get_burst_amount")), 6, "滑条兑换面板默认选中最大档 6")
	_assert_eq(int(tray.call("get_burst_stamina_gain")), 24, "《制造骚乱》6 点隐患默认预览 +24 体力")

	tray.queue_redraw()

	tray.call("set_burst_amount", 1)
	_assert_eq(int(tray.call("get_burst_amount")), 1, "滑条面板步进至最小档 1")
	_assert_eq(int(tray.call("get_burst_stamina_gain")), 4, "1 点隐患预览 +4 体力")

	tray.call("set_burst_amount", 99)
	_assert_eq(int(tray.call("get_burst_amount")), 6, "滑条面板上限钳制在可用库存 6")

	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	wheel_down.position = Vector2(260.0, 180.0)
	tray.call("_gui_input", wheel_down)
	_assert_eq(int(tray.call("get_burst_amount")), 5, "鼠标滚轮向下步进 -1 生效")

	tray.call("set_peek_hold_for_test", true)
	_assert_true(absf(tray.modulate.a - 0.12) < 0.01, "按住牌桌透视时面板透明度降至 0.12")
	tray.call("set_peek_hold_for_test", false)
	_assert_true(absf(tray.modulate.a - 1.0) < 0.01, "松开牌桌透视后面板透明度恢复 1.0")

	var rmb_tray := InputEventMouseButton.new()
	rmb_tray.button_index = MOUSE_BUTTON_RIGHT
	rmb_tray.pressed = true
	rmb_tray.position = Vector2(200.0, 160.0)
	tray.call("_gui_input", rmb_tray)
	_assert_true(not tray.visible, "滑条面板右键无损取消后关闭弹窗")
	_assert_true(eng.get_pending_prompt() == null, "滑条面板右键取消清空 pendingPrompt")
	_assert_true((eng.get_player("p1")["hand"] as Array).has("C75"), "滑条面板右键取消将《制造骚乱》无损退回手牌")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 20, "滑条面板右键取消无损回退已扣体力")
	_assert_eq(int(eng.get_player("p1")["resources"]["hazard"]), 6, "滑条面板右键取消无损保留隐患库存")

	_play_card_via_tabletop_ui("C75")
	_assert_true(tray.visible and String(tray.get("mode")) == "burst_slider", "二次打出《制造骚乱》重新打开滑条面板")
	tray.call("set_burst_amount", 4)
	tray.call("confirm_burst_amount")
	_assert_true(not tray.visible, "确认兑换后面板关闭")
	_assert_eq(int(eng.get_player("p1")["resources"]["hazard"]), 2, "确认兑换 4 点隐患后剩余 2 点隐患")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 33, "确认兑换 4 点隐患后体力精确结算为 20-3+16=33")

	tray.call("open_prompt", {
		"kind": "choose_burst_amount",
		"resource": "hazard",
		"min": 1,
		"max": 28,
		"stamina_per_unit": 3,
		"sourceLabel": "配电箱"
	}, {"resources": {"hazard": 28, "stamina": 15}})
	_assert_eq(int(tray.call("get_burst_amount")), 28, "《配电箱》28 点库存默认拉满 28")
	tray.call("_update_burst_from_local_x", 108.0 + 368.0 * 0.5)
	_assert_true(int(tray.call("get_burst_amount")) >= 13 and int(tray.call("get_burst_amount")) <= 15, "28 档滑条中点拖拽映射准确")
	tray.queue_redraw()
	tray.visible = false

	var seven_opts: Array = []
	for i in range(7):
		seven_opts.append({"id": "opt_%d" % i, "label": "分支选项 %d" % (i + 1)})
	tray.call("open_prompt", {"kind": "choose_effect", "sourceLabel": "多分支抉择", "options": seven_opts}, eng.get_player("p1"))
	tray.queue_redraw()
	_assert_eq(tray.position.x, 688.0, "≥6 项双列弹窗水平锚定 x=688")
	_assert_eq(tray.size.x, 920.0, "≥6 项双列弹窗宽度锁定 920")
	var rects_7: Dictionary = tray.call("get_option_local_rects")
	_assert_eq(rects_7.size(), 7, "7 项双列弹窗生成全部 7 个点击热区")
	var panel_bounds_7 := Rect2(Vector2.ZERO, tray.size)
	var col_xs: Dictionary = {}
	for k in rects_7.keys():
		var or_r: Rect2 = rects_7[k]
		col_xs[int(round(or_r.position.x))] = true
		_assert_true(panel_bounds_7.encloses(or_r), "7 项双列弹窗选项 " + String(k) + " 100% 收纳在面板框内可点击")
	_assert_eq(col_xs.size(), 2, "≥6 项弹窗启用标准双列网格布局")

	var sixteen_opts: Array = []
	for j in range(16):
		sixteen_opts.append({"id": "big_%d" % j, "label": "高密度选项 %d" % (j + 1)})
	tray.call("open_prompt", {"kind": "choose_effect", "sourceLabel": "十六项双列检验", "options": sixteen_opts}, eng.get_player("p1"))
	tray.queue_redraw()
	var rects_16: Dictionary = tray.call("get_option_local_rects")
	_assert_eq(rects_16.size(), 16, "16 项双列弹窗生成全部 16 个点击热区")
	var panel_bounds_16 := Rect2(Vector2.ZERO, tray.size)
	for k16 in rects_16.keys():
		var r16: Rect2 = rects_16[k16]
		_assert_true(panel_bounds_16.encloses(r16), "16 项双列弹窗选项 " + String(k16) + " 100% 收纳在面板框内零溢出")
	tray.visible = false


# 2. 地图直点（线索不足零扣体力）与【侦查路线】标准行动彻底分流校验
func _test_map_direct_vs_std_scout() -> void:
	var eng := _prepare_standard_day_action_sandbox()
	var p1: Dictionary = (eng.state["players"] as Array)[0]
	(p1["resources"] as Dictionary)["clue"] = 2
	(p1["resources"] as Dictionary)["stamina"] = 35
	_tabletop._sync_all_views(false)

	_assert_true(not _tabletop.map_board.is_can_afford_clue_scout(), "线索=2 时地图处于安静白色连通态")
	_assert_true(not _tabletop.map_board.is_std_scout_mode(), "未点标准行动前不进入 std_scout 瞄准态")
	_tabletop.map_board.queue_redraw()

	_tabletop._on_map_node_clicked("o_nw")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 35, "线索<4 直点地图节点严禁自动扣体力触发标准行动")
	_assert_eq(int(eng.get_player("p1")["resources"]["clue"]), 2, "线索<4 直点地图节点不误扣线索")
	_assert_true(not (eng.state["mapNodeOwners"] as Dictionary).has("o_nw"), "线索<4 直点地图节点不点亮房间")
	_assert_true(_tabletop.is_map_micro_toast_visible(), "线索<4 直点相邻节点浮现微浮层")
	_assert_eq(_tabletop.get_map_micro_toast_text(), "线索不足 4", "线索不足微浮层文案准确")
	_tabletop.map_micro_toast.queue_redraw()

	_tabletop._process(1.25)
	_assert_true(not _tabletop.is_map_micro_toast_visible(), "微浮层 1.20s 后自动消散")

	_tabletop._on_standard_action_clicked("scout_route")
	_assert_eq(String(_tabletop._board_pick_mode), "std_scout", "点击【侦查路线】进入 std_scout 选点态")
	_assert_true(_tabletop.map_board.is_std_scout_mode(), "地图棋盘同步开启琥珀金双层虚线瞄准态")
	_assert_eq(String(_tabletop.std_action_strip.active_action_key), "scout_route", "标准行动条高亮【侦查路线】激活态")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 35, "进入 std_scout 选点态尚未扣体力")
	_tabletop.map_board.queue_redraw()
	_tabletop.std_action_strip.queue_redraw()

	_send_right_click_to_tabletop()
	_assert_eq(String(_tabletop._board_pick_mode), "none", "右键无损取消 std_scout 选点态")
	_assert_true(not _tabletop.map_board.is_std_scout_mode(), "右键取消后地图退出 std_scout 瞄准态")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 35, "右键取消 std_scout 零体力损耗")

	_tabletop._on_standard_action_clicked("scout_route")
	_tabletop._on_map_node_clicked("o_nw")
	_assert_eq(String(_tabletop._board_pick_mode), "none", "确认点亮目标房间后退出 std_scout 选点态")
	_assert_eq(String((eng.state["mapNodeOwners"] as Dictionary).get("o_nw", "")), "p1", "std_scout 点选目标房间成功点亮 o_nw")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("route", 0)), 1, "std_scout 点亮后路线轨 +1")
	var sta_after_std := int(eng.get_player("p1")["resources"]["stamina"])
	_assert_true(sta_after_std < 35, "std_scout 确认点选后正常扣除侦查体力")

	(eng.get_player("p1")["resources"] as Dictionary)["clue"] = 4
	_tabletop._sync_all_views(false)
	_assert_true(_tabletop.map_board.is_can_afford_clue_scout(), "线索>=4 时地图相邻可探节点恢复翠绿呼吸态")
	_tabletop.map_board.queue_redraw()
	_tabletop._on_map_node_clicked("o_n")
	_assert_eq(String((eng.state["mapNodeOwners"] as Dictionary).get("o_n", "")), "p1", "线索>=4 直点相邻节点直接完成 4 线索探路")
	_assert_eq(int(eng.get_player("p1")["resources"]["clue"]), 0, "线索>=4 直点消耗 4 线索")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), sta_after_std, "线索>=4 直点探路零体力消耗")


# 3. 场上无物品牌时点选/拖起通用放标牌的琥珀提醒与松手停靠二次确认校验
func _test_amber_no_item_reminder() -> void:
	var eng := _prepare_standard_day_action_sandbox()
	var p1: Dictionary = (eng.state["players"] as Array)[0]
	p1["inPlayBlues"] = []
	p1["inPlayGreens"] = ["C165"]
	p1["hand"] = ["C88", "C59", "C182"]
	(eng.state["tracks"] as Dictionary)["authority"] = 2
	(p1["resources"] as Dictionary)["stamina"] = 40
	_tabletop._sync_all_views(false)

	_assert_true(_tabletop._is_card_amber_no_item_mode("p1", "C88"), "无物品牌时《顺手牵羊》触发琥珀提醒判定")
	_assert_true(_tabletop._is_card_amber_no_item_mode("p1", "C59"), "无物品牌时《汉堡》触发琥珀提醒判定")
	_assert_true(_tabletop._is_card_amber_no_item_mode("p1", "C182"), "无物品牌时《spp-301试剂》触发琥珀提醒判定")

	_tabletop._on_hand_card_dropped_to_play("C88", Vector2(1140.0, 460.0))
	_assert_true((eng.get_player("p1")["hand"] as Array).has("C88"), "无物品牌时拖拽松手严禁直接打出结算，停靠等待二次确认")
	_assert_eq(String(_tabletop.selected_hand_card_id), "C88", "拖拽松手后《顺手牵羊》停靠在确认栏选中态")
	_assert_true(_tabletop.payment_bar.visible, "拖拽松手后确认栏保持展开")
	_assert_true(bool(_tabletop.payment_bar.get("amber_no_item_notice")), "确认栏上方激活空标虚框琥珀提醒条")
	var amb_rect: Rect2 = _tabletop.payment_bar.call("get_amber_notice_global_rect")
	_assert_eq(amb_rect.size, Vector2(344.0, 36.0), "琥珀提醒条尺寸 344x36")
	_assert_true(_tabletop.hand_fan.is_amber_reminder_mode(), "手牌区出牌虚线切换琥珀提醒色")
	_assert_true(bool(_tabletop._amber_no_item_mode), "中央感应圈切换琥珀提醒色")

	_tabletop.payment_bar.queue_redraw()
	_tabletop.hand_fan.queue_redraw()
	_tabletop.tabletop_play_ring.queue_redraw()

	_send_right_click_to_tabletop()
	_assert_eq(String(_tabletop.selected_hand_card_id), "", "右键将琥珀停靠牌无损退回手牌")
	_assert_true(not _tabletop.payment_bar.visible, "右键退回后关闭确认栏")
	_assert_true(not _tabletop.hand_fan.is_amber_reminder_mode(), "右键退回后解除琥珀提醒色")
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 40, "右键退回零体力扣除")

	_tabletop._on_hand_card_dropped_to_play("C88", Vector2(1140.0, 460.0))
	_tabletop._on_payment_confirmed("C88", _tabletop.current_payment_plan)
	_assert_true((eng.get_player("p1")["settledEvents"] as Array).has("C88"), "点击确认打出后红牌《顺手牵羊》正常空放结算")
	_assert_true(eng.get_pending_prompt() == null, "无物品牌空放打出后不卡任何放标记弹窗")
	_assert_true(not _tabletop.hand_fan.is_amber_reminder_mode(), "打出完成后清理琥珀提醒态")

	(eng.get_player("p1")["inPlayBlues"] as Array).append("C87")
	_tabletop._sync_all_views(false)
	_assert_true(not _tabletop._is_card_amber_no_item_mode("p1", "C59"), "场上有可放标物品牌后立即恢复常规青绿出牌态")


# 4. 《荧光漆墙》每日首次兑现 +2 小盾徽章、休眠圆点、撤回与次日重亮全周期校验
func _test_fluorescent_wall_redeem_badge() -> void:
	var eng := _prepare_standard_day_action_sandbox()
	var p1: Dictionary = (eng.state["players"] as Array)[0]
	p1["inPlayBlues"] = ["C215", "C87"]
	p1["cardTokens"] = {"C87": 3}
	p1["redeemedWallBonusCardsToday"] = []
	(p1["resources"] as Dictionary)["stamina"] = 10
	eng._undo_stack.clear()
	_tabletop._sync_all_views(false)

	_assert_true(eng.can_card_claim_daily_redeem_bonus("p1", "C87"), "《荧光漆墙》在场且当日未兑现时 C87 可享每日首次 +2")
	var c87_node: PhysicalCard = _tabletop.blue_strip.get_blue_card_node("C87")
	_assert_true(c87_node != null, "首屏常驻蓝牌条存在 C87 紧凑节点")
	if c87_node != null:
		_assert_true(c87_node.has_wall_redeem_bonus_badge(), "C87 兑现按钮挂载荧光漆墙状态角标")
		_assert_true(c87_node.is_wall_redeem_bonus_ready(), "C87 当日首次兑现前角标为青绿发光 +2 小盾态")
		_assert_eq(c87_node.get_displayed_redeem_stamina_gain(), 11, "C87 紧凑槽兑现按钮预览值包含 +2 加成 (3x3+2=11)")
		c87_node.queue_redraw()

	_tabletop._on_item_tokens_redeem_clicked("C87", Vector2(560.0, 620.0))
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 21, "首次兑现 3 标记《镇静剂》获得 3x3+2=11 点体力")
	_assert_true(not eng.can_card_claim_daily_redeem_bonus("p1", "C87"), "当日已兑现后 C87 不可二次领取 +2")

	var c87_after: PhysicalCard = _tabletop.blue_strip.get_blue_card_node("C87")
	if c87_after != null:
		_assert_true(c87_after.has_wall_redeem_bonus_badge(), "当日已兑现后仍保留休眠圆点状态提示")
		_assert_true(not c87_after.is_wall_redeem_bonus_ready(), "当日已兑现后角标收起为暗色休眠小圆点")
		c87_after.queue_redraw()

	_tabletop._on_undo_pressed()
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), 10, "撤回兑现后体力恢复至 10")
	_assert_true(eng.can_card_claim_daily_redeem_bonus("p1", "C87"), "撤回兑现后 C87 每日首次 +2 资格同步恢复")
	var c87_undo: PhysicalCard = _tabletop.blue_strip.get_blue_card_node("C87")
	if c87_undo != null:
		_assert_true(c87_undo.is_wall_redeem_bonus_ready(), "撤回兑现后 +2 青绿小盾立即恢复点亮")

	_tabletop._on_item_tokens_redeem_clicked("C87", Vector2(560.0, 620.0))
	(eng.get_player("p1")["cardTokens"] as Dictionary)["C87"] = 3
	_tabletop._sync_all_views(false)
	var c87_same_day: PhysicalCard = _tabletop.blue_strip.get_blue_card_node("C87")
	if c87_same_day != null:
		_assert_true(not c87_same_day.is_wall_redeem_bonus_ready(), "同日再次攒满 3 标记时角标仍保持休眠圆点")
		_assert_eq(c87_same_day.get_displayed_redeem_stamina_gain(), 9, "同日第二次兑现预览恢复基础值 3x3=9")
		c87_same_day.queue_redraw()

	_tabletop._on_pass_turn_clicked()
	if eng.get_phase() == "morning_buy":
		_tabletop._on_morning_buy_submitted([])
	(eng.get_player("p1")["cardTokens"] as Dictionary)["C87"] = 3
	_tabletop._sync_all_views(false)
	_assert_eq(int(eng.state.get("day", 1)), 2, "已推进至第 2 天清晨日间阶段")
	_assert_true(eng.can_card_claim_daily_redeem_bonus("p1", "C87"), "次日清晨重置后 C87 重新可享每日首次 +2")
	var c87_next_day: PhysicalCard = _tabletop.blue_strip.get_blue_card_node("C87")
	if c87_next_day != null:
		_assert_true(c87_next_day.is_wall_redeem_bonus_ready(), "次日清晨 C87 右上角 +2 青绿小盾重新点亮")
		_assert_eq(c87_next_day.get_displayed_redeem_stamina_gain(), 11, "次日清晨兑现预览恢复 11 点体力")


# 5. 三天十二步渐进式新手序章全流程走通 + 第 3 天未满轨顺延第 4 天兜底与最优下一手校验
func _test_tutorial_12_steps_and_grace_fallback() -> void:
	_remove_file_if_exists(_tmp_tut_cfg)
	_assert_true(not TutorialOverlay.has_completed_tutorial(), "测试起点序章完成标记为空")

	_tabletop._start_interactive_tutorial_match()
	var eng: WhiteRoomEngine = _tabletop.engine
	var tut: TutorialOverlay = _tabletop.tutorial_overlay
	var vfx: VfxDirector = _tabletop.vfx

	_assert_true(eng.is_tutorial_v247(), "引擎进入 isTutorialV247 模式")
	_assert_true(tut.visible, "TutorialOverlay 已开启")
	_assert_eq(tut.get_step_number(), 1, "序章起始于第 1 步")
	_assert_eq(vfx.get_locked_zone_keys().size(), 25, "第 1 步初始锁定 25 个未学区域磨砂遮罩")
	_assert_true(not _tabletop.plaques_strip.visible, "序章全程隐藏里程碑与奖项铭牌条")
	_assert_true(not _tabletop.opponent_pod.visible, "序章单人模式隐藏对手概览舱")

	_tabletop._on_pass_turn_clicked()
	_assert_eq(tut.get_step_number(), 1, "第 1 步点击未解锁的结束回合按钮被温和拦截")

	# 第 1 步：打出 C165《偷听》 -> 线索 3 -> 4
	_play_card_via_tabletop_ui("C165")
	_assert_eq(tut.get_step_number(), 2, "打出《偷听》后自动进入第 2 步")
	_assert_eq(int(eng.get_player("p1")["resources"]["clue"]), 4, "单小林被动触发后线索凑满 4 点")
	_assert_true(not vfx.is_zone_locked("map_board") and not vfx.is_zone_locked("track_route"), "第 2 步解锁地图与路线轨遮罩")

	# 第 2 步：点击相邻房间 o_nw 探路
	_tabletop._on_map_node_clicked("o_nw")
	_assert_eq(tut.get_step_number(), 3, "点亮 o_nw 后自动进入第 3 步")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("route", 0)), 1, "第 2 步探路后路线进度 1/3")
	_assert_true((eng.get_player("p1")["hand"] as Array).has("C48"), "第 3 步敲墙剧情自动将 C48《病友》发入手牌")

	# 第 3 步：打出蓝牌 C48《病友》并发动主动技能
	_play_card_via_tabletop_ui("C48")
	_assert_eq(tut.get_step_number(), 3, "C48 落桌后保持第 3 步子阶段引导发动主动技能")
	_assert_true((eng.get_player("p1")["inPlayBlues"] as Array).has("C48"), "C48 已进入常驻蓝牌区")
	_tabletop._on_blue_card_action_clicked("C48", Vector2(520.0, 620.0))
	_assert_eq(tut.get_step_number(), 4, "发动 C48 主动技能后进入第 4 步")

	# 第 4 步：结束第 1 天 -> 第 1 夜结算 -> 第 2 天清晨留牌
	_assert_true(not vfx.is_zone_locked("pass_turn_btn"), "第 4 步已解锁左下结束今日行动按钮")
	_tabletop._on_pass_turn_clicked()
	_assert_eq(int(eng.state.get("day", 0)), 2, "第 1 夜结算后进入第 2 天")
	_assert_eq(eng.get_phase(), "morning_buy", "第 2 天清晨进入晨间留牌阶段")
	_assert_eq(tut.get_step_number(), 5, "第 2 天清晨自动进入第 5 步")
	_assert_true(_tabletop.prompt_tray.visible and bool(_tabletop.prompt_tray.get("tutorial_require_all_candidates")), "第 5 步要求勾选全部 4 张候选牌")

	# 第 5 步：未选满 4 张提交应被温和拦截，选满 4 张通过
	_tabletop._on_morning_buy_submitted(["C108"])
	_assert_eq(eng.get_phase(), "morning_buy", "第 5 步未选满 4 张牌时温和提示不放行")
	_tabletop._on_morning_buy_submitted(["C108", "C61", "C11", "C77"])
	_assert_eq(eng.get_phase(), "day_action", "第 5 步选满 4 张新牌后进入第 2 天日间行动")
	_assert_eq(tut.get_step_number(), 6, "第 5 步买完牌进入第 6 步")

	# 第 6 步：打出 C108《记忆碎片》
	_play_card_via_tabletop_ui("C108")
	_assert_eq(tut.get_step_number(), 7, "打出《记忆碎片》后进入第 7 步")

	# 第 7 步：异能抵扣 0 体力打出 C61《精神共振》
	var sta_before_step7 := int(eng.get_player("p1")["resources"]["stamina"])
	_tabletop._on_hand_card_clicked("C61", Vector2(960.0, 820.0))
	_tabletop._on_payment_preset_requested("pure_stamina")
	var plan_step7: Dictionary = _tabletop.current_payment_plan.get("plan", {})
	_assert_eq(int(plan_step7.get("psy", 0)), 2, "第 7 步锁定 2 点异能抵扣教学")
	_assert_eq(int(plan_step7.get("stamina", -1)), 0, "第 7 步实付体力锁定为 0")
	_tabletop._on_payment_confirmed("C61", _tabletop.current_payment_plan)
	_assert_eq(int(eng.get_player("p1")["resources"]["stamina"]), sta_before_step7, "第 7 步用异能抵扣后体力分毫未扣")
	_assert_eq(tut.get_step_number(), 8, "打出《精神共振》后进入第 8 步")

	# 第 8 步：打出 C11《配合测试》推权限轨至 1/2
	_assert_true(not vfx.is_zone_locked("track_authority") and not vfx.is_zone_locked("vital_sanity"), "第 8 步解锁权限轨与理智槽")
	_play_card_via_tabletop_ui("C11")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("authority", 0)), 1, "打出《配合测试》后权限进度 1/2")
	_assert_eq(tut.get_step_number(), 9, "权限提升后进入第 9 步")

	# 第 9 步：打出红牌 C77《医闹》推混乱轨至 1/2 -> 自动入夜进入第 3 天第 10 步
	_assert_true(not vfx.is_zone_locked("track_chaos"), "第 9 步解锁混乱轨")
	_play_card_via_tabletop_ui("C77")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("chaos", 0)), 1, "打出《医闹》后混乱进度 1/2")
	_assert_true((eng.get_player("p1")["settledEvents"] as Array).has("C77"), "红牌《医闹》记入已结算事件区")
	_assert_eq(int(eng.state.get("day", 0)), 3, "第 9 步结算后自动进入第 3 天清晨")
	_assert_eq(eng.get_phase(), "morning_buy", "第 3 天清晨打开留牌面板")
	_assert_eq(tut.get_step_number(), 10, "自动推进至第 10 步")

	# 第 10 步：买下第 3 天全部 4 张组件牌
	_tabletop._on_morning_buy_submitted(["C40", "C216", "C43", "C168"])
	_assert_eq(eng.get_phase(), "day_action", "第 10 步买牌后进入第 3 天自由连击阶段")
	_assert_eq(tut.get_step_number(), 11, "进入第 11 步自由连击破门")
	_assert_true(tut.free_play_mode, "第 11 步开启 free_play_mode 全桌面自由操作")
	_assert_true(vfx.get_locked_zone_keys().is_empty(), "第 11 步全部磨砂遮罩 100% 解锁完毕")

	var move_hint_0 := tut.evaluate_tutorial_best_next_move()
	_assert_eq(String(move_hint_0.get("target_id", "")), "C40", "第 11 步最优下一手首先推荐铺下引擎蓝牌 C40")

	# 第 11 步：执行 7 步破门连击链 C40 -> C216 -> C43 -> o_n -> C69(m_nw) -> C168 -> C22
	_play_card_via_tabletop_ui("C40")
	_play_card_via_tabletop_ui("C216")
	_play_card_via_tabletop_ui("C43")
	_assert_true((eng.get_player("p1")["hand"] as Array).has("C69"), "C40 被动在打出地点绿牌 C43 后自动摸入 C69")
	_tabletop._on_map_node_clicked("o_n")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("route", 0)), 2, "4 线索点亮 o_n 后路线进度 2/3")
	_play_card_via_tabletop_ui("C69", "m_nw")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("route", 0)), 3, "C69 点亮中环 m_nw 后路线进度满格 3/3")
	_assert_true((eng.get_player("p1")["hand"] as Array).has("C22"), "C40 被动在打出地点绿牌 C69 后自动摸入 C22")
	_play_card_via_tabletop_ui("C168")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("authority", 0)), 2, "打出 C168 后权限进度满格 2/2")
	_play_card_via_tabletop_ui("C22")
	_assert_eq(int((eng.state["tracks"] as Dictionary).get("chaos", 0)), 2, "打出 C22 后混乱进度满格 2/2")

	# 第 12 步：三轨全满收束，结束今日行动冲出圣心医院
	_assert_eq(tut.get_step_number(), 12, "三轨全满后自动进入第 12 步破门收束")
	_tabletop._on_pass_turn_clicked()
	_assert_eq(eng.get_phase(), "game_over", "第 12 步点击结束今日行动后进入终局结算")
	_assert_true(bool(eng.state.get("escapeSucceeded", false)), "新手序章三轨全满成功逃出圣心医院")
	_assert_true(TutorialOverlay.has_completed_tutorial(), "序章通关后持久化写入 prologue_completed=true")
	_assert_true(not tut.visible, "序章通关后自动关闭引导遮罩层")
	_assert_true(_tabletop.endgame_view.visible, "序章通关后展示结算页面")
	_assert_true(_tabletop.endgame_view.is_tutorial_v247_result(), "结算页面识别为 v2.4.7 序章专属双入口模式")
	_tabletop.endgame_view.queue_redraw()
	_assert_true(_tabletop.endgame_view.get_start_formal_button_rect().size.x > 120.0, "结算页生成【开启第一场正式逃脱】主按钮热区")
	_assert_true(_tabletop.endgame_view.get_back_box_button_rect().size.x > 120.0, "结算页生成【返回主界面】次按钮热区")

	# 第 3 天未满轨结束回合自动顺延第 4 天零挫败兜底校验
	_tabletop._start_interactive_tutorial_match()
	_play_card_via_tabletop_ui("C165")
	_tabletop._on_map_node_clicked("o_nw")
	_play_card_via_tabletop_ui("C48")
	_tabletop._on_blue_card_action_clicked("C48", Vector2(520.0, 620.0))
	_tabletop._on_pass_turn_clicked()
	_tabletop._on_morning_buy_submitted(["C108", "C61", "C11", "C77"])
	_play_card_via_tabletop_ui("C108")
	_play_card_via_tabletop_ui("C61")
	_play_card_via_tabletop_ui("C11")
	_play_card_via_tabletop_ui("C77")
	_tabletop._on_morning_buy_submitted(["C40", "C216", "C43", "C168"])
	_assert_eq(tut.get_step_number(), 11, "二周目兜底测试到达第 3 天第 11 步")

	_tabletop._on_pass_turn_clicked()
	_assert_true(eng.get_phase() != "game_over", "第 3 天未满轨结束回合严禁判负结束")
	_assert_eq(int(eng.state.get("day", 0)), 4, "第 3 天未满轨自动顺延至第 4 天")
	_assert_true(bool(eng.state.get("tutorialGraceExtended", false)), "引擎标记 tutorialGraceExtended=true")
	_assert_true(not tut.should_require_all_morning_candidates(), "顺延日清晨买牌解除强制全买限制")
	if eng.get_phase() == "morning_buy":
		_tabletop._on_morning_buy_submitted([])
	_assert_eq(eng.get_phase(), "day_action", "顺延日进入日间自由行动")
	_assert_eq(tut.get_step_number(), 11, "顺延日继续保持第 11 步自由破门")
	_assert_true(tut.get_step_body_text().contains("新的一天开始了"), "顺延日切换专属温和鼓励文案")
	var grace_hint := tut.evaluate_tutorial_best_next_move()
	_assert_true(String(grace_hint.get("guide_kind", "none")) != "none", "顺延日最优下一手决策器持续给出有效指引")
	tut.close_tutorial_silently()


# 6. 正式局 7 条首次情境提示持久化与六组全局动画无头绘制校验
func _test_context_tips_and_vfx_painters() -> void:
	TutorialOverlay.reset_context_tips()
	var bubble: TutorialOverlay.ContextTipBubble = _tabletop.context_tip_bubble
	bubble.reset_runtime_timers()

	var eng := _prepare_standard_day_action_sandbox()
	_tabletop._in_tutorial_match = true
	bubble.evaluate_for_tabletop(_tabletop, 1.0)
	_assert_true(not bubble.is_showing_tip(), "新手序章期间严禁弹出正式局情境提示")
	_tabletop._in_tutorial_match = false

	# Tip 1: 开局选天赋与买牌
	eng.state["phase"] = "setup_select"
	_tabletop.setup_view.visible = true
	_tabletop.setup_view.waiting_opponent = false
	bubble.reset_runtime_timers()
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_01_setup_talent_buy", "正式局首次进入开局选牌触发 tip_01_setup_talent_buy")
	_assert_true(TutorialOverlay.is_context_tip_shown("tip_01_setup_talent_buy"), "tip_01 弹出即持久化记录")
	bubble.queue_redraw()
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_true(not bubble.is_showing_tip(), "tip_01 已展示过后绝不二次弹出")
	_tabletop.setup_view.visible = false

	# Tip 2: 外围人物或地点可访问
	eng = _prepare_standard_day_action_sandbox()
	(eng.get_player("p1")["resources"] as Dictionary)["opp"] = 1
	bubble.reset_runtime_timers()
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_02_autonomy_visit", "正式局首次可外出访问话事人触发 tip_02_autonomy_visit")
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)

	# Tip 3: 里程碑达标可锁定
	(eng.get_player("p1")["resources"] as Dictionary)["opp"] = 0
	(eng.get_player("p1")["resources"] as Dictionary)["stamina"] = 30
	(eng.get_player("p1") as Dictionary)["sanity"] = 95
	(eng.get_player("p1") as Dictionary)["bond"] = 60
	(eng.get_player("p1") as Dictionary)["expValue"] = 35
	(eng.state["tracks"] as Dictionary)["route"] = 4
	(eng.state["tracks"] as Dictionary)["authority"] = 4
	(eng.state["tracks"] as Dictionary)["chaos"] = 4
	_tabletop._sync_all_views(false)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	if not TutorialOverlay.is_context_tip_shown("tip_03_milestone_claim"):
		for pan_k in (eng.state["autonomyPanels"] as Dictionary).keys():
			((eng.state["autonomyPanels"] as Dictionary)[pan_k]["seats"] as Array).append("p1")
		(eng.get_player("p1")["inPlayBlues"] as Array).assign(["C05", "C40", "C48", "C87", "C215"])
		_tabletop._sync_all_views(false)
		bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_03_milestone_claim", "正式局首次里程碑达标触发 tip_03_milestone_claim")
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)

	# Tip 4: 院外坐标达标且线索富余
	eng = _prepare_standard_day_action_sandbox()
	(eng.state["tracks"] as Dictionary)["route"] = eng.get_route_max()
	(eng.get_player("p1")["resources"] as Dictionary)["clue"] = 8
	(eng.get_player("p1")["inPlayGreens"] as Array).assign(["C03", "C11", "C61", "C108", "C165"])
	(eng.get_player("p1")["inPlayBlues"] as Array).assign(["C40", "C48", "C216"])
	_tabletop._sync_all_views(false)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_04_outside_coords", "院外坐标可探索且线索富余触发 tip_04_outside_coords")
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)

	# Tip 5: 物品牌攒够标记可兑现
	eng = _prepare_standard_day_action_sandbox()
	(eng.get_player("p1")["inPlayBlues"] as Array).assign(["C87"])
	(eng.get_player("p1")["cardTokens"] as Dictionary)["C87"] = 3
	_tabletop._sync_all_views(false)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_05_item_token_redeem", "首次物品牌可兑现触发 tip_05_item_token_redeem")
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)

	# Tip 6: 首次摸到扣羁绊的牌
	eng = _prepare_standard_day_action_sandbox()
	var bond_lose_cid := ""
	for c_it in GameDB.cards_list:
		var cd6: Dictionary = c_it
		var imm6: Dictionary = cd6.get("immediateEffect", {}) if typeof(cd6.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		if int(imm6.get("bondLose", 0)) > 0:
			bond_lose_cid = String(cd6.get("id", ""))
			break
	_assert_true(not bond_lose_cid.is_empty(), "牌库存在扣羁绊卡牌供 tip_06 测试")
	(eng.get_player("p1")["hand"] as Array).assign([bond_lose_cid])
	_tabletop._sync_all_views(false)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_06_bond_zero_floor", "首次摸到扣羁绊牌触发 tip_06_bond_zero_floor")
	bubble.dismiss_tip(true)
	bubble.set_cooldown_for_test(0.0)

	# Tip 7: 体力充裕可用标准行动
	eng = _prepare_standard_day_action_sandbox()
	(eng.get_player("p1")["hand"] as Array).clear()
	(eng.get_player("p1")["resources"] as Dictionary)["stamina"] = 36
	_tabletop._sync_all_views(false)
	bubble.evaluate_for_tabletop(_tabletop, 0.5)
	_assert_eq(bubble.active_tip_key, "tip_07_standard_actions", "无牌可打且体力充足首次触发 tip_07_standard_actions")
	bubble.dismiss_tip(true)

	var all_tip_keys := [
		"tip_01_setup_talent_buy",
		"tip_02_autonomy_visit",
		"tip_03_milestone_claim",
		"tip_04_outside_coords",
		"tip_05_item_token_redeem",
		"tip_06_bond_zero_floor",
		"tip_07_standard_actions"
	]
	for tk in all_tip_keys:
		_assert_true(TutorialOverlay.is_context_tip_shown(tk), tk + " 已完整写入持久化配置")
	TutorialOverlay.reset_context_tips()
	for tk2 in all_tip_keys:
		_assert_true(not TutorialOverlay.is_context_tip_shown(tk2), tk2 + " 可通过重置菜单一键清空")

	# 六组全局动画无头模拟绘制回归
	var vfx: VfxDirector = _tabletop.vfx
	vfx.force_simulate_in_headless = true
	vfx.play_green_card_resolution(GameDB.cards_by_id["C165"], Vector2(760.0, 820.0), Vector2(980.0, 470.0), [], Vector2(144.0, 687.0))
	vfx.play_blue_card_resolution(GameDB.cards_by_id["C48"], Vector2(820.0, 820.0), Vector2(560.0, 620.0), [])
	vfx.play_red_card_resolution(GameDB.cards_by_id["C77"], Vector2(900.0, 820.0), Vector2(1060.0, 430.0), Vector2(290.0, 687.0))
	vfx.play_tritrack_max_convergence_burst(Vector2(520.0, 34.0), Vector2(840.0, 34.0), Vector2(1150.0, 34.0), Vector2(188.0, 1030.0))
	vfx.set_idle_guide_target("card_drag", Rect2(700.0, 760.0, 188.0, 268.0), Vector2(1140.0, 460.0), 0.1)
	vfx._process(0.18)
	_pulse_all_canvas_draws(vfx)
	vfx.clear_transient_fx()
	vfx.force_simulate_in_headless = false
