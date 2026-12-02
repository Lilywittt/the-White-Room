extends Control

const StageDirectorScript := preload("res://scripts/stage/stage_director.gd")
const DialogueHudScript := preload("res://scripts/ui/dialogue_hud.gd")
const CornerToastScript := preload("res://scripts/ui/corner_toast.gd")
const OverlayPanelsScript := preload("res://scripts/ui/overlay_panels.gd")

var _backdrop: ColorRect = null
var _world_container: Node2D = null
var _diorama_stage: Node2D = null
var _director: Node = null

var _ui_layer: CanvasLayer = null
var _ui_root: Control = null
var _hud: Control = null
var _toast: Control = null
var _overlays: Control = null


class _FallbackActor extends Node2D:
	signal walk_finished(actor_id: String)

	var actor_id: String = ""
	var facing: String = "down"
	var pose: String = "stand"
	var _walking: bool = false
	var _walk_dest: Vector2 = Vector2.ZERO
	var _walk_speed: float = 72.0

	func _process(delta: float) -> void:
		if _walking:
			var diff := _walk_dest - position
			var step := _walk_speed * delta
			if diff.length() <= step:
				position = _walk_dest
				_walking = false
				walk_finished.emit(actor_id)
			else:
				position += diff.normalized() * step

	func set_pose(p_pose: String, p_facing: String = "") -> void:
		pose = p_pose
		if not p_facing.is_empty():
			facing = p_facing

	func snap_to(pos: Vector2, p_facing: String = "") -> void:
		_walking = false
		position = pos
		if not p_facing.is_empty():
			facing = p_facing

	func walk_to(pos: Vector2, speed: float = 72.0) -> void:
		_walk_dest = pos
		_walk_speed = maxf(16.0, speed)
		var d := pos - position
		if absf(d.x) >= absf(d.y):
			facing = "right" if d.x >= 0.0 else "left"
		else:
			facing = "down" if d.y >= 0.0 else "up"
		_walking = true

	func is_walking() -> bool:
		return _walking

	func play_micro_act(_act_name: String) -> void:
		pass

	func show_emote(_emote_type: String, _duration: float = 1.4) -> void:
		pass

	func step_manual(dir: Vector2, delta: float, walkable_rects: Array) -> void:
		if dir.length_squared() <= 0.0001:
			return
		if absf(dir.x) >= absf(dir.y):
			facing = "right" if dir.x >= 0.0 else "left"
		else:
			facing = "down" if dir.y >= 0.0 else "up"
		var cand := position + dir * 78.0 * delta
		if walkable_rects.is_empty():
			position = cand
			return
		for r in walkable_rects:
			if r is Rect2 and r.has_point(cand):
				position = cand
				return
		var first_r: Rect2 = walkable_rects[0]
		position = Vector2(
			clampf(cand.x, first_r.position.x + 2.0, first_r.end.x - 2.0),
			clampf(cand.y, first_r.position.y + 2.0, first_r.end.y - 2.0)
		)


class _FallbackStage extends Node2D:
	var stage_id: String = "ward_dual"
	var lighting: String = "clinical_bright"
	var _actors: Dictionary = {}
	var markers: Array = []

	func load_stage(p_stage_id: String, p_lighting: String = "clinical_bright") -> void:
		stage_id = p_stage_id
		lighting = p_lighting
		queue_redraw()

	func set_lighting(p_lighting: String) -> void:
		lighting = p_lighting
		queue_redraw()

	func get_anchor(_anchor_or_pos: Variant) -> Vector2:
		return Vector2.ZERO

	func get_walkable_rects(_protagonist_id: String) -> Array:
		return []

	func spawn_or_get_actor(actor_id: String) -> Node:
		if _actors.has(actor_id) and is_instance_valid(_actors[actor_id]):
			return _actors[actor_id]
		var a := _FallbackActor.new()
		a.actor_id = actor_id
		a.name = "Actor_%s" % actor_id
		add_child(a)
		_actors[actor_id] = a
		return a

	func remove_actor(actor_id: String) -> void:
		if _actors.has(actor_id):
			var a: Node = _actors[actor_id]
			if is_instance_valid(a):
				a.queue_free()
			_actors.erase(actor_id)

	func clear_actors() -> void:
		for k in _actors.keys():
			var a: Node = _actors[k]
			if is_instance_valid(a):
				a.queue_free()
		_actors.clear()

	func trigger_fx(_fx_name: String, _params: Dictionary = {}) -> void:
		pass

	func set_interactive_markers(p_markers: Array) -> void:
		markers = p_markers.duplicate(true)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color(0.04, 0.045, 0.06, 1.0), true)
		draw_rect(Rect2(56.0, 72.0, 168.0, 132.0), Color(0.88, 0.91, 0.95, 1.0), true)
		draw_rect(Rect2(256.0, 72.0, 168.0, 132.0), Color(0.88, 0.91, 0.95, 1.0), true)
		draw_rect(Rect2(228.0, 64.0, 24.0, 148.0), Color(0.97, 0.98, 1.0, 1.0), true)


