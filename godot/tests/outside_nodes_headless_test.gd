extends SceneTree

## 《白屋 · 逃离圣心医院》院外世界坐标探明机制（8 处原著坐标 A2+B2 四角登场）专项无头单元测试
## 覆盖：
## 1. 数据表完整性、恒等式 clueCost == reqCount + 3、A/B 分层抽样 100 局分布与吞吐量区间（26~29 线索且保底 6 线索）
## 2. 单人与双人先到先得唯一性、在场常驻标志判定（红牌与手牌不计入，角色/天赋/绿牌/蓝牌/bonusTags 计入）
## 3. 线索扣减与微回馈（理智/羁绊/体力封顶 100 边界、理智归零疯狂态禁用）
## 4. 系统 9 条硬隔离边界（不推路线轨、不加实验价值、不计入摸清外围与核心渗透、不触发 C57 监控死角、不反哺常驻标志）
## 5. 无损一键撤回（Undo）全状态回滚
## 6. 新存档码与隔离目录保存读取、以及不含 outsideNodes 字段的旧版存档反序列化向后兼容

const SerializerLib := preload("res://scripts/core/state_serializer.gd")
const SaveManagerScript := preload("res://scripts/core/save_manager.gd")

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("============================================================")
	print("[OutsideNodes Test] 启动院外坐标探明机制专项无头单元测试")
	print("============================================================")

	_test_data_table_and_stratified_sampling()
	_test_in_play_tags_and_exclusivity()
	_test_micro_rewards_caps_and_madness_gate()
	_test_system_isolation_boundaries()
	_test_lossless_undo()
	_test_serialization_and_legacy_save_compat()

	print("------------------------------------------------------------")
	print("[OutsideNodes Test] 断言通过: %d, 失败: %d" % [_passed, _failed])
	print("============================================================")
	if _failed > 0:
		quit(1)
	else:
		quit(0)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		var err := "%s (期望=%s, 实际=%s)" % [msg, str(expected), str(actual)]
		push_error("[FAIL] " + err)
		print("[FAIL] " + err)


func _find_card_with_type_and_tag(engine: WhiteRoomEngine, ctype: String, tag_key: String) -> String:
	for raw_c in engine._cards_list:
		var c: Dictionary = raw_c
		if String(c.get("type", "")) == ctype and (c.get("tags", []) as Array).has(tag_key):
			return String(c["id"])
	return ""


func _prepare_day_action_engine(mode: String = "vs_ai", active_out_ids: Array = []) -> WhiteRoomEngine:
	var eng := WhiteRoomEngine.new()
	eng.start_new_match(mode, ["season1"], false, 20261209)
	var s: Dictionary = eng._clone_canonical_state(eng.state)
	s["phase"] = "day_action"
	s["day"] = 5
	s["activePlayerIndex"] = 0
	s["pendingPrompt"] = null
	if not active_out_ids.is_empty():
		s["activeOutsideNodeIds"] = active_out_ids.duplicate()
	s["outsideNodeOwners"] = {}
	for raw_p in s["players"]:
		var p: Dictionary = raw_p
		p["roleId"] = "R01"
		p["roleIds"] = ["R01"]
		p["talentIds"] = []
		p["inPlayGreens"] = []
		p["inPlayBlues"] = []
		p["settledEvents"] = []
		p["hand"] = []
		p["bonusTags"] = []
		p["sanity"] = 70
		p["bond"] = 25
		p["expValue"] = 24
		p["passedToday"] = false
		p["actionsTakenThisTurn"] = 0
		(p["resources"] as Dictionary)["stamina"] = 30
		(p["resources"] as Dictionary)["clue"] = 20
	eng._set_state(s)
	eng._undo_stack.clear()
	return eng


