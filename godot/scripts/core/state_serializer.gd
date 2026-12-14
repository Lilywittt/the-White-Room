class_name WhiteRoomSerializer
extends RefCounted

## 《白屋 · 逃离圣心医院》纯状态序列化、JSON 整型还原、CRC32 校验与跨端存档码编解码器

const SAVE_MAGIC: String = "WHITEROOM_SAVE"
const SCHEMA_VERSION: int = 1
const APP_VERSION: String = "2.4.0"
const CODE_PREFIX: String = "WR21."
const MAX_DECOMPRESS_BYTES: int = 2097152

const VALID_PHASES: Array[String] = [
	"deck_box",
	"setup_draft_hand_1",
	"setup_draft_hand_2",
	"setup_draft_talent",
	"setup_draft_role",
	"setup_select",
	"morning_draft",
	"morning_buy",
	"day_action",
	"game_over"
]

const ATTR_KEYS: Array[String] = ["physique", "compute", "charm", "freedom", "perception", "scheme"]
const RES_KEYS: Array[String] = ["stamina", "psy", "trust", "opp", "clue", "hazard"]
const STAT_KEYS: Array[String] = [
	"actionsTaken", "routeSteps", "authoritySteps", "chaosSteps",
	"autonomyVisits", "relationsBuilt", "staminaSpent", "sanityLost", "madnessCount",
	"outsideExplored"
]
const PROMPT_INT_KEYS: Array[String] = [
	"count", "min", "max", "stamina_per_unit", "bonus_draw_at_least", "tokens_to_add", "buy_cost"
]
const LEGACY_ALL_MILESTONE_IDS: Array[String] = [
	"ms_route", "ms_truth", "ms_social", "ms_cards",
	"ms_bond", "ms_sanity", "ms_stock", "ms_exp"
]
const LEGACY_ALL_AWARD_IDS: Array[String] = [
	"aw_truth", "aw_seats", "aw_bond", "aw_events",
	"aw_attrs", "aw_inner", "aw_sanity", "aw_items"
]

static var _crc_table: PackedInt64Array = PackedInt64Array()


static func _ensure_crc_table() -> void:
	if not _crc_table.is_empty():
		return
	_crc_table.resize(256)
	for i in range(256):
		var c: int = i
		for _k in range(8):
			if (c & 1) != 0:
				c = 0xEDB88320 ^ ((c >> 1) & 0x7FFFFFFF)
			else:
				c = (c >> 1) & 0x7FFFFFFF
		_crc_table[i] = c & 0xFFFFFFFF


static func compute_crc32_u32(data: PackedByteArray) -> int:
	_ensure_crc_table()
	var crc: int = 0xFFFFFFFF
	for b in data:
		var idx: int = (crc ^ int(b)) & 0xFF
		crc = int(_crc_table[idx]) ^ ((crc >> 8) & 0x00FFFFFF)
	return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF


static func compute_crc32_hex(data: PackedByteArray) -> String:
	return "%08X" % compute_crc32_u32(data)


static func _to_str_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for it in raw:
			if it != null:
				out.append(String(it))
	return out


static func _to_int_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for it in raw:
			out.append(int(round(float(it))))
	return out


