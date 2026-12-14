class_name WhiteRoomEngine
extends RefCounted

## 《白屋 · 逃离圣心医院》核心规则状态机与安全撤回引擎

const SerializerLib := preload("res://scripts/core/state_serializer.gd")

const ALL_ATTR_KEYS: Array[String] = [
	"physique", "compute", "charm", "freedom", "perception", "scheme"
]
const ALL_RES_KEYS: Array[String] = [
	"stamina", "psy", "trust", "opp", "clue", "hazard"
]
const ALL_TAG_KEYS: Array[String] = [
	"psy", "trust", "clue", "scheme", "freedom", "sanity",
	"truth", "bond", "outside", "place", "item", "event"
]
const STANDARD_ACTION_KEYS: Array[String] = [
	"discard_card", "meditate", "cuddle", "act_cute", "sabotage", "cooperate_exp", "scout_route"
]
const HIDDEN_PROMPT_KINDS: Array[String] = [
	"salvage_discard", "peek_two_pick_one", "peek_buy_top"
]

const PRIO_CHOOSE_EFFECT: int = 8
const PRIO_BURST_RESOURCE: int = 9
const PRIO_FREE_RELATION: int = 12
const PRIO_SELECT_ITEM_TOKEN: int = 15
const PRIO_LIGHT_MAP_NODE: int = 20
const PRIO_SCALED_GAIN: int = 21
const PRIO_LOOK_TOP_PICK_ONE: int = 22
const PRIO_SALVAGE_DISCARD: int = 25
const PRIO_DRAW_THEN_DISCARD: int = 30
const PRIO_PEEK_TOP_BUY: int = 35
const PRIO_RESET_PANEL_CURSOR: int = 50

const TUTORIAL_V247_ROUTE_MAX: int = 3
const TUTORIAL_V247_AUTHORITY_MAX: int = 2
const TUTORIAL_V247_CHAOS_MAX: int = 2
const TUTORIAL_V247_MID_RING_AUTH_REQ: int = 1
const TUTORIAL_V247_DAY2_MORNING: Array[String] = ["C108", "C61", "C11", "C77"]
const TUTORIAL_V247_DAY3_MORNING: Array[String] = ["C40", "C216", "C43", "C168"]
const TUTORIAL_V247_DAY3_TOP_DECK: Array[String] = ["C69", "C22"]

static var _fallback_db_loaded: bool = false
static var _fb_balance: Dictionary = {}
static var _fb_labels: Dictionary = {}
static var _fb_memory_chapters: Array = []
static var _fb_cards_list: Array = []
static var _fb_cards_by_id: Dictionary = {}
static var _fb_roles_list: Array = []
static var _fb_roles_by_id: Dictionary = {}
static var _fb_talents_list: Array = []
static var _fb_talents_by_id: Dictionary = {}
static var _fb_map_nodes_by_id: Dictionary = {}
static var _fb_outside_nodes_list: Array = []
static var _fb_outside_nodes_by_id: Dictionary = {}
static var _fb_panels_by_id: Dictionary = {}
static var _fb_milestones_by_id: Dictionary = {}
static var _fb_awards_by_id: Dictionary = {}

var state: Dictionary = {}
var visual_events: Array[Dictionary] = []
var max_undo_depth: int = 24
var _undo_stack: Array[Dictionary] = []
var sim_blind_mode: bool = false
var sim_blind_deck_avail: int = 0
var sim_blind_discard_avail: int = 0
var sim_blind_events: Array[Dictionary] = []

var _balance: Dictionary = {}
var _labels: Dictionary = {}
var _memory_chapters: Array = []
var _cards_list: Array = []
var _cards_by_id: Dictionary = {}
var _roles_list: Array = []
var _roles_by_id: Dictionary = {}
var _talents_list: Array = []
var _talents_by_id: Dictionary = {}
var _map_nodes_by_id: Dictionary = {}
var _outside_nodes_list: Array = []
var _outside_nodes_by_id: Dictionary = {}
var _panels_by_id: Dictionary = {}
var _milestones_by_id: Dictionary = {}
var _awards_by_id: Dictionary = {}


class SeededRng extends RefCounted:
	var rng_state: int = 0x6d2b79f5

	func _init(seed_val: int) -> void:
		rng_state = seed_val & 0xffffffff
		if rng_state == 0:
			rng_state = 0x6d2b79f5

	func get_state() -> int:
		return rng_state

	static func _imul32(a: int, b: int) -> int:
		var a_lo: int = a & 0xffff
		var a_hi: int = (a >> 16) & 0xffff
		var b_lo: int = b & 0xffff
		var b_hi: int = (b >> 16) & 0xffff
		return (a_lo * b_lo + (((a_hi * b_lo + a_lo * b_hi) & 0xffff) << 16)) & 0xffffffff

	func next_float() -> float:
		rng_state = (rng_state + 0x6d2b79f5) & 0xffffffff
		var t: int = rng_state
		t = _imul32(t ^ ((t >> 15) & 0x1ffff), t | 1)
		t = (t ^ ((t + _imul32(t ^ ((t >> 7) & 0x1ffffff), t | 61)) & 0xffffffff)) & 0xffffffff
		var out_u32: int = (t ^ ((t >> 14) & 0x3ffff)) & 0xffffffff
		return float(out_u32) / 4294967296.0

	func shuffle(items: Array) -> Array:
		var arr: Array = items.duplicate()
		var i: int = arr.size() - 1
		while i > 0:
			var j: int = int(floor(next_float() * float(i + 1)))
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
			i -= 1
		return arr


func _init(auto_init_state: bool = true) -> void:
	if auto_init_state:
		_bind_database()
		var init_s: Dictionary = _create_deck_box_state("solo", [], false, 20261130)
		_set_state(init_s)


func fork_for_simulation(custom_canonical_state: Dictionary, blind_mode: bool = false, blind_deck_avail: int = 0, blind_discard_avail: int = 0) -> WhiteRoomEngine:
	var sim := WhiteRoomEngine.new(false)
	sim._balance = _balance
	sim._labels = _labels
	sim._memory_chapters = _memory_chapters
	sim._cards_list = _cards_list
	sim._cards_by_id = _cards_by_id
	sim._roles_list = _roles_list
	sim._roles_by_id = _roles_by_id
	sim._talents_list = _talents_list
	sim._talents_by_id = _talents_by_id
	sim._map_nodes_by_id = _map_nodes_by_id
	sim._outside_nodes_list = _outside_nodes_list
	sim._outside_nodes_by_id = _outside_nodes_by_id
	sim._panels_by_id = _panels_by_id
	sim._milestones_by_id = _milestones_by_id
	sim._awards_by_id = _awards_by_id
	sim.max_undo_depth = 0
	sim.sim_blind_mode = blind_mode
	sim.sim_blind_deck_avail = blind_deck_avail
	sim.sim_blind_discard_avail = blind_discard_avail
	if not custom_canonical_state.has("activeMilestoneIds") and state.has("activeMilestoneIds"):
		custom_canonical_state["activeMilestoneIds"] = (state["activeMilestoneIds"] as Array).duplicate()
	if not custom_canonical_state.has("activeAwardIds") and state.has("activeAwardIds"):
		custom_canonical_state["activeAwardIds"] = (state["activeAwardIds"] as Array).duplicate()
	if not custom_canonical_state.has("activeOutsideNodeIds") and state.has("activeOutsideNodeIds"):
		custom_canonical_state["activeOutsideNodeIds"] = (state["activeOutsideNodeIds"] as Array).duplicate()
	if not custom_canonical_state.has("outsideNodeOwners") and state.has("outsideNodeOwners"):
		custom_canonical_state["outsideNodeOwners"] = (state["outsideNodeOwners"] as Dictionary).duplicate(true)
	sim._attach_state_aliases(custom_canonical_state)
	sim.state = custom_canonical_state
	return sim


func reload_definitions_from_db() -> void:
	_fallback_db_loaded = false
	_bind_database()


func _bind_database() -> void:
	var gdb: Node = null
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var st: SceneTree = ml as SceneTree
		if st.root != null:
			gdb = st.root.get_node_or_null("GameDB")

	if gdb != null and not gdb.get("cards_by_id").is_empty():
		_balance = gdb.get("balance")
		_labels = gdb.get("labels")
		_memory_chapters = gdb.get("memory_chapters")
		_cards_list = gdb.get("cards_list")
		_cards_by_id = gdb.get("cards_by_id")
		_roles_list = gdb.get("roles_list")
		_roles_by_id = gdb.get("roles_by_id")
		_talents_list = gdb.get("talents_list")
		_talents_by_id = gdb.get("talents_by_id")
		_map_nodes_by_id = gdb.get("map_nodes_by_id")
		_outside_nodes_list = gdb.get("outside_nodes_list") if gdb.get("outside_nodes_list") != null else []
		_outside_nodes_by_id = gdb.get("outside_nodes_by_id") if gdb.get("outside_nodes_by_id") != null else {}
		_panels_by_id = gdb.get("panels_by_id")
		_milestones_by_id = gdb.get("milestones_by_id")
		_awards_by_id = gdb.get("awards_by_id")
		return

	if not _fallback_db_loaded:
		var path: String = "res://data/game_data.json"
		var txt: String = FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			var raw: Dictionary = parsed
			_fb_balance = raw.get("balanceConfig", {})
			_fb_labels = raw.get("labels", {})
			_fb_memory_chapters = raw.get("memoryChapters", [])
			_fb_cards_list = raw.get("cards", [])
			for c in _fb_cards_list:
				_fb_cards_by_id[String(c["id"])] = c
			_fb_roles_list = raw.get("roles", [])
			for r in _fb_roles_list:
				_fb_roles_by_id[String(r["id"])] = r
			_fb_talents_list = raw.get("talents", [])
			for t in _fb_talents_list:
				_fb_talents_by_id[String(t["id"])] = t
			for n in _fb_balance.get("mapNodes", []):
				_fb_map_nodes_by_id[String(n["id"])] = n
			_fb_outside_nodes_list = raw.get("outsideNodes", _fb_balance.get("outsideNodes", []))
			_fb_outside_nodes_by_id.clear()
			for on_it in _fb_outside_nodes_list:
				if typeof(on_it) == TYPE_DICTIONARY:
					_fb_outside_nodes_by_id[String((on_it as Dictionary).get("id", ""))] = on_it
			for p in _fb_balance.get("autonomyPanels", []):
				_fb_panels_by_id[String(p["id"])] = p
			for m in _fb_balance.get("milestones", []):
				_fb_milestones_by_id[String(m["id"])] = m
			for a in _fb_balance.get("awards", []):
				_fb_awards_by_id[String(a["id"])] = a
			_fallback_db_loaded = true

	_balance = _fb_balance
	_labels = _fb_labels
	_memory_chapters = _fb_memory_chapters
	_cards_list = _fb_cards_list
	_cards_by_id = _fb_cards_by_id
	_roles_list = _fb_roles_list
	_roles_by_id = _fb_roles_by_id
	_talents_list = _fb_talents_list
	_talents_by_id = _fb_talents_by_id
	_map_nodes_by_id = _fb_map_nodes_by_id
	_outside_nodes_list = _fb_outside_nodes_list
	_outside_nodes_by_id = _fb_outside_nodes_by_id
	_panels_by_id = _fb_panels_by_id
	_milestones_by_id = _fb_milestones_by_id
	_awards_by_id = _fb_awards_by_id


# ==================== 视觉事件队列与状态同步 ====================

func pop_visual_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = visual_events.duplicate(true)
	visual_events.clear()
	return out


func _push_step_events(events: Array[Dictionary]) -> void:
	for ev in events:
		visual_events.append(ev)


func _clone_canonical_player(p: Dictionary) -> Dictionary:
	return {
		"id": String(p["id"]),
		"name": String(p["name"]),
		"color": String(p["color"]),
		"isAi": bool(p.get("isAi", false)),
		"roleId": p["roleId"],
		"roleIds": (p["roleIds"] as Array).duplicate(),
		"talentIds": (p["talentIds"] as Array).duplicate(),
		"expValue": int(p["expValue"]),
		"sanity": int(p["sanity"]),
		"bond": int(p["bond"]),
		"attributes": (p["attributes"] as Dictionary).duplicate(true),
		"resources": (p["resources"] as Dictionary).duplicate(true),
		"hand": (p["hand"] as Array).duplicate(),
		"inPlayGreens": (p["inPlayGreens"] as Array).duplicate(),
		"inPlayBlues": (p["inPlayBlues"] as Array).duplicate(),
		"settledEvents": (p["settledEvents"] as Array).duplicate(),
		"cardTokens": (p["cardTokens"] as Dictionary).duplicate(true),
		"bonusTags": (p["bonusTags"] as Array).duplicate(),
		"extraAutonomyLimit": int(p["extraAutonomyLimit"]),
		"autonomyUsedToday": int(p["autonomyUsedToday"]),
		"activatedBluesToday": (p["activatedBluesToday"] as Array).duplicate(),
		"activatedRolesToday": (p["activatedRolesToday"] as Array).duplicate(),
		"redeemedWallBonusCardsToday": (p.get("redeemedWallBonusCardsToday", []) as Array).duplicate(),
		"passedToday": bool(p["passedToday"]),
		"actionsTakenThisTurn": int(p["actionsTakenThisTurn"]),
		"draftPack": (p["draftPack"] as Array).duplicate(),
		"draftPickedId": p["draftPickedId"],
		"draftedCards": (p["draftedCards"] as Array).duplicate(),
		"draftedTalents": (p["draftedTalents"] as Array).duplicate(),
		"draftedRoles": (p["draftedRoles"] as Array).duplicate(),
		"initialDealtRoles": (p["initialDealtRoles"] as Array).duplicate(),
		"initialDealtTalents": (p["initialDealtTalents"] as Array).duplicate(),
		"setupSelection": (p["setupSelection"] as Dictionary).duplicate(true),
		"morningCandidates": (p["morningCandidates"] as Array).duplicate(),
		"morningSelection": (p["morningSelection"] as Dictionary).duplicate(true)
	}


func _clone_canonical_state(s: Dictionary) -> Dictionary:
	var cloned_players: Array = []
	for p in s["players"]:
		cloned_players.append(_clone_canonical_player(p))

	var cloned_panels: Dictionary = {}
	var src_panels: Dictionary = s["autonomyPanels"]
	for pid in src_panels.keys():
		var pan: Dictionary = src_panels[pid]
		cloned_panels[pid] = {
			"id": String(pan["id"]),
			"seats": (pan["seats"] as Array).duplicate(),
			"cursorIndex": int(pan["cursorIndex"]),
			"visitedTodayBy": pan["visitedTodayBy"]
		}

	var cloned_prompt: Variant = null
	if s["pendingPrompt"] != null:
		cloned_prompt = (s["pendingPrompt"] as Dictionary).duplicate(true)

	return {
		"mode": String(s["mode"]),
		"aiDifficulty": _normalize_ai_difficulty(String(s.get("aiDifficulty", "normal"))),
		"dualRoleMode": bool(s["dualRoleMode"]),
		"isSetupResolution": bool(s.get("isSetupResolution", false)),
		"isTutorialV247": bool(s.get("isTutorialV247", false)),
		"tutorialGraceExtended": bool(s.get("tutorialGraceExtended", false)),
		"seed": int(s["seed"]),
		"rngState": int(s["rngState"]),
		"enabledMemoryIds": (s["enabledMemoryIds"] as Array).duplicate(),
		"phase": String(s["phase"]),
		"day": int(s["day"]),
		"firstPlayerIndex": int(s["firstPlayerIndex"]),
		"activePlayerIndex": int(s["activePlayerIndex"]),
		"drawPile": (s["drawPile"] as Array).duplicate(),
		"discardPile": (s["discardPile"] as Array).duplicate(),
		"tracks": (s["tracks"] as Dictionary).duplicate(true),
		"claimedChaosSteps": (s["claimedChaosSteps"] as Array).duplicate(),
		"mapNodeOwners": (s["mapNodeOwners"] as Dictionary).duplicate(true),
		"activeOutsideNodeIds": (s.get("activeOutsideNodeIds", []) as Array).duplicate(),
		"outsideNodeOwners": (s.get("outsideNodeOwners", {}) as Dictionary).duplicate(true),
		"activeMilestoneIds": (s["activeMilestoneIds"] as Array).duplicate() if (s.has("activeMilestoneIds") and typeof(s["activeMilestoneIds"]) == TYPE_ARRAY and not (s["activeMilestoneIds"] as Array).is_empty()) else _get_all_milestone_ids(),
		"activeAwardIds": (s["activeAwardIds"] as Array).duplicate() if (s.has("activeAwardIds") and typeof(s["activeAwardIds"]) == TYPE_ARRAY and not (s["activeAwardIds"] as Array).is_empty()) else _get_all_award_ids(),
		"autonomyPanels": cloned_panels,
		"claimedMilestones": (s["claimedMilestones"] as Array).duplicate(true),
		"fundedAwards": (s["fundedAwards"] as Array).duplicate(true),
		"players": cloned_players,
		"pendingPrompt": cloned_prompt,
		"deferredQueue": (s["deferredQueue"] as Array).duplicate(true),
		"logs": (s["logs"] as Array).duplicate(),
		"escapeSucceeded": s["escapeSucceeded"],
		"dailySnapshots": (s.get("dailySnapshots", []) as Array).duplicate(true),
		"playerStats": (s.get("playerStats", {}) as Dictionary).duplicate(true),
		"keyMoments": (s.get("keyMoments", []) as Array).duplicate(true)
	}


func _attach_player_aliases(p: Dictionary, is_first_p: bool = false) -> void:
	var tag_counts: Dictionary = _count_player_in_play_tags(p)
	p["isFirstPlayer"] = is_first_p
	p["is_first_player"] = is_first_p
	p["tagCounts"] = tag_counts
	p["tag_counts"] = tag_counts
	p["usedRoleActionsToday"] = p["activatedRolesToday"]
	p["is_ai"] = p["isAi"]
	p["role_id"] = p["roleId"]
	p["role_ids"] = p["roleIds"]
	p["talent_ids"] = p["talentIds"]
	p["exp_value"] = p["expValue"]
	p["in_play_greens"] = p["inPlayGreens"]
	p["in_play_blues"] = p["inPlayBlues"]
	p["settled_events"] = p["settledEvents"]
	p["card_tokens"] = p["cardTokens"]
	p["bonus_tags"] = p["bonusTags"]
	p["extra_autonomy_limit"] = p["extraAutonomyLimit"]
	p["autonomy_used_today"] = p["autonomyUsedToday"]
	p["activated_blues_today"] = p["activatedBluesToday"]
	p["activated_roles_today"] = p["activatedRolesToday"]
	if not p.has("redeemedWallBonusCardsToday") or typeof(p["redeemedWallBonusCardsToday"]) != TYPE_ARRAY:
		p["redeemedWallBonusCardsToday"] = []
	p["redeemed_wall_bonus_cards_today"] = p["redeemedWallBonusCardsToday"]
	p["passed_today"] = p["passedToday"]
	p["actions_taken_this_turn"] = p["actionsTakenThisTurn"]
	p["draft_pack"] = p["draftPack"]
	p["draft_picked_id"] = p["draftPickedId"]
	p["drafted_cards"] = p["draftedCards"]
	p["drafted_talents"] = p["draftedTalents"]
	p["drafted_roles"] = p["draftedRoles"]
	p["initial_dealt_roles"] = p["initialDealtRoles"]
	p["initial_dealt_talents"] = p["initialDealtTalents"]
	p["setup_selection"] = p["setupSelection"]
	p["morning_candidates"] = p["morningCandidates"]
	p["morning_selection"] = p["morningSelection"]


static func _normalize_ai_difficulty(raw_diff: String) -> String:
	if raw_diff == "master":
		return "master"
	if raw_diff == "hard":
		return "hard"
	return "normal"


func _attach_state_aliases(s: Dictionary) -> void:
	s["aiDifficulty"] = _normalize_ai_difficulty(String(s.get("aiDifficulty", "normal")))
	s["ai_difficulty"] = s["aiDifficulty"]
	s["dual_role"] = s["dualRoleMode"]
	s["dual_role_mode"] = s["dualRoleMode"]
	s["isTutorialV247"] = bool(s.get("isTutorialV247", false))
	s["is_tutorial_v247"] = s["isTutorialV247"]
	s["tutorialGraceExtended"] = bool(s.get("tutorialGraceExtended", false))
	s["tutorial_grace_extended"] = s["tutorialGraceExtended"]
	s["route_max"] = _get_route_max(s)
	s["authority_max"] = _get_authority_max(s)
	s["chaos_max"] = _get_chaos_max(s)
	s["mid_ring_authority_req"] = _get_mid_ring_authority_req(s)
	s["rng_state"] = s["rngState"]
	s["enabled_memory_ids"] = s["enabledMemoryIds"]
	s["first_player_index"] = s["firstPlayerIndex"]
	s["active_player_index"] = s["activePlayerIndex"]
	s["draw_pile"] = s["drawPile"]
	s["discard_pile"] = s["discardPile"]
	if not s.has("activeOutsideNodeIds"):
		s["activeOutsideNodeIds"] = []
	if not s.has("outsideNodeOwners"):
		s["outsideNodeOwners"] = {}
	if not s.has("activeMilestoneIds") or typeof(s["activeMilestoneIds"]) != TYPE_ARRAY or (s["activeMilestoneIds"] as Array).is_empty():
		s["activeMilestoneIds"] = _get_all_milestone_ids()
	if not s.has("activeAwardIds") or typeof(s["activeAwardIds"]) != TYPE_ARRAY or (s["activeAwardIds"] as Array).is_empty():
		s["activeAwardIds"] = _get_all_award_ids()
	s["claimed_chaos_steps"] = s["claimedChaosSteps"]
	s["map_node_owners"] = s["mapNodeOwners"]
	s["active_outside_node_ids"] = s["activeOutsideNodeIds"]
	s["outside_node_owners"] = s["outsideNodeOwners"]
	s["active_milestone_ids"] = s["activeMilestoneIds"]
	s["active_award_ids"] = s["activeAwardIds"]
	s["autonomy_panels"] = s["autonomyPanels"]
	s["claimed_milestones"] = s["claimedMilestones"]
	s["funded_awards"] = s["fundedAwards"]
	s["pending_prompt"] = s["pendingPrompt"]
	s["escape_succeeded"] = s["escapeSucceeded"]
	s["escaped"] = bool(s["escapeSucceeded"] == true)
	s["daily_snapshots"] = s["dailySnapshots"]
	s["player_stats"] = s["playerStats"]
	s["key_moments"] = s["keyMoments"]
	var panels: Dictionary = s["autonomyPanels"]
	for pid in panels.keys():
		var pan: Dictionary = panels[pid]
		pan["cursor_index"] = pan["cursorIndex"]
		pan["visited_today_by"] = pan["visitedTodayBy"]
	var players_arr: Array = s["players"]
	var fp_idx: int = int(s["firstPlayerIndex"])
	for i in range(players_arr.size()):
		_attach_player_aliases(players_arr[i], i == fp_idx)


func _set_state(next_s: Dictionary) -> void:
	var clean: Dictionary = _clone_canonical_state(next_s)
	_attach_state_aliases(clean)
	state = clean


# ==================== 安全撤回守卫（Undo Guard） ====================