func _test_data_table_and_stratified_sampling() -> void:
	var eng := WhiteRoomEngine.new()
	_assert_eq(eng._outside_nodes_list.size(), 8, "配置表共收录 8 处原著院外坐标")

	var group_a_cnt := 0
	var group_b_cnt := 0
	var seen_tags := {}
	var semi_en := String.chr(59)
	var semi_zh := String.chr(65307)

	for raw_nd in eng._outside_nodes_list:
		var nd: Dictionary = raw_nd
		var oid := String(nd.get("id", ""))
		var grp := String(nd.get("group", ""))
		var rtag := String(nd.get("reqTag", ""))
		var rcnt := int(nd.get("reqCount", 0))
		var cost := int(nd.get("clueCost", 0))
		var lore := String(nd.get("loreText", ""))
		if grp == "A":
			group_a_cnt += 1
		elif grp == "B":
			group_b_cnt += 1
		seen_tags[rtag] = true
		_assert_eq(cost, rcnt + 3, "%s 严格满足 clueCost == reqCount + 3" % oid)
		_assert_true(not lore.contains(semi_en) and not lore.contains(semi_zh), "%s 图鉴文案不含禁用分号" % oid)

	_assert_eq(group_a_cnt, 4, "高频组 A 共 4 处坐标")
	_assert_eq(group_b_cnt, 4, "专精组 B 共 4 处坐标")
	_assert_eq(seen_tags.size(), 8, "8 处坐标不重不漏覆盖 8 种核心精神标志")

	# 验证 100 个不同种子的 A2 + B2 分层抽样与吞吐量约束
	for i in range(100):
		eng.start_new_match("vs_ai", ["season1"], false, 10000 + i * 37)
		var act_ids := eng.get_active_outside_node_ids()
		_assert_eq(act_ids.size(), 4, "Seed %d 开局抽出 4 处院外坐标" % i)
		var uniq := {}
		var a_in := 0
		var b_in := 0
		var sum_clues := 0
		var has_six := false
		for idx in range(act_ids.size()):
			var aid := act_ids[idx]
			uniq[aid] = true
			var def := eng.get_outside_node_def(aid)
			var g := String(def.get("group", ""))
			var c := int(def.get("clueCost", 0))
			sum_clues += c
			if c == 6:
				has_six = true
			if g == "A":
				a_in += 1
			elif g == "B":
				b_in += 1
			if idx == 0 or idx == 2:
				_assert_eq(g, "A", "NW/NE 槽位固定落位高频组 A")
			else:
				_assert_eq(g, "B", "SW/SE 槽位固定落位专精组 B")
		_assert_eq(uniq.size(), 4, "同局 4 处院外坐标无重复")
		_assert_eq(a_in, 2, "同局高频组 A 必出 2 处")
		_assert_eq(b_in, 2, "同局专精组 B 必出 2 处")
		_assert_true(sum_clues >= 26 and sum_clues <= 29, "全桌 4 节点线索总容量严锁 26~29 点")
		_assert_true(has_six, "每局 100% 保底至少 1 处 6 线索低门槛坐标")

	# 教学局固定 4 处
	eng.start_tutorial_match()
	_assert_eq(eng.get_active_outside_node_ids().size(), 4, "教学局固定配置 4 处院外坐标")