func _ready() -> void:
	_fill_full_rect(self)
	if RpgDB.global_theme != null:
		theme = RpgDB.global_theme

	_build_world_layer()
	_build_ui_layer()
	_wire_signals()
	show_title_screen()


func _fill_full_rect(ctrl: Control) -> void:
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func _build_world_layer() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "VoidBackdrop"
	_backdrop.color = Color(0.039, 0.043, 0.055, 1.0)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_fill_full_rect(_backdrop)

	_world_container = Node2D.new()
	_world_container.name = "WorldContainer4x"
	_world_container.scale = Vector2(4.0, 4.0)
	_world_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_world_container)

	_diorama_stage = _instantiate_diorama_stage()
	_diorama_stage.name = "DioramaStage"
	_diorama_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_container.add_child(_diorama_stage)

	_director = StageDirectorScript.new()
	_director.name = "StageDirector"
	add_child(_director)


func _instantiate_diorama_stage() -> Node2D:
	var actor_res_path := "res://scripts/stage/pixel_actor.gd"
	var actor_abs_path := ProjectSettings.globalize_path(actor_res_path)
	if ResourceLoader.exists(actor_res_path) or FileAccess.file_exists(actor_abs_path):
		load(actor_res_path)
	var stage_res_path := "res://scripts/stage/diorama_stage.gd"
	var stage_abs_path := ProjectSettings.globalize_path(stage_res_path)
	if ResourceLoader.exists(stage_res_path) or FileAccess.file_exists(stage_abs_path):
		var script_obj := load(stage_res_path)
		if script_obj != null and script_obj.can_instantiate():
			var inst = script_obj.new()
			if inst is Node2D:
				return inst
	return _FallbackStage.new()


func _build_ui_layer() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "HighResUILayer"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if RpgDB.global_theme != null:
		_ui_root.theme = RpgDB.global_theme
	_ui_layer.add_child(_ui_root)
	_fill_full_rect(_ui_root)

	_hud = DialogueHudScript.new()
	_hud.name = "DialogueHud"
	_ui_root.add_child(_hud)

	_toast = CornerToastScript.new()
	_toast.name = "CornerToast"
	_ui_root.add_child(_toast)

	_overlays = OverlayPanelsScript.new()
	_overlays.name = "OverlayPanels"
	_ui_root.add_child(_overlays)

	_director.setup(_diorama_stage, _hud, _toast)


func _wire_signals() -> void:
	_overlays.start_game_requested.connect(start_new_game)
	_overlays.continue_game_requested.connect(continue_game)
	_overlays.jump_chapter_requested.connect(_on_jump_chapter_requested)
	_overlays.slot_loaded_requested.connect(_on_slot_loaded_requested)
	_overlays.fast_toggle_requested.connect(_on_fast_toggle_requested)
	_overlays.skip_requested.connect(_on_skip_requested)
	_overlays.return_title_requested.connect(_on_return_title_requested)
	_overlays.modal_visibility_changed.connect(_on_modal_visibility_changed)

	_director.fast_mode_changed.connect(func(enabled: bool) -> void:
		_overlays.set_fast_button_active(enabled)
	)
	_director.all_episodes_completed.connect(_on_all_episodes_completed)


func show_title_screen() -> void:
	_director.set_fast_forward(false)
	_director.stop_to_idle()
	_toast.clear_all()
	_setup_title_diorama()
	_overlays.show_title_mode()


func _setup_title_diorama() -> void:
	if _diorama_stage == null:
		return
	if _diorama_stage.has_method("clear_actors"):
		_diorama_stage.clear_actors()
	if _diorama_stage.has_method("set_interactive_markers"):
		_diorama_stage.set_interactive_markers([])
	if _diorama_stage.has_method("load_stage"):
		_diorama_stage.load_stage("ward_dual", "clinical_bright")
	if _diorama_stage.has_method("spawn_or_get_actor"):
		var a51 = _diorama_stage.spawn_or_get_actor("xiaolin")
		if a51 != null:
			if a51.has_method("snap_to"):
				a51.snap_to(Vector2(194.0, 138.0), "right")
			if a51.has_method("set_pose"):
				a51.set_pose("stand", "right")
		var a52 = _diorama_stage.spawn_or_get_actor("xiaoyi")
		if a52 != null:
			if a52.has_method("snap_to"):
				a52.snap_to(Vector2(286.0, 138.0), "left")
			if a52.has_method("set_pose"):
				a52.set_pose("stand", "left")


func start_new_game() -> void:
	RpgDB.ensure_episodes_loaded()
	_toast.suppress_toasts = true
	StoryState.reset_for_new_game()
	_toast.suppress_toasts = false
	_toast.clear_all()
	_overlays.enter_gameplay_mode()
	_director.start_from_progress(0, 0, 0, false)


