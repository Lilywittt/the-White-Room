extends SceneTree

## 《白屋 · 逃离圣心医院》v2.4.7 实体卡牌、棋盘交互与三天十二步新手序章无头自检套件
## 覆盖：
## 1. 全量 235 张行动牌 + 8 名角色 + 14 项天赋排版绘制、《荧光漆墙》+2 小盾/休眠圆点双态渲染校验
## 2. 医院三环地图三态前线（线索>=4 翠绿呼吸 / 线索<4 安静白圈 / std_scout 琥珀双层虚线瞄准圈）
## 3. 手牌扇面弹簧几何、双模拖拽与无物品牌琥珀提醒虚线轨
## 4. 全工程 GDScript 与 game_data.json 零分号与图文规范铁律扫描
## 5. 自动拉起完整 Autoload 场景树执行 v247_full_flow_verify.tscn（滑条兑换弹窗、≥6项双列弹窗、地图防误扣体力、无物品牌停靠确认、《荧光漆墙》跨日全周期、三天十二步新手序章全流程 + 第4天顺延兜底 + 7条情境提示）

const GameDBScript := preload("res://scripts/core/game_db.gd")
const SfxScript := preload("res://scripts/fx/procedural_audio.gd")
const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const HandFanScript := preload("res://scripts/ui/cards/hand_fan.gd")
const BezierArrowScript := preload("res://scripts/ui/cards/bezier_arrow.gd")
const HospitalMapBoardScript := preload("res://scripts/ui/board/hospital_map_board.gd")
const AutonomyMatSlotScript := preload("res://scripts/ui/board/autonomy_mat_slot.gd")

var _db: GameDBScript
var _sfx: SfxScript
var _frame_step: int = 0
var _failures: Array[String] = []
var _stage_root: Control

var _clicked_cards: Array[String] = []
var _target_started: Array[Dictionary] = []
var _target_updated_count: int = 0
var _target_released: Array[Dictionary] = []
var _dropped_play: Array[String] = []
var _dropped_discard: Array[String] = []
var _clicked_nodes: Array[String] = []
var _hovered_nodes: Array[String] = []
var _clicked_mats: Array[String] = []

var _hand_fan: HandFanScript
var _arrow: BezierArrowScript
var _map_board: HospitalMapBoardScript
var _mats: Array[AutonomyMatSlotScript] = []
var _cards: Array[PhysicalCardScript] = []


func _initialize() -> void:
	var existing_db := root.get_node_or_null("GameDB") as GameDBScript
	if existing_db == null:
		existing_db = GameDBScript.new()
		existing_db.name = "GameDB"
		root.add_child(existing_db)
	_db = existing_db

	var existing_sfx := root.get_node_or_null("Sfx") as SfxScript
	if existing_sfx == null:
		existing_sfx = SfxScript.new()
		existing_sfx.name = "Sfx"
		root.add_child(existing_sfx)
	_sfx = existing_sfx
	_sfx.muted = true

	_stage_root = Control.new()
	_stage_root.name = "UITestStage"
	_stage_root.position = Vector2.ZERO
	_stage_root.size = Vector2(1920.0, 1080.0)
	root.add_child(_stage_root)


func _process(delta: float) -> bool:
	_frame_step += 1

	if _frame_step == 1:
		_verify_autoloads_ready()
		_test_physical_cards()
		_test_hospital_map_board()
		_test_autonomy_mat_slots()
		_test_bezier_arrow()
		_test_hand_fan_geometry_and_interactions()
		_test_text_discipline_rules()
		_run_v247_full_scene_flow_verification()
		return false

	if _frame_step == 2 or _frame_step == 3:
		if _hand_fan != null:
			for _i in range(25):
				_hand_fan._process(0.016)
			_hand_fan.notification(CanvasItem.NOTIFICATION_DRAW)
		if _arrow != null:
			_arrow._process(delta)
			_arrow.notification(CanvasItem.NOTIFICATION_DRAW)
		if _map_board != null:
			_map_board._process(delta)
			_map_board.notification(CanvasItem.NOTIFICATION_DRAW)
		for m in _mats:
			m._process(delta)
			m.notification(CanvasItem.NOTIFICATION_DRAW)
		for c in _cards:
			c._process(delta)
			c.notification(CanvasItem.NOTIFICATION_DRAW)

	if _frame_step >= 5:
		if _failures.is_empty():
			print("[PASS] ui_components_test v2.4.7: 全部视觉组件、全套桌面交互分流与三日十二步新手序章无头校验 100% 通过，0 报错！")
			quit(0)
		else:
			for f in _failures:
				push_error("[FAIL] " + f)
			quit(1)
		return true
	return false


