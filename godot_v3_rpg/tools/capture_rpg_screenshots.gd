extends SceneTree

const OUT_DIR: String = "res://screenshots"
const TARGET_W: int = 1920
const TARGET_H: int = 1080
const SETTLE_FRAMES: int = 6

var _boot_step: int = 0
var _shot_idx: int = 0
var _wait_counter: int = 0
var _prepared_current: bool = false
var _game_root: Control = null
var _temp_save_dir: String = "user://qa_screenshot_isolated_saves"

var _shots: Array[String] = [
	"01_title_screen.png",
	"02_ep01_dual_ward_awake.png",
	"03_ep01_wall_knock_telepathy.png",
	"04_ep01_free_roam_ward.png",
	"05_ep02_night_rabbit_doodle.png",
	"06_ep03_atrium_test.png",
	"07_ep03_xiaoyi_breakout.png",
	"08_ep04_main_brain_vat.png",
	"09_ep05_e3_water_tank_reunion.png",
	"10_ep06_music_box_xiaoyi.png",
	"11_ep06_sky_tree_city.png",
	"12_ep07_neon_memory_choice.png",
	"13_ui_memory_codex.png",
	"14_ui_chapters_and_status.png",
]


func _process(_delta: float) -> bool:
	if _boot_step == 0:
		_boot_step = 1
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(TARGET_W, TARGET_H))
		DisplayServer.window_set_position(Vector2i(0, 0))
		root.size = Vector2i(TARGET_W, TARGET_H)
		root.content_scale_size = Vector2i(TARGET_W, TARGET_H)

		var abs_out := ProjectSettings.globalize_path(OUT_DIR)
		DirAccess.make_dir_recursive_absolute(abs_out)

		var rpg_sfx: Node = root.get_node_or_null("RpgSfx")
		if rpg_sfx != null:
			rpg_sfx.muted = true

		var story_state: Node = root.get_node_or_null("StoryState")
		if story_state != null:
			_cleanup_dir(_temp_save_dir)
			story_state.set_save_dir_for_test(_temp_save_dir)

		var main_packed := load("res://scenes/main.tscn") as PackedScene
		if main_packed == null:
			push_error("Failed to load res://scenes/main.tscn")
			quit(1)
			return true
		_game_root = main_packed.instantiate() as Control
		root.add_child(_game_root)
		return false

	if _boot_step < 4:
		_boot_step += 1
		DisplayServer.window_set_size(Vector2i(TARGET_W, TARGET_H))
		root.size = Vector2i(TARGET_W, TARGET_H)
		return false

	if _shot_idx >= _shots.size():
		var story_state_end: Node = root.get_node_or_null("StoryState")
		if story_state_end != null:
			story_state_end.set_save_dir_for_test("")
		_cleanup_dir(_temp_save_dir)
		print("============================================================")
		print("[Screenshot QA] Successfully captured all %d 1080p screenshots!" % _shots.size())
		print("============================================================")
		quit(0)
		return true

	if not _prepared_current:
		_prepare_shot(_shot_idx)
		_prepared_current = true
		_wait_counter = 0
		return false

	_wait_counter += 1
	if _wait_counter < SETTLE_FRAMES:
		return false

	var fn := _shots[_shot_idx]
	_save_viewport_png(fn)
	_shot_idx += 1
	_prepared_current = false
	_wait_counter = 0
	return false


