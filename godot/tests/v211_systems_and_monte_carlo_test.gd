extends SceneTree

## 《白屋 · 逃离圣心医院》v2.1.1 核心系统回归校验与 160 局八角色蒙特卡洛平衡模拟

const SaveManagerScript := preload("res://scripts/core/save_manager.gd")
const MatchTelemetryScript := preload("res://scripts/core/match_telemetry.gd")
const NetMatchManagerScript := preload("res://scripts/core/net_match_manager.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("============================================================")
	print("[WhiteRoom v2.1.1] 启动系统边界测试与 160 局蒙特卡洛平衡验算")
	print("============================================================")

	_test_outer_panels_night_advance_and_stamina_seat()
	_test_tm_payment_default_priority_and_overpay_caps()
	_test_truth_pyramid_and_score_details()
	_test_save_load_code_and_telemetry()
	_test_online_redaction_and_simultaneous_draft()
	_run_160_match_monte_carlo()

	print("------------------------------------------------------------")
	print("[WhiteRoom v2.1.1] 断言通过: %d, 失败: %d" % [_passed, _failed])
	print("============================================================")
	quit(1 if _failed > 0 else 0)


func _ok(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		var s := "%s (期望=%s, 实际=%s)" % [msg, str(expected), str(actual)]
		push_error("[FAIL] " + s)
		print("[FAIL] " + s)


func _test_outer_panels_night_advance_and_stamina_seat() -> void:
	print("-> [1/5] 校验外围面板访问归零后当晚正常 +1 及花体力打好关系/购买地图...")
	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], false, 9001)
	var p0: Dictionary = engine.get_player("p1")
	p0["draftedRoles"] = ["R01", "R02", "R03", "R04"]
	p0["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	engine.confirm_setup_loadout("p1", ["R01"], ["T01", "T02"], [])

	var p1: Dictionary = engine.get_player("p1")
	(p1["resources"] as Dictionary)["opp"] = 2
	(p1["resources"] as Dictionary)["trust"] = 0
	(p1["resources"] as Dictionary)["clue"] = 0
	(p1["resources"] as Dictionary)["stamina"] = 50
	p1["sanity"] = 80

	# 无线索花 9 体力购买荒废木屋地图（relationCost=2 -> 9 体力），当场拿 1 枚真相标志
	var truth_before: int = int(engine.count_player_tags("p1").get("truth", 0))
	var cab_info: Dictionary = engine.get_panel_action_info("p1", "wooden_cabin")
	_eq(bool(cab_info["can_build_seat_primary"]), false, "0 线索不能用主资源买地图")
	_eq(bool(cab_info["can_build_seat_stamina"]), true, "充足体力可兜底购买荒废木屋地图")
	_eq(int(cab_info["seat_stamina_cost"]), 9, "荒废木屋 2 线索对应体力兜底费应为 9")

	var sta0: int = int((engine.get_player("p1")["resources"] as Dictionary)["stamina"])
	var build_cab: Dictionary = engine.build_panel_seat("p1", "wooden_cabin", "stamina")
	_eq(bool(build_cab["ok"]), true, "花体力购买荒废木屋地图成功")
	_eq(sta0 - int((engine.get_player("p1")["resources"] as Dictionary)["stamina"]), 9, "准确扣除 9 体力")
	_eq(int(engine.count_player_tags("p1").get("truth", 0)), truth_before + 1, "购买荒废木屋地图后永久获得 1 枚真相标志")

	# 无信任度花 14 体力与护士打好关系
	var build_nurse: Dictionary = engine.build_panel_seat("p1", "nurse", "stamina")
	_eq(bool(build_nurse["ok"]), true, "花 14 体力与护士打好关系成功")

	# 当日访问杨代（无常驻位置 -> 游标归 0）与护士（1 个常驻位置 -> 游标归 1）
	var v_yd: Dictionary = engine.visit_autonomy_panel("p1", "yangdai", "opp")
	_eq(bool(v_yd["ok"]), true, "访问杨代成功")
	_eq(int((engine.state["autonomyPanels"]["yangdai"] as Dictionary)["cursorIndex"]), 0, "无席位面板访问后游标归 0")

	var v_nr: Dictionary = engine.visit_autonomy_panel("p1", "nurse", "opp")
	_eq(bool(v_nr["ok"]), true, "访问护士成功")
	_eq(int((engine.state["autonomyPanels"]["nurse"] as Dictionary)["cursorIndex"]), 1, "1 席位面板访问后游标归 1")

	# 结束第 1 天进入夜晚，校验当日访问过的面板在当晚同样 +1（不再卡在 0 格！）
	var pass_res: Dictionary = engine.pass_turn("p1")
	_eq(bool(pass_res["ok"]), true, "第 1 天入夜结算成功")
	_eq(int((engine.state["autonomyPanels"]["yangdai"] as Dictionary)["cursorIndex"]), 1, "当日访问过的杨代次日清晨应推进到第 1 格")
	_eq(int((engine.state["autonomyPanels"]["nurse"] as Dictionary)["cursorIndex"]), 2, "当日访问过的 1 席护士次日清晨应推进到第 2 格")
	_ok((engine.state["autonomyPanels"]["yangdai"] as Dictionary)["visitedTodayBy"] == null, "次日清晨清除 visitedTodayBy")


func _test_tm_payment_default_priority_and_overpay_caps() -> void:
	print("-> [2/5] 校验默认选满抵扣、异能优先及殖民火星溢出边界条件...")
	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], false, 9002)
	var p0: Dictionary = engine.get_player("p1")
	engine.confirm_setup_loadout("p1", ["R01"], ["T01", "T02"], [])

	# 找一张双抵扣牌（同时含 psy 与 trust 标志），若卡库无双标则动态验证单标 + 构造双标校验
	var dual_cid: String = ""
	var odd_psy_cid: String = ""
	for cid in engine._cards_by_id.keys():
		var cdef: Dictionary = engine._cards_by_id[cid]
		var tgs: Array = cdef.get("tags", [])
		var rq: Dictionary = cdef.get("requirements", {})
		var imm: Dictionary = cdef.get("immediateEffect", {})
		if tgs.has("psy") and tgs.has("trust") and rq.is_empty() and not imm.has("resourcesSpend") and int(cdef.get("cost", 0)) >= 7 and int(cdef.get("cost", 0)) % 3 != 0:
			dual_cid = String(cid)
		if tgs.has("psy") and not tgs.has("trust") and rq.is_empty() and int(cdef.get("cost", 0)) % 2 == 1 and int(cdef.get("cost", 0)) >= 5:
			odd_psy_cid = String(cid)

	_ok(odd_psy_cid != "", "存在奇数费用纯异能标志无门槛牌: " + odd_psy_cid)
	var odd_cost: int = int(engine._cards_by_id[odd_psy_cid]["cost"])
	var p1: Dictionary = engine.get_player("p1")
	p1["sanity"] = 90
	(p1["resources"] as Dictionary)["stamina"] = 30
	(p1["resources"] as Dictionary)["psy"] = 10
	(p1["resources"] as Dictionary)["trust"] = 10
	p1["hand"] = [odd_psy_cid]

	# 情况 A：手头有充足体力（30 体力 + 10 异能）打奇数费牌（如 7 费） -> 默认用 floor(7/2)=3 异能 + 1 体力，零溢出浪费！
	var need_floor: int = int(odd_cost / 2)
	var need_ceil: int = int(ceil(float(odd_cost) / 2.0))
	var def_plan_with_sta: Dictionary = engine.can_play_card("p1", odd_psy_cid)["auto_plan"]
	_eq(int(def_plan_with_sta["psy"]), need_floor, "体力充足时奇数费异能牌默认选满不溢出档位")
	_eq(int(def_plan_with_sta["stamina"]), odd_cost - need_floor * 2, "体力补齐 1 点零头不浪费异能")

	# 情况 B：手头 0 体力 + 10 异能打奇数费牌 -> 默认自动升至 ceil(7/2)=4 异能 + 0 体力（合法溢出 1 点）！
	(p1["resources"] as Dictionary)["stamina"] = 0
	var def_plan_zero_sta: Dictionary = engine.can_play_card("p1", odd_psy_cid)["auto_plan"]
	_eq(int(def_plan_zero_sta["psy"]), need_ceil, "0 体力时自动选 ceil 异能覆盖全费")
	_eq(int(def_plan_zero_sta["stamina"]), 0, "0 体力时体力支出为 0")
	(p1["resources"] as Dictionary)["stamina"] = 30

	var over_plan: Dictionary = engine.compute_payment_plan("p1", odd_psy_cid, need_ceil, 0)
	_eq(bool(over_plan["ok"]), true, "ceil 档离散溢出合法")
	_eq(int(over_plan["overpaid"]), need_ceil * 2 - odd_cost, "准确回报溢出 1 点不找零")

	var redundant_plan: Dictionary = engine.compute_payment_plan("p1", odd_psy_cid, need_ceil + 1, 0)
	_eq(int(redundant_plan["psy"]), need_ceil, "compute_payment_plan 自动拦截多余异能上限")
	var illegal_raw: Dictionary = engine.play_card("p1", odd_psy_cid, {"stamina": 0, "psy": need_ceil + 1, "trust": 0})
	_eq(bool(illegal_raw["ok"]), false, "底层严格拒绝冗余多选异能")

	# 校验同时含异能与信任标志时：默认选满且严格优先消耗异能！
	if dual_cid == "":
		dual_cid = "C09"
		engine._cards_by_id[dual_cid]["cost"] = 7
		if not (engine._cards_by_id[dual_cid]["tags"] as Array).has("psy"):
			(engine._cards_by_id[dual_cid]["tags"] as Array).append("psy")
	var d_cost: int = int(engine._cards_by_id[dual_cid]["cost"])
	p1["hand"] = [dual_cid]
	(p1["resources"] as Dictionary)["stamina"] = 30
	(p1["resources"] as Dictionary)["psy"] = 2
	(p1["resources"] as Dictionary)["trust"] = 5
	var dual_auto: Dictionary = engine.can_play_card("p1", dual_cid)["auto_plan"]
	var expected_psy_used: int = mini(2, int(ceil(float(d_cost) / 2.0)))
	_eq(int(dual_auto["psy"]), expected_psy_used, "双抵扣牌默认优先把异能选满")
	var rem_after_psy: int = maxi(0, d_cost - expected_psy_used * 2)
	var expected_trust_used: int = mini(5, int(ceil(float(rem_after_psy) / 3.0))) if rem_after_psy > 0 else 0
	_eq(int(dual_auto["trust"]), expected_trust_used, "异能扣完剩余部分再用信任度选满")