func _verify_autoloads_ready() -> void:
	_assert_true(not _db.cards_by_id.is_empty(), "GameDB 卡牌数据已加载")
	_assert_true(_db.font_sans != null and _db.font_bold != null and _db.font_num != null, "GameDB 字体已就绪")
	_assert_true(_db.get_icon("plate_stamina_gold") != null, "GameDB 矢量图标缓存已就绪")


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		_failures.append(msg + " (期望=" + str(expected) + " 实际=" + str(actual) + ")")


func _test_physical_cards() -> void:
	var c_green := PhysicalCardScript.new()
	c_green.position = Vector2(40.0, 40.0)
	_stage_root.add_child(c_green)
	c_green.setup_card(_db.cards_by_id["C03"], {
		"playable": true,
		"effective_cost": 4,
		"selected": true,
		"show_quote": true
	})
	_assert_eq(c_green.size, Vector2(188.0, 268.0), "PhysicalCard 标准尺寸 188x268")
	_assert_eq(c_green.pivot_offset, Vector2(94.0, 134.0), "PhysicalCard 中心旋转缩放锚点")
	_assert_true(c_green.foil_material != null and c_green.foil_material.shader != null, "card_foil.gdshader 已挂载")
	_cards.append(c_green)

	var c_blue := PhysicalCardScript.new()
	c_blue.position = Vector2(250.0, 40.0)
	_stage_root.add_child(c_blue)
	c_blue.setup_card(_db.cards_by_id["C87"], {
		"playable": true,
		"in_play": true,
		"effective_cost": 5,
		"tokens": 3,
		"can_redeem": true,
		"daily_first_item_redeem_bonus": 2,
		"can_claim_daily_redeem_bonus": true
	})
	c_blue.set_compact_mode(true)
	_assert_eq(c_blue.size, Vector2(172.0, 108.0), "PhysicalCard 紧凑常驻槽尺寸 172x108")
	_assert_eq(c_blue.pivot_offset, Vector2(86.0, 54.0), "PhysicalCard 紧凑态中心锚点")
	_assert_true(c_blue.has_wall_redeem_bonus_badge() and c_blue.is_wall_redeem_bonus_ready(), "紧凑物品牌激活《荧光漆墙》+2 小盾态")
	_assert_eq(c_blue.get_displayed_redeem_stamina_gain(), 11, "紧凑物品牌兑现预览 3x3+2=11")
	c_blue.notification(CanvasItem.NOTIFICATION_DRAW)

	c_blue.setup_card(_db.cards_by_id["C87"], {
		"playable": true,
		"in_play": true,
		"effective_cost": 5,
		"tokens": 3,
		"can_redeem": true,
		"daily_first_item_redeem_bonus": 2,
		"can_claim_daily_redeem_bonus": false
	})
	_assert_true(c_blue.has_wall_redeem_bonus_badge() and not c_blue.is_wall_redeem_bonus_ready(), "当日已兑现后切换暗色休眠小圆点态")
	_assert_eq(c_blue.get_displayed_redeem_stamina_gain(), 9, "休眠态兑现预览回落至基础值 3x3=9")
	c_blue.notification(CanvasItem.NOTIFICATION_DRAW)

	c_blue.set_compact_mode(false)
	_assert_eq(c_blue.size, Vector2(188.0, 268.0), "PhysicalCard 恢复标准尺寸")
	c_blue.notification(CanvasItem.NOTIFICATION_DRAW)
	_cards.append(c_blue)

	var c_red := PhysicalCardScript.new()
	c_red.position = Vector2(460.0, 40.0)
	_stage_root.add_child(c_red)
	c_red.setup_card(_db.cards_by_id["C08"], {"playable": false, "reason": "体力不足"})
	c_red.set_face_down(true)
	_assert_true(c_red.is_face_down(), "set_face_down(true) 生效")
	c_red.notification(CanvasItem.NOTIFICATION_DRAW)
	c_red.flip_reveal(0.0)
	_cards.append(c_red)

	var c_role := PhysicalCardScript.new()
	c_role.position = Vector2(670.0, 40.0)
	_stage_root.add_child(c_role)
	c_role.setup_role_card(_db.roles_by_id["R01"], true)
	_assert_eq(c_role.get_card_id(), "R01", "角色卡 ID 正确")
	_cards.append(c_role)

	var c_talent := PhysicalCardScript.new()
	c_talent.position = Vector2(880.0, 40.0)
	_stage_root.add_child(c_talent)
	c_talent.setup_talent_card(_db.talents_by_id["T02"], false)
	_assert_eq(c_talent.get_card_id(), "T02", "天赋卡 ID 正确")
	_cards.append(c_talent)

	var c_map := PhysicalCardScript.new()
	_stage_root.add_child(c_map)
	c_map.setup_card(_db.cards_by_id["C38"])
	_assert_eq(c_map.get_target_mode(), "map_node", "C38 双层圆环自动识别为 map_node 指向模式")
	_cards.append(c_map)

	var sweep_card := PhysicalCardScript.new()
	_stage_root.add_child(sweep_card)
	for c_entry in _db.cards_list:
		var cd: Dictionary = c_entry
		var cid_s := String(cd.get("id", ""))
		sweep_card.set_compact_mode(false)
		sweep_card.setup_card(cd, {
			"playable": true,
			"effective_cost": maxi(0, int(cd.get("cost", 0)) - 2),
			"show_quote": true,
			"tokens": 2,
			"blue_ready": true,
			"daily_first_item_redeem_bonus": 2,
			"can_claim_daily_redeem_bonus": true
		})
		sweep_card.notification(CanvasItem.NOTIFICATION_DRAW)
		for blk in sweep_card._rule_blocks:
			_assert_true(blk.get("tp", null) == null, cid_s + " 标准牌面严禁残留文字段落")
			for crow in blk.get("chip_rows", []):
				for ch_raw in crow.get("items", []):
					var k_s := String((ch_raw as Dictionary).get("kind", ""))
					_assert_true(k_s != "pill_badge" and k_s != "other_tags", cid_s + " 标准牌面严禁出现汉字胶囊芯片")
		if String(cd.get("type", "")) == "blue":
			sweep_card.set_compact_mode(true)
			sweep_card.notification(CanvasItem.NOTIFICATION_DRAW)
			_assert_true(sweep_card._compact_paragraph == null, cid_s + " 紧凑蓝牌严禁回退文字段落")
	sweep_card.set_compact_mode(false)
	for r_entry in _db.roles_list:
		sweep_card.setup_role_card(r_entry as Dictionary, false)
		sweep_card.notification(CanvasItem.NOTIFICATION_DRAW)
	for t_entry in _db.talents_list:
		sweep_card.setup_talent_card(t_entry as Dictionary, false)
		sweep_card.notification(CanvasItem.NOTIFICATION_DRAW)
	sweep_card.queue_free()
	_assert_eq(_db.cards_list.size(), 235, "全量 235 张牌排版与绘制通过")
	_assert_eq(_db.roles_list.size(), 8, "全量 8 张角色卡排版与绘制通过")
	_assert_eq(_db.talents_list.size(), 14, "全量 14 张天赋卡排版与绘制通过")


