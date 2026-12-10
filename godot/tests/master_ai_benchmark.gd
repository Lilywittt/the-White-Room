extends SceneTree

## 《白屋 · 逃离圣心医院》大师级人机（WhiteRoomAiMasterPlanner）无头镜像对测基准
## 对测协议：
## 1. 零作弊与动态 Schema 解析专项断言（含运行时注入全新未知卡号测试零硬编码适应力）
## 2. 30 局镜像双角色全牌池对测（15 组随机种子 × 交换 p1/p2 先后手，Master AI vs Hard AI）
## 3. 全程纯内存无头运行，不开启遥测，不读写任何存档文件

const MasterPlannerLib := preload("res://scripts/core/ai_master_planner.gd")
const HardPlannerLib := preload("res://scripts/core/ai_hard_planner.gd")

var _assert_passed: int = 0
var _assert_failed: int = 0


func _init() -> void:
	print("======================================================================")
	print("[Master AI Benchmark] 启动零硬编码大师级人机系统校验与镜像对测")
	print("======================================================================")

	_test_fair_redaction_and_dynamic_schema_injection()
	if _assert_failed > 0:
		print("[Master AI Benchmark] 前置断言失败，中止基准测试")
		quit(1)
		return

	var num_seeds: int = 15
	for uarg in OS.get_cmdline_user_args():
		if uarg.begins_with("--seeds="):
			var parsed_n: int = int(uarg.trim_prefix("--seeds="))
			if parsed_n >= 1:
				num_seeds = parsed_n

	var summary: Dictionary = _run_mirror_benchmark(num_seeds, true)
	print("----------------------------------------------------------------------")
	print("[Master AI Benchmark] 断言通过: %d, 失败: %d" % [_assert_passed, _assert_failed])
	print("======================================================================")

	if _assert_failed > 0 or int(summary.get("errors", 0)) > 0:
		quit(1)
	else:
		quit(0)


func _ok(cond: bool, msg: String) -> void:
	if cond:
		_assert_passed += 1
	else:
		_assert_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _diff_multiset_removed(before_arr: Array, after_arr: Array) -> Array:
	var counts_after: Dictionary = {}
	for x in after_arr:
		var ks: String = String(x)
		counts_after[ks] = int(counts_after.get(ks, 0)) + 1
	var removed: Array = []
	for y in before_arr:
		var ys: String = String(y)
		var rem_c: int = int(counts_after.get(ys, 0))
		if rem_c > 0:
			counts_after[ys] = rem_c - 1
		else:
			removed.append(ys)
	return removed


