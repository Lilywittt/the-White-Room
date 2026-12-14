extends SceneTree

## 《白屋 · 逃离圣心医院》核心规则引擎与智能对手无头自动化测试套件

var _passed_checks: int = 0
var _failed_checks: int = 0


func _init() -> void:
	print("============================================================")
	print("[WhiteRoom Headless Test] 启动核心规则引擎与 AI 对手全量自测")
	print("============================================================")

	_test_database_and_chapters()
	_test_dual_role_and_preview_parity()
	_test_payment_and_undo_guard()
	_test_roles_cards_panels_and_madness()
	_test_v21_features()
	_test_v242_milestones_awards_overhaul()
	_test_v243_asymmetric_snowball_primitives()
	_test_v246_bond_ecosystem_and_new_primitives()
	_test_v247_wall_bonus_tutorial_and_master_guards()
	_test_solo_full_matches()
	_test_vs_ai_full_matches()

	print("------------------------------------------------------------")
	print("[WhiteRoom Headless Test] 断言通过: %d, 失败: %d" % [_passed_checks, _failed_checks])
	print("============================================================")

	if _failed_checks > 0:
		quit(1)
	else:
		quit(0)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed_checks += 1
	else:
		_failed_checks += 1
		push_error("[ASSERT FAILED] " + msg)
		print("[ASSERT FAILED] " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed_checks += 1
	else:
		_failed_checks += 1
		var err: String = "%s (期望=%s, 实际=%s)" % [msg, str(expected), str(actual)]
		push_error("[ASSERT FAILED] " + err)
		print("[ASSERT FAILED] " + err)


func _verify_no_semicolons_in_logs(engine: WhiteRoomEngine, tag: String) -> void:
	var logs: Array = engine.state.get("logs", [])
	var semi_en: String = String.chr(59)
	var semi_zh: String = String.chr(65307)
	for line in logs:
		var s: String = String(line)
		if s.contains(semi_en) or s.contains(semi_zh):
			_assert_true(false, "%s 日志出现禁用分号: %s" % [tag, s])
			return
	_passed_checks += 1


func _verify_card_conservation(engine: WhiteRoomEngine, expected_total: int, tag: String) -> void:
	var seen: Dictionary = {}
	var total_counted: int = 0

	var all_zones: Array = []
	all_zones.append_array(engine.state["drawPile"])
	all_zones.append_array(engine.state["discardPile"])

	var prompt: Variant = engine.get_pending_prompt()
	if prompt != null:
		var pd: Dictionary = prompt
		var pk: String = String(pd.get("kind", ""))
		if pk == "peek_two_pick_one" or pk == "peek_buy_top":
			all_zones.append_array(pd.get("candidate_card_ids", []))

	for p in engine.state["players"]:
		all_zones.append_array(p["hand"])
		all_zones.append_array(p["inPlayGreens"])
		all_zones.append_array(p["inPlayBlues"])
		all_zones.append_array(p["settledEvents"])
		all_zones.append_array(p["draftPack"])
		all_zones.append_array(p["morningCandidates"])

	for cid in all_zones:
		var cs: String = String(cid)
		if not engine._cards_by_id.has(cs):
			continue
		total_counted += 1
		if seen.has(cs):
			_assert_true(false, "%s 发现重复卡牌 ID: %s" % [tag, cs])
			return
		seen[cs] = true

	_assert_eq(total_counted, expected_total, "%s 全场卡牌守恒校验" % tag)


func _test_database_and_chapters() -> void:
	print("-> [1/9] 校验 235 张模块化卡池、角色、天赋与面板加载...")
	var engine := WhiteRoomEngine.new()
	_assert_eq(engine._cards_list.size(), 235, "总卡牌数应为 235")
	_assert_eq(engine._roles_list.size(), 8, "总角色数应为 8")
	_assert_eq(engine._talents_list.size(), 14, "总天赋数应为 14")
	_assert_eq(engine._map_nodes_by_id.size(), 16, "地图节点总数应为 16")
	_assert_eq(engine._panels_by_id.size(), 7, "自主面板总数应为 7")
	_assert_eq(engine._milestones_by_id.size(), 8, "里程碑总数应为 8")
	_assert_eq(engine._awards_by_id.size(), 8, "奖项总数应为 8")
	var raw_db_txt: String = FileAccess.get_file_as_string("res://data/game_data.json")
	_assert_true(not raw_db_txt.contains(String.chr(59)) and not raw_db_txt.contains(String.chr(65307)), "game_data.json 严禁包含任何中英文分号")
	var raw_db_json: Dictionary = JSON.parse_string(raw_db_txt)
	_assert_eq(String(raw_db_json.get("version", "")), "2.4.7", "数据包版本应为 2.4.7")
	var ms_stock_def: Dictionary = engine._milestones_by_id.get("ms_stock", {})
	_assert_eq(int(ms_stock_def.get("targetValue", 0)), 20, "暗藏机锋 ms_stock 双人门槛应为 20")
	_assert_eq(int(ms_stock_def.get("soloTargetValue", 0)), 22, "暗藏机锋 ms_stock 单人门槛应为 22")
	var name_seen: Dictionary = {}
	for c_raw in engine._cards_list:
		var c_d: Dictionary = c_raw
		var nm: String = String(c_d.get("name", ""))
		_assert_true(not name_seen.has(nm), "卡名唯一无重名: " + nm)
		name_seen[nm] = true
		_assert_true(String(c_d.get("memoryQuote", "")).strip_edges() != "", String(c_d["id"]) + " 必须拥有故事短句")
	_assert_eq(int(engine._balance.get("activeMilestonesPerMatch", 0)), 5, "每局激活里程碑数应为 5")
	_assert_eq(int(engine._balance.get("activeAwardsPerMatch", 0)), 5, "每局激活奖项数应为 5")
	var raw_costs: Array = engine._balance.get("awardFundStaminaCosts", [])
	var int_costs: Array[int] = []
	for rc in raw_costs:
		int_costs.append(int(rc))
	_assert_eq(int_costs, [6, 9, 12], "奖项阶梯锁定体力费应为 6/9/12")
	_assert_eq(engine._get_solo_rank(124, true), "S", "单人 124 分应达 S 级")
	_assert_eq(engine._get_solo_rank(123, true), "A", "单人 123 分应为 A 级")
	_assert_eq(engine._get_solo_rank(108, true), "A", "单人 108 分应达 A 级")
	_assert_eq(engine._get_solo_rank(107, true), "B", "单人 107 分应为 B 级")
	_assert_eq(engine._get_solo_rank(92, true), "B", "单人 92 分应达 B 级")
	_assert_eq(engine._get_solo_rank(91, true), "C", "单人 91 分应为 C 级")

	engine.start_new_match("solo", [], false, 42)
	var base_total: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
	_assert_eq(base_total, 105, "仅基础包卡池应为 105 张")

	engine.start_new_match("solo", ["s1_standard"], false, 42)
	var s1_total: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
	_assert_eq(s1_total, 195, "第一卷六幕标准卡池应为 195 张")

	engine.start_new_match("solo", ["all"], false, 42)
	var full_total: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
	_assert_eq(full_total, 235, "全扩展卡池应为 235 张")


func _test_dual_role_and_preview_parity() -> void:
	print("-> [2/6] 校验双角色合流公式、四舍五入理智、代数和属性与实时预览一致性...")
	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], true, 2027)
	_assert_eq(bool(engine.state["dual_role"]), true, "双角色标记应开启")

	var p1: Dictionary = engine.get_player("p1")
	_assert_eq((p1["draftedRoles"] as Array).size(), 5, "单人双角色模式应发 5 名候选角色")

	p1["draftedRoles"] = ["R01", "R02", "R03", "R04", "R05"]
	p1["draftedTalents"] = ["T01", "T02", "T03", "T05"]

	var fail_single: Dictionary = engine.confirm_setup_loadout("p1", ["R01"], ["T01", "T02"], [])
	_assert_eq(bool(fail_single["ok"]), false, "双角色模式只选 1 名角色应被拒绝")

	# R01(理智62) + R02(理智70) = 132 / 2 = 66
	var prev_odd: Dictionary = engine.preview_setup_loadout("p1", ["R01", "R02"], ["T02", "T03"], [])
	_assert_eq(int(prev_odd["sanity"]), 66, "双角色理智算术平均应为 66")

	p1["draftedRoles"] = ["R01", "R02", "R03", "R04", "R08"]
	# R04(体质-1) + R08(体质+1) 正反顺序代数和均应为 0
	var prev_ab: Dictionary = engine.preview_setup_loadout("p1", ["R04", "R08"], ["T02", "T03"], [])
	var prev_ba: Dictionary = engine.preview_setup_loadout("p1", ["R08", "R04"], ["T02", "T03"], [])
	_assert_eq(int((prev_ab["attributes"] as Dictionary)["physique"]), 0, "R04+R08 体质代数和应为 0")
	_assert_eq(int((prev_ba["attributes"] as Dictionary)["physique"]), 0, "R08+R04 体质代数和应为 0")

	var keep_two: Array = (p1["draftedCards"] as Array).slice(0, 2)
	var prev_r12: Dictionary = engine.preview_setup_loadout("p1", ["R01", "R02"], ["T01", "T02"], keep_two)
	var conf_res: Dictionary = engine.confirm_setup_loadout("p1", ["R01", "R02"], ["T01", "T02"], keep_two)
	_assert_eq(bool(conf_res["ok"]), true, "双角色确认选配应成功")
	_assert_eq(engine.get_phase(), "day_action", "确认选配后应进入日间阶段")

	var p1_after: Dictionary = engine.get_player("p1")
	_assert_eq(int(p1_after["sanity"]), int(prev_r12["sanity"]), "确认后理智应与预览完全一致")
	_assert_eq(int((p1_after["resources"] as Dictionary)["stamina"]), int(prev_r12["remaining_stamina"]), "确认后体力应与预览完全一致")
	_assert_eq(int((p1_after["attributes"] as Dictionary)["compute"]), 3, "单小伊+心灵光晕算力应为 3")