func _test_hospital_map_board() -> void:
	_map_board = HospitalMapBoardScript.new()
	_map_board.position = Vector2(640.0, 340.0)
	_map_board.size = Vector2(620.0, 404.0)
	_stage_root.add_child(_map_board)

	_map_board.map_node_clicked.connect(func(nid: String) -> void:
		_clicked_nodes.append(nid)
	)
	_map_board.map_node_hovered.connect(func(nid: String, _gp: Vector2) -> void:
		_hovered_nodes.append(nid)
	)

	_map_board.sync_board_state({"o_nw": "p1", "o_ne": "p2"}, 5, 2, 4, [3])

	# 校验三态前线节点渲染（安静白色态 / 翠绿呼吸态 / 琥珀双层虚线瞄准态）
	_map_board.set_frontier_nodes(["o_n", "o_w"], false)
	_assert_true(not _map_board.is_can_afford_clue_scout(), "线索<4 前线安静态标记正确")
	_map_board.notification(CanvasItem.NOTIFICATION_DRAW)

	_map_board.set_frontier_nodes(["o_n", "o_w"], true)
	_assert_true(_map_board.is_can_afford_clue_scout(), "线索>=4 前线翠绿呼吸态标记正确")
	_map_board.notification(CanvasItem.NOTIFICATION_DRAW)

	_map_board.set_std_scout_mode(true, 16, 18)
	_assert_true(_map_board.is_std_scout_mode(), "std_scout 琥珀金双层虚线瞄准态开启成功")
	_map_board.set_selectable_nodes(["o_n", "m_nw"], 2)
	_map_board.notification(CanvasItem.NOTIFICATION_DRAW)
	_map_board.set_std_scout_mode(false)

	var pos_m_nw := _map_board.get_node_global_pos("m_nw")
	var pos_c_n := _map_board.get_node_global_pos("c_n")
	_assert_true(pos_m_nw.distance_to(pos_c_n) > 20.0, "地图节点全局坐标等比映射有效")

	var sel_list: Array[String] = ["m_nw", "o_n"]
	_map_board.set_selectable_nodes(sel_list, 2)
	_assert_eq(_map_board.get_node_at_global_pos(pos_m_nw), "m_nw", "合法目标节点磁吸命中")
	_assert_eq(_map_board.get_node_at_global_pos(pos_c_n), "", "非可选节点在瞄准态下不误吸附")

	var summary := _map_board.get_node_summary_text("m_nw")
	_assert_true(summary.find("测试室") >= 0 and summary.find("越权理智 -15") >= 0, "越权理智摘要准确")
	_assert_true(summary.find(String.chr(0xFF1B)) < 0 and summary.find(String.chr(0x003B)) < 0, "地图摘要严禁分号")

	var local_m_nw := _map_board.get_global_transform().affine_inverse() * pos_m_nw
	var motion_ev := InputEventMouseMotion.new()
	motion_ev.position = local_m_nw
	_map_board._gui_input(motion_ev)
	_assert_true(_hovered_nodes.has("m_nw"), "地图节点悬停信号触发")

	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	click_ev.position = local_m_nw
	_map_board._gui_input(click_ev)
	_assert_true(_clicked_nodes.has("m_nw"), "地图节点点击信号触发")


