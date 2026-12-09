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
	print("-> [1/6] 校验 204 张模块化卡池、角色、天赋与面板加载...")
	var engine := WhiteRoomEngine.new()
	_assert_eq(engine._cards_list.size(), 204, "总卡牌数应为 204")
	_assert_eq(engine._roles_list.size(), 8, "总角色数应为 8")
	_assert_eq(engine._talents_list.size(), 14, "总天赋数应为 14")
	_assert_eq(engine._map_nodes_by_id.size(), 16, "地图节点总数应为 16")
	_assert_eq(engine._panels_by_id.size(), 7, "自主面板总数应为 7")
	_assert_eq(engine._milestones_by_id.size(), 8, "里程碑总数应为 8")
	_assert_eq(engine._awards_by_id.size(), 8, "奖项总数应为 8")
	var raw_db_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/game_data.json"))
	_assert_eq(String(raw_db_json.get("version", "")), "2.4.2", "数据包版本应为 2.4.2")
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
	_assert_eq(base_total, 92, "仅基础包卡池应为 92 张")

	engine.start_new_match("solo", ["s1_standard"], false, 42)
	var s1_total: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
	_assert_eq(s1_total, 164, "第一卷六幕标准卡池应为 164 张")

	engine.start_new_match("solo", ["all"], false, 42)
	var full_total: int = (engine.get_player("p1")["draftedCards"] as Array).size() + (engine.state["drawPile"] as Array).size()
	_assert_eq(full_total, 204, "全扩展卡池应为 204 张")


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
	engine.confirm_setup_loadout("p1", [String((p0["draftedRoles"] as Array)[0])], (p0["draftedTalents"] as Array).slice(0, 2), [])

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
	print("-> [6/6] 自动跑通 6 局完整 1v1 人机博弈对局（全扩展 148 卡 + 单双角色全覆盖）...")
	var configs: Array[Dictionary] = [
		{"chapters": ["s1_standard"], "dual": false, "seed": 1001},
		{"chapters": ["all"], "dual": false, "seed": 2002},
		{"chapters": ["all"], "dual": true, "seed": 3003},
		{"chapters": ["Episode-03", "Episode-04", "EX-番外", "DRAFT-旧稿"], "dual": false, "seed": 4004},
		{"chapters": ["all"], "dual": true, "seed": 5005},
		{"chapters": [], "dual": false, "seed": 6006}
	]

	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var engine := WhiteRoomEngine.new()
		var bot := WhiteRoomAiBot.new()
		engine.start_new_match("vs_ai", cfg["chapters"], bool(cfg["dual"]), int(cfg["seed"]))

		var p1_init_pack: int = (engine.get_player("p1")["draftPack"] as Array).size()
		var p2_init_pack: int = (engine.get_player("p2")["draftPack"] as Array).size()
		var expected_cards: int = p1_init_pack + p2_init_pack + (engine.state["drawPile"] as Array).size()

		var steps: int = 0
		var max_steps: int = 3000
		while engine.get_phase() != "game_over" and steps < max_steps:
			steps += 1
			var active_pid: String = engine.get_active_player_id()
			var step_res: Dictionary = bot.step_ai(engine, active_pid)
			if not bool(step_res.get("acted", false)):
				var alt_pid: String = "p2" if active_pid == "p1" else "p1"
				step_res = bot.step_ai(engine, alt_pid)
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
