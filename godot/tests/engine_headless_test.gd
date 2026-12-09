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
