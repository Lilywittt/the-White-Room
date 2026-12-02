class_name NetMatchManager
extends Node

## 《白屋 · 逃离圣心医院》v2.1.1 双人联机对战会话管理器（WebSocket 房主权威同步 + 暗牌信息严格脱敏）
## - 房主（p1）运行权威 WhiteRoomEngine，访客（p2）通过 WebSocket 连接房主地址
## - 发送给访客的状态快照在服务端自动脱敏：屏蔽房主手牌、轮抽包、开局未公开选配与抽牌堆顺序，严防明牌泄密
## - 完整支持开局三步同步轮抽、开局同步选配与第 2~10 天晨间同步轮抽/买牌

signal lobby_state_changed(lobby_info: Dictionary)
signal remote_action_received(player_id: String, action_name: String, payload: Dictionary)
signal client_state_received(redacted_state: Dictionary, visual_events: Array, action_result: Dictionary)
signal match_started_on_client(redacted_state: Dictionary, config: Dictionary)
signal connection_closed(reason: String)

const DEFAULT_PORT: int = 27410

var role_mode: String = "offline" # "offline" | "host" | "client"
var local_player_id: String = "p1"
var listen_port: int = DEFAULT_PORT
var room_address: String = ""
var status_text: String = ""
var peer_connected: bool = false
var guest_peer_id: int = 0
var match_config: Dictionary = {"chapters": [], "dual": false}

var _ws_peer: WebSocketMultiplayerPeer = null


func is_online() -> bool:
	return role_mode == "host" or role_mode == "client"


func is_host() -> bool:
	return role_mode == "host"


func is_client() -> bool:
	return role_mode == "client"


func stop_session(reason: String = "") -> void:
	if _ws_peer != null:
		_ws_peer.close()
		_ws_peer = null
	var was_online := is_online()
	role_mode = "offline"
	local_player_id = "p1"
	peer_connected = false
	guest_peer_id = 0
	room_address = ""
	status_text = reason
	_emit_lobby_state()
	if was_online and not reason.is_empty():
		connection_closed.emit(reason)


func host_room(port: int = DEFAULT_PORT, chapters: Array = [], dual_role: bool = false) -> Dictionary:
	stop_session()
	var ws := WebSocketMultiplayerPeer.new()
	var chosen_port := port if port > 1024 else DEFAULT_PORT
	var err := ws.create_server(chosen_port, "*")
	if err != OK:
		chosen_port = DEFAULT_PORT + 1
		err = ws.create_server(chosen_port, "*")
	if err != OK:
		status_text = "端口占用，创建房间失败"
		_emit_lobby_state()
		return {"ok": false, "reason": status_text}

	_ws_peer = ws
	_ws_peer.peer_connected.connect(_on_peer_connected)
	_ws_peer.peer_disconnected.connect(_on_peer_disconnected)

	role_mode = "host"
	local_player_id = "p1"
	listen_port = chosen_port
	peer_connected = false
	guest_peer_id = 0
	match_config = {"chapters": chapters.duplicate(), "dual": dual_role}
	room_address = "%s:%d" % [_detect_local_lan_ip(), chosen_port]
	status_text = "房间已开启，等待对手连接…"
	_emit_lobby_state()
	return {"ok": true, "address": room_address, "port": chosen_port}


func join_room(raw_address: String) -> Dictionary:
	stop_session()
	var addr := raw_address.strip_edges()
	if addr.is_empty():
		addr = "127.0.0.1:%d" % DEFAULT_PORT
	var url := addr
	if not url.begins_with("ws://") and not url.begins_with("wss://"):
		if not url.contains(":"):
			url = "%s:%d" % [url, DEFAULT_PORT]
		url = "ws://" + url

	var ws := WebSocketMultiplayerPeer.new()
	var err := ws.create_client(url)
	if err != OK:
		status_text = "地址格式无效或无法发起连接"
		_emit_lobby_state()
		return {"ok": false, "reason": status_text}

	_ws_peer = ws
	_ws_peer.peer_connected.connect(_on_peer_connected)
	_ws_peer.peer_disconnected.connect(_on_peer_disconnected)

	role_mode = "client"
	local_player_id = "p2"
	peer_connected = false
	room_address = addr
	status_text = "正在连接房主 %s …" % addr
	_emit_lobby_state()
	return {"ok": true, "url": url}


func _process(_delta: float) -> void:
	if _ws_peer == null:
		return
	_ws_peer.poll()

	if role_mode == "client" and not peer_connected:
		var st := _ws_peer.get_connection_status()
		if st == MultiplayerPeer.CONNECTION_CONNECTED:
			peer_connected = true
			status_text = "已连入房间，等待房主开始对局…"
			_send_packet(1, {"t": "hello_guest"})
			_emit_lobby_state()
		elif st == MultiplayerPeer.CONNECTION_DISCONNECTED:
			stop_session("无法连接至该房间地址")
			return

	while _ws_peer != null and _ws_peer.get_available_packet_count() > 0:
		var sender_id := _ws_peer.get_packet_peer()
		var raw := _ws_peer.get_packet()
		var txt := raw.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			_handle_packet(sender_id, parsed as Dictionary)


func _on_peer_connected(id: int) -> void:
	if role_mode == "host":
		guest_peer_id = id
		peer_connected = true
		status_text = "对手已连入房间，可点击【开始对局】"
		_send_packet(id, {"t": "lobby_welcome", "config": match_config})
		_emit_lobby_state()
	elif role_mode == "client" and id == 1:
		peer_connected = true
		status_text = "已连入房间，等待房主开始对局…"
		_emit_lobby_state()