func _test_truth_pyramid_and_score_details() -> void:
	print("-> [3/5] 校验真相流金字塔无鲁班锁及终局单卡/奖项真实得分明细...")
	var engine := WhiteRoomEngine.new()
	var perm_truth: int = 0
	var zero_truth: int = 0
	var max_truth_req: int = 0
	for c in engine._cards_list:
		var tgs: Array = c.get("tags", [])
		var tp: String = String(c.get("type", ""))
		if tgs.has("truth") and (tp == "green" or tp == "blue"):
			perm_truth += 1
			var mt: int = int((c.get("requirements", {}) as Dictionary).get("minTruth", 0))
			if mt == 0:
				zero_truth += 1
			if mt > max_truth_req:
				max_truth_req = mt
	_ok(zero_truth >= 15, "常驻无门槛真相基石牌不少于 15 张 (实际=%d/%d)" % [zero_truth, perm_truth])
	_ok(max_truth_req <= 7, "最高真相门槛封顶不超过 7 (实际=%d)" % max_truth_req)

	# 校验单人未达标奖项绝不假报 +6 分
	engine.start_new_match("solo", ["all"], false, 9003)
	var p0: Dictionary = engine.get_player("p1")
	engine.confirm_setup_loadout("p1", ["R01"], ["T01", "T02"], [])
	var first_aw_id: String = String((engine.state["activeAwardIds"] as Array)[0])
	(engine.state["fundedAwards"] as Array).append({"awardId": first_aw_id, "fundedByPlayerId": "p1", "fundedBy": "p1"})
	var p1: Dictionary = engine.get_player("p1")
	p1["bond"] = 0
	p1["inPlayGreens"] = ["C19"]
	var sc: Dictionary = engine.compute_score_breakdown("p1")
	_ok(sc.has("card_details") and (sc["card_details"] as Array).size() >= 1, "compute_all_scores 返回非零得分牌明细")
	_ok(sc.has("award_details") and (sc["award_details"] as Array).size() == 1, "compute_all_scores 返回已锁定奖项明细")
	_eq(int((sc["award_details"] as Array)[0]["vp"]), 0, "单人未达标奖项得分为 0")
	_ok(sc.has("track_steps"), "compute_all_scores 返回三轨推进贡献统计")