static func sanitize_player(raw_p: Dictionary) -> Dictionary:
	var attrs_in: Dictionary = raw_p.get("attributes", {}) if typeof(raw_p.get("attributes")) == TYPE_DICTIONARY else {}
	var attrs_out: Dictionary = {}
	for ak in ATTR_KEYS:
		attrs_out[ak] = int(round(float(attrs_in.get(ak, 0))))

	var res_in: Dictionary = raw_p.get("resources", {}) if typeof(raw_p.get("resources")) == TYPE_DICTIONARY else {}
	var res_out: Dictionary = {}
	for rk in RES_KEYS:
		res_out[rk] = maxi(0, int(round(float(res_in.get(rk, 0)))))

	var ctok_in: Dictionary = raw_p.get("cardTokens", {}) if typeof(raw_p.get("cardTokens")) == TYPE_DICTIONARY else {}
	var ctok_out: Dictionary = {}
	for ck in ctok_in.keys():
		ctok_out[String(ck)] = maxi(0, int(round(float(ctok_in[ck]))))

	var sel_in: Dictionary = raw_p.get("setupSelection", {}) if typeof(raw_p.get("setupSelection")) == TYPE_DICTIONARY else {}
	var sel_role_id: Variant = sel_in.get("roleId", null)
	if sel_role_id != null and String(sel_role_id).is_empty():
		sel_role_id = null
	elif sel_role_id != null:
		sel_role_id = String(sel_role_id)

	var setup_sel: Dictionary = {
		"roleId": sel_role_id,
		"roleIds": _to_str_array(sel_in.get("roleIds", [])),
		"talentIds": _to_str_array(sel_in.get("talentIds", [])),
		"boughtCardIds": _to_str_array(sel_in.get("boughtCardIds", [])),
		"confirmed": bool(sel_in.get("confirmed", false))
	}

	var msel_in: Dictionary = raw_p.get("morningSelection", {}) if typeof(raw_p.get("morningSelection")) == TYPE_DICTIONARY else {}
	var morning_sel: Dictionary = {
		"boughtCardIds": _to_str_array(msel_in.get("boughtCardIds", [])),
		"confirmed": bool(msel_in.get("confirmed", false))
	}

	var role_id_val: Variant = raw_p.get("roleId", null)
	if role_id_val != null and String(role_id_val).is_empty():
		role_id_val = null
	elif role_id_val != null:
		role_id_val = String(role_id_val)

	var picked_val: Variant = raw_p.get("draftPickedId", null)
	if picked_val != null and String(picked_val).is_empty():
		picked_val = null
	elif picked_val != null:
		picked_val = String(picked_val)

	return {
		"id": String(raw_p.get("id", "p1")),
		"name": String(raw_p.get("name", "新入院者")),
		"color": String(raw_p.get("color", "#3B6480")),
		"isAi": bool(raw_p.get("isAi", false)),
		"roleId": role_id_val,
		"roleIds": _to_str_array(raw_p.get("roleIds", [])),
		"talentIds": _to_str_array(raw_p.get("talentIds", [])),
		"expValue": int(round(float(raw_p.get("expValue", 20)))),
		"sanity": clampi(int(round(float(raw_p.get("sanity", 70)))), 0, 100),
		"bond": clampi(int(round(float(raw_p.get("bond", 25)))), 0, 100),
		"attributes": attrs_out,
		"resources": res_out,
		"hand": _to_str_array(raw_p.get("hand", [])),
		"inPlayGreens": _to_str_array(raw_p.get("inPlayGreens", [])),
		"inPlayBlues": _to_str_array(raw_p.get("inPlayBlues", [])),
		"settledEvents": _to_str_array(raw_p.get("settledEvents", [])),
		"cardTokens": ctok_out,
		"bonusTags": _to_str_array(raw_p.get("bonusTags", [])),
		"extraAutonomyLimit": int(round(float(raw_p.get("extraAutonomyLimit", 0)))),
		"autonomyUsedToday": maxi(0, int(round(float(raw_p.get("autonomyUsedToday", 0))))),
		"activatedBluesToday": _to_str_array(raw_p.get("activatedBluesToday", [])),
		"activatedRolesToday": _to_str_array(raw_p.get("activatedRolesToday", [])),
		"redeemedWallBonusCardsToday": _to_str_array(raw_p.get("redeemedWallBonusCardsToday", [])),
		"passedToday": bool(raw_p.get("passedToday", false)),
		"actionsTakenThisTurn": maxi(0, int(round(float(raw_p.get("actionsTakenThisTurn", 0))))),
		"draftPack": _to_str_array(raw_p.get("draftPack", [])),
		"draftPickedId": picked_val,
		"draftedCards": _to_str_array(raw_p.get("draftedCards", [])),
		"draftedTalents": _to_str_array(raw_p.get("draftedTalents", [])),
		"draftedRoles": _to_str_array(raw_p.get("draftedRoles", [])),
		"initialDealtRoles": _to_str_array(raw_p.get("initialDealtRoles", [])),
		"initialDealtTalents": _to_str_array(raw_p.get("initialDealtTalents", [])),
		"setupSelection": setup_sel,
		"morningCandidates": _to_str_array(raw_p.get("morningCandidates", [])),
		"morningSelection": morning_sel
	}


static func _sanitize_prompt(raw_pr: Variant) -> Variant:
	if raw_pr == null or typeof(raw_pr) != TYPE_DICTIONARY:
		return null
	var src: Dictionary = raw_pr
	if src.is_empty():
		return null
	var out: Dictionary = src.duplicate(true)
	for pk in PROMPT_INT_KEYS:
		if out.has(pk) and out[pk] != null:
			out[pk] = int(round(float(out[pk])))
	if out.has("options") and typeof(out["options"]) == TYPE_ARRAY:
		var opts: Array = []
		for op in out["options"]:
			if typeof(op) == TYPE_DICTIONARY:
				var od: Dictionary = (op as Dictionary).duplicate(true)
				if od.has("index"):
					od["index"] = int(round(float(od["index"])))
				opts.append(od)
			else:
				opts.append(op)
		out["options"] = opts
	return out