func _prepare_shot(idx: int) -> void:
	var stage := _game_root.get_stage() as DioramaStage
	var hud: Control = _game_root.get_hud()
	var toast: Control = _game_root.get_toast()
	var rpg_db: Node = root.get_node_or_null("RpgDB")
	var story_state: Node = root.get_node_or_null("StoryState")

	_game_root.close_panels()
	toast.clear_all()

	match idx:
		0:
			# 01_title_screen.png
			_game_root.show_title_screen()
			_advance_sim(0.5, 10)
		1:
			# 02_ep01_dual_ward_awake.png
			_game_root.jump_to_scene(0, 2, 11)
			toast.clear_all()
			hud.complete_typing()
			_advance_sim(0.4, 8)
		2:
			# 03_ep01_wall_knock_telepathy.png
			_game_root.jump_to_scene(0, 4, 12)
			toast.clear_all()
			stage.trigger_fx("telepathy_wave", {"pos": Vector2(240.0, 136.0)})
			stage.trigger_fx("knock_ripple", {"pos": Vector2(240.0, 136.0)})
			hud.complete_typing()
			_advance_sim(0.36, 9)
		3:
			# 04_ep01_free_roam_ward.png
			story_state.visited_hotspots.clear()
			_game_root.jump_to_scene(0, 3, 29)
			toast.clear_all()
			_advance_sim(0.45, 9)
		4:
			# 05_ep02_night_rabbit_doodle.png
			_game_root.jump_to_scene(1, 2, 30)
			toast.clear_all()
			stage.trigger_fx("lights_off", {})
			stage.trigger_fx("wall_doodle_cats", {"active": true})
			stage.trigger_fx("wall_doodle_rabbits", {"active": true})
			stage.trigger_fx("headache_pulse", {"duration": 0.85})
			var lin5 := stage.spawn_or_get_actor("xiaolin")
			lin5.set_pose("clutch_head", "down")
			hud.complete_typing()
			_advance_sim(0.35, 8)
		5:
			# 06_ep03_atrium_test.png
			_game_root.jump_to_scene(2, 2, 13)
			toast.clear_all()
			stage.trigger_fx("transparent_wall_on", {})
			hud.complete_typing()
			_advance_sim(0.9, 15)
		6:
			# 07_ep03_xiaoyi_breakout.png
			_game_root.jump_to_scene(2, 6, 10)
			toast.clear_all()
			stage.trigger_fx("drop_helmet", {"pos": Vector2(216.0, 148.0)})
			stage.trigger_fx("alarm_flash", {"duration": 3.5})
			hud.complete_typing()
			_advance_sim(0.24, 6)
		7:
			# 08_ep04_main_brain_vat.png
			_game_root.jump_to_scene(3, 2, 32)
			stage.trigger_fx("brain_vat_rise", {})
			toast.push_fragment_toast("C103", true)
			hud.complete_typing()
			_advance_sim(1.25, 20)
		8:
			# 09_ep05_e3_water_tank_reunion.png
			_game_root.jump_to_scene(4, 2, 16)
			toast.clear_all()
			stage.trigger_fx("sea_horizon", {})
			hud.complete_typing()
			_advance_sim(0.5, 10)
		9:
			# 10_ep06_music_box_xiaoyi.png
			_game_root.jump_to_scene(5, 0, 52)
			toast.clear_all()
			var yi10 := stage.spawn_or_get_actor("xiaoyi")
			yi10.show_emote("music_note", 3.0)
			stage.trigger_fx("telepathy_wave", {"pos": Vector2(340.0, 136.0)})
			hud.complete_typing()
			_advance_sim(0.36, 9)
		10:
			# 11_ep06_sky_tree_city.png
			_game_root.jump_to_scene(5, 4, 63)
			toast.clear_all()
			hud.complete_typing()
			_advance_sim(0.45, 9)
		11:
			# 12_ep07_neon_memory_choice.png
			_game_root.jump_to_scene(6, 0, 15)
			toast.clear_all()
			stage.trigger_fx("neon_memory", {})
			_advance_sim(0.5, 10)
		12:
			# 13_ui_memory_codex.png
			_unlock_all_for_ui_showcase(rpg_db, story_state)
			_game_root.jump_to_scene(0, 4, 12)
			toast.clear_all()
			_game_root.open_panel("memory")
			_advance_sim(0.3, 6)
		13:
			# 14_ui_chapters_and_status.png
			_unlock_all_for_ui_showcase(rpg_db, story_state)
			_game_root.jump_to_scene(6, 0, 25)
			toast.clear_all()
			_game_root.open_panel("chapters")
			_advance_sim(0.3, 6)


func _unlock_all_for_ui_showcase(rpg_db: Node, story_state: Node) -> void:
	var toast: Control = _game_root.get_toast()
	toast.suppress_toasts = true
	for frag in rpg_db.fragments:
		var fid := str(frag.get("id", ""))
		if not fid.is_empty():
			story_state.unlock_fragment(fid)
	for ep_i in range(7):
		story_state.read_episodes[str(ep_i)] = true
		story_state.record_chapter_snapshot(ep_i)
	toast.suppress_toasts = false
	toast.clear_all()


func _advance_sim(total_sec: float, steps: int) -> void:
	var stage: Node = _game_root.get_stage()
	var hud: Control = _game_root.get_hud()
	var toast: Control = _game_root.get_toast()
	var dt := total_sec / float(maxi(1, steps))
	for _i in range(maxi(1, steps)):
		stage._process(dt)
		hud._process(dt)
		toast._process(dt)


func _save_viewport_png(filename: String) -> void:
	var tex := root.get_texture()
	if tex == null:
		push_error("Viewport texture is null for " + filename)
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		push_error("Captured image is empty for " + filename)
		return
	if img.get_width() != TARGET_W or img.get_height() != TARGET_H:
		img.resize(TARGET_W, TARGET_H, Image.INTERPOLATE_NEAREST)
	var out_abs := ProjectSettings.globalize_path(OUT_DIR.path_join(filename))
	var err := img.save_png(out_abs)
	if err == OK:
		print("[Captured] %s (%dx%d)" % [filename, img.get_width(), img.get_height()])
	else:
		push_error("Failed saving PNG: " + out_abs)


func _cleanup_dir(dir_res: String) -> void:
	var abs_dir := ProjectSettings.globalize_path(dir_res)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var f1 := abs_dir.path_join("memory_fragments_unlocked.json")
	var f2 := abs_dir.path_join("rpg_story_saves.json")
	if FileAccess.file_exists(f1):
		DirAccess.remove_absolute(f1)
	if FileAccess.file_exists(f2):
		DirAccess.remove_absolute(f2)
	DirAccess.remove_absolute(abs_dir)