func _test_in_play_tags_and_exclusivity() -> void:
	var all_four := ["out_yueting_customs", "out_xingluo_pier", "out_qianling_city", "out_baiye_garden"]
	var eng := _prepare_day_action_engine("vs_ai", all_four)

	var red_psy := _find_card_with_type_and_tag(eng, "red", "psy")
	var green_psy := _find_card_with_type_and_tag(eng, "green", "psy")
	var blue_psy := _find_card_with_type_and_tag(eng, "blue", "psy")
	_assert_true(red_psy != "" and green_psy != "" and blue_psy != "", "找到红/绿/蓝三种异能测试牌")

	var s: Dictionary = eng._clone_canonical_state(eng.state)
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["roleId"] = "R02"
	p1["roleIds"] = ["R02"]
	# 塞入 5 张已结算红牌和 5 张未打出手牌 -> 异能在场数仍只能是角色 R02 自带的 1 个！
	p1["settledEvents"] = [red_psy, red_psy, red_psy, red_psy, red_psy]
	p1["hand"] = [green_psy, green_psy, green_psy, green_psy, green_psy]
	eng._set_state(s)

	var chk_blocked := eng.can_explore_outside_node("p1", "out_yueting_customs")
	_assert_eq(bool(chk_blocked["ok"]), false, "红牌与手牌标志不计入，1 < 5 无法探明月庭海关")
	_assert_eq(int(chk_blocked["current_tag_count"]), 1, "在场异能标志仅计入角色 R02 的 1 枚")

	# 加入 T02(psy 天赋) + 1 绿牌 + 1 蓝牌 + 1 bonusTag => 1 + 1 + 1 + 1 + 1 = 5 枚！
	var s2: Dictionary = eng._clone_canonical_state(eng.state)
	var p1_b: Dictionary = (s2["players"] as Array)[0]
	p1_b["talentIds"] = ["T02"]
	p1_b["inPlayGreens"] = [green_psy]
	p1_b["inPlayBlues"] = [blue_psy]
	p1_b["bonusTags"] = ["psy"]
	eng._set_state(s2)

	var chk_ready := eng.can_explore_outside_node("p1", "out_yueting_customs")
	_assert_eq(int(chk_ready["current_tag_count"]), 5, "角色+天赋+绿牌+蓝牌+bonusTags 合计 5 枚异能标志")
	_assert_eq(bool(chk_ready["ok"]), true, "满 5 枚异能且有 20 线索可探明月庭海关")

	var res := eng.explore_outside_node("p1", "out_yueting_customs")
	_assert_eq(bool(res["ok"]), true, "p1 成功探明月庭海关")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 12, "扣除 8 点线索剩余 12 点")
	_assert_eq(String((eng.state["outsideNodeOwners"] as Dictionary).get("out_yueting_customs", "")), "p1", "归属记录为 p1")

	# 唯一先到先得校验：p1 不可重复探明，切换到 p2 即使凑齐 6 个异能也不可再抢
	var chk_dup_self := eng.can_explore_outside_node("p1", "out_yueting_customs")
	_assert_eq(bool(chk_dup_self["ok"]), false, "同一玩家不可重复探明已归档的院外坐标")

	var s3: Dictionary = eng._clone_canonical_state(eng.state)
	s3["activePlayerIndex"] = 1
	var p2: Dictionary = (s3["players"] as Array)[1]
	p2["bonusTags"] = ["psy", "psy", "psy", "psy", "psy", "psy"]
	(p2["resources"] as Dictionary)["clue"] = 20
	eng._set_state(s3)

	var chk_dup_opp := eng.can_explore_outside_node("p2", "out_yueting_customs")
	_assert_eq(bool(chk_dup_opp["ok"]), false, "对手 p2 不可抢占已被 p1 先手探明的院外坐标")
	var res_opp := eng.explore_outside_node("p2", "out_yueting_customs")
	_assert_eq(bool(res_opp["ok"]), false, "对手执行探明已占节点返回失败")


func _test_micro_rewards_caps_and_madness_gate() -> void:
	var nodes_7 := ["out_qianling_city", "out_chaohai_tower", "out_baiye_garden", "out_qicai_house"]
	var eng := _prepare_day_action_engine("solo", nodes_7)
	var s: Dictionary = eng._clone_canonical_state(eng.state)
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["sanity"] = 98
	p1["bond"] = 97
	(p1["resources"] as Dictionary)["stamina"] = 10
	(p1["resources"] as Dictionary)["clue"] = 30
	p1["bonusTags"] = [
		"outside", "outside", "outside", "outside",
		"scheme", "scheme", "scheme", "scheme",
		"bond", "bond", "bond", "bond",
		"trust", "trust", "trust"
	]
	eng._set_state(s)

	# 1. 阡陵城：7 线索 -> +2 VP, 理智 98 + 4 -> 封顶 100
	var r1 := eng.explore_outside_node("p1", "out_qianling_city")
	_assert_eq(bool(r1["ok"]), true, "成功探明阡陵城")
	_assert_eq(int(eng.get_player("p1")["sanity"]), 100, "阡陵城 +4 理智严格封顶 100")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 23, "扣除 7 点线索剩 23")

	# 2. 白夜花园：7 线索 -> +2 VP, 羁绊 97 + 5 -> 封顶 100
	var r2 := eng.explore_outside_node("p1", "out_baiye_garden")
	_assert_eq(bool(r2["ok"]), true, "成功探明白夜花园")
	_assert_eq(int(eng.get_player("p1")["bond"]), 100, "白夜花园 +5 羁绊严格封顶 100")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 16, "扣除 7 点线索剩 16")

	# 3. 朝海大厦：7 线索 -> +2 VP, 体力 10 + 2 -> 12
	var r3 := eng.explore_outside_node("p1", "out_chaohai_tower")
	_assert_eq(bool(r3["ok"]), true, "成功探明朝海大厦")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 12, "朝海大厦返还 +2 体力")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 9, "扣除 7 点线索剩 9")

	# 4. 理智归零疯狂态下不可探明院外坐标
	var s_mad: Dictionary = eng._clone_canonical_state(eng.state)
	((s_mad["players"] as Array)[0] as Dictionary)["sanity"] = 0
	eng._set_state(s_mad)
	var chk_mad := eng.can_explore_outside_node("p1", "out_qicai_house")
	_assert_eq(bool(chk_mad["ok"]), false, "理智归零疯狂态下禁止探明院外坐标")