func _test_payment_and_undo_guard() -> void:
	print("-> [3/6] 校验混合抵扣支付计算与安全撤回守卫（Undo Guard）...")
	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], false, 8848)
	var p1: Dictionary = engine.get_player("p1")
	p1["draftedRoles"] = ["R04", "R01", "R02", "R05"]
	p1["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	engine.confirm_setup_loadout("p1", ["R04"], ["T01", "T02"], [])
	_assert_eq(engine.can_undo(), false, "刚进入第 1 天时撤回栈应为空")

	var p1_live: Dictionary = engine.get_player("p1")
	(p1_live["resources"] as Dictionary)["stamina"] = 40
	(p1_live["resources"] as Dictionary)["psy"] = 4
	(p1_live["resources"] as Dictionary)["clue"] = 8
	p1_live["hand"] = ["C01", "C31"]

	var pay_info: Dictionary = engine.compute_payment_plan("p1", "C01", 2, 0)
	_assert_eq(bool(pay_info["ok"]), true, "C01 用 2 异能混合支付校验应通过")
	var play_res: Dictionary = engine.play_card("p1", "C01", pay_info)
	_assert_eq(bool(play_res["ok"]), true, "打出无随机蓝牌 C01 应成功")
	_assert_eq(engine.can_undo(), true, "无抽牌蓝牌操作应允许安全撤回")

	var evs: Array[Dictionary] = engine.pop_visual_events()
	_assert_true(not evs.is_empty(), "打出卡牌后应产生前端视觉事件")

	var undo_res: Dictionary = engine.undo()
	_assert_eq(bool(undo_res["ok"]), true, "执行撤回应成功")
	_assert_eq(engine.can_undo(), false, "撤回后栈应清空")
	_assert_eq(int((engine.get_player("p1")["resources"] as Dictionary)["stamina"]), 40, "撤回后体力应恢复为 40")
	_assert_eq((engine.get_player("p1")["inPlayBlues"] as Array).size(), 0, "撤回后在场蓝牌应恢复为空")

	# 复合确定性子步骤：花 4 线索探路 -> 点选不摸牌节点 o_nw，单次撤回完整回退
	var adv_res: Dictionary = engine.advance_route_with_clues("p1")
	_assert_eq(bool(adv_res["ok"]), true, "花线索探路发起成功")
	_assert_eq(String(engine.get_pending_prompt()["kind"]), "light_map_node", "应进入点选地图节点子步骤")
	_assert_eq(engine.can_undo(), true, "确定性子步骤期间应可撤回")

	var lit_res: Dictionary = engine.resolve_pending_prompt({"node_id": "o_nw"})
	_assert_eq(bool(lit_res["ok"]), true, "点选配餐走廊 o_nw 成功")
	_assert_eq(engine.can_undo(), true, "未触发摸牌的地图点亮完成后仍应可撤回")

	engine.undo()
	_assert_eq(int((engine.get_player("p1")["resources"] as Dictionary)["clue"]), 8, "单次撤回应退回花线索探路前的 8 点线索")
	_assert_eq((engine.state["mapNodeOwners"] as Dictionary).has("o_nw"), false, "撤回后 o_nw 应恢复未点亮")

	# 点选带摸牌奖励的 o_n：触碰抽牌堆后立即锁定清空撤回栈
	engine.advance_route_with_clues("p1", "o_nw")
	_assert_eq(engine.can_undo(), true, "点亮 o_nw 可撤回")
	engine.advance_route_with_clues("p1", "o_n")
	_assert_eq(engine.can_undo(), false, "点亮摸牌节点 o_n 后应立即清空全部撤回栈")

	# 发动珂珂主动技能看牌顶：立即锁定不可撤回
	var keke_act: Dictionary = engine.activate_role_action("p1", "R04")
	_assert_eq(bool(keke_act["ok"]), true, "珂珂主动技能发动成功")
	_assert_eq(String(engine.get_pending_prompt()["kind"]), "peek_two_pick_one", "应弹出二选一看牌顶子步骤")
	_assert_eq(engine.can_undo(), false, "偷看牌堆顶后禁止撤回")
	var top_cand: String = String(engine.get_pending_prompt()["candidate_card_ids"][0])
	engine.resolve_pending_prompt({"card_id": top_cand})
	_assert_eq(engine.get_pending_prompt(), null, "完成二选一后子步骤清空")


func _test_roles_cards_panels_and_madness() -> void:
	print("-> [4/6] 校验角色被动、叶老师独占席位、红牌隔离与疯狂限制...")
	var engine := WhiteRoomEngine.new()
	var bot := WhiteRoomAiBot.new()
	engine.start_new_match("pvp", ["all"], false, 3030)

	while engine.get_phase() != "setup_select":
		var pid: String = engine.get_active_player_id()
		bot.step_ai(engine, pid)

	var p1_s: Dictionary = engine.get_player("p1")
	var p2_s: Dictionary = engine.get_player("p2")
	p1_s["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	p2_s["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	engine.confirm_setup_loadout("p1", [p1_s["draftedRoles"][0]], ["T01", "T02"], [])
	engine.confirm_setup_loadout("p2", [p2_s["draftedRoles"][0]], ["T01", "T02"], [])

	(engine.get_player("p1")["resources"] as Dictionary)["trust"] = 20
	(engine.get_player("p2")["resources"] as Dictionary)["trust"] = 20

	_assert_eq(bool(engine.build_panel_seat("p1", "teacher_ye")["ok"]), true, "P1 建立叶老师常驻席位成功")
	var dup_ye: Dictionary = engine.build_panel_seat("p1", "teacher_ye")
	_assert_eq(bool(dup_ye["ok"]), false, "无双席被动时拒绝同玩家重复放置叶老师第 2 席")
	_assert_eq(bool(engine.build_panel_seat("p1", "kishimoto")["ok"]), true, "P1 建立岸本关系成功")
	_assert_eq(engine.get_active_player_id(), "p2", "P1 满 2 动后应自动切换至 P2")

	var share_ye: Dictionary = engine.build_panel_seat("p2", "teacher_ye")
	_assert_eq(bool(share_ye["ok"]), true, "叶老师 3 席开放允许 P2 共享建立关系")
	_assert_eq(bool(engine.build_panel_seat("p2", "kishimoto")["ok"]), true, "岸本第 2 席允许 P2 共享建立关系")

	# 验证疯狂状态限制与冥想恢复
	engine.pass_turn("p2")
	(engine.state["tracks"] as Dictionary)["chaos"] = 3
	var p1_mad: Dictionary = engine.get_player("p1")
	p1_mad["sanity"] = 0
	(p1_mad["resources"] as Dictionary)["stamina"] = 50
	p1_mad["hand"] = ["C08"]

	var play_chk: Dictionary = engine.can_play_card("p1", "C08")
	_assert_eq(bool(play_chk["ok"]), false, "疯狂状态应禁止打牌")
	_assert_true(not String(play_chk["reason"]).contains(String.chr(59)), "提示原因不含分号")

	var med_res: Dictionary = engine.perform_standard_action("p1", "meditate")
	_assert_eq(bool(med_res["ok"]), true, "疯狂状态允许执行冥想标准行动")
	_assert_true(int(engine.get_player("p1")["sanity"]) > 0, "冥想后理智应大于 0")

	var red_res: Dictionary = engine.play_card("p1", "C08")
	_assert_eq(bool(red_res["ok"]), true, "恢复理智后可正常打出红牌 C08")
	_assert_true((engine.get_player("p1")["settledEvents"] as Array).has("C08"), "红牌应进入个人已结算事件区")
	_assert_true(not (engine.state["discardPile"] as Array).has("C08"), "红牌绝不进入公共弃牌堆")
	_verify_no_semicolons_in_logs(engine, "角色与疯狂测试")


func _test_v21_features() -> void:
	print("-> [4.5/6] 校验 v2.1.0 花体力交谈、二十张以上批量弃牌与门槛满足态...")
	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], false, 2026)
	var p0: Dictionary = engine.get_player("p1")
	p0["draftedRoles"] = ["R04", "R02", "R05", "R06"]
	p0["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	var setup_res: Dictionary = engine.confirm_setup_loadout("p1", ["R04"], ["T01", "T02"], [])
	_assert_eq(bool(setup_res["ok"]), true, "v2.1.0 测试开局选配应正常进入白天行动阶段")

	var p1: Dictionary = engine.get_player("p1")
	(p1["resources"] as Dictionary)["opp"] = 0
	(p1["resources"] as Dictionary)["trust"] = 0
	(p1["resources"] as Dictionary)["stamina"] = 25
	p1["sanity"] = 85

	var info_pan: Dictionary = engine.get_panel_action_info("p1", "yangdai")
	_assert_eq(bool(info_pan["can_visit_stamina"]), true, "无机会与信任度时仍可花体力与话事人交谈")
	var sta_before: int = int((engine.get_player("p1")["resources"] as Dictionary)["stamina"])
	var talk_res: Dictionary = engine.visit_autonomy_panel("p1", "yangdai", "stamina")
	_assert_eq(bool(talk_res["ok"]), true, "花 8 体力交谈应正常结算")
	var sta_after: int = int((engine.get_player("p1")["resources"] as Dictionary)["stamina"])
	_assert_eq(sta_before - sta_after, 8, "花体力交谈应准确扣除 8 点体力")

	var req_card_id: String = ""
	var req_min_san: int = 15
	for c_id in engine._cards_by_id.keys():
		var c_def: Dictionary = engine._cards_by_id[c_id]
		var rq: Dictionary = c_def.get("requirements", {})
		if int(rq.get("minSanity", 0)) >= 15 and rq.size() == 1:
			req_card_id = String(c_id)
			req_min_san = int(rq["minSanity"])
			break
	_assert_true(req_card_id != "", "卡池中应存在单条理智门槛牌")

	var p1_chk: Dictionary = engine.get_player("p1")
	p1_chk["hand"] = [req_card_id]
	p1_chk["sanity"] = maxi(90, req_min_san + 5)
	(p1_chk["resources"] as Dictionary)["stamina"] = 50
	var met_chk: Dictionary = engine.can_play_card("p1", req_card_id)
	_assert_eq(bool(met_chk.get("req_met", false)), true, "理智满足门槛时 req_met 应为 true")
	p1_chk["sanity"] = maxi(1, req_min_san - 5)
	var unmet_chk: Dictionary = engine.can_play_card("p1", req_card_id)
	_assert_eq(bool(unmet_chk.get("req_met", true)), false, "理智低于门槛时 req_met 应为 false")
	p1_chk["sanity"] = 90

	var big_hand: Array = []
	for idx in range(1, 23):
		big_hand.append("C%02d" % idx)
	p1_chk["hand"] = big_hand.duplicate()
	var sta_pre_disc: int = int((p1_chk["resources"] as Dictionary)["stamina"])
	var disc_20: Array = big_hand.slice(0, 20)
	var batch_res: Dictionary = engine.perform_batch_discard_cards("p1", disc_20)
	_assert_eq(bool(batch_res["ok"]), true, "批量舍弃 20 张手牌应一次成功")
	var p1_post: Dictionary = engine.get_player("p1")
	_assert_eq((p1_post["hand"] as Array).size(), 2, "22 张手牌批量弃置 20 张后应剩余 2 张")
	_assert_eq(int((p1_post["resources"] as Dictionary)["stamina"]) - sta_pre_disc, 20, "批量弃置 20 张手牌应获得 20 点体力")
	_verify_no_semicolons_in_logs(engine, "v2.1.0 专项测试")


func _test_v242_milestones_awards_overhaul() -> void:
	print("-> [4.8/6] 校验 v2.4.2 八选五独立抽样、四项新指标、阶梯费用与开启者守擂破平...")
	var eng_a := WhiteRoomEngine.new()
	eng_a.start_new_match("solo", ["all"], false, 4242)
	var eng_b := WhiteRoomEngine.new()
	eng_b.start_new_match("solo", ["all"], false, 4242)

	var act_ms_a: Array = eng_a.state.get("activeMilestoneIds", [])
	var act_aw_a: Array = eng_a.state.get("activeAwardIds", [])
	_assert_eq(act_ms_a.size(), 5, "开局应从 8 项里程碑中抽出 5 项")
	_assert_eq(act_aw_a.size(), 5, "开局应从 8 项奖项中抽出 5 项")
	_assert_eq(act_ms_a, eng_b.state.get("activeMilestoneIds", []), "同种子激活里程碑序列完全确定")
	_assert_eq(act_aw_a, eng_b.state.get("activeAwardIds", []), "同种子激活奖项序列完全确定")
	_assert_eq(eng_a.state["drawPile"], eng_b.state["drawPile"], "独立派生子种子不干扰主牌堆洗牌序列")
	_assert_eq(eng_a.get_milestones_status("p1").size(), 5, "get_milestones_status 仅返回本局激活的 5 项")
	_assert_eq(eng_a.get_awards_status("p1").size(), 5, "get_awards_status 仅返回本局激活的 5 项")

	var ms_seen: Dictionary = {}
	for mid in act_ms_a:
		_assert_true(eng_a._milestones_by_id.has(String(mid)) and not ms_seen.has(String(mid)), "抽样里程碑 ID 合法且无重复")
		ms_seen[String(mid)] = true
	var aw_seen: Dictionary = {}
	for aid in act_aw_a:
		_assert_true(eng_a._awards_by_id.has(String(aid)) and not aw_seen.has(String(aid)), "抽样奖项 ID 合法且无重复")
		aw_seen[String(aid)] = true

	var distinct_ms_signatures: Dictionary = {}
	var distinct_aw_signatures: Dictionary = {}
	for sd in range(1, 13):
		var tmp_e := WhiteRoomEngine.new()
		tmp_e.start_new_match("vs_ai", ["all"], false, 7000 + sd * 37)
		distinct_ms_signatures["|".join(PackedStringArray(tmp_e.state["activeMilestoneIds"]))] = true
		distinct_aw_signatures["|".join(PackedStringArray(tmp_e.state["activeAwardIds"]))] = true
	_assert_true(distinct_ms_signatures.size() >= 4, "不同种子应抽出多样化的 5 项里程碑组合")
	_assert_true(distinct_aw_signatures.size() >= 4, "不同种子应抽出多样化的 5 项奖项组合")

	# 旧存档无 activeMilestoneIds / activeAwardIds 字段时自动兜底全部 8+8 项
	var legacy_bundle: Dictionary = JSON.parse_string(JSON.stringify(eng_a.export_canonical_bundle(0)["canonical_state"]))
	legacy_bundle.erase("activeMilestoneIds")
	legacy_bundle.erase("activeAwardIds")
	var eng_legacy := WhiteRoomEngine.new()
	_assert_eq(eng_legacy.load_canonical_state(legacy_bundle), true, "缺省 5+5 字段的旧存档可无损加载")
	_assert_eq(eng_legacy.get_milestones_status("p1").size(), 8, "旧存档里程碑兜底显示全部 8 项")
	_assert_eq(eng_legacy.get_awards_status("p1").size(), 8, "旧存档奖项兜底显示全部 8 项")

	# 构造双人日间状态，校验 4 项新指标、里程碑 6 分、奖项 [6, 9, 12] 阶梯费与开启者守擂破平
	var eng := WhiteRoomEngine.new()
	var bot := WhiteRoomAiBot.new()
	eng.start_new_match("vs_ai", ["all"], false, 5150)
	while eng.get_phase() != "setup_select":
		bot.step_ai(eng, eng.get_active_player_id())
	var ps1: Dictionary = eng.get_player("p1")
	var ps2: Dictionary = eng.get_player("p2")
	ps1["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	ps2["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	eng.confirm_setup_loadout("p1", [String((ps1["draftedRoles"] as Array)[0])], ["T01", "T02"], [])
	eng.confirm_setup_loadout("p2", [String((ps2["draftedRoles"] as Array)[0])], ["T01", "T02"], [])

	var red_bond_cid: String = ""
	var red_sanity_cid: String = ""
	for raw_c in eng._cards_list:
		var cd: Dictionary = raw_c
		if String(cd.get("type", "")) == "red":
			var ctgs: Array = cd.get("tags", [])
			if red_bond_cid == "" and ctgs.has("bond"):
				red_bond_cid = String(cd["id"])
			if red_sanity_cid == "" and (ctgs.has("sanity") or ctgs.has("freedom")):
				red_sanity_cid = String(cd["id"])

	var s: Dictionary = eng._clone_canonical_state(eng.state)
	s["phase"] = "day_action"
	s["day"] = 5
	s["pendingPrompt"] = null
	s["deferredQueue"] = []
	s["activeMilestoneIds"] = eng._get_all_milestone_ids()
	s["activeAwardIds"] = eng._get_all_award_ids()
	s["activePlayerIndex"] = 0
	# o_n + o_ne + m_n 共 3 处院内房间，搭配 2 处院外坐标 -> 合计 5 处节点
	s["mapNodeOwners"] = {"o_n": "p1", "o_ne": "p1", "m_n": "p1"}
	s["activeOutsideNodeIds"] = ["out_yueting_customs", "out_wutong_ridge", "out_xingluo_pier", "out_qianling_city"]
	s["outsideNodeOwners"] = {"out_yueting_customs": "p1", "out_wutong_ridge": "p1"}

	var p1_m: Dictionary = (s["players"] as Array)[0]
	var p2_m: Dictionary = (s["players"] as Array)[1]
	p1_m["roleId"] = "R01"
	p1_m["roleIds"] = ["R01"]
	p1_m["talentIds"] = []
	p1_m["inPlayGreens"] = []
	p1_m["inPlayBlues"] = []
	p1_m["settledEvents"] = []
	if red_bond_cid != "":
		(p1_m["settledEvents"] as Array).append(red_bond_cid)
	if red_sanity_cid != "" and red_sanity_cid != red_bond_cid:
		(p1_m["settledEvents"] as Array).append(red_sanity_cid)
	p1_m["hand"] = ["C01", "C08"]
	p1_m["bonusTags"] = [
		"bond", "bond", "bond", "bond", "bond", "bond", "bond", "bond", "bond", "bond",
		"sanity", "sanity", "sanity", "sanity", "sanity", "sanity", "sanity",
		"freedom", "freedom", "freedom", "freedom", "freedom", "freedom",
		"truth", "truth", "truth", "truth"
	]
	(p1_m["resources"] as Dictionary)["stamina"] = 60
	p1_m["actionsTakenThisTurn"] = 0

	p2_m["roleId"] = "R01"
	p2_m["roleIds"] = ["R01"]
	p2_m["talentIds"] = []
	p2_m["inPlayGreens"] = []
	p2_m["inPlayBlues"] = []
	p2_m["settledEvents"] = ["C08", "C15", "C22"]
	p2_m["bonusTags"] = ["truth", "truth", "truth", "truth"]
	(p2_m["resources"] as Dictionary)["stamina"] = 60
	p2_m["actionsTakenThisTurn"] = 0

	(s["autonomyPanels"]["nurse"] as Dictionary)["seats"] = ["p1", "p2"]
	(s["autonomyPanels"]["kishimoto"] as Dictionary)["seats"] = ["p1", "p2"]
	eng._set_state(s)

	var base_r01_tags: Dictionary = {}
	for tg in (eng._roles_by_id["R01"].get("tags", []) as Array):
		var tks: String = String(tg)
		base_r01_tags[tks] = int(base_r01_tags.get(tks, 0)) + 1

	var expected_bond_tags: int = 10 + int(base_r01_tags.get("bond", 0))
	var expected_sf_tags: int = 13 + int(base_r01_tags.get("sanity", 0)) + int(base_r01_tags.get("freedom", 0))

	var ms_map: Dictionary = {}
	for m in eng.get_milestones_status("p1"):
		ms_map[String(m["id"])] = m
	_assert_eq(int(ms_map["ms_route"]["current_value"]), 5, "total_lit_and_outside_nodes 准确合计 3 院内 + 2 院外 = 5")
	_assert_eq(int(ms_map["ms_route"]["target_value"]), 5, "双人 ms_route 门槛应为 5")
	_assert_eq(int(ms_map["ms_route"]["vp"]), 6, "里程碑分值应升至 6 分")
	_assert_eq(bool(ms_map["ms_route"]["can_claim"]), true, "达到 5 处节点时可宣告摸清外围")

	var expected_inner_vp: int = (
		int(eng._map_nodes_by_id["o_n"].get("vp", 0))
		+ int(eng._map_nodes_by_id["o_ne"].get("vp", 0))
		+ int(eng._map_nodes_by_id["m_n"].get("vp", 0))
	)
	var expected_out_vp: int = (
		int(eng._outside_nodes_by_id["out_yueting_customs"].get("vp", 0))
		+ int(eng._outside_nodes_by_id["out_wutong_ridge"].get("vp", 0))
	)
	var aw_map: Dictionary = {}
	for a in eng.get_awards_status("p1"):
		aw_map[String(a["id"])] = a
	_assert_eq(int(aw_map["aw_inner"]["current_value"]), expected_inner_vp + expected_out_vp, "map_total_vp 准确合计院内与院外地图因果力总和")
	_assert_eq(int(aw_map["aw_bond"]["current_value"]), expected_bond_tags, "bond_tags 仅计在场常驻羁绊标且无硬顶")
	_assert_eq(int(aw_map["aw_sanity"]["current_value"]), expected_sf_tags, "sanity_freedom_tags 准确合计常驻理智与自由标且不含红牌")
	_assert_eq(int(aw_map["aw_truth"]["first_place_vp"]), 6, "奖项第一名分值应升至 6 分")

	# 宣告里程碑 ms_route：扣 8 体力，产生带 vp=6 的 milestone_claimed 视觉事件
	eng.pop_visual_events()
	var cl_res: Dictionary = eng.claim_milestone("p1", "ms_route")
	_assert_eq(bool(cl_res["ok"]), true, "P1 宣告摸清外围里程碑成功")
	var cl_evs: Array[Dictionary] = eng.pop_visual_events()
	var found_ms_ev: bool = false
	for ev in cl_evs:
		if String(ev.get("type", "")) == "milestone_claimed" and String(ev.get("milestone_id", "")) == "ms_route":
			found_ms_ev = int(ev.get("vp", 0)) == 6
	_assert_true(found_ms_ev, "宣告里程碑产生携带 vp=6 的 milestone_claimed 飞分事件")
	_assert_eq(int(eng.compute_score_breakdown("p1")["milestone_vp"]), 6, "宣告 1 项里程碑计入 6 点因果力")

	# 锁定第 1 项奖项 aw_truth（P1 开启，费用 6 体力）-> P1 满 2 动自动轮到 P2
	var sta_p1_pre_aw1: int = int((eng.get_player("p1")["resources"] as Dictionary)["stamina"])
	var f1_res: Dictionary = eng.fund_award("p1", "aw_truth")
	_assert_eq(bool(f1_res["ok"]), true, "P1 锁定第 1 项奖项 aw_truth 成功")
	_assert_eq(sta_p1_pre_aw1 - int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 6, "第 1 项奖项准确扣除 6 点体力")
	var aw_evs: Array[Dictionary] = eng.pop_visual_events()
	var found_aw_ev: bool = false
	for ev in aw_evs:
		if String(ev.get("type", "")) == "award_funded" and String(ev.get("award_id", "")) == "aw_truth":
			found_aw_ev = int(ev.get("vp", 0)) == 6
	_assert_true(found_aw_ev, "锁定奖项产生携带 vp=6 的 award_funded 飞分事件")
	_assert_eq(eng.get_active_player_id(), "p2", "P1 完成 2 动后自动移交 P2")

	# P2 锁定第 2 项奖项 aw_seats（P2 开启，费用 9 体力）与第 3 项奖项 aw_events（P2 开启，费用 12 体力）
	var sta_p2_pre_aw2: int = int((eng.get_player("p2")["resources"] as Dictionary)["stamina"])
	var f2_res: Dictionary = eng.fund_award("p2", "aw_seats")
	_assert_eq(bool(f2_res["ok"]), true, "P2 锁定第 2 项奖项 aw_seats 成功")
	_assert_eq(sta_p2_pre_aw2 - int((eng.get_player("p2")["resources"] as Dictionary)["stamina"]), 9, "第 2 项奖项准确扣除 9 点体力")

	var sta_p2_pre_aw3: int = int((eng.get_player("p2")["resources"] as Dictionary)["stamina"])
	var f3_res: Dictionary = eng.fund_award("p2", "aw_events")
	_assert_eq(bool(f3_res["ok"]), true, "P2 锁定第 3 项奖项 aw_events 成功")
	_assert_eq(sta_p2_pre_aw3 - int((eng.get_player("p2")["resources"] as Dictionary)["stamina"]), 12, "第 3 项奖项准确扣除 12 点体力")

	var f4_res: Dictionary = eng.fund_award("p1", "aw_inner")
	_assert_eq(bool(f4_res["ok"]), false, "超出 3 项上限后禁止继续锁定第 4 项奖项")

	# 核对开启者守擂破平铁律：
	# 1) aw_truth 由 P1 开启，双方 truth_tags 并列第一且 > 0 -> P1 守擂独得 6 分，P2 未超得 0 分
	# 2) aw_seats 由 P2 开启，双方 autonomy_seats 并列 2:2 -> P2 守擂独得 6 分，P1 未超得 0 分
	# 3) aw_events 由 P2 开启，P2 事件数 3 > P1 事件数 -> P2 第一独得 6 分，P1 未得 0 分
	var sc_p1: Dictionary = eng.compute_score_breakdown("p1")
	var sc_p2: Dictionary = eng.compute_score_breakdown("p2")
	_assert_eq(int(sc_p1["award_vp"]), 6, "P1 守擂成功独得 1 项并列奖项的 6 分")
	_assert_eq(int(sc_p2["award_vp"]), 12, "P2 守擂 1 项 + 独赢 1 项共得 12 分")

	var p1_aw_det: Dictionary = {}
	for ad in sc_p1["award_details"]:
		p1_aw_det[String(ad["id"])] = ad
	var p2_aw_det: Dictionary = {}
	for ad in sc_p2["award_details"]:
		p2_aw_det[String(ad["id"])] = ad

	_assert_eq(String(p1_aw_det["aw_truth"]["rank_label"]), "守擂", "P1 在自开奖项并列时标记为守擂")
	_assert_eq(int(p1_aw_det["aw_truth"]["vp"]), 6, "P1 守擂独得全额 6 分")
	_assert_eq(String(p2_aw_det["aw_truth"]["rank_label"]), "未超", "P2 未超越开奖者时标记为未超")
	_assert_eq(int(p2_aw_det["aw_truth"]["vp"]), 0, "P2 未超越开奖者得 0 分")

	_assert_eq(String(p2_aw_det["aw_seats"]["rank_label"]), "守擂", "P2 在自开奖项并列时标记为守擂")
	_assert_eq(int(p2_aw_det["aw_seats"]["vp"]), 6, "P2 守擂独得全额 6 分")
	_assert_eq(String(p1_aw_det["aw_seats"]["rank_label"]), "未超", "P1 未超越开奖者 P2 时标记为未超")
	_assert_eq(int(p1_aw_det["aw_seats"]["vp"]), 0, "P1 未超越开奖者 P2 得 0 分")

	# 额外校验：非开启者反超开启者时独得 6 分，0:0 并列时双方均得 0 分，第三方开奖双方并列时平分 3 分
	var s2: Dictionary = eng._clone_canonical_state(eng.state)
	(s2["players"] as Array)[0]["settledEvents"] = ["C08", "C15", "C22", "C29"]
	(s2["autonomyPanels"]["nurse"] as Dictionary)["seats"] = []
	(s2["autonomyPanels"]["kishimoto"] as Dictionary)["seats"] = []
	s2["fundedAwards"] = [
		{"awardId": "aw_events", "fundedByPlayerId": "p2"},
		{"awardId": "aw_seats", "fundedByPlayerId": "p1"},
		{"awardId": "aw_truth", "fundedByPlayerId": "p3"}
	]
	eng._set_state(s2)
	var sc2_p1: Dictionary = eng.compute_score_breakdown("p1")
	var sc2_p2: Dictionary = eng.compute_score_breakdown("p2")
	var det2_p1: Dictionary = {}
	for ad in sc2_p1["award_details"]:
		det2_p1[String(ad["id"])] = ad
	var det2_p2: Dictionary = {}
	for ad in sc2_p2["award_details"]:
		det2_p2[String(ad["id"])] = ad
	_assert_eq(int(det2_p1["aw_events"]["vp"]), 6, "非开奖者反超开奖者时独得 6 分")
	_assert_eq(int(det2_p2["aw_events"]["vp"]), 0, "开奖者被反超后得 0 分")
	_assert_eq(int(det2_p1["aw_seats"]["vp"]), 0, "0 比 0 时开奖者亦不得分")
	_assert_eq(int(det2_p2["aw_seats"]["vp"]), 0, "0 比 0 时对手亦不得分")
	_assert_eq(int(det2_p1["aw_truth"]["vp"]), 3, "并列双方均非开启者时按 3 分平分")
	_assert_eq(int(det2_p2["aw_truth"]["vp"]), 3, "并列双方均非开启者时对手亦得 3 分")
	_verify_no_semicolons_in_logs(eng, "v2.4.2 里程碑与奖项测试")


func _test_v243_asymmetric_snowball_primitives() -> void:
	print("-> [4.9/7] 校验 v2.4.3 六大滚雪球原语、零弹窗自动充能与全部新蓝卡主动闭环...")
	var eng := WhiteRoomEngine.new()
	eng.start_new_match("solo", ["all"], false, 20261209)
	var p0: Dictionary = eng.get_player("p1")
	p0["draftedRoles"] = ["R02", "R04", "R05", "R06"]
	p0["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	var setup_ok: Dictionary = eng.confirm_setup_loadout("p1", ["R02"], ["T01", "T02"], [])
	_assert_eq(bool(setup_ok["ok"]), true, "v2.4.3 专项测试开局确认选配成功")

	# 1. 背刺牌摘除 bond 标与 C211 破镜重圆 maxBond<=15 反转验证
	for bid_chk in ["C44", "C45", "C46", "C149", "C150", "C151", "C161", "C162", "C164", "C174", "C152", "C163", "C24", "C82"]:
		var b_tags: Array = eng._cards_by_id[bid_chk].get("tags", [])
		_assert_true(not b_tags.has("bond"), bid_chk + " 已彻底摘除右上角 bond 标志")

	var s: Dictionary = eng._clone_canonical_state(eng.state)
	s["phase"] = "day_action"
	s["isSetupResolution"] = false
	s["pendingPrompt"] = null
	s["deferredQueue"] = []
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["roleId"] = "R02"
	p1["roleIds"] = ["R02"]
	p1["talentIds"] = []
	p1["sanity"] = 80
	p1["bond"] = 30
	p1["inPlayBlues"] = ["C97", "C230"]
	p1["inPlayGreens"] = []
	p1["settledEvents"] = []
	p1["hand"] = ["C44", "C211"]
	(p1["resources"] as Dictionary)["stamina"] = 100
	(p1["resources"] as Dictionary)["trust"] = 0
	s["drawPile"] = ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08", "C09", "C10"]
	eng._set_state(s)

	var chk_c44: Dictionary = eng.can_play_card("p1", "C44")
	_assert_eq(int(chk_c44["effective_cost"]), 4, "心灵回响 C230 不再给扣羁绊红牌 C44 减费")
	_assert_eq(bool(eng.can_play_card("p1", "C211")["ok"]), false, "羁绊 30 时破镜重圆 C211 因 maxBond<=15 不可打出")
	_assert_eq(bool(eng.play_card("p1", "C44")["ok"]), true, "打出 C44 正常扣减 16 羁绊")
	_assert_eq(int(eng.get_player("p1")["bond"]), 14, "C44 结算后羁绊由 30 降至 14 且未触发苏醒呼唤")

	_assert_eq(bool(eng.play_card("p1", "C211")["ok"]), true, "羁绊降至 14 时立即解锁破镜重圆 C211")
	_assert_eq(int(eng.get_player("p1")["bond"]), 37, "破镜重圆 C211 提升 20 羁绊并触发在场苏醒呼唤 +3 羁绊")

	# 2. isAutoDrawCounter 隔离 + C207 零弹窗自动充能 + C208 获标得 1 体力 + C209 自动抽牌 + C215 每日每张物品牌首次兑现 +2
	var s2: Dictionary = eng._clone_canonical_state(eng.state)
	var p2_s: Dictionary = (s2["players"] as Array)[0]
	p2_s["inPlayBlues"] = ["C209", "C207", "C208", "C215", "C53", "C54"]
	p2_s["cardTokens"] = {"C209": 1, "C53": 2, "C54": 0}
	p2_s["hand"] = ["C19", "C27"]
	p2_s["actionsTakenThisTurn"] = 0
	(p2_s["resources"] as Dictionary)["stamina"] = 50
	(p2_s["resources"] as Dictionary)["opp"] = 1
	s2["drawPile"] = ["C01", "C02", "C03", "C04"]
	eng._set_state(s2)

	var play_c19: Dictionary = eng.play_card("p1", "C19")
	_assert_eq(bool(play_c19["ok"]), true, "打出真相牌 C19 应成功")
	_assert_eq(eng.get_pending_prompt(), null, "C209 自动过牌全程 0 弹窗")
	var p_after_c19: Dictionary = eng.get_player("p1")
	var toks_after: Dictionary = p_after_c19["cardTokens"]
	_assert_eq(int(toks_after.get("C209", -1)), 0, "C209 满 2 枚标记自动移去摸 1 张牌")
	_assert_eq(int(toks_after.get("C54", -1)), 0, "C207 仅响应物品牌，打出非物品牌 C19 不误充")
	_assert_eq(int((p_after_c19["resources"] as Dictionary)["opp"]), 0, "C19 准确消耗 1 机会")

	var play_c27: Dictionary = eng.play_card("p1", "C27")
	_assert_eq(bool(play_c27["ok"]), true, "打出物品牌 C27 应成功")
	_assert_eq(eng.get_pending_prompt(), null, "C207 被动自动充能全程 0 弹窗")
	var p_after_c27: Dictionary = eng.get_player("p1")
	var toks_after_27: Dictionary = p_after_c27["cardTokens"]
	_assert_eq(int(toks_after_27.get("C54", -1)), 2, "C207 自动定向充入 1 枚标记 + v2.4.7 调光笔 C54 自身响应物品牌获 1 枚标记 = 2 枚且不碰计数器 C209")
	_assert_eq(int((p_after_c27["resources"] as Dictionary)["stamina"]), 39, "50 - 6(C19) - 7(C27) + 2(C208 响应两次获标) = 39 体力")
	_assert_eq((p_after_c27["hand"] as Array).size(), 1, "C209 自动过牌摸 1 张 = 手牌剩余 1 张")

	_assert_eq(eng.get_player_daily_first_item_redeem_bonus("p1"), 2, "荧光漆墙 C215 提供每张物品牌每日首次兑现 +2 体力加成")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C53"), true, "C53 今日尚未兑现时可领取漆墙 +2 体力")
	var red_c53: Dictionary = eng.redeem_item_tokens("p1", "C53")
	_assert_eq(bool(red_c53["ok"]), true, "兑现 C53 标记成功")
	_assert_eq(int(red_c53["stamina_gain"]), 8, "C215 在场时 C53 今日首次兑现 2 枚标记获得 2*3+2 = 8 体力")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C53"), false, "C53 今日已领取过漆墙首次兑现加成")

	# 补充校验：场上只有纯计数器 C209 时，打出 C207 进场 addAnyItemTokens 应自动跳过不可充能计数器且 0 弹窗
	var s2_b: Dictionary = eng._clone_canonical_state(eng.state)
	var p2_b: Dictionary = (s2_b["players"] as Array)[0]
	p2_b["inPlayBlues"] = ["C209"]
	p2_b["bonusTags"] = ["item", "item"]
	p2_b["cardTokens"] = {"C209": 1}
	p2_b["hand"] = ["C207"]
	(p2_b["resources"] as Dictionary)["stamina"] = 30
	eng._set_state(s2_b)
	_assert_eq(bool(eng.play_card("p1", "C207")["ok"]), true, "仅有计数器在场时打出 C207 正常进场")
	_assert_eq(eng.get_pending_prompt(), null, "C207 进场未把纯计数器 C209 当成器物目标弹窗")
	_assert_eq(int((eng.get_player("p1")["cardTokens"] as Dictionary).get("C209", -1)), 1, "C207 进场绝不误充纯计数器 C209")

	# 3. scaledGain 四类新维度（C170 向死而生 / C200 都市的血管 / C222 街头人潮）
	var s3: Dictionary = eng._clone_canonical_state(eng.state)
	s3["tracks"] = {"route": 3, "authority": 4, "chaos": 7}
	s3["mapNodeOwners"] = {"o_n": "p1", "o_ne": "p1"}
	s3["activeOutsideNodeIds"] = ["out_yueting_customs", "out_wutong_ridge"]
	s3["outsideNodeOwners"] = {"out_yueting_customs": "p1"}
	var p3_s: Dictionary = (s3["players"] as Array)[0]
	p3_s["sanity"] = 60
	p3_s["inPlayBlues"] = []
	p3_s["inPlayGreens"] = []
	p3_s["bonusTags"] = ["place", "place", "place", "place", "outside", "outside", "outside"]
	p3_s["settledEvents"] = ["C08", "C15", "C73"]
	p3_s["attributes"] = {"physique": 1, "compute": 0, "charm": 0, "freedom": 0, "perception": 0, "scheme": 0}
	p3_s["hand"] = ["C170", "C200", "C222"]
	p3_s["actionsTakenThisTurn"] = 0
	(p3_s["resources"] as Dictionary)["stamina"] = 100
	(p3_s["resources"] as Dictionary)["trust"] = 0
	eng._set_state(s3)

	_assert_eq(bool(eng.play_card("p1", "C170")["ok"]), true, "打出向死而生 C170 成功")
	# 100 - 9 + 4(含本牌4张已结算红牌) * 3 = 103
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 103, "C170 按含本牌共 4 张已结算红牌获得 12 体力")

	_assert_eq(bool(eng.play_card("p1", "C200")["ok"]), true, "打出都市的血管 C200 成功")
	# 2原院内 + 1院外 = 3处 * 3 = +9 体力 -> 103 - 10 + 9 = 102
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 102, "C200 按 2 院内 + 1 院外 = 3 处节点准确结算 +9 体力")

	_assert_eq(bool(eng.play_card("p1", "C222")["ok"]), true, "打出街头人潮 C222 成功")
	# bonusTags 3 个 outside + C200 1 个 outside + C222 自身 1 个 outside = 5 -> physique 1 + 5 = 6
	_assert_eq(int((eng.get_player("p1")["attributes"] as Dictionary)["physique"]), 6, "C222 按在场 5 枚外界标志提升 5 点体质属性")

	# 4. 话事人与席位三项被动（C210 顺水推舟 / C212 保密边界 / C104 私下交易）+ C217 院外坐标联动与 C57 隔离
	var out_def: Dictionary = eng._outside_nodes_by_id["out_yueting_customs"]
	var need_out_tag: String = String(out_def.get("reqTag", "outside"))
	var need_out_cnt: int = int(out_def.get("reqCount", 4))
	var bonus_tags_s4: Array = []
	for _bt_i in range(maxi(5, need_out_cnt + 1)):
		bonus_tags_s4.append(need_out_tag)
	var s4: Dictionary = eng._clone_canonical_state(eng.state)
	s4["activeOutsideNodeIds"] = ["out_yueting_customs", "out_wutong_ridge"]
	s4["outsideNodeOwners"] = {}
	(s4["autonomyPanels"]["nurse"] as Dictionary)["seats"] = []
	(s4["autonomyPanels"]["nurse"] as Dictionary)["visitedTodayBy"] = null
	var p4_s: Dictionary = (s4["players"] as Array)[0]
	p4_s["inPlayBlues"] = ["C210", "C212", "C104", "C217", "C57"]
	p4_s["cardTokens"] = {"C217": 2}
	p4_s["bonusTags"] = bonus_tags_s4
	p4_s["autonomyUsedToday"] = 0
	p4_s["hand"] = []
	(p4_s["resources"] as Dictionary)["stamina"] = 30
	(p4_s["resources"] as Dictionary)["trust"] = 10
	(p4_s["resources"] as Dictionary)["opp"] = 3
	(p4_s["resources"] as Dictionary)["clue"] = 20
	(p4_s["resources"] as Dictionary)["hazard"] = 0
	s4["drawPile"] = ["C01", "C02", "C03", "C04"]
	eng._set_state(s4)

	_assert_eq(bool(eng.build_panel_seat("p1", "nurse", "primary")["ok"]), true, "与护士打好关系成功")
	var p_after_seat: Dictionary = eng.get_player("p1")
	_assert_eq(int((p_after_seat["resources"] as Dictionary)["stamina"]), 30, "单一职责净化后 C210 与 C104 不再夹带碎体力找零")
	_assert_eq(int((p_after_seat["resources"] as Dictionary)["hazard"]), 1, "建交护士触发 C104(+1隐患)")
	_assert_eq((p_after_seat["hand"] as Array).size(), 1, "建交护士触发 C210 摸 1 张牌")

	var clue_pre_talk: int = int((p_after_seat["resources"] as Dictionary)["clue"])
	_assert_eq(bool(eng.visit_autonomy_panel("p1", "nurse", "opp")["ok"]), true, "与护士交谈成功")
	var p_after_talk: Dictionary = eng.get_player("p1")
	_assert_eq(int((p_after_talk["resources"] as Dictionary)["clue"]) - clue_pre_talk, 1, "与护士交谈触发 C212 保密边界额外获得 1 线索")
	_assert_eq(int((p_after_talk["resources"] as Dictionary)["hazard"]), 2, "与护士交谈再次触发 C104(+1隐患)")

	var sta_pre_out: int = int((p_after_talk["resources"] as Dictionary)["stamina"])
	var hand_pre_out: int = (p_after_talk["hand"] as Array).size()
	var out_sta_rw: int = int(((out_def.get("reward", {}) as Dictionary).get("resourcesGain", {}) as Dictionary).get("stamina", 0))
	_assert_eq(bool(eng.explore_outside_node("p1", "out_yueting_customs")["ok"]), true, "探明院外坐标成功")
	var p_after_out: Dictionary = eng.get_player("p1")
	_assert_eq(int((p_after_out["resources"] as Dictionary)["stamina"]) - sta_pre_out, out_sta_rw + 2, "探明院外坐标触发 C57(+2体力) 且 C217 纯攒标不夹带体力")
	_assert_eq(int((p_after_out["cardTokens"] as Dictionary).get("C217", -1)), 0, "C217 探明院外坐标满 3 标记自动移去")
	_assert_eq((p_after_out["hand"] as Array).size() - hand_pre_out, 1 + int((out_def.get("reward", {}) as Dictionary).get("drawCards", 0)), "C217 满 3 标记自动摸 1 张牌")

	# 5. 五张主动与触发蓝卡完整子步骤闭环（C103 / C231 / C206 / C197 / C143）
	var s5: Dictionary = eng._clone_canonical_state(eng.state)
	s5["tracks"] = {"route": 2, "authority": 3, "chaos": 4}
	s5["mapNodeOwners"] = {"o_n": "p1"}
	(s5["autonomyPanels"]["nurse"] as Dictionary)["seats"] = ["p1"]
	(s5["autonomyPanels"]["kishimoto"] as Dictionary)["seats"] = ["p1"]
	(s5["autonomyPanels"]["sky_tree"] as Dictionary)["seats"] = ["p1"]
	var p5_s: Dictionary = (s5["players"] as Array)[0]
	p5_s["sanity"] = 60
	p5_s["inPlayBlues"] = ["C103", "C231", "C206", "C197", "C143", "C53"]
	p5_s["activatedBluesToday"] = []
	p5_s["cardTokens"] = {"C231": 3, "C206": 3, "C53": 0}
	p5_s["hand"] = []
	p5_s["actionsTakenThisTurn"] = 0
	(p5_s["resources"] as Dictionary)["stamina"] = 20
	(p5_s["resources"] as Dictionary)["psy"] = 5
	s5["drawPile"] = ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08"]
	s5["discardPile"] = []
	eng._set_state(s5)

	_assert_eq(bool(eng.activate_blue_card("p1", "C103")["ok"]), true, "激活玛茵之脑 C103 成功")
	_assert_eq(eng.get_pending_prompt(), null, "C103 纯粹推进管制零弹窗")
	_assert_eq(int((eng.state["tracks"] as Dictionary)["authority"]), 4, "C103 推进管制至 4")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["psy"]), 2, "C103 准确消耗 3 异能")

	_assert_eq(bool(eng.activate_blue_card("p1", "C231")["ok"]), true, "激活九龙戏珠 C231 成功")
	_assert_eq(eng.get_pending_prompt(), null, "C231 移去 3 标记摸 2 牌零弹窗")
	_assert_eq(int((eng.get_player("p1")["cardTokens"] as Dictionary).get("C231", -1)), 0, "C231 准确移去本牌 3 枚标记")
	_assert_eq((eng.get_player("p1")["hand"] as Array).size(), 2, "C231 准确摸 2 张牌")

	_assert_eq(bool(eng.activate_blue_card("p1", "C206")["ok"]), true, "激活手推餐车 C206 成功")
	_assert_eq(String(eng.get_pending_prompt()["kind"]), "light_map_node", "C206 弹出点亮相邻房间提示")
	var valid_c206_nid: String = String((eng.get_pending_prompt()["valid_node_ids"] as Array)[0])
	_assert_eq(bool(eng.resolve_pending_prompt({"node_id": valid_c206_nid})["ok"]), true, "C206 完成房间点亮闭环")
	_assert_eq(int((eng.get_player("p1")["cardTokens"] as Dictionary).get("C206", -1)), 0, "C206 准确移去 3 枚标记且仅在访问面板时单通道充能")

	var sta_pre_197: int = int((eng.get_player("p1")["resources"] as Dictionary)["stamina"])
	_assert_eq(bool(eng.activate_blue_card("p1", "C197")["ok"]), true, "激活环形廊道喝彩 C197 成功")
	_assert_eq(eng.get_pending_prompt(), null, "C197 主动分红零弹窗")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]) - sta_pre_197, 6, "C197 按 3 枚本人席位获得 6 体力")

	var s5_b: Dictionary = eng._clone_canonical_state(eng.state)
	var p5_b: Dictionary = (s5_b["players"] as Array)[0]
	p5_b["hand"] = ["C19"]
	(p5_b["resources"] as Dictionary)["stamina"] = 20
	(p5_b["resources"] as Dictionary)["opp"] = 1
	(p5_b["resources"] as Dictionary)["clue"] = 0
	p5_b["actionsTakenThisTurn"] = 0
	eng._set_state(s5_b)
	_assert_eq(bool(eng.play_card("p1", "C19")["ok"]), true, "C143 在场时打出真相牌 C19 成功")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 5, "C19 自身 4 线索 + C143 被动 1 线索 = 5 线索")
	_verify_no_semicolons_in_logs(eng, "v2.4.3 六大原语与主动蓝牌测试")