func _test_autonomy_mat_slots() -> void:
	var panel_ids := ["nurse", "kishimoto", "yangdai", "liulan", "teacher_ye", "sky_tree", "wooden_cabin"]
	for i in range(panel_ids.size()):
		var pid: String = panel_ids[i]
		var slot := AutonomyMatSlotScript.new()
		slot.position = Vector2(40.0 + float(i % 2) * 198.0, 340.0 + float(int(i / 2.0)) * 106.0)
		_stage_root.add_child(slot)
		slot.setup_panel(pid, {
			"seats": ["p1"] if i == 0 else (["p1", "p2"] if i == 1 else []),
			"cursor_index": mini(i, 6),
			"visited_today_by": "p1" if i == 0 else "",
			"animate": false
		})
		slot.mat_clicked.connect(func(clicked_id: String, _r: Rect2) -> void:
			_clicked_mats.append(clicked_id)
		)
		_assert_eq(slot.size, Vector2(186.0, 96.0), "AutonomyMatSlot 尺寸 186x96")
		_assert_eq(slot.get_panel_id(), pid, "话事人面板 ID 装配准确")
		slot.set_highlight("selectable" if i == 0 else "none")
		slot.set_cursor_index(mini(i + 2, 6), true)
		_mats.append(slot)

	var first_slot := _mats[0]
	var center_gp := first_slot.get_center_global_pos()
	_assert_true(center_gp.distance_to(first_slot.global_position + Vector2(93.0, 48.0)) < 1.0, "get_center_global_pos 精确")

	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(40.0, 30.0)
	first_slot._gui_input(mb)
	_assert_true(_clicked_mats.has("nurse"), "AutonomyMatSlot 点击信号触发")