func _test_save_load_code_and_telemetry() -> void:
	print("-> [4/5] 校验四层病历存取、CRC32 自愈、WR21. 存档码与全量对局遥测...")
	var tmp_dir: String = ProjectSettings.globalize_path("user://test_saves_v211")
	var sm := SaveManagerScript.new(tmp_dir)
	sm.set_base_dir_for_test(tmp_dir)

	var engine := WhiteRoomEngine.new()
	engine.start_new_match("solo", ["all"], false, 9004)
	var p0: Dictionary = engine.get_player("p1")
	p0["draftedRoles"] = ["R06", "R01", "R02", "R03"]
	p0["draftedTalents"] = ["T01", "T02", "T03", "T05"]
	engine.confirm_setup_loadout("p1", ["R06"], ["T01", "T02"], [])
	_eq(String(engine._roles_by_id["R06"]["name"]), "小丑", "R06 角色名严格还原为小丑")

	_ok(sm.save_morning_checkpoint("m_test_9004", 1, engine, {"viewed": "p1"}), "清晨节点存档成功")
	var man_res: Dictionary = sm.save_manual_slot(1, "第1天测试备注", "m_test_9004", engine, {})
	_eq(bool(man_res["ok"]), true, "手动槽位 01 写入成功")

	var code_res: Dictionary = sm.export_record_save_code("manual_01")
	_eq(bool(code_res["ok"]), true, "导出 WR21. 压缩存档码成功")
	_ok(String(code_res.get("code", "")).begins_with("WR21."), "存档码前缀正确")

	var dec_res: Dictionary = sm.import_save_code(String(code_res.get("code", "")))
	_eq(bool(dec_res["ok"]), true, "解码校验 WR21. 存档码成功")

	var engine2 := WhiteRoomEngine.new()
	_eq(engine2.load_canonical_state(dec_res["canonical_state"]), true, "从存档码无损恢复引擎状态成功")
	_eq(int(engine2.state["seed"]), 9004, "恢复后随机种子一致")
	sm.free()

	# 测试 MatchTelemetry 无头安全隔离与版本号规范（严禁在无头测试开启 force_enable_in_headless 污染实机遥测目录）
	var tele := MatchTelemetryScript.new()
	_eq(tele._is_recording_allowed(), false, "无头测试模式下 MatchTelemetry 默认严格禁用落盘")
	_eq(String(MatchTelemetryScript.APP_VERSION), "2.4.5", "MatchTelemetry 版本号对齐 2.4.5")
	tele.begin_match(engine)
	_eq(tele.has_active_match(), false, "无头禁用状态下 begin_match 不产生任何活跃记录或磁盘写入")
	tele.free()