func _test_v246_bond_ecosystem_and_new_primitives() -> void:
	print("-> [4.95/8] 校验 v2.4.6《做爱》五枚羁绊标、0 羁绊总纲自由妥协及三项去克隆新原语...")
	var eng := WhiteRoomEngine.new()
	eng.start_new_match("solo", ["all"], false, 20261210)
	var p0: Dictionary = eng.get_player("p1")
	p0["draftedRoles"] = ["R02", "R04", "R05", "R06"]
	p0["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	_assert_eq(bool(eng.confirm_setup_loadout("p1", ["R02"], ["T01", "T02"], [])["ok"]), true, "v2.4.6 专项测试开局选配成功")

	var c224: Dictionary = eng._cards_by_id.get("C224", {})
	_assert_eq(String(c224.get("name", "")), "做爱", "C224 卡名应为做爱")
	_assert_eq(int(c224.get("cost", 0)), 52, "C224 印刷费用应为 52")
	_assert_eq((c224.get("tags", []) as Array).size(), 5, "C224 应携带 5 枚标志")

	var s: Dictionary = eng._clone_canonical_state(eng.state)
	s["phase"] = "day_action"
	s["isSetupResolution"] = false
	s["pendingPrompt"] = null
	s["deferredQueue"] = []
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["roleId"] = "R02"
	p1["roleIds"] = ["R02"]
	p1["talentIds"] = []
	p1["sanity"] = 80
	p1["bond"] = 99
	p1["inPlayBlues"] = ["C97", "C230"]
	p1["inPlayGreens"] = []
	p1["settledEvents"] = []
	p1["bonusTags"] = []
	p1["hand"] = ["C224", "C150", "C44"]
	p1["actionsTakenThisTurn"] = 0
	(p1["resources"] as Dictionary)["stamina"] = 80
	eng._set_state(s)

	# 1. 99 羁绊时不可打出 C224，且 R02(-2) + C230 心灵回响(-3) 按每卡去重合计仅减 5（52 -> 47）
	var chk_99: Dictionary = eng.can_play_card("p1", "C224")
	_assert_eq(bool(chk_99["ok"]), false, "羁绊 99 时不可打出做爱 C224")
	_assert_eq(bool(chk_99.get("req_met", true)), false, "羁绊 99 时 C224 门槛未满足")
	_assert_eq(int(chk_99["effective_cost"]), 47, "单小伊 R02 与心灵回响 C230 对五枚羁绊标的 C224 各自去重后共减 5 体力")

	# 2. 100 羁绊时打出 C224：花费 47 体力，全场羁绊标志数 +5，C224 按全场常驻羁绊标计分
	var s_100: Dictionary = eng._clone_canonical_state(eng.state)
	(s_100["players"] as Array)[0]["bond"] = 100
	eng._set_state(s_100)
	var tags_before: int = int(eng.count_player_tags("p1").get("bond", 0))
	var play_224: Dictionary = eng.play_card("p1", "C224")
	_assert_eq(bool(play_224["ok"]), true, "满 100 羁绊时打出做爱 C224 成功")
	var tags_after: int = int(eng.count_player_tags("p1").get("bond", 0))
	_assert_eq(tags_after - tags_before, 5, "打出做爱 C224 后常驻羁绊标志数准确增加 5 枚")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 33, "C224 准确花费 47 体力")
	var sc_224: Dictionary = eng.compute_score_breakdown("p1")
	_assert_eq(int(sc_224["card_vp"]), tags_after + 2, "C224 按全场常驻羁绊标计分并加上 C97 与 C230 各自 1 分")

	# 3. 回归总纲 bondLose 软下限：羁绊 9 时可正常打出 C150 旁观者效应（扣减 18 至 0），0 羁绊下继续打出 C44 照常生效
	var s_bs: Dictionary = eng._clone_canonical_state(eng.state)
	var p_bs: Dictionary = (s_bs["players"] as Array)[0]
	p_bs["bond"] = 9
	p_bs["actionsTakenThisTurn"] = 0
	(p_bs["resources"] as Dictionary)["stamina"] = 30
	s_bs["drawPile"] = ["C01", "C02", "C03", "C04"]
	eng._set_state(s_bs)
	_assert_eq(bool(eng.play_card("p1", "C150")["ok"]), true, "羁绊 9 时可正常打出旁观者效应 C150 且不锁牌")
	_assert_eq(int(eng.get_player("p1")["bond"]), 0, "打出旁观者效应 C150 后羁绊降至 0 止损")
	_assert_eq(bool(eng.play_card("p1", "C44")["ok"]), true, "0 羁绊状态下仍可照常打出装不认识 C44")
	_assert_eq(int(eng.get_player("p1")["bond"]), 0, "0 羁绊打出 C44 后羁绊维持 0")

	# 4. 三项去克隆新原语校验：maxAuthority(C85)、minOwnLitNodes(C63)、perAllAutonomySeats(C105) 与原生 sanitySpend 余额校验(C32)
	var s_np: Dictionary = eng._clone_canonical_state(eng.state)
	s_np["tracks"] = {"route": 2, "authority": 3, "chaos": 4}
	s_np["mapNodeOwners"] = {"anchor_left": "p1", "o_nw": "p1", "o_n": "p1"}
	(s_np["autonomyPanels"]["nurse"] as Dictionary)["seats"] = ["p1", "p2"]
	(s_np["autonomyPanels"]["liulan"] as Dictionary)["seats"] = ["p1"]
	var p_np: Dictionary = (s_np["players"] as Array)[0]
	p_np["sanity"] = 8
	p_np["actionsTakenThisTurn"] = 0
	p_np["hand"] = ["C85", "C63", "C105", "C32"]
	(p_np["resources"] as Dictionary)["stamina"] = 40
	eng._set_state(s_np)
	_assert_eq(bool(eng.can_play_card("p1", "C85")["ok"]), false, "权限 3 时 maxAuthority<=2 的例行体检 C85 不可打出")
	_assert_eq(bool(eng.can_play_card("p1", "C63")["ok"]), false, "除初始锚点外仅点亮 2 处节点时 minOwnLitNodes>=3 的急诊警报 C63 不可打出")
	_assert_eq(bool(eng.can_play_card("p1", "C32")["ok"]), false, "理智 8 时消耗 12 理智的水箱 C32 原生余额校验不可打出")

	var s_np2: Dictionary = eng._clone_canonical_state(eng.state)
	(s_np2["tracks"] as Dictionary)["authority"] = 2
	(s_np2["mapNodeOwners"] as Dictionary)["o_ne"] = "p1"
	var p_np2: Dictionary = (s_np2["players"] as Array)[0]
	p_np2["sanity"] = 20
	eng._set_state(s_np2)
	_assert_eq(bool(eng.play_card("p1", "C85")["ok"]), true, "权限 2 时可打出例行体检 C85")
	_assert_eq(bool(eng.play_card("p1", "C63")["ok"]), true, "点亮 3 处节点时可打出急诊警报 C63")
	var sta_pre_105: int = int((eng.get_player("p1")["resources"] as Dictionary)["stamina"])
	var s_np3: Dictionary = eng._clone_canonical_state(eng.state)
	((s_np3["players"] as Array)[0] as Dictionary)["actionsTakenThisTurn"] = 0
	eng._set_state(s_np3)
	_assert_eq(bool(eng.play_card("p1", "C105")["ok"]), true, "已与护士建交时可打出满地糖果 C105")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]) - sta_pre_105, -5 + 3 * 3, "满地糖果 C105 按全场 3 枚常驻标记获得 9 体力")

	# 5. 标准行动贴贴（cuddle，三轨全满后解锁）12 体力 +10 羁绊
	var s_snug: Dictionary = eng._clone_canonical_state(eng.state)
	s_snug["tracks"] = {"route": 12, "authority": 8, "chaos": 14}
	var p_snug: Dictionary = (s_snug["players"] as Array)[0]
	p_snug["actionsTakenThisTurn"] = 0
	p_snug["bond"] = 20
	(p_snug["resources"] as Dictionary)["stamina"] = 20
	eng._set_state(s_snug)
	_assert_eq(bool(eng.perform_standard_action("p1", "cuddle")["ok"]), true, "执行标准行动贴贴成功")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 8, "贴贴准确消耗 12 体力")
	_assert_eq(int(eng.get_player("p1")["bond"]), 30, "贴贴准确提升 10 羁绊")

	# 6. C22 撬锁 minResource 门槛校验与荒废木屋 peekTopBuyOrDiscard 现行标准原语回归
	var s_cabin: Dictionary = eng._clone_canonical_state(eng.state)
	(s_cabin["autonomyPanels"]["wooden_cabin"] as Dictionary)["seats"] = ["p1"]
	(s_cabin["autonomyPanels"]["wooden_cabin"] as Dictionary)["visitedTodayBy"] = null
	s_cabin["drawPile"] = ["C01", "C02"]
	s_cabin["discardPile"] = []
	var p_cabin: Dictionary = (s_cabin["players"] as Array)[0]
	p_cabin["actionsTakenThisTurn"] = 0
	p_cabin["autonomyUsedToday"] = 0
	p_cabin["hand"] = ["C22"]
	(p_cabin["resources"] as Dictionary)["stamina"] = 20
	(p_cabin["resources"] as Dictionary)["opp"] = 1
	(p_cabin["resources"] as Dictionary)["hazard"] = 0
	eng._set_state(s_cabin)
	_assert_eq(bool(eng.can_play_card("p1", "C22")["ok"]), true, "v2.4.7 C22 撬锁解除 3 隐患枷锁后 0 隐患即可打出")
	_assert_eq(int(eng.can_play_card("p1", "C22")["effective_cost"]), 9, "C22 撬锁基础费用为 9")
	_assert_eq(bool(eng.visit_autonomy_panel("p1", "wooden_cabin", "opp")["ok"]), true, "访问荒废木屋触发常驻收获")
	_assert_eq(String(eng.get_pending_prompt()["kind"]), "peek_buy_top", "荒废木屋 peekTopBuyOrDiscard 弹出看顶买牌提示")
	_assert_eq(bool(eng.resolve_pending_prompt({"buy": true})["ok"]), true, "确认花 3 体力买下牌堆顶卡牌")
	_verify_no_semicolons_in_logs(eng, "v2.4.6 羁绊生态与去克隆新原语专项测试")


