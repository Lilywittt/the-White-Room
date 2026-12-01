class_name BlueTableauDock
extends Control

## 中央牌桌在场常驻蓝牌与物品牌停驻台（1140 × 126）
## 直接实例化真实 PhysicalCard 紧凑态节点（152×92），空态仅保留极淡圆角底托，绝不堆砌空盒子

signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)

var in_play_blue_cards: Array = []
var _card_nodes: Array[PhysicalCard] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false

func sync_dock(blue_entries: Array) -> void:
	in_play_blue_cards = blue_entries
	_rebuild_compact_cards()
	queue_redraw()

func get_blue_card_global_pos(card_id: String) -> Vector2:
	for c in _card_nodes:
		if is_instance_valid(c) and c.get_card_id() == card_id:
			return c.global_position + c.size * 0.5
	return global_position + size * 0.5

func _rebuild_compact_cards() -> void:
	for c in _card_nodes:
		if is_instance_valid(c):
			c.queue_free()
	_card_nodes.clear()

	var cnt := in_play_blue_cards.size()
	if cnt == 0:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	mouse_filter = Control.MOUSE_FILTER_PASS
	var cw := 152.0
	var gap := minf(14.0, (size.x - 28.0 - cw * float(cnt)) / float(maxi(1, cnt - 1))) if cnt > 1 else 14.0
	var total_w := cw * float(cnt) + gap * float(maxi(0, cnt - 1))
	var sx := maxf(14.0, (size.x - total_w) * 0.5)

	for i in range(cnt):
		var e: Dictionary = in_play_blue_cards[i]
		var cid := String(e.get("id", ""))
		var cdef: Dictionary = GameDB.cards_by_id.get(cid, e)
		var can_act := bool(e.get("can_act", false))
		var used_today := bool(e.get("used_today", false))
		var toks := int(e.get("tokens", -1))
		var can_red := bool(e.get("can_redeem", false))

		var st_info := {
			"playable": true,
			"blue_ready": can_act,
			"blue_used": used_today,
			"can_redeem": can_red
		}
		if toks >= 0:
			st_info["tokens"] = toks

		var pcard := PhysicalCard.new()
		add_child(pcard)
		pcard.setup_card(cdef, st_info)
		pcard.set_compact_mode(true)
		pcard.position = Vector2(sx + float(i) * (cw + gap), 26.0)

		var captured_cid := cid
		var captured_act := can_act
		pcard.card_pressed.connect(func(_id: String):
			if captured_act:
				Sfx.play_button()
				blue_card_action_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
			else:
				Sfx.play_error()
		)
		pcard.blue_action_requested.connect(func(_id: String):
			if captured_act:
				Sfx.play_button()
				blue_card_action_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
			else:
				Sfx.play_error()
		)
		pcard.token_redeem_requested.connect(func(_id: String):
			Sfx.play_chip_clink(2)
			item_tokens_redeem_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
		)
		pcard.mouse_entered.connect(func():
			var tw := pcard.create_tween()
			tw.tween_property(pcard, "scale", Vector2(1.07, 1.07), 0.10)
			pcard.z_index = 25
		)
		pcard.mouse_exited.connect(func():
			var tw := pcard.create_tween()
			tw.tween_property(pcard, "scale", Vector2.ONE, 0.12)
			pcard.z_index = 0
		)
		_card_nodes.append(pcard)

func _draw() -> void:
	var w := size.x
	var h := size.y

	if in_play_blue_cards.is_empty():
		var empty_pod := Rect2(180, 28, w - 360, h - 42)
		GameDB.draw_pill(self, empty_pod, Color(0.06, 0.12, 0.18, 0.04), Color(0.45, 0.58, 0.68, 0.24), 1, 14)
		draw_string(GameDB.font_sans, Vector2(0, empty_pod.get_center().y + 5.0), "持续生效的随身器物与长期习惯将陈列于此", HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color(0.38, 0.49, 0.58, 0.62))
		return

	var tray := Rect2(6, 4, w - 12, h - 6)
	GameDB.draw_pill(self, tray, Color(0.07, 0.14, 0.20, 0.07), Color(0.46, 0.60, 0.72, 0.32), 1, 14)
	draw_string(GameDB.font_bold, Vector2(20, 19), "随身器物与长期习惯 · %d 项" % in_play_blue_cards.size(), HORIZONTAL_ALIGNMENT_LEFT, w - 40, 11, GameDB.COL_MUTED)