func _on_peer_disconnected(id: int) -> void:
	if role_mode == "host" and id == guest_peer_id:
		peer_connected = false
		guest_peer_id = 0
		status_text = "对手已断开连接"
		_emit_lobby_state()
		connection_closed.emit("对手已断开连接")
	elif role_mode == "client":
		stop_session("与房主的连接已断开")


func _handle_packet(_sender_id: int, pkt: Dictionary) -> void:
	var t := String(pkt.get("t", ""))
	if role_mode == "host":
		if t == "hello_guest":
			peer_connected = true
			status_text = "对手已就绪，可点击【开始对局】"
			_emit_lobby_state()
		elif t == "act":
			var act_name := String(pkt.get("action", ""))
			var payload: Dictionary = pkt.get("payload", {})
			remote_action_received.emit("p2", act_name, payload)
	elif role_mode == "client":
		if t == "lobby_welcome":
			match_config = pkt.get("config", {})
			peer_connected = true
			status_text = "已连入房间，等待房主开始对局…"
			_emit_lobby_state()
		elif t == "match_start":
			var r_state: Dictionary = pkt.get("state", {})
			var cfg: Dictionary = pkt.get("config", {})
			match_started_on_client.emit(r_state, cfg)
		elif t == "state_sync":
			var r_state2: Dictionary = pkt.get("state", {})
			var evs: Array = pkt.get("events", [])
			var res_d: Dictionary = pkt.get("result", {})
			client_state_received.emit(r_state2, evs, res_d)


func _send_packet(target_peer: int, data: Dictionary) -> void:
	if _ws_peer == null:
		return
	_ws_peer.set_target_peer(target_peer)
	_ws_peer.put_packet(JSON.stringify(data).to_utf8_buffer())


func send_action_to_host(action_name: String, payload: Dictionary = {}) -> void:
	if role_mode != "client" or not peer_connected:
		return
	_send_packet(1, {
		"t": "act",
		"action": action_name,
		"payload": payload
	})


func broadcast_match_start_from_host(engine: WhiteRoomEngine, config: Dictionary) -> void:
	if role_mode != "host" or not peer_connected or guest_peer_id <= 0:
		return
	var redacted := build_redacted_state_for_player(engine.export_canonical_bundle(0)["canonical_state"], "p2")
	_send_packet(guest_peer_id, {
		"t": "match_start",
		"config": config,
		"state": redacted
	})


func broadcast_state_from_host(engine: WhiteRoomEngine, events: Array = [], last_res: Dictionary = {}) -> void:
	if role_mode != "host" or not peer_connected or guest_peer_id <= 0:
		return
	var redacted := build_redacted_state_for_player(engine.export_canonical_bundle(0)["canonical_state"], "p2")
	_send_packet(guest_peer_id, {
		"t": "state_sync",
		"state": redacted,
		"events": events,
		"result": last_res
	})


static func build_redacted_state_for_player(canon_state: Dictionary, viewer_pid: String) -> Dictionary:
	var out: Dictionary = JSON.parse_string(JSON.stringify(canon_state))
	var phase_s := String(out.get("phase", ""))

	# 仅在终局公开全盘信息，对局期间严格屏蔽抽牌堆序列与对手暗牌
	if phase_s == "game_over":
		return out

	var masked_draw: Array = []
	for _i in range((out.get("drawPile", []) as Array).size()):
		masked_draw.append("C01")
	out["drawPile"] = masked_draw

	var p_arr: Array = out.get("players", [])
	for p in p_arr:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		var pid := String(p.get("id", ""))
		if pid == viewer_pid:
			continue
		# 保持对手手牌与轮抽包张数可见，但隐藏具体卡牌身份
		var hidden_hand: Array = []
		for _hi in range((p.get("hand", []) as Array).size()):
			hidden_hand.append("C01")
		p["hand"] = hidden_hand

		var hidden_pack: Array = []
		for _pi in range((p.get("draftPack", []) as Array).size()):
			hidden_pack.append("C01")
		p["draftPack"] = hidden_pack

		var hidden_morn: Array = []
		for _mi in range((p.get("morningCandidates", []) as Array).size()):
			hidden_morn.append("C01")
		p["morningCandidates"] = hidden_morn

		p["initialDealtRoles"] = []
		p["initialDealtTalents"] = []
		if phase_s.begins_with("setup_"):
			p["draftedCards"] = []
			p["draftedTalents"] = []
			p["draftedRoles"] = []
			var opp_sel: Dictionary = p.get("setupSelection", {})
			p["setupSelection"] = {
				"roleId": null,
				"roleIds": [],
				"talentIds": [],
				"boughtCardIds": [],
				"confirmed": bool(opp_sel.get("confirmed", false))
			}

	var pr: Variant = out.get("pendingPrompt", null)
	if typeof(pr) == TYPE_DICTIONARY:
		var pd: Dictionary = pr
		if String(pd.get("player_id", pd.get("playerId", ""))) != viewer_pid:
			if pd.has("candidate_card_ids"):
				pd["candidate_card_ids"] = []
	return out


func _detect_local_lan_ip() -> String:
	var addrs := IP.get_local_addresses()
	for a in addrs:
		var s := String(a)
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			return s
	return "127.0.0.1"


func get_lobby_state_dict() -> Dictionary:
	return {
		"active": is_online(),
		"is_host": is_host(),
		"address": room_address,
		"port": listen_port,
		"status": status_text,
		"peer_connected": peer_connected
	}


func _emit_lobby_state() -> void:
	lobby_state_changed.emit(get_lobby_state_dict())