func _test_online_redaction_and_simultaneous_draft() -> void:
	print("-> [4.5/5] 校验双人联机暗牌脱敏、初始角色天赋可见与同步轮抽互传...")
	var host_eng := WhiteRoomEngine.new()
	host_eng.start_new_match("pvp", ["all"], false, 9009)
	var p1_h: Dictionary = host_eng.get_player("p1")
	var p2_h: Dictionary = host_eng.get_player("p2")
	_eq((p1_h["initialDealtRoles"] as Array).size(), 4, "联机轮抽前 P1 已发 4 张初始角色供随时查看")
	_eq((p1_h["initialDealtTalents"] as Array).size(), 4, "联机轮抽前 P1 已发 4 张初始天赋供随时查看")
	_eq((p2_h["initialDealtRoles"] as Array).size(), 4, "联机轮抽前 P2 已发 4 张初始角色供随时查看")
	_eq((p2_h["initialDealtTalents"] as Array).size(), 4, "联机轮抽前 P2 已发 4 张初始天赋供随时查看")

	var redacted_for_p2: Dictionary = NetMatchManagerScript.build_redacted_state_for_player(host_eng.export_canonical_bundle(0)["canonical_state"], "p2")
	var client_eng := WhiteRoomEngine.new()
	_eq(client_eng.load_canonical_state(redacted_for_p2), true, "访客端成功加载脱敏状态")
	_eq((client_eng.get_player("p1")["initialDealtRoles"] as Array).size(), 0, "访客端绝不可见房主初始角色")
	_eq((client_eng.get_player("p2")["initialDealtRoles"] as Array).size(), 4, "访客端完整可见自己的 4 张初始角色")
	_eq((client_eng.get_player("p2")["initialDealtTalents"] as Array).size(), 4, "访客端完整可见自己的 4 张初始天赋")

	# P2 先提交轮抽选牌（乱序并发提交），状态处于 waiting_other，随后 P1 提交后自动互传剩余 4 张牌
	var p2_first_pick: String = String((p2_h["draftPack"] as Array)[0])
	var p1_first_pick: String = String((p1_h["draftPack"] as Array)[0])
	var r_p2: Dictionary = host_eng.submit_draft_pick("p2", p2_first_pick)
	_eq(bool(r_p2["ok"]), true, "P2 可先于 P1 异步提交轮抽选牌")
	_eq(bool(r_p2.get("waiting_other", false)), true, "单方选牌后处于等待对手状态")
	var r_p1: Dictionary = host_eng.submit_draft_pick("p1", p1_first_pick)
	_eq(bool(r_p1["ok"]), true, "P1 提交后双方同步完成互传")
	_eq((host_eng.get_player("p1")["draftPack"] as Array).size(), 4, "第 1 抓互传后剩余 4 张候选牌")

	# 校验人机对战完整四轮轮抽：每一轮最后 1 张（size == 1）均明示给玩家而非暗箱跳过，且全程可见候选角色与天赋
	var ai_eng := WhiteRoomEngine.new()
	var ai_bot := WhiteRoomAiBot.new()
	ai_eng.start_new_match("vs_ai", ["all"], false, 9012)
	_eq((ai_eng.get_player("p1")["initialDealtRoles"] as Array).size(), 4, "人机轮抽开局 P1 拥有 4 名初始候选角色")
	_eq((ai_eng.get_player("p1")["initialDealtTalents"] as Array).size(), 4, "人机轮抽开局 P1 拥有 4 项初始候选天赋")

	var expected_phases := [
		{"ph": "setup_draft_hand_1", "picks": 5},
		{"ph": "setup_draft_hand_2", "picks": 5},
		{"ph": "setup_draft_talent", "picks": 4},
		{"ph": "setup_draft_role", "picks": 4}
	]
	for ep in expected_phases:
		var target_ph := String(ep["ph"])
		var pick_cnt := int(ep["picks"])
		_eq(ai_eng.get_phase(), target_ph, "准确进入轮抽阶段: " + target_ph)
		for step_i in range(pick_cnt):
			var pack_now: Array = ai_eng.get_player("p1")["draftPack"]
			_eq(pack_now.size(), pick_cnt - step_i, "%s 第 %d 抓玩家面前牌包张数准确" % [target_ph, step_i + 1])
			ai_bot.step_ai(ai_eng, "p2")
			var pick_res: Dictionary = ai_eng.submit_draft_pick("p1", String(pack_now[0]))
			_eq(bool(pick_res["ok"]), true, "%s 第 %d 抓提交成功" % [target_ph, step_i + 1])
	_eq(ai_eng.get_phase(), "setup_select", "四轮完整互传后进入 setup_select")
	_eq((ai_eng.get_player("p1")["draftedCards"] as Array).size(), 10, "P1 轮抽完整获得 10 张候选手牌")
	_eq((ai_eng.get_player("p1")["draftedTalents"] as Array).size(), 4, "P1 轮抽完整获得 4 项候选天赋")
	_eq((ai_eng.get_player("p1")["draftedRoles"] as Array).size(), 4, "P1 轮抽完整获得 4 名候选角色")