func _test_system_isolation_boundaries() -> void:
	var four_nodes := ["out_yueting_customs", "out_qianling_city", "out_wutong_ridge", "out_xingluo_pier"]
	var eng := _prepare_day_action_engine("solo", four_nodes)
	var s: Dictionary = eng._clone_canonical_state(eng.state)
	(s["tracks"] as Dictionary)["route"] = 5
	# 激活全量里程碑与奖项池并锁定核心渗透奖项用于验证关联与边界
	s["activeMilestoneIds"] = eng._get_all_milestone_ids()
	s["activeAwardIds"] = eng._get_all_award_ids()
	s["fundedAwards"] = [{"awardId": "aw_inner", "fundedByPlayerId": "p1"}]
	var p1: Dictionary = (s["players"] as Array)[0]
	# 放入蓝牌 C57 监控死角（v2.4.6 onLightMapNode: includeOutside=true, +3 体力）
	p1["inPlayBlues"] = ["C57"]
	p1["expValue"] = 22
	(p1["resources"] as Dictionary)["stamina"] = 20
	(p1["resources"] as Dictionary)["clue"] = 30
	p1["bonusTags"] = [
		"psy", "psy", "psy", "psy", "psy",
		"freedom", "freedom", "freedom",
		"sanity", "sanity", "sanity"
	]
	eng._set_state(s)

	var tags_before := eng.count_player_tags("p1").duplicate(true)

	# 探明月庭海关（8 线索 -> 3 VP）与梧桐岭（6 线索 -> 2 VP）与星落码头（6 线索 -> 2 VP）共 3 处
	_assert_true(bool(eng.explore_outside_node("p1", "out_yueting_customs")["ok"]), "探明月庭海关")
	_assert_true(bool(eng.explore_outside_node("p1", "out_wutong_ridge")["ok"]), "探明梧桐岭")
	_assert_true(bool(eng.explore_outside_node("p1", "out_xingluo_pier")["ok"]), "探明星落码头")

	# 隔离断言 1：路线进度条仍为 5，实验价值仍为 22
	_assert_eq(int((eng.state["tracks"] as Dictionary)["route"]), 5, "探明院外坐标绝不推进院内路线进度条")
	_assert_eq(int(eng.get_player("p1")["expValue"]), 22, "探明院外坐标绝不增加实验价值")

	# 联动与隔离断言 2：C57 监控死角携带 includeOutside=true 准确触发 3 次共 +6 体力（20 -> 26），线索精准扣掉 8+6+6=20 剩 10
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["stamina"]), 26, "探明 3 处院外坐标准确触发 C57 监控死角返 6 体力")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 10, "探明院外坐标不触发额外返线索")

	# 隔离断言 3：不反哺任何额外常驻标志
	var tags_after := eng.count_player_tags("p1")
	for tk in tags_before.keys():
		_assert_eq(int(tags_after.get(tk, 0)), int(tags_before[tk]), "探明后不额外赠送 %s 常驻标志" % String(tk))

	# 隔离与 v2.4.2 合流指标断言 4：院内房间计数仍为 0，且 3 处院外坐标计入摸清外围（3/6 未达单人门槛）与核心渗透地图总分（7/9）
	_assert_eq(eng._get_milestone_metric_value(eng.state, eng.get_player("p1"), "lit_nodes"), 0, "院内点亮房间数 lit_nodes 仍为 0")
	_assert_eq(eng._get_milestone_metric_value(eng.state, eng.get_player("p1"), "inner_lit_nodes"), 0, "院内内圈房间数 inner_lit_nodes 仍为 0")
	var ms_list := eng.get_milestones_status("p1")
	for m in ms_list:
		if String(m.get("id", "")) == "ms_route":
			_assert_eq(int(m.get("current_value", -1)), 3, "摸清外围 total_lit_and_outside_nodes 计入 3 处已探明院外坐标")
			_assert_eq(int(m.get("target_value", -1)), 6, "单人模式摸清外围门槛为 6")
			_assert_eq(bool(m.get("can_claim", true)), false, "仅探明 3 处院外坐标不可宣告摸清外围")

	var aw_list := eng.get_awards_status("p1")
	for a in aw_list:
		if String(a.get("id", "")) == "aw_inner":
			_assert_eq(int(a.get("current_value", -1)), 7, "核心渗透 map_total_vp 准确计入 7 点院外探明因果力")
			_assert_eq(int(a.get("solo_threshold", -1)), 9, "核心渗透单人达标门槛为 9")

	# 计分断言：3 + 2 + 2 = 7 分并入 map_vp 与 total_vp
	var sc := eng.compute_score_breakdown("p1")
	_assert_eq(int(sc.get("inner_map_vp", -1)), 0, "院内房间分为 0")
	_assert_eq(int(sc.get("outside_vp", -1)), 7, "院外探明分为 3+2+2=7")
	_assert_eq(int(sc.get("map_vp", -1)), 7, "总地图分准确合并院外 7 分")
	_assert_eq((sc.get("outside_details", []) as Array).size(), 3, "得分明细记录 3 条院外坐标")

	# 日志无分号校验
	var semi_en := String.chr(59)
	var semi_zh := String.chr(65307)
	for ln in eng.state.get("logs", []):
		var ls := String(ln)
		_assert_true(not ls.contains(semi_en) and not ls.contains(semi_zh), "引擎日志零分号")