func _test_fair_redaction_and_dynamic_schema_injection() -> void:
	print("-> [1/2] 校验公平视角零作弊脱敏与全新动态蓝卡原语零硬编码解析...")
	var eng := WhiteRoomEngine.new()
	eng.max_undo_depth = 0
	eng.start_new_match("vs_ai", ["all"], true, 20261209, "hard")

	var redacted: WhiteRoomEngine = MasterPlannerLib.make_worker_redacted_engine(eng, "p2")
	_ok((redacted.state.get("drawPile", []) as Array).is_empty(), "脱敏引擎必须清空未知抽牌堆")
	_ok((redacted.get_player("p1").get("draftPack", []) as Array).is_empty(), "脱敏引擎绝不可见对手轮抽包")
	_ok((redacted.get_player("p1").get("initialDealtRoles", []) as Array).is_empty(), "脱敏引擎绝不可见对手初始候选角色")
	_ok((redacted.state.get("activeOutsideNodeIds", []) as Array).size() == 4, "脱敏引擎完整保留本局公共院外坐标")

	# 构造一张原牌库绝对不存在的合成蓝卡卡号，验证 Master AI 纯靠 JSON Schema 即可买下、打出并激活
	var synth_eng := WhiteRoomEngine.new()
	synth_eng.max_undo_depth = 0
	synth_eng.start_new_match("solo", ["all"], false, 20261210)
	var synth_id: String = "SYNTH_DYNAMIC_BLUE_ALPHA"
	var synth_card: Dictionary = {
		"id": synth_id,
		"name": "动态原语测试仪",
		"pack": "base",
		"type": "blue",
		"cost": 6,
		"tags": ["truth", "psy"],
		"passive": {
			"globalCardDiscount": 2
		},
		"blueAction": {
			"resourcesGain": {"stamina": 3},
			"drawCards": 1
		},
		"vp": {"fixed": 2}
	}
	synth_eng._cards_by_id = eng._cards_by_id.duplicate()
	synth_eng._cards_list = eng._cards_list.duplicate()
	synth_eng._cards_by_id[synth_id] = synth_card
	synth_eng._cards_list.append(synth_card)
	var p1_s: Dictionary = synth_eng.get_player("p1")
	var r0: String = String((p1_s["draftedRoles"] as Array)[0])
	var t_pair: Array = (p1_s["draftedTalents"] as Array).slice(0, 2)
	synth_eng.confirm_setup_loadout("p1", [r0], t_pair, [])

	var s_mut: Dictionary = synth_eng._clone_canonical_state(synth_eng.state)
	s_mut["phase"] = "morning_buy"
	s_mut["day"] = 2
	s_mut["pendingPrompt"] = null
	s_mut["deferredQueue"] = []
	var p1_m: Dictionary = (s_mut["players"] as Array)[0]
	p1_m["morningCandidates"] = [synth_id]
	p1_m["morningSelection"] = {"boughtCardIds": [], "confirmed": false}
	(p1_m["resources"] as Dictionary)["stamina"] = 20
	synth_eng._set_state(s_mut)

	var master := MasterPlannerLib.new()
	var mb_res: Dictionary = master.step_ai(synth_eng, "p1")
	_ok(bool(mb_res.get("acted", false)), "合成新蓝卡晨间决策正常执行")
	_ok((synth_eng.get_player("p1").get("hand", []) as Array).has(synth_id), "大师人机零硬编码自动买下高价值合成新蓝卡")

	var day_guard: int = 0
	var played_synth: bool = false
	var activated_synth: bool = false
	while synth_eng.get_phase() == "day_action" and day_guard < 8:
		day_guard += 1
		var st_r: Dictionary = master.step_ai(synth_eng, "p1")
		if not bool(st_r.get("acted", false)):
			break
		if (synth_eng.get_player("p1").get("inPlayBlues", []) as Array).has(synth_id):
			played_synth = true
		if (synth_eng.get_player("p1").get("activatedBluesToday", []) as Array).has(synth_id):
			activated_synth = true
		if played_synth and activated_synth:
			break
	_ok(played_synth, "大师人机零硬编码自动拍下合成新蓝卡")
	_ok(activated_synth, "大师人机零硬编码同日自动激活合成新蓝卡主动技能")