func _test_v247_wall_bonus_tutorial_and_master_guards() -> void:
	print("-> [4.98/9] 校验 v2.4.7 荧光漆墙每日每卡限一次加成、4 张新筹谋牌、三日序章全账本通关与大师人机防昏招守卫...")

	# 1. 校验 4 张新筹谋牌（C232~C235）与两张低羁绊红牌（C190 / C211）
	var eng := WhiteRoomEngine.new()
	for new_cid in ["C232", "C233", "C234", "C235"]:
		_assert_true(eng._cards_by_id.has(new_cid), "v2.4.7 必须包含新增筹谋牌 " + new_cid)
		_assert_true((eng._cards_by_id[new_cid].get("tags", []) as Array).has("scheme"), new_cid + " 必须携带筹谋标志")
	_assert_eq(String(eng._cards_by_id["C211"].get("type", "")), "red", "C211 破镜重圆应转为一次性事件红牌")
	_assert_eq(int((eng._cards_by_id["C211"].get("immediateEffect", {}) as Dictionary).get("bondGain", 0)), 20, "C211 破镜重圆提升 20 羁绊")
	_assert_eq(int((eng._cards_by_id["C190"].get("immediateEffect", {}) as Dictionary).get("advanceChaos", 0)), 2, "C190 心景之刃推进 2 格混乱")

	# 2. 校验 C215《荧光漆墙》每张物品牌每天首次兑现 +2 体力、同卡同日二次不重复、异卡同日照享、次日重置
	eng.start_new_match("solo", ["all"], false, 20261247)
	var p_init: Dictionary = eng.get_player("p1")
	p_init["draftedRoles"] = ["R01", "R02", "R04", "R08"]
	p_init["draftedTalents"] = ["T01", "T02", "T03", "T04"]
	_assert_eq(bool(eng.confirm_setup_loadout("p1", ["R08"], ["T01", "T04"], [])["ok"]), true, "v2.4.7 漆墙测试开局选配成功")

	var sw: Dictionary = eng._clone_canonical_state(eng.state)
	sw["phase"] = "day_action"
	sw["isSetupResolution"] = false
	var pw: Dictionary = (sw["players"] as Array)[0]
	pw["inPlayBlues"] = ["C215", "C53", "C54"]
	pw["cardTokens"] = {"C53": 2, "C54": 2}
	pw["redeemedWallBonusCardsToday"] = []
	(pw["resources"] as Dictionary)["stamina"] = 10
	eng._set_state(sw)

	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C53"), true, "C53 当日首次兑现前可享 C215 +2 加成")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C54"), true, "C54 当日首次兑现前可享 C215 +2 加成")

	var r1: Dictionary = eng.redeem_item_tokens("p1", "C53")
	_assert_eq(bool(r1["ok"]), true, "C53 首次兑现成功")
	_assert_eq(int(r1["stamina_gain"]), 8, "C53 首次兑现 2 枚标记获 2*3+2 = 8 体力")
	_assert_eq(int(r1.get("daily_bonus_applied", -1)), 2, "C53 首次兑现记录 +2 加成")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C53"), false, "C53 当日兑现后不可再次领 +2")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C54"), true, "C53 兑现不影响另一张物品牌 C54 的首次加成资格")

	# 同日给 C53 重新补 2 枚标记再次兑现：不再叠加 +2
	var sw2: Dictionary = eng._clone_canonical_state(eng.state)
	(((sw2["players"] as Array)[0] as Dictionary)["cardTokens"] as Dictionary)["C53"] = 2
	eng._set_state(sw2)
	var r2: Dictionary = eng.redeem_item_tokens("p1", "C53")
	_assert_eq(bool(r2["ok"]), true, "C53 同日第二次兑现成功")
	_assert_eq(int(r2["stamina_gain"]), 6, "C53 同日第二次兑现仅获基础 2*3 = 6 体力")
	_assert_eq(int(r2.get("daily_bonus_applied", -1)), 0, "C53 同日第二次兑现加成应为 0")

	# 同日首次兑现另一张物品牌 C54（每枚换 2 体力）：仍享 +2 体力
	var r3: Dictionary = eng.redeem_item_tokens("p1", "C54")
	_assert_eq(bool(r3["ok"]), true, "C54 同日首次兑现成功")
	_assert_eq(int(r3["stamina_gain"]), 6, "C54 同日首次兑现 2 枚标记获 2*2+2 = 6 体力")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C54"), false, "C54 兑现后当日资格标记已用")

	# 入夜进入第 2 天后，所有物品牌的每日首次加成资格自动重置
	_assert_eq(bool(eng.pass_turn("p1")["ok"]), true, "漆墙测试第 1 天入夜结算成功")
	_assert_eq(bool(eng.submit_morning_buy("p1", [])["ok"]), true, "第 2 天晨间跳过买牌进入日间")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C53"), true, "入夜跨天后 C53 首次兑现加成资格已重置")
	_assert_eq(eng.can_card_claim_daily_redeem_bonus("p1", "C54"), true, "入夜跨天后 C54 首次兑现加成资格已重置")
	_verify_no_semicolons_in_logs(eng, "v2.4.7 荧光漆墙专项测试")

	# 3. 校验三日新手序章确定性发牌与逐步资源账本 100% 通关
	var tut := WhiteRoomEngine.new()
	tut.start_tutorial_v247_match()
	_verify_card_conservation(tut, 195, "三日序章开局守恒")
	_assert_eq(tut.is_tutorial_v247(), true, "三日序章标记开启")
	_assert_eq(tut.get_route_max(), 3, "序章微缩路线轨上限应为 3")
	_assert_eq(tut.get_authority_max(), 2, "序章微缩权限轨上限应为 2")
	_assert_eq(tut.get_chaos_max(), 2, "序章微缩混乱轨上限应为 2")
	_assert_eq(tut.get_mid_ring_authority_req(), 1, "序章微缩中环免扣理智权限要求应为 1")

	var tp1: Dictionary = tut.get_player("p1")
	_assert_eq(String(tp1["roleId"]), "R01", "序章主角固定为 R01 单小林")
	_assert_eq((tp1["talentIds"] as Array).size(), 0, "序章无天赋")
	_assert_eq(tp1["hand"], ["C165"], "序章第 1 天起始手牌仅 C165 缸中之脑")
	_assert_eq(int((tp1["resources"] as Dictionary)["stamina"]), 40, "序章起始体力 40")
	_assert_eq(int(tp1["sanity"]), 62, "序章起始理智 62")
	_assert_eq(int(tp1["bond"]), 25, "序章起始羁绊 25")
	_assert_eq(int((tp1["resources"] as Dictionary)["clue"]), 3, "序章起始线索 3")
	_assert_eq(int((tp1["resources"] as Dictionary)["opp"]), 1, "序章起始机会 1")

	# 第 1 天：打缸中之脑 -> 4 线索点亮配餐间(o_nw) -> 滑入并打贴墙夜谈(C48) + 发动技能 -> 入夜
	_assert_eq(bool(tut.play_card("p1", "C165")["ok"]), true, "序章第 1 步打出缸中之脑")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["stamina"]), 34, "缸中之脑后体力 34")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["psy"]), 5, "缸中之脑后异能 5")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["clue"]), 4, "单小林被动触发后线索 4")

	_assert_eq(bool(tut.advance_route_with_clues("p1", "o_nw")["ok"]), true, "序章第 2 步 4 线索点亮配餐间 o_nw")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["route"]), 1, "路线推进至 1/3")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["stamina"]), 38, "配餐间奖励 +4 体力至 38")

	_assert_eq(bool(tut.inject_tutorial_step_card("C48")["ok"]), true, "序章第 3 步事件发放 C48 贴墙夜谈")
	_verify_card_conservation(tut, 195, "序章注入 C48 后卡牌守恒")
	_assert_eq(bool(tut.play_card("p1", "C48")["ok"]), true, "打出贴墙夜谈 C48")
	_assert_eq(bool(tut.activate_blue_card("p1", "C48")["ok"]), true, "发动贴墙夜谈主动行动")
	_assert_eq(int(tut.get_player("p1")["bond"]), 34, "贴墙夜谈提升 9 羁绊至 34")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["opp"]), 0, "贴墙夜谈消耗 1 机会至 0")

	_assert_eq(bool(tut.pass_turn("p1")["ok"]), true, "序章第 4 步第一夜结算")
	_assert_eq(tut.get_phase(), "morning_buy", "第 2 天进入清晨选牌")
	_assert_eq(tut.get_player("p1")["morningCandidates"], ["C108", "C61", "C11", "C77"], "第 2 天清晨固定 4 张候选牌")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["stamina"]), 54, "第 2 天清晨买牌前体力 33+21=54")

	# 第 2 天：全买 4 张 -> 偷听(C108) -> 脑电图(C61, 2异能抵满) -> 白大褂(C11) -> 幽闭恐惧(C77) -> 入夜
	_assert_eq(bool(tut.submit_morning_buy("p1", ["C108", "C61", "C11", "C77"])["ok"]), true, "序章第 5 步买下全部 4 张牌")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["stamina"]), 42, "买 4 张牌后体力 42")
	_assert_eq(bool(tut.play_card("p1", "C108")["ok"]), true, "序章第 6 步打出偷听 C108")
	_assert_eq(bool(tut.play_card("p1", "C61")["ok"]), true, "序章第 7 步用 2 异能 0 体力打出脑电图 C61")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["stamina"]), 30, "脑电图异能全额抵扣不扣体力")
	_assert_eq(int((tut.get_player("p1")["resources"] as Dictionary)["psy"]), 4, "脑电图消耗 2 异能剩 4")
	_assert_eq(bool(tut.play_card("p1", "C11")["ok"]), true, "序章第 8 步打出白大褂 C11")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["authority"]), 1, "权限推进至 1/2")
	_assert_eq(bool(tut.play_card("p1", "C77")["ok"]), true, "序章第 9 步打出幽闭恐惧 C77")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["chaos"]), 1, "混乱推进至 1/2")
	_assert_eq(int(tut.get_player("p1")["sanity"]), 54, "幽闭恐惧消耗 8 理智至 54")

	_assert_eq(bool(tut.pass_turn("p1")["ok"]), true, "第二夜结算")
	_assert_eq(int(tut.get_player("p1")["sanity"]), 57, "第二夜闲置 1 机会自动回 3 理智至 57")
	_assert_eq(tut.get_player("p1")["morningCandidates"], ["C40", "C216", "C43", "C168"], "第 3 天清晨固定 4 张候选牌")

	# 第 3 天：全买 4 张 -> 条件反射(C40) -> 同心圆环(C216 摸 C69) -> 纪念碑走廊(C43) -> 点亮走廊(o_n 摸 C22) -> 空病房(C69 免扣理智点测试室 m_nw) -> 镜中之人(C168) -> 撬锁(C22) -> 入夜通关
	_assert_eq(bool(tut.submit_morning_buy("p1", ["C40", "C216", "C43", "C168"])["ok"]), true, "序章第 10 步买下第 3 天 4 张牌")
	_assert_eq(bool(tut.play_card("p1", "C40")["ok"]), true, "打出条件反射 C40")
	_assert_eq(bool(tut.play_card("p1", "C216")["ok"]), true, "打出同心圆环 C216 触发条件反射自动摸牌")
	_assert_true((tut.get_player("p1")["hand"] as Array).has("C69"), "条件反射首次满 2 标自动摸到牌堆顶 C69 空病房")
	_assert_eq(bool(tut.play_card("p1", "C43")["ok"]), true, "打出纪念碑走廊 C43 爆发回体力")
	_assert_eq(bool(tut.advance_route_with_clues("p1", "o_n")["ok"]), true, "花 4 线索点亮走廊 o_n")
	_assert_true((tut.get_player("p1")["hand"] as Array).has("C22"), "走廊奖励摸牌准确摸到 C22 撬锁")

	var san_before_mid: int = int(tut.get_player("p1")["sanity"])
	_assert_eq(bool(tut.play_card("p1", "C69")["ok"]), true, "同心圆环减 2 费后打出空病房 C69")
	_assert_eq(String(tut.get_pending_prompt()["kind"]), "light_map_node", "空病房提示选择相邻节点")
	_assert_eq(bool(tut.resolve_pending_prompt({"node_id": "m_nw"})["ok"]), true, "点亮中环测试室 m_nw")
	_assert_eq(int(tut.get_player("p1")["sanity"]), san_before_mid, "权限 1 满足序章中环权限门槛 1，零理智惩罚")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["route"]), 3, "路线轨 3/3 推满")

	_assert_eq(bool(tut.play_card("p1", "C168")["ok"]), true, "测试室 +3 异能抵扣打出镜中之人 C168")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["authority"]), 2, "权限轨 2/2 推满")
	_assert_eq(bool(tut.play_card("p1", "C22")["ok"]), true, "同心圆环减 2 费后打出撬锁 C22")
	_assert_eq(int((tut.state["tracks"] as Dictionary)["chaos"]), 2, "混乱轨 2/2 推满")

	_assert_eq(bool(tut.pass_turn("p1")["ok"]), true, "第 3 天入夜触发三轨全满通关")
	_assert_eq(tut.get_phase(), "game_over", "三日序章第 3 夜成功完赛")
	_assert_eq(bool(tut.state["escapeSucceeded"]), true, "三日序章判定逃离成功")
	_verify_card_conservation(tut, 195, "三日序章完赛卡牌守恒")
	_verify_no_semicolons_in_logs(tut, "三日序章全流程日志")

	# 4. 校验序章第 3 天入夜未推满三轨时自动顺延 1 天而不判负的兜底规则
	var tut_fb := WhiteRoomEngine.new()
	tut_fb.start_tutorial_v247_match()
	_assert_eq(bool(tut_fb.pass_turn("p1")["ok"]), true, "兜底测试第 1 夜")
	_assert_eq(bool(tut_fb.submit_morning_buy("p1", [])["ok"]), true, "兜底测试第 2 晨")
	_assert_eq(bool(tut_fb.pass_turn("p1")["ok"]), true, "兜底测试第 2 夜")
	_assert_eq(bool(tut_fb.submit_morning_buy("p1", [])["ok"]), true, "兜底测试第 3 晨")
	_assert_eq(bool(tut_fb.pass_turn("p1")["ok"]), true, "兜底测试第 3 夜未满轨顺延")
	_assert_eq(tut_fb.get_phase(), "morning_buy", "序章第 3 夜未满轨不判负，顺延进入第 4 天清晨")
	_assert_eq(int(tut_fb.state["day"]), 4, "序章顺延至第 4 天")
	_assert_eq(tut_fb.state["escapeSucceeded"], null, "顺延期间未判负")
	_assert_eq(bool(tut_fb.state["tutorialGraceExtended"]), true, "记录序章顺延标记")
	_verify_no_semicolons_in_logs(tut_fb, "序章顺延兜底日志")

	# 5. 校验大师人机两项防昏招守卫（C155 强迫观念不烧最后 4 线索 + 体力 > 42 不怀揣巨款空过）
	var ai_eng := WhiteRoomEngine.new()
	var master := WhiteRoomAiMasterPlanner.new()
	ai_eng.start_new_match("vs_ai", ["s1_standard"], false, 20261248, "master")
	var sa_guard: Dictionary = ai_eng._clone_canonical_state(ai_eng.state)
	sa_guard["phase"] = "day_action"
	sa_guard["day"] = 2
	sa_guard["activePlayerIndex"] = 1
	sa_guard["pendingPrompt"] = null
	sa_guard["deferredQueue"] = []
	sa_guard["tracks"] = {"route": 1, "authority": 1, "chaos": 1}
	var p2_g: Dictionary = (sa_guard["players"] as Array)[1]
	p2_g["roleId"] = "R01"
	p2_g["roleIds"] = ["R01"]
	p2_g["talentIds"] = []
	p2_g["sanity"] = 70
	p2_g["bond"] = 25
	p2_g["hand"] = ["C155"]
	p2_g["inPlayBlues"] = []
	p2_g["inPlayGreens"] = []
	p2_g["settledEvents"] = []
	p2_g["passedToday"] = false
	p2_g["actionsTakenThisTurn"] = 0
	p2_g["autonomyUsedToday"] = 2
	p2_g["resources"] = {"stamina": 5, "psy": 0, "trust": 0, "opp": 0, "clue": 4, "hazard": 0}
	ai_eng._set_state(sa_guard)

	var dec_clue_guard: Dictionary = master.compute_decision(ai_eng, "p2")
	var picked_c155_with_4_clues: bool = String(dec_clue_guard.get("kind", "")) == "play_card" and String(dec_clue_guard.get("id", "")) == "C155"
	_assert_eq(picked_c155_with_4_clues, false, "路线未满且可探路时大师人机严禁用 C155 烧穿最后 4 点线索")

	# 当手握 6 点线索进入 C155 爆发选择提示时，最多只允许烧 2 点，保留 4 点探路刚需线索
	var sa_pr: Dictionary = ai_eng._clone_canonical_state(ai_eng.state)
	(((sa_pr["players"] as Array)[1] as Dictionary)["resources"] as Dictionary)["clue"] = 6
	sa_pr["pendingPrompt"] = {
		"kind": "choose_burst_amount",
		"player_id": "p2",
		"playerId": "p2",
		"resource": "clue",
		"min": 1,
		"max": 6,
		"stamina_per_unit": 5,
		"source_label": "强迫观念"
	}
	ai_eng._set_state(sa_pr)
	var dec_burst_pr: Dictionary = master.compute_decision(ai_eng, "p2")
	_assert_true(int((dec_burst_pr.get("payload", {}) as Dictionary).get("amount", 99)) <= 2, "6 点线索下 C155 最多消耗 2 点线索以保留 4 点探路线索")

	# 爆发换钱后体力 > 42（无手牌、无机会、无线索隐患），必须主动执行标准行动推轨/里程碑/开奖而绝不 pass_turn
	var sa_rich: Dictionary = ai_eng._clone_canonical_state(ai_eng.state)
	sa_rich["pendingPrompt"] = null
	var p2_rich: Dictionary = (sa_rich["players"] as Array)[1]
	p2_rich["hand"] = []
	p2_rich["autonomyUsedToday"] = 2
	p2_rich["resources"] = {"stamina": 52, "psy": 0, "trust": 0, "opp": 0, "clue": 0, "hazard": 0}
	ai_eng._set_state(sa_rich)
	var dec_rich: Dictionary = master.compute_decision(ai_eng, "p2")
	_assert_true(String(dec_rich.get("kind", "pass_turn")) != "pass_turn", "体力 > 42 时大师人机动态放开推轨/目标转化，绝不怀揣巨款空过")