func _test_lossless_undo() -> void:
	var four_nodes := ["out_qianling_city", "out_wutong_ridge", "out_yueting_customs", "out_xingluo_pier"]
	var eng := _prepare_day_action_engine("vs_ai", four_nodes)
	var s: Dictionary = eng._clone_canonical_state(eng.state)
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["sanity"] = 60
	(p1["resources"] as Dictionary)["clue"] = 15
	p1["bonusTags"] = ["outside", "outside", "outside", "outside"]
	eng._set_state(s)
	eng._undo_stack.clear()

	# 第 1 动探明阡陵城（7 线索 -> +2 VP, +4 理智，尚未移交回合给 p2）
	var res := eng.explore_outside_node("p1", "out_qianling_city")
	_assert_eq(bool(res["ok"]), true, "第 1 动探明阡陵城成功")
	_assert_eq(int(eng.get_player("p1")["sanity"]), 64, "探明后理智升至 64")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 8, "探明后线索降至 8")
	_assert_eq(eng.can_undo(), true, "探明院外坐标不涉隐藏信息与随机数，100% 支持撤回")

	var u_res := eng.undo()
	_assert_eq(bool(u_res.get("ok", false)), true, "执行一键撤回成功")
	_assert_eq(int(eng.get_player("p1")["sanity"]), 60, "撤回后理智还原为 60")
	_assert_eq(int((eng.get_player("p1")["resources"] as Dictionary)["clue"]), 15, "撤回后 7 点线索全额退回")
	_assert_eq((eng.state["outsideNodeOwners"] as Dictionary).is_empty(), true, "撤回后院外归属字典清空")
	_assert_eq(int(eng.get_player("p1")["actionsTakenThisTurn"]), 0, "撤回后本回合已用动作数归 0")
	_assert_eq(int(eng.compute_score_breakdown("p1").get("outside_vp", -1)), 0, "撤回后院外得分归 0")