func _run_single_head_to_head(seed_val: int, master_pid: String, dual_role: bool) -> Dictionary:
	var hard_pid: String = "p2" if master_pid == "p1" else "p1"
	var eng := WhiteRoomEngine.new()
	eng.max_undo_depth = 0
	eng.start_new_match("vs_ai", ["all"], dual_role, seed_val, "hard")

	var master_ai := MasterPlannerLib.new()
	var hard_ai := HardPlannerLib.new()

	var stats_by_pid: Dictionary = {
		"p1": {
			"step_count": 0,
			"day_step_count": 0,
			"total_usec": 0,
			"day_usec": 0,
			"max_usec": 0,
			"morning_bought_total": 0,
			"morning_bought_by_day": {},
			"morning_bought_ever": {},
			"sell_1to1_events": [],
			"same_day_buy_then_sell": 0,
			"any_day_buy_then_sell": 0,
			"peak_hand": 0
		},
		"p2": {
			"step_count": 0,
			"day_step_count": 0,
			"total_usec": 0,
			"day_usec": 0,
			"max_usec": 0,
			"morning_bought_total": 0,
			"morning_bought_by_day": {},
			"morning_bought_ever": {},
			"sell_1to1_events": [],
			"same_day_buy_then_sell": 0,
			"any_day_buy_then_sell": 0,
			"peak_hand": 0
		}
	}

	var step_guard: int = 0
	var error_count: int = 0

	while eng.get_phase() != "game_over" and step_guard < 3000:
		step_guard += 1
		var ph: String = eng.get_phase()
		var act_pid: String = ""

		var pr: Variant = eng.get_pending_prompt()
		if pr != null and typeof(pr) == TYPE_DICTIONARY:
			act_pid = String((pr as Dictionary).get("player_id", (pr as Dictionary).get("playerId", "")))
		elif ph == "setup_draft_hand_1" or ph == "setup_draft_hand_2" or ph == "setup_draft_talent" or ph == "setup_draft_role" or ph == "morning_draft":
			for cand_id in ["p1", "p2"]:
				var cp: Dictionary = eng.get_player(cand_id)
				if cp.get("draftPickedId", null) == null and not (cp.get("draftPack", []) as Array).is_empty():
					act_pid = cand_id
					break
		elif ph == "setup_select":
			for cand_id2 in ["p1", "p2"]:
				var cp2: Dictionary = eng.get_player(cand_id2)
				if not bool((cp2.get("setupSelection", {}) as Dictionary).get("confirmed", false)):
					act_pid = cand_id2
					break
		elif ph == "morning_buy":
			for cand_id3 in ["p1", "p2"]:
				var cp3: Dictionary = eng.get_player(cand_id3)
				if not bool((cp3.get("morningSelection", {}) as Dictionary).get("confirmed", false)):
					act_pid = cand_id3
					break
		elif ph == "day_action":
			act_pid = eng.get_active_player_id()

		if act_pid.is_empty():
			error_count += 1
			break

		var p_before: Dictionary = eng.get_player(act_pid)
		var day_before: int = int(eng.state.get("day", 1))
		var hand_before: Array = (p_before.get("hand", []) as Array).duplicate()
		var disc_gain_before: int = eng.get_player_discard_stamina_gain(act_pid)
		var p_st: Dictionary = stats_by_pid[act_pid]
		p_st["peak_hand"] = maxi(int(p_st["peak_hand"]), hand_before.size())

		var t0: int = Time.get_ticks_usec()
		var res: Dictionary = master_ai.step_ai(eng, act_pid) if act_pid == master_pid else hard_ai.step_ai(eng, act_pid)
		var dt: int = Time.get_ticks_usec() - t0
		eng.pop_visual_events()

		p_st["step_count"] = int(p_st["step_count"]) + 1
		p_st["total_usec"] = int(p_st["total_usec"]) + dt
		p_st["max_usec"] = maxi(int(p_st["max_usec"]), dt)
		if ph == "day_action":
			p_st["day_step_count"] = int(p_st["day_step_count"]) + 1
			p_st["day_usec"] = int(p_st["day_usec"]) + dt

		if not bool(res.get("acted", false)):
			error_count += 1
			print("   [ERROR] Seed=%d Phase=%s Day=%d Player=%s 未能行动: %s" % [seed_val, ph, day_before, act_pid, str(res)])
			break

		var p_after: Dictionary = eng.get_player(act_pid)
		p_st["peak_hand"] = maxi(int(p_st["peak_hand"]), (p_after.get("hand", []) as Array).size())

		if ph == "morning_buy":
			var bought_ids: Array = res.get("buy_card_ids", [])
			p_st["morning_bought_total"] = int(p_st["morning_bought_total"]) + bought_ids.size()
			var by_day_map: Dictionary = p_st["morning_bought_by_day"]
			var day_bag: Dictionary = by_day_map.get(day_before, {})
			var ever_bag: Dictionary = p_st["morning_bought_ever"]
			for bcid in bought_ids:
				var bcs: String = String(bcid)
				day_bag[bcs] = int(day_bag.get(bcs, 0)) + 1
				ever_bag[bcs] = int(ever_bag.get(bcs, 0)) + 1
			by_day_map[day_before] = day_bag

		elif ph == "day_action":
			var a_type: String = String(res.get("action_type", ""))
			var is_sell_action: bool = (
				a_type == "batch_discard"
				or (a_type == "standard_action" and String(res.get("target_id", "")) == "discard_card")
			)
			if is_sell_action and eng.get_pending_prompt() == null:
				var hand_after: Array = p_after.get("hand", [])
				var sold_cids: Array = _diff_multiset_removed(hand_before, hand_after)
				if disc_gain_before == 1 and not sold_cids.is_empty():
					(p_st["sell_1to1_events"] as Array).append({
						"day": day_before,
						"cards": sold_cids
					})
				var day_bag_chk: Dictionary = (p_st["morning_bought_by_day"] as Dictionary).get(day_before, {})
				var ever_bag_chk: Dictionary = p_st["morning_bought_ever"]
				for scid in sold_cids:
					var scs: String = String(scid)
					if int(day_bag_chk.get(scs, 0)) > 0:
						day_bag_chk[scs] = int(day_bag_chk[scs]) - 1
						p_st["same_day_buy_then_sell"] = int(p_st["same_day_buy_then_sell"]) + 1
					if int(ever_bag_chk.get(scs, 0)) > 0:
						ever_bag_chk[scs] = int(ever_bag_chk[scs]) - 1
						p_st["any_day_buy_then_sell"] = int(p_st["any_day_buy_then_sell"]) + 1

	if eng.get_phase() != "game_over":
		error_count += 1

	var final_day: int = int(eng.state.get("day", 1))
	var scores: Array[Dictionary] = eng.compute_all_scores()
	var winner_id: String = String(scores[0].get("winner_id", "")) if not scores.is_empty() else ""
	var sc_by_pid: Dictionary = {}
	for sc in scores:
		sc_by_pid[String(sc["player_id"])] = sc

	for pid_k in ["p1", "p2"]:
		var st_d: Dictionary = stats_by_pid[pid_k]
		var non_final_1to1: int = 0
		var total_1to1: int = 0
		for ev_s in st_d["sell_1to1_events"]:
			var c_len: int = ((ev_s as Dictionary)["cards"] as Array).size()
			total_1to1 += c_len
			if int((ev_s as Dictionary)["day"]) < final_day:
				non_final_1to1 += c_len
		st_d["non_final_1to1_sold"] = non_final_1to1
		st_d["total_1to1_sold"] = total_1to1
		var p_end: Dictionary = eng.get_player(pid_k)
		st_d["end_blues"] = (p_end.get("inPlayBlues", []) as Array).size()
		st_d["end_greens"] = (p_end.get("inPlayGreens", []) as Array).size()
		st_d["end_events"] = (p_end.get("settledEvents", []) as Array).size()
		st_d["end_hand"] = (p_end.get("hand", []) as Array).size()
		var sc_p: Dictionary = sc_by_pid.get(pid_k, {})
		st_d["total_vp"] = int(sc_p.get("total_vp", 0))
		st_d["cards_vp"] = int(sc_p.get("cards_vp", 0))
		st_d["outside_vp"] = int(sc_p.get("outside_vp", 0))
		st_d["exp_vp"] = int(sc_p.get("exp_vp", 0))

	return {
		"seed": seed_val,
		"master_pid": master_pid,
		"hard_pid": hard_pid,
		"final_day": final_day,
		"winner_id": winner_id,
		"errors": error_count,
		"master": stats_by_pid[master_pid],
		"hard": stats_by_pid[hard_pid]
	}