static func _sanitize_deferred_queue(raw_q: Variant) -> Array:
	var out: Array = []
	if typeof(raw_q) != TYPE_ARRAY:
		return out
	for item in raw_q:
		if typeof(item) == TYPE_DICTIONARY:
			var d: Dictionary = (item as Dictionary).duplicate(true)
			if d.has("priority"):
				d["priority"] = int(round(float(d["priority"])))
			if d.has("amount"):
				d["amount"] = int(round(float(d["amount"])))
			if d.has("count"):
				d["count"] = int(round(float(d["count"])))
			out.append(d)
	return out


static func sanitize_canonical_state(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "病历状态结构不是有效字典"}
	var s: Dictionary = raw
	var ph := String(s.get("phase", ""))
	if not VALID_PHASES.has(ph):
		return {"ok": false, "reason": "病历阶段标识无效"}

	var raw_players: Variant = s.get("players", [])
	if typeof(raw_players) != TYPE_ARRAY or (raw_players as Array).is_empty():
		return {"ok": false, "reason": "病历缺少病患列表数据"}

	var clean_players: Array = []
	for rp in raw_players:
		if typeof(rp) == TYPE_DICTIONARY:
			clean_players.append(sanitize_player(rp))
	if clean_players.is_empty():
		return {"ok": false, "reason": "病患数据解析为空"}

	var tracks_in: Dictionary = s.get("tracks", {}) if typeof(s.get("tracks")) == TYPE_DICTIONARY else {}
	var clean_tracks: Dictionary = {
		"route": maxi(0, int(round(float(tracks_in.get("route", 0))))),
		"authority": maxi(0, int(round(float(tracks_in.get("authority", 0))))),
		"chaos": maxi(0, int(round(float(tracks_in.get("chaos", 0)))))
	}

	var owners_in: Dictionary = s.get("mapNodeOwners", {}) if typeof(s.get("mapNodeOwners")) == TYPE_DICTIONARY else {}
	var clean_owners: Dictionary = {}
	for nk in owners_in.keys():
		var ov: Variant = owners_in[nk]
		if ov != null and not String(ov).is_empty():
			clean_owners[String(nk)] = String(ov)

	var out_ids_clean: Array = _to_str_array(s.get("activeOutsideNodeIds", []))
	var out_owners_in: Dictionary = s.get("outsideNodeOwners", {}) if typeof(s.get("outsideNodeOwners")) == TYPE_DICTIONARY else {}
	var clean_out_owners: Dictionary = {}
	for onk in out_owners_in.keys():
		var oov: Variant = out_owners_in[onk]
		if oov != null and not String(oov).is_empty():
			clean_out_owners[String(onk)] = String(oov)

	var active_ms_clean: Array = _to_str_array(s.get("activeMilestoneIds", []))
	if active_ms_clean.is_empty():
		active_ms_clean = LEGACY_ALL_MILESTONE_IDS.duplicate()
	var active_aw_clean: Array = _to_str_array(s.get("activeAwardIds", []))
	if active_aw_clean.is_empty():
		active_aw_clean = LEGACY_ALL_AWARD_IDS.duplicate()

	var panels_in: Dictionary = s.get("autonomyPanels", {}) if typeof(s.get("autonomyPanels")) == TYPE_DICTIONARY else {}
	var clean_panels: Dictionary = {}
	for pid in panels_in.keys():
		if typeof(panels_in[pid]) == TYPE_DICTIONARY:
			var pan: Dictionary = panels_in[pid]
			var vby: Variant = pan.get("visitedTodayBy", null)
			if vby != null and String(vby).is_empty():
				vby = null
			elif vby != null:
				vby = String(vby)
			clean_panels[String(pid)] = {
				"id": String(pan.get("id", pid)),
				"seats": _to_str_array(pan.get("seats", [])),
				"cursorIndex": maxi(0, int(round(float(pan.get("cursorIndex", 0))))),
				"visitedTodayBy": vby
			}

	var clean_ms: Array = []
	if typeof(s.get("claimedMilestones")) == TYPE_ARRAY:
		for m in s["claimedMilestones"]:
			if typeof(m) == TYPE_DICTIONARY:
				clean_ms.append({
					"milestoneId": String(m.get("milestoneId", "")),
					"playerId": String(m.get("playerId", "p1"))
				})

	var clean_aw: Array = []
	if typeof(s.get("fundedAwards")) == TYPE_ARRAY:
		for a in s["fundedAwards"]:
			if typeof(a) == TYPE_DICTIONARY:
				var fby := String(a.get("fundedByPlayerId", a.get("fundedBy", "p1")))
				clean_aw.append({
					"awardId": String(a.get("awardId", "")),
					"fundedByPlayerId": fby
				})

	var snaps_out: Array = []
	if typeof(s.get("dailySnapshots")) == TYPE_ARRAY:
		for sn in s["dailySnapshots"]:
			if typeof(sn) == TYPE_DICTIONARY:
				var sn_d: Dictionary = sn
				var p_snaps: Dictionary = {}
				var raw_ps: Dictionary = sn_d.get("players", {}) if typeof(sn_d.get("players")) == TYPE_DICTIONARY else {}
				for spid in raw_ps.keys():
					if typeof(raw_ps[spid]) == TYPE_DICTIONARY:
						var spd: Dictionary = raw_ps[spid]
						p_snaps[String(spid)] = {
							"karma": int(round(float(spd.get("karma", 20)))),
							"expValue": int(round(float(spd.get("expValue", 20)))),
							"sanity": int(round(float(spd.get("sanity", 70)))),
							"bond": int(round(float(spd.get("bond", 25)))),
							"inPlayCount": int(round(float(spd.get("inPlayCount", 0))))
						}
				var st_tr: Dictionary = sn_d.get("tracks", {}) if typeof(sn_d.get("tracks")) == TYPE_DICTIONARY else {}
				snaps_out.append({
					"label": String(sn_d.get("label", "D%d" % int(round(float(sn_d.get("day", 1)))))),
					"day": maxi(1, int(round(float(sn_d.get("day", 1))))),
					"tracks": {
						"route": int(round(float(st_tr.get("route", 0)))),
						"authority": int(round(float(st_tr.get("authority", 0)))),
						"chaos": int(round(float(st_tr.get("chaos", 0))))
					},
					"players": p_snaps
				})

	var stats_out: Dictionary = {}
	var stats_in: Dictionary = s.get("playerStats", {}) if typeof(s.get("playerStats")) == TYPE_DICTIONARY else {}
	for st_pid in stats_in.keys():
		if typeof(stats_in[st_pid]) == TYPE_DICTIONARY:
			var src_st: Dictionary = stats_in[st_pid]
			var dst_st: Dictionary = {}
			for sk in STAT_KEYS:
				dst_st[sk] = maxi(0, int(round(float(src_st.get(sk, 0)))))
			stats_out[String(st_pid)] = dst_st

	var moments_out: Array = []
	if typeof(s.get("keyMoments")) == TYPE_ARRAY:
		for km in s["keyMoments"]:
			if typeof(km) == TYPE_DICTIONARY:
				var kmd: Dictionary = km
				var kpid := String(kmd.get("playerId", kmd.get("player_id", "p1")))
				moments_out.append({
					"day": maxi(1, int(round(float(kmd.get("day", 1))))),
					"playerId": kpid,
					"player_id": kpid,
					"kind": String(kmd.get("kind", "event")),
					"text": String(kmd.get("text", ""))
				})

	var esc_val: Variant = s.get("escapeSucceeded", null)
	if esc_val != null:
		esc_val = bool(esc_val)

	var p_cnt := clean_players.size()
	var fp_idx := clampi(int(round(float(s.get("firstPlayerIndex", 0)))), 0, p_cnt - 1)
	var act_idx := clampi(int(round(float(s.get("activePlayerIndex", 0)))), 0, p_cnt - 1)
	var rng_u32 := int(round(float(s.get("rngState", 0x6d2b79f5)))) & 0xffffffff
	if rng_u32 == 0:
		rng_u32 = 0x6d2b79f5

	var raw_diff := String(s.get("aiDifficulty", "normal"))
	var clean_diff := "master" if raw_diff == "master" else ("hard" if raw_diff == "hard" else "normal")

	var clean_state: Dictionary = {
		"mode": String(s.get("mode", "solo")),
		"aiDifficulty": clean_diff,
		"dualRoleMode": bool(s.get("dualRoleMode", false)),
		"isSetupResolution": bool(s.get("isSetupResolution", false)),
		"isTutorialV247": bool(s.get("isTutorialV247", false)),
		"tutorialGraceExtended": bool(s.get("tutorialGraceExtended", false)),
		"seed": int(round(float(s.get("seed", 20260520)))) & 0xffffffff,
		"rngState": rng_u32,
		"enabledMemoryIds": _to_str_array(s.get("enabledMemoryIds", [])),
		"phase": ph,
		"day": maxi(1, int(round(float(s.get("day", 1))))),
		"firstPlayerIndex": fp_idx,
		"activePlayerIndex": act_idx,
		"drawPile": _to_str_array(s.get("drawPile", [])),
		"discardPile": _to_str_array(s.get("discardPile", [])),
		"tracks": clean_tracks,
		"claimedChaosSteps": _to_int_array(s.get("claimedChaosSteps", [])),
		"mapNodeOwners": clean_owners,
		"activeOutsideNodeIds": out_ids_clean,
		"outsideNodeOwners": clean_out_owners,
		"activeMilestoneIds": active_ms_clean,
		"activeAwardIds": active_aw_clean,
		"autonomyPanels": clean_panels,
		"claimedMilestones": clean_ms,
		"fundedAwards": clean_aw,
		"players": clean_players,
		"pendingPrompt": _sanitize_prompt(s.get("pendingPrompt", null)),
		"deferredQueue": _sanitize_deferred_queue(s.get("deferredQueue", [])),
		"logs": _to_str_array(s.get("logs", [])),
		"escapeSucceeded": esc_val,
		"dailySnapshots": snaps_out,
		"playerStats": stats_out,
		"keyMoments": moments_out
	}
	return {"ok": true, "state": clean_state}