func continue_game() -> void:
	RpgDB.ensure_episodes_loaded()
	_toast.suppress_toasts = true
	var loaded := StoryState.load_autosave()
	if not loaded:
		StoryState.reset_for_new_game()
	_toast.suppress_toasts = false
	_toast.clear_all()
	_overlays.enter_gameplay_mode()
	_director.start_from_progress(
		StoryState.current_episode_idx,
		StoryState.current_scene_idx,
		StoryState.current_beat_idx,
		false,
		loaded
	)


func jump_to_scene(ep_idx: int, scene_idx: int, beat_idx: int = 0) -> void:
	RpgDB.ensure_episodes_loaded()
	_toast.suppress_toasts = true
	var clean_ep := clampi(ep_idx, 0, RpgDB.get_episode_count() - 1)
	if scene_idx == 0 and beat_idx == 0:
		StoryState.restore_or_init_chapter(clean_ep)
	else:
		StoryState.set_progress(clean_ep, maxi(0, scene_idx), maxi(0, beat_idx))
	_toast.suppress_toasts = false
	_toast.clear_all()
	_overlays.enter_gameplay_mode()
	_director.start_from_progress(clean_ep, maxi(0, scene_idx), maxi(0, beat_idx), true)


func force_advance_step() -> Dictionary:
	if _overlays.is_blocking_world():
		if _overlays.get_active_panel_name() == "title":
			start_new_game()
		else:
			_overlays.close_modal()
	return _director.force_advance_step()


func select_choice(opt_idx: int) -> bool:
	return _director.select_choice_index(opt_idx)


func complete_dialogue_typing() -> void:
	if _hud != null:
		_hud.complete_typing()


func open_panel(panel_name: String) -> void:
	if _overlays != null:
		_overlays.open_panel(panel_name)


func close_panels() -> void:
	if _overlays != null:
		_overlays.close_modal()


func get_stage() -> Node:
	return _diorama_stage


func get_director() -> Node:
	return _director


func get_hud() -> Control:
	return _hud


func get_toast() -> Control:
	return _toast


func get_overlays() -> Control:
	return _overlays


func _on_jump_chapter_requested(ep_idx: int) -> void:
	RpgDB.ensure_episodes_loaded()
	_toast.suppress_toasts = true
	StoryState.restore_or_init_chapter(ep_idx)
	_toast.suppress_toasts = false
	_toast.clear_all()
	_overlays.enter_gameplay_mode()
	_director.start_from_progress(ep_idx, 0, 0, false)


func _on_slot_loaded_requested() -> void:
	RpgDB.ensure_episodes_loaded()
	_toast.clear_all()
	_overlays.enter_gameplay_mode()
	_director.start_from_progress(
		StoryState.current_episode_idx,
		StoryState.current_scene_idx,
		StoryState.current_beat_idx,
		false,
		true
	)


func _on_fast_toggle_requested() -> void:
	_director.toggle_fast_forward()


func _on_skip_requested() -> void:
	_director.set_fast_forward(false)
	_director.skip_to_next_interactive()


func _on_return_title_requested() -> void:
	if not _overlays.is_blocking_world():
		StoryState.save_autosave()
	show_title_screen()


func _on_modal_visibility_changed(is_blocking: bool) -> void:
	if _director != null:
		_director.ui_blocked = is_blocking
		if is_blocking and _director.fast_forward:
			_director.set_fast_forward(false)


func _on_all_episodes_completed() -> void:
	_overlays.show_ending_mode()


func _unhandled_input(event: InputEvent) -> void:
	if _overlays == null or _director == null:
		return

	if _overlays.is_blocking_world():
		if event is InputEventKey:
			var ke_block: InputEventKey = event
			if ke_block.pressed and not ke_block.echo and ke_block.keycode == KEY_ESCAPE:
				var p: String = str(_overlays.get_active_panel_name())
				if p != "title" and p != "ending" and not p.is_empty():
					_overlays.close_modal()
					get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_ESCAPE:
					_overlays.open_panel("save")
					get_viewport().set_input_as_handled()
				KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
					if _hud.handle_confirm_action():
						get_viewport().set_input_as_handled()
					elif _director.try_interact_nearby():
						get_viewport().set_input_as_handled()
				KEY_E:
					if _director.try_interact_nearby():
						get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _director.current_mode == StageDirectorScript.MODE_LINE or _director.current_mode == StageDirectorScript.MODE_HOTSPOT_QUOTE:
				if _hud.handle_confirm_action():
					get_viewport().set_input_as_handled()
			elif _director.current_mode == StageDirectorScript.MODE_WALK_INTERACT or _director.current_mode == StageDirectorScript.MODE_FREE_ROAM:
				if _diorama_stage != null:
					var stage_pos := _diorama_stage.get_local_mouse_position()
					_director.handle_world_click(stage_pos)
					get_viewport().set_input_as_handled()