func _test_serialization_and_legacy_save_compat() -> void:
	var four_nodes := ["out_wangyou_bridge", "out_baiye_garden", "out_chaohai_tower", "out_qicai_house"]
	var eng := _prepare_day_action_engine("vs_ai", four_nodes)
	var s: Dictionary = eng._clone_canonical_state(eng.state)
	var p1: Dictionary = (s["players"] as Array)[0]
	p1["bonusTags"] = ["bond", "bond", "bond", "bond"]
	eng._set_state(s)
	_assert_true(bool(eng.explore_outside_node("p1", "out_baiye_garden")["ok"]), "存档前探明白夜花园")

	# 1. 跨端存档码编解码校验
	var bundle := eng.export_canonical_bundle(0)
	var code := SerializerLib.encode_save_code({"day": 5}, bundle["canonical_state"], {})
	var decoded := SerializerLib.decode_save_code(code)
	_assert_eq(bool(decoded.get("ok", false)), true, "含院外坐标的存档码解码成功")

	var eng2 := WhiteRoomEngine.new()
	_assert_eq(eng2.load_canonical_state(decoded["canonical_state"]), true, "新引擎加载存档码状态成功")
	_assert_eq(eng2.get_active_outside_node_ids(), four_nodes, "反序列化完整保留 4 处登场院外坐标")
	_assert_eq(String((eng2.state["outsideNodeOwners"] as Dictionary).get("out_baiye_garden", "")), "p1", "反序列化完整保留白夜花园占领归属")
	_assert_eq(int(eng2.compute_score_breakdown("p1").get("outside_vp", 0)), 2, "反序列化后院外计分一致")

	# 2. SaveManager 隔离目录读写测试（绝不触碰 user://saves/autosave_live.json）
	var tmp_dir := ProjectSettings.globalize_path("user://test_outside_saves_isolated_" + str(Time.get_ticks_usec()))
	var sm := SaveManagerScript.new()
	sm.set_base_dir_for_test(tmp_dir)
	var save_res := sm.save_manual_slot(1, "院外测试档", "M_test_outside", eng, {"scroll_y": 0})
	_assert_eq(bool(save_res.get("ok", false)), true, "隔离测试目录手动槽位写入成功")
	var load_res := sm.load_record_bundle("manual_1")
	_assert_eq(bool(load_res.get("ok", false)), true, "隔离测试目录手动槽位读取成功")
	var loaded_st: Dictionary = load_res.get("canonical_state", {})
	_assert_eq(String((loaded_st.get("outsideNodeOwners", {}) as Dictionary).get("out_baiye_garden", "")), "p1", "文件存档完整还原院外归属")
	_cleanup_temp_dir(tmp_dir)

	# 3. 旧版存档（完全剥离 activeOutsideNodeIds、outsideNodeOwners、outsideExplored）向后兼容测试
	var legacy_raw: Dictionary = JSON.parse_string(JSON.stringify(bundle["canonical_state"]))
	legacy_raw.erase("activeOutsideNodeIds")
	legacy_raw.erase("outsideNodeOwners")
	var pstats: Dictionary = legacy_raw.get("playerStats", {})
	for pk in pstats.keys():
		(pstats[pk] as Dictionary).erase("outsideExplored")

	var san_legacy := SerializerLib.sanitize_canonical_state(legacy_raw)
	_assert_eq(bool(san_legacy.get("ok", false)), true, "不含 outsideNodes 字段的旧存档通过状态清洗器")
	var eng_legacy := WhiteRoomEngine.new()
	_assert_eq(eng_legacy.load_canonical_state(legacy_raw), true, "旧存档在引擎中无损加载零报错")
	_assert_eq(eng_legacy.get_active_outside_node_ids().size(), 0, "旧存档默认登场院外坐标为空数组")
	_assert_eq(int(eng_legacy.compute_score_breakdown("p1").get("outside_vp", -1)), 0, "旧存档院外计分安全为 0")


func _cleanup_temp_dir(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if fn != "." and fn != "..":
			var full := dir_path.path_join(fn)
			if da.current_is_dir():
				_cleanup_temp_dir(full)
				da.remove(fn)
			else:
				da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()
	var parent_da := DirAccess.open(dir_path.get_base_dir())
	if parent_da != null:
		parent_da.remove(dir_path.get_file())