static func encode_save_code(meta: Dictionary, canonical_state: Dictionary, ui_context: Dictionary = {}) -> String:
	var payload := {
		"v": SCHEMA_VERSION,
		"m": meta,
		"s": canonical_state,
		"u": ui_context
	}
	var json_str := JSON.stringify(payload)
	var raw_bytes := json_str.to_utf8_buffer()
	var raw_len := raw_bytes.size()
	var crc_hex := compute_crc32_hex(raw_bytes)
	var comp := raw_bytes.compress(FileAccess.COMPRESSION_DEFLATE)

	var framed := PackedByteArray()
	framed.resize(4)
	framed[0] = (raw_len >> 24) & 0xFF
	framed[1] = (raw_len >> 16) & 0xFF
	framed[2] = (raw_len >> 8) & 0xFF
	framed[3] = raw_len & 0xFF
	framed.append_array(comp)

	var b64 := Marshalls.raw_to_base64(framed).replace("+", "-").replace("/", "_")
	while b64.ends_with("="):
		b64 = b64.substr(0, b64.length() - 1)
	return CODE_PREFIX + crc_hex + "." + b64


static func decode_save_code(code_str: String) -> Dictionary:
	var trimmed := code_str.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "")
	if not trimmed.begins_with(CODE_PREFIX):
		return {"ok": false, "reason": "存档码前缀不正确，应以 WR21. 开头"}
	var body := trimmed.substr(CODE_PREFIX.length())
	var dot_idx := body.find(".")
	if dot_idx != 8:
		return {"ok": false, "reason": "存档码校验头格式不完整"}
	var expected_crc := body.substr(0, 8).to_upper()
	var b64 := body.substr(9).replace("-", "+").replace("_", "/")
	var rem := b64.length() % 4
	if rem > 0:
		for _i in range(4 - rem):
			b64 += "="

	var framed := Marshalls.base64_to_raw(b64)
	if framed.size() < 6:
		return {"ok": false, "reason": "存档码数据内容为空或已截断"}

	var raw_len := (int(framed[0]) << 24) | (int(framed[1]) << 16) | (int(framed[2]) << 8) | int(framed[3])
	if raw_len <= 0 or raw_len > MAX_DECOMPRESS_BYTES:
		return {"ok": false, "reason": "存档码解压长度超出安全上限"}

	var comp := framed.slice(4)
	var raw_bytes := comp.decompress(raw_len, FileAccess.COMPRESSION_DEFLATE)
	if raw_bytes.size() != raw_len:
		return {"ok": false, "reason": "存档码解压失败，请检查是否复制完整"}

	var actual_crc := compute_crc32_hex(raw_bytes)
	if actual_crc != expected_crc:
		return {"ok": false, "reason": "存档码校验和不一致，可能漏复制了末尾字符"}

	var parsed: Variant = JSON.parse_string(raw_bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "存档码内部结构损坏"}

	var pd: Dictionary = parsed
	var san := sanitize_canonical_state(pd.get("s", {}))
	if not bool(san.get("ok", false)):
		return san

	var meta_d: Dictionary = pd.get("m", {}) if typeof(pd.get("m")) == TYPE_DICTIONARY else {}
	var u_ctx: Dictionary = pd.get("u", {}) if typeof(pd.get("u")) == TYPE_DICTIONARY else {}
	return {
		"ok": true,
		"meta": meta_d,
		"canonical_state": san["state"],
		"ui_context": u_ctx,
		"undo_tail": []
	}