func _test_solo_full_matches() -> void:
	print("-> [5/6] 自动跑通 6 局完整单人模式对局（覆盖基础包、全扩展 148 卡与双角色模式）...")
	var configs: Array[Dictionary] = [
		{"chapters": ["s1_standard"], "dual": false, "seed": 101},
		{"chapters": ["all"], "dual": false, "seed": 202},
		{"chapters": ["all"], "dual": true, "seed": 303},
		{"chapters": [], "dual": false, "seed": 404},
		{"chapters": ["Episode-01", "Episode-02", "S2-穹窿", "OLD-忘川"], "dual": true, "seed": 505},
		{"chapters": ["all"], "dual": false, "seed": 606}
	]

	var escape_wins: int = 0
	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var engine := WhiteRoomEngine.new()
		var bot := WhiteRoomAiBot.new()
		engine.start_new_match("solo", cfg["chapters"], bool(cfg["dual"]), int(cfg["seed"]))

		var expected_cards: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
		var steps: int = 0
		var max_steps: int = 1500
		while engine.get_phase() != "game_over" and steps < max_steps:
			steps += 1
			var step_res: Dictionary = bot.step_ai(engine, "p1")
			if not bool(step_res.get("acted", false)):
				_assert_true(false, "Solo 第 %d 局在第 %d 步停滞: %s" % [i + 1, steps, str(step_res)])
				break
			engine.pop_visual_events()

		_assert_eq(engine.get_phase(), "game_over", "Solo 第 %d 局应在有限步数内正常结束" % (i + 1))
		_verify_card_conservation(engine, expected_cards, "Solo#%d" % (i + 1))
		_verify_no_semicolons_in_logs(engine, "Solo#%d" % (i + 1))

		var sc: Dictionary = engine.compute_score_breakdown("p1")
		_assert_true(int(sc["total_vp"]) >= 20, "Solo#%d 终局总分合理" % (i + 1))
		if bool(engine.state["escape_succeeded"]):
			escape_wins += 1
		print("   [Solo #%d] seed=%d dual=%s 天数=%d 突围=%s 评级=%s 总因果力=%d (步数=%d)" % [
			i + 1,
			int(cfg["seed"]),
			str(cfg["dual"]),
			int(engine.state["day"]),
			str(engine.state["escape_succeeded"]),
			String(sc["solo_rank"]),
			int(sc["total_vp"]),
			steps
		])

	_assert_true(escape_wins >= 3, "AI 在单人 10 天限期内应具备稳定突围能力")