func _test_bezier_arrow() -> void:
	_arrow = BezierArrowScript.new()
	_stage_root.add_child(_arrow)
	_arrow.show_arrow(Vector2(760.0, 860.0), Vector2(880.0, 500.0), true, "配餐走廊\n体力 +4")
	_assert_true(_arrow.is_active() and _arrow.is_locked(), "BezierArrow 锁定激活状态正常")
	_arrow._process(0.033)
	_arrow.hide_arrow()
	_assert_true(not _arrow.is_active(), "BezierArrow 隐藏状态正常")
	_arrow.show_arrow(Vector2(760.0, 860.0), Vector2(940.0, 480.0), true, "心感评估厅\n异能 +3")


func _test_hand_fan_geometry_and_interactions() -> void:
	_hand_fan = HandFanScript.new()
	_hand_fan.position = Vector2(480.0, 800.0)
	_hand_fan.size = Vector2(960.0, 260.0)
	_stage_root.add_child(_hand_fan)

	var shred_zone := Rect2(1680.0, 760.0, 200.0, 240.0)
	_hand_fan.set_shred_rect(shred_zone)

	_hand_fan.card_clicked.connect(func(cid: String, _gp: Vector2) -> void:
		_clicked_cards.append(cid)
	)
	_hand_fan.card_targeting_started.connect(func(cid: String, anchor: Vector2, mode: String) -> void:
		_target_started.append({"id": cid, "anchor": anchor, "mode": mode})
	)
	_hand_fan.card_targeting_updated.connect(func(_cid: String, _ptr: Vector2) -> void:
		_target_updated_count += 1
	)
	_hand_fan.card_targeting_released.connect(func(cid: String, ptr: Vector2) -> void:
		_target_released.append({"id": cid, "ptr": ptr})
	)
	_hand_fan.card_dropped_to_play.connect(func(cid: String, _gp: Vector2) -> void:
		_dropped_play.append(cid)
	)
	_hand_fan.card_dropped_to_discard.connect(func(cid: String) -> void:
		_dropped_discard.append(cid)
	)

	_hand_fan.set_amber_reminder_mode(true)
	_assert_true(_hand_fan.is_amber_reminder_mode(), "HandFan 琥珀提醒虚线模式开关生效")
	_hand_fan.notification(CanvasItem.NOTIFICATION_DRAW)
	_hand_fan.set_amber_reminder_mode(false)

	_hand_fan.set_hand_view_mode("fan", false)
	var single_pose := _hand_fan.compute_slot_rest_pose(0, 1, -1)
	_assert_true(absf(float(single_pose["rot"])) < 0.0001, "单张手牌旋转角为 0°")

	var pose_14_l := _hand_fan.compute_slot_rest_pose(0, 14, -1)
	var pose_14_r := _hand_fan.compute_slot_rest_pose(13, 14, -1)
	_assert_true(absf(rad_to_deg(float(pose_14_l["rot"])) + 9.36) < 0.05, "14 张手牌扇形左端 -9.36°")
	_assert_true(absf(rad_to_deg(float(pose_14_r["rot"])) - 9.36) < 0.05, "14 张手牌扇形右端 +9.36°")

	var base_left := _hand_fan.compute_slot_rest_pose(1, 5, -1)
	var base_mid := _hand_fan.compute_slot_rest_pose(2, 5, -1)
	var base_right := _hand_fan.compute_slot_rest_pose(3, 5, -1)

	var hov_left := _hand_fan.compute_slot_rest_pose(1, 5, 2)
	var hov_mid := _hand_fan.compute_slot_rest_pose(2, 5, 2)
	var hov_right := _hand_fan.compute_slot_rest_pose(3, 5, 2)

	_assert_true(absf((hov_left["center"] as Vector2).x - ((base_left["center"] as Vector2).x - 56.0)) < 0.05, "悬停时左邻牌左推 56px")
	_assert_true(absf((hov_right["center"] as Vector2).x - ((base_right["center"] as Vector2).x + 56.0)) < 0.05, "悬停时右邻牌右推 56px")
	_assert_true((hov_mid["center"] as Vector2).y < (base_mid["center"] as Vector2).y - 40.0, "悬停牌显著上抬")
	_assert_eq(hov_mid["scale"], Vector2(1.18, 1.18), "悬停牌缩放 1.18x")
	_assert_eq(int(hov_mid["z_index"]), 80, "悬停牌 z_index = 80")
	_assert_true(absf(float(hov_mid["rot"])) < 0.0001, "悬停牌旋转归零")

	var pose_22_mid := _hand_fan.compute_slot_rest_pose(11, 22, 11)
	var pose_22_nb := _hand_fan.compute_slot_rest_pose(10, 22, 11)
	_assert_true((pose_22_mid["center"] as Vector2).x - (pose_22_nb["center"] as Vector2).x > 100.0, "22 张手牌悬停时留出超过 100px 清晰视窗")

	_hand_fan.set_hand(["C03", "C38", "C08"])
	for _step in range(60):
		_hand_fan._process(0.016)

	var c03_pos := _hand_fan.get_card_global_pos("C03")
	_sim_mouse_button(c03_pos, true)
	_sim_mouse_button(c03_pos + Vector2(2.0, 1.0), false)
	_assert_true(_clicked_cards.has("C03"), "单击手牌发射 card_clicked")

	var c38_pos := _hand_fan.get_card_global_pos("C38")
	_sim_mouse_button(c38_pos, true)
	_sim_mouse_motion(Vector2(c38_pos.x, 700.0))
	_sim_mouse_motion(Vector2(880.0, 520.0))
	_sim_mouse_button(Vector2(880.0, 520.0), false)
	_assert_true(not _target_started.is_empty() and String(_target_started[0]["id"]) == "C38", "目标牌拖出触发 card_targeting_started")
	_assert_true(_target_updated_count >= 2, "目标牌移动持续触发 card_targeting_updated")
	_assert_true(not _target_released.is_empty() and String(_target_released[0]["id"]) == "C38", "目标牌松手触发 card_targeting_released")

	_sim_mouse_button(c03_pos, true)
	_sim_mouse_motion(Vector2(c03_pos.x, 660.0))
	_sim_mouse_button(Vector2(c03_pos.x, 660.0), false)
	_assert_true(_dropped_play.has("C03"), "普通牌拖入桌面松手触发 card_dropped_to_play")

	var c08_pos := _hand_fan.get_card_global_pos("C08")
	_sim_mouse_button(c08_pos, true)
	_sim_mouse_motion(Vector2(1760.0, 860.0))
	_sim_mouse_button(Vector2(1760.0, 860.0), false)
	_assert_true(_dropped_discard.has("C08"), "拖入碎纸区松手触发 card_dropped_to_discard")

	_hand_fan.deal_cards_from(Vector2(120.0, 880.0), ["C01", "C04"], 0.03)
	_assert_eq(_hand_fan.get_card_count(), 5, "deal_cards_from 增量错峰发牌数量准确")