static func _same_string_array(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if String(a[i]) != String(b[i]):
			return false
	return true


var _last_undo_block_reason: String = ""


func _compute_undo_block_reason(anchor_s: Dictionary, next_s: Dictionary) -> String:
	if String(anchor_s["phase"]) != "day_action" or String(next_s["phase"]) != "day_action":
		return "阶段已切换，不可撤回"
	if int(anchor_s["day"]) != int(next_s["day"]):
		return "已进入新的一天，不可撤回"
	if int(anchor_s["rngState"]) != int(next_s["rngState"]):
		return "刚执行了随机结算，不可撤回"
	if not _same_string_array(anchor_s["drawPile"], next_s["drawPile"]):
		return "刚执行了摸牌或查看牌堆，不可撤回"
	var mode_s: String = String(anchor_s.get("mode", "solo"))
	var a_idx: int = int(anchor_s["activePlayerIndex"])
	var n_idx: int = int(next_s["activePlayerIndex"])
	if mode_s == "vs_ai":
		if a_idx != 0:
			return "对手已执行行动，不可撤回"
	else:
		if a_idx != n_idx:
			return "回合已移交对手，不可撤回"
	if next_s["pendingPrompt"] != null:
		var pk: String = String((next_s["pendingPrompt"] as Dictionary).get("kind", ""))
		if HIDDEN_PROMPT_KINDS.has(pk):
			return "已翻看牌堆或弃牌堆，不可撤回"
		var prompt_pid: String = String((next_s["pendingPrompt"] as Dictionary).get("player_id", ""))
		var anchor_pid: String = String((anchor_s["players"] as Array)[a_idx]["id"])
		if prompt_pid != "" and prompt_pid != anchor_pid:
			return "等待对手响应，不可撤回"
	return ""


func _can_safely_undo_transition(anchor_s: Dictionary, next_s: Dictionary) -> bool:
	return _compute_undo_block_reason(anchor_s, next_s) == ""


func _commit_day_mutation(prev_canonical: Dictionary, next_canonical: Dictionary, step_events: Array[Dictionary]) -> void:
	if max_undo_depth <= 0:
		_undo_stack.clear()
		_attach_state_aliases(next_canonical)
		state = next_canonical
		if not sim_blind_mode:
			_push_step_events(step_events)
		return
	if String(prev_canonical["phase"]) != "day_action" or String(next_canonical["phase"]) != "day_action":
		_undo_stack.clear()
		_last_undo_block_reason = "当前不在日间可撤回阶段"
		_set_state(next_canonical)
		_push_step_events(step_events)
		return

	if prev_canonical["pendingPrompt"] == null:
		var blk: String = _compute_undo_block_reason(prev_canonical, next_canonical)
		if blk == "":
			_undo_stack.append(prev_canonical)
			while _undo_stack.size() > max_undo_depth:
				_undo_stack.pop_front()
			_last_undo_block_reason = ""
		else:
			_undo_stack.clear()
			_last_undo_block_reason = blk
	else:
		if _undo_stack.is_empty():
			_undo_stack.clear()
		else:
			var anchor: Dictionary = _undo_stack[_undo_stack.size() - 1]
			var blk2: String = _compute_undo_block_reason(anchor, next_canonical)
			if blk2 != "":
				_undo_stack.clear()
				_last_undo_block_reason = blk2

	_set_state(next_canonical)
	_push_step_events(step_events)


func can_undo() -> bool:
	return String(state.get("phase", "")) == "day_action" and not _undo_stack.is_empty()


func get_undo_depth() -> int:
	if not can_undo():
		return 0
	return _undo_stack.size()


func get_undo_block_reason() -> String:
	if can_undo():
		return ""
	if _last_undo_block_reason != "":
		return _last_undo_block_reason
	return "本回合尚未执行可撤回操作"


func undo() -> Dictionary:
	if not can_undo():
		return {"ok": false, "reason": "当前操作涉及随机抽牌或跨阶段转换，无法撤回"}
	var restored: Dictionary = _undo_stack.pop_back()
	_set_state(restored)
	visual_events.append({
		"type": "state_undone",
		"day": int(state["day"]),
		"player_id": get_active_player_id()
	})
	return {"ok": true, "day": int(state["day"]), "active_player_id": get_active_player_id()}


func export_canonical_bundle(include_undo_limit: int = 0) -> Dictionary:
	var tail: Array = []
	if include_undo_limit > 0 and not _undo_stack.is_empty():
		var start_idx: int = maxi(0, _undo_stack.size() - include_undo_limit)
		for i in range(start_idx, _undo_stack.size()):
			tail.append(_clone_canonical_state(_undo_stack[i]))
	return {
		"canonical_state": _clone_canonical_state(state),
		"undo_tail": tail
	}


func load_canonical_state(raw_canonical: Dictionary, undo_tail: Array = []) -> bool:
	var san: Dictionary = SerializerLib.sanitize_canonical_state(raw_canonical)
	if not bool(san.get("ok", false)):
		return false
	_undo_stack.clear()
	for u_item in undo_tail:
		if typeof(u_item) == TYPE_DICTIONARY:
			var u_san: Dictionary = SerializerLib.sanitize_canonical_state(u_item)
			if bool(u_san.get("ok", false)):
				_undo_stack.append(u_san["state"])
	visual_events.clear()
	_set_state(san["state"])
	return true


# ==================== 初始化与开局流程 ====================

func _create_empty_stats() -> Dictionary:
	return {
		"actionsTaken": 0,
		"routeSteps": 0,
		"authoritySteps": 0,
		"chaosSteps": 0,
		"autonomyVisits": 0,
		"relationsBuilt": 0,
		"staminaSpent": 0,
		"sanityLost": 0,
		"madnessCount": 0,
		"outsideExplored": 0
	}


func _ensure_stats(s: Dictionary, pid: String) -> Dictionary:
	var ps: Dictionary = s["playerStats"]
	if not ps.has(pid):
		ps[pid] = _create_empty_stats()
	return ps[pid]


func _record_moment(s: Dictionary, pid: String, kind: String, text: String) -> void:
	var moments: Array = s["keyMoments"]
	moments.append({
		"day": int(s["day"]),
		"playerId": pid,
		"player_id": pid,
		"kind": kind,
		"text": text
	})


func _record_daily_snapshot(s: Dictionary, snap_label: String) -> void:
	var snaps: Array = s["dailySnapshots"]
	var scores: Array[Dictionary] = _calculate_scores_for_state(s)
	var score_map: Dictionary = {}
	for sc in scores:
		score_map[String(sc["playerId"])] = int(sc["totalVp"])
	var players_snap: Dictionary = {}
	for p in s["players"]:
		var pid: String = String(p["id"])
		players_snap[pid] = {
			"karma": int(score_map.get(pid, int(p["expValue"]))),
			"expValue": int(p["expValue"]),
			"sanity": int(p["sanity"]),
			"bond": int(p["bond"]),
			"inPlayCount": (p["inPlayGreens"] as Array).size() + (p["inPlayBlues"] as Array).size() + (p["settledEvents"] as Array).size()
		}
	var snap: Dictionary = {
		"label": snap_label,
		"day": int(s["day"]),
		"tracks": (s["tracks"] as Dictionary).duplicate(true),
		"players": players_snap
	}
	var existing_idx: int = -1
	for i in range(snaps.size()):
		if String(snaps[i]["label"]) == snap_label:
			existing_idx = i
			break
	if existing_idx >= 0:
		snaps[existing_idx] = snap
	else:
		snaps.append(snap)


func _create_empty_player(pid: String, p_name: String, p_color: String, init_exp: int, is_ai: bool) -> Dictionary:
	return {
		"id": pid,
		"name": p_name,
		"color": p_color,
		"isAi": is_ai,
		"roleId": null,
		"roleIds": [],
		"talentIds": [],
		"expValue": init_exp,
		"sanity": 70,
		"bond": int(_balance.get("initialBond", 25)),
		"attributes": {
			"physique": 0,
			"compute": 0,
			"charm": 0,
			"freedom": 0,
			"perception": 0,
			"scheme": 0
		},
		"resources": {
			"stamina": 0,
			"psy": 0,
			"trust": 0,
			"opp": 0,
			"clue": 0,
			"hazard": 0
		},
		"hand": [],
		"inPlayGreens": [],
		"inPlayBlues": [],
		"settledEvents": [],
		"cardTokens": {},
		"bonusTags": [],
		"extraAutonomyLimit": 0,
		"autonomyUsedToday": 0,
		"activatedBluesToday": [],
		"activatedRolesToday": [],
		"redeemedWallBonusCardsToday": [],
		"passedToday": false,
		"actionsTakenThisTurn": 0,
		"draftPack": [],
		"draftPickedId": null,
		"draftedCards": [],
		"draftedTalents": [],
		"draftedRoles": [],
		"initialDealtRoles": [],
		"initialDealtTalents": [],
		"setupSelection": {
			"roleId": null,
			"roleIds": [],
			"talentIds": [],
			"boughtCardIds": [],
			"confirmed": false
		},
		"morningCandidates": [],
		"morningSelection": {
			"boughtCardIds": [],
			"confirmed": false
		}
	}


func _resolve_enabled_memory_ids(selected_chapters: Array) -> Array[String]:
	var result: Array[String] = []
	var seen: Dictionary = {}

	if selected_chapters.is_empty():
		return result

	for item in selected_chapters:
		if typeof(item) == TYPE_STRING:
			var s_item: String = String(item)
			if s_item == "none" or s_item == "base_only":
				return []
			if s_item == "s1" or s_item == "season1" or s_item == "s1_standard":
				for ch in _memory_chapters:
					if String(ch.get("group", "")) == "season1":
						var ep_s1: String = String(ch["key"])
						for c in _cards_list:
							if String(c.get("pack", "")) == "memory" and String(c.get("storyEpisode", "")) == ep_s1:
								var cid_s1: String = String(c["id"])
								if not seen.has(cid_s1):
									seen[cid_s1] = true
									result.append(cid_s1)
				continue
			if s_item == "all" or s_item == "full_148":
				result.clear()
				seen.clear()
				for c in _cards_list:
					if String(c.get("pack", "")) == "memory":
						var cid_all: String = String(c["id"])
						seen[cid_all] = true
						result.append(cid_all)
				return result
			if _cards_by_id.has(s_item) and String(_cards_by_id[s_item].get("pack", "")) == "memory":
				if not seen.has(s_item):
					seen[s_item] = true
					result.append(s_item)
			else:
				for c in _cards_list:
					if String(c.get("pack", "")) == "memory" and String(c.get("storyEpisode", "")) == s_item:
						var cid_ep: String = String(c["id"])
						if not seen.has(cid_ep):
							seen[cid_ep] = true
							result.append(cid_ep)
		elif typeof(item) == TYPE_INT or typeof(item) == TYPE_FLOAT:
			var ch_idx: int = int(item)
			for c in _cards_list:
				if String(c.get("pack", "")) == "memory" and int(c.get("chapterIndex", -1)) == ch_idx:
					var cid_idx: String = String(c["id"])
					if not seen.has(cid_idx):
						seen[cid_idx] = true
						result.append(cid_idx)
		elif typeof(item) == TYPE_DICTIONARY:
			var ep_key: String = String((item as Dictionary).get("key", ""))
			for c in _cards_list:
				if String(c.get("pack", "")) == "memory" and String(c.get("storyEpisode", "")) == ep_key:
					var cid_d: String = String(c["id"])
					if not seen.has(cid_d):
						seen[cid_d] = true
						result.append(cid_d)

	return result


func _get_all_milestone_ids() -> Array[String]:
	var ids: Array[String] = []
	for m in _balance.get("milestones", []):
		if typeof(m) == TYPE_DICTIONARY:
			var mid: String = String((m as Dictionary).get("id", ""))
			if not mid.is_empty():
				ids.append(mid)
	return ids


func _get_all_award_ids() -> Array[String]:
	var ids: Array[String] = []
	for a in _balance.get("awards", []):
		if typeof(a) == TYPE_DICTIONARY:
			var aid: String = String((a as Dictionary).get("id", ""))
			if not aid.is_empty():
				ids.append(aid)
	return ids


func _sample_active_objectives_for_seed(seed_val: int) -> Dictionary:
	var all_ms: Array[String] = _get_all_milestone_ids()
	var all_aw: Array[String] = _get_all_award_ids()
	var ms_cnt: int = mini(maxi(1, int(_balance.get("activeMilestonesPerMatch", 5))), all_ms.size())
	var aw_cnt: int = mini(maxi(1, int(_balance.get("activeAwardsPerMatch", 5))), all_aw.size())

	var sub_seed: int = (seed_val ^ 0x3C7E91A5) & 0xffffffff
	if sub_seed == 0:
		sub_seed = 0x3C7E91A5
	var obj_rng := SeededRng.new(sub_seed)
	var shuf_ms: Array = obj_rng.shuffle(all_ms)
	var shuf_aw: Array = obj_rng.shuffle(all_aw)

	var picked_ms: Array[String] = []
	for i in range(ms_cnt):
		picked_ms.append(String(shuf_ms[i]))
	var picked_aw: Array[String] = []
	for j in range(aw_cnt):
		picked_aw.append(String(shuf_aw[j]))

	return {
		"milestones": picked_ms,
		"awards": picked_aw
	}


func _create_deck_box_state(mode: String, selected_chapters: Array, dual_role: bool, seed_val: int, ai_difficulty: String = "normal") -> Dictionary:
	var norm_mode: String = mode
	if norm_mode != "solo" and norm_mode != "vs_ai" and norm_mode != "pvp":
		norm_mode = "solo"
	var norm_diff: String = _normalize_ai_difficulty(ai_difficulty)

	var enabled_mems: Array[String] = _resolve_enabled_memory_ids(selected_chapters)
	var init_exp: int = int(_balance.get("soloInitialExpValue", _balance.get("initialExpValue", 20))) if norm_mode == "solo" else int(_balance.get("initialExpValue", 20))

	var panels: Dictionary = {}
	for p in _balance.get("autonomyPanels", []):
		var pid: String = String(p["id"])
		panels[pid] = {
			"id": pid,
			"seats": [],
			"cursorIndex": int(p.get("initialCursor", 1)),
			"visitedTodayBy": null
		}

	var players: Array = []
	var stats: Dictionary = {}
	if norm_mode == "solo":
		players.append(_create_empty_player("p1", "新入院者", "blue", init_exp, false))
		stats["p1"] = _create_empty_stats()
	elif norm_mode == "vs_ai":
		players.append(_create_empty_player("p1", "我方病患", "blue", init_exp, false))
		players.append(_create_empty_player("p2", "同院病友", "pink", init_exp, true))
		stats["p1"] = _create_empty_stats()
		stats["p2"] = _create_empty_stats()
	else:
		players.append(_create_empty_player("p1", "一号病患", "blue", init_exp, false))
		players.append(_create_empty_player("p2", "二号病患", "pink", init_exp, false))
		stats["p1"] = _create_empty_stats()
		stats["p2"] = _create_empty_stats()

	var sampled_objs: Dictionary = _sample_active_objectives_for_seed(seed_val)

	return {
		"mode": norm_mode,
		"aiDifficulty": norm_diff,
		"dualRoleMode": dual_role,
		"isSetupResolution": false,
		"isTutorialV247": false,
		"tutorialGraceExtended": false,
		"seed": seed_val,
		"rngState": seed_val,
		"enabledMemoryIds": enabled_mems,
		"phase": "deck_box",
		"day": 1,
		"firstPlayerIndex": 0,
		"activePlayerIndex": 0,
		"drawPile": [],
		"discardPile": [],
		"tracks": {
			"route": 0,
			"authority": 0,
			"chaos": 0
		},
		"claimedChaosSteps": [],
		"mapNodeOwners": {},
		"activeOutsideNodeIds": [],
		"outsideNodeOwners": {},
		"activeMilestoneIds": sampled_objs["milestones"],
		"activeAwardIds": sampled_objs["awards"],
		"autonomyPanels": panels,
		"claimedMilestones": [],
		"fundedAwards": [],
		"players": players,
		"pendingPrompt": null,
		"deferredQueue": [],
		"logs": [],
		"escapeSucceeded": null,
		"dailySnapshots": [],
		"playerStats": stats,
		"keyMoments": []
	}


func _draw_cards_mutable(s: Dictionary, count: int, receiver_pid: String = "", step_events: Array[Dictionary] = []) -> Array[String]:
	var drawn: Array[String] = []
	if sim_blind_mode:
		if count > 0 and sim_blind_deck_avail > 0:
			var actual_cnt: int = mini(count, sim_blind_deck_avail)
			sim_blind_deck_avail -= actual_cnt
			if receiver_pid != "":
				sim_blind_events.append({
					"pid": receiver_pid,
					"kind": "draw",
					"count": actual_cnt
				})
		return drawn
	var rng := SeededRng.new(int(s["rngState"]))
	var draw_pile: Array = s["drawPile"]
	var discard_pile: Array = s["discardPile"]
	var logs: Array = s["logs"]

	for _i in range(count):
		if draw_pile.is_empty() and not discard_pile.is_empty():
			var reshuffled: Array = rng.shuffle(discard_pile)
			draw_pile.clear()
			draw_pile.append_array(reshuffled)
			discard_pile.clear()
			logs.append("抽牌堆已空，将公共弃牌堆重洗生成新抽牌堆")
		if draw_pile.is_empty():
			break
		var top_id: String = String(draw_pile.pop_front())
		drawn.append(top_id)

	s["rngState"] = rng.get_state()
	if receiver_pid != "" and not drawn.is_empty():
		step_events.append({
			"type": "card_drawn",
			"player_id": receiver_pid,
			"count": drawn.size(),
			"card_ids": drawn.duplicate()
		})
	return drawn


func start_new_match(mode: String, selected_chapters: Array = [], dual_role: bool = false, seed_val: int = -1, ai_difficulty: String = "normal") -> void:
	_bind_database()
	_undo_stack.clear()
	visual_events.clear()

	var actual_seed: int = seed_val
	if actual_seed < 0:
		actual_seed = int((Time.get_ticks_usec() ^ randi()) & 0x7fffffff)
		if actual_seed <= 0:
			actual_seed = 20261130

	var s: Dictionary = _create_deck_box_state(mode, selected_chapters, dual_role, actual_seed, ai_difficulty)
	s["activeOutsideNodeIds"] = _sample_outside_nodes_for_seed(actual_seed)
	s["outsideNodeOwners"] = {}
	var rng := SeededRng.new(actual_seed)

	var enabled_set: Dictionary = {}
	for mid in s["enabledMemoryIds"]:
		enabled_set[String(mid)] = true

	var deck_ids: Array = []
	for c in _cards_list:
		var cid: String = String(c["id"])
		if String(c.get("pack", "")) == "base" or enabled_set.has(cid):
			deck_ids.append(cid)

	s["drawPile"] = rng.shuffle(deck_ids)
	s["discardPile"] = []

	var all_talent_ids: Array = []
	for t in _talents_list:
		all_talent_ids.append(String(t["id"]))
	var shuffled_talents: Array = rng.shuffle(all_talent_ids)

	var desired_roles: int = int(_balance.get("setupDualRolesPerPlayer", 5)) if dual_role else int(_balance.get("setupRolesPerPlayer", 4))
	var pick_role_count: int = 2 if dual_role else 1
	var pick_talent_count: int = int(_balance.get("setupPickTalentsCount", 2))
	var talents_per_player: int = int(_balance.get("setupTalentsPerPlayer", 4))
	var draft_rounds: int = int(_balance.get("setupDraftHandRounds", 2))
	var draft_hand_size: int = int(_balance.get("setupDraftHandSize", 5))

	if String(s["mode"]) == "solo":
		var core_roles: Array = []
		var extra_roles: Array = []
		for r in _roles_list:
			if bool(r.get("isCoreTestRole", false)):
				core_roles.append(String(r["id"]))
			else:
				extra_roles.append(String(r["id"]))
		var role_pool: Array = rng.shuffle(core_roles)
		role_pool.append_array(rng.shuffle(extra_roles))

		var role_count: int = mini(desired_roles, role_pool.size())
		var talent_count: int = mini(talents_per_player, shuffled_talents.size())
		s["rngState"] = rng.get_state()

		var p1: Dictionary = (s["players"] as Array)[0]
		p1["draftedRoles"] = role_pool.slice(0, role_count)
		p1["initialDealtRoles"] = (p1["draftedRoles"] as Array).duplicate()
		p1["draftedTalents"] = shuffled_talents.slice(0, talent_count)
		p1["initialDealtTalents"] = (p1["draftedTalents"] as Array).duplicate()
		p1["draftedCards"] = _draw_cards_mutable(s, draft_rounds * draft_hand_size)

		var sel: Dictionary = p1["setupSelection"]
		sel["roleIds"] = (p1["draftedRoles"] as Array).slice(0, pick_role_count)
		sel["roleId"] = (sel["roleIds"] as Array)[0] if not (sel["roleIds"] as Array).is_empty() else null
		sel["talentIds"] = (p1["draftedTalents"] as Array).slice(0, pick_talent_count)

		s["phase"] = "setup_select"
		if dual_role:
			(s["logs"] as Array).append("进入圣心医院病房，请选择两名角色与两项天赋并购买起始手牌")
		else:
			(s["logs"] as Array).append("进入圣心医院病房，请选择角色与两项天赋并购买起始手牌")
		_set_state(s)
		return

	var all_role_ids: Array = []
	for r in _roles_list:
		all_role_ids.append(String(r["id"]))
	var shuffled_roles: Array = rng.shuffle(all_role_ids)
	var roles_each: int = mini(desired_roles, int(floor(float(shuffled_roles.size()) / 2.0)))
	var talents_each: int = mini(talents_per_player, int(floor(float(shuffled_talents.size()) / 2.0)))

	s["rngState"] = rng.get_state()
	var p_a: Dictionary = (s["players"] as Array)[0]
	var p_b: Dictionary = (s["players"] as Array)[1]

	p_a["initialDealtRoles"] = shuffled_roles.slice(0, roles_each)
	p_b["initialDealtRoles"] = shuffled_roles.slice(roles_each, roles_each * 2)
	p_a["initialDealtTalents"] = shuffled_talents.slice(0, talents_each)
	p_b["initialDealtTalents"] = shuffled_talents.slice(talents_each, talents_each * 2)

	var r1_size: int = mini(draft_hand_size, int(floor(float((s["drawPile"] as Array).size()) / 2.0)))
	p_a["draftPack"] = _draw_cards_mutable(s, r1_size)
	p_b["draftPack"] = _draw_cards_mutable(s, r1_size)

	s["phase"] = "setup_draft_hand_1"
	s["activePlayerIndex"] = 0
	var mode_text: String = "人机对战开局" if String(s["mode"]) == "vs_ai" else "联机对战开局"
	(s["logs"] as Array).append("%s，开始第一轮起始手牌轮抽" % mode_text)
	_set_state(s)


func start_tutorial_v247_match() -> void:
	_bind_database()
	_undo_stack.clear()
	_last_undo_block_reason = ""
	visual_events.clear()

	var tut_seed: int = 20261247
	var s: Dictionary = _create_deck_box_state("solo", ["season1"], false, tut_seed)
	s["isTutorialV247"] = true
	s["tutorialGraceExtended"] = false
	s["activeOutsideNodeIds"] = ["out_wangyou_bridge", "out_xingluo_pier", "out_qianling_city", "out_baiye_garden"]
	s["outsideNodeOwners"] = {}

	var rng := SeededRng.new(tut_seed)
	var enabled_set: Dictionary = {}
	for mid in s["enabledMemoryIds"]:
		enabled_set[String(mid)] = true

	var deck_ids: Array = []
	for c in _cards_list:
		var cid: String = String(c["id"])
		if String(c.get("pack", "")) == "base" or enabled_set.has(cid):
			deck_ids.append(cid)

	var shuffled_deck: Array = rng.shuffle(deck_ids)
	s["rngState"] = rng.get_state()

	var tut_hand: Array[String] = ["C165"]
	var tut_step3_card: String = "C48"
	var tut_top: Array[String] = []
	tut_top.append_array(TUTORIAL_V247_DAY2_MORNING)
	tut_top.append_array(TUTORIAL_V247_DAY3_MORNING)
	tut_top.append_array(TUTORIAL_V247_DAY3_TOP_DECK)

	var remove_set: Dictionary = {}
	for cid in tut_hand:
		remove_set[cid] = true
	for cid in tut_top:
		remove_set[cid] = true
	remove_set[tut_step3_card] = true

	var filtered_pile: Array = []
	for cid in shuffled_deck:
		var cs: String = String(cid)
		if not remove_set.has(cs):
			filtered_pile.append(cs)

	var final_draw_pile: Array = []
	for cid in tut_top:
		final_draw_pile.append(cid)
	final_draw_pile.append_array(filtered_pile)
	final_draw_pile.append(tut_step3_card)
	s["drawPile"] = final_draw_pile
	s["discardPile"] = []

	var p1: Dictionary = (s["players"] as Array)[0]
	p1["name"] = "单小林"
	p1["roleId"] = "R01"
	p1["roleIds"] = ["R01"]
	p1["talentIds"] = []
	p1["draftedRoles"] = ["R01"]
	p1["initialDealtRoles"] = ["R01"]
	p1["draftedTalents"] = []
	p1["initialDealtTalents"] = []
	p1["draftedCards"] = ["C165"]
	p1["sanity"] = 62
	p1["bond"] = 25
	p1["expValue"] = 20
	p1["attributes"] = {
		"physique": 0,
		"compute": 1,
		"charm": 0,
		"freedom": 1,
		"perception": 1,
		"scheme": 0
	}
	p1["resources"] = {
		"stamina": 40,
		"psy": 0,
		"trust": 0,
		"opp": 1,
		"clue": 3,
		"hazard": 0
	}
	p1["hand"] = ["C165"]
	p1["setupSelection"] = {
		"roleId": "R01",
		"roleIds": ["R01"],
		"talentIds": [],
		"boughtCardIds": ["C165"],
		"confirmed": true
	}

	s["day"] = 1
	s["phase"] = "day_action"
	s["firstPlayerIndex"] = 0
	s["activePlayerIndex"] = 0
	_record_daily_snapshot(s, "开局")
	(s["logs"] as Array).append("新手三日序章开始，第 1 天进入日间阶段")
	_set_state(s)


func start_tutorial_match() -> void:
	start_tutorial_v247_match()


func inject_tutorial_step_card(card_id: String = "C48", player_id: String = "p1") -> Dictionary:
	if not bool(state.get("isTutorialV247", false)):
		return {"ok": false, "reason": "仅限新手序章模式调用"}
	if not _cards_by_id.has(card_id):
		return {"ok": false, "reason": "未找到对应卡牌"}
	var s: Dictionary = _clone_canonical_state(state)
	var p_idx: int = _find_player_index(s, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}
	var player: Dictionary = (s["players"] as Array)[p_idx]
	var hand_arr: Array = player["hand"]
	if hand_arr.has(card_id):
		return {"ok": true, "already_in_hand": true, "card_id": card_id}
	var dp: Array = s["drawPile"]
	var disc: Array = s["discardPile"]
	var dp_idx: int = dp.find(card_id)
	if dp_idx >= 0:
		dp.remove_at(dp_idx)
	else:
		var dc_idx: int = disc.find(card_id)
		if dc_idx >= 0:
			disc.remove_at(dc_idx)
	hand_arr.append(card_id)
	_undo_stack.clear()
	_last_undo_block_reason = ""
	_set_state(s)
	visual_events.append({
		"type": "card_drawn",
		"player_id": player_id,
		"count": 1,
		"card_ids": [card_id]
	})
	return {"ok": true, "card_id": card_id}


func _deal_tutorial_fixed_cards_mutable(s: Dictionary, fixed_ids: Array[String], fallback_count: int) -> Array[String]:
	var out: Array[String] = []
	var dp: Array = s["drawPile"]
	var disc: Array = s["discardPile"]
	for cid in fixed_ids:
		var dp_idx: int = dp.find(cid)
		if dp_idx >= 0:
			dp.remove_at(dp_idx)
			out.append(cid)
		else:
			var dc_idx: int = disc.find(cid)
			if dc_idx >= 0:
				disc.remove_at(dc_idx)
				out.append(cid)
	if out.size() < fallback_count:
		out.append_array(_draw_cards_mutable(s, fallback_count - out.size()))
	return out


func _pin_tutorial_top_deck_mutable(s: Dictionary, top_ids: Array[String]) -> void:
	var dp: Array = s["drawPile"]
	var disc: Array = s["discardPile"]
	var pinned: Array = []
	for cid in top_ids:
		var dp_idx: int = dp.find(cid)
		if dp_idx >= 0:
			dp.remove_at(dp_idx)
			pinned.append(cid)
		else:
			var dc_idx: int = disc.find(cid)
			if dc_idx >= 0:
				disc.remove_at(dc_idx)
				pinned.append(cid)
	if not pinned.is_empty():
		var rebuilt: Array = []
		rebuilt.append_array(pinned)
		rebuilt.append_array(dp)
		s["drawPile"] = rebuilt


func submit_draft_pick(player_id: String, picked_id: String) -> Dictionary:
	var valid_phases: Array[String] = [
		"setup_draft_hand_1", "setup_draft_hand_2",
		"setup_draft_talent", "setup_draft_role", "morning_draft"
	]
	var cur_phase: String = String(state["phase"])
	if not valid_phases.has(cur_phase):
		return {"ok": false, "reason": "当前不在轮抽阶段"}

	var s: Dictionary = _clone_canonical_state(state)
	var p_idx: int = _find_player_index(s, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}

	var player: Dictionary = (s["players"] as Array)[p_idx]
	var pack: Array = player["draftPack"]
	if not pack.has(picked_id):
		return {"ok": false, "reason": "所选条目不在当前轮抽包内"}

	player["draftPickedId"] = picked_id

	var waiting_idx: int = -1
	var players_arr: Array = s["players"]
	for i in range(players_arr.size()):
		if players_arr[i]["draftPickedId"] == null:
			waiting_idx = i
			break

	if waiting_idx != -1:
		s["activePlayerIndex"] = waiting_idx
		_undo_stack.clear()
		_set_state(s)
		return {"ok": true, "waiting_other": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	for p in players_arr:
		var pick_str: String = String(p["draftPickedId"])
		var p_pack: Array = p["draftPack"]
		var rm_idx: int = p_pack.find(pick_str)
		if rm_idx >= 0:
			p_pack.remove_at(rm_idx)
		_push_draft_item_to_pool(p, cur_phase, pick_str)
		p["draftPickedId"] = null

	if players_arr.size() == 2 and not (players_arr[0]["draftPack"] as Array).is_empty():
		var pack0: Array = players_arr[0]["draftPack"]
		players_arr[0]["draftPack"] = players_arr[1]["draftPack"]
		players_arr[1]["draftPack"] = pack0

	var any_remaining: bool = false
	for p in players_arr:
		if not (p["draftPack"] as Array).is_empty():
			any_remaining = true
			break
	if any_remaining:
		s["activePlayerIndex"] = int(s["firstPlayerIndex"])
		_undo_stack.clear()
		_set_state(s)
		return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	var draft_hand_size: int = int(_balance.get("setupDraftHandSize", 5))
	if cur_phase == "setup_draft_hand_1":
		var avail_cards: int = (s["drawPile"] as Array).size() + (s["discardPile"] as Array).size()
		var r2_size: int = mini(draft_hand_size, int(floor(float(avail_cards) / 2.0)))
		if r2_size <= 1:
			for p in players_arr:
				(p["draftedCards"] as Array).append_array(_draw_cards_mutable(s, r2_size))
			players_arr[0]["draftPack"] = (players_arr[0]["initialDealtTalents"] as Array).duplicate()
			players_arr[1]["draftPack"] = (players_arr[1]["initialDealtTalents"] as Array).duplicate()
			s["phase"] = "setup_draft_talent"
			s["activePlayerIndex"] = 0
			(s["logs"] as Array).append("起始手牌轮抽完成，开始轮抽天赋")
		else:
			players_arr[0]["draftPack"] = _draw_cards_mutable(s, r2_size)
			players_arr[1]["draftPack"] = _draw_cards_mutable(s, r2_size)
			s["phase"] = "setup_draft_hand_2"
			s["activePlayerIndex"] = 1
			(s["logs"] as Array).append("开始第二轮起始手牌轮抽")
	elif cur_phase == "setup_draft_hand_2":
		players_arr[0]["draftPack"] = (players_arr[0]["initialDealtTalents"] as Array).duplicate()
		players_arr[1]["draftPack"] = (players_arr[1]["initialDealtTalents"] as Array).duplicate()
		s["phase"] = "setup_draft_talent"
		s["activePlayerIndex"] = 0
		(s["logs"] as Array).append("起始手牌轮抽完成，开始轮抽天赋")
	elif cur_phase == "setup_draft_talent":
		players_arr[0]["draftPack"] = (players_arr[0]["initialDealtRoles"] as Array).duplicate()
		players_arr[1]["draftPack"] = (players_arr[1]["initialDealtRoles"] as Array).duplicate()
		s["phase"] = "setup_draft_role"
		s["activePlayerIndex"] = 1
		(s["logs"] as Array).append("天赋轮抽完成，开始轮抽角色")
	elif cur_phase == "setup_draft_role":
		var pick_role_cnt: int = 2 if bool(s["dualRoleMode"]) else 1
		var pick_tal_cnt: int = int(_balance.get("setupPickTalentsCount", 2))
		for p in players_arr:
			var sel: Dictionary = p["setupSelection"]
			sel["roleIds"] = (p["draftedRoles"] as Array).slice(0, pick_role_cnt)
			sel["roleId"] = (sel["roleIds"] as Array)[0] if not (sel["roleIds"] as Array).is_empty() else null
			sel["talentIds"] = (p["draftedTalents"] as Array).slice(0, pick_tal_cnt)
		s["phase"] = "setup_select"
		s["activePlayerIndex"] = 0
		(s["logs"] as Array).append("轮抽完成，请同时选定角色、天赋并购买起始手牌")
	elif cur_phase == "morning_draft":
		s["phase"] = "morning_buy"
		s["activePlayerIndex"] = int(s["firstPlayerIndex"])
		(s["logs"] as Array).append("第 %d 天晨间轮抽结束，请购买手牌" % int(s["day"]))

	_undo_stack.clear()
	_set_state(s)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func _push_draft_item_to_pool(p: Dictionary, phase_name: String, item_id: String) -> void:
	if phase_name == "setup_draft_hand_1" or phase_name == "setup_draft_hand_2":
		(p["draftedCards"] as Array).append(item_id)
	elif phase_name == "setup_draft_talent":
		(p["draftedTalents"] as Array).append(item_id)
	elif phase_name == "setup_draft_role":
		(p["draftedRoles"] as Array).append(item_id)
	elif phase_name == "morning_draft":
		(p["morningCandidates"] as Array).append(item_id)


func submit_morning_draft_pick(player_id: String, card_id: String) -> Dictionary:
	if String(state["phase"]) != "morning_draft":
		return {"ok": false, "reason": "当前不在晨间轮抽阶段"}
	return submit_draft_pick(player_id, card_id)


func _get_roles_base_starting_stamina(role_ids: Array, dual_role: bool) -> int:
	var valid_roles: Array = []
	for rid in role_ids:
		var rs: String = String(rid)
		if _roles_by_id.has(rs):
			valid_roles.append(_roles_by_id[rs])
	if valid_roles.is_empty():
		return 0
	var total: int = 0
	for r in valid_roles:
		total += int(r.get("startingStamina", 0))
	if dual_role and valid_roles.size() >= 2:
		return maxi(0, total - int(_balance.get("dualRoleStaminaDeduction", 42)))
	return total


func _get_setup_starting_stamina(role_ids: Array, talent_ids: Array, dual_role: bool) -> int:
	var total: int = _get_roles_base_starting_stamina(role_ids, dual_role)
	for rid in role_ids:
		var rs: String = String(rid)
		if _roles_by_id.has(rs):
			var r_res: Dictionary = _roles_by_id[rs].get("startingResources", {})
			total += int(r_res.get("stamina", 0))
	for tid in talent_ids:
		var ts: String = String(tid)
		if _talents_by_id.has(ts):
			var t_eff: Dictionary = _talents_by_id[ts].get("effect", {})
			var t_gain: Dictionary = t_eff.get("resourcesGain", {})
			total += int(t_gain.get("stamina", 0))
	return total


func _compute_merged_starting_sanity(chosen_roles: Array) -> int:
	if chosen_roles.is_empty():
		return 0
	var sum_san: int = 0
	for r in chosen_roles:
		sum_san += int(r.get("startingSanity", 70))
	return int(floor(float(sum_san) / float(chosen_roles.size()) + 0.5))


func _validate_setup_loadout_internal(player: Dictionary, role_ids: Array, talent_ids: Array, keep_card_ids: Array, dual_role: bool) -> Dictionary:
	var drafted_roles: Array = player["draftedRoles"]
	var req_roles: int = mini(2 if dual_role else 1, drafted_roles.size())
	var role_seen: Dictionary = {}
	for rid in role_ids:
		var rs: String = String(rid)
		if not drafted_roles.has(rs) or role_seen.has(rs):
			return {"ok": false, "reason": "请选择 %d 名有效候选角色" % req_roles, "remaining_stamina": 0}
		role_seen[rs] = true
	if role_ids.size() != req_roles:
		return {"ok": false, "reason": "请选择 %d 名角色" % req_roles, "remaining_stamina": 0}

	var drafted_talents: Array = player["draftedTalents"]
	var req_talents: int = mini(int(_balance.get("setupPickTalentsCount", 2)), drafted_talents.size())
	var tal_seen: Dictionary = {}
	for tid in talent_ids:
		var ts: String = String(tid)
		if not drafted_talents.has(ts) or tal_seen.has(ts):
			return {"ok": false, "reason": "请选择 %d 项有效候选天赋" % req_talents, "remaining_stamina": 0}
		tal_seen[ts] = true
	if talent_ids.size() != req_talents:
		return {"ok": false, "reason": "请选择 %d 项天赋" % req_talents, "remaining_stamina": 0}

	var drafted_cards: Array = player["draftedCards"]
	var card_seen: Dictionary = {}
	for cid in keep_card_ids:
		var cs: String = String(cid)
		if not drafted_cards.has(cs) or card_seen.has(cs):
			return {"ok": false, "reason": "所选起始手牌包含非候选卡牌", "remaining_stamina": 0}
		card_seen[cs] = true

	var start_sta: int = _get_setup_starting_stamina(role_ids, talent_ids, dual_role)
	var buy_cost: int = keep_card_ids.size() * int(_balance.get("cardBuyCost", 3))
	var rem_sta: int = start_sta - buy_cost
	if rem_sta < 0:
		return {"ok": false, "reason": "剩余体力不足以购买所勾选的起始手牌", "remaining_stamina": rem_sta}

	return {"ok": true, "reason": "", "remaining_stamina": rem_sta, "starting_stamina": start_sta, "buy_cost": buy_cost}


func _format_roles_display_name(chosen_roles: Array, fallback_name: String) -> String:
	if chosen_roles.is_empty():
		return fallback_name
	var parts: PackedStringArray = PackedStringArray()
	for r in chosen_roles:
		var rn: String = String(r.get("name", ""))
		if rn.find("·") >= 0:
			var sp: PackedStringArray = rn.split("·")
			rn = String(sp[sp.size() - 1]).strip_edges()
		parts.append(rn)
	return " · ".join(parts)


func preview_setup_loadout(player_id: String, role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> Dictionary:
	var p_idx: int = _find_player_index(state, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}

	var base_p: Dictionary = (state["players"] as Array)[p_idx]
	var dual_role: bool = bool(state["dualRoleMode"])
	var val_res: Dictionary = _validate_setup_loadout_internal(base_p, role_ids, talent_ids, keep_card_ids, dual_role)

	var preview: Dictionary = _clone_canonical_player(base_p)
	var chosen_roles: Array = []
	var norm_role_ids: Array = []
	for rid in role_ids:
		var rs: String = String(rid)
		if _roles_by_id.has(rs):
			chosen_roles.append(_roles_by_id[rs])
			norm_role_ids.append(rs)

	preview["roleIds"] = norm_role_ids
	preview["roleId"] = norm_role_ids[0] if not norm_role_ids.is_empty() else null
	preview["name"] = _format_roles_display_name(chosen_roles, String(base_p.get("name", "病患")))
	var norm_talents: Array = []
	for tid in talent_ids:
		norm_talents.append(String(tid))
	preview["talentIds"] = norm_talents

	var init_exp: int = int(_balance.get("soloInitialExpValue", _balance.get("initialExpValue", 20))) if String(state["mode"]) == "solo" else int(_balance.get("initialExpValue", 20))
	preview["expValue"] = init_exp
	preview["bond"] = int(_balance.get("initialBond", 25))
	preview["sanity"] = _compute_merged_starting_sanity(chosen_roles)

	var p_attrs: Dictionary = preview["attributes"]
	for ak in ALL_ATTR_KEYS:
		p_attrs[ak] = 0
	var p_res: Dictionary = preview["resources"]
	for rk in ALL_RES_KEYS:
		p_res[rk] = 0
	p_res["stamina"] = _get_roles_base_starting_stamina(norm_role_ids, dual_role)

	var role_attr_sum: Dictionary = {}
	for ak in ALL_ATTR_KEYS:
		role_attr_sum[ak] = 0
	for r in chosen_roles:
		var s_attrs: Dictionary = r.get("startingAttributes", {})
		for ak in ALL_ATTR_KEYS:
			role_attr_sum[ak] = int(role_attr_sum[ak]) + int(s_attrs.get(ak, 0))
		var s_res: Dictionary = r.get("startingResources", {})
		for rk in s_res.keys():
			p_res[String(rk)] = int(p_res.get(String(rk), 0)) + int(s_res[rk])

	var min_phy: int = int(_balance.get("minPhysique", -5))
	for ak in ALL_ATTR_KEYS:
		var floor_v: int = min_phy if ak == "physique" else 0
		p_attrs[ak] = maxi(floor_v, int(role_attr_sum[ak]))

	var max_san: int = int(_balance.get("maxSanity", 100))
	var max_bond: int = int(_balance.get("maxBond", 100))
	for ts in norm_talents:
		if not _talents_by_id.has(ts):
			continue
		var ef: Dictionary = _talents_by_id[ts].get("effect", {})
		if ef.has("sanitySpend") and not chosen_roles.is_empty():
			preview["sanity"] = maxi(0, int(preview["sanity"]) - int(ef["sanitySpend"]))
		if ef.has("sanityGain") and not chosen_roles.is_empty():
			preview["sanity"] = mini(max_san, int(preview["sanity"]) + int(ef["sanityGain"]))
		if ef.has("bondLose"):
			preview["bond"] = maxi(0, int(preview["bond"]) - int(ef["bondLose"]))
		if ef.has("bondGain"):
			preview["bond"] = mini(max_bond, int(preview["bond"]) + int(ef["bondGain"]))
		if ef.has("expValue"):
			preview["expValue"] = int(preview["expValue"]) + int(ef["expValue"])
		if ef.has("advanceAuthority"):
			preview["expValue"] = int(preview["expValue"]) + int(ef["advanceAuthority"])
		if ef.has("lightOuterMapNodes") or ef.has("lightMapNodes"):
			preview["expValue"] = int(preview["expValue"]) + int(ef.get("lightOuterMapNodes", 0)) + int(ef.get("lightMapNodes", 0))
		if ef.has("attributes"):
			var t_at: Dictionary = ef["attributes"]
			for ak in ALL_ATTR_KEYS:
				if t_at.has(ak):
					var floor_v2: int = min_phy if ak == "physique" else 0
					p_attrs[ak] = maxi(floor_v2, int(p_attrs[ak]) + int(t_at[ak]))
		if ef.has("resourcesGain"):
			var t_rg: Dictionary = ef["resourcesGain"]
			for rk in t_rg.keys():
				p_res[String(rk)] = int(p_res.get(String(rk), 0)) + int(t_rg[rk])

	p_res["opp"] = int(p_res["opp"]) + maxi(0, int(p_attrs["freedom"]))
	var buy_cost_total: int = keep_card_ids.size() * int(_balance.get("cardBuyCost", 3))
	var start_sta_before_buy: int = int(p_res["stamina"])
	p_res["stamina"] = start_sta_before_buy - buy_cost_total
	preview["hand"] = keep_card_ids.duplicate()
	_attach_player_aliases(preview)

	return {
		"ok": bool(val_res["ok"]),
		"valid": bool(val_res["ok"]),
		"reason": String(val_res.get("reason", "")),
		"starting_stamina": start_sta_before_buy,
		"buy_cost": buy_cost_total,
		"remaining_stamina": int(p_res["stamina"]),
		"sanity": int(preview["sanity"]),
		"bond": int(preview["bond"]),
		"expValue": int(preview["expValue"]),
		"exp_value": int(preview["expValue"]),
		"attributes": (preview["attributes"] as Dictionary).duplicate(true),
		"resources": (preview["resources"] as Dictionary).duplicate(true),
		"tags": _count_player_in_play_tags(preview),
		"player": preview
	}


func confirm_setup_loadout(player_id: String, role_ids: Array, talent_ids: Array, keep_card_ids: Array) -> Dictionary:
	if String(state["phase"]) != "setup_select":
		return {"ok": false, "reason": "当前不在苏醒准备阶段"}

	var s: Dictionary = _clone_canonical_state(state)
	var p_idx: int = _find_player_index(s, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}

	var player: Dictionary = (s["players"] as Array)[p_idx]
	var val_res: Dictionary = _validate_setup_loadout_internal(player, role_ids, talent_ids, keep_card_ids, bool(s["dualRoleMode"]))
	if not bool(val_res["ok"]):
		return val_res

	var norm_roles: Array = []
	for rid in role_ids:
		norm_roles.append(String(rid))
	var norm_talents: Array = []
	for tid in talent_ids:
		norm_talents.append(String(tid))
	var norm_cards: Array = []
	for cid in keep_card_ids:
		norm_cards.append(String(cid))

	player["setupSelection"] = {
		"roleId": norm_roles[0] if not norm_roles.is_empty() else null,
		"roleIds": norm_roles,
		"talentIds": norm_talents,
		"boughtCardIds": norm_cards,
		"confirmed": true
	}

	var players_arr: Array = s["players"]
	var next_unconfirmed: int = -1
	for i in range(players_arr.size()):
		if not bool((players_arr[i]["setupSelection"] as Dictionary)["confirmed"]):
			next_unconfirmed = i
			break

	if next_unconfirmed != -1:
		s["activePlayerIndex"] = next_unconfirmed
		_undo_stack.clear()
		_set_state(s)
		return {"ok": true, "waiting_other": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	var step_events: Array[Dictionary] = []
	var init_exp: int = int(_balance.get("soloInitialExpValue", _balance.get("initialExpValue", 20))) if String(s["mode"]) == "solo" else int(_balance.get("initialExpValue", 20))
	var min_phy: int = int(_balance.get("minPhysique", -5))
	var card_buy_cost: int = int(_balance.get("cardBuyCost", 3))

	for p in players_arr:
		var pid: String = String(p["id"])
		var sel: Dictionary = p["setupSelection"]
		var chosen_roles: Array = []
		var chosen_role_ids: Array = []
		for rid in sel["roleIds"]:
			var rs: String = String(rid)
			if _roles_by_id.has(rs):
				chosen_roles.append(_roles_by_id[rs])
				chosen_role_ids.append(rs)

		p["roleIds"] = chosen_role_ids
		p["roleId"] = chosen_role_ids[0] if not chosen_role_ids.is_empty() else null
		p["talentIds"] = (sel["talentIds"] as Array).duplicate()
		p["sanity"] = _compute_merged_starting_sanity(chosen_roles)
		p["bond"] = int(_balance.get("initialBond", 25))
		p["expValue"] = init_exp

		var p_res: Dictionary = p["resources"]
		for rk in ALL_RES_KEYS:
			p_res[rk] = 0
		p_res["stamina"] = _get_roles_base_starting_stamina(chosen_role_ids, bool(s["dualRoleMode"]))

		var role_attr_sum: Dictionary = {}
		for ak in ALL_ATTR_KEYS:
			role_attr_sum[ak] = 0
		for r in chosen_roles:
			var s_attrs: Dictionary = r.get("startingAttributes", {})
			for ak in ALL_ATTR_KEYS:
				role_attr_sum[ak] = int(role_attr_sum[ak]) + int(s_attrs.get(ak, 0))
			var s_res: Dictionary = r.get("startingResources", {})
			for rk in s_res.keys():
				p_res[String(rk)] = int(p_res.get(String(rk), 0)) + int(s_res[rk])

		var p_attrs: Dictionary = p["attributes"]
		for ak in ALL_ATTR_KEYS:
			var floor_v: int = min_phy if ak == "physique" else 0
			p_attrs[ak] = maxi(floor_v, int(p_attrs[ak]) + int(role_attr_sum[ak]))

		for tid in sel["talentIds"]:
			var ts: String = String(tid)
			if _talents_by_id.has(ts):
				var tal: Dictionary = _talents_by_id[ts]
				_apply_effect_mutable(s, p, tal.get("effect", {}), String(tal["name"]), "", "talent", false, step_events)

		var init_opp_from_freedom: int = maxi(0, int(p_attrs["freedom"]))
		if init_opp_from_freedom > 0:
			p_res["opp"] = int(p_res["opp"]) + init_opp_from_freedom

		var bought_set: Dictionary = {}
		for cid in sel["boughtCardIds"]:
			bought_set[String(cid)] = true
		var buy_cost: int = (sel["boughtCardIds"] as Array).size() * card_buy_cost
		p_res["stamina"] = int(p_res["stamina"]) - buy_cost
		var p_st: Dictionary = _ensure_stats(s, pid)
		p_st["staminaSpent"] = int(p_st["staminaSpent"]) + buy_cost

		for cid in p["draftedCards"]:
			var cs: String = String(cid)
			if bought_set.has(cs):
				(p["hand"] as Array).append(cs)
			else:
				(s["discardPile"] as Array).append(cs)

		if not (p["hand"] as Array).is_empty():
			step_events.append({
				"type": "card_drawn",
				"player_id": pid,
				"count": (p["hand"] as Array).size()
			})

		var r_names: PackedStringArray = PackedStringArray()
		var r_plain_names: PackedStringArray = PackedStringArray()
		for r in chosen_roles:
			r_names.append("【%s】" % String(r["name"]))
			r_plain_names.append(String(r["name"]))
		p["name"] = _format_roles_display_name(chosen_roles, String(p["name"]))
		_record_moment(s, pid, "role", "作为 %s 苏醒" % " · ".join(r_plain_names))
		(s["logs"] as Array).append("%s 在病房苏醒，购买 %d 张起始手牌，剩余体力 %d" % [
			String(p["name"]),
			(sel["boughtCardIds"] as Array).size(),
			int(p_res["stamina"])
		])

	s["day"] = 1
	s["phase"] = "day_action"
	s["activePlayerIndex"] = int(s["firstPlayerIndex"])
	s["isSetupResolution"] = true
	_drain_deferred_queue_mutable(s, step_events)
	if s["pendingPrompt"] == null and (s["deferredQueue"] as Array).is_empty():
		s["isSetupResolution"] = false
		_record_daily_snapshot(s, "开局")
	(s["logs"] as Array).append("第 1 天开始，进入日间阶段")

	_undo_stack.clear()
	_set_state(s)
	_push_step_events(step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func submit_morning_buy(player_id: String, buy_card_ids: Array) -> Dictionary:
	if String(state["phase"]) != "morning_buy":
		return {"ok": false, "reason": "当前不在晨间买牌阶段"}

	var s: Dictionary = _clone_canonical_state(state)
	var p_idx: int = _find_player_index(s, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}

	var player: Dictionary = (s["players"] as Array)[p_idx]
	var candidates: Array = player["morningCandidates"]
	var seen: Dictionary = {}
	var norm_ids: Array = []
	for cid in buy_card_ids:
		var cs: String = String(cid)
		if not candidates.has(cs) or seen.has(cs):
			return {"ok": false, "reason": "包含非晨间候选卡牌"}
		seen[cs] = true
		norm_ids.append(cs)

	var card_buy_cost: int = int(_balance.get("cardBuyCost", 3))
	var total_cost: int = norm_ids.size() * card_buy_cost
	if int((player["resources"] as Dictionary)["stamina"]) < total_cost:
		return {"ok": false, "reason": "当前体力不足以买下所选手牌"}

	player["morningSelection"] = {
		"boughtCardIds": norm_ids,
		"confirmed": true
	}

	var players_arr: Array = s["players"]
	var next_unconfirmed: int = -1
	for i in range(players_arr.size()):
		if not bool((players_arr[i]["morningSelection"] as Dictionary)["confirmed"]):
			next_unconfirmed = i
			break

	if next_unconfirmed != -1:
		s["activePlayerIndex"] = next_unconfirmed
		_undo_stack.clear()
		_set_state(s)
		return {"ok": true, "waiting_other": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	var step_events: Array[Dictionary] = []
	for p in players_arr:
		var pid: String = String(p["id"])
		var m_sel: Dictionary = p["morningSelection"]
		var b_ids: Array = m_sel["boughtCardIds"]
		var b_set: Dictionary = {}
		for cid in b_ids:
			b_set[String(cid)] = true
		var cost: int = b_ids.size() * card_buy_cost
		var p_res: Dictionary = p["resources"]
		p_res["stamina"] = int(p_res["stamina"]) - cost
		if cost > 0:
			step_events.append({
				"type": "res_delta",
				"player_id": pid,
				"res": "stamina",
				"delta": -cost
			})
		var p_st: Dictionary = _ensure_stats(s, pid)
		p_st["staminaSpent"] = int(p_st["staminaSpent"]) + cost

		for cid in p["morningCandidates"]:
			var cs: String = String(cid)
			if b_set.has(cs):
				(p["hand"] as Array).append(cs)
			else:
				(s["discardPile"] as Array).append(cs)

		if not b_ids.is_empty():
			step_events.append({
				"type": "card_drawn",
				"player_id": pid,
				"count": b_ids.size()
			})

		p["morningCandidates"] = []
		p["morningSelection"] = {"boughtCardIds": [], "confirmed": false}
		(s["logs"] as Array).append("%s 在晨间购入 %d 张手牌，消耗 %d 点体力" % [String(p["name"]), b_ids.size(), cost])

	s["phase"] = "day_action"
	s["activePlayerIndex"] = int(s["firstPlayerIndex"])
	(s["logs"] as Array).append("第 %d 天进入日间阶段" % int(s["day"]))

	_undo_stack.clear()
	_set_state(s)
	_push_step_events(step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 基础查询与被动计算器 ====================

func get_phase() -> String:
	return String(state.get("phase", "deck_box"))


func is_tutorial_v247() -> bool:
	return bool(state.get("isTutorialV247", false))


func _get_route_max(s: Dictionary) -> int:
	if bool(s.get("isTutorialV247", false)):
		return TUTORIAL_V247_ROUTE_MAX
	return int(_balance.get("routeMax", 12))


func _get_authority_max(s: Dictionary) -> int:
	if bool(s.get("isTutorialV247", false)):
		return TUTORIAL_V247_AUTHORITY_MAX
	return int(_balance.get("authorityMax", 8))


func _get_chaos_max(s: Dictionary) -> int:
	if bool(s.get("isTutorialV247", false)):
		return TUTORIAL_V247_CHAOS_MAX
	return int(_balance.get("chaosMax", 14))


func _get_mid_ring_authority_req(s: Dictionary) -> int:
	if bool(s.get("isTutorialV247", false)):
		return TUTORIAL_V247_MID_RING_AUTH_REQ
	return int(_balance.get("midRingAuthorityReq", 3))


func get_route_max() -> int:
	return _get_route_max(state)


func get_authority_max() -> int:
	return _get_authority_max(state)


func get_chaos_max() -> int:
	return _get_chaos_max(state)


func get_mid_ring_authority_req() -> int:
	return _get_mid_ring_authority_req(state)


func get_pending_prompt() -> Variant:
	return state.get("pendingPrompt", null)


func get_active_player_id() -> String:
	if state.get("pendingPrompt", null) != null:
		var pr: Dictionary = state["pendingPrompt"]
		return String(pr.get("player_id", pr.get("playerId", "p1")))
	var players_arr: Array = state.get("players", [])
	if players_arr.is_empty():
		return "p1"
	var idx: int = clampi(int(state.get("activePlayerIndex", 0)), 0, players_arr.size() - 1)
	return String(players_arr[idx]["id"])


func get_player(player_id: String) -> Dictionary:
	var idx: int = _find_player_index(state, player_id)
	if idx < 0:
		return {}
	return (state["players"] as Array)[idx]


func _find_player_index(s: Dictionary, player_id: String) -> int:
	var players_arr: Array = s.get("players", [])
	for i in range(players_arr.size()):
		if String(players_arr[i]["id"]) == player_id:
			return i
	return -1


func _get_player_roles(player: Dictionary) -> Array:
	var ids: Array = player.get("roleIds", [])
	if ids.is_empty() and player.get("roleId", null) != null:
		ids = [String(player["roleId"])]
	var out: Array = []
	for rid in ids:
		var rs: String = String(rid)
		if _roles_by_id.has(rs):
			out.append(_roles_by_id[rs])
	return out


func _get_player_passive_cache_sig(player: Dictionary) -> String:
	var blues: Array = player.get("inPlayBlues", [])
	var r_ids: Array = player.get("roleIds", [])
	var last_b: String = String(blues[blues.size() - 1]) if not blues.is_empty() else ""
	var raw_rid: Variant = player.get("roleId", null)
	var first_r: String = String(r_ids[0]) if not r_ids.is_empty() else ("" if raw_rid == null else String(raw_rid))
	return "%d|%s|%d|%s" % [blues.size(), last_b, r_ids.size(), first_r]


func _get_player_tag_cache_sig(player: Dictionary) -> String:
	var greens: Array = player.get("inPlayGreens", [])
	var blues: Array = player.get("inPlayBlues", [])
	var bonus: Array = player.get("bonusTags", [])
	var tals: Array = player.get("talentIds", [])
	var r_ids: Array = player.get("roleIds", [])
	var last_g: String = String(greens[greens.size() - 1]) if not greens.is_empty() else ""
	var last_b: String = String(blues[blues.size() - 1]) if not blues.is_empty() else ""
	return "%d|%s|%d|%s|%d|%d|%d" % [greens.size(), last_g, blues.size(), last_b, bonus.size(), tals.size(), r_ids.size()]


func _get_player_passive_entries(player: Dictionary) -> Array[Dictionary]:
	var sig: String = _get_player_passive_cache_sig(player)
	if player.has("_pasCacheSig") and String(player["_pasCacheSig"]) == sig and player.has("_pasCacheList"):
		return player["_pasCacheList"]
	var entries: Array[Dictionary] = []
	for r in _get_player_roles(player):
		if r.has("passive") and typeof(r["passive"]) == TYPE_DICTIONARY:
			entries.append({"passive": r["passive"], "sourceCardId": ""})
	for cid in player.get("inPlayBlues", []):
		var cs: String = String(cid)
		if _cards_by_id.has(cs):
			var c: Dictionary = _cards_by_id[cs]
			if c.has("passive") and typeof(c["passive"]) == TYPE_DICTIONARY:
				entries.append({"passive": c["passive"], "sourceCardId": cs})
	player["_pasCacheSig"] = sig
	player["_pasCacheList"] = entries
	return entries


func _count_player_in_play_tags(player: Dictionary) -> Dictionary:
	var sig: String = _get_player_tag_cache_sig(player)
	if player.has("_tagCacheSig") and String(player["_tagCacheSig"]) == sig and player.has("_tagCacheDict"):
		return player["_tagCacheDict"]
	var counts: Dictionary = {}
	for tk in ALL_TAG_KEYS:
		counts[tk] = 0

	for r in _get_player_roles(player):
		for tg in r.get("tags", []):
			var ts: String = String(tg)
			counts[ts] = int(counts.get(ts, 0)) + 1

	for tid in player.get("talentIds", []):
		var t_id: String = String(tid)
		if _talents_by_id.has(t_id):
			for tg in _talents_by_id[t_id].get("tags", []):
				var ts2: String = String(tg)
				counts[ts2] = int(counts.get(ts2, 0)) + 1

	for cid in player.get("inPlayGreens", []):
		var cs: String = String(cid)
		if _cards_by_id.has(cs):
			for tg in _cards_by_id[cs].get("tags", []):
				var ts3: String = String(tg)
				counts[ts3] = int(counts.get(ts3, 0)) + 1

	for cid in player.get("inPlayBlues", []):
		var cs2: String = String(cid)
		if _cards_by_id.has(cs2):
			for tg in _cards_by_id[cs2].get("tags", []):
				var ts4: String = String(tg)
				counts[ts4] = int(counts.get(ts4, 0)) + 1

	for tg in player.get("bonusTags", []):
		var ts5: String = String(tg)
		counts[ts5] = int(counts.get(ts5, 0)) + 1

	player["_tagCacheSig"] = sig
	player["_tagCacheDict"] = counts
	return counts


func count_player_tags(player_id: String) -> Dictionary:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return {}
	return _count_player_in_play_tags(p)


func _get_psy_conversion_rate(player: Dictionary) -> int:
	var bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		bonus += int(pas.get("psyRateBonus", 0))
	return int(_balance.get("basePsyRate", 2)) + bonus


func _get_trust_conversion_rate(player: Dictionary) -> int:
	var bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		bonus += int(pas.get("trustRateBonus", 0))
	return int(_balance.get("baseTrustRate", 3)) + bonus


func get_psy_rate(player_id: String) -> int:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return int(_balance.get("basePsyRate", 2))
	return _get_psy_conversion_rate(p)


func get_trust_rate(player_id: String) -> int:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return int(_balance.get("baseTrustRate", 3))
	return _get_trust_conversion_rate(p)


func _get_effective_card_cost(player: Dictionary, card: Dictionary) -> int:
	var discount: int = 0
	var c_tags: Array = card.get("tags", [])
	var unique_tags: Array[String] = []
	for raw_tg in c_tags:
		var ts_u: String = String(raw_tg)
		if not unique_tags.has(ts_u):
			unique_tags.append(ts_u)
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		discount += int(pas.get("globalCardDiscount", 0))
		if pas.has("tagDiscounts"):
			var td: Dictionary = pas["tagDiscounts"]
			for tg in unique_tags:
				discount += int(td.get(tg, 0))
		if pas.has("anyTagDiscounts"):
			for rule in pas["anyTagDiscounts"]:
				var r_tags: Array = rule.get("tags", [])
				var matched: bool = false
				for tg in unique_tags:
					if r_tags.has(tg):
						matched = true
						break
				if matched:
					discount += int(rule.get("amount", 0))
	return maxi(0, int(card.get("cost", 0)) - discount)


func _get_discard_card_stamina_gain(player: Dictionary) -> int:
	var sa: Dictionary = _balance.get("standardActions", {})
	var base_gain: int = int(sa.get("discardCardStaminaGain", 1))
	var bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		bonus += int(pas.get("discardStaminaBonus", 0))
	return maxi(1, base_gain + bonus)


func get_player_discard_stamina_gain(player_id: String) -> int:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		var sa: Dictionary = _balance.get("standardActions", {})
		return int(sa.get("discardCardStaminaGain", 1))
	return _get_discard_card_stamina_gain(p)


func _get_standard_action_cost(player: Dictionary, action_key: String) -> int:
	var sa: Dictionary = _balance.get("standardActions", {})
	var base: int = 0
	match action_key:
		"act_cute": base = int(sa.get("actCuteStaminaCost", 12))
		"meditate": base = int(sa.get("meditateStaminaCost", 10))
		"cuddle": base = int(sa.get("cuddleStaminaCost", 10))
		"cooperate_exp": base = int(sa.get("cooperateStaminaCost", 16))
		"scout_route": base = int(sa.get("scoutRouteStaminaCost", 18))
		"sabotage": base = int(sa.get("sabotageStaminaCost", 14))
		_: base = 0
	var discount: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if pas.has("standardActionDiscounts"):
			var sad: Dictionary = pas["standardActionDiscounts"]
			discount += int(sad.get(action_key, 0))
	return maxi(0, base - discount)


func _get_build_relation_trust_cost(player: Dictionary, panel_def: Dictionary) -> int:
	var base: int = int(panel_def.get("relationCost", _balance.get("buildRelationTrustCost", 4)))
	var discount: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		discount += int(pas.get("buildRelationTrustDiscount", 0))
	return maxi(0, base - discount)


func _get_build_seat_stamina_cost(_player: Dictionary, panel_def: Dictionary) -> int:
	if panel_def.has("seatStaminaCost"):
		return maxi(0, int(panel_def["seatStaminaCost"]))
	var rel_c: int = int(panel_def.get("relationCost", 4))
	if rel_c >= 6:
		return 18
	if rel_c == 5:
		return 16
	if rel_c <= 2:
		return 9
	return int(_balance.get("buildSeatStaminaCost", 14))


func _get_talk_trust_cost(_player: Dictionary) -> int:
	return int(_balance.get("talkTrustCost", 3))


func _get_autonomy_cursor_bonus(player: Dictionary) -> int:
	var bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		bonus += int(pas.get("autonomyCursorBonus", 0))
	return bonus


func _get_player_autonomy_limit_dict(player: Dictionary) -> int:
	var pas_bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		pas_bonus += int(pas.get("extraAutonomyLimit", 0))
	return int(_balance.get("baseAutonomyDailyLimit", 1)) + int(player.get("extraAutonomyLimit", 0)) + pas_bonus


func get_player_autonomy_limit(player_id: String) -> int:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return int(_balance.get("baseAutonomyDailyLimit", 1))
	return _get_player_autonomy_limit_dict(p)


func _count_pid_in_seats(seats: Array, pid: String) -> int:
	var cnt: int = 0
	for s_owner in seats:
		if String(s_owner) == pid:
			cnt += 1
	return cnt


func _player_allows_duplicate_autonomy_seat(player: Dictionary) -> bool:
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if bool(pas.get("allowDuplicateAutonomySeat", false)):
			return true
	return false


func _is_chargeable_item_token_card(card_def: Dictionary) -> bool:
	return bool(card_def.get("hasItemTokens", false)) and not bool(card_def.get("isAutoDrawCounter", false))


func _get_chargeable_item_blue_ids(player: Dictionary) -> Array[String]:
	var item_blues: Array[String] = []
	for cid in player.get("inPlayBlues", []):
		var cs: String = String(cid)
		if _cards_by_id.has(cs) and _is_chargeable_item_token_card(_cards_by_id[cs]):
			item_blues.append(cs)
	return item_blues


func _get_player_daily_first_item_redeem_bonus(player: Dictionary) -> int:
	var bonus: int = 0
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		bonus += int(pas.get("dailyFirstItemRedeemBonus", 0))
	return bonus


func get_player_daily_first_item_redeem_bonus(player_id: String) -> int:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return 0
	return _get_player_daily_first_item_redeem_bonus(p)


func get_player_token_redeem_bonus(_player_id: String) -> int:
	return 0


func _can_card_claim_daily_redeem_bonus_dict(player: Dictionary, card_id: String) -> bool:
	if _get_player_daily_first_item_redeem_bonus(player) <= 0:
		return false
	if not (player.get("inPlayBlues", []) as Array).has(card_id) or not _cards_by_id.has(card_id):
		return false
	var card: Dictionary = _cards_by_id[card_id]
	var tr: Dictionary = card.get("tokenRedeem", {})
	if tr.is_empty() or int(tr.get("minTokens", 0)) <= 0:
		return false
	var claimed_today: Array = player.get("redeemedWallBonusCardsToday", [])
	return not claimed_today.has(card_id)


func can_card_claim_daily_redeem_bonus(player_id: String, card_id: String) -> bool:
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return false
	return _can_card_claim_daily_redeem_bonus_dict(p, card_id)


func _get_effective_stamina_per_token(_player: Dictionary, card: Dictionary) -> int:
	var tr: Dictionary = card.get("tokenRedeem", {})
	if tr.is_empty():
		return 0
	return maxi(0, int(tr.get("staminaPerToken", 0)))


func _get_card_auto_draw_per_tokens(card_id: String) -> int:
	if not _cards_by_id.has(card_id):
		return 0
	var c_def: Dictionary = _cards_by_id[card_id]
	var pas: Dictionary = c_def.get("passive", {})
	if int(pas.get("autoDrawPerTokens", 0)) > 0:
		return int(pas["autoDrawPerTokens"])
	if pas.has("onLightMapNode") and typeof(pas["onLightMapNode"]) == TYPE_DICTIONARY:
		var lm_auto: int = int((pas["onLightMapNode"] as Dictionary).get("autoDrawPerTokens", 0))
		if lm_auto > 0:
			return lm_auto
	if pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY:
		for trig in pas["onPlayTagTriggers"]:
			if typeof(trig) == TYPE_DICTIONARY and int((trig as Dictionary).get("autoDrawPerTokens", 0)) > 0:
				return int((trig as Dictionary)["autoDrawPerTokens"])
	return 0


func _resolve_auto_draw_tokens_mutable(s: Dictionary, player: Dictionary, card_id: String, step_events: Array[Dictionary]) -> int:
	var auto_n: int = _get_card_auto_draw_per_tokens(card_id)
	if auto_n <= 0:
		return 0
	var c_toks: Dictionary = player["cardTokens"]
	var cur_t: int = int(c_toks.get(card_id, 0))
	var pid: String = String(player["id"])
	var c_name: String = String(_cards_by_id[card_id].get("name", card_id)) if _cards_by_id.has(card_id) else card_id
	var total_auto_drew: int = 0
	while cur_t >= auto_n:
		cur_t -= auto_n
		c_toks[card_id] = cur_t
		var dr_auto: Array[String] = _draw_cards_mutable(s, 1, pid, step_events)
		(player["hand"] as Array).append_array(dr_auto)
		total_auto_drew += dr_auto.size()
		if not dr_auto.is_empty():
			(s["logs"] as Array).append("%s 移去【%s】上的 %d 枚标记，摸 %d 张牌" % [String(player["name"]), c_name, auto_n, dr_auto.size()])
		else:
			(s["logs"] as Array).append("%s 移去【%s】上的 %d 枚标记，当前无牌可摸" % [String(player["name"]), c_name, auto_n])
	return total_auto_drew


func _trigger_on_any_item_token_gained_mutable(s: Dictionary, player: Dictionary, gained_card_id: String, step_events: Array[Dictionary]) -> void:
	var pid: String = String(player["id"])
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if not pas.has("onAnyItemTokenGained") or typeof(pas["onAnyItemTokenGained"]) != TYPE_DICTIONARY:
			continue
		var rew: Dictionary = pas["onAnyItemTokenGained"]
		var src_cid: String = String(entry.get("sourceCardId", ""))
		_apply_passive_reward_spec_mutable(s, player, rew, step_events)
		if src_cid != "":
			step_events.append({
				"type": "blue_passive_triggered",
				"player_id": pid,
				"source_card_id": src_cid,
				"trigger_card_id": gained_card_id,
				"tokens_added": 0,
				"auto_drew": 0
			})


func _add_tokens_to_card_mutable(s: Dictionary, player: Dictionary, target_card_id: String, add_amount: int, step_events: Array[Dictionary]) -> Dictionary:
	if target_card_id == "" or add_amount <= 0:
		return {"tokens_added": 0, "auto_drew": 0}
	var c_toks: Dictionary = player["cardTokens"]
	c_toks[target_card_id] = int(c_toks.get(target_card_id, 0)) + add_amount
	var auto_drew: int = _resolve_auto_draw_tokens_mutable(s, player, target_card_id, step_events)
	if _cards_by_id.has(target_card_id) and _is_chargeable_item_token_card(_cards_by_id[target_card_id]):
		_trigger_on_any_item_token_gained_mutable(s, player, target_card_id, step_events)
	return {"tokens_added": add_amount, "auto_drew": auto_drew}


func _auto_charge_lowest_item_token_mutable(s: Dictionary, player: Dictionary, charge_count: int, step_events: Array[Dictionary]) -> int:
	if charge_count <= 0:
		return 0
	var item_blues: Array[String] = _get_chargeable_item_blue_ids(player)
	if item_blues.is_empty():
		return 0
	var c_toks: Dictionary = player["cardTokens"]
	var total_charged: int = 0
	for _i in range(charge_count):
		var best_cid: String = ""
		var best_cnt: int = 999999
		for cid in item_blues:
			var cur_cnt: int = int(c_toks.get(cid, 0))
			if cur_cnt < best_cnt:
				best_cnt = cur_cnt
				best_cid = cid
		if best_cid == "":
			break
		_add_tokens_to_card_mutable(s, player, best_cid, 1, step_events)
		total_charged += 1
		if _cards_by_id.has(best_cid):
			(s["logs"] as Array).append("%s 自动为【%s】充入 1 枚标记" % [String(player["name"]), String(_cards_by_id[best_cid]["name"])])
	return total_charged


func _apply_passive_reward_spec_mutable(s: Dictionary, player: Dictionary, spec: Dictionary, step_events: Array[Dictionary]) -> int:
	if spec.is_empty():
		return 0
	var pid: String = String(player["id"])
	var drew_cnt: int = 0
	if spec.has("resourcesGain") and typeof(spec["resourcesGain"]) == TYPE_DICTIONARY:
		var rg: Dictionary = spec["resourcesGain"]
		for rk in rg.keys():
			_change_res_mutable(player, String(rk), int(rg[rk]), step_events)
	for rk_flat in ALL_RES_KEYS:
		if spec.has(rk_flat):
			_change_res_mutable(player, rk_flat, int(spec[rk_flat]), step_events)
	if int(spec.get("sanityGain", spec.get("sanity", 0))) != 0:
		_change_vital_mutable(player, "sanity", int(spec.get("sanityGain", spec.get("sanity", 0))), step_events)
	if int(spec.get("bondGain", spec.get("bond", 0))) != 0:
		_change_vital_mutable(player, "bond", int(spec.get("bondGain", spec.get("bond", 0))), step_events)
	if int(spec.get("expValue", 0)) != 0:
		_change_vital_mutable(player, "expValue", int(spec["expValue"]), step_events)
	var draw_n: int = int(spec.get("drawCards", 0))
	if draw_n > 0:
		var dr_p: Array[String] = _draw_cards_mutable(s, draw_n, pid, step_events)
		(player["hand"] as Array).append_array(dr_p)
		drew_cnt += dr_p.size()
	return drew_cnt


func _trigger_panel_passive_hook_mutable(s: Dictionary, player: Dictionary, hook_key: String, panel_id: String, step_events: Array[Dictionary]) -> void:
	if bool(s.get("isSetupResolution", false)):
		return
	var pid: String = String(player["id"])
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if not pas.has(hook_key) or typeof(pas[hook_key]) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = pas[hook_key]
		var src_cid: String = String(entry.get("sourceCardId", ""))
		var drew_cnt: int = _apply_passive_reward_spec_mutable(s, player, spec, step_events)
		if src_cid != "":
			step_events.append({
				"type": "blue_passive_triggered",
				"player_id": pid,
				"source_card_id": src_cid,
				"trigger_card_id": panel_id,
				"tokens_added": 0,
				"auto_drew": drew_cnt
			})


func _count_player_own_lit_nodes(s: Dictionary, pid: String) -> int:
	var cnt: int = 0
	var map_owners: Dictionary = s.get("mapNodeOwners", {})
	for nid in map_owners.keys():
		var ns: String = String(nid)
		if _map_nodes_by_id.has(ns) and (_map_nodes_by_id[ns] as Dictionary).has("isStartAnchor"):
			continue
		if String(map_owners[nid]) == pid:
			cnt += 1
	var out_owners: Dictionary = s.get("outsideNodeOwners", {})
	for onid in out_owners.keys():
		if String(out_owners[onid]) == pid:
			cnt += 1
	return cnt


func _count_player_own_autonomy_seats(s: Dictionary, pid: String) -> int:
	var cnt: int = 0
	var pans_d: Dictionary = s.get("autonomyPanels", {})
	for pan_id in pans_d.keys():
		var pan_st: Dictionary = pans_d[pan_id]
		cnt += _count_pid_in_seats(pan_st.get("seats", []), pid)
	return cnt


func _count_all_autonomy_seats(s: Dictionary) -> int:
	var cnt: int = 0
	var pans_d: Dictionary = s.get("autonomyPanels", {})
	for pan_id in pans_d.keys():
		var pan_st: Dictionary = pans_d[pan_id]
		cnt += (pan_st.get("seats", []) as Array).size()
	return cnt


func _compute_scaled_gain_factor(s: Dictionary, player: Dictionary, sg: Dictionary) -> int:
	var pid: String = String(player.get("id", ""))
	var factor: int = 0
	if sg.has("perTag"):
		var t_counts: Dictionary = _count_player_in_play_tags(player)
		factor = int(t_counts.get(String(sg["perTag"]), 0))
	elif bool(sg.get("perSettledEvent", false)):
		factor = (player.get("settledEvents", []) as Array).size()
	elif bool(sg.get("perOwnLitNodes", false)):
		factor = _count_player_own_lit_nodes(s, pid)
	elif bool(sg.get("perAllAutonomySeats", false)):
		factor = _count_all_autonomy_seats(s)
	elif bool(sg.get("perOwnAutonomySeats", false)):
		factor = _count_player_own_autonomy_seats(s, pid)
	if sg.has("maxFactor"):
		factor = mini(factor, int(sg["maxFactor"]))
	return maxi(0, factor)


func _resolve_scaled_gain_mutable(s: Dictionary, player: Dictionary, sg: Dictionary, step_events: Array[Dictionary]) -> void:
	if sg.is_empty():
		return
	var factor: int = _compute_scaled_gain_factor(s, player, sg)
	var total_gain: int = factor * int(sg.get("amount", 0))
	if total_gain <= 0:
		return
	if sg.has("attribute"):
		_change_attr_mutable(player, String(sg["attribute"]), total_gain, step_events)
		return
	var target_r: String = String(sg.get("resource", "stamina"))
	if target_r == "sanity" or target_r == "bond" or target_r == "expValue":
		_change_vital_mutable(player, target_r, total_gain, step_events)
	elif ALL_ATTR_KEYS.has(target_r):
		_change_attr_mutable(player, target_r, total_gain, step_events)
	else:
		_change_res_mutable(player, target_r, total_gain, step_events)


# ==================== 选牌门槛校验与混合支付计算 ====================

func _get_reserved_resources(card: Dictionary) -> Dictionary:
	var reserve: Dictionary = {}
	for rk in ALL_RES_KEYS:
		reserve[rk] = 0
	var imm: Dictionary = card.get("immediateEffect", {})
	if imm.has("resourcesSpend"):
		var sp: Dictionary = imm["resourcesSpend"]
		for rk in sp.keys():
			reserve[String(rk)] = int(reserve.get(String(rk), 0)) + int(sp[rk])
	if imm.has("burstResource") and typeof(imm["burstResource"]) == TYPE_DICTIONARY:
		var br: Dictionary = imm["burstResource"]
		var br_k: String = String(br.get("resource", "hazard"))
		var br_min: int = maxi(1, int(br.get("min", 1)))
		reserve[br_k] = maxi(int(reserve.get(br_k, 0)), br_min)
	return reserve


func _get_max_spendable_for_card(player: Dictionary, card: Dictionary) -> Dictionary:
	var reserve: Dictionary = _get_reserved_resources(card)
	var p_res: Dictionary = player["resources"]
	for rk in ALL_RES_KEYS:
		if int(p_res.get(rk, 0)) < int(reserve[rk]):
			return {"can_meet_reserve": false, "max_stamina": 0, "max_psy": 0, "max_trust": 0}
	var c_tags: Array = card.get("tags", [])
	var can_psy: bool = c_tags.has("psy")
	var can_trust: bool = c_tags.has("trust")
	return {
		"can_meet_reserve": true,
		"max_stamina": int(p_res["stamina"]) - int(reserve["stamina"]),
		"max_psy": (int(p_res["psy"]) - int(reserve["psy"])) if can_psy else 0,
		"max_trust": (int(p_res["trust"]) - int(reserve["trust"])) if can_trust else 0
	}


func _is_sub_payment_non_redundant(eff_cost: int, psy_u: int, psy_rate: int, trust_u: int, trust_rate: int) -> bool:
	var sub_cover: int = psy_u * psy_rate + trust_u * trust_rate
	if psy_u > 0 and (sub_cover - psy_rate) >= eff_cost:
		return false
	if trust_u > 0 and (sub_cover - trust_rate) >= eff_cost:
		return false
	return true


func _compute_useful_unit_cap(remaining_cost: int, unit_rate: int, avail_units: int) -> int:
	if remaining_cost <= 0 or unit_rate <= 0 or avail_units <= 0:
		return 0
	var cap_u: int = int(ceil(float(remaining_cost) / float(unit_rate)))
	return mini(avail_units, cap_u)


func _build_max_offset_payment_plan_dict(player: Dictionary, card: Dictionary) -> Dictionary:
	var eff_cost: int = _get_effective_card_cost(player, card)
	var sp: Dictionary = _get_max_spendable_for_card(player, card)
	var max_sta: int = int(sp["max_stamina"])
	var max_psy: int = int(sp["max_psy"])
	var max_trust: int = int(sp["max_trust"])
	var psy_rate: int = _get_psy_conversion_rate(player)
	var trust_rate: int = _get_trust_conversion_rate(player)

	if eff_cost <= 0:
		return {"stamina": 0, "psy": 0, "trust": 0, "valid": true}

	var cap_psy: int = _compute_useful_unit_cap(eff_cost, psy_rate, max_psy)
	var cap_trust: int = _compute_useful_unit_cap(eff_cost, trust_rate, max_trust)

	# 第一优：零溢出（不浪费抵扣点）前提下选满抵扣（最小化体力消耗），同体力消耗时严格优先使用异能
	var best_exact: Dictionary = {}
	var best_exact_sta: int = 999999
	var best_exact_psy: int = -1

	# 第二优：当体力不足以补齐零头、必须允许单步溢出（不找零）时，最小化溢出量，再最小化体力消耗，同样优先异能
	var best_over: Dictionary = {}
	var best_over_waste: int = 999999
	var best_over_sta: int = 999999
	var best_over_psy: int = -1

	for t_u in range(cap_trust + 1):
		var rem_after_t: int = maxi(0, eff_cost - t_u * trust_rate)
		var dyn_cap_p: int = _compute_useful_unit_cap(rem_after_t, psy_rate, cap_psy)
		for p_u in range(dyn_cap_p + 1):
			if not _is_sub_payment_non_redundant(eff_cost, p_u, psy_rate, t_u, trust_rate):
				continue
			var sub_cov: int = p_u * psy_rate + t_u * trust_rate
			var sta_need: int = maxi(0, eff_cost - sub_cov)
			if sta_need > max_sta:
				continue
			var over_v: int = maxi(0, sub_cov - eff_cost)
			if over_v == 0:
				if sta_need < best_exact_sta or (sta_need == best_exact_sta and p_u > best_exact_psy):
					best_exact_sta = sta_need
					best_exact_psy = p_u
					best_exact = {"stamina": sta_need, "psy": p_u, "trust": t_u, "valid": true}
			else:
				var better_o: bool = false
				if over_v < best_over_waste:
					better_o = true
				elif over_v == best_over_waste and sta_need < best_over_sta:
					better_o = true
				elif over_v == best_over_waste and sta_need == best_over_sta and p_u > best_over_psy:
					better_o = true
				if better_o:
					best_over_waste = over_v
					best_over_sta = sta_need
					best_over_psy = p_u
					best_over = {"stamina": sta_need, "psy": p_u, "trust": t_u, "valid": true}

	if not best_exact.is_empty():
		return best_exact
	if not best_over.is_empty():
		return best_over
	return {"stamina": mini(max_sta, eff_cost), "psy": 0, "trust": 0, "valid": max_sta >= eff_cost}


func _build_default_payment_plan(player: Dictionary, card: Dictionary) -> Dictionary:
	# 默认选满可用抵扣，且同时可用异能与信任度时严格优先异能
	return _build_max_offset_payment_plan_dict(player, card)


func build_max_offset_payment_plan(player_id: String, card_id: String) -> Dictionary:
	var p_idx: int = _find_player_index(state, player_id)
	if p_idx < 0 or not _cards_by_id.has(card_id):
		return {"stamina": 0, "psy": 0, "trust": 0, "valid": false}
	var player: Dictionary = (state["players"] as Array)[p_idx]
	var card: Dictionary = _cards_by_id[card_id]
	return _build_max_offset_payment_plan_dict(player, card)


func _validate_payment_plan_dict(player: Dictionary, card: Dictionary, plan: Dictionary) -> Dictionary:
	var p_sta: int = int(plan.get("stamina", -1))
	var p_psy: int = int(plan.get("psy", 0))
	var p_trust: int = int(plan.get("trust", 0))
	if p_sta < 0 or p_psy < 0 or p_trust < 0:
		return {"ok": false, "reason": "支付数量不能为负数"}

	var sp: Dictionary = _get_max_spendable_for_card(player, card)
	if not bool(sp["can_meet_reserve"]):
		return {"ok": false, "reason": "卡牌效果所需消耗的资源不足"}

	var c_tags: Array = card.get("tags", [])
	if p_psy > 0 and not c_tags.has("psy"):
		return {"ok": false, "reason": "该卡牌不带异能标志，不可用异能抵扣"}
	if p_trust > 0 and not c_tags.has("trust"):
		return {"ok": false, "reason": "该卡牌不带信任标志，不可用信任度抵扣"}
	if p_sta > int(sp["max_stamina"]) or p_psy > int(sp["max_psy"]) or p_trust > int(sp["max_trust"]):
		return {"ok": false, "reason": "所选支付资源超出当前可用库存"}

	var eff_cost: int = _get_effective_card_cost(player, card)
	var psy_rate: int = _get_psy_conversion_rate(player)
	var trust_rate: int = _get_trust_conversion_rate(player)
	var sub_cover: int = p_psy * psy_rate + p_trust * trust_rate
	if not _is_sub_payment_non_redundant(eff_cost, p_psy, psy_rate, p_trust, trust_rate):
		return {"ok": false, "reason": "抵扣资源已足额覆盖牌费，不可继续投入多余单位"}
	if sub_cover >= eff_cost and p_sta > 0:
		return {"ok": false, "reason": "抵扣已覆盖全部费用，无需额外支付体力"}
	var covered: int = p_sta + sub_cover
	if covered < eff_cost:
		return {"ok": false, "reason": "当前体力不足，请增加抵扣或取消"}

	return {"ok": true, "reason": ""}


func _check_card_requirements(s: Dictionary, player: Dictionary, card: Dictionary) -> Dictionary:
	var req: Dictionary = card.get("requirements", {})
	var tags: Dictionary = _count_player_in_play_tags(player)
	var tracks: Dictionary = s["tracks"]
	var tag_labels: Dictionary = _labels.get("tags", {})
	var res_labels: Dictionary = _labels.get("resources", {})

	if not req.is_empty():
		if req.has("minTruth") and int(tags.get("truth", 0)) < int(req["minTruth"]):
			return {"ok": false, "reason": "需要至少 %d 个真相标志" % int(req["minTruth"])}
		if req.has("minTag"):
			var mt: Dictionary = req["minTag"]
			var t_key: String = String(mt["tag"])
			var t_cnt: int = int(mt["count"])
			if int(tags.get(t_key, 0)) < t_cnt:
				var t_name: String = String(tag_labels.get(t_key, t_key))
				return {"ok": false, "reason": "需要至少 %d 个%s标志" % [t_cnt, t_name]}
		if req.has("minSanity") and int(player["sanity"]) < int(req["minSanity"]):
			return {"ok": false, "reason": "需要理智不低于 %d" % int(req["minSanity"])}
		if req.has("maxSanity") and int(player["sanity"]) > int(req["maxSanity"]):
			return {"ok": false, "reason": "需要理智不超过 %d" % int(req["maxSanity"])}
		if req.has("minChaos") and int(tracks["chaos"]) < int(req["minChaos"]):
			return {"ok": false, "reason": "需要全局混乱达到 %d" % int(req["minChaos"])}
		if req.has("maxChaos") and int(tracks["chaos"]) > int(req["maxChaos"]):
			return {"ok": false, "reason": "需要全局混乱不超过 %d" % int(req["maxChaos"])}
		if req.has("minAuthority") and int(tracks["authority"]) < int(req["minAuthority"]):
			return {"ok": false, "reason": "需要全局权限达到 %d" % int(req["minAuthority"])}
		if req.has("maxAuthority") and int(tracks["authority"]) > int(req["maxAuthority"]):
			return {"ok": false, "reason": "需要全局权限不超过 %d" % int(req["maxAuthority"])}
		if req.has("minRoute") and int(tracks["route"]) < int(req["minRoute"]):
			return {"ok": false, "reason": "需要全局路线达到 %d" % int(req["minRoute"])}
		if req.has("minOwnLitNodes") and _count_player_own_lit_nodes(s, String(player["id"])) < int(req["minOwnLitNodes"]):
			return {"ok": false, "reason": "需要本人已点亮至少 %d 处地图节点" % int(req["minOwnLitNodes"])}
		var imm_eff_chk: Dictionary = card.get("immediateEffect", {})
		var is_bond_sacrifice: bool = int(imm_eff_chk.get("bondLose", 0)) > 0
		if req.has("minBond") and not is_bond_sacrifice and int(player["bond"]) < int(req["minBond"]):
			return {"ok": false, "reason": "需要羁绊不低于 %d" % int(req["minBond"])}
		if req.has("maxBond") and int(player["bond"]) > int(req["maxBond"]):
			return {"ok": false, "reason": "需要羁绊不超过 %d" % int(req["maxBond"])}
		if req.has("minResource"):
			var mr: Dictionary = req["minResource"]
			var r_key: String = String(mr["resource"])
			var r_cnt: int = int(mr["count"])
			if int((player["resources"] as Dictionary).get(r_key, 0)) < r_cnt:
				var r_name: String = String(res_labels.get(r_key, r_key))
				return {"ok": false, "reason": "需要持有至少 %d 点%s" % [r_cnt, r_name]}
		if req.has("minPersonRelations"):
			var person_seats: int = 0
			var pid: String = String(player["id"])
			for p_def in _balance.get("autonomyPanels", []):
				if String(p_def.get("category", "")) == "person":
					var pan_st: Dictionary = (s["autonomyPanels"] as Dictionary).get(String(p_def["id"]), {})
					if (pan_st.get("seats", []) as Array).has(pid):
						person_seats += 1
			if person_seats < int(req["minPersonRelations"]):
				return {"ok": false, "reason": "需要先与至少 %d 名话事人打好关系" % int(req["minPersonRelations"])}

	var imm: Dictionary = card.get("immediateEffect", {})
	var san_spend_req: int = int(imm.get("sanitySpend", 0))
	if san_spend_req > 0 and int(player["sanity"]) < san_spend_req:
		return {"ok": false, "reason": "当前理智不足以支付 %d 点理智消耗" % san_spend_req}
	if imm.has("attributes"):
		var attr_changes: Dictionary = imm["attributes"]
		var p_attrs: Dictionary = player["attributes"]
		var min_phy: int = int(_balance.get("minPhysique", -5))
		for ak in attr_changes.keys():
			var a_str: String = String(ak)
			var next_v: int = int(p_attrs.get(a_str, 0)) + int(attr_changes[ak])
			var floor_v: int = min_phy if a_str == "physique" else 0
			if next_v < floor_v:
				return {"ok": false, "reason": "对应人物属性不足以扣减"}

	return {"ok": true, "reason": ""}


func _can_afford_card_dict(player: Dictionary, card: Dictionary) -> bool:
	var imm: Dictionary = card.get("immediateEffect", {})
	var san_spend: int = int(imm.get("sanitySpend", 0))
	if int(player["sanity"]) < san_spend:
		return false
	var sp: Dictionary = _get_max_spendable_for_card(player, card)
	if not bool(sp["can_meet_reserve"]):
		return false
	var eff_cost: int = _get_effective_card_cost(player, card)
	var psy_rate: int = _get_psy_conversion_rate(player)
	var trust_rate: int = _get_trust_conversion_rate(player)
	var power: int = int(sp["max_stamina"]) + int(sp["max_psy"]) * psy_rate + int(sp["max_trust"]) * trust_rate
	return power >= eff_cost


func can_play_card(player_id: String, card_id: String) -> Dictionary:
	if not _cards_by_id.has(card_id):
		return {"ok": false, "reason": "未知卡牌", "base_cost": 0, "effective_cost": 0, "psy_rate": 2, "trust_rate": 3, "max_psy": 0, "max_trust": 0, "max_stamina": 0, "auto_plan": {"stamina": 0, "psy": 0, "trust": 0}, "target_mode": "none"}

	var card: Dictionary = _cards_by_id[card_id]
	var base_cost: int = int(card.get("cost", 0))
	var imm: Dictionary = card.get("immediateEffect", {})
	var target_mode: String = "none"
	if int(imm.get("lightOuterMapNodes", 0)) > 0:
		target_mode = "map_outer"
	elif int(imm.get("lightMapNodes", 0)) > 0:
		target_mode = "map_any"

	var p_idx: int = _find_player_index(state, player_id)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家", "base_cost": base_cost, "effective_cost": base_cost, "psy_rate": 2, "trust_rate": 3, "max_psy": 0, "max_trust": 0, "max_stamina": 0, "auto_plan": {"stamina": base_cost, "psy": 0, "trust": 0}, "target_mode": target_mode}

	var player: Dictionary = (state["players"] as Array)[p_idx]
	var eff_cost: int = _get_effective_card_cost(player, card)
	var psy_rate: int = _get_psy_conversion_rate(player)
	var trust_rate: int = _get_trust_conversion_rate(player)
	var sp: Dictionary = _get_max_spendable_for_card(player, card)
	var auto_plan: Dictionary = _build_default_payment_plan(player, card)
	var max_offset_plan: Dictionary = _build_max_offset_payment_plan_dict(player, card)
	var useful_max_psy: int = _compute_useful_unit_cap(eff_cost, psy_rate, int(sp["max_psy"]))
	var useful_max_trust: int = _compute_useful_unit_cap(eff_cost, trust_rate, int(sp["max_trust"]))

	var req_check_now: Dictionary = _check_card_requirements(state, player, card)
	var base_info: Dictionary = {
		"ok": false,
		"req_met": bool(req_check_now.get("ok", true)),
		"reason": "",
		"base_cost": base_cost,
		"effective_cost": eff_cost,
		"psy_rate": psy_rate,
		"trust_rate": trust_rate,
		"max_psy": int(sp["max_psy"]),
		"max_trust": int(sp["max_trust"]),
		"useful_max_psy": useful_max_psy,
		"useful_max_trust": useful_max_trust,
		"has_offset_choice": useful_max_psy > 0 or useful_max_trust > 0,
		"max_stamina": int(sp["max_stamina"]),
		"auto_plan": auto_plan,
		"max_offset_plan": max_offset_plan,
		"target_mode": target_mode
	}

	if String(state["phase"]) != "day_action":
		base_info["reason"] = "当前不在日间行动阶段"
		return base_info
	if state["pendingPrompt"] != null:
		base_info["reason"] = "请先完成当前待决选择"
		return base_info
	if get_active_player_id() != player_id or bool(player["passedToday"]):
		base_info["reason"] = "当前未轮到该玩家行动"
		return base_info
	if not (player["hand"] as Array).has(card_id):
		base_info["reason"] = "该卡牌不在手牌中"
		return base_info
	if int(player["sanity"]) <= 0:
		base_info["reason"] = "理智归零处于疯狂状态，仅可执行标准行动"
		return base_info

	var req_res: Dictionary = _check_card_requirements(state, player, card)
	if not bool(req_res["ok"]):
		base_info["reason"] = String(req_res["reason"])
		return base_info

	if not _can_afford_card_dict(player, card):
		base_info["reason"] = "可用体力、抵扣资源或理智不足"
		return base_info

	if target_mode != "none":
		var san_res: int = int(imm.get("sanitySpend", 0))
		var auth_boost: int = int(imm.get("advanceAuthority", 0))
		var outer_only: bool = target_mode == "map_outer"
		var valid_nodes: Array = _get_valid_next_map_nodes(state, player, san_res, outer_only, auth_boost)
		var route_max: int = _get_route_max(state)
		if valid_nodes.is_empty() and int((state["tracks"] as Dictionary)["route"]) < route_max:
			base_info["reason"] = "当前没有可负担理智代价点亮的相邻地图节点"
			return base_info

	base_info["ok"] = true
	return base_info


func compute_payment_plan(player_id: String, card_id: String, psy_units: int, trust_units: int, prefer_changed: String = "") -> Dictionary:
	var p_idx: int = _find_player_index(state, player_id)
	if p_idx < 0 or not _cards_by_id.has(card_id):
		return {"ok": false, "valid": false, "reason": "无效的玩家或卡牌", "stamina": 0, "psy": 0, "trust": 0}

	var player: Dictionary = (state["players"] as Array)[p_idx]
	var card: Dictionary = _cards_by_id[card_id]
	var eff_cost: int = _get_effective_card_cost(player, card)
	var psy_rate: int = _get_psy_conversion_rate(player)
	var trust_rate: int = _get_trust_conversion_rate(player)
	var sp: Dictionary = _get_max_spendable_for_card(player, card)
	var max_sta: int = int(sp["max_stamina"])
	var max_psy: int = int(sp["max_psy"])
	var max_trust: int = int(sp["max_trust"])

	var p_u: int = clampi(psy_units, 0, _compute_useful_unit_cap(eff_cost, psy_rate, max_psy))
	var t_u: int = clampi(trust_units, 0, _compute_useful_unit_cap(eff_cost, trust_rate, max_trust))

	# 双标志联动防冗余裁剪：当玩家主动上调其中一种抵扣时，自动裁剪另一种已冗余的溢出单位
	if prefer_changed == "trust":
		var rem_for_psy: int = maxi(0, eff_cost - t_u * trust_rate)
		p_u = mini(p_u, _compute_useful_unit_cap(rem_for_psy, psy_rate, max_psy))
	elif prefer_changed == "psy":
		var rem_for_trust: int = maxi(0, eff_cost - p_u * psy_rate)
		t_u = mini(t_u, _compute_useful_unit_cap(rem_for_trust, trust_rate, max_trust))
	else:
		while p_u > 0 and ((p_u - 1) * psy_rate + t_u * trust_rate) >= eff_cost:
			p_u -= 1
		while t_u > 0 and (p_u * psy_rate + (t_u - 1) * trust_rate) >= eff_cost:
			t_u -= 1

	var sub_cover: int = p_u * psy_rate + t_u * trust_rate
	var sta_needed: int = maxi(0, eff_cost - sub_cover)
	var plan: Dictionary = {
		"stamina": sta_needed,
		"psy": p_u,
		"trust": t_u
	}
	var val_res: Dictionary = _validate_payment_plan_dict(player, card, plan)
	var is_ok: bool = bool(val_res["ok"])
	plan["valid"] = is_ok

	var dyn_max_psy: int = _compute_useful_unit_cap(maxi(0, eff_cost - t_u * trust_rate), psy_rate, max_psy)
	var dyn_max_trust: int = _compute_useful_unit_cap(maxi(0, eff_cost - p_u * psy_rate), trust_rate, max_trust)
	var can_add_psy: bool = p_u < dyn_max_psy and sub_cover < eff_cost
	var can_add_trust: bool = t_u < dyn_max_trust and sub_cover < eff_cost

	return {
		"ok": is_ok,
		"valid": is_ok,
		"reason": String(val_res.get("reason", "")),
		"stamina": sta_needed,
		"psy": p_u,
		"trust": t_u,
		"effective_cost": eff_cost,
		"max_stamina": max_sta,
		"max_psy": max_psy,
		"max_trust": max_trust,
		"useful_max_psy": dyn_max_psy,
		"useful_max_trust": dyn_max_trust,
		"can_add_psy": can_add_psy,
		"can_add_trust": can_add_trust,
		"psy_rate": psy_rate,
		"trust_rate": trust_rate,
		"covered": sta_needed + sub_cover,
		"overpaid": maxi(0, sub_cover - eff_cost),
		"underpaid": sta_needed > max_sta,
		"plan": plan
	}


# ==================== 地图、轨道、效果结算核心（Mutable） ====================

func _get_panel_max_seats(panel_def: Dictionary) -> int:
	return int(panel_def.get("maxSeats", _balance.get("maxSeatsPerPanel", 2)))


func _get_map_node_sanity_cost_for_state(s: Dictionary, node_def: Dictionary, auth_boost: int = 0) -> int:
	var eff_auth: int = int((s["tracks"] as Dictionary)["authority"]) + auth_boost
	var ring: int = int(node_def.get("ring", 1))
	if ring == 2 and eff_auth < _get_mid_ring_authority_req(s):
		return int(_balance.get("midRingSanityPenalty", 15))
	if ring == 3 and eff_auth < int(_balance.get("coreRingAuthorityReq", 6)):
		return int(_balance.get("coreRingSanityPenalty", 28))
	return 0


func get_map_node_sanity_cost(node_id: String, authority_boost: int = 0) -> int:
	if not _map_nodes_by_id.has(node_id):
		return 0
	return _get_map_node_sanity_cost_for_state(state, _map_nodes_by_id[node_id], authority_boost)


func _get_valid_next_map_nodes(s: Dictionary, player: Dictionary, reserved_sanity: int = 0, outer_only: bool = false, auth_boost: int = 0) -> Array:
	var avail_san: int = int(player["sanity"]) - reserved_sanity
	var pid: String = String(player["id"])
	var own_anchor: String = "p2" if pid == "p2" else "p1"
	var owners: Dictionary = s["mapNodeOwners"]

	var connected: Dictionary = {}
	for n_def in _balance.get("mapNodes", []):
		var nid: String = String(n_def["id"])
		if String(n_def.get("isStartAnchor", "")) == own_anchor:
			connected[nid] = true
		elif String(owners.get(nid, "")) == pid:
			connected[nid] = true

	var cand_seen: Dictionary = {}
	var out: Array = []
	for cid in connected.keys():
		if not _map_nodes_by_id.has(String(cid)):
			continue
		var node_def: Dictionary = _map_nodes_by_id[String(cid)]
		for nb_id in node_def.get("neighbors", []):
			var nbs: String = String(nb_id)
			if cand_seen.has(nbs) or not _map_nodes_by_id.has(nbs):
				continue
			var nb_def: Dictionary = _map_nodes_by_id[nbs]
			if nb_def.has("isStartAnchor"):
				continue
			if outer_only and int(nb_def.get("ring", 1)) != 1:
				continue
			if owners.has(nbs):
				continue
			cand_seen[nbs] = true
			if _get_map_node_sanity_cost_for_state(s, nb_def, auth_boost) <= avail_san:
				out.append(nb_def)
	return out


func get_legal_map_nodes(player_id: String, outer_only: bool = false) -> Array[String]:
	var out: Array[String] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return out
	for n_def in _get_valid_next_map_nodes(state, p, 0, outer_only, 0):
		out.append(String(n_def["id"]))
	return out


func _change_res_mutable(player: Dictionary, rkey: String, delta: int, step_events: Array[Dictionary]) -> void:
	if delta == 0:
		return
	var p_res: Dictionary = player["resources"]
	var before: int = int(p_res.get(rkey, 0))
	var after: int = maxi(0, before + delta)
	p_res[rkey] = after
	var real_d: int = after - before
	if real_d != 0:
		step_events.append({
			"type": "res_delta",
			"player_id": String(player["id"]),
			"res": rkey,
			"delta": real_d
		})


func _change_vital_mutable(player: Dictionary, vkey: String, delta: int, step_events: Array[Dictionary]) -> int:
	if delta == 0:
		return 0
	var before: int = int(player.get(vkey, 0))
	var after: int = before + delta
	if vkey == "sanity":
		after = clampi(after, 0, int(_balance.get("maxSanity", 100)))
	elif vkey == "bond":
		after = clampi(after, 0, int(_balance.get("maxBond", 100)))
	player[vkey] = after
	var real_d: int = after - before
	if real_d != 0:
		step_events.append({
			"type": "vital_delta",
			"player_id": String(player["id"]),
			"vital": vkey,
			"delta": real_d
		})
	return real_d


func _change_attr_mutable(player: Dictionary, akey: String, delta: int, step_events: Array[Dictionary]) -> int:
	if delta == 0:
		return 0
	var p_attrs: Dictionary = player["attributes"]
	var before: int = int(p_attrs.get(akey, 0))
	var floor_v: int = int(_balance.get("minPhysique", -5)) if akey == "physique" else 0
	var after: int = maxi(floor_v, before + delta)
	p_attrs[akey] = after
	var real_d: int = after - before
	if real_d != 0:
		step_events.append({
			"type": "attr_delta",
			"player_id": String(player["id"]),
			"attr": akey,
			"delta": real_d
		})
	return real_d


func _spend_player_sanity_mutable(s: Dictionary, player: Dictionary, amount: int, trigger_role_loss: bool, step_events: Array[Dictionary]) -> void:
	if amount <= 0:
		return
	var before: int = int(player["sanity"])
	var real_d: int = _change_vital_mutable(player, "sanity", -amount, step_events)
	var lost: int = -real_d
	if lost > 0:
		var pid: String = String(player["id"])
		var st: Dictionary = _ensure_stats(s, pid)
		st["sanityLost"] = int(st["sanityLost"]) + lost
		if before > 0 and int(player["sanity"]) == 0:
			st["madnessCount"] = int(st["madnessCount"]) + 1
			_record_moment(s, pid, "crisis", "理智归零，陷入疯狂状态")
		if trigger_role_loss:
			for entry in _get_player_passive_entries(player):
				var pas: Dictionary = entry["passive"]
				var sta_gain: int = int(pas.get("onSanityLostGainStamina", 0))
				if sta_gain > 0:
					_change_res_mutable(player, "stamina", sta_gain, step_events)
					(s["logs"] as Array).append("%s 因理智降低触发角色被动，获得 %d 点体力" % [String(player["name"]), sta_gain])


func _grant_bonus_tag_mutable(s: Dictionary, player: Dictionary, tag_key: String, step_events: Array[Dictionary]) -> void:
	(player["bonusTags"] as Array).append(tag_key)
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if pas.has("onGainBonusTagTrigger"):
			var trig: Dictionary = pas["onGainBonusTagTrigger"]
			if String(trig.get("tag", "")) == tag_key:
				var rew: Dictionary = trig.get("reward", {})
				for rk in rew.keys():
					var add_v: int = int(rew[rk])
					if add_v > 0:
						_change_res_mutable(player, String(rk), add_v, step_events)
						(s["logs"] as Array).append("%s 获得常驻标志触发被动，额外获得资源" % String(player["name"]))


func _advance_authority_mutable(s: Dictionary, player: Dictionary, steps: int, step_events: Array[Dictionary]) -> void:
	var tracks: Dictionary = s["tracks"]
	var auth_max: int = _get_authority_max(s)
	var pid: String = String(player["id"])
	for _i in range(steps):
		var old_v: int = int(tracks["authority"])
		if old_v < auth_max:
			var new_v: int = old_v + 1
			tracks["authority"] = new_v
			step_events.append({"type": "track_advance", "track": "authority", "from": old_v, "to": new_v})
			_change_vital_mutable(player, "expValue", 1, step_events)
			var st: Dictionary = _ensure_stats(s, pid)
			st["authoritySteps"] = int(st["authoritySteps"]) + 1
			(s["logs"] as Array).append("%s 推进 1 格权限至 %d/%d，实验价值 +1" % [String(player["name"]), new_v, auth_max])


func _advance_chaos_mutable(s: Dictionary, player: Dictionary, steps: int, suppress_passive: bool, step_events: Array[Dictionary]) -> void:
	var tracks: Dictionary = s["tracks"]
	var chaos_max: int = _get_chaos_max(s)
	var auth_max: int = _get_authority_max(s)
	var pid: String = String(player["id"])
	var advanced_any: bool = false

	for _i in range(steps):
		var old_v: int = int(tracks["chaos"])
		if old_v < chaos_max:
			var new_v: int = old_v + 1
			tracks["chaos"] = new_v
			advanced_any = true
			step_events.append({"type": "track_advance", "track": "chaos", "from": old_v, "to": new_v})
			_change_vital_mutable(player, "expValue", 1, step_events)
			var st: Dictionary = _ensure_stats(s, pid)
			st["chaosSteps"] = int(st["chaosSteps"]) + 1
			(s["logs"] as Array).append("%s 推进 1 格混乱至 %d/%d，实验价值 +1" % [String(player["name"]), new_v, chaos_max])

			var claimed_steps: Array = s["claimedChaosSteps"]
			for bonus in _balance.get("chaosTrackBonuses", []):
				var b_step: int = int(bonus["step"])
				if b_step == new_v and not claimed_steps.has(b_step):
					claimed_steps.append(b_step)
					(s["logs"] as Array).append("%s 获得混乱第 %d 格先手奖励" % [String(player["name"]), b_step])
					var rew: Dictionary = bonus.get("reward", {})
					var use_fb: bool = int(rew.get("advanceAuthority", 0)) > 0 and int(tracks["authority"]) >= auth_max and bonus.has("fallbackReward")
					var chosen_eff: Dictionary = bonus["fallbackReward"] if use_fb else rew
					_apply_effect_mutable(s, player, chosen_eff, "混乱轨道第 %d 格" % b_step, "", "board", false, step_events)

	if advanced_any and not suppress_passive:
		for entry in _get_player_passive_entries(player):
			var pas: Dictionary = entry["passive"]
			var haz_gain: int = int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0))
			if haz_gain > 0:
				_change_res_mutable(player, "hazard", haz_gain, step_events)
				(s["logs"] as Array).append("%s 推进混乱触发被动，获得 %d 点隐患" % [String(player["name"]), haz_gain])


func _light_specific_map_node_mutable(s: Dictionary, player: Dictionary, node_id: String, step_events: Array[Dictionary]) -> void:
	if not _map_nodes_by_id.has(node_id):
		return
	var node_def: Dictionary = _map_nodes_by_id[node_id]
	var owners: Dictionary = s["mapNodeOwners"]
	if node_def.has("isStartAnchor") or owners.has(node_id):
		return

	var san_cost: int = _get_map_node_sanity_cost_for_state(s, node_def, 0)
	if san_cost > 0:
		(s["logs"] as Array).append("%s 强行点亮【%s】，扣除 %d 点理智" % [String(player["name"]), String(node_def["name"]), san_cost])
		_spend_player_sanity_mutable(s, player, san_cost, true, step_events)

	var pid: String = String(player["id"])
	var ring: int = int(node_def.get("ring", 1))
	var had_mid_before: bool = false
	if ring == 2:
		for k_nid in owners.keys():
			if String(owners[k_nid]) == pid and _map_nodes_by_id.has(String(k_nid)) and int(_map_nodes_by_id[String(k_nid)].get("ring", 1)) == 2:
				had_mid_before = true
				break

	owners[node_id] = pid
	step_events.append({
		"type": "map_lit",
		"player_id": pid,
		"node_id": node_id,
		"ring": ring
	})

	if ring == 2 and not had_mid_before:
		_record_moment(s, pid, "ring", "进入中环 · %s" % String(node_def["name"]))
	elif ring == 3:
		_record_moment(s, pid, "ring", "进入中枢 · %s" % String(node_def["name"]))

	var tracks: Dictionary = s["tracks"]
	var route_max: int = _get_route_max(s)
	var old_route: int = int(tracks["route"])
	if old_route < route_max:
		var new_route: int = old_route + 1
		tracks["route"] = new_route
		step_events.append({"type": "track_advance", "track": "route", "from": old_route, "to": new_route})
		_change_vital_mutable(player, "expValue", 1, step_events)
		var st: Dictionary = _ensure_stats(s, pid)
		st["routeSteps"] = int(st["routeSteps"]) + 1
		(s["logs"] as Array).append("%s 点亮房间【%s】，推进路线至 %d/%d，实验价值 +1" % [String(player["name"]), String(node_def["name"]), new_route, route_max])
	else:
		(s["logs"] as Array).append("%s 点亮房间【%s】" % [String(player["name"]), String(node_def["name"])])

	if node_def.has("reward"):
		_apply_effect_mutable(s, player, node_def["reward"], String(node_def["name"]), "", "board", false, step_events)

	_trigger_on_light_map_node_passives_mutable(s, player, false, ring, node_id, step_events)


func _trigger_on_light_map_node_passives_mutable(s: Dictionary, player: Dictionary, is_outside: bool, ring: int, trigger_node_id: String, step_events: Array[Dictionary]) -> void:
	var pid: String = String(player["id"])
	for entry in _get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if not pas.has("onLightMapNode") or typeof(pas["onLightMapNode"]) != TYPE_DICTIONARY:
			continue
		var lm: Dictionary = pas["onLightMapNode"]
		if is_outside and not bool(lm.get("includeOutside", false)):
			continue
		var src_cid: String = String(entry.get("sourceCardId", ""))
		var sg: int = int(lm.get("staminaGain", 0))
		if sg > 0:
			_change_res_mutable(player, "stamina", sg, step_events)
		var tok_added: int = 0
		var auto_drew: int = 0
		var add_tok: int = int(lm.get("addSelfTokens", 0))
		if add_tok > 0 and src_cid != "":
			var tok_res: Dictionary = _add_tokens_to_card_mutable(s, player, src_cid, add_tok, step_events)
			tok_added = int(tok_res["tokens_added"])
			auto_drew = int(tok_res["auto_drew"])
		if src_cid != "":
			step_events.append({
				"type": "blue_passive_triggered",
				"player_id": pid,
				"source_card_id": src_cid,
				"trigger_card_id": trigger_node_id,
				"tokens_added": tok_added,
				"auto_drew": auto_drew
			})


func _place_free_relation_seat_mutable(s: Dictionary, player: Dictionary, panel_id: String, step_events: Array[Dictionary], allow_duplicate: bool = false) -> void:
	if not _panels_by_id.has(panel_id):
		return
	var pan_def: Dictionary = _panels_by_id[panel_id]
	var pan_st: Dictionary = (s["autonomyPanels"] as Dictionary).get(panel_id, {})
	if pan_st.is_empty():
		return
	var pid: String = String(player["id"])
	var seats: Array = pan_st["seats"]
	var max_own: int = 2 if (allow_duplicate or _player_allows_duplicate_autonomy_seat(player)) else 1
	if _count_pid_in_seats(seats, pid) >= max_own or seats.size() >= _get_panel_max_seats(pan_def):
		return

	seats.append(pid)
	step_events.append({
		"type": "seat_built",
		"player_id": pid,
		"panel_id": panel_id
	})
	var st: Dictionary = _ensure_stats(s, pid)
	st["relationsBuilt"] = int(st["relationsBuilt"]) + 1
	var m_txt: String = "与%s打好关系" % String(pan_def["name"]) if String(pan_def.get("category", "")) == "person" else "购买%s地图" % String(pan_def["name"])
	_record_moment(s, pid, "relation", m_txt)

	if int(pan_st["cursorIndex"]) < seats.size():
		pan_st["cursorIndex"] = seats.size()

	var freedom_before: int = int((player["attributes"] as Dictionary)["freedom"])
	var rel_rew: Dictionary = pan_def.get("relationReward", {})
	if rel_rew.has("grantTag"):
		_grant_bonus_tag_mutable(s, player, String(rel_rew["grantTag"]), step_events)
	if rel_rew.has("effect"):
		_apply_effect_mutable(s, player, rel_rew["effect"], String(pan_def["name"]), "", "board", false, step_events)

	if bool(s.get("isSetupResolution", false)):
		var freedom_after: int = int((player["attributes"] as Dictionary)["freedom"])
		if freedom_after > freedom_before:
			_change_res_mutable(player, "opp", freedom_after - freedom_before, step_events)

	(s["logs"] as Array).append("%s 免费在【%s】放置常驻标记" % [String(player["name"]), String(pan_def["name"])])
	_trigger_panel_passive_hook_mutable(s, player, "onBuildAutonomySeat", panel_id, step_events)
	if String(pan_def.get("category", "")) == "person":
		_trigger_panel_passive_hook_mutable(s, player, "onPersonPanelContact", panel_id, step_events)


func _enqueue_task(s: Dictionary, task: Dictionary) -> void:
	var q: Array = s["deferredQueue"]
	q.append(task)
	q.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) < int(b["priority"])
	)


func _apply_effect_mutable(
	s: Dictionary,
	player: Dictionary,
	effect: Dictionary,
	source_label: String,
	self_card_id: String,
	source_kind: String,
	suppress_chaos_passive: bool,
	step_events: Array[Dictionary]
) -> void:
	if effect.is_empty():
		return
	var pid: String = String(player["id"])

	if effect.has("sanitySpend"):
		_spend_player_sanity_mutable(s, player, int(effect["sanitySpend"]), source_kind == "card", step_events)

	if effect.has("resourcesSpend"):
		var r_sp: Dictionary = effect["resourcesSpend"]
		for rk in r_sp.keys():
			_change_res_mutable(player, String(rk), -int(r_sp[rk]), step_events)

	if effect.has("spendSelfTokens") and self_card_id != "":
		var c_toks: Dictionary = player["cardTokens"]
		var cur_t: int = int(c_toks.get(self_card_id, 0))
		c_toks[self_card_id] = maxi(0, cur_t - int(effect["spendSelfTokens"]))

	if effect.has("bondLose"):
		_change_vital_mutable(player, "bond", -int(effect["bondLose"]), step_events)
	if effect.has("bondGain"):
		_change_vital_mutable(player, "bond", int(effect["bondGain"]), step_events)
	if effect.has("sanityGain"):
		_change_vital_mutable(player, "sanity", int(effect["sanityGain"]), step_events)
	if effect.has("expValue"):
		_change_vital_mutable(player, "expValue", int(effect["expValue"]), step_events)

	if effect.has("attributes"):
		var at_d: Dictionary = effect["attributes"]
		for ak in at_d.keys():
			_change_attr_mutable(player, String(ak), int(at_d[ak]), step_events)

	if effect.has("resourcesGain"):
		var rg_d: Dictionary = effect["resourcesGain"]
		for rk in rg_d.keys():
			_change_res_mutable(player, String(rk), int(rg_d[rk]), step_events)

	var defer_scaled_gain: bool = false
	if effect.has("scaledGain"):
		var sg: Dictionary = effect["scaledGain"]
		if bool(sg.get("perOwnLitNodes", false)) and (int(effect.get("lightMapNodes", 0)) > 0 or int(effect.get("lightOuterMapNodes", 0)) > 0):
			defer_scaled_gain = true
		else:
			_resolve_scaled_gain_mutable(s, player, sg, step_events)

	if effect.has("addSelfTokens") and self_card_id != "":
		_add_tokens_to_card_mutable(s, player, self_card_id, int(effect["addSelfTokens"]), step_events)

	if effect.has("extraAutonomyLimit"):
		player["extraAutonomyLimit"] = int(player["extraAutonomyLimit"]) + int(effect["extraAutonomyLimit"])

	if effect.has("advanceAuthority"):
		_advance_authority_mutable(s, player, int(effect["advanceAuthority"]), step_events)

	if effect.has("advanceChaos"):
		_advance_chaos_mutable(s, player, int(effect["advanceChaos"]), suppress_chaos_passive, step_events)

	if effect.has("drawCards"):
		var drawn: Array[String] = _draw_cards_mutable(s, int(effect["drawCards"]), pid, step_events)
		(player["hand"] as Array).append_array(drawn)

	if bool(effect.get("settleOwnAutonomyBonus", false)):
		var pans_dict: Dictionary = s["autonomyPanels"]
		var settled_cnt: int = 0
		for pan_def_s in _balance.get("autonomyPanels", []):
			var pan_id_s: String = String(pan_def_s["id"])
			if not pans_dict.has(pan_id_s):
				continue
			var pan_st_s: Dictionary = pans_dict[pan_id_s]
			var res_bonus_s: Dictionary = pan_def_s.get("residentBonus", {})
			if res_bonus_s.is_empty():
				continue
			for seat_owner_s in pan_st_s.get("seats", []):
				if String(seat_owner_s) == pid:
					settled_cnt += 1
					_apply_effect_mutable(s, player, res_bonus_s, "%s常驻收获" % String(pan_def_s["name"]), "", "board", false, step_events)
		if settled_cnt > 0:
			(s["logs"] as Array).append("%s 触发【%s】，立即结算 %d 枚外围常驻标记收获" % [String(player["name"]), source_label, settled_cnt])

	if effect.has("chooseOne"):
		var opts: Array = effect["chooseOne"]
		if not opts.is_empty():
			_enqueue_task(s, {
				"priority": PRIO_CHOOSE_EFFECT,
				"playerId": pid,
				"kind": "choose_effect",
				"options": opts.duplicate(true),
				"selfCardId": self_card_id,
				"sourceLabel": source_label
			})

	if effect.has("burstResource"):
		_enqueue_task(s, {
			"priority": PRIO_BURST_RESOURCE,
			"playerId": pid,
			"kind": "burst_resource",
			"burstSpec": (effect["burstResource"] as Dictionary).duplicate(true),
			"sourceLabel": source_label
		})

	if effect.has("freeRelationCategory"):
		_enqueue_task(s, {
			"priority": PRIO_FREE_RELATION,
			"playerId": pid,
			"kind": "free_autonomy_relation",
			"relationCategory": String(effect["freeRelationCategory"]),
			"sourceLabel": source_label
		})

	if effect.has("addAnyItemTokens"):
		_enqueue_task(s, {
			"priority": PRIO_SELECT_ITEM_TOKEN,
			"playerId": pid,
			"kind": "add_any_item_token",
			"amount": int(effect["addAnyItemTokens"]),
			"sourceLabel": source_label
		})

	if effect.has("lightOuterMapNodes"):
		for _i in range(int(effect["lightOuterMapNodes"])):
			_enqueue_task(s, {
				"priority": PRIO_LIGHT_MAP_NODE,
				"playerId": pid,
				"kind": "light_outer_map_node",
				"sourceLabel": source_label
			})

	if effect.has("lightMapNodes"):
		for _i in range(int(effect["lightMapNodes"])):
			_enqueue_task(s, {
				"priority": PRIO_LIGHT_MAP_NODE,
				"playerId": pid,
				"kind": "light_map_node",
				"sourceLabel": source_label
			})

	if defer_scaled_gain:
		_enqueue_task(s, {
			"priority": PRIO_SCALED_GAIN,
			"playerId": pid,
			"kind": "scaled_gain",
			"scaledGainSpec": (effect["scaledGain"] as Dictionary).duplicate(true),
			"sourceLabel": source_label
		})

	if int(effect.get("lookTopPickOne", 0)) > 0:
		var look_n: int = int(effect["lookTopPickOne"])
		_enqueue_task(s, {
			"priority": PRIO_LOOK_TOP_PICK_ONE,
			"playerId": pid,
			"kind": "look_top_pick_one",
			"amount": look_n,
			"sourceLabel": source_label
		})

	if effect.has("salvageFromDiscard"):
		_enqueue_task(s, {
			"priority": PRIO_SALVAGE_DISCARD,
			"playerId": pid,
			"kind": "salvage_discard",
			"amount": int(effect["salvageFromDiscard"]),
			"sourceLabel": source_label
		})

	if effect.has("drawThenDiscard"):
		_enqueue_task(s, {
			"priority": PRIO_DRAW_THEN_DISCARD,
			"playerId": pid,
			"kind": "draw_then_discard",
			"amount": int(effect["drawThenDiscard"]),
			"sourceLabel": source_label
		})

	if bool(effect.get("peekTopBuyOrDiscard", false)):
		_enqueue_task(s, {
			"priority": PRIO_PEEK_TOP_BUY,
			"playerId": pid,
			"kind": "peek_buy_top",
			"amount": 1,
			"sourceLabel": source_label
		})


func _format_effect_option_label(eff: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var res_labels: Dictionary = _labels.get("resources", {})
	var attr_labels: Dictionary = _labels.get("attributes", {})
	if eff.has("spendSelfTokens"):
		parts.append("标记 -%d" % int(eff["spendSelfTokens"]))
	if eff.has("sanitySpend"):
		parts.append("理智 -%d" % int(eff["sanitySpend"]))
	if eff.has("resourcesSpend"):
		var rsp: Dictionary = eff["resourcesSpend"]
		for rsk in rsp.keys():
			parts.append("%s -%d" % [String(res_labels.get(String(rsk), String(rsk))), int(rsp[rsk])])
	if eff.has("resourcesGain"):
		var rg: Dictionary = eff["resourcesGain"]
		for rk in rg.keys():
			parts.append("%s +%d" % [String(res_labels.get(String(rk), String(rk))), int(rg[rk])])
	if eff.has("sanityGain"):
		parts.append("理智 +%d" % int(eff["sanityGain"]))
	if eff.has("bondGain"):
		parts.append("羁绊 +%d" % int(eff["bondGain"]))
	if eff.has("bondLose"):
		parts.append("羁绊 -%d" % int(eff["bondLose"]))
	if eff.has("expValue"):
		parts.append("实验价值 +%d" % int(eff["expValue"]))
	if eff.has("attributes"):
		var at: Dictionary = eff["attributes"]
		for ak in at.keys():
			parts.append("%s +%d" % [String(attr_labels.get(String(ak), String(ak))), int(at[ak])])
	if eff.has("advanceAuthority"):
		parts.append("推进 %d 格权限" % int(eff["advanceAuthority"]))
	if eff.has("advanceChaos"):
		parts.append("推进 %d 格混乱" % int(eff["advanceChaos"]))
	if eff.has("lightMapNodes"):
		parts.append("点亮 %d 处房间" % int(eff["lightMapNodes"]))
	if eff.has("addAnyItemTokens"):
		parts.append("任意物品牌 +%d 标记" % int(eff["addAnyItemTokens"]))
	if eff.has("drawCards"):
		parts.append("摸 %d 张牌" % int(eff["drawCards"]))
	if parts.is_empty():
		return "执行该项效果"
	return " · ".join(parts)


func _is_choose_branch_legal(_s: Dictionary, player: Dictionary, opt_def: Dictionary, self_card_id: String = "") -> bool:
	if opt_def.has("minBond") and int(player["bond"]) < int(opt_def["minBond"]):
		return false
	if opt_def.has("minSanity") and int(player["sanity"]) < int(opt_def["minSanity"]):
		return false
	var ce: Dictionary = opt_def.get("effect", {})
	if ce.has("sanitySpend") and int(player["sanity"]) < int(ce["sanitySpend"]):
		return false
	if ce.has("spendSelfTokens"):
		if self_card_id == "":
			return false
		var cur_tok: int = int((player["cardTokens"] as Dictionary).get(self_card_id, 0))
		if cur_tok < int(ce["spendSelfTokens"]):
			return false
	if ce.has("resourcesSpend"):
		var rsp: Dictionary = ce["resourcesSpend"]
		var p_res: Dictionary = player["resources"]
		for rk in rsp.keys():
			if int(p_res.get(String(rk), 0)) < int(rsp[rk]):
				return false
	if ce.has("addAnyItemTokens") and _get_chargeable_item_blue_ids(player).is_empty():
		return false
	return true


func _drain_deferred_queue_mutable(s: Dictionary, step_events: Array[Dictionary]) -> void:
	var q: Array = s["deferredQueue"]
	while s["pendingPrompt"] == null and not q.is_empty():
		var task: Dictionary = q.pop_front()
		var pid: String = String(task["playerId"])
		var p_idx: int = _find_player_index(s, pid)
		if p_idx < 0:
			continue
		var player: Dictionary = (s["players"] as Array)[p_idx]
		var t_kind: String = String(task["kind"])
		var src_lbl: String = String(task.get("sourceLabel", ""))

		if t_kind == "reset_panel_cursor":
			var pan_id: String = String(task.get("panelId", ""))
			if (s["autonomyPanels"] as Dictionary).has(pan_id):
				var pan_st: Dictionary = (s["autonomyPanels"] as Dictionary)[pan_id]
				pan_st["cursorIndex"] = mini(6, (pan_st["seats"] as Array).size())
			continue

		if t_kind == "scaled_gain":
			var sg_spec: Dictionary = task.get("scaledGainSpec", {})
			_resolve_scaled_gain_mutable(s, player, sg_spec, step_events)
			continue

		if t_kind == "choose_effect":
			var raw_opts: Array = task.get("options", [])
			var self_cid: String = String(task.get("selfCardId", ""))
			var opts: Array = []
			for ro in raw_opts:
				var rod: Dictionary = ro as Dictionary
				if not _is_choose_branch_legal(s, player, rod, self_cid):
					continue
				opts.append(rod)
			if opts.is_empty():
				continue
			if opts.size() == 1:
				_apply_effect_mutable(s, player, opts[0]["effect"], src_lbl, self_cid, "card", false, step_events)
				continue
			var enriched_opts: Array = []
			for o in opts:
				var od: Dictionary = (o as Dictionary).duplicate(true)
				if not od.has("label"):
					od["label"] = _format_effect_option_label(od.get("effect", {}))
				enriched_opts.append(od)
			s["pendingPrompt"] = {
				"kind": "choose_effect",
				"player_id": pid,
				"playerId": pid,
				"options": enriched_opts,
				"self_card_id": self_cid,
				"selfCardId": self_cid,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "burst_resource":
			var bs: Dictionary = task.get("burstSpec", {})
			if bs.is_empty():
				continue
			var b_res: String = String(bs["resource"])
			var b_min: int = int(bs["min"])
			var b_max: int = int(bs["max"])
			var sta_per: int = int(bs["staminaPerUnit"])
			var avail: int = int((player["resources"] as Dictionary).get(b_res, 0))
			if avail < b_min:
				continue
			var max_allow: int = mini(b_max, avail)
			if max_allow == b_min:
				_change_res_mutable(player, b_res, -b_min, step_events)
				_change_res_mutable(player, "stamina", b_min * sta_per, step_events)
				continue
			s["pendingPrompt"] = {
				"kind": "choose_burst_amount",
				"player_id": pid,
				"playerId": pid,
				"resource": b_res,
				"min": b_min,
				"max": max_allow,
				"stamina_per_unit": sta_per,
				"staminaPerUnit": sta_per,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "free_autonomy_relation":
			var rel_cat: String = String(task.get("relationCategory", "place"))
			var allow_dup_rel: bool = (rel_cat == "any_allow_duplicate") or _player_allows_duplicate_autonomy_seat(player)
			var max_own_rel: int = 2 if allow_dup_rel else 1
			var eligible_ids: Array = []
			for pd in _balance.get("autonomyPanels", []):
				var pan_id2: String = String(pd["id"])
				var ps2: Dictionary = (s["autonomyPanels"] as Dictionary).get(pan_id2, {})
				if ps2.is_empty():
					continue
				var seats2: Array = ps2["seats"]
				if _count_pid_in_seats(seats2, pid) >= max_own_rel or seats2.size() >= _get_panel_max_seats(pd):
					continue
				if rel_cat == "any_allow_duplicate" or rel_cat == "any":
					eligible_ids.append(pan_id2)
				elif rel_cat == "person_except_ye":
					if String(pd.get("category", "")) == "person" and pan_id2 != "teacher_ye":
						eligible_ids.append(pan_id2)
				elif rel_cat == "person":
					if String(pd.get("category", "")) == "person":
						eligible_ids.append(pan_id2)
				else:
					if String(pd.get("category", "")) == "place":
						eligible_ids.append(pan_id2)
			if eligible_ids.is_empty():
				continue
			if eligible_ids.size() == 1:
				_place_free_relation_seat_mutable(s, player, String(eligible_ids[0]), step_events, allow_dup_rel)
				continue
			s["pendingPrompt"] = {
				"kind": "free_relation",
				"player_id": pid,
				"playerId": pid,
				"allow_duplicate": allow_dup_rel,
				"allowDuplicate": allow_dup_rel,
				"valid_panel_ids": eligible_ids,
				"validPanelIds": eligible_ids,
				"candidate_panel_ids": eligible_ids,
				"candidatePanelIds": eligible_ids,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "add_any_item_token":
			var item_blues: Array[String] = _get_chargeable_item_blue_ids(player)
			if item_blues.is_empty():
				continue
			var add_n: int = int(task.get("amount", 1))
			if item_blues.size() == 1:
				var target_cid: String = String(item_blues[0])
				(s["logs"] as Array).append("%s 在【%s】上放置了 %d 枚标记" % [String(player["name"]), String(_cards_by_id[target_cid]["name"]), add_n])
				_add_tokens_to_card_mutable(s, player, target_cid, add_n, step_events)
				continue
			s["pendingPrompt"] = {
				"kind": "place_item_token",
				"player_id": pid,
				"playerId": pid,
				"valid_card_ids": item_blues,
				"validCardIds": item_blues,
				"candidate_card_ids": item_blues,
				"candidateCardIds": item_blues,
				"tokens_to_add": add_n,
				"tokensToAdd": add_n,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "light_outer_map_node" or t_kind == "light_map_node":
			var outer_only: bool = t_kind == "light_outer_map_node"
			var valid_nodes: Array = _get_valid_next_map_nodes(s, player, 0, outer_only, 0)
			if valid_nodes.is_empty():
				continue
			var n_ids: Array = []
			for nd in valid_nodes:
				n_ids.append(String(nd["id"]))
			s["pendingPrompt"] = {
				"kind": "light_map_node",
				"player_id": pid,
				"playerId": pid,
				"outer_only": outer_only,
				"valid_node_ids": n_ids,
				"validNodeIds": n_ids,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "look_top_pick_one":
			var look_cnt: int = int(task.get("amount", 2))
			if sim_blind_mode:
				if sim_blind_deck_avail > 0 and look_cnt > 0:
					var actual_look: int = mini(look_cnt, sim_blind_deck_avail)
					sim_blind_deck_avail -= actual_look
					sim_blind_events.append({"pid": pid, "kind": "look_top", "count": actual_look})
				continue
			var drawn_look: Array[String] = _draw_cards_mutable(s, look_cnt)
			if drawn_look.is_empty():
				continue
			if drawn_look.size() == 1:
				(player["hand"] as Array).append(drawn_look[0])
				step_events.append({"type": "card_drawn", "player_id": pid, "count": 1})
				(s["logs"] as Array).append("%s 将牌堆顶仅剩的 1 张牌纳入手牌" % String(player["name"]))
				continue
			var cand_arr: Array = []
			for c_s in drawn_look:
				cand_arr.append(c_s)
			s["pendingPrompt"] = {
				"kind": "peek_two_pick_one",
				"player_id": pid,
				"playerId": pid,
				"candidate_card_ids": cand_arr,
				"candidateCardIds": cand_arr,
				"card_ids": cand_arr,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "salvage_discard":
			var sal_cnt: int = int(task.get("amount", 1))
			if sim_blind_mode:
				if sim_blind_discard_avail > 0 and sal_cnt > 0:
					var actual_sal: int = mini(sal_cnt, sim_blind_discard_avail)
					sim_blind_discard_avail = maxi(0, sim_blind_discard_avail - 1)
					sim_blind_events.append({"pid": pid, "kind": "salvage", "count": actual_sal})
				continue
			var disc: Array = s["discardPile"]
			if disc.is_empty() or sal_cnt <= 0:
				(s["logs"] as Array).append("%s 翻找公共弃牌堆，但当前弃牌堆为空" % String(player["name"]))
				continue
			var rng := SeededRng.new(int(s["rngState"]))
			var shuf_disc: Array = rng.shuffle(disc)
			s["rngState"] = rng.get_state()
			var cands: Array = shuf_disc.slice(0, mini(sal_cnt, shuf_disc.size()))
			if cands.size() == 1:
				var picked_one: String = String(cands[0])
				var d_idx: int = disc.find(picked_one)
				if d_idx >= 0:
					disc.remove_at(d_idx)
				(player["hand"] as Array).append(picked_one)
				step_events.append({"type": "card_drawn", "player_id": pid, "count": 1})
				(s["logs"] as Array).append("%s 从公共弃牌堆取回 1 张手牌" % String(player["name"]))
				continue
			s["pendingPrompt"] = {
				"kind": "salvage_discard",
				"player_id": pid,
				"playerId": pid,
				"candidate_card_ids": cands,
				"candidateCardIds": cands,
				"card_ids": cands,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break

		if t_kind == "draw_then_discard":
			var d_cnt: int = int(task.get("amount", 1))
			var src_parts: PackedStringArray = PackedStringArray()
			if src_lbl != "":
				src_parts.append(src_lbl)
			var scan_i: int = 0
			while scan_i < q.size():
				var cand_t: Dictionary = q[scan_i]
				if int(cand_t.get("priority", 0)) > PRIO_DRAW_THEN_DISCARD:
					break
				if String(cand_t.get("kind", "")) == "draw_then_discard" and String(cand_t.get("playerId", "")) == pid:
					var merged_t: Dictionary = q.pop_at(scan_i)
					d_cnt += int(merged_t.get("amount", 1))
					var next_lbl: String = String(merged_t.get("sourceLabel", ""))
					if next_lbl != "" and not src_parts.has(next_lbl):
						src_parts.append(next_lbl)
				else:
					scan_i += 1
			var merged_src_lbl: String = " · ".join(src_parts) if not src_parts.is_empty() else src_lbl
			if sim_blind_mode:
				if sim_blind_deck_avail > 0 and d_cnt > 0:
					var actual_loot: int = mini(d_cnt, sim_blind_deck_avail)
					sim_blind_deck_avail -= actual_loot
					sim_blind_events.append({"pid": pid, "kind": "looting", "count": actual_loot})
				continue
			var dr_cards: Array[String] = _draw_cards_mutable(s, d_cnt, pid, step_events)
			var hand_arr: Array = player["hand"]
			hand_arr.append_array(dr_cards)
			if hand_arr.is_empty():
				continue
			var newly_drawn: Array = []
			for ev in step_events:
				if String(ev.get("type", "")) == "card_drawn" and String(ev.get("player_id", "")) == pid:
					for d_id in ev.get("card_ids", []):
						var ds: String = String(d_id)
						if hand_arr.has(ds) and not newly_drawn.has(ds):
							newly_drawn.append(ds)
			for dc in dr_cards:
				if hand_arr.has(dc) and not newly_drawn.has(dc):
					newly_drawn.append(dc)
			s["pendingPrompt"] = {
				"kind": "discard_hand",
				"player_id": pid,
				"playerId": pid,
				"count": mini(d_cnt, hand_arr.size()),
				"newly_drawn_ids": newly_drawn,
				"newlyDrawnIds": newly_drawn,
				"source_label": merged_src_lbl,
				"sourceLabel": merged_src_lbl
			}
			break

		if t_kind == "peek_buy_top":
			var buy_cnt: int = int(task.get("amount", 1))
			if sim_blind_mode:
				if sim_blind_deck_avail > 0 and buy_cnt > 0:
					var actual_peek: int = mini(buy_cnt, sim_blind_deck_avail)
					sim_blind_deck_avail -= actual_peek
					sim_blind_events.append({"pid": pid, "kind": "peek_buy", "count": actual_peek})
				continue
			var dr_buy: Array[String] = _draw_cards_mutable(s, buy_cnt)
			if dr_buy.is_empty():
				continue
			var buy_arr: Array = []
			for c_s2 in dr_buy:
				buy_arr.append(c_s2)
			var b_cost: int = int(_balance.get("cardBuyCost", 3))
			s["pendingPrompt"] = {
				"kind": "peek_buy_top",
				"player_id": pid,
				"playerId": pid,
				"card_id": buy_arr[0],
				"cardId": buy_arr[0],
				"card_ids": buy_arr,
				"cardIds": buy_arr,
				"candidate_card_ids": buy_arr,
				"candidateCardIds": buy_arr,
				"buy_cost": b_cost,
				"buyCost": b_cost,
				"source_label": src_lbl,
				"sourceLabel": src_lbl
			}
			break


func _find_next_active_player_index(s: Dictionary, from_idx: int) -> int:
	var players_arr: Array = s["players"]
	var n: int = players_arr.size()
	for offset in range(1, n + 1):
		var idx: int = (from_idx + offset) % n
		if not bool(players_arr[idx]["passedToday"]):
			return idx
	return -1


func _finalize_single_day_action_if_idle(s: Dictionary) -> void:
	if String(s["phase"]) != "day_action" or s["pendingPrompt"] != null:
		return
	if bool(s.get("isSetupResolution", false)):
		return
	var players_arr: Array = s["players"]
	var act_idx: int = int(s["activePlayerIndex"])
	if act_idx < 0 or act_idx >= players_arr.size():
		return
	var active_p: Dictionary = players_arr[act_idx]
	if bool(active_p["passedToday"]):
		return

	var taken: int = int(active_p["actionsTakenThisTurn"]) + 1
	active_p["actionsTakenThisTurn"] = taken
	var st: Dictionary = _ensure_stats(s, String(active_p["id"]))
	st["actionsTaken"] = int(st["actionsTaken"]) + 1

	if taken >= 2:
		active_p["actionsTakenThisTurn"] = 0
		var next_idx: int = _find_next_active_player_index(s, act_idx)
		if next_idx != -1:
			s["activePlayerIndex"] = next_idx


# ==================== 待决子步骤解析 ====================

func resolve_pending_prompt(choice_payload: Dictionary) -> Dictionary:
	if state["pendingPrompt"] == null:
		return {"ok": false, "reason": "当前没有待决选择"}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var prompt: Dictionary = s["pendingPrompt"]
	var p_kind: String = String(prompt["kind"])
	var pid: String = String(prompt.get("player_id", prompt.get("playerId", "")))
	var p_idx: int = _find_player_index(s, pid)
	if p_idx < 0:
		return {"ok": false, "reason": "未找到对应玩家"}

	var player: Dictionary = (s["players"] as Array)[p_idx]
	var step_events: Array[Dictionary] = []

	if p_kind == "discard_hand":
		var raw_ids: Array = []
		if choice_payload.has("card_ids"):
			raw_ids = choice_payload["card_ids"]
		elif choice_payload.has("cardIds"):
			raw_ids = choice_payload["cardIds"]
		elif choice_payload.has("card_id"):
			raw_ids = [choice_payload["card_id"]]
		elif choice_payload.has("cardId"):
			raw_ids = [choice_payload["cardId"]]

		var need_cnt: int = int(prompt["count"])
		if raw_ids.size() != need_cnt:
			return {"ok": false, "reason": "需要选择 %d 张手牌弃置" % need_cnt}

		var hand_copy: Array = (player["hand"] as Array).duplicate()
		for cid in raw_ids:
			var cs: String = String(cid)
			var h_idx: int = hand_copy.find(cs)
			if h_idx < 0:
				return {"ok": false, "reason": "所选弃置卡牌不在手牌中"}
			hand_copy.remove_at(h_idx)

		for cid in raw_ids:
			var cs2: String = String(cid)
			var idx2: int = (player["hand"] as Array).find(cs2)
			if idx2 >= 0:
				(player["hand"] as Array).remove_at(idx2)
				(s["discardPile"] as Array).append(cs2)
		(s["logs"] as Array).append("%s 弃置 %d 张手牌进入公共弃牌堆" % [String(player["name"]), raw_ids.size()])
		s["pendingPrompt"] = null

	elif p_kind == "salvage_discard":
		var pick_cid: String = String(choice_payload.get("card_id", choice_payload.get("cardId", choice_payload.get("picked_id", ""))))
		var cands: Array = prompt["candidate_card_ids"]
		if not cands.has(pick_cid):
			return {"ok": false, "reason": "请选择候选范围内的弃牌"}
		var d_idx: int = (s["discardPile"] as Array).find(pick_cid)
		if d_idx >= 0:
			(s["discardPile"] as Array).remove_at(d_idx)
		(player["hand"] as Array).append(pick_cid)
		step_events.append({"type": "card_drawn", "player_id": pid, "count": 1})
		(s["logs"] as Array).append("%s 从公共弃牌堆挑回 1 张手牌" % String(player["name"]))
		s["pendingPrompt"] = null

	elif p_kind == "peek_two_pick_one":
		var pick_top: String = String(choice_payload.get("card_id", choice_payload.get("cardId", choice_payload.get("picked_id", ""))))
		var cands_top: Array = prompt["candidate_card_ids"]
		if not cands_top.has(pick_top):
			return {"ok": false, "reason": "请选择展示的牌堆顶卡牌"}
		var picked_done: bool = false
		for cid in cands_top:
			var cs: String = String(cid)
			if cs == pick_top and not picked_done:
				(player["hand"] as Array).append(cs)
				picked_done = true
			else:
				(s["discardPile"] as Array).append(cs)
		step_events.append({"type": "card_drawn", "player_id": pid, "count": 1})
		(s["logs"] as Array).append("%s 查看牌堆顶后选取 1 张纳入手牌，其余置入公共弃牌堆" % String(player["name"]))
		s["pendingPrompt"] = null

	elif p_kind == "peek_buy_top":
		var cand_cards: Array = prompt["card_ids"]
		var buy_cost: int = int(prompt["buy_cost"])
		var bought_list: Array = []
		if choice_payload.has("buy_card_ids"):
			bought_list = choice_payload["buy_card_ids"]
		elif choice_payload.has("bought_card_ids"):
			bought_list = choice_payload["bought_card_ids"]
		elif choice_payload.has("boughtCardIds"):
			bought_list = choice_payload["boughtCardIds"]
		elif choice_payload.has("cardIds"):
			bought_list = choice_payload["cardIds"]
		elif choice_payload.has("card_ids"):
			bought_list = choice_payload["card_ids"]
		elif choice_payload.has("buy"):
			if bool(choice_payload["buy"]) and not cand_cards.is_empty():
				bought_list = [cand_cards[0]]

		var b_set: Dictionary = {}
		for cid in bought_list:
			var cs: String = String(cid)
			if not cand_cards.has(cs) or b_set.has(cs):
				return {"ok": false, "reason": "包含非牌堆顶展示卡牌"}
			b_set[cs] = true

		var total_b_cost: int = b_set.size() * buy_cost
		if int((player["resources"] as Dictionary)["stamina"]) < total_b_cost:
			return {"ok": false, "reason": "当前体力不足以买下所选牌堆顶卡牌"}

		if total_b_cost > 0:
			_change_res_mutable(player, "stamina", -total_b_cost, step_events)
			var st_b: Dictionary = _ensure_stats(s, pid)
			st_b["staminaSpent"] = int(st_b["staminaSpent"]) + total_b_cost

		for cid in cand_cards:
			var cs2: String = String(cid)
			if b_set.has(cs2):
				(player["hand"] as Array).append(cs2)
			else:
				(s["discardPile"] as Array).append(cs2)

		if not b_set.is_empty():
			step_events.append({"type": "card_drawn", "player_id": pid, "count": b_set.size()})
			(s["logs"] as Array).append("%s 查看牌堆顶后留下 %d 张记忆，消耗 %d 点体力" % [String(player["name"]), b_set.size(), total_b_cost])
		else:
			(s["logs"] as Array).append("%s 未购买牌堆顶卡牌，置入公共弃牌堆" % String(player["name"]))
		s["pendingPrompt"] = null

	elif p_kind == "light_map_node":
		var nid: String = String(choice_payload.get("node_id", choice_payload.get("nodeId", choice_payload.get("target_node_id", ""))))
		var valid_nids: Array = prompt["valid_node_ids"]
		if not valid_nids.has(nid):
			return {"ok": false, "reason": "请选择可点亮的相邻地图节点"}
		s["pendingPrompt"] = null
		_light_specific_map_node_mutable(s, player, nid, step_events)

	elif p_kind == "place_item_token":
		var t_cid: String = String(choice_payload.get("card_id", choice_payload.get("cardId", "")))
		var valid_cids: Array = prompt["valid_card_ids"]
		if not valid_cids.has(t_cid):
			return {"ok": false, "reason": "请选择在场可承载标记的蓝牌"}
		var add_toks: int = int(prompt["tokens_to_add"])
		(s["logs"] as Array).append("%s 在【%s】上放置了 %d 枚标记" % [String(player["name"]), String(_cards_by_id[t_cid]["name"]), add_toks])
		s["pendingPrompt"] = null
		_add_tokens_to_card_mutable(s, player, t_cid, add_toks, step_events)

	elif p_kind == "free_relation":
		var pan_id: String = String(choice_payload.get("panel_id", choice_payload.get("panelId", "")))
		var valid_pans: Array = prompt["valid_panel_ids"]
		if not valid_pans.has(pan_id):
			return {"ok": false, "reason": "请选择合法的话事人或地点面板"}
		var allow_dup_p: bool = bool(prompt.get("allow_duplicate", prompt.get("allowDuplicate", false)))
		s["pendingPrompt"] = null
		_place_free_relation_seat_mutable(s, player, pan_id, step_events, allow_dup_p)

	elif p_kind == "choose_effect":
		var opt_id: String = String(choice_payload.get("option_id", choice_payload.get("optionId", "")))
		var opts: Array = prompt["options"]
		var chosen_opt: Dictionary = {}
		if opt_id != "":
			for o in opts:
				if String(o["id"]) == opt_id:
					chosen_opt = o
					break
		elif choice_payload.has("index"):
			var o_idx: int = int(choice_payload["index"])
			if o_idx >= 0 and o_idx < opts.size():
				chosen_opt = opts[o_idx]
		if chosen_opt.is_empty():
			return {"ok": false, "reason": "请选择有效的分支效果"}
		var prompt_self_cid: String = String(prompt.get("self_card_id", prompt.get("selfCardId", "")))
		s["pendingPrompt"] = null
		_apply_effect_mutable(s, player, chosen_opt.get("effect", {}), String(prompt.get("source_label", "")), prompt_self_cid, "card", false, step_events)

	elif p_kind == "choose_burst_amount":
		var amt: int = int(choice_payload.get("amount", choice_payload.get("count", choice_payload.get("value", -1))))
		var b_res: String = String(prompt["resource"])
		var b_min: int = int(prompt["min"])
		var b_max: int = int(prompt["max"])
		var sta_per: int = int(prompt["stamina_per_unit"])
		if amt < b_min or amt > b_max or int((player["resources"] as Dictionary).get(b_res, 0)) < amt:
			return {"ok": false, "reason": "所选爆发数量不在有效范围内"}
		_change_res_mutable(player, b_res, -amt, step_events)
		var sta_gain: int = amt * sta_per
		_change_res_mutable(player, "stamina", sta_gain, step_events)
		(s["logs"] as Array).append("%s 消耗 %d 点资源换取 %d 点体力" % [String(player["name"]), amt, sta_gain])
		s["pendingPrompt"] = null

	else:
		return {"ok": false, "reason": "未知的待决选择类型"}

	_drain_deferred_queue_mutable(s, step_events)

	if bool(s.get("isSetupResolution", false)):
		if s["pendingPrompt"] == null and (s["deferredQueue"] as Array).is_empty():
			s["isSetupResolution"] = false
			s["activePlayerIndex"] = int(s["firstPlayerIndex"])
			_record_daily_snapshot(s, "开局")
		_undo_stack.clear()
		_set_state(s)
		_push_step_events(step_events)
		return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	if String(s["phase"]) == "day_action":
		_finalize_single_day_action_if_idle(s)

	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 日间核心行动接口 ====================

func play_card(player_id: String, card_id: String, payment_plan: Dictionary = {}) -> Dictionary:
	var check: Dictionary = can_play_card(player_id, card_id)
	if not bool(check["ok"]):
		return {"ok": false, "reason": String(check["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var card: Dictionary = _cards_by_id[card_id]

	var actual_plan: Dictionary = check["auto_plan"]
	if not payment_plan.is_empty():
		if payment_plan.has("plan") and typeof(payment_plan["plan"]) == TYPE_DICTIONARY:
			actual_plan = payment_plan["plan"]
		elif payment_plan.has("stamina") or payment_plan.has("psy") or payment_plan.has("trust"):
			actual_plan = {
				"stamina": int(payment_plan.get("stamina", 0)),
				"psy": int(payment_plan.get("psy", 0)),
				"trust": int(payment_plan.get("trust", 0))
			}

	var plan_val: Dictionary = _validate_payment_plan_dict(player, card, actual_plan)
	if not bool(plan_val["ok"]):
		return plan_val

	var step_events: Array[Dictionary] = []
	var pay_sta: int = int(actual_plan["stamina"])
	var pay_psy: int = int(actual_plan["psy"])
	var pay_trust: int = int(actual_plan["trust"])

	_change_res_mutable(player, "stamina", -pay_sta, step_events)
	_change_res_mutable(player, "psy", -pay_psy, step_events)
	_change_res_mutable(player, "trust", -pay_trust, step_events)

	var st: Dictionary = _ensure_stats(s, player_id)
	st["staminaSpent"] = int(st["staminaSpent"]) + pay_sta
	if int(card.get("cost", 0)) >= 16 or (String(card.get("pack", "")) == "memory" and card.has("vp")):
		_record_moment(s, player_id, "memory", "打出【%s】" % String(card["name"]))

	var hand_arr: Array = player["hand"]
	var h_idx: int = hand_arr.find(card_id)
	if h_idx >= 0:
		hand_arr.remove_at(h_idx)

	var c_type: String = String(card.get("type", "green"))
	if c_type == "green":
		(player["inPlayGreens"] as Array).append(card_id)
	elif c_type == "blue":
		(player["inPlayBlues"] as Array).append(card_id)
		if bool(card.get("hasItemTokens", false)):
			var c_toks: Dictionary = player["cardTokens"]
			if not c_toks.has(card_id):
				c_toks[card_id] = 0
	else:
		(player["settledEvents"] as Array).append(card_id)

	step_events.append({
		"type": "card_played",
		"player_id": player_id,
		"card_id": card_id,
		"card_type": c_type
	})

	var pay_parts: PackedStringArray = PackedStringArray(["体力 %d" % pay_sta])
	if pay_psy > 0:
		pay_parts.append("异能 %d" % pay_psy)
	if pay_trust > 0:
		pay_parts.append("信任度 %d" % pay_trust)
	(s["logs"] as Array).append("%s 打出【%s】，支付 %s" % [String(player["name"]), String(card["name"]), " 与 ".join(pay_parts)])

	var chaos_before: int = int((s["tracks"] as Dictionary)["chaos"])
	if card.has("immediateEffect"):
		_apply_effect_mutable(s, player, card["immediateEffect"], String(card["name"]), card_id, "card", true, step_events)

	var did_adv_chaos: bool = int((s["tracks"] as Dictionary)["chaos"]) > chaos_before
	var c_tags: Array = card.get("tags", [])
	if c_tags.has("scheme") or did_adv_chaos:
		for entry in _get_player_passive_entries(player):
			var pas: Dictionary = entry["passive"]
			var hg: int = int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0))
			if hg > 0:
				_change_res_mutable(player, "hazard", hg, step_events)

	for entry in _get_player_passive_entries(player):
		var pas2: Dictionary = entry["passive"]
		var src_cid: String = String(entry["sourceCardId"])

		if pas2.has("onPlayTagTriggers"):
			for trig in pas2["onPlayTagTriggers"]:
				var inc_self: bool = bool(trig.get("includeSelf", false))
				if not inc_self and src_cid == card_id:
					continue
				var t_tags: Array = trig.get("tags", [])
				var hit_tag: bool = false
				for ct in c_tags:
					if t_tags.has(String(ct)):
						hit_tag = true
						break
				if not hit_tag:
					continue

				var trig_lbl: String = String(_cards_by_id[src_cid]["name"]) if (src_cid != "" and _cards_by_id.has(src_cid)) else String(card["name"])
				var tok_added_here: int = 0
				var auto_drew_here: int = 0

				if trig.has("reward"):
					var t_rew: Dictionary = trig["reward"]
					for rk2 in t_rew.keys():
						var rk2_s: String = String(rk2)
						var rv2: int = int(t_rew[rk2])
						if rk2_s == "sanity" or rk2_s == "bond":
							_change_vital_mutable(player, rk2_s, rv2, step_events)
						elif rk2_s == "drawCards":
							var dr_rw: Array[String] = _draw_cards_mutable(s, rv2, player_id, step_events)
							(player["hand"] as Array).append_array(dr_rw)
						else:
							_change_res_mutable(player, rk2_s, rv2, step_events)

				if int(trig.get("sanityGain", 0)) > 0:
					_change_vital_mutable(player, "sanity", int(trig["sanityGain"]), step_events)

				if int(trig.get("bondGain", 0)) > 0:
					_change_vital_mutable(player, "bond", int(trig["bondGain"]), step_events)

				if int(trig.get("drawCards", 0)) > 0:
					var dr_tr: Array[String] = _draw_cards_mutable(s, int(trig["drawCards"]), player_id, step_events)
					(player["hand"] as Array).append_array(dr_tr)

				if int(trig.get("drawThenDiscard", 0)) > 0:
					_enqueue_task(s, {
						"priority": PRIO_DRAW_THEN_DISCARD,
						"playerId": player_id,
						"kind": "draw_then_discard",
						"amount": int(trig["drawThenDiscard"]),
						"sourceLabel": trig_lbl
					})

				if trig.has("addSelfTokens") and src_cid != "":
					var tok_res2: Dictionary = _add_tokens_to_card_mutable(s, player, src_cid, int(trig["addSelfTokens"]), step_events)
					tok_added_here = int(tok_res2["tokens_added"])
					auto_drew_here = int(tok_res2["auto_drew"])

				if int(trig.get("autoChargeItemToken", 0)) > 0:
					_auto_charge_lowest_item_token_mutable(s, player, int(trig["autoChargeItemToken"]), step_events)

				if trig.has("chooseOne"):
					var c_opts: Array = trig["chooseOne"]
					if not c_opts.is_empty():
						_enqueue_task(s, {
							"priority": PRIO_CHOOSE_EFFECT,
							"playerId": player_id,
							"kind": "choose_effect",
							"options": c_opts.duplicate(true),
							"selfCardId": src_cid,
							"sourceLabel": trig_lbl
						})

				if src_cid != "":
					step_events.append({
						"type": "blue_passive_triggered",
						"player_id": player_id,
						"source_card_id": src_cid,
						"trigger_card_id": card_id,
						"tokens_added": tok_added_here,
						"auto_drew": auto_drew_here
					})

		if pas2.has("onPlayMinCostDraw") and typeof(pas2["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
			var mcd: Dictionary = pas2["onPlayMinCostDraw"]
			var inc_self_mc: bool = bool(mcd.get("includeSelf", false))
			if (inc_self_mc or src_cid != card_id) and int(card.get("cost", 0)) >= int(mcd.get("minBaseCost", 16)):
				var mc_draw: int = int(mcd.get("drawCards", 1))
				if mc_draw > 0:
					var dr_mc: Array[String] = _draw_cards_mutable(s, mc_draw, player_id, step_events)
					(player["hand"] as Array).append_array(dr_mc)
					if src_cid != "":
						step_events.append({
							"type": "blue_passive_triggered",
							"player_id": player_id,
							"source_card_id": src_cid,
							"trigger_card_id": card_id,
							"tokens_added": 0,
							"auto_drew": dr_mc.size()
						})
					var mc_lbl: String = String(_cards_by_id[src_cid]["name"]) if (src_cid != "" and _cards_by_id.has(src_cid)) else "被动"
					if not dr_mc.is_empty():
						(s["logs"] as Array).append("%s 打出高费牌触发【%s】，摸 %d 张牌" % [String(player["name"]), mc_lbl, dr_mc.size()])

	_drain_deferred_queue_mutable(s, step_events)

	var opt_target_node: String = String(payment_plan.get("target_node_id", ""))
	if opt_target_node != "" and s["pendingPrompt"] != null:
		var pr: Dictionary = s["pendingPrompt"]
		if String(pr.get("kind", "")) == "light_map_node" and (pr["valid_node_ids"] as Array).has(opt_target_node):
			s["pendingPrompt"] = null
			_light_specific_map_node_mutable(s, player, opt_target_node, step_events)
			_drain_deferred_queue_mutable(s, step_events)

	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func _check_role_action_usable(s: Dictionary, player: Dictionary, role_id: String) -> Dictionary:
	if int(player["sanity"]) <= 0:
		return {"ok": false, "reason": "理智归零处于疯狂状态，仅可执行标准行动"}
	var has_role: bool = false
	for r in _get_player_roles(player):
		if String(r["id"]) == role_id:
			has_role = true
			break
	if not has_role or not _roles_by_id.has(role_id):
		return {"ok": false, "reason": "未拥有该角色"}
	if (player["activatedRolesToday"] as Array).has(role_id):
		return {"ok": false, "reason": "该角色主动技能今日已使用"}

	var role_def: Dictionary = _roles_by_id[role_id]
	var act: Dictionary = role_def.get("activeAction", role_def.get("roleAction", {}))
	if act.is_empty():
		return {"ok": false, "reason": "该角色无主动技能"}
	if act.has("sanitySpend") and int(player["sanity"]) < int(act["sanitySpend"]):
		return {"ok": false, "reason": "理智不足以发动该技能"}
	if act.has("resourcesSpend"):
		var sp: Dictionary = act["resourcesSpend"]
		var p_res: Dictionary = player["resources"]
		for rk in sp.keys():
			if int(p_res.get(String(rk), 0)) < int(sp[rk]):
				return {"ok": false, "reason": "发动技能所需资源不足"}
	var deck_avail_cnt: int = maxi((s["drawPile"] as Array).size() + (s["discardPile"] as Array).size(), sim_blind_deck_avail)
	if int(act.get("lookTopPickOne", 0)) > 0 and deck_avail_cnt == 0:
		return {"ok": false, "reason": "牌堆与弃牌堆均已抽空"}
	return {"ok": true, "reason": ""}


func _check_blue_card_usable(s: Dictionary, player: Dictionary, card_id: String) -> Dictionary:
	if int(player["sanity"]) <= 0:
		return {"ok": false, "reason": "理智归零处于疯狂状态，仅可执行标准行动"}
	if not (player["inPlayBlues"] as Array).has(card_id) or not _cards_by_id.has(card_id):
		return {"ok": false, "reason": "该蓝牌不在场"}
	if (player["activatedBluesToday"] as Array).has(card_id):
		return {"ok": false, "reason": "该常驻蓝牌今日已激活过"}

	var card: Dictionary = _cards_by_id[card_id]
	var act: Dictionary = card.get("blueAction", {})
	if act.is_empty():
		return {"ok": false, "reason": "该蓝牌无主动激活效果"}
	if act.has("sanitySpend") and int(player["sanity"]) < int(act["sanitySpend"]):
		return {"ok": false, "reason": "理智不足以激活该蓝牌", "missing_res": "sanity", "missing_amt": int(act["sanitySpend"]) - int(player["sanity"])}
	if act.has("chooseOne"):
		var has_legal_choice: bool = false
		for co in act["chooseOne"]:
			var cod: Dictionary = co as Dictionary
			if _is_choose_branch_legal(s, player, cod, card_id):
				has_legal_choice = true
				break
		if not has_legal_choice:
			return {"ok": false, "reason": "当前条件不足以发动该蓝牌", "missing_res": "bond", "missing_amt": 1}
	if act.has("spendSelfTokens"):
		var cur_tok: int = int((player["cardTokens"] as Dictionary).get(card_id, 0))
		if cur_tok < int(act["spendSelfTokens"]):
			return {"ok": false, "reason": "牌面承载标记不足", "missing_res": "token", "missing_amt": int(act["spendSelfTokens"]) - cur_tok}
	if act.has("resourcesSpend"):
		var sp: Dictionary = act["resourcesSpend"]
		var p_res: Dictionary = player["resources"]
		for rk in sp.keys():
			if int(p_res.get(String(rk), 0)) < int(sp[rk]):
				return {"ok": false, "reason": "激活所需资源不足", "missing_res": String(rk), "missing_amt": int(sp[rk]) - int(p_res.get(String(rk), 0))}
	if act.has("burstResource"):
		var bs: Dictionary = act["burstResource"]
		var b_rk: String = String(bs["resource"])
		var cur_br: int = int((player["resources"] as Dictionary).get(b_rk, 0))
		if cur_br < int(bs["min"]):
			return {"ok": false, "reason": "爆发所需资源未达最低数量", "missing_res": b_rk, "missing_amt": int(bs["min"]) - cur_br}
	if act.has("addAnyItemTokens") and _get_chargeable_item_blue_ids(player).is_empty():
		return {"ok": false, "reason": "当前场上没有可承载标记的物品牌"}
	if int(act.get("lightMapNodes", 0)) > 0 or int(act.get("lightOuterMapNodes", 0)) > 0:
		var outer_only_b: bool = int(act.get("lightOuterMapNodes", 0)) > 0
		var valid_nodes_b: Array = _get_valid_next_map_nodes(s, player, int(act.get("sanitySpend", 0)), outer_only_b, int(act.get("advanceAuthority", 0)))
		var route_max_b: int = _get_route_max(s)
		if valid_nodes_b.is_empty() and int((s["tracks"] as Dictionary)["route"]) < route_max_b:
			return {"ok": false, "reason": "当前没有可负担理智代价点亮的相邻地图节点"}
	if act.keys().size() == 1 and act.has("scaledGain"):
		if _compute_scaled_gain_factor(s, player, act["scaledGain"]) <= 0:
			return {"ok": false, "reason": "当前计数条件为 0，激活无收益"}
	var deck_avail_cnt: int = maxi((s["drawPile"] as Array).size() + (s["discardPile"] as Array).size(), sim_blind_deck_avail)
	if int(act.get("lookTopPickOne", 0)) > 0 and deck_avail_cnt == 0:
		return {"ok": false, "reason": "牌堆与弃牌堆均已抽空"}
	return {"ok": true, "reason": ""}


func _check_token_redeem_usable(player: Dictionary, card_id: String) -> Dictionary:
	if int(player["sanity"]) <= 0:
		return {"ok": false, "reason": "理智归零处于疯狂状态，仅可执行标准行动"}
	if not (player["inPlayBlues"] as Array).has(card_id) or not _cards_by_id.has(card_id):
		return {"ok": false, "reason": "该蓝牌不在场"}
	var card: Dictionary = _cards_by_id[card_id]
	var tr: Dictionary = card.get("tokenRedeem", {})
	if tr.is_empty() or int(tr.get("minTokens", 0)) <= 0:
		return {"ok": false, "reason": "该蓝牌不支持标记兑现"}
	var cur: int = int((player["cardTokens"] as Dictionary).get(card_id, 0))
	if cur < int(tr["minTokens"]):
		return {"ok": false, "reason": "标记数量未达兑现门槛"}
	return {"ok": true, "reason": ""}


func get_activatable_skills(player_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return out

	var turn_ok: bool = String(state["phase"]) == "day_action" and state["pendingPrompt"] == null and get_active_player_id() == player_id and not bool(p["passedToday"])

	for r in _get_player_roles(p):
		var rid: String = String(r["id"])
		var act: Dictionary = r.get("activeAction", r.get("roleAction", {}))
		if not act.is_empty():
			var chk: Dictionary = _check_role_action_usable(state, p, rid)
			var ok_flag: bool = turn_ok and bool(chk["ok"])
			var r_reason: String = String(chk["reason"]) if not bool(chk["ok"]) else ("" if turn_ok else "当前未轮到该玩家行动")
			out.append({
				"kind": "role_action",
				"id": rid,
				"role_id": rid,
				"name": String(r["name"]),
				"used_today": (p["activatedRolesToday"] as Array).has(rid),
				"ok": ok_flag,
				"can_activate": ok_flag,
				"reason": r_reason,
				"effect": act
			})

	for cid in p["inPlayBlues"]:
		var cs: String = String(cid)
		if not _cards_by_id.has(cs):
			continue
		var card: Dictionary = _cards_by_id[cs]
		if card.has("blueAction") and typeof(card["blueAction"]) == TYPE_DICTIONARY and not (card["blueAction"] as Dictionary).is_empty():
			var chk_b: Dictionary = _check_blue_card_usable(state, p, cs)
			var ok_b: bool = turn_ok and bool(chk_b["ok"])
			var b_reason: String = String(chk_b["reason"]) if not bool(chk_b["ok"]) else ("" if turn_ok else "当前未轮到该玩家行动")
			out.append({
				"kind": "blue_action",
				"id": cs,
				"card_id": cs,
				"name": String(card["name"]),
				"tokens": int((p["cardTokens"] as Dictionary).get(cs, 0)),
				"token_name": String(card.get("tokenName", "标记")),
				"used_today": (p["activatedBluesToday"] as Array).has(cs),
				"ok": ok_b,
				"can_activate": ok_b,
				"reason": b_reason,
				"missing_res": String(chk_b.get("missing_res", "")),
				"missing_amt": int(chk_b.get("missing_amt", 0)),
				"effect": card["blueAction"]
			})
		if card.has("tokenRedeem") and typeof(card["tokenRedeem"]) == TYPE_DICTIONARY and not (card["tokenRedeem"] as Dictionary).is_empty():
			var chk_t: Dictionary = _check_token_redeem_usable(p, cs)
			var ok_t: bool = turn_ok and bool(chk_t["ok"])
			var t_reason: String = String(chk_t["reason"]) if not bool(chk_t["ok"]) else ("" if turn_ok else "当前未轮到该玩家行动")
			var can_daily_bonus: bool = _can_card_claim_daily_redeem_bonus_dict(p, cs)
			var daily_bonus_v: int = _get_player_daily_first_item_redeem_bonus(p) if can_daily_bonus else 0
			out.append({
				"kind": "token_redeem",
				"id": cs,
				"card_id": cs,
				"name": String(card["name"]),
				"tokens": int((p["cardTokens"] as Dictionary).get(cs, 0)),
				"stamina_per_token": _get_effective_stamina_per_token(p, card),
				"can_claim_daily_redeem_bonus": can_daily_bonus,
				"daily_redeem_bonus": daily_bonus_v,
				"token_name": String(card.get("tokenName", "标记")),
				"ok": ok_t,
				"can_activate": ok_t,
				"reason": t_reason
			})

	return out


func get_synergy_blue_card_ids_for_hand_card(player_id: String, card_id: String) -> Array[String]:
	var syn: Array[String] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty() or not _cards_by_id.has(card_id):
		return syn
	var card: Dictionary = _cards_by_id[card_id]
	var c_tags: Array = card.get("tags", [])
	var imm: Dictionary = card.get("immediateEffect", {})
	var adv_chaos: bool = int(imm.get("advanceChaos", 0)) > 0

	for raw_bid in p.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		if bid == "" or bid == card_id or not _cards_by_id.has(bid):
			continue
		var bdef: Dictionary = _cards_by_id[bid]
		var pas: Dictionary = bdef.get("passive", {})
		if pas.is_empty():
			continue
		var matched: bool = false
		if int(pas.get("globalCardDiscount", 0)) > 0:
			matched = true
		elif int(pas.get("psyRateBonus", 0)) > 0 and c_tags.has("psy"):
			matched = true
		elif int(pas.get("trustRateBonus", 0)) > 0 and c_tags.has("trust"):
			matched = true
		elif int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0)) > 0 and (c_tags.has("scheme") or adv_chaos):
			matched = true

		if not matched and pas.has("tagDiscounts") and typeof(pas["tagDiscounts"]) == TYPE_DICTIONARY:
			var td: Dictionary = pas["tagDiscounts"]
			for tk in td.keys():
				if int(td[tk]) > 0 and c_tags.has(String(tk)):
					matched = true
					break

		if not matched and pas.has("anyTagDiscounts") and typeof(pas["anyTagDiscounts"]) == TYPE_ARRAY:
			for item in pas["anyTagDiscounts"]:
				if typeof(item) == TYPE_DICTIONARY:
					var d_tags: Array = (item as Dictionary).get("tags", [])
					for dt in d_tags:
						if c_tags.has(String(dt)):
							matched = true
							break
				if matched:
					break

		if not matched and pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY:
			for trig in pas["onPlayTagTriggers"]:
				if typeof(trig) == TYPE_DICTIONARY:
					var t_tags: Array = (trig as Dictionary).get("tags", [])
					for tt in t_tags:
						if c_tags.has(String(tt)):
							matched = true
							break
				if matched:
					break

		if not matched and pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
			var mcd: Dictionary = pas["onPlayMinCostDraw"]
			if int(card.get("cost", 0)) >= int(mcd.get("minBaseCost", 16)):
				matched = true

		if not matched and pas.has("onAnyItemTokenGained"):
			if (_is_chargeable_item_token_card(card) and int(imm.get("addSelfTokens", 0)) > 0) or int(imm.get("addAnyItemTokens", 0)) > 0:
				matched = true

		if not matched and pas.has("onLightMapNode"):
			if int(imm.get("lightMapNodes", 0)) > 0 or int(imm.get("lightOuterMapNodes", 0)) > 0:
				matched = true

		if not matched and pas.has("onBuildAutonomySeat"):
			if imm.has("freeRelationCategory"):
				matched = true

		if not matched and pas.has("onPersonPanelContact"):
			if imm.has("freeRelationCategory") and String(imm["freeRelationCategory"]) != "place":
				matched = true

		if matched and not syn.has(bid):
			syn.append(bid)

	return syn


func activate_role_action(player_id: String, role_id: String = "") -> Dictionary:
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前无法发动角色技能"}
	if get_active_player_id() != player_id:
		return {"ok": false, "reason": "当前未轮到该玩家行动"}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	if bool(player["passedToday"]):
		return {"ok": false, "reason": "今日已结束行动"}

	var target_rid: String = role_id
	if target_rid == "":
		for r in _get_player_roles(player):
			var cand_rid: String = String(r["id"])
			if bool(_check_role_action_usable(s, player, cand_rid)["ok"]):
				target_rid = cand_rid
				break
		if target_rid == "" and not (player["roleIds"] as Array).is_empty():
			target_rid = String((player["roleIds"] as Array)[0])

	var chk: Dictionary = _check_role_action_usable(s, player, target_rid)
	if not bool(chk["ok"]):
		return chk

	var role_def: Dictionary = _roles_by_id[target_rid]
	var act: Dictionary = role_def.get("activeAction", role_def.get("roleAction", {}))
	var step_events: Array[Dictionary] = []

	(player["activatedRolesToday"] as Array).append(target_rid)
	(s["logs"] as Array).append("%s 发动角色技能【%s】" % [String(player["name"]), String(role_def["name"])])

	_apply_effect_mutable(s, player, act, String(role_def["name"]), "", "role", false, step_events)
	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func activate_blue_card(player_id: String, card_id: String) -> Dictionary:
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前无法激活常驻蓝牌"}
	if get_active_player_id() != player_id:
		return {"ok": false, "reason": "当前未轮到该玩家行动"}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	if bool(player["passedToday"]):
		return {"ok": false, "reason": "今日已结束行动"}

	var chk: Dictionary = _check_blue_card_usable(s, player, card_id)
	if not bool(chk["ok"]):
		return chk

	var card: Dictionary = _cards_by_id[card_id]
	var step_events: Array[Dictionary] = []
	(player["activatedBluesToday"] as Array).append(card_id)
	(s["logs"] as Array).append("%s 发动【%s】" % [String(player["name"]), String(card["name"])])

	_apply_effect_mutable(s, player, card["blueAction"], String(card["name"]), card_id, "card", false, step_events)
	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func redeem_item_tokens(player_id: String, card_id: String) -> Dictionary:
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前无法兑现物品标记"}
	if get_active_player_id() != player_id:
		return {"ok": false, "reason": "当前未轮到该玩家行动"}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	if bool(player["passedToday"]):
		return {"ok": false, "reason": "今日已结束行动"}

	var chk: Dictionary = _check_token_redeem_usable(player, card_id)
	if not bool(chk["ok"]):
		return chk

	var card: Dictionary = _cards_by_id[card_id]
	var c_toks: Dictionary = player["cardTokens"]
	var cur: int = int(c_toks.get(card_id, 0))
	var base_sta: int = cur * _get_effective_stamina_per_token(player, card)
	var wall_bonus: int = 0
	if _can_card_claim_daily_redeem_bonus_dict(player, card_id):
		wall_bonus = _get_player_daily_first_item_redeem_bonus(player)
		if not player.has("redeemedWallBonusCardsToday") or typeof(player["redeemedWallBonusCardsToday"]) != TYPE_ARRAY:
			player["redeemedWallBonusCardsToday"] = []
		(player["redeemedWallBonusCardsToday"] as Array).append(card_id)
	var sta_gain: int = base_sta + wall_bonus
	c_toks[card_id] = 0

	var step_events: Array[Dictionary] = []
	_change_res_mutable(player, "stamina", sta_gain, step_events)
	if wall_bonus > 0:
		for entry in _get_player_passive_entries(player):
			var pas_w: Dictionary = entry["passive"]
			var src_w: String = String(entry.get("sourceCardId", ""))
			if int(pas_w.get("dailyFirstItemRedeemBonus", 0)) > 0 and src_w != "":
				step_events.append({
					"type": "blue_passive_triggered",
					"player_id": player_id,
					"source_card_id": src_w,
					"trigger_card_id": card_id,
					"tokens_added": 0,
					"auto_drew": 0
				})
		(s["logs"] as Array).append("%s 移去【%s】上的 %d 枚标记，换取 %d 点体力（含今日首次兑现加成 %d 点）" % [String(player["name"]), String(card["name"]), cur, sta_gain, wall_bonus])
	else:
		(s["logs"] as Array).append("%s 移去【%s】上的 %d 枚标记，换取 %d 点体力" % [String(player["name"]), String(card["name"]), cur, sta_gain])

	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "redeemed": cur, "stamina_gain": sta_gain, "daily_bonus_applied": wall_bonus}


# ==================== 外围自主面板访问与常驻关系 ====================

func get_panel_action_info(player_id: String, panel_id: String) -> Dictionary:
	if not _panels_by_id.has(panel_id):
		return {"ok": false, "reason": "未知面板"}

	var pan_def: Dictionary = _panels_by_id[panel_id]
	var pan_st: Dictionary = (state["autonomyPanels"] as Dictionary).get(panel_id, {})
	var p: Dictionary = get_player(player_id)
	if p.is_empty() or pan_st.is_empty():
		return {"ok": false, "reason": "面板或玩家不存在"}

	var cat: String = String(pan_def.get("category", "person"))
	var seats: Array = pan_st["seats"]
	var max_seats: int = _get_panel_max_seats(pan_def)
	var own_seat_count: int = _count_pid_in_seats(seats, player_id)
	var allow_dup_seat: bool = _player_allows_duplicate_autonomy_seat(p)
	var max_own_seats: int = 2 if allow_dup_seat else 1
	var has_any_seat: bool = own_seat_count > 0
	var can_add_second_seat: bool = allow_dup_seat and own_seat_count == 1 and seats.size() < max_seats
	var has_seat: bool = has_any_seat and not can_add_second_seat
	var cur_idx: int = int(pan_st["cursorIndex"])
	var eff_cur: int = mini(6, cur_idx + _get_autonomy_cursor_bonus(p))
	var t_vals: Array = pan_def.get("trackValues", [0, 0, 0, 0, 0, 0, 0])
	var cur_rew_val: int = int(t_vals[eff_cur])
	var used_today: int = int(p["autonomyUsedToday"])
	var daily_limit: int = _get_player_autonomy_limit_dict(p)
	var visited_by: Variant = pan_st["visitedTodayBy"]

	var turn_ok: bool = String(state["phase"]) == "day_action" and state["pendingPrompt"] == null and get_active_player_id() == player_id and not bool(p["passedToday"])
	var opp_cost: int = int(_balance.get("talkOpportunityCost", 1)) if cat == "person" else int(_balance.get("placeVisitOpportunityCost", 1))
	var trust_cost: int = _get_talk_trust_cost(p)
	var stamina_cost: int = int(_balance.get("talkStaminaCost", 8))
	var p_res: Dictionary = p["resources"]

	var can_visit_opp: bool = false
	var can_visit_trust: bool = false
	var can_visit_stamina: bool = false
	var visit_reason: String = ""

	if not turn_ok:
		visit_reason = "当前未轮到该玩家行动"
	elif int(p["sanity"]) <= 0:
		visit_reason = "理智归零处于疯狂状态，仅可执行标准行动"
	elif used_today >= daily_limit:
		visit_reason = "今日自主行动次数已满"
	elif visited_by != null:
		visit_reason = "该目标今日已接触过"
	else:
		can_visit_opp = int(p_res["opp"]) >= opp_cost
		can_visit_stamina = int(p_res["stamina"]) >= stamina_cost
		if cat == "person" and has_any_seat:
			can_visit_trust = int(p_res["trust"]) >= trust_cost
		if not can_visit_opp and not can_visit_trust and not can_visit_stamina:
			visit_reason = "机会、信任度或体力不足" if cat == "person" else "机会或体力不足"

	var seat_cost_res: String = "trust" if cat == "person" else "clue"
	var seat_cost: int = _get_build_relation_trust_cost(p, pan_def) if cat == "person" else int(pan_def.get("relationCost", _balance.get("buyMapClueCost", 4)))
	var seat_sta_cost: int = _get_build_seat_stamina_cost(p, pan_def)
	var can_build_base: bool = false
	var can_build_primary: bool = false
	var can_build_stamina: bool = false
	var build_reason: String = ""

	if not turn_ok:
		build_reason = "当前未轮到该玩家行动"
	elif int(p["sanity"]) <= 0:
		build_reason = "理智归零处于疯狂状态，仅可执行标准行动"
	elif own_seat_count >= max_own_seats:
		build_reason = "已打好关系" if cat == "person" else "已熟悉环境"
	elif seats.size() >= max_seats:
		build_reason = "位置已满"
	else:
		can_build_base = true
		can_build_primary = int(p_res.get(seat_cost_res, 0)) >= seat_cost
		can_build_stamina = int(p_res["stamina"]) >= seat_sta_cost
		if not can_build_primary and not can_build_stamina:
			build_reason = "所需信任度或体力不足" if cat == "person" else "所需线索或体力不足"

	var can_build: bool = can_build_primary or can_build_stamina

	var res_labels: Dictionary = _labels.get("resources", {})
	var tag_labels: Dictionary = _labels.get("tags", {})
	var rew_type_str: String = String(pan_def.get("trackRewardType", "stamina"))
	var visit_rew_txt: String = ""
	match rew_type_str:
		"sanity": visit_rew_txt = "理智 +%d" % cur_rew_val
		"draw": visit_rew_txt = "摸 %d 张牌" % cur_rew_val
		"salvage": visit_rew_txt = "弃牌堆抽 %d 选 1" % cur_rew_val
		_: visit_rew_txt = "%s +%d" % [String(res_labels.get(rew_type_str, rew_type_str)), cur_rew_val]
	if has_any_seat:
		visit_rew_txt += " · 含打好关系奖励" if cat == "person" else " · 含熟悉环境奖励"

	var rel_rew_d: Dictionary = pan_def.get("relationReward", {})
	var seat_rew_txt: String = ""
	if rel_rew_d.has("grantTag"):
		var gt: String = String(rel_rew_d["grantTag"])
		seat_rew_txt = "永久获得 1 个%s标志" % String(tag_labels.get(gt, gt))
	elif rel_rew_d.has("effect"):
		var r_ef: Dictionary = rel_rew_d["effect"]
		if r_ef.has("advanceAuthority"):
			seat_rew_txt = "推进 %d 格权限并提升实验价值" % int(r_ef["advanceAuthority"])
		else:
			seat_rew_txt = _format_effect_option_label(r_ef)

	var seat_btn_lbl: String = ("花 %d 信任度打好关系" % seat_cost) if cat == "person" else ("花 %d 线索购买地图" % seat_cost)
	var seat_sta_btn_lbl: String = ("花 %d 体力打好关系" % seat_sta_cost) if cat == "person" else ("花 %d 体力购买地图" % seat_sta_cost)
	if own_seat_count >= max_own_seats:
		seat_btn_lbl = "已打好关系" if cat == "person" else "已熟悉环境"
		seat_sta_btn_lbl = seat_btn_lbl
	elif seats.size() >= max_seats:
		seat_btn_lbl = "位置已满"
		seat_sta_btn_lbl = "位置已满"

	return {
		"ok": true,
		"panel_id": panel_id,
		"name": String(pan_def["name"]),
		"category": cat,
		"max_seats": max_seats,
		"seats": seats.duplicate(),
		"has_seat": has_seat,
		"has_any_seat": has_any_seat,
		"own_seat_count": own_seat_count,
		"max_own_seats": max_own_seats,
		"cursor_index": cur_idx,
		"effective_cursor": eff_cur,
		"track_values": t_vals.duplicate(),
		"current_reward_value": cur_rew_val,
		"track_reward_type": rew_type_str,
		"visit_reward_text": visit_rew_txt,
		"visited_today_by": visited_by,
		"autonomy_used_today": used_today,
		"autonomy_daily_limit": daily_limit,
		"opp_cost": opp_cost,
		"trust_cost": trust_cost,
		"visit_trust_cost": trust_cost,
		"visit_stamina_cost": stamina_cost,
		"can_visit_opp": can_visit_opp,
		"can_visit_trust": can_visit_trust,
		"can_visit_stamina": can_visit_stamina,
		"can_visit": can_visit_opp or can_visit_trust or can_visit_stamina,
		"visit_reason": visit_reason,
		"seat_cost_res": seat_cost_res,
		"seat_cost": seat_cost,
		"seat_stamina_cost": seat_sta_cost,
		"seat_reward_text": seat_rew_txt,
		"seat_button_label": seat_btn_lbl,
		"seat_stamina_button_label": seat_sta_btn_lbl,
		"can_build_seat_base": can_build_base,
		"can_build_seat_primary": can_build_primary,
		"can_build_seat_stamina": can_build_stamina,
		"can_build_seat": can_build,
		"build_reason": build_reason
	}


func visit_autonomy_panel(player_id: String, panel_id: String, pay_mode: String = "auto") -> Dictionary:
	var info: Dictionary = get_panel_action_info(player_id, panel_id)
	if not bool(info.get("ok", false)):
		return {"ok": false, "reason": String(info.get("reason", "当前无法前往"))}
	if not bool(info["can_visit"]):
		return {"ok": false, "reason": String(info["visit_reason"])}

	var use_mode: String = "opp"
	if pay_mode == "trust":
		if not bool(info["can_visit_trust"]):
			return {"ok": false, "reason": "尚未打好关系或信任度不足"}
		use_mode = "trust"
	elif pay_mode == "stamina":
		if not bool(info.get("can_visit_stamina", false)):
			return {"ok": false, "reason": "当前体力不足"}
		use_mode = "stamina"
	elif pay_mode == "opp":
		if not bool(info["can_visit_opp"]):
			return {"ok": false, "reason": "当前机会不足"}
		use_mode = "opp"
	else:
		if bool(info["can_visit_opp"]):
			use_mode = "opp"
		elif bool(info["can_visit_trust"]):
			use_mode = "trust"
		elif bool(info.get("can_visit_stamina", false)):
			use_mode = "stamina"
		else:
			return {"ok": false, "reason": String(info["visit_reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var pan_def: Dictionary = _panels_by_id[panel_id]
	var pan_st: Dictionary = (s["autonomyPanels"] as Dictionary)[panel_id]
	var step_events: Array[Dictionary] = []

	if String(pan_def.get("category", "")) == "person":
		if use_mode == "trust":
			var t_cost: int = _get_talk_trust_cost(player)
			_change_res_mutable(player, "trust", -t_cost, step_events)
			for entry in _get_player_passive_entries(player):
				var pas: Dictionary = entry["passive"]
				if pas.has("onTrustTalkReward"):
					var t_rew: Dictionary = pas["onTrustTalkReward"]
					for rk in t_rew.keys():
						_change_res_mutable(player, String(rk), int(t_rew[rk]), step_events)
		elif use_mode == "stamina":
			var sta_cost: int = int(_balance.get("talkStaminaCost", 8))
			_change_res_mutable(player, "stamina", -sta_cost, step_events)
			var st_spend: Dictionary = _ensure_stats(s, player_id)
			st_spend["staminaSpent"] = int(st_spend["staminaSpent"]) + sta_cost
		else:
			_change_res_mutable(player, "opp", -int(_balance.get("talkOpportunityCost", 1)), step_events)
	else:
		if use_mode == "stamina":
			var sta_cost_pl: int = int(_balance.get("talkStaminaCost", 8))
			_change_res_mutable(player, "stamina", -sta_cost_pl, step_events)
			var st_spend_pl: Dictionary = _ensure_stats(s, player_id)
			st_spend_pl["staminaSpent"] = int(st_spend_pl["staminaSpent"]) + sta_cost_pl
		else:
			_change_res_mutable(player, "opp", -int(_balance.get("placeVisitOpportunityCost", 1)), step_events)

	player["autonomyUsedToday"] = int(player["autonomyUsedToday"]) + 1
	var st: Dictionary = _ensure_stats(s, player_id)
	st["autonomyVisits"] = int(st["autonomyVisits"]) + 1
	pan_st["visitedTodayBy"] = player_id

	step_events.append({
		"type": "panel_visited",
		"player_id": player_id,
		"panel_id": panel_id
	})

	var eff_cur: int = mini(6, int(pan_st["cursorIndex"]) + _get_autonomy_cursor_bonus(player))
	var t_vals: Array = pan_def["trackValues"]
	var track_val: int = int(t_vals[eff_cur])
	var rew_type: String = String(pan_def["trackRewardType"])
	(s["logs"] as Array).append("%s：%s" % [String(player["name"]), String(pan_def.get("visitQuote", ""))])

	if track_val > 0:
		if rew_type == "sanity":
			_apply_effect_mutable(s, player, {"sanityGain": track_val}, String(pan_def["name"]), "", "board", false, step_events)
		elif rew_type == "draw":
			_apply_effect_mutable(s, player, {"drawCards": track_val}, String(pan_def["name"]), "", "board", false, step_events)
		elif rew_type == "salvage":
			_apply_effect_mutable(s, player, {"salvageFromDiscard": track_val}, String(pan_def["name"]), "", "board", false, step_events)
		else:
			_apply_effect_mutable(s, player, {"resourcesGain": {rew_type: track_val}}, String(pan_def["name"]), "", "board", false, step_events)

	for seat_pid in pan_st["seats"]:
		var sp_idx: int = _find_player_index(s, String(seat_pid))
		if sp_idx >= 0:
			var seat_p: Dictionary = (s["players"] as Array)[sp_idx]
			_apply_effect_mutable(s, seat_p, pan_def.get("residentBonus", {}), "%s常驻收获" % String(pan_def["name"]), "", "board", false, step_events)

	for cid in player["inPlayBlues"]:
		var cs: String = String(cid)
		if _cards_by_id.has(cs):
			var c_pas: Dictionary = _cards_by_id[cs].get("passive", {})
			if c_pas.has("addSelfTokenOnVisitPanels"):
				var vt: Dictionary = c_pas["addSelfTokenOnVisitPanels"]
				if (vt.get("panelIds", []) as Array).has(panel_id):
					_add_tokens_to_card_mutable(s, player, cs, int(vt.get("amount", 1)), step_events)

	if String(pan_def.get("category", "")) == "person":
		_trigger_panel_passive_hook_mutable(s, player, "onPersonPanelTalk", panel_id, step_events)
		_trigger_panel_passive_hook_mutable(s, player, "onPersonPanelContact", panel_id, step_events)

	_enqueue_task(s, {
		"priority": PRIO_RESET_PANEL_CURSOR,
		"playerId": player_id,
		"kind": "reset_panel_cursor",
		"panelId": panel_id,
		"sourceLabel": String(pan_def["name"])
	})

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func build_panel_seat(player_id: String, panel_id: String, pay_mode: String = "auto") -> Dictionary:
	var info: Dictionary = get_panel_action_info(player_id, panel_id)
	if not bool(info.get("ok", false)):
		return {"ok": false, "reason": String(info.get("reason", "当前无法前往"))}
	if not bool(info["can_build_seat"]):
		return {"ok": false, "reason": String(info["build_reason"])}

	var use_stamina: bool = false
	if pay_mode == "stamina":
		if not bool(info.get("can_build_seat_stamina", false)):
			return {"ok": false, "reason": "当前体力不足"}
		use_stamina = true
	elif pay_mode == "primary" or pay_mode == "trust" or pay_mode == "clue":
		if not bool(info.get("can_build_seat_primary", false)):
			var cat_chk: String = String(info.get("category", "person"))
			return {"ok": false, "reason": "所需信任度不足" if cat_chk == "person" else "所需线索不足"}
		use_stamina = false
	else:
		use_stamina = not bool(info.get("can_build_seat_primary", false))

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var pan_def: Dictionary = _panels_by_id[panel_id]
	var pan_st: Dictionary = (s["autonomyPanels"] as Dictionary)[panel_id]
	var step_events: Array[Dictionary] = []

	var cat: String = String(pan_def.get("category", "person"))
	if use_stamina:
		var seat_sta_cost: int = _get_build_seat_stamina_cost(player, pan_def)
		_change_res_mutable(player, "stamina", -seat_sta_cost, step_events)
		var st_s: Dictionary = _ensure_stats(s, player_id)
		st_s["staminaSpent"] = int(st_s["staminaSpent"]) + seat_sta_cost
		if cat == "person":
			(s["logs"] as Array).append("%s 花 %d 点体力与【%s】打好关系" % [String(player["name"]), seat_sta_cost, String(pan_def["name"])])
		else:
			(s["logs"] as Array).append("%s 花 %d 点体力购买【%s】地图熟悉环境" % [String(player["name"]), seat_sta_cost, String(pan_def["name"])])
	elif cat == "person":
		var rel_cost: int = _get_build_relation_trust_cost(player, pan_def)
		_change_res_mutable(player, "trust", -rel_cost, step_events)
		(s["logs"] as Array).append("%s 与【%s】打好关系" % [String(player["name"]), String(pan_def["name"])])
	else:
		var place_cost: int = int(pan_def.get("relationCost", _balance.get("buyMapClueCost", 4)))
		_change_res_mutable(player, "clue", -place_cost, step_events)
		(s["logs"] as Array).append("%s 购买【%s】地图熟悉环境" % [String(player["name"]), String(pan_def["name"])])

	var seats: Array = pan_st["seats"]
	seats.append(player_id)
	step_events.append({
		"type": "seat_built",
		"player_id": player_id,
		"panel_id": panel_id
	})

	var st: Dictionary = _ensure_stats(s, player_id)
	st["relationsBuilt"] = int(st["relationsBuilt"]) + 1
	var m_txt: String = "与%s打好关系" % String(pan_def["name"]) if cat == "person" else "购买%s地图" % String(pan_def["name"])
	_record_moment(s, player_id, "relation", m_txt)

	if int(pan_st["cursorIndex"]) < seats.size():
		pan_st["cursorIndex"] = seats.size()

	var rel_rew: Dictionary = pan_def.get("relationReward", {})
	if rel_rew.has("grantTag"):
		_grant_bonus_tag_mutable(s, player, String(rel_rew["grantTag"]), step_events)
	if rel_rew.has("effect"):
		_apply_effect_mutable(s, player, rel_rew["effect"], String(pan_def["name"]), "", "board", false, step_events)

	_trigger_panel_passive_hook_mutable(s, player, "onBuildAutonomySeat", panel_id, step_events)
	if cat == "person":
		_trigger_panel_passive_hook_mutable(s, player, "onPersonPanelContact", panel_id, step_events)

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 线索探路、隐患推混乱、标准行动 ====================

func can_advance_route_with_clues(player_id: String) -> Dictionary:
	var cost: int = int(_balance.get("advanceRouteClueCost", 4))
	var valid_ids: Array[String] = get_legal_map_nodes(player_id, false)
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return {"ok": false, "reason": "未找到对应玩家", "clue_cost": cost, "valid_node_ids": valid_ids}
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前不在日间行动阶段", "clue_cost": cost, "valid_node_ids": valid_ids}
	if get_active_player_id() != player_id or bool(p["passedToday"]):
		return {"ok": false, "reason": "当前未轮到该玩家行动", "clue_cost": cost, "valid_node_ids": valid_ids}
	if int(p["sanity"]) <= 0:
		return {"ok": false, "reason": "理智归零处于疯狂状态，仅可执行标准行动", "clue_cost": cost, "valid_node_ids": valid_ids}
	if int((p["resources"] as Dictionary)["clue"]) < cost:
		return {"ok": false, "reason": "需要至少 %d 点线索" % cost, "clue_cost": cost, "valid_node_ids": valid_ids}
	if valid_ids.is_empty():
		return {"ok": false, "reason": "当前没有可点亮的相邻地图节点", "clue_cost": cost, "valid_node_ids": valid_ids}
	return {"ok": true, "reason": "", "clue_cost": cost, "valid_node_ids": valid_ids}


func advance_route_with_clues(player_id: String, target_node_id: String = "") -> Dictionary:
	var chk: Dictionary = can_advance_route_with_clues(player_id)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": String(chk["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var step_events: Array[Dictionary] = []
	var cost: int = int(_balance.get("advanceRouteClueCost", 4))

	_change_res_mutable(player, "clue", -cost, step_events)
	var valid_ids: Array = chk["valid_node_ids"]
	if target_node_id != "" and valid_ids.has(target_node_id):
		_light_specific_map_node_mutable(s, player, target_node_id, step_events)
	else:
		_enqueue_task(s, {
			"priority": PRIO_LIGHT_MAP_NODE,
			"playerId": player_id,
			"kind": "light_map_node",
			"sourceLabel": "线索探路"
		})

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func can_advance_chaos_with_hazards(player_id: String) -> Dictionary:
	var cost: int = int(_balance.get("advanceChaosHazardCost", 4))
	var cur_chaos: int = int((state["tracks"] as Dictionary)["chaos"])
	var chaos_max: int = _get_chaos_max(state)
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return {"ok": false, "reason": "未找到对应玩家", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前不在日间行动阶段", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	if get_active_player_id() != player_id or bool(p["passedToday"]):
		return {"ok": false, "reason": "当前未轮到该玩家行动", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	if int(p["sanity"]) <= 0:
		return {"ok": false, "reason": "理智归零处于疯狂状态，仅可执行标准行动", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	if cur_chaos >= chaos_max:
		return {"ok": false, "reason": "全局混乱进度已满", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	if int((p["resources"] as Dictionary)["hazard"]) < cost:
		return {"ok": false, "reason": "需要至少 %d 点隐患" % cost, "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}
	return {"ok": true, "reason": "", "hazard_cost": cost, "current_chaos": cur_chaos, "chaos_max": chaos_max}


func advance_chaos_with_hazards(player_id: String) -> Dictionary:
	var chk: Dictionary = can_advance_chaos_with_hazards(player_id)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": String(chk["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var step_events: Array[Dictionary] = []
	var cost: int = int(_balance.get("advanceChaosHazardCost", 4))

	_change_res_mutable(player, "hazard", -cost, step_events)
	_advance_chaos_mutable(s, player, 1, false, step_events)

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 院外世界坐标探明（对标《殖民火星》盘外太空城） ====================

func _sample_outside_nodes_for_seed(seed_val: int) -> Array[String]:
	var pool_a: Array[String] = []
	var pool_b: Array[String] = []
	for raw_nd in _outside_nodes_list:
		if typeof(raw_nd) != TYPE_DICTIONARY:
			continue
		var nd: Dictionary = raw_nd
		var oid: String = String(nd.get("id", ""))
		if oid.is_empty():
			continue
		if String(nd.get("group", "A")) == "B":
			pool_b.append(oid)
		else:
			pool_a.append(oid)

	var sub_seed: int = (seed_val ^ 0x5A3C9E71) & 0xffffffff
	if sub_seed == 0:
		sub_seed = 0x5A3C9E71
	var out_rng := SeededRng.new(sub_seed)
	var shuf_a: Array = out_rng.shuffle(pool_a)
	var shuf_b: Array = out_rng.shuffle(pool_b)

	var picked_a: Array[String] = []
	var picked_b: Array[String] = []
	for i in range(mini(2, shuf_a.size())):
		picked_a.append(String(shuf_a[i]))
	for j in range(mini(2, shuf_b.size())):
		picked_b.append(String(shuf_b[j]))

	# 四角槽位顺序：[0: NW 左上 = A0, 1: SW 左下 = B0, 2: NE 右上 = A1, 3: SE 右下 = B1]
	var ordered: Array[String] = []
	if picked_a.size() >= 1:
		ordered.append(picked_a[0])
	if picked_b.size() >= 1:
		ordered.append(picked_b[0])
	if picked_a.size() >= 2:
		ordered.append(picked_a[1])
	if picked_b.size() >= 2:
		ordered.append(picked_b[1])
	return ordered


func get_active_outside_node_ids() -> Array[String]:
	var out: Array[String] = []
	for raw_id in state.get("activeOutsideNodeIds", []):
		var oid: String = String(raw_id)
		if not oid.is_empty() and _outside_nodes_by_id.has(oid):
			out.append(oid)
	return out


func is_outside_node_id(node_id: String) -> bool:
	return _outside_nodes_by_id.has(node_id)


func get_outside_node_def(node_id: String) -> Dictionary:
	return _outside_nodes_by_id.get(node_id, {})


func can_explore_outside_node(player_id: String, node_id: String) -> Dictionary:
	if not _outside_nodes_by_id.has(node_id):
		return {"ok": false, "reason": "未知的院外坐标", "id": node_id}
	var nd: Dictionary = _outside_nodes_by_id[node_id]
	var active_ids: Array = state.get("activeOutsideNodeIds", [])
	var is_active: bool = active_ids.has(node_id)
	var out_owners: Dictionary = state.get("outsideNodeOwners", {})
	var owner_id: String = String(out_owners.get(node_id, ""))
	var req_tag: String = String(nd.get("reqTag", "outside"))
	var req_cnt: int = int(nd.get("reqCount", 3))
	var clue_cost: int = int(nd.get("clueCost", 6))
	var vp_val: int = int(nd.get("vp", 2))
	var rw_dict: Dictionary = (nd.get("reward", {}) as Dictionary).duplicate(true)

	var p: Dictionary = get_player(player_id)
	var cur_tags: int = int(_count_player_in_play_tags(p).get(req_tag, 0)) if not p.is_empty() else 0
	var cur_clues: int = int((p.get("resources", {}) as Dictionary).get("clue", 0)) if not p.is_empty() else 0
	var tag_met: bool = cur_tags >= req_cnt
	var clue_met: bool = cur_clues >= clue_cost

	var info := {
		"ok": false,
		"can_explore": false,
		"reason": "",
		"id": node_id,
		"name": String(nd.get("name", node_id)),
		"group": String(nd.get("group", "A")),
		"req_tag": req_tag,
		"req_count": req_cnt,
		"current_tag_count": cur_tags,
		"tag_met": tag_met,
		"clue_cost": clue_cost,
		"current_clues": cur_clues,
		"clue_met": clue_met,
		"vp": vp_val,
		"reward": rw_dict,
		"owner_id": owner_id,
		"is_active": is_active,
		"motif": String(nd.get("motif", "")),
		"accent_color": String(nd.get("accentColor", "#58B2B8")),
		"lore_text": String(nd.get("loreText", ""))
	}

	if not is_active:
		info["reason"] = "该院外坐标未在本局登场"
		return info
	if not owner_id.is_empty():
		info["reason"] = "该院外坐标已被探明"
		return info
	if p.is_empty():
		info["reason"] = "未找到对应玩家"
		return info
	if String(state.get("phase", "")) != "day_action" or state.get("pendingPrompt", null) != null:
		info["reason"] = "当前不在日间行动阶段"
		return info
	if get_active_player_id() != player_id or bool(p.get("passedToday", false)):
		info["reason"] = "当前未轮到该玩家行动"
		return info
	if int(p.get("sanity", 0)) <= 0:
		info["reason"] = "理智归零处于疯狂状态，仅可执行标准行动"
		return info
	if not tag_met:
		var t_lbl: String = String((_labels.get("tags", {}) as Dictionary).get(req_tag, req_tag))
		info["reason"] = "需要至少 %d 个%s标志（当前 %d 个）" % [req_cnt, t_lbl, cur_tags]
		return info
	if not clue_met:
		info["reason"] = "需要至少 %d 点线索" % clue_cost
		return info

	info["ok"] = true
	info["can_explore"] = true
	return info


func get_outside_nodes_status(player_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var active_ids: Array[String] = get_active_outside_node_ids()
	for idx in range(active_ids.size()):
		var oid: String = active_ids[idx]
		var st_item: Dictionary = can_explore_outside_node(player_id, oid)
		st_item["slot_index"] = idx
		result.append(st_item)
	return result


func can_explore_any_outside_node(player_id: String) -> Dictionary:
	var valid_ids: Array[String] = []
	var first_reason: String = "当前没有可探明的院外坐标"
	for item in get_outside_nodes_status(player_id):
		if bool(item.get("ok", false)):
			valid_ids.append(String(item["id"]))
		elif String(item.get("owner_id", "")).is_empty() and first_reason == "当前没有可探明的院外坐标":
			first_reason = String(item.get("reason", first_reason))
	return {
		"ok": not valid_ids.is_empty(),
		"reason": "" if not valid_ids.is_empty() else first_reason,
		"valid_node_ids": valid_ids
	}


func explore_outside_node(player_id: String, node_id: String) -> Dictionary:
	var chk: Dictionary = can_explore_outside_node(player_id, node_id)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "reason": String(chk.get("reason", "无法探明该院外坐标"))}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var step_events: Array[Dictionary] = []

	var nd: Dictionary = _outside_nodes_by_id[node_id]
	var clue_cost: int = int(nd.get("clueCost", 6))
	var vp_val: int = int(nd.get("vp", 2))
	var node_name: String = String(nd.get("name", node_id))

	_change_res_mutable(player, "clue", -clue_cost, step_events)
	(s["outsideNodeOwners"] as Dictionary)[node_id] = player_id
	step_events.append({
		"type": "outside_lit",
		"player_id": player_id,
		"node_id": node_id,
		"vp": vp_val
	})

	var st: Dictionary = _ensure_stats(s, player_id)
	st["outsideExplored"] = int(st.get("outsideExplored", 0)) + 1
	_record_moment(s, player_id, "outside", "探明院外坐标 · %s" % node_name)
	(s["logs"] as Array).append("%s 消耗 %d 点线索探明院外坐标【%s】（因果力 +%d）" % [String(player["name"]), clue_cost, node_name, vp_val])

	var rw: Dictionary = nd.get("reward", {})
	if not rw.is_empty():
		_apply_effect_mutable(s, player, rw, node_name, "", "outside", false, step_events)

	_trigger_on_light_map_node_passives_mutable(s, player, true, 0, node_id, step_events)

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {
		"ok": true,
		"node_id": node_id,
		"vp": vp_val,
		"clue_cost": clue_cost,
		"phase": String(state["phase"]),
		"active_player_id": get_active_player_id()
	}


func get_standard_actions_status(player_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return out

	var sa: Dictionary = _balance.get("standardActions", {})
	var tracks: Dictionary = state["tracks"]
	var turn_ok: bool = String(state["phase"]) == "day_action" and state["pendingPrompt"] == null and get_active_player_id() == player_id and not bool(p["passedToday"])
	var p_sta: int = int((p["resources"] as Dictionary)["stamina"])

	var disc_gain_v: int = _get_discard_card_stamina_gain(p)
	var r_max_sa: int = _get_route_max(state)
	var a_max_sa: int = _get_authority_max(state)
	var c_max_sa: int = _get_chaos_max(state)
	var all_tracks_full: bool = (
		int(tracks["route"]) >= r_max_sa
		and int(tracks["authority"]) >= a_max_sa
		and int(tracks["chaos"]) >= c_max_sa
	)
	var defs: Array[Dictionary] = [
		{"key": "discard_card", "name": "舍弃", "icon": "stamina", "base": 0, "summary": "舍弃 1 张手牌换取 %d 点体力" % disc_gain_v, "gain_per_card": disc_gain_v},
		{"key": "meditate", "name": "冥想", "icon": "sanity", "base": int(sa.get("meditateStaminaCost", 10)), "summary": "恢复 %d 点理智" % int(sa.get("meditateSanityGain", 15))},
		{"key": "cuddle", "name": "贴贴", "icon": "bond", "base": int(sa.get("cuddleStaminaCost", 10)), "summary": "提升 %d 点羁绊" % int(sa.get("cuddleBondGain", 15))},
		{"key": "act_cute", "name": "卖萌", "icon": "opp", "base": int(sa.get("actCuteStaminaCost", 12)), "summary": "提升 %d 点自由属性" % int(sa.get("actCuteFreedomGain", 1))},
		{"key": "sabotage", "name": "蓄意破坏", "icon": "chaos", "base": int(sa.get("sabotageStaminaCost", 14)), "summary": "推进 1 格混乱并提升 1 点实验价值"},
		{"key": "cooperate_exp", "name": "配合实验", "icon": "authority", "base": int(sa.get("cooperateStaminaCost", 16)), "summary": "推进 1 格权限并提升 1 点实验价值"},
		{"key": "scout_route", "name": "侦查路线", "icon": "route", "base": int(sa.get("scoutRouteStaminaCost", 18)), "summary": "点亮 1 个相邻地图节点推进路线"}
	]

	for d in defs:
		var a_key: String = String(d["key"])
		var cost: int = _get_standard_action_cost(p, a_key)
		var base_c: int = int(d["base"])
		var ok_flag: bool = true
		var reason: String = ""

		if not turn_ok:
			ok_flag = false
			reason = "当前未轮到该玩家行动"
		elif a_key == "discard_card":
			if (p["hand"] as Array).is_empty():
				ok_flag = false
				reason = "当前没有可弃置的手牌"
		elif a_key == "cuddle":
			if not all_tracks_full:
				ok_flag = false
				reason = "需先推满三根越狱进度条逃出医院"
			elif int(p["bond"]) >= int(_balance.get("maxBond", 100)):
				ok_flag = false
				reason = "当前羁绊已满"
			elif p_sta < cost:
				ok_flag = false
				reason = "需要 %d 点体力" % cost
		else:
			if p_sta < cost:
				ok_flag = false
				reason = "需要 %d 点体力" % cost
			elif a_key == "meditate" and int(p["sanity"]) >= int(_balance.get("maxSanity", 100)):
				ok_flag = false
				reason = "当前理智已满"
			elif a_key == "cooperate_exp" and int(tracks["authority"]) >= a_max_sa:
				ok_flag = false
				reason = "全局权限进度已满"
			elif a_key == "scout_route" and _get_valid_next_map_nodes(state, p).is_empty():
				ok_flag = false
				reason = "当前没有可点亮的相邻地图节点"
			elif a_key == "sabotage" and int(tracks["chaos"]) >= c_max_sa:
				ok_flag = false
				reason = "全局混乱进度已满"

		out.append({
			"key": a_key,
			"action_key": a_key,
			"name": String(d["name"]),
			"icon": String(d["icon"]),
			"summary": String(d["summary"]),
			"effect_label": String(d["summary"]),
			"base_cost": base_c,
			"stamina_cost": cost,
			"cost": cost,
			"gain_per_card": int(d.get("gain_per_card", 0)),
			"unlocked": all_tracks_full if a_key == "cuddle" else true,
			"ok": ok_flag,
			"can_perform": ok_flag,
			"reason": reason
		})

	return out


func perform_batch_discard_cards(player_id: String, card_ids: Array) -> Dictionary:
	if card_ids.is_empty():
		return {"ok": false, "reason": "未选择要舍弃的手牌"}
	var statuses: Array[Dictionary] = get_standard_actions_status(player_id)
	var can_disc: bool = false
	var fail_reason: String = "当前无法舍弃手牌"
	for st_item in statuses:
		if String(st_item["key"]) == "discard_card":
			can_disc = bool(st_item["ok"])
			fail_reason = String(st_item["reason"])
			break
	if not can_disc:
		return {"ok": false, "reason": fail_reason}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var hand_arr: Array = player["hand"]
	var gain_per: int = _get_discard_card_stamina_gain(player)
	var step_events: Array[Dictionary] = []
	var discarded_cnt: int = 0

	for raw_cid in card_ids:
		var cid: String = String(raw_cid)
		var h_idx: int = hand_arr.find(cid)
		if h_idx >= 0:
			hand_arr.remove_at(h_idx)
			(s["discardPile"] as Array).append(cid)
			discarded_cnt += 1

	if discarded_cnt <= 0:
		return {"ok": false, "reason": "所选手牌不在手中"}

	var total_gain: int = discarded_cnt * gain_per
	_change_res_mutable(player, "stamina", total_gain, step_events)
	(s["logs"] as Array).append("%s 执行标准行动【舍弃】弃置 %d 张手牌，换取 %d 点体力" % [String(player["name"]), discarded_cnt, total_gain])

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "discarded": discarded_cnt, "stamina_gained": total_gain, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func perform_standard_action(player_id: String, action_key: String, discard_card_id: String = "") -> Dictionary:
	var norm_key: String = action_key
	match norm_key:
		"scout": norm_key = "scout_route"
		"cute": norm_key = "act_cute"
		"cooperate": norm_key = "cooperate_exp"
		"discard": norm_key = "discard_card"
	action_key = norm_key

	var statuses: Array[Dictionary] = get_standard_actions_status(player_id)
	var target_st: Dictionary = {}
	for st_item in statuses:
		if String(st_item["key"]) == action_key:
			target_st = st_item
			break
	if target_st.is_empty():
		return {"ok": false, "reason": "未知的标准行动类型"}
	if not bool(target_st["ok"]):
		return {"ok": false, "reason": String(target_st["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var sa: Dictionary = _balance.get("standardActions", {})
	var cost: int = _get_standard_action_cost(player, action_key)
	var step_events: Array[Dictionary] = []

	if action_key == "discard_card":
		var gain_sta: int = _get_discard_card_stamina_gain(player)
		var hand_arr: Array = player["hand"]
		if discard_card_id != "" and hand_arr.has(discard_card_id):
			var h_idx: int = hand_arr.find(discard_card_id)
			hand_arr.remove_at(h_idx)
			(s["discardPile"] as Array).append(discard_card_id)
			_change_res_mutable(player, "stamina", gain_sta, step_events)
			(s["logs"] as Array).append("%s 执行标准行动【舍弃】弃置 1 张手牌，换取 %d 点体力" % [String(player["name"]), gain_sta])
		else:
			_change_res_mutable(player, "stamina", gain_sta, step_events)
			s["pendingPrompt"] = {
				"kind": "discard_hand",
				"player_id": player_id,
				"playerId": player_id,
				"count": 1,
				"newly_drawn_ids": [],
				"newlyDrawnIds": [],
				"source_label": "标准行动 · 舍弃",
				"sourceLabel": "标准行动 · 舍弃"
			}
			_commit_day_mutation(prev_s, s, step_events)
			return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}

	elif action_key == "act_cute":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_p: Dictionary = _ensure_stats(s, player_id)
		st_p["staminaSpent"] = int(st_p["staminaSpent"]) + cost
		var f_gain: int = int(sa.get("actCuteFreedomGain", 1))
		_change_attr_mutable(player, "freedom", f_gain, step_events)
		(s["logs"] as Array).append("%s 执行标准行动【卖萌】，消耗 %d 点体力，自由 +%d" % [String(player["name"]), cost, f_gain])

	elif action_key == "meditate":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_m: Dictionary = _ensure_stats(s, player_id)
		st_m["staminaSpent"] = int(st_m["staminaSpent"]) + cost
		var s_gain: int = int(sa.get("meditateSanityGain", 15))
		_change_vital_mutable(player, "sanity", s_gain, step_events)
		(s["logs"] as Array).append("%s 执行标准行动【冥想】，消耗 %d 点体力，理智恢复至 %d" % [String(player["name"]), cost, int(player["sanity"])])

	elif action_key == "cuddle":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_cd: Dictionary = _ensure_stats(s, player_id)
		st_cd["staminaSpent"] = int(st_cd["staminaSpent"]) + cost
		var b_gain: int = int(sa.get("cuddleBondGain", 15))
		var real_b_gain: int = _change_vital_mutable(player, "bond", b_gain, step_events)
		(s["logs"] as Array).append("%s 逃出医院后与同伴贴贴，提升 %d 点羁绊" % [String(player["name"]), real_b_gain])

	elif action_key == "cooperate_exp":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_c: Dictionary = _ensure_stats(s, player_id)
		st_c["staminaSpent"] = int(st_c["staminaSpent"]) + cost
		(s["logs"] as Array).append("%s 执行标准行动【配合实验】" % String(player["name"]))
		_advance_authority_mutable(s, player, 1, step_events)

	elif action_key == "scout_route":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_r: Dictionary = _ensure_stats(s, player_id)
		st_r["staminaSpent"] = int(st_r["staminaSpent"]) + cost
		(s["logs"] as Array).append("%s 执行标准行动【侦查路线】" % String(player["name"]))
		var valid_scout_ids: Array[String] = []
		for nd in _get_valid_next_map_nodes(s, player):
			valid_scout_ids.append(String(nd["id"]))
		if discard_card_id != "" and valid_scout_ids.has(discard_card_id):
			_light_specific_map_node_mutable(s, player, discard_card_id, step_events)
		else:
			_enqueue_task(s, {
				"priority": PRIO_LIGHT_MAP_NODE,
				"playerId": player_id,
				"kind": "light_map_node",
				"sourceLabel": "标准行动 · 侦查路线"
			})

	elif action_key == "sabotage":
		_change_res_mutable(player, "stamina", -cost, step_events)
		var st_sb: Dictionary = _ensure_stats(s, player_id)
		st_sb["staminaSpent"] = int(st_sb["staminaSpent"]) + cost
		(s["logs"] as Array).append("%s 执行标准行动【蓄意破坏】" % String(player["name"]))
		_advance_chaos_mutable(s, player, 1, false, step_events)

	_drain_deferred_queue_mutable(s, step_events)
	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 里程碑与终局奖项 ====================

func _get_milestone_metric_value(s: Dictionary, player: Dictionary, metric: String) -> int:
	var pid: String = String(player["id"])
	var owners: Dictionary = s["mapNodeOwners"]
	match metric:
		"lit_nodes":
			var cnt: int = 0
			for k in owners.keys():
				if String(owners[k]) == pid:
					cnt += 1
			return cnt
		"total_lit_and_outside_nodes":
			var cnt_all: int = 0
			for k_in in owners.keys():
				if String(owners[k_in]) == pid:
					cnt_all += 1
			var out_owners_all: Dictionary = s.get("outsideNodeOwners", {})
			for k_out in out_owners_all.keys():
				if String(out_owners_all[k_out]) == pid:
					cnt_all += 1
			return cnt_all
		"inner_lit_nodes":
			var cnt_in: int = 0
			for k2 in owners.keys():
				if String(owners[k2]) == pid and _map_nodes_by_id.has(String(k2)):
					var r: int = int(_map_nodes_by_id[String(k2)].get("ring", 1))
					if r == 2 or r == 3:
						cnt_in += 1
			return cnt_in
		"map_total_vp":
			var m_vp_sum: int = 0
			for k_mv in owners.keys():
				if String(owners[k_mv]) == pid and _map_nodes_by_id.has(String(k_mv)):
					m_vp_sum += int(_map_nodes_by_id[String(k_mv)].get("vp", 0))
			var out_owners_mv: Dictionary = s.get("outsideNodeOwners", {})
			for k_ov in out_owners_mv.keys():
				if String(out_owners_mv[k_ov]) == pid and _outside_nodes_by_id.has(String(k_ov)):
					m_vp_sum += int(_outside_nodes_by_id[String(k_ov)].get("vp", 0))
			return m_vp_sum
		"truth_tags":
			return int(_count_player_in_play_tags(player).get("truth", 0))
		"bond_tags":
			return int(_count_player_in_play_tags(player).get("bond", 0))
		"sanity_freedom_tags":
			var sf_tgs: Dictionary = _count_player_in_play_tags(player)
			return int(sf_tgs.get("sanity", 0)) + int(sf_tgs.get("freedom", 0))
		"autonomy_seats":
			var s_cnt: int = 0
			var pans: Dictionary = s["autonomyPanels"]
			for pan_id in pans.keys():
				s_cnt += _count_pid_in_seats(pans[pan_id]["seats"], pid)
			return s_cnt
		"in_play_cards":
			return (player["inPlayGreens"] as Array).size() + (player["inPlayBlues"] as Array).size()
		"bond_value":
			return int(player["bond"])
		"sanity_value":
			return int(player["sanity"])
		"exp_value":
			return int(player["expValue"])
		"settled_events":
			return (player["settledEvents"] as Array).size()
		"total_attributes":
			var at: Dictionary = player["attributes"]
			return maxi(0, int(at["physique"])) + int(at["compute"]) + int(at["charm"]) + int(at["freedom"]) + int(at["perception"]) + int(at["scheme"])
		"algebraic_attributes":
			var at2: Dictionary = player["attributes"]
			return int(at2["physique"]) + int(at2["compute"]) + int(at2["charm"]) + int(at2["freedom"]) + int(at2["perception"]) + int(at2["scheme"])
		"item_outside_tags":
			var tgs: Dictionary = _count_player_in_play_tags(player)
			return int(tgs.get("item", 0)) + int(tgs.get("outside", 0))
		"sub_resources_stock":
			var rs: Dictionary = player["resources"]
			return int(rs["psy"]) + int(rs["trust"]) + int(rs["clue"]) + int(rs["hazard"])
		"item_tokens":
			var tok_sum: int = 0
			var c_toks: Dictionary = player["cardTokens"]
			for cid in player["inPlayBlues"]:
				var cs: String = String(cid)
				if _cards_by_id.has(cs) and bool(_cards_by_id[cs].get("hasItemTokens", false)):
					tok_sum += int(c_toks.get(cs, 0))
			return tok_sum
	return 0


func _get_milestone_target(s: Dictionary, m_def: Dictionary) -> int:
	if String(s["mode"]) == "solo" and m_def.has("soloTargetValue"):
		return int(m_def["soloTargetValue"])
	return int(m_def.get("targetValue", 1))


func get_milestones_status(player_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return out

	var claimed_list: Array = state["claimedMilestones"]
	var max_claimed: int = int(_balance.get("maxClaimedMilestones", 3))
	var claim_cost: int = int(_balance.get("milestoneClaimStaminaCost", 8))
	var turn_ok: bool = String(state["phase"]) == "day_action" and state["pendingPrompt"] == null and get_active_player_id() == player_id and not bool(p["passedToday"])
	var p_sta: int = int((p["resources"] as Dictionary)["stamina"])

	var active_ms_raw: Variant = state.get("activeMilestoneIds", [])
	var ms_defs_to_iter: Array = []
	if typeof(active_ms_raw) == TYPE_ARRAY and not (active_ms_raw as Array).is_empty():
		for raw_mid in (active_ms_raw as Array):
			var mid_s: String = String(raw_mid)
			if _milestones_by_id.has(mid_s):
				ms_defs_to_iter.append(_milestones_by_id[mid_s])
	if ms_defs_to_iter.is_empty():
		ms_defs_to_iter = _balance.get("milestones", [])

	for m_def in ms_defs_to_iter:
		var mid: String = String(m_def["id"])
		var cur_val: int = _get_milestone_metric_value(state, p, String(m_def["metric"]))
		var target_val: int = _get_milestone_target(state, m_def)
		var claimed_by: String = ""
		for cm in claimed_list:
			if String(cm["milestoneId"]) == mid:
				claimed_by = String(cm["playerId"])
				break

		var ok_flag: bool = false
		var reason: String = ""
		if claimed_by != "":
			reason = "已被宣告锁定"
		elif claimed_list.size() >= max_claimed:
			reason = "本局里程碑名额已满"
		elif not turn_ok:
			reason = "当前未轮到该玩家行动"
		elif int(p["sanity"]) <= 0:
			reason = "理智归零处于疯狂状态，仅可执行标准行动"
		elif m_def.has("minDay") and int(state["day"]) < int(m_def["minDay"]):
			reason = "尚未到达可宣告天数"
		elif cur_val < target_val:
			reason = "条件进度尚未达标 %d/%d" % [cur_val, target_val]
		elif p_sta < claim_cost:
			reason = "需要 %d 点体力" % claim_cost
		else:
			ok_flag = true

		out.append({
			"id": mid,
			"milestone_id": mid,
			"name": String(m_def["name"]),
			"icon_tag": String(m_def.get("iconTag", "")),
			"metric": String(m_def["metric"]),
			"current": cur_val,
			"target": target_val,
			"current_value": cur_val,
			"target_value": target_val,
			"requirement_met": claimed_by == "" and cur_val >= target_val,
			"desc": "当前进度 %d / %d" % [cur_val, target_val],
			"vp": int(m_def.get("vp", 6)),
			"stamina_cost": claim_cost,
			"claimed_by": claimed_by,
			"ok": ok_flag,
			"can_claim": ok_flag,
			"reason": reason
		})

	return out


func claim_milestone(player_id: String, milestone_id: String) -> Dictionary:
	var statuses: Array[Dictionary] = get_milestones_status(player_id)
	var target_m: Dictionary = {}
	for ms in statuses:
		if String(ms["id"]) == milestone_id:
			target_m = ms
			break
	if target_m.is_empty():
		return {"ok": false, "reason": "未知的里程碑"}
	if not bool(target_m["ok"]):
		return {"ok": false, "reason": String(target_m["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var cost: int = int(_balance.get("milestoneClaimStaminaCost", 8))
	var step_events: Array[Dictionary] = []

	_change_res_mutable(player, "stamina", -cost, step_events)
	var st: Dictionary = _ensure_stats(s, player_id)
	st["staminaSpent"] = int(st["staminaSpent"]) + cost
	(s["claimedMilestones"] as Array).append({"milestoneId": milestone_id, "playerId": player_id})
	step_events.append({
		"type": "milestone_claimed",
		"player_id": player_id,
		"milestone_id": milestone_id,
		"vp": int(target_m.get("vp", 6))
	})
	_record_moment(s, player_id, "milestone", "宣告里程碑【%s】" % String(target_m["name"]))
	(s["logs"] as Array).append("%s 花 %d 点体力宣告里程碑【%s】" % [String(player["name"]), cost, String(target_m["name"])])

	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


func _get_next_award_fund_cost(s: Dictionary) -> int:
	var costs: Array = _balance.get("awardFundStaminaCosts", [6, 9, 12])
	if costs.is_empty():
		return 6
	var idx: int = mini((s["fundedAwards"] as Array).size(), costs.size() - 1)
	return int(costs[idx])


func get_awards_status(player_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = get_player(player_id)
	if p.is_empty():
		return out

	var funded_list: Array = state["fundedAwards"]
	var max_funded: int = int(_balance.get("maxFundedAwards", 3))
	var next_cost: int = _get_next_award_fund_cost(state)
	var turn_ok: bool = String(state["phase"]) == "day_action" and state["pendingPrompt"] == null and get_active_player_id() == player_id and not bool(p["passedToday"])
	var p_sta: int = int((p["resources"] as Dictionary)["stamina"])

	var active_aw_raw: Variant = state.get("activeAwardIds", [])
	var aw_defs_to_iter: Array = []
	if typeof(active_aw_raw) == TYPE_ARRAY and not (active_aw_raw as Array).is_empty():
		for raw_aid in (active_aw_raw as Array):
			var aid_s: String = String(raw_aid)
			if _awards_by_id.has(aid_s):
				aw_defs_to_iter.append(_awards_by_id[aid_s])
	if aw_defs_to_iter.is_empty():
		aw_defs_to_iter = _balance.get("awards", [])

	for a_def in aw_defs_to_iter:
		var aid: String = String(a_def["id"])
		var metric: String = String(a_def["metric"])
		var cur_val: int = _get_milestone_metric_value(state, p, metric)
		var player_vals: Dictionary = {}
		for pl in state["players"]:
			player_vals[String(pl["id"])] = _get_milestone_metric_value(state, pl, metric)

		var funded_by: String = ""
		for fa in funded_list:
			if String(fa["awardId"]) == aid:
				funded_by = String(fa["fundedByPlayerId"])
				break

		var ok_flag: bool = false
		var reason: String = ""
		if funded_by != "":
			reason = "该奖项已被锁定"
		elif funded_list.size() >= max_funded:
			reason = "本局奖项名额已满"
		elif not turn_ok:
			reason = "当前未轮到该玩家行动"
		elif int(p["sanity"]) <= 0:
			reason = "理智归零处于疯狂状态，仅可执行标准行动"
		elif p_sta < next_cost:
			reason = "需要 %d 点体力" % next_cost
		else:
			ok_flag = true

		var solo_th: int = int(a_def.get("soloThreshold", 1))
		var aw_desc: String = ("单人门槛 %d · 当前 %d" % [solo_th, cur_val]) if String(state["mode"]) == "solo" else ("我方 %d · 对手 %d" % [int(player_vals.get("p1", 0)), int(player_vals.get("p2", 0))])
		out.append({
			"id": aid,
			"award_id": aid,
			"name": String(a_def["name"]),
			"icon_tag": String(a_def.get("iconTag", "")),
			"metric": metric,
			"solo_threshold": solo_th,
			"first_place_vp": int(a_def.get("firstPlaceVp", 6)),
			"current": cur_val,
			"current_value": cur_val,
			"desc": aw_desc,
			"player_values": player_vals,
			"funded_by": funded_by,
			"fund_cost": next_cost,
			"next_cost": next_cost,
			"ok": ok_flag,
			"can_fund": ok_flag,
			"reason": reason
		})

	return out


func fund_award(player_id: String, award_id: String) -> Dictionary:
	var statuses: Array[Dictionary] = get_awards_status(player_id)
	var target_a: Dictionary = {}
	for aw in statuses:
		if String(aw["id"]) == award_id:
			target_a = aw
			break
	if target_a.is_empty():
		return {"ok": false, "reason": "未知的奖项"}
	if not bool(target_a["ok"]):
		return {"ok": false, "reason": String(target_a["reason"])}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	var cost: int = _get_next_award_fund_cost(s)
	var step_events: Array[Dictionary] = []

	_change_res_mutable(player, "stamina", -cost, step_events)
	var st: Dictionary = _ensure_stats(s, player_id)
	st["staminaSpent"] = int(st["staminaSpent"]) + cost
	(s["fundedAwards"] as Array).append({"awardId": award_id, "fundedByPlayerId": player_id})
	step_events.append({
		"type": "award_funded",
		"player_id": player_id,
		"award_id": award_id,
		"vp": int(target_a.get("first_place_vp", 6))
	})
	_record_moment(s, player_id, "award", "锁定奖项【%s】" % String(target_a["name"]))
	(s["logs"] as Array).append("%s 花 %d 点体力锁定奖项【%s】" % [String(player["name"]), cost, String(target_a["name"])])

	_finalize_single_day_action_if_idle(s)
	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "phase": String(state["phase"]), "active_player_id": get_active_player_id()}


# ==================== 结束今日行动与夜间结算 ====================

func pass_turn(player_id: String) -> Dictionary:
	if String(state["phase"]) != "day_action" or state["pendingPrompt"] != null:
		return {"ok": false, "reason": "当前无法结束今日行动"}
	if get_active_player_id() != player_id:
		return {"ok": false, "reason": "当前未轮到该玩家行动"}

	var prev_s: Dictionary = {} if max_undo_depth <= 0 else _clone_canonical_state(state)
	var s: Dictionary = _clone_canonical_state(state)
	var player: Dictionary = (s["players"] as Array)[int(s["activePlayerIndex"])]
	if bool(player["passedToday"]):
		return {"ok": false, "reason": "今日已结束行动"}

	var step_events: Array[Dictionary] = []
	player["passedToday"] = true
	player["actionsTakenThisTurn"] = 0
	(s["logs"] as Array).append("%s 宣布结束今日行动" % String(player["name"]))

	var all_passed: bool = true
	for p in s["players"]:
		if not bool(p["passedToday"]):
			all_passed = false
			break

	if all_passed:
		_run_night_phase_mutable(s, step_events)
		_undo_stack.clear()
		_set_state(s)
		_push_step_events(step_events)
		return {"ok": true, "night_settled": true, "phase": String(state["phase"]), "day": int(state["day"]), "active_player_id": get_active_player_id()}

	var next_idx: int = _find_next_active_player_index(s, int(s["activePlayerIndex"]))
	if next_idx != -1:
		s["activePlayerIndex"] = next_idx

	_commit_day_mutation(prev_s, s, step_events)
	return {"ok": true, "night_settled": false, "phase": String(state["phase"]), "day": int(state["day"]), "active_player_id": get_active_player_id()}


func _run_night_phase_mutable(s: Dictionary, step_events: Array[Dictionary]) -> void:
	var from_day: int = int(s["day"])
	_record_daily_snapshot(s, "D%d" % from_day)

	var tracks: Dictionary = s["tracks"]
	var all_tracks_max: bool = (
		int(tracks["route"]) >= _get_route_max(s)
		and int(tracks["authority"]) >= _get_authority_max(s)
		and int(tracks["chaos"]) >= _get_chaos_max(s)
	)

	if all_tracks_max:
		s["phase"] = "game_over"
		s["escapeSucceeded"] = true
		for p in s["players"]:
			_record_moment(s, String(p["id"]), "escape", "三轨全满，冲破圣心医院封锁")
		(s["logs"] as Array).append("第 %d 天入夜，路线、权限、混乱三轨全部推满，成功逃离圣心医院" % from_day)
		step_events.append({
			"type": "night_transition",
			"from_day": from_day,
			"to_day": from_day,
			"summary": {"game_over": true, "escape_succeeded": true}
		})
		return

	var tutorial_grace_triggered: bool = false
	if bool(s.get("isTutorialV247", false)):
		var tut_max_days: int = 4 if bool(s.get("tutorialGraceExtended", false)) else 3
		if from_day >= tut_max_days:
			if not bool(s.get("tutorialGraceExtended", false)):
				s["tutorialGraceExtended"] = true
				tutorial_grace_triggered = true
				(s["logs"] as Array).append("第 %d 天入夜，尚未推满全部进度，序章自动顺延 1 天继续尝试" % from_day)
			else:
				s["phase"] = "game_over"
				s["escapeSucceeded"] = false
				var p1_tut_id: String = String((s["players"] as Array)[0]["id"])
				_record_moment(s, p1_tut_id, "crisis", "封锁合拢，未能在规定天数内逃离")
				(s["logs"] as Array).append("第 %d 天入夜，已达天数上限仍未推满全部轨道，逃离失败" % from_day)
				step_events.append({
					"type": "night_transition",
					"from_day": from_day,
					"to_day": from_day,
					"summary": {"game_over": true, "escape_succeeded": false}
				})
				return
	elif String(s["mode"]) == "solo" and from_day >= int(_balance.get("soloMaxDays", 10)):
		s["phase"] = "game_over"
		s["escapeSucceeded"] = false
		var p1_id: String = String((s["players"] as Array)[0]["id"])
		_record_moment(s, p1_id, "crisis", "封锁合拢，未能在规定天数内逃离")
		(s["logs"] as Array).append("第 %d 天入夜，已达天数上限仍未推满全部轨道，逃离失败" % from_day)
		step_events.append({
			"type": "night_transition",
			"from_day": from_day,
			"to_day": from_day,
			"summary": {"game_over": true, "escape_succeeded": false}
		})
		return

	(s["logs"] as Array).append("第 %d 天进入夜间休整阶段" % from_day)
	var summary_players: Dictionary = {}

	for p in s["players"]:
		var pid: String = String(p["id"])
		var high_san_triggered: bool = false
		for entry in _get_player_passive_entries(p):
			var pas: Dictionary = entry["passive"]
			if pas.has("nightHighSanityBonus"):
				var nb: Dictionary = pas["nightHighSanityBonus"]
				if int(p["sanity"]) >= int(nb.get("minSanity", 80)):
					var nb_sta: int = int(nb.get("staminaGain", 0))
					var nb_bond: int = int(nb.get("bondGain", 0))
					_change_res_mutable(p, "stamina", nb_sta, step_events)
					_change_vital_mutable(p, "bond", nb_bond, step_events)
					high_san_triggered = true
					(s["logs"] as Array).append("%s 保持高理智触发夜间被动，获得 %d 点体力并提升 %d 点羁绊" % [String(p["name"]), nb_sta, nb_bond])

		var p_res: Dictionary = p["resources"]
		var unused_opp: int = int(p_res["opp"])
		var san_recovered: int = 0
		if unused_opp > 0:
			var san_before: int = int(p["sanity"])
			var opp_san_rate: int = maxi(1, int(_balance.get("idleOpportunitySanityRate", 3)))
			san_recovered = _change_vital_mutable(p, "sanity", unused_opp * opp_san_rate, step_events)
			_change_res_mutable(p, "opp", -unused_opp, step_events)
			(s["logs"] as Array).append("%s 将闲置的 %d 点机会转化为理智，由 %d 升至 %d" % [String(p["name"]), unused_opp, san_before, int(p["sanity"])])
		else:
			p_res["opp"] = 0

		var p_attrs: Dictionary = p["attributes"]
		var sta_gain: int = maxi(0, int(p["expValue"]) + int(p_attrs["physique"]))
		var psy_gain: int = maxi(0, int(p_attrs["compute"]))
		var trust_gain: int = maxi(0, int(p_attrs["charm"]))
		var clue_gain: int = maxi(0, int(p_attrs["perception"]))
		var hazard_gain: int = maxi(0, int(p_attrs["scheme"]))
		var new_opp: int = maxi(0, int(p_attrs["freedom"]))

		_change_res_mutable(p, "stamina", sta_gain, step_events)
		_change_res_mutable(p, "psy", psy_gain, step_events)
		_change_res_mutable(p, "trust", trust_gain, step_events)
		_change_res_mutable(p, "clue", clue_gain, step_events)
		_change_res_mutable(p, "hazard", hazard_gain, step_events)
		_change_res_mutable(p, "opp", new_opp, step_events)

		summary_players[pid] = {
			"unused_opp": unused_opp,
			"sanity_recovered": san_recovered,
			"stamina_gain": sta_gain,
			"psy_gain": psy_gain,
			"trust_gain": trust_gain,
			"clue_gain": clue_gain,
			"hazard_gain": hazard_gain,
			"new_opp": new_opp,
			"high_sanity_bonus": high_san_triggered
		}

	var advanced_panels: Array[String] = []
	var pans: Dictionary = s["autonomyPanels"]
	for pan_def in _balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		if not pans.has(pan_id):
			continue
		var ps: Dictionary = pans[pan_id]
		ps["visitedTodayBy"] = null
		var old_c: int = int(ps["cursorIndex"])
		var new_c: int = mini(6, old_c + 1)
		ps["cursorIndex"] = new_c
		if new_c > old_c:
			advanced_panels.append(pan_id)

	for p in s["players"]:
		p["autonomyUsedToday"] = 0
		p["activatedBluesToday"] = []
		p["activatedRolesToday"] = []
		p["redeemedWallBonusCardsToday"] = []
		p["passedToday"] = false
		p["actionsTakenThisTurn"] = 0

	var to_day: int = from_day + 1
	s["day"] = to_day
	var players_arr: Array = s["players"]
	if players_arr.size() == 2:
		s["firstPlayerIndex"] = 1 - int(s["firstPlayerIndex"])
	s["activePlayerIndex"] = int(s["firstPlayerIndex"])

	var m_draw: int = int(_balance.get("morningDrawCount", 4))
	if String(s["mode"]) == "solo":
		var p1: Dictionary = players_arr[0]
		if bool(s.get("isTutorialV247", false)) and to_day == 2:
			p1["morningCandidates"] = _deal_tutorial_fixed_cards_mutable(s, TUTORIAL_V247_DAY2_MORNING, m_draw)
		elif bool(s.get("isTutorialV247", false)) and to_day == 3:
			p1["morningCandidates"] = _deal_tutorial_fixed_cards_mutable(s, TUTORIAL_V247_DAY3_MORNING, m_draw)
			_pin_tutorial_top_deck_mutable(s, TUTORIAL_V247_DAY3_TOP_DECK)
		else:
			p1["morningCandidates"] = _draw_cards_mutable(s, m_draw)
		p1["morningSelection"] = {"boughtCardIds": [], "confirmed": false}
		s["phase"] = "morning_buy"
		(s["logs"] as Array).append("第 %d 天晨间，抽取 %d 张候选牌" % [to_day, (p1["morningCandidates"] as Array).size()])
	else:
		players_arr[0]["draftPack"] = _draw_cards_mutable(s, m_draw)
		players_arr[1]["draftPack"] = _draw_cards_mutable(s, m_draw)
		players_arr[0]["morningCandidates"] = []
		players_arr[1]["morningCandidates"] = []
		players_arr[0]["morningSelection"] = {"boughtCardIds": [], "confirmed": false}
		players_arr[1]["morningSelection"] = {"boughtCardIds": [], "confirmed": false}

		var len0: int = (players_arr[0]["draftPack"] as Array).size()
		var len1: int = (players_arr[1]["draftPack"] as Array).size()
		if len0 <= 1 or len1 <= 1 or len0 != len1:
			players_arr[0]["morningCandidates"] = (players_arr[0]["draftPack"] as Array).duplicate()
			players_arr[1]["morningCandidates"] = (players_arr[1]["draftPack"] as Array).duplicate()
			players_arr[0]["draftPack"] = []
			players_arr[1]["draftPack"] = []
			s["phase"] = "morning_buy"
		else:
			s["phase"] = "morning_draft"
		var first_name: String = String(players_arr[int(s["firstPlayerIndex"])]["name"])
		(s["logs"] as Array).append("第 %d 天晨间，%s 接过先手标记，开始晨间轮抽" % [to_day, first_name])

	step_events.append({
		"type": "night_transition",
		"from_day": from_day,
		"to_day": to_day,
		"summary": {
			"game_over": false,
			"tutorial_grace_extended": tutorial_grace_triggered,
			"players": summary_players,
			"advanced_panels": advanced_panels
		}
	})


# ==================== 终局与实时因果力计分 ====================

func _calculate_card_vp(player: Dictionary, card: Dictionary, s_override: Dictionary = {}) -> int:
	if not card.has("vp") or typeof(card["vp"]) != TYPE_DICTIONARY:
		return 0
	var vp: Dictionary = card["vp"]
	if vp.is_empty():
		return 0
	var s_ref: Dictionary = state if s_override.is_empty() else s_override
	var score: int = int(vp.get("fixed", 0))
	var mult: int = int(vp.get("multiplier", 1))

	if vp.has("perBond") and int(vp["perBond"]) > 0:
		score += int(floor(float(int(player["bond"])) / float(int(vp["perBond"])))) * mult
	if vp.has("perSanity") and int(vp["perSanity"]) > 0:
		score += int(floor(float(int(player["sanity"])) / float(int(vp["perSanity"])))) * mult
	if vp.has("perSettledEvent") and int(vp["perSettledEvent"]) > 0:
		var ev_cnt: int = (player.get("settledEvents", []) as Array).size()
		score += int(floor(float(ev_cnt) / float(int(vp["perSettledEvent"])))) * mult
	if vp.has("perAllAutonomySeats") and int(vp["perAllAutonomySeats"]) > 0:
		var all_seats: int = 0
		var pans_all: Dictionary = s_ref.get("autonomyPanels", {})
		for pk in pans_all.keys():
			all_seats += ((pans_all[pk] as Dictionary).get("seats", []) as Array).size()
		score += int(floor(float(all_seats) / float(int(vp["perAllAutonomySeats"])))) * mult
	if vp.has("perOwnAutonomySeats") and int(vp["perOwnAutonomySeats"]) > 0:
		var own_seats: int = 0
		var pid_s: String = String(player.get("id", ""))
		var pans_own: Dictionary = s_ref.get("autonomyPanels", {})
		for pk2 in pans_own.keys():
			own_seats += _count_pid_in_seats((pans_own[pk2] as Dictionary).get("seats", []), pid_s)
		score += int(floor(float(own_seats) / float(int(vp["perOwnAutonomySeats"])))) * mult
	if vp.has("perSelfToken") and int(vp["perSelfToken"]) > 0:
		var cid: String = String(card["id"])
		var toks: int = int((player["cardTokens"] as Dictionary).get(cid, 0))
		score += int(floor(float(toks) / float(int(vp["perSelfToken"])))) * mult
	if vp.has("perTag") and typeof(vp["perTag"]) == TYPE_DICTIONARY:
		var pt: Dictionary = vp["perTag"]
		var per_n: int = maxi(1, int(pt.get("per", 1)))
		var t_cnt: int = int(_count_player_in_play_tags(player).get(String(pt["tag"]), 0))
		score += int(floor(float(t_cnt) / float(per_n))) * mult

	if vp.has("maxTotal"):
		score = mini(int(vp["maxTotal"]), score)
	elif vp.has("maxVp"):
		score = mini(int(vp["maxVp"]), score)
	return score


func _calculate_scores_for_state(s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var owners: Dictionary = s["mapNodeOwners"]
	var players_arr: Array = s["players"]
	var pans_state: Dictionary = s.get("autonomyPanels", {})
	var all_panel_seats_total: int = 0
	for pk_all in pans_state.keys():
		all_panel_seats_total += ((pans_state[pk_all] as Dictionary).get("seats", []) as Array).size()

	for p in players_arr:
		var pid: String = String(p["id"])
		var exp_vp: int = int(p["expValue"])
		var vital_vp: int = 0

		var inner_map_vp: int = 0
		for nid in owners.keys():
			if String(owners[nid]) == pid and _map_nodes_by_id.has(String(nid)):
				inner_map_vp += int(_map_nodes_by_id[String(nid)].get("vp", 0))

		var outside_vp: int = 0
		var outside_details: Array[Dictionary] = []
		var out_owners_map: Dictionary = s.get("outsideNodeOwners", {})
		var active_out_ids: Array = s.get("activeOutsideNodeIds", [])
		var ordered_out_keys: Array[String] = []
		for aoid in active_out_ids:
			ordered_out_keys.append(String(aoid))
		for koid in out_owners_map.keys():
			var ks_o: String = String(koid)
			if not ordered_out_keys.has(ks_o):
				ordered_out_keys.append(ks_o)
		for onid_k in ordered_out_keys:
			if String(out_owners_map.get(onid_k, "")) == pid and _outside_nodes_by_id.has(onid_k):
				var on_def: Dictionary = _outside_nodes_by_id[onid_k]
				var ovp: int = int(on_def.get("vp", 0))
				outside_vp += ovp
				outside_details.append({
					"id": onid_k,
					"name": String(on_def.get("name", onid_k)),
					"vp": ovp,
					"req_tag": String(on_def.get("reqTag", "")),
					"clue_cost": int(on_def.get("clueCost", 6))
				})

		var map_vp: int = inner_map_vp + outside_vp

		var cards_vp: int = 0
		var card_details: Array[Dictionary] = []
		var all_played: Array = []
		all_played.append_array(p["inPlayGreens"])
		all_played.append_array(p["inPlayBlues"])
		all_played.append_array(p["settledEvents"])
		var tag_labels_map: Dictionary = _labels.get("tags", {})
		for cid in all_played:
			var cs: String = String(cid)
			if _cards_by_id.has(cs):
				var c_def: Dictionary = _cards_by_id[cs]
				var cvp: int = _calculate_card_vp(p, c_def, s)
				cards_vp += cvp
				if cvp != 0:
					var basis_parts: PackedStringArray = PackedStringArray()
					var vp_spec: Dictionary = c_def.get("vp", {})
					if vp_spec.has("perBond") and int(vp_spec["perBond"]) > 0:
						basis_parts.append("羁绊值 %d" % int(p["bond"]))
					if vp_spec.has("perSanity") and int(vp_spec["perSanity"]) > 0:
						basis_parts.append("理智 %d" % int(p["sanity"]))
					if vp_spec.has("perSettledEvent") and int(vp_spec["perSettledEvent"]) > 0:
						basis_parts.append("事件牌 %d" % (p["settledEvents"] as Array).size())
					if vp_spec.has("perAllAutonomySeats") and int(vp_spec["perAllAutonomySeats"]) > 0:
						basis_parts.append("全场常驻 %d" % all_panel_seats_total)
					if vp_spec.has("perOwnAutonomySeats") and int(vp_spec["perOwnAutonomySeats"]) > 0:
						var own_s_cnt: int = 0
						for pk_o in pans_state.keys():
							own_s_cnt += _count_pid_in_seats((pans_state[pk_o] as Dictionary).get("seats", []), pid)
						basis_parts.append("己方常驻 %d" % own_s_cnt)
					if vp_spec.has("perTag") and typeof(vp_spec["perTag"]) == TYPE_DICTIONARY:
						var pt_d: Dictionary = vp_spec["perTag"]
						var tg_k: String = String(pt_d.get("tag", ""))
						var tg_cnt: int = int(_count_player_in_play_tags(p).get(tg_k, 0))
						basis_parts.append("%s标志 %d" % [String(tag_labels_map.get(tg_k, tg_k)), tg_cnt])
					if vp_spec.has("perSelfToken") and int(vp_spec["perSelfToken"]) > 0:
						var t_cnt: int = int((p["cardTokens"] as Dictionary).get(cs, 0))
						basis_parts.append("%s %d" % [String(c_def.get("tokenName", "标记")), t_cnt])
					var basis_s: String = " · ".join(basis_parts)
					card_details.append({
						"id": cs,
						"name": String(c_def.get("name", cs)),
						"type": String(c_def.get("type", "green")),
						"cost": int(c_def.get("cost", 0)),
						"vp": cvp,
						"basis": basis_s
					})
		card_details.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["vp"]) != int(b["vp"]):
				return int(a["vp"]) > int(b["vp"])
			return int(a["cost"]) > int(b["cost"])
		)

		var ms_vp: int = 0
		var milestone_details: Array[Dictionary] = []
		for cm in s["claimedMilestones"]:
			if String(cm["playerId"]) == pid:
				var mid: String = String(cm["milestoneId"])
				var m_vp_i: int = 6
				var m_name_s: String = mid
				if _milestones_by_id.has(mid):
					m_vp_i = int(_milestones_by_id[mid].get("vp", 6))
					m_name_s = String(_milestones_by_id[mid].get("name", mid))
				ms_vp += m_vp_i
				milestone_details.append({"id": mid, "name": m_name_s, "vp": m_vp_i})

		var aw_vp: int = 0
		var award_details: Array[Dictionary] = []
		for fa in s["fundedAwards"]:
			var aid: String = String(fa["awardId"])
			if not _awards_by_id.has(aid):
				continue
			var a_def: Dictionary = _awards_by_id[aid]
			var metric: String = String(a_def["metric"])
			var first_vp: int = int(a_def.get("firstPlaceVp", 6))
			var my_val: int = _get_milestone_metric_value(s, p, metric)

			if String(s["mode"]) == "solo":
				var solo_th: int = int(a_def.get("soloThreshold", 1))
				var got_vp: int = first_vp if my_val >= solo_th else 0
				aw_vp += got_vp
				award_details.append({
					"id": aid,
					"name": String(a_def.get("name", aid)),
					"val": my_val,
					"target": solo_th,
					"rank_label": "达标" if got_vp > 0 else "未达标",
					"vp": got_vp
				})
			else:
				var max_val: int = 0
				var vals: Array[Dictionary] = []
				for pl in players_arr:
					var v: int = _get_milestone_metric_value(s, pl, metric)
					vals.append({"id": String(pl["id"]), "val": v})
					if v > max_val:
						max_val = v
				var got_vp_2p: int = 0
				var rk_lbl: String = "未得"
				if max_val > 0:
					var winners: Array[String] = []
					for item in vals:
						if int(item["val"]) == max_val:
							winners.append(String(item["id"]))
					if winners.has(pid):
						if winners.size() > 1:
							var funded_by_pid: String = String(fa.get("fundedByPlayerId", fa.get("fundedBy", "")))
							if winners.has(funded_by_pid):
								if pid == funded_by_pid:
									got_vp_2p = first_vp
									rk_lbl = "守擂"
								else:
									got_vp_2p = 0
									rk_lbl = "未超"
							else:
								got_vp_2p = int(floor(float(first_vp) / 2.0))
								rk_lbl = "并列"
						else:
							got_vp_2p = first_vp
							rk_lbl = "第一"
				aw_vp += got_vp_2p
				award_details.append({
					"id": aid,
					"name": String(a_def.get("name", aid)),
					"val": my_val,
					"rank_label": rk_lbl,
					"vp": got_vp_2p
				})

		var pst: Dictionary = (s.get("playerStats", {}) as Dictionary).get(pid, {})
		var r_steps: int = int(pst.get("routeSteps", 0))
		var a_steps: int = int(pst.get("authoritySteps", 0))
		var c_steps: int = int(pst.get("chaosSteps", 0))
		var act_cnt: int = int(pst.get("actionsTaken", 0))
		var vis_cnt: int = int(pst.get("autonomyVisits", 0))
		var seat_cnt: int = int(pst.get("relationsBuilt", 0))
		if r_steps == 0 and a_steps == 0 and c_steps == 0 and act_cnt == 0:
			var owners_map: Dictionary = s.get("mapNodeOwners", {})
			for onid in owners_map.keys():
				if String(owners_map[onid]) == pid:
					r_steps += 1
			var ap_map: Dictionary = s.get("autonomyPanels", {})
			for pk in ap_map.keys():
				var pinfo: Dictionary = ap_map[pk]
				for s_owner in pinfo.get("seats", []):
					if String(s_owner) == pid:
						seat_cnt += 1
			act_cnt = all_played.size() + r_steps + seat_cnt
			vis_cnt = seat_cnt
		var track_steps_dict := {
			"route": r_steps,
			"authority": a_steps,
			"chaos": c_steps,
			"total": r_steps + a_steps + c_steps,
			"actions": act_cnt,
			"visits": vis_cnt,
			"seats": seat_cnt,
			"outside_explored": outside_details.size(),
			"stamina_spent": int(pst.get("staminaSpent", 0))
		}

		var total_vp: int = exp_vp + vital_vp + map_vp + cards_vp + ms_vp + aw_vp
		out.append({
			"player_id": pid,
			"playerId": pid,
			"player_name": String(p["name"]),
			"playerName": String(p["name"]),
			"role_ids": (p.get("roleIds", []) as Array).duplicate(),
			"talent_ids": (p.get("talentIds", []) as Array).duplicate(),
			"exp_vp": exp_vp,
			"exp_value_vp": exp_vp,
			"expValueVp": exp_vp,
			"vital_vp": vital_vp,
			"bond_vp": vital_vp,
			"bondVp": vital_vp,
			"bond_value": int(p["bond"]),
			"sanity_value": int(p["sanity"]),
			"map_vp": map_vp,
			"map_nodes_vp": map_vp,
			"mapNodesVp": map_vp,
			"inner_map_vp": inner_map_vp,
			"outside_vp": outside_vp,
			"outside_details": outside_details,
			"card_vp": cards_vp,
			"cards_vp": cards_vp,
			"cardsVp": cards_vp,
			"milestone_vp": ms_vp,
			"milestones_vp": ms_vp,
			"milestonesVp": ms_vp,
			"award_vp": aw_vp,
			"awards_vp": aw_vp,
			"awardsVp": aw_vp,
			"total_vp": total_vp,
			"totalVp": total_vp,
			"stamina_tiebreaker": int((p["resources"] as Dictionary)["stamina"]),
			"card_details": card_details,
			"milestone_details": milestone_details,
			"award_details": award_details,
			"track_steps": track_steps_dict
		})

	return out


func _get_solo_rank(total_vp: int, escape_ok: Variant) -> String:
	if escape_ok == false:
		return "F"
	for r in _balance.get("soloRankThresholds", []):
		if total_vp >= int(r["minVp"]):
			return String(r["rank"])
	return "C"


func compute_all_scores() -> Array[Dictionary]:
	var scores: Array[Dictionary] = _calculate_scores_for_state(state)
	var sorted_s: Array[Dictionary] = scores.duplicate(true)
	sorted_s.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["total_vp"]) != int(b["total_vp"]):
			return int(a["total_vp"]) > int(b["total_vp"])
		return int(a["stamina_tiebreaker"]) > int(b["stamina_tiebreaker"])
	)

	var winner_id: String = ""
	if String(state["mode"]) == "solo":
		winner_id = "p1" if state["escapeSucceeded"] == true else ""
	elif sorted_s.size() >= 2:
		if int(sorted_s[0]["total_vp"]) == int(sorted_s[1]["total_vp"]) and int(sorted_s[0]["stamina_tiebreaker"]) == int(sorted_s[1]["stamina_tiebreaker"]):
			winner_id = "tie"
		else:
			winner_id = String(sorted_s[0]["player_id"])

	for sc in sorted_s:
		var r_str: String = _get_solo_rank(int(sc["total_vp"]), state["escapeSucceeded"]) if String(state["mode"]) == "solo" else ""
		sc["escape_succeeded"] = state["escapeSucceeded"]
		sc["solo_rank"] = r_str
		sc["rank"] = r_str
		sc["winner_id"] = winner_id
	return sorted_s


func compute_score_breakdown(player_id: String) -> Dictionary:
	var all_sc: Array[Dictionary] = compute_all_scores()
	for sc in all_sc:
		if String(sc["player_id"]) == player_id:
			return sc
	return {
		"player_id": player_id,
		"playerId": player_id,
		"player_name": "",
		"playerName": "",
		"exp_value_vp": 0,
		"expValueVp": 0,
		"vital_vp": 0,
		"bond_vp": 0,
		"bondVp": 0,
		"bond_value": 0,
		"sanity_value": 0,
		"map_nodes_vp": 0,
		"mapNodesVp": 0,
		"cards_vp": 0,
		"cardsVp": 0,
		"milestones_vp": 0,
		"milestonesVp": 0,
		"awards_vp": 0,
		"awardsVp": 0,
		"total_vp": 0,
		"totalVp": 0,
		"stamina_tiebreaker": 0,
		"escape_succeeded": state.get("escapeSucceeded", null),
		"solo_rank": "",
		"winner_id": ""
	}