func _test_vs_ai_full_matches() -> void:
	print("-> [6/6] 自动跑通 1v1 三档人机（含常规/高难/大师级）无错守恒冒烟对局...")
	var configs: Array[Dictionary] = [
		{"chapters": ["s1_standard"], "dual": false, "seed": 1001, "tier": "normal"},
		{"chapters": ["all"], "dual": true, "seed": 3003, "tier": "hard"},
		{"chapters": ["s1_standard"], "dual": false, "seed": 5005, "tier": "master"}
	]

	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var engine := WhiteRoomEngine.new()
		var tier_str: String = String(cfg.get("tier", "normal"))
		var bot_p1 := WhiteRoomAiBot.new()
		var bot_p2: Variant = WhiteRoomAiMasterPlanner.new() if tier_str == "master" else (WhiteRoomAiHardPlanner.new() if tier_str == "hard" else WhiteRoomAiBot.new())
		engine.start_new_match("vs_ai", cfg["chapters"], bool(cfg["dual"]), int(cfg["seed"]))

		var p1_init_pack: int = (engine.get_player("p1")["draftPack"] as Array).size()
		var p2_init_pack: int = (engine.get_player("p2")["draftPack"] as Array).size()
		var expected_cards: int = p1_init_pack + p2_init_pack + (engine.state["drawPile"] as Array).size()

		var steps: int = 0
		var max_steps: int = 3000
		while engine.get_phase() != "game_over" and steps < max_steps:
			steps += 1
			var active_pid: String = engine.get_active_player_id()
			var runner: Variant = bot_p2 if active_pid == "p2" else bot_p1
			var step_res: Dictionary = runner.step_ai(engine, active_pid)
			if not bool(step_res.get("acted", false)):
				var alt_pid: String = "p2" if active_pid == "p1" else "p1"
				var alt_runner: Variant = bot_p2 if alt_pid == "p2" else bot_p1
				step_res = alt_runner.step_ai(engine, alt_pid)
			if not bool(step_res.get("acted", false)):
				_assert_true(false, "VS_AI 第 %d 局在第 %d 步停滞 (phase=%s, active=%s): %s" % [
					i + 1, steps, engine.get_phase(), active_pid, str(step_res)
				])
				break
			engine.pop_visual_events()

		_assert_eq(engine.get_phase(), "game_over", "VS_AI 第 %d 局应在有限步数内正常推满三轨结束" % (i + 1))
		_assert_eq(bool(engine.state["escape_succeeded"]), true, "双人对局终局应为三轨全满")
		_verify_card_conservation(engine, expected_cards, "VS_AI#%d" % (i + 1))
		_verify_no_semicolons_in_logs(engine, "VS_AI#%d" % (i + 1))

		var sc1: Dictionary = engine.compute_score_breakdown("p1")
		var sc2: Dictionary = engine.compute_score_breakdown("p2")
		_assert_true(int(sc1["total_vp"]) >= 20 and int(sc2["total_vp"]) >= 20, "双方终局总分合理")
		print("   [VS_AI #%d] seed=%d dual=%s 终局天数=D%d | P1=%d分 vs P2(AI)=%d分 | 胜者=%s | 里程碑=%d 奖项=%d (步数=%d)" % [
			i + 1,
			int(cfg["seed"]),
			str(cfg["dual"]),
			int(engine.state["day"]),
			int(sc1["total_vp"]),
			int(sc2["total_vp"]),
			String(sc1["winner_id"]),
			(engine.state["claimedMilestones"] as Array).size(),
			(engine.state["fundedAwards"] as Array).size(),
			steps
		])