func _sim_mouse_button(gpos: Vector2, is_pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = is_pressed
	ev.position = gpos
	ev.global_position = gpos
	_hand_fan._input(ev)


func _sim_mouse_motion(gpos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = gpos
	ev.global_position = gpos
	ev.velocity = Vector2(180.0, -240.0)
	_hand_fan._input(ev)


func _run_v247_full_scene_flow_verification() -> void:
	var exe_path := OS.get_executable_path()
	var proj_path := ProjectSettings.globalize_path("res://")
	var out_arr: Array = []
	var exit_code := OS.execute(
		exe_path,
		["--headless", "--path", proj_path, "res://tests/v247_full_flow_verify.tscn"],
		out_arr,
		true
	)
	var combined_out := ""
	for line_v in out_arr:
		combined_out += String(line_v)
	if not combined_out.strip_edges().is_empty():
		print(combined_out.strip_edges())
	_assert_eq(exit_code, 0, "v247_full_flow_verify.tscn 完整场景集成流返回码为 0")
	_assert_true(combined_out.contains("[PASS] v247_full_flow_verify"), "v247_full_flow_verify 输出完整 PASS 标记")
	_assert_true(not combined_out.contains("SCRIPT ERROR:"), "v247_full_flow_verify 全程零 SCRIPT ERROR")
	_assert_true(not combined_out.contains("[FAIL]"), "v247_full_flow_verify 全程零失败断言")


func _test_text_discipline_rules() -> void:
	var gd_paths := [
		"res://scripts/main_tabletop.gd",
		"res://scripts/core/game_db.gd",
		"res://scripts/core/game_engine.gd",
		"res://scripts/core/ai_bot.gd",
		"res://scripts/core/ai_hard_planner.gd",
		"res://scripts/core/ai_master_planner.gd",
		"res://scripts/core/match_telemetry.gd",
		"res://scripts/core/state_serializer.gd",
		"res://scripts/fx/procedural_audio.gd",
		"res://scripts/fx/vfx_director.gd",
		"res://scripts/fx/vfx_canvas_painters.gd",
		"res://scripts/ui/cards/physical_card.gd",
		"res://scripts/ui/cards/hand_fan.gd",
		"res://scripts/ui/cards/bezier_arrow.gd",
		"res://scripts/ui/board/hospital_map_board.gd",
		"res://scripts/ui/board/blue_tableau_dock.gd",
		"res://scripts/ui/board/autonomy_mat_slot.gd",
		"res://scripts/ui/board/right_tactical_rail.gd",
		"res://scripts/ui/board/top_tracks_bar.gd",
		"res://scripts/ui/board/tabletop_strips.gd",
		"res://scripts/ui/board/tabletop_trays.gd",
		"res://scripts/ui/hud/player_monitor_hud.gd",
		"res://scripts/ui/screens/deck_box_view.gd",
		"res://scripts/ui/screens/setup_draft_view.gd",
		"res://scripts/ui/screens/endgame_view.gd",
		"res://scripts/ui/screens/tutorial_overlay.gd",
		"res://scripts/ui/screens/quick_guide_overlay.gd",
		"res://scripts/ui/screens/codex_overlay.gd",
		"res://tests/ui_components_test.gd",
		"res://tests/v247_full_flow_verify.gd"
	]
	for p in gd_paths:
		var src := FileAccess.get_file_as_string(p)
		_assert_true(src.find(String.chr(0xFF1B)) < 0 and src.find(String.chr(0x003B)) < 0, p + " 源码零分号")
	var raw_gd_json := FileAccess.get_file_as_string("res://data/game_data.json")
	_assert_true(raw_gd_json.find(String.chr(0xFF1B)) < 0 and raw_gd_json.find(String.chr(0x003B)) < 0, "game_data.json 零分号")
	var test_cap_src := FileAccess.get_file_as_string("res://tests/capture_cards_v243_verify.gd")
	_assert_true(test_cap_src.find(String.chr(0xFF1B)) < 0 and test_cap_src.find(String.chr(0x003B)) < 0, "capture_cards_v243_verify.gd 零分号")
	var strips_src := FileAccess.get_file_as_string("res://scripts/ui/board/tabletop_strips.gd")
	var trays_src := FileAccess.get_file_as_string("res://scripts/ui/board/tabletop_trays.gd")
	var main_src := FileAccess.get_file_as_string("res://scripts/main_tabletop.gd")
	_assert_true(strips_src.contains("const COLLAPSED_H := 42.0"), "MilestonesAwardsPlaqueStrip 折叠高度严格锁定 42.0")
	_assert_true(strips_src.contains("const EXPANDED_H := 124.0"), "MilestonesAwardsPlaqueStrip 展开高度严格锁定 124.0")
	_assert_true(not strips_src.contains("开启资助") and not trays_src.contains("开启资助"), "全面清除出戏的开启资助字样")
	_assert_true(strips_src.contains("四项副资源库存") and trays_src.contains("四项副资源库存"), "sub_resources_stock 指标标签准确修正为四项副资源库存")
	_assert_true(main_src.contains("\"milestone_claimed\":") and main_src.contains("\"award_funded\":"), "main_tabletop 已实装里程碑与奖项点击飞分动画事件处理")