func _run_mirror_benchmark(num_seeds: int, dual_role: bool) -> Dictionary:
	var total_games: int = num_seeds * 2
	print("-> [2/2] 启动 %d 局镜像%s全牌池正面对测 (%d 组种子 × 先后手互换)..." % [
		total_games,
		"双角色" if dual_role else "单角色",
		num_seeds
	])

	var m_wins: int = 0
	var h_wins: int = 0
	var ties: int = 0
	var m_p1_wins: int = 0
	var m_p2_wins: int = 0
	var total_errors: int = 0

	var sum_m_vp: float = 0.0
	var sum_h_vp: float = 0.0
	var sum_m_card_vp: float = 0.0
	var sum_h_card_vp: float = 0.0
	var sum_m_out_vp: float = 0.0
	var sum_h_out_vp: float = 0.0
	var sum_m_blues: float = 0.0
	var sum_h_blues: float = 0.0
	var max_m_blues: int = 0
	var max_h_blues: int = 0
	var sum_m_perm: float = 0.0
	var sum_h_perm: float = 0.0
	var sum_m_peak_hand: float = 0.0
	var sum_h_peak_hand: float = 0.0
	var sum_final_day: float = 0.0

	var sum_m_nonfinal_sell: int = 0
	var sum_h_nonfinal_sell: int = 0
	var sum_m_morning_bought: int = 0
	var sum_h_morning_bought: int = 0
	var sum_m_same_buy_sell: int = 0
	var sum_h_same_buy_sell: int = 0
	var sum_m_any_buy_sell: int = 0
	var sum_h_any_buy_sell: int = 0

	var sum_m_steps: int = 0
	var sum_m_usec: int = 0
	var sum_m_day_steps: int = 0
	var sum_m_day_usec: int = 0
	var max_m_usec: int = 0
	var sum_h_steps: int = 0
	var sum_h_usec: int = 0

	for i in range(num_seeds):
		var seed_v: int = 20268801 + i * 137
		for seat_idx in range(2):
			var m_pid: String = "p1" if seat_idx == 0 else "p2"
			var g: Dictionary = _run_single_head_to_head(seed_v, m_pid, dual_role)
			total_errors += int(g["errors"])
			var ms: Dictionary = g["master"]
			var hs: Dictionary = g["hard"]
			var w_id: String = String(g["winner_id"])

			var res_tag: String = "TIE"
			if w_id == m_pid:
				m_wins += 1
				if m_pid == "p1":
					m_p1_wins += 1
				else:
					m_p2_wins += 1
				res_tag = "MASTER_WIN"
			elif w_id == String(g["hard_pid"]):
				h_wins += 1
				res_tag = "HARD_WIN"
			else:
				ties += 1

			sum_m_vp += float(ms["total_vp"])
			sum_h_vp += float(hs["total_vp"])
			sum_m_card_vp += float(ms["cards_vp"])
			sum_h_card_vp += float(hs["cards_vp"])
			sum_m_out_vp += float(ms["outside_vp"])
			sum_h_out_vp += float(hs["outside_vp"])
			sum_m_blues += float(ms["end_blues"])
			sum_h_blues += float(hs["end_blues"])
			max_m_blues = maxi(max_m_blues, int(ms["end_blues"]))
			max_h_blues = maxi(max_h_blues, int(hs["end_blues"]))
			sum_m_perm += float(int(ms["end_blues"]) + int(ms["end_greens"]))
			sum_h_perm += float(int(hs["end_blues"]) + int(hs["end_greens"]))
			sum_m_peak_hand += float(ms["peak_hand"])
			sum_h_peak_hand += float(hs["peak_hand"])
			sum_final_day += float(g["final_day"])

			sum_m_nonfinal_sell += int(ms["non_final_1to1_sold"])
			sum_h_nonfinal_sell += int(hs["non_final_1to1_sold"])
			sum_m_morning_bought += int(ms["morning_bought_total"])
			sum_h_morning_bought += int(hs["morning_bought_total"])
			sum_m_same_buy_sell += int(ms["same_day_buy_then_sell"])
			sum_h_same_buy_sell += int(hs["same_day_buy_then_sell"])
			sum_m_any_buy_sell += int(ms["any_day_buy_then_sell"])
			sum_h_any_buy_sell += int(hs["any_day_buy_then_sell"])

			sum_m_steps += int(ms["step_count"])
			sum_m_usec += int(ms["total_usec"])
			sum_m_day_steps += int(ms["day_step_count"])
			sum_m_day_usec += int(ms["day_usec"])
			max_m_usec = maxi(max_m_usec, int(ms["max_usec"]))
			sum_h_steps += int(hs["step_count"])
			sum_h_usec += int(hs["total_usec"])

			print("   [G%02d Seed=%d Master=%s D%d] %-10s | VP: M=%3d vs H=%3d (%+d) | 蓝牌: M=%2d vs H=%2d | 非收官1:1卖牌: M=%d vs H=%d | M均耗=%.1fms" % [
				i * 2 + seat_idx + 1,
				seed_v,
				m_pid,
				int(g["final_day"]),
				res_tag,
				int(ms["total_vp"]),
				int(hs["total_vp"]),
				int(ms["total_vp"]) - int(hs["total_vp"]),
				int(ms["end_blues"]),
				int(hs["end_blues"]),
				int(ms["non_final_1to1_sold"]),
				int(hs["non_final_1to1_sold"]),
				(float(ms["total_usec"]) / 1000.0) / float(maxi(1, int(ms["step_count"])))
			])

	var fg: float = float(maxi(1, total_games))
	var win_rate: float = 100.0 * float(m_wins) / fg
	var avg_m_vp: float = sum_m_vp / fg
	var avg_h_vp: float = sum_h_vp / fg
	var avg_diff_vp: float = (sum_m_vp - sum_h_vp) / fg
	var avg_m_blues: float = sum_m_blues / fg
	var avg_h_blues: float = sum_h_blues / fg
	var avg_m_sell: float = float(sum_m_nonfinal_sell) / fg
	var avg_h_sell: float = float(sum_h_nonfinal_sell) / fg
	var m_same_dump_rate: float = 100.0 * float(sum_m_same_buy_sell) / float(maxi(1, sum_m_morning_bought))
	var h_same_dump_rate: float = 100.0 * float(sum_h_same_buy_sell) / float(maxi(1, sum_h_morning_bought))
	var m_any_dump_rate: float = 100.0 * float(sum_m_any_buy_sell) / float(maxi(1, sum_m_morning_bought))
	var h_any_dump_rate: float = 100.0 * float(sum_h_any_buy_sell) / float(maxi(1, sum_h_morning_bought))
	var m_avg_ms: float = (float(sum_m_usec) / 1000.0) / float(maxi(1, sum_m_steps))
	var m_day_avg_ms: float = (float(sum_m_day_usec) / 1000.0) / float(maxi(1, sum_m_day_steps))
	var m_max_ms: float = float(max_m_usec) / 1000.0
	var h_avg_ms: float = (float(sum_h_usec) / 1000.0) / float(maxi(1, sum_h_steps))

	print("======================================================================")
	print("[Master AI vs Hard AI 镜像 %d 局汇总报告]" % total_games)
	print("1. 胜负与净胜分差:")
	print("   - 战绩: Master 胜 %d / 负 %d / 平 %d (胜率 %.1f%% | 先手P1胜 %d/%d, 后手P2胜 %d/%d)" % [
		m_wins, h_wins, ties, win_rate, m_p1_wins, num_seeds, m_p2_wins, num_seeds
	])
	print("   - 场均总分: Master %.2f vs Hard %.2f (场均净胜分差 %+.2f | 平均完赛天数 D%.2f)" % [
		avg_m_vp, avg_h_vp, avg_diff_vp, sum_final_day / fg
	])
	print("   - 场均牌面分: Master %.2f vs Hard %.2f | 场均院外坐标分: Master %.2f vs Hard %.2f" % [
		sum_m_card_vp / fg, sum_h_card_vp / fg, sum_m_out_vp / fg, sum_h_out_vp / fg
	])
	print("2. 蓝卡引擎与手牌厚度:")
	print("   - 场均在场蓝卡: Master %.2f 张 (峰值 %d 张) vs Hard %.2f 张 (峰值 %d 张)" % [
		avg_m_blues, max_m_blues, avg_h_blues, max_h_blues
	])
	print("   - 场均在场常驻总牌数(蓝+绿): Master %.2f 张 vs Hard %.2f 张 | 场均峰值手牌: Master %.2f 张 vs Hard %.2f 张" % [
		sum_m_perm / fg, sum_h_perm / fg, sum_m_peak_hand / fg, sum_h_peak_hand / fg
	])
	print("3. 非收官日 1:1 贱卖手牌与晨间买后即卖率:")
	print("   - 场均非收官日 1:1 卖牌: Master %.2f 张 vs Hard %.2f 张" % [avg_m_sell, avg_h_sell])
	print("   - 晨间当日买后即卖率: Master %.2f%% (%d/%d) vs Hard %.2f%% (%d/%d)" % [
		m_same_dump_rate, sum_m_same_buy_sell, sum_m_morning_bought,
		h_same_dump_rate, sum_h_same_buy_sell, sum_h_morning_bought
	])
	print("   - 晨间跨天买后被卖率: Master %.2f%% (%d/%d) vs Hard %.2f%% (%d/%d)" % [
		m_any_dump_rate, sum_m_any_buy_sell, sum_m_morning_bought,
		h_any_dump_rate, sum_h_any_buy_sell, sum_h_morning_bought
	])
	print("4. 决策性能与稳定性:")
	print("   - 全阶段单步均耗: Master %.2f ms vs Hard %.2f ms | 日间单步均耗: Master %.2f ms | 单步峰值: %.2f ms" % [
		m_avg_ms, h_avg_ms, m_day_avg_ms, m_max_ms
	])
	print("   - 异常与卡死次数: %d" % total_errors)
	print("======================================================================")

	_ok(total_errors == 0, "全部对测零报错零卡死完成")
	return {
		"errors": total_errors,
		"win_rate": win_rate,
		"avg_diff_vp": avg_diff_vp,
		"avg_m_blues": avg_m_blues,
		"avg_h_blues": avg_h_blues,
		"avg_m_sell": avg_m_sell,
		"avg_h_sell": avg_h_sell,
		"m_avg_ms": m_avg_ms
	}