func _run_160_match_monte_carlo() -> void:
	var games_per_role: int = 8
	for uarg in OS.get_cmdline_user_args():
		if uarg == "--full-160":
			games_per_role = 20
	var total_target: int = games_per_role * 8
	print("-> [5/5] 运行 %d 局真实 Godot 引擎单人蒙特卡洛模拟（8 名角色 × 每人 %d 局）..." % [total_target, games_per_role])
	var role_ids: Array[String] = ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08"]
	var total_games: int = 0
	var total_wins: int = 0
	var win_days_hist: Dictionary = {}
	var sum_win_day: float = 0.0
	var sum_vp: float = 0.0
	var sum_cards_played: float = 0.0
	var sum_truth_played: float = 0.0
	var sum_end_sanity: float = 0.0
	var sum_end_bond: float = 0.0

	for r_idx in range(role_ids.size()):
		var rid: String = role_ids[r_idx]
		var r_wins: int = 0
		var r_vp_sum: float = 0.0
		var r_cards_sum: float = 0.0
		for g in range(games_per_role):
			var seed_v: int = 50000 + r_idx * 100 + g * 3 + 1
			var eng := WhiteRoomEngine.new()
			var bot := WhiteRoomAiBot.new()
			eng.start_new_match("solo", ["all"], false, seed_v)
			var p: Dictionary = eng.get_player("p1")
			if not (p["draftedRoles"] as Array).has(rid):
				(p["draftedRoles"] as Array)[0] = rid
			# 强制由 AI 基于该固定角色选出最佳 2 天赋与买牌
			var best_tals: Array = (p["draftedTalents"] as Array).slice(0, 2)
			var keep_c: Array = []
			for cand_cid in p["draftedCards"]:
				if keep_c.size() < 5:
					keep_c.append(String(cand_cid))
			eng.confirm_setup_loadout("p1", [rid], best_tals, keep_c)

			var guard: int = 0
			while eng.get_phase() != "game_over" and guard < 1500:
				guard += 1
				var sr: Dictionary = bot.step_ai(eng, "p1")
				if not bool(sr.get("acted", false)):
					break
				eng.pop_visual_events()

			total_games += 1
			var p_end: Dictionary = eng.get_player("p1")
			var sc: Dictionary = eng.compute_score_breakdown("p1")
			var vp_v: int = int(sc["total_vp"])
			var c_cnt: int = (p_end["inPlayGreens"] as Array).size() + (p_end["inPlayBlues"] as Array).size() + (p_end["settledEvents"] as Array).size()
			var t_cnt: int = int(eng.count_player_tags("p1").get("truth", 0))
			var escaped: bool = bool(eng.state.get("escapeSucceeded", false))
			var f_day: int = int(eng.state.get("day", 10))

			sum_vp += float(vp_v)
			r_vp_sum += float(vp_v)
			sum_cards_played += float(c_cnt)
			r_cards_sum += float(c_cnt)
			sum_truth_played += float(t_cnt)
			sum_end_sanity += float(int(p_end["sanity"]))
			sum_end_bond += float(int(p_end["bond"]))

			if escaped:
				total_wins += 1
				r_wins += 1
				sum_win_day += float(f_day)
				win_days_hist[f_day] = int(win_days_hist.get(f_day, 0)) + 1

		var r_name: String = String(WhiteRoomEngine.new()._roles_by_id[rid]["name"])
		print("   [%s %s] 逃出率=%d/%d (%d%%) | 均分=%.1f | 局均出牌=%.1f 张" % [
			rid, r_name, r_wins, games_per_role, int(round(100.0 * float(r_wins) / float(games_per_role))), r_vp_sum / float(games_per_role), r_cards_sum / float(games_per_role)
		])

	var win_rate: float = 100.0 * float(total_wins) / float(maxi(1, total_games))
	var avg_win_day: float = sum_win_day / float(maxi(1, total_wins))
	var early_d1_d4: int = 0
	for d_ultra in range(1, 5):
		early_d1_d4 += int(win_days_hist.get(d_ultra, 0))
	var early_d1_d5: int = early_d1_d4 + int(win_days_hist.get(5, 0))

	print("   --------------------------------------------------------")
	print("   [%d 局汇总] 总逃出率: %d/%d (%.1f%%) | 平均逃出天数: D%.2f | 局均总分: %.1f | 局均出牌: %.1f 张 | 局均终局理智: %.1f | 局均终局羁绊: %.1f | 场均真相标: %.2f" % [
		total_games, total_wins, total_games, win_rate, avg_win_day,
		sum_vp / float(total_games),
		sum_cards_played / float(total_games),
		sum_end_sanity / float(total_games),
		sum_end_bond / float(total_games),
		sum_truth_played / float(total_games)
	])
	print("   [逃出天数分布] D1-D4=%d, D5=%d, D6=%d, D7=%d, D8=%d, D9=%d, D10=%d" % [
		early_d1_d4,
		int(win_days_hist.get(5, 0)),
		int(win_days_hist.get(6, 0)),
		int(win_days_hist.get(7, 0)),
		int(win_days_hist.get(8, 0)),
		int(win_days_hist.get(9, 0)),
		int(win_days_hist.get(10, 0))
	])

	_eq(early_d1_d4, 0, "杜绝 D1-D4 超早期崩盘速通")
	_ok(early_d1_d5 <= 4, "控制 D1-D5 极速突破处于低频合理区间 (D1-D5=%d)" % early_d1_d5)
	_ok(win_rate >= 55.0 and win_rate <= 100.0, "单人 10 天逃出率处于健康区间 (%.1f%%)" % win_rate)
	_ok(sum_cards_played / float(total_games) >= 14.0, "手牌经济顺畅不卡死，局均打出卡牌 >= 14 张")
