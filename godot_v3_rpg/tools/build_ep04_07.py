import json
import os

SEMI_ASCII = chr(59)
SEMI_FULL = chr(65307)

ROOT = r"F:\苍白有瑕的囚笼\godot_v3_rpg"
NOVEL_DIR = r"F:\苍白有瑕的囚笼\原著小说与设定集\01_第一季_逃离圣心医院"
OUT_DIR = os.path.join(ROOT, "data", "episodes")

EP04_FILE = "Episode-04 无选择的糖.md"
EP05_FILE = "Episode-05 墨色晕染的白纸.md"
EP06_FILE = "Episode-06 光与暗的界限.md"
EP07_FILE = "Episode-07 夜色喧嚣落幕.md"

STAGE_ANCHORS = {
    "ward_dual": {
        "left_bed",
        "left_center",
        "left_door",
        "left_wall_edge",
        "left_pod",
        "left_device",
        "left_corner",
        "right_bed",
        "right_center",
        "right_door",
        "right_wall_edge",
        "right_corner",
        "right_far_wall",
    },
    "corridor_ring": {
        "door_51",
        "door_52",
        "door_53",
        "corridor_mid",
        "passage_left",
        "passage_right",
    },
    "surgery_room": {
        "op_bed",
        "op_side",
        "op_console",
        "op_door",
    },
    "atrium_center": {
        "test_desk",
        "brain_vat",
        "glass_wall_left",
        "glass_cell_center",
        "glass_cell_wall",
        "upper_gallery_1",
        "upper_gallery_2",
        "upper_gallery_3",
    },
    "e3_water_tank": {
        "water_tank",
        "tank_side",
        "e3_corridor_corner",
        "e3_chart_desk",
        "e3_room_center",
        "e3_clean_pod",
        "e3_corner",
    },
    "exit_sunlight": {
        "tunnel_mouth",
        "sunlight_edge",
        "grass_fall",
    },
    "sky_tree": {
        "limo_pos",
        "crosswalk",
        "cafe_window",
        "playground_rail",
        "lost_kid_pos",
    },
}

VALID_PORTRAITS = {
    "": {""},
    "xiaolin": {"normal", "pain", "smile", "cold", "shock", "sad", ""},
    "xiaoyi": {"normal", "happy", "worried", "angry", "broken", "sleep", ""},
    "nurse": {"normal", "smile", ""},
    "ye": {"normal", "mock", "shock", ""},
    "liulan": {"normal", "angry", "tired", ""},
    "yangdai": {"normal", "serious", ""},
    "kishi": {"normal", ""},
    "no53": {"normal", "fear", ""},
    "guard": {""},
    "gold_prof": {""},
    "vip_yang": {""},
    "child": {""},
    "rabbit": {""},
}

VALID_SFX = {
    "knock",
    "shatter",
    "tinnitus",
    "alarm",
    "door",
    "water",
    "music_box",
    "type",
    "pickup",
    "whip",
    "step",
    "click",
}


def load_lines(filename: str) -> tuple[str, list[str]]:
    full_path = os.path.join(NOVEL_DIR, filename)
    with open(full_path, "r", encoding="utf-8") as f:
        raw = f.read()
    lines = raw.splitlines()
    if filename == EP07_FILE:
        lines = lines[:87]
        raw = "\n".join(lines)
    return raw, lines


def actor_def(cid: str, anchor: str, facing: str = "down", pose: str = "stand") -> dict:
    return {
        "actor": cid,
        "id": cid,
        "at": anchor,
        "anchor": anchor,
        "facing": facing,
        "pose": pose,
    }


def op_spawn(cid: str, anchor: str, facing: str = "down", pose: str = "stand") -> dict:
    return {
        "op": "spawn",
        "actor": cid,
        "at": anchor,
        "facing": facing,
        "pose": pose,
    }


def op_remove(cid: str) -> dict:
    return {
        "op": "remove",
        "actor": cid,
    }


def op_move(cid: str, to_anchor: str, facing: str = "down", speed: int = 72) -> dict:
    return {
        "op": "move",
        "actor": cid,
        "to": to_anchor,
        "facing": facing,
        "speed": speed,
    }


def op_pose(cid: str, pose: str, facing: str = "down") -> dict:
    return {
        "op": "pose",
        "actor": cid,
        "pose": pose,
        "facing": facing,
    }


def op_micro(cid: str, act_name: str) -> dict:
    return {
        "op": "micro",
        "actor": cid,
        "act": act_name,
    }


def op_emote(cid: str, emote_name: str) -> dict:
    return {
        "op": "emote",
        "actor": cid,
        "emote": emote_name,
    }


def op_fx(fx_name: str) -> dict:
    return {
        "op": "fx",
        "name": fx_name,
    }


def op_sfx(sfx_name: str) -> dict:
    assert sfx_name in VALID_SFX, f"Unknown sfx: {sfx_name}"
    return {
        "op": "sfx",
        "name": sfx_name,
    }


def op_lighting(mode_name: str) -> dict:
    return {
        "op": "lighting",
        "lighting": mode_name,
    }


def op_frag(frag_id: str) -> dict:
    return {
        "op": "grant_fragment",
        "fragment_id": frag_id,
    }


def op_stats(exp_value: int = 0, authority: int = 0, sanity: int = 0, bond: int = 0, truth: int = 0) -> dict:
    return {
        "op": "stat_delta",
        "exp_value": exp_value,
        "authority": authority,
        "sanity": sanity,
        "bond": bond,
        "truth": truth,
    }


def make_line(
    src_file: str,
    text: str,
    speaker: str = "",
    speaker_label: str = "",
    portrait: str = "",
    mode: str = "narration",
    actions: list | None = None,
) -> dict:
    assert text and text.strip(), f"Empty line text in {src_file}"
    assert speaker in VALID_PORTRAITS, f"Invalid speaker: {speaker}"
    assert portrait in VALID_PORTRAITS[speaker], f"Invalid portrait '{portrait}' for speaker '{speaker}'"
    assert SEMI_ASCII not in text and SEMI_FULL not in text, f"Semicolon in text: {text}"
    is_tele = mode == "telepathy"
    ui_mode = "normal" if mode == "speech" else mode
    return {
        "type": "line",
        "speaker": speaker,
        "speaker_label": speaker_label,
        "portrait": portrait,
        "telepathy": is_tele,
        "mode": ui_mode,
        "source_file": src_file,
        "text": text,
        "actions": actions if actions is not None else [],
    }


def make_branch_line(
    src_file: str,
    text: str,
    speaker: str = "",
    speaker_label: str = "",
    portrait: str = "",
    mode: str = "speech",
) -> dict:
    assert text and text.strip(), f"Empty branch text in {src_file}"
    assert speaker in VALID_PORTRAITS
    assert portrait in VALID_PORTRAITS[speaker]
    assert SEMI_ASCII not in text and SEMI_FULL not in text
    is_tele = mode == "telepathy"
    ui_mode = "normal" if mode == "speech" else mode
    return {
        "speaker": speaker,
        "speaker_label": speaker_label,
        "portrait": portrait,
        "telepathy": is_tele,
        "mode": ui_mode,
        "source_file": src_file,
        "text": text,
        "actions": [],
    }


def make_walk(actor: str, target: str, fx: str, sfx: str, radius: int = 18) -> dict:
    assert sfx in VALID_SFX, f"Invalid walk sfx: {sfx}"
    return {
        "type": "walk_interact",
        "actor": actor,
        "target": target,
        "radius": radius,
        "on_reach_fx": fx,
        "on_reach_sfx": sfx,
    }


def build_ep04(lines: list[str]) -> dict:
    sf = EP04_FILE

    def L(n: int) -> str:
        return lines[n - 1]

    # Scene 1: 1.4.1 Ward Dual - Soft Wall & Mind Blade Self-Destruct (Lines 10..74)
    s1_beats = [
        make_line(sf, L(10), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(12), "xiaolin", "", "cold", "monologue", [op_emote("xiaolin", "dots")]),
        make_walk("xiaolin", "left_wall_edge", "wall_soft_dent", "knock", 18),
        make_line(
            sf,
            L(14),
            "xiaolin",
            "",
            "shock",
            "monologue",
            [op_pose("xiaolin", "lean_wall", "right"), op_frag("C101")],
        ),
        make_line(sf, L(16), "xiaolin", "", "normal", "monologue", [op_pose("xiaolin", "stand", "right")]),
        make_line(sf, L(18), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(20), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(22), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(24), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(26), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(28), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(30), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(32), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(34), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(36), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(38), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(40), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(42), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(44), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(46), "xiaolin", "", "cold", "monologue", [op_emote("xiaoyi", "exclaim")]),
        make_line(sf, L(48), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(50), "xiaolin", "", "cold", "monologue"),
        make_line(
            sf,
            L(52),
            "xiaolin",
            "",
            "pain",
            "monologue",
            [
                op_pose("xiaolin", "clutch_head", "down"),
                op_fx("headache_pulse"),
                op_fx("screen_shake"),
                op_sfx("tinnitus"),
                op_frag("C31"),
                op_stats(sanity=-10, truth=5),
            ],
        ),
        make_line(sf, L(54), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(56), "", "", "", "narration"),
        make_line(sf, L(58), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(60), "xiaolin", "", "pain", "monologue", [op_fx("headache_pulse")]),
        make_line(sf, L(62), "", "", "", "narration", [op_pose("xiaolin", "fall", "down")]),
        make_line(
            sf,
            L(64),
            "",
            "",
            "",
            "narration",
            [
                op_fx("door_open_left"),
                op_sfx("door"),
                op_spawn("nurse", "left_door", "down", "stand"),
                op_move("nurse", "left_center", "right", 84),
            ],
        ),
        make_line(sf, L(66), "nurse", "护士", "normal", "speech", [op_emote("nurse", "exclaim")]),
        make_line(sf, L(68), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(70), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(72), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(74), "xiaolin", "", "pain", "monologue", [op_fx("headache_pulse"), op_sfx("tinnitus")]),
    ]

    # Scene 2: 1.4.1 Surgery Room - Water Tank Projection & Yang Dai (Lines 76..184)
    s2_beats = [
        make_line(sf, L(76), "nurse", "护士", "normal", "speech", [op_micro("xiaolin", "shake")]),
        make_line(sf, L(78), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(80), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(82), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(84), "", "", "", "narration", [op_sfx("alarm")]),
        make_line(sf, L(86), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(88), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(90), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(92), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(94), "xiaolin", "51号", "pain", "speech"),
        make_line(sf, L(96), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(98), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(100), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(102), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(104), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(106), "xiaolin", "", "pain", "monologue", [op_fx("headache_pulse")]),
        make_line(sf, L(108), "", "", "", "narration"),
        make_line(sf, L(110), "xiaolin", "51号", "pain", "speech", [op_fx("screen_shake")]),
        make_line(sf, L(112), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(114), "nurse", "护士", "normal", "speech"),
        make_line(
            sf,
            L(116),
            "",
            "",
            "",
            "narration",
            [
                op_spawn("ye", "op_console", "left", "hands_back"),
                op_move("ye", "op_side", "right", 60),
            ],
        ),
        make_line(sf, L(118), "ye", "主人", "mock", "speech"),
        make_line(sf, L(120), "", "", "", "narration", [op_fx("ceiling_projection")]),
        make_line(sf, L(122), "", "", "", "narration"),
        make_line(sf, L(124), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(126), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(128), "", "", "", "narration"),
        make_line(sf, L(130), "", "", "", "narration"),
        make_line(sf, L(132), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(134), "", "", "", "narration", [op_sfx("water"), op_fx("screen_shake")]),
        make_line(sf, L(136), "", "", "", "narration"),
        make_line(sf, L(138), "ye", "主人", "mock", "speech"),
        {
            "type": "choice",
            "choice_id": "ep04_c01_water_tank_threat",
            "options": [
                {
                    "option_id": "opt_feign_indifference",
                    "source_file": sf,
                    "label_text": "你觉得我应该在乎？",
                    "stat_delta": {
                        "exp_value": 5,
                        "authority": 0,
                        "sanity": 5,
                        "bond": 5,
                        "truth": 5,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(142), "ye", "主人", "mock", "speech"),
                        make_branch_line(sf, L(144), "xiaolin", "51号", "cold", "speech"),
                        make_branch_line(sf, L(146), "ye", "主人", "shock", "speech"),
                    ],
                },
                {
                    "option_id": "opt_despair_reply",
                    "source_file": sf,
                    "label_text": "随你的便吧。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 0,
                        "sanity": -8,
                        "bond": -5,
                        "truth": 0,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(140), "xiaolin", "51号", "pain", "speech"),
                        make_branch_line(sf, L(142), "ye", "主人", "mock", "speech"),
                        make_branch_line(sf, L(144), "xiaolin", "51号", "cold", "speech"),
                        make_branch_line(sf, L(146), "ye", "主人", "shock", "speech"),
                    ],
                },
            ],
        },
        make_line(sf, L(148), "", "", "", "narration"),
        make_line(sf, L(150), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(152), "", "", "", "narration"),
        make_line(sf, L(154), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(156), "", "", "", "narration", [op_fx("projection_off")]),
        make_line(sf, L(158), "xiaolin", "", "shock", "monologue", [op_stats(truth=5)]),
        make_line(sf, L(160), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(162), "xiaolin", "", "sad", "monologue"),
        make_line(
            sf,
            L(164),
            "",
            "",
            "",
            "narration",
            [
                op_spawn("yangdai", "op_door", "right", "stand"),
                op_spawn("liulan", "op_door", "right", "stand"),
                op_move("yangdai", "op_console", "left", 68),
                op_move("liulan", "op_side", "right", 72),
            ],
        ),
        make_line(sf, L(166), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(168), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(170), "ye", "主人", "normal", "speech"),
        make_line(sf, L(172), "xiaolin", "", "cold", "monologue", [op_remove("ye"), op_sfx("door")]),
        make_line(sf, L(174), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(176), "", "", "", "narration"),
        make_line(sf, L(178), "liulan", "", "normal", "speech"),
        make_line(sf, L(180), "yangdai", "杨代", "normal", "speech", [op_frag("C10")]),
        make_line(sf, L(182), "liulan", "", "normal", "speech"),
        make_line(sf, L(184), "yangdai", "杨代", "normal", "speech"),
    ]

    # Scene 3: 1.4.1 Atrium Center - Main Brain & Liu Lan Takeover (Lines 186..276)
    s3_beats = [
        make_line(sf, L(186), "", "", "", "narration", [op_fx("wall_transparent"), op_sfx("door")]),
        make_line(sf, L(188), "", "", "", "narration"),
        make_line(
            sf,
            L(190),
            "",
            "",
            "",
            "narration",
            [op_fx("brain_vat_rise"), op_sfx("door"), op_frag("C103")],
        ),
        make_line(sf, L(192), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(194), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(196), "liulan", "", "normal", "speech", [op_pose("liulan", "akimbo", "right")]),
        make_line(sf, L(198), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(200), "liulan", "", "normal", "speech", [op_move("liulan", "test_desk", "left", 68)]),
        make_line(sf, L(202), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(204), "liulan", "", "normal", "speech"),
        make_line(sf, L(206), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(208), "liulan", "", "normal", "speech"),
        make_line(sf, L(210), "", "", "", "narration"),
        make_line(sf, L(212), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(214), "liulan", "", "normal", "speech"),
        make_line(sf, L(216), "xiaolin", "51号", "cold", "speech", [op_frag("C44")]),
        make_line(sf, L(218), "liulan", "", "normal", "speech"),
        make_line(sf, L(220), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(222), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(224), "nurse", "护士", "normal", "speech", [op_stats(truth=5)]),
        make_line(sf, L(226), "liulan", "", "normal", "speech"),
        make_line(sf, L(228), "liulan", "", "normal", "speech"),
        make_line(sf, L(230), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(232), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(234), "liulan", "", "angry", "speech", [op_emote("liulan", "exclaim")]),
        make_line(sf, L(236), "", "", "", "narration"),
        make_line(sf, L(238), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(240), "liulan", "", "normal", "speech"),
        make_line(sf, L(242), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(244), "liulan", "", "normal", "speech"),
        make_line(sf, L(246), "liulan", "", "normal", "speech"),
        make_line(sf, L(248), "", "", "", "narration"),
        make_line(sf, L(250), "liulan", "", "normal", "speech", [op_stats(truth=5)]),
        make_line(sf, L(252), "liulan", "", "normal", "speech"),
        make_line(sf, L(254), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(256), "liulan", "", "normal", "speech"),
        make_line(sf, L(258), "xiaolin", "51号", "sad", "speech"),
        make_line(sf, L(260), "liulan", "", "normal", "speech"),
        make_line(sf, L(262), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(264), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(266), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(268), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(270), "liulan", "", "normal", "speech"),
        make_line(sf, L(272), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(274), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(276), "liulan", "刘岚", "normal", "speech", [op_stats(exp_value=5)]),
    ]

    # Scene 4: 1.4.2 Atrium Center - White Rabbit & No.53 Orange Candy (Lines 281..441)
    s4_beats = [
        make_line(sf, L(281), "", "", "", "narration"),
        make_line(sf, L(283), "xiaolin", "", "normal", "monologue", [op_fx("wall_transparent"), op_frag("C102")]),
        make_line(sf, L(285), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(287), "", "", "", "narration"),
        make_line(sf, L(289), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(291), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(293), "xiaolin", "51号", "smile", "speech"),
        make_line(sf, L(295), "xiaolin", "", "normal", "monologue", [op_fx("telepathy_wave")]),
        make_line(sf, L(297), "", "", "", "narration", [op_move("rabbit", "glass_cell_wall", "left", 80)]),
        make_line(sf, L(299), "xiaolin", "51号", "smile", "speech"),
        make_line(sf, L(301), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(303), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(305), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(307), "", "", "", "narration", [op_micro("rabbit", "jump")]),
        make_line(sf, L(309), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(311), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(313), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(315), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(317), "", "", "", "narration"),
        make_line(sf, L(319), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(321), "", "", "", "narration"),
        make_line(sf, L(323), "", "", "", "narration"),
        make_line(sf, L(325), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(327), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(329), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(331), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(333), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(335), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(337), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(339), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(341), "", "", "", "narration", [op_remove("rabbit")]),
        make_line(sf, L(343), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(345), "liulan", "刘岚", "normal", "speech"),
        make_line(
            sf,
            L(347),
            "",
            "",
            "",
            "narration",
            [
                op_fx("wall_transparent"),
                op_sfx("door"),
                op_spawn("no53", "glass_cell_center", "left", "crouch"),
            ],
        ),
        make_line(sf, L(349), "", "", "", "narration"),
        make_line(sf, L(351), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(353), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(355), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(357), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(359), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(361), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(363), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(365), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(367), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(369), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(371), "xiaolin", "", "normal", "monologue", [op_fx("telepathy_wave")]),
        make_line(sf, L(373), "", "", "", "narration", [op_emote("no53", "exclaim")]),
        make_line(sf, L(375), "", "", "", "narration", [op_move("no53", "glass_cell_wall", "left", 84)]),
        make_line(sf, L(377), "", "", "", "narration"),
        make_line(
            sf,
            L(379),
            "",
            "",
            "",
            "narration",
            [op_pose("gold_prof", "clap", "down"), op_sfx("click")],
        ),
        make_line(sf, L(381), "", "", "", "narration"),
        make_line(sf, L(383), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(385), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(387), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(389), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(391), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(393), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(395), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(397), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(399), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(401), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(403), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(405), "xiaolin", "", "sad", "monologue", [op_frag("C45")]),
        make_line(sf, L(407), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(409), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(411), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(413), "xiaolin", "", "cold", "monologue", [op_pose("xiaolin", "stand", "left")]),
        make_line(sf, L(415), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(417), "xiaolin", "", "cold", "monologue", [op_fx("telepathy_wave"), op_sfx("tinnitus")]),
        make_line(sf, L(419), "xiaolin", "", "cold", "monologue"),
        make_line(
            sf,
            L(421),
            "",
            "",
            "",
            "narration",
            [
                op_move("no53", "glass_cell_center", "left", 96),
                op_pose("no53", "fall", "left"),
                op_fx("screen_shake"),
            ],
        ),
        make_line(sf, L(423), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(425), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(427), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(429), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(431), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(433), "", "", "", "narration"),
        make_line(sf, L(435), "liulan", "刘岚", "normal", "speech", [op_stats(exp_value=10, sanity=-5)]),
        make_line(sf, L(437), "", "", "", "narration"),
        make_line(sf, L(439), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(441), "xiaolin", "", "smile", "monologue"),
    ]

    # Scene 5: 1.4.2 Ward Dual - Clean Pod & Secret Candy Deal + Free Roam (Lines 443..525)
    s5_beats = [
        make_line(sf, L(443), "", "", "", "narration"),
        make_line(sf, L(445), "xiaolin", "", "normal", "monologue", [op_frag("C38"), op_stats(truth=5)]),
        make_line(
            sf,
            L(447),
            "",
            "",
            "",
            "narration",
            [
                op_sfx("door"),
                op_spawn("nurse", "left_door", "down", "stand"),
                op_move("nurse", "left_center", "down", 68),
            ],
        ),
        make_line(sf, L(449), "xiaolin", "", "normal", "monologue", [op_pose("xiaolin", "lie_bed", "up")]),
        make_line(sf, L(451), "", "", "", "narration", [op_fx("foam_wash"), op_sfx("water")]),
        make_line(
            sf,
            L(453),
            "liulan",
            "刘岚",
            "normal",
            "speech",
            [
                op_sfx("door"),
                op_spawn("liulan", "left_door", "down", "stand"),
                op_move("liulan", "left_center", "left", 74),
                op_remove("nurse"),
            ],
        ),
        make_line(sf, L(455), "", "", "", "narration"),
        make_line(sf, L(457), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(459), "xiaolin", "", "normal", "monologue", [op_pose("xiaolin", "stand", "right")]),
        make_line(sf, L(461), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(463), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(465), "", "", "", "narration", [op_sfx("click")]),
        make_line(sf, L(467), "", "", "", "narration"),
        make_line(sf, L(469), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(471), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(473), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(475), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(477), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(479), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(481), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(483), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(485), "xiaolin", "51号", "sad", "speech"),
        make_line(sf, L(487), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(489), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(491), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(493), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(495), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(497), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(499), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(501), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(503), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(505), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(507), "", "", "", "narration", [op_move("liulan", "left_wall_edge", "left", 66)]),
        make_line(sf, L(509), "", "", "", "narration", [op_move("liulan", "left_center", "left", 66)]),
        make_line(sf, L(511), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(513), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(515), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(517), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(519), "liulan", "刘岚", "angry", "speech"),
        {
            "type": "choice",
            "choice_id": "ep04_c02_secret_deal",
            "options": [
                {
                    "option_id": "opt_demand_outing",
                    "source_file": sf,
                    "label_text": "我要一个外出活动的机会。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 10,
                        "sanity": 0,
                        "bond": 0,
                        "truth": 5,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(521), "xiaolin", "51号", "cold", "speech"),
                    ],
                },
                {
                    "option_id": "opt_protect_sister_first",
                    "source_file": sf,
                    "label_text": "我要你们把对52号的手术无限期停止。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 5,
                        "sanity": 0,
                        "bond": 10,
                        "truth": 0,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(473), "xiaolin", "51号", "cold", "speech"),
                        make_branch_line(sf, L(521), "xiaolin", "51号", "cold", "speech"),
                    ],
                },
            ],
        },
        make_line(
            sf,
            "我们都知道彼此在打什么算盘。总得给我点希望，不是吗？",
            "xiaolin",
            "51号",
            "smile",
            "speech",
            [op_frag("C104")],
        ),
        make_line(
            sf,
            L(523),
            "liulan",
            "刘岚",
            "normal",
            "speech",
            [op_remove("liulan"), op_sfx("door")],
        ),
        make_line(
            sf,
            L(525),
            "xiaolin",
            "",
            "normal",
            "monologue",
            [op_move("xiaolin", "left_center", "down", 68)],
        ),
    ]

    return {
        "episode_id": "ep04",
        "episode_num": 4,
        "episode_key": "Episode-04",
        "chapter_title": "无选择的糖",
        "source_file": sf,
        "scenes": [
            {
                "scene_id": "ep04_s01_soft_wall",
                "section_anchor": "【1.4.1】",
                "stage_id": "ward_dual",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "left_center", "right", "stand"),
                    actor_def("xiaoyi", "right_door", "up", "stand"),
                ],
                "beats": s1_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep04_s02_water_tank_projection",
                "section_anchor": "【1.4.1】",
                "stage_id": "surgery_room",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "op_bed", "down", "lie_bed"),
                    actor_def("nurse", "op_side", "right", "stand"),
                ],
                "beats": s2_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep04_s03_main_brain",
                "section_anchor": "【1.4.1】",
                "stage_id": "atrium_center",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "test_desk", "right", "stand"),
                    actor_def("nurse", "glass_wall_left", "left", "stand"),
                    actor_def("liulan", "test_desk", "left", "stand"),
                    actor_def("yangdai", "upper_gallery_2", "down", "stand"),
                    actor_def("gold_prof", "upper_gallery_3", "left", "stand"),
                ],
                "beats": s3_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep04_s04_rabbit_and_no53",
                "section_anchor": "【1.4.2】",
                "stage_id": "atrium_center",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "glass_wall_left", "right", "stand"),
                    actor_def("nurse", "test_desk", "right", "stand"),
                    actor_def("liulan", "test_desk", "right", "stand"),
                    actor_def("rabbit", "glass_cell_center", "left", "stand"),
                    actor_def("yangdai", "upper_gallery_2", "down", "stand"),
                    actor_def("gold_prof", "upper_gallery_3", "down", "stand"),
                ],
                "beats": s4_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep04_s05_candy_deal",
                "section_anchor": "【1.4.2】",
                "stage_id": "ward_dual",
                "lighting": "clinical_dim",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "left_pod", "right", "stand"),
                ],
                "beats": s5_beats,
                "free_roam": {
                    "enabled": True,
                    "protagonist": "xiaolin",
                    "advance_anchor": [140, 80],
                    "hotspots": [
                        {
                            "id": "hs_ep04_ring_structure",
                            "anchor": "left_wall_edge",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(445),
                            "fragment_id": "C38",
                        },
                        {
                            "id": "hs_ep04_clean_pod",
                            "anchor": "left_pod",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(451),
                            "fragment_id": "",
                        },
                        {
                            "id": "hs_ep04_secret_deal",
                            "anchor": "left_bed",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": "我们都知道彼此在打什么算盘。总得给我点希望，不是吗？",
                            "fragment_id": "C104",
                        },
                    ],
                },
            },
        ],
    }


def build_ep05(lines: list[str]) -> dict:
    sf = EP05_FILE

    def L(n: int) -> str:
        return lines[n - 1]

    # Scene 1: 1.5.1 E3 Water Tank - Xiaoyi's Ordeal & Dissociation (Lines 10..242)
    s1_beats = [
        make_line(
            sf,
            L(10),
            "xiaoyi",
            "单小伊",
            "angry",
            "speech",
            [op_sfx("water"), op_fx("screen_shake")],
        ),
        make_line(sf, L(12), "", "", "", "narration"),
        make_line(sf, L(14), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(16), "xiaoyi", "单小伊", "angry", "speech"),
        make_line(sf, L(18), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(20), "xiaoyi", "", "angry", "monologue"),
        make_line(sf, L(22), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(24), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(26), "xiaoyi", "单小伊", "angry", "speech"),
        make_line(sf, L(28), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(30), "", "", "", "narration"),
        make_line(sf, L(32), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(34), "", "", "", "narration"),
        make_line(
            sf,
            L(36),
            "",
            "",
            "",
            "narration",
            [
                op_sfx("water"),
                op_fx("headache_pulse"),
                op_fx("screen_shake"),
                op_frag("C32"),
            ],
        ),
        make_line(sf, L(38), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(40), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(42), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(44), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(46), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(48), "", "", "", "narration"),
        make_line(sf, L(50), "", "", "", "narration"),
        make_line(sf, L(52), "", "", "", "narration"),
        make_line(sf, L(54), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(56), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(58), "xiaoyi", "单小伊", "angry", "speech"),
        make_line(sf, L(60), "", "", "", "narration"),
        make_line(sf, L(62), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(64), "", "", "", "narration"),
        make_line(sf, L(66), "xiaoyi", "单小伊", "angry", "speech"),
        make_line(sf, L(68), "", "", "", "narration", [op_sfx("water"), op_fx("headache_pulse")]),
        make_line(sf, L(70), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(72), "", "", "", "narration"),
        make_line(sf, L(74), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(76), "", "", "", "narration"),
        make_line(sf, L(78), "", "", "", "narration"),
        make_line(sf, L(80), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(82), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(84), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(86), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(88), "", "", "", "narration"),
        make_line(sf, L(90), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(92), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(94), "", "", "", "narration"),
        make_line(sf, L(96), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(98), "", "", "", "narration"),
        make_line(sf, L(100), "", "", "", "narration"),
        make_line(sf, L(102), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(104), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(106), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(108), "", "", "", "narration"),
        make_line(sf, L(110), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(112), "ye", "叶老师", "normal", "speech"),
        make_line(sf, L(114), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(116), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(118), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(120), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(122), "", "", "", "narration"),
        make_line(sf, L(124), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(126), "", "", "", "narration"),
        make_line(sf, L(128), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(130), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(132), "ye", "叶老师", "normal", "speech"),
        make_line(sf, L(134), "xiaoyi", "", "worried", "monologue", [op_emote("xiaoyi", "heart")]),
        make_line(sf, L(136), "xiaoyi", "", "worried", "monologue", [op_stats(bond=5)]),
        make_line(sf, L(138), "", "", "", "narration", [op_sfx("water")]),
        make_line(sf, L(140), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(142), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(144), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(146), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(148), "", "", "", "narration"),
        make_line(sf, L(150), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(152), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(154), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(156), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(158), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(160), "", "", "", "narration"),
        make_line(sf, L(162), "", "", "", "narration"),
        make_line(sf, L(164), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(166), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(168), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(170), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(172), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(174), "", "", "", "narration"),
        make_line(sf, L(176), "", "", "", "narration"),
        make_line(sf, L(178), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(180), "", "", "", "narration"),
        make_line(
            sf,
            L(182),
            "",
            "",
            "",
            "narration",
            [
                op_move("xiaoyi", "e3_corridor_corner", "right", 72),
                op_pose("xiaoyi", "sit_curl", "right"),
            ],
        ),
        make_line(sf, L(184), "", "", "", "narration"),
        make_line(sf, L(186), "", "", "", "narration", [op_move("ye", "e3_chart_desk", "left", 62)]),
        make_line(sf, L(188), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(190), "", "", "", "narration"),
        make_line(sf, L(192), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(194), "", "", "", "narration"),
        make_line(sf, L(196), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(198), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(200), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(202), "", "", "", "narration"),
        make_line(sf, L(204), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(206), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(208), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(210), "kishi", "岸本", "normal", "speech", [op_stats(truth=5)]),
        make_line(sf, L(212), "ye", "叶老师", "normal", "speech"),
        make_line(sf, L(214), "kishi", "岸本", "normal", "speech", [op_stats(truth=8)]),
        make_line(sf, L(216), "ye", "叶老师", "mock", "speech"),
        make_line(sf, L(218), "", "", "", "narration"),
        make_line(sf, L(220), "", "", "", "narration", [op_move("ye", "tank_side", "left", 58)]),
        make_line(sf, L(222), "", "", "", "narration", [op_move("guard", "e3_corridor_corner", "left", 76)]),
        make_line(sf, L(224), "xiaoyi", "单小伊", "broken", "speech", [op_fx("screen_shake")]),
        make_line(sf, L(226), "", "", "", "narration"),
        make_line(sf, L(228), "xiaoyi", "单小伊", "broken", "speech"),
        make_line(sf, L(230), "", "", "", "narration", [op_move("xiaoyi", "tank_side", "left", 60)]),
        make_line(sf, L(232), "", "", "", "narration"),
        make_line(sf, L(234), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(236), "", "", "", "narration"),
        make_line(sf, L(238), "xiaoyi", "", "broken", "monologue", [op_stats(sanity=-12)]),
        make_line(sf, L(240), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(242), "", "", "", "narration"),
    ]

    # Scene 2: 1.5.2 Ward Dual - Electric Whip Defiance (Lines 247..309)
    s2_beats = [
        make_line(sf, L(247), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(249), "", "", "", "narration"),
        make_line(sf, L(251), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(253), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(255), "", "", "", "narration"),
        make_line(sf, L(257), "", "", "", "narration"),
        make_line(sf, L(259), "", "", "", "narration"),
        make_line(sf, L(261), "", "", "", "narration"),
        {
            "type": "choice",
            "choice_id": "ep05_c01_visit_sister",
            "options": [
                {
                    "option_id": "opt_insist_visit",
                    "source_file": sf,
                    "label_text": "我可以线下看看她吗，到她的房间里。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 5,
                        "sanity": -5,
                        "bond": 25,
                        "truth": 0,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(263), "xiaolin", "51号", "sad", "speech"),
                        make_branch_line(sf, L(265), "liulan", "刘岚", "normal", "speech"),
                        make_branch_line(sf, L(267), "xiaolin", "", "normal", "monologue"),
                        make_branch_line(sf, L(269), "xiaolin", "", "normal", "monologue"),
                        make_branch_line(sf, L(271), "xiaolin", "51号", "cold", "speech"),
                        make_branch_line(sf, L(273), "liulan", "刘岚", "angry", "speech"),
                    ],
                },
                {
                    "option_id": "opt_question_abuse",
                    "source_file": sf,
                    "label_text": "她被虐待了？",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 0,
                        "sanity": 0,
                        "bond": 12,
                        "truth": 5,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(275), "xiaolin", "51号", "cold", "speech"),
                        make_branch_line(sf, L(277), "xiaolin", "51号", "cold", "speech"),
                    ],
                },
            ],
        },
        make_line(sf, L(279), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(281), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(283), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(285), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(287), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(289), "xiaolin", "51号", "sad", "speech"),
        make_line(sf, L(291), "liulan", "刘岚", "angry", "speech"),
        make_line(
            sf,
            L(293),
            "",
            "",
            "",
            "narration",
            [
                op_pose("liulan", "whip", "left"),
                op_move("xiaolin", "left_corner", "right", 84),
                op_pose("xiaolin", "sit_curl", "right"),
                op_sfx("whip"),
                op_fx("screen_shake"),
                op_fx("headache_pulse"),
            ],
        ),
        make_line(sf, L(295), "xiaolin", "51号", "pain", "speech", [op_frag("C34")]),
        make_line(sf, L(297), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(299), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(301), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(303), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(305), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(307), "", "", "", "narration", [op_sfx("whip"), op_fx("screen_shake")]),
        make_line(sf, L(309), "liulan", "刘岚", "tired", "speech", [op_pose("liulan", "stand", "left")]),
    ]

    # Scene 3: 1.5.2 E3 Observation Room - Walk to Xiaoyi & Blue Sea Horizon (Lines 311..369)
    s3_beats = [
        make_line(sf, L(311), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(313), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(315), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(317), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(319), "xiaolin", "", "pain", "monologue"),
        make_walk("xiaolin", "e3_corner", "sea_horizon", "step", 18),
        make_line(sf, L(321), "xiaolin", "小林", "sad", "telepathy"),
        make_line(sf, L(323), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(325), "", "", "", "narration"),
        make_line(sf, L(327), "xiaolin", "", "shock", "monologue", [op_micro("xiaoyi", "tremble")]),
        make_line(sf, L(329), "xiaolin", "小林", "sad", "telepathy"),
        make_line(sf, L(331), "xiaoyi", "单小伊", "sleep", "speech"),
        make_line(sf, L(333), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(335), "xiaolin", "", "shock", "monologue", [op_fx("sea_horizon")]),
        make_line(sf, L(337), "", "", "", "narration"),
        make_line(sf, L(339), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(341), "xiaolin", "", "smile", "monologue", [op_frag("C30")]),
        make_line(sf, L(343), "xiaoyi", "单小伊", "sleep", "telepathy"),
        make_line(sf, L(345), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(347), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(349), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(351), "xiaoyi", "单小伊", "sleep", "telepathy"),
        make_line(sf, L(353), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(355), "", "", "", "narration"),
        make_line(sf, L(357), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(359), "xiaolin", "", "smile", "monologue", [op_stats(sanity=8, bond=10)]),
        make_line(sf, L(361), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(363), "xiaoyi", "单小伊", "sleep", "speech"),
        make_line(sf, L(365), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(367), "xiaoyi", "单小伊", "sleep", "speech"),
        make_line(sf, L(369), "", "", "", "narration"),
    ]

    # Scene 4: 1.5.2 Ward Dual - Scattered Candy, Dropped Files & Midnight Wager + Free Roam (Lines 371..455)
    s4_beats = [
        make_line(sf, L(371), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(373), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(375), "liulan", "刘岚", "angry", "speech", [op_micro("xiaolin", "step_back")]),
        make_line(sf, L(377), "", "", "", "narration"),
        make_line(sf, L(379), "", "", "", "narration", [op_sfx("click"), op_frag("C105")]),
        make_line(sf, L(381), "xiaolin", "", "normal", "monologue"),
        make_line(
            sf,
            L(383),
            "",
            "",
            "",
            "narration",
            [
                op_fx("door_open_left"),
                op_sfx("door"),
                op_spawn("yangdai", "left_door", "down", "stand"),
            ],
        ),
        make_line(sf, L(385), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(387), "", "", "", "narration", [op_sfx("shatter"), op_frag("C14")]),
        make_line(sf, L(389), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(391), "liulan", "刘岚", "angry", "speech", [op_emote("liulan", "exclaim")]),
        make_line(sf, L(393), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(395), "liulan", "刘岚", "normal", "speech"),
        make_line(
            sf,
            L(397),
            "yangdai",
            "杨代",
            "normal",
            "speech",
            [op_remove("yangdai"), op_remove("liulan"), op_sfx("door")],
        ),
        make_line(
            sf,
            L(399),
            "",
            "",
            "",
            "narration",
            [
                op_lighting("night_dark"),
                op_move("xiaolin", "left_bed", "right", 68),
                op_pose("xiaolin", "lie_bed", "right"),
                op_spawn("liulan", "left_door", "down", "stand"),
                op_move("liulan", "left_center", "left", 68),
            ],
        ),
        make_line(sf, L(401), "xiaolin", "51号", "smile", "speech"),
        make_line(sf, L(403), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(405), "xiaolin", "51号", "smile", "speech"),
        make_line(sf, L(407), "", "", "", "narration"),
        make_line(
            sf,
            L(409),
            "",
            "",
            "",
            "narration",
            [
                op_move("liulan", "left_bed", "up", 62),
                op_pose("liulan", "lie_bed", "up"),
            ],
        ),
        make_line(sf, L(411), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(413), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(415), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(417), "liulan", "刘岚", "normal", "speech", [op_stats(truth=8)]),
        make_line(sf, L(419), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(421), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(423), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(425), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(427), "xiaolin", "51号", "cold", "speech", [op_frag("C39")]),
        make_line(sf, L(429), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(431), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(433), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(435), "xiaolin", "51号", "cold", "speech"),
        make_line(sf, L(437), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(439), "xiaolin", "51号", "smile", "speech"),
        make_line(sf, L(441), "", "", "", "narration"),
        make_line(sf, L(443), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(445), "xiaolin", "51号", "smile", "speech", [op_frag("C06")]),
        make_line(sf, L(447), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(449), "xiaolin", "51号", "normal", "speech"),
        make_line(sf, L(451), "liulan", "刘岚", "tired", "speech"),
        make_line(sf, L(453), "", "", "", "narration", [op_pose("liulan", "stand", "up")]),
        make_line(
            sf,
            L(455),
            "liulan",
            "刘岚",
            "tired",
            "speech",
            [op_remove("liulan"), op_sfx("door"), op_pose("xiaolin", "stand", "down")],
        ),
    ]

    # Scene 5: 1.5.2 Atrium Center - May 31st Showcase & Transparent Cell (Lines 457..533)
    s5_beats = [
        make_line(sf, L(457), "", "", "", "narration"),
        make_line(sf, L(459), "liulan", "刘岚", "tired", "speech"),
        make_line(sf, L(461), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(463), "", "", "", "narration", [op_micro("rabbit", "jump")]),
        make_line(sf, L(465), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(467), "", "", "", "narration"),
        make_line(sf, L(469), "yangdai", "杨代", "normal", "speech"),
        make_line(
            sf,
            L(471),
            "",
            "",
            "",
            "narration",
            [
                op_fx("wall_transparent"),
                op_remove("rabbit"),
                op_spawn("xiaoyi", "glass_cell_center", "left", "stand"),
            ],
        ),
        make_line(sf, L(473), "xiaolin", "小林", "sad", "telepathy"),
        make_line(sf, L(475), "xiaolin", "小林", "normal", "telepathy"),
        make_line(sf, L(477), "", "", "", "narration"),
        make_line(sf, L(479), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(481), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(483), "xiaolin", "", "cold", "monologue", [op_fx("telepathy_wave")]),
        make_line(sf, L(485), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(487), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(489), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(491), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(493), "", "", "", "narration"),
        make_line(sf, L(495), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(497), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(499), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(501), "", "", "", "narration"),
        make_line(sf, L(503), "xiaolin", "", "cold", "monologue"),
        make_line(
            sf,
            L(505),
            "",
            "",
            "",
            "narration",
            [
                op_pose("vip_yang", "clap", "down"),
                op_sfx("click"),
                op_stats(exp_value=15, authority=10, sanity=-8),
            ],
        ),
        make_line(sf, L(507), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(509), "", "", "", "narration", [op_sfx("click")]),
        make_line(sf, L(511), "", "", "", "narration"),
        make_line(sf, L(513), "", "", "", "narration"),
        make_line(sf, L(515), "", "", "", "narration"),
        make_line(sf, L(517), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(519), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(521), "xiaolin", "小林", "sad", "telepathy"),
        make_line(sf, L(523), "", "", "", "narration"),
        make_line(
            sf,
            L(525),
            "",
            "",
            "",
            "narration",
            [
                op_pose("xiaoyi", "sit_curl", "left"),
                op_fx("wall_opaque"),
                op_frag("C46"),
            ],
        ),
        make_line(sf, L(527), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(529), "xiaolin", "小林", "cold", "telepathy"),
        make_line(sf, L(531), "", "", "", "narration"),
        make_line(sf, L(533), "xiaolin", "", "sad", "monologue"),
    ]

    return {
        "episode_id": "ep05",
        "episode_num": 5,
        "episode_key": "Episode-05",
        "chapter_title": "墨色晕染的白纸",
        "source_file": sf,
        "scenes": [
            {
                "scene_id": "ep05_s01_water_tank_ordeal",
                "section_anchor": "【1.5.1】",
                "stage_id": "e3_water_tank",
                "lighting": "clinical_dim",
                "protagonist": "xiaoyi",
                "actors": [
                    actor_def("xiaoyi", "water_tank", "right", "sit_curl"),
                    actor_def("guard", "tank_side", "left", "stand"),
                    actor_def("ye", "tank_side", "left", "hands_back"),
                    actor_def("kishi", "e3_chart_desk", "left", "stand"),
                ],
                "beats": s1_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaoyi", "hotspots": []},
            },
            {
                "scene_id": "ep05_s02_whip_defiance",
                "section_anchor": "【1.5.2】",
                "stage_id": "ward_dual",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "left_center", "right", "stand"),
                    actor_def("liulan", "left_center", "left", "akimbo"),
                ],
                "beats": s2_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep05_s03_blue_sea_touch",
                "section_anchor": "【1.5.2】",
                "stage_id": "e3_water_tank",
                "lighting": "clinical_dim",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "e3_room_center", "right", "stand"),
                    actor_def("xiaoyi", "e3_corner", "left", "lie_bed"),
                    actor_def("liulan", "e3_clean_pod", "right", "stand"),
                    actor_def("kishi", "e3_chart_desk", "right", "stand"),
                ],
                "beats": s3_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep05_s04_midnight_wager",
                "section_anchor": "【1.5.2】",
                "stage_id": "ward_dual",
                "lighting": "clinical_dim",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "left_center", "up", "sit_curl"),
                    actor_def("liulan", "left_door", "down", "stand"),
                ],
                "beats": s4_beats,
                "free_roam": {
                    "enabled": True,
                    "protagonist": "xiaolin",
                    "advance_anchor": "left_pod",
                    "hotspots": [
                        {
                            "id": "hs_ep05_floor_candy",
                            "anchor": "left_center",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(379),
                            "fragment_id": "C105",
                        },
                        {
                            "id": "hs_ep05_dropped_files",
                            "anchor": [140, 82],
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(387),
                            "fragment_id": "C14",
                        },
                        {
                            "id": "hs_ep05_bed_wager",
                            "anchor": "left_wall_edge",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(445),
                            "fragment_id": "C06",
                        },
                    ],
                },
            },
            {
                "scene_id": "ep05_s05_atrium_showcase",
                "section_anchor": "【1.5.2】",
                "stage_id": "atrium_center",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "test_desk", "right", "stand"),
                    actor_def("rabbit", "glass_cell_center", "left", "stand"),
                    actor_def("nurse", "glass_wall_left", "left", "stand"),
                    actor_def("liulan", "test_desk", "up", "stand"),
                    actor_def("ye", "upper_gallery_1", "down", "hands_back"),
                    actor_def("vip_yang", "upper_gallery_2", "down", "stand"),
                    actor_def("yangdai", "upper_gallery_3", "down", "stand"),
                ],
                "beats": s5_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
        ],
    }


def build_ep06(lines: list[str]) -> dict:
    sf = EP06_FILE

    def L(n: int) -> str:
        return lines[n - 1]

    raw_310 = L(310)
    assert SEMI_FULL in raw_310
    idx_semi = raw_310.index(SEMI_FULL)
    idx_open_quote = raw_310.index("“")
    part_310_a = raw_310[idx_open_quote + 1 : idx_semi]
    part_310_b = raw_310[idx_semi + 1 : -1]
    assert part_310_a in raw_310 and part_310_b in raw_310
    assert SEMI_FULL not in part_310_a and SEMI_FULL not in part_310_b

    # Scene 1: 1.6.1 E3 Clean Pod & Silent Music Box (Protagonist: xiaoyi, Lines 10..132)
    s1_beats = [
        make_line(
            sf,
            L(10),
            "",
            "",
            "",
            "narration",
            [op_fx("foam_wash"), op_sfx("water"), op_frag("C58")],
        ),
        make_line(sf, L(12), "", "", "", "narration"),
        make_line(sf, L(14), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(16), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(18), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(20), "xiaoyi", "", "broken", "monologue", [op_micro("xiaoyi", "tremble")]),
        make_line(sf, L(22), "", "", "", "narration"),
        make_line(sf, L(24), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(26), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(28), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(30), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(32), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(34), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(36), "xiaoyi", "", "broken", "monologue"),
        make_line(
            sf,
            L(38),
            "xiaoyi",
            "",
            "broken",
            "monologue",
            [op_fx("headache_pulse"), op_stats(sanity=-5)],
        ),
        make_line(sf, L(40), "", "", "", "narration"),
        make_line(sf, L(42), "", "", "", "narration"),
        make_line(sf, L(44), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(46), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(48), "", "", "", "narration", [op_sfx("step")]),
        make_line(sf, L(50), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(52), "", "", "", "narration"),
        make_line(sf, L(54), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(56), "", "", "", "narration"),
        make_line(sf, L(58), "", "", "", "narration"),
        make_line(sf, L(60), "", "", "", "narration"),
        make_line(sf, L(62), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(64), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(66), "", "", "", "narration"),
        make_line(sf, L(68), "", "", "", "narration"),
        make_line(sf, L(70), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(72), "xiaolin", "小林", "sad", "telepathy"),
        make_line(sf, L(74), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(76), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(78), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(80), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(82), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(84), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(86), "xiaoyi", "", "broken", "monologue"),
        make_line(
            sf,
            L(88),
            "",
            "",
            "",
            "narration",
            [
                op_lighting("clinical_dim"),
                op_pose("xiaoyi", "stand", "right"),
                op_spawn("nurse", "e3_room_center", "left", "stand"),
                op_spawn("kishi", "e3_chart_desk", "right", "stand"),
                op_spawn("liulan", "e3_corner", "left", "stand"),
            ],
        ),
        make_line(sf, L(90), "", "", "", "narration"),
        make_line(sf, L(92), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(94), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(96), "", "", "", "narration"),
        make_line(sf, L(98), "nurse", "护士", "normal", "speech"),
        make_walk("xiaoyi", "e3_room_center", "telepathy_wave", "music_box", 18),
        make_line(sf, L(100), "xiaoyi", "单小伊", "normal", "speech"),
        make_line(sf, L(102), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(104), "xiaoyi", "单小伊", "normal", "speech"),
        make_line(sf, L(106), "", "", "", "narration", [op_emote("xiaoyi", "exclaim")]),
        make_line(sf, L(108), "", "", "", "narration", [op_frag("C03")]),
        make_line(sf, L(110), "nurse", "护士", "normal", "speech"),
        make_line(
            sf,
            L(112),
            "xiaoyi",
            "单小伊",
            "broken",
            "speech",
            [op_sfx("music_box"), op_emote("xiaoyi", "music")],
        ),
        make_line(sf, L(114), "", "", "", "narration"),
        make_line(sf, L(116), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(118), "liulan", "刘岚", "tired", "speech"),
        make_line(sf, L(120), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(122), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(124), "kishi", "岸本", "normal", "speech"),
        make_line(sf, L(126), "liulan", "刘岚", "tired", "speech"),
        make_line(sf, L(128), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(130), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(132), "xiaoyi", "", "worried", "monologue", [op_stats(bond=5, truth=5)]),
    ]

    # Scene 2: 1.6.1 Atrium Center - June 1st Exhaustion Facing No.53 (Protagonist: xiaoyi, Lines 134..172)
    s2_beats = [
        make_line(sf, L(134), "", "", "", "narration"),
        make_line(sf, L(136), "", "", "", "narration"),
        make_line(sf, L(138), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(140), "", "", "", "narration"),
        make_line(sf, L(142), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(144), "", "", "", "narration"),
        make_line(sf, L(146), "xiaoyi", "", "worried", "monologue", [op_fx("wall_transparent")]),
        make_line(sf, L(148), "", "", "", "narration"),
        make_line(sf, L(150), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(152), "", "", "", "narration", [op_move("no53", "glass_cell_wall", "left", 80)]),
        make_line(sf, L(154), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(156), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(158), "", "", "", "narration", [op_move("no53", "glass_cell_center", "left", 88)]),
        make_line(sf, L(160), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(162), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(164), "", "", "", "narration"),
        make_line(sf, L(166), "", "", "", "narration"),
        make_line(sf, L(168), "", "", "", "narration"),
        make_line(sf, L(170), "liulan", "刘岚", "angry", "speech"),
        make_line(sf, L(172), "", "", "", "narration"),
    ]

    # Scene 3: 1.6.1 E3 Pure White Room - Party Outside & Xiaoyi Free Roam (Lines 174..182)
    s3_beats = [
        make_line(sf, L(174), "", "", "", "narration"),
        make_line(sf, L(176), "", "", "", "narration", [op_pose("xiaoyi", "lie_bed", "down")]),
        make_line(sf, L(178), "", "", "", "narration", [op_sfx("click")]),
        make_line(sf, L(180), "", "", "", "narration"),
        make_line(sf, L(182), "xiaoyi", "", "broken", "monologue", [op_pose("xiaoyi", "stand", "down")]),
    ]

    # Scene 4: 1.6.3 Ward Dual - Xiaolin Receives Pill Bottle for Outing (Lines 186..210)
    s4_beats = [
        make_line(sf, L(186), "liulan", "刘岚", "normal", "speech", [op_emote("liulan", "star")]),
        make_line(sf, L(188), "xiaolin", "单小林", "smile", "speech"),
        make_line(sf, L(190), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(192), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(194), "", "", "", "narration"),
        make_line(sf, L(196), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(198), "liulan", "刘岚", "normal", "speech", [op_stats(authority=10, truth=8)]),
        make_line(sf, L(200), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(202), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(204), "liulan", "刘岚", "normal", "speech"),
        make_line(sf, L(206), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(208), "xiaolin", "单小林", "smile", "speech"),
        make_line(sf, L(210), "", "", "", "narration", [op_micro("xiaolin", "jump")]),
    ]

    # Scene 5: 1.6.3 Sky Tree - Limo, Crosswalk, Cafe, Playground, Lost Child & Burger + Free Roam (Lines 212..390)
    s5_beats = [
        make_line(sf, L(212), "", "", "", "narration"),
        make_line(sf, L(214), "xiaolin", "", "cold", "monologue"),
        make_line(sf, L(216), "", "", "", "narration"),
        make_line(sf, L(218), "", "", "", "narration"),
        make_line(sf, L(220), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(222), "", "", "", "narration", [op_sfx("door")]),
        make_line(sf, L(224), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(226), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(228), "", "", "", "narration"),
        make_line(sf, L(230), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(232), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(234), "nurse", "护士", "smile", "speech"),
        make_line(sf, L(236), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(238), "", "", "", "narration"),
        make_line(sf, L(240), "xiaolin", "单小林", "shock", "speech"),
        make_line(sf, L(242), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(244), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(246), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(248), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(250), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(252), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(254), "yangdai", "杨代", "normal", "speech", [op_stats(truth=5)]),
        make_line(sf, L(256), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(258), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(260), "", "", "", "narration"),
        make_line(sf, L(262), "xiaolin", "单小林", "smile", "speech"),
        make_line(
            sf,
            L(264),
            "xiaolin",
            "",
            "smile",
            "monologue",
            [
                op_move("xiaolin", "crosswalk", "right", 72),
                op_move("yangdai", "crosswalk", "right", 72),
                op_move("nurse", "limo_pos", "right", 72),
            ],
        ),
        make_line(sf, L(266), "xiaolin", "", "cold", "monologue", [op_frag("C99")]),
        make_line(sf, L(268), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(270), "xiaolin", "单小林", "shock", "speech"),
        make_line(sf, L(272), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(274), "xiaolin", "", "shock", "monologue"),
        make_line(
            sf,
            L(276),
            "xiaolin",
            "",
            "normal",
            "monologue",
            [
                op_fx("telepathy_wave"),
                op_pose("yangdai", "clap", "left"),
                op_sfx("click"),
                op_frag("C106"),
            ],
        ),
        make_line(sf, L(278), "yangdai", "杨代", "normal", "speech", [op_pose("yangdai", "stand", "right")]),
        make_line(sf, L(280), "nurse", "护士", "normal", "speech"),
        make_line(sf, L(282), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(284), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(286), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(288), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(290), "xiaolin", "", "smile", "monologue"),
        make_line(
            sf,
            L(292),
            "",
            "",
            "",
            "narration",
            [
                op_move("xiaolin", "cafe_window", "up", 72),
                op_move("yangdai", "cafe_window", "left", 72),
            ],
        ),
        make_line(sf, L(294), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(296), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(298), "xiaolin", "", "pain", "monologue"),
        make_line(sf, L(300), "", "", "", "narration"),
        make_line(sf, L(302), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(304), "xiaolin", "单小林", "smile", "speech"),
        make_line(sf, L(306), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(308), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, part_310_a, "yangdai", "杨代", "normal", "speech"),
        make_line(sf, part_310_b, "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(312), "xiaolin", "单小林", "cold", "speech"),
        make_line(sf, L(314), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(316), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(318), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(320), "xiaolin", "单小林", "normal", "speech"),
        make_line(sf, L(322), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(324), "xiaolin", "单小林", "smile", "speech"),
        make_line(sf, L(326), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(328), "xiaolin", "", "shock", "monologue"),
        make_line(sf, L(330), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(332), "", "", "", "narration"),
        make_walk("xiaolin", "playground_rail", "telepathy_wave", "step", 18),
        make_line(
            sf,
            L(334),
            "xiaolin",
            "",
            "smile",
            "monologue",
            [op_emote("xiaolin", "star"), op_frag("C56")],
        ),
        make_line(sf, L(336), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(338), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(340), "xiaolin", "单小林", "smile", "speech"),
        make_line(sf, L(342), "yangdai", "杨代", "normal", "speech"),
        make_line(
            sf,
            L(344),
            "",
            "",
            "",
            "narration",
            [
                op_spawn("child", "lost_kid_pos", "left", "sit_curl"),
                op_emote("child", "exclaim"),
            ],
        ),
        make_line(sf, L(346), "yangdai", "杨代", "serious", "speech"),
        make_line(sf, L(348), "xiaolin", "", "sad", "monologue", [op_fx("telepathy_wave")]),
        make_line(sf, L(350), "xiaolin", "单小林", "sad", "speech"),
        make_line(sf, L(352), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(354), "xiaolin", "单小林", "normal", "speech", [op_frag("C07")]),
        make_line(sf, L(356), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(358), "xiaolin", "单小林", "normal", "speech"),
        make_line(
            sf,
            L(360),
            "yangdai",
            "杨代",
            "normal",
            "speech",
            [op_move("nurse", "lost_kid_pos", "right", 78)],
        ),
        make_line(sf, L(362), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(364), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(366), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(368), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(370), "xiaolin", "", "sad", "monologue"),
        make_line(sf, L(372), "xiaolin", "", "normal", "monologue", [op_fx("telepathy_wave")]),
        make_line(sf, L(374), "yangdai", "杨代", "normal", "speech"),
        make_line(sf, L(376), "xiaolin", "单小林", "smile", "speech"),
        make_line(
            sf,
            L(378),
            "xiaolin",
            "",
            "smile",
            "monologue",
            [op_remove("child"), op_stats(exp_value=10, sanity=5)],
        ),
        make_line(sf, L(380), "xiaolin", "", "normal", "monologue"),
        make_line(sf, L(382), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(384), "xiaolin", "", "smile", "monologue"),
        make_line(sf, L(386), "yangdai", "杨代", "normal", "speech"),
        make_line(
            sf,
            L(388),
            "xiaolin",
            "单小林",
            "smile",
            "speech",
            [op_move("xiaolin", "lost_kid_pos", "down", 70), op_frag("C59")],
        ),
        {
            "type": "choice",
            "choice_id": "ep06_c01_sky_tree_heart",
            "options": [
                {
                    "option_id": "opt_pray_for_xiaoyi",
                    "source_file": sf,
                    "label_text": "辉夜，我该如何向你祈祷，如何让你听见，我的声音。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 0,
                        "sanity": 5,
                        "bond": 15,
                        "truth": 10,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(370), "xiaolin", "", "sad", "monologue"),
                    ],
                },
                {
                    "option_id": "opt_settle_for_cage",
                    "source_file": sf,
                    "label_text": "早知道这样，不逃跑也可以吧。",
                    "stat_delta": {
                        "exp_value": 10,
                        "authority": 5,
                        "sanity": -5,
                        "bond": -12,
                        "truth": 0,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(390), "xiaolin", "", "normal", "monologue"),
                    ],
                },
            ],
        },
    ]

    return {
        "episode_id": "ep06",
        "episode_num": 6,
        "episode_key": "Episode-06",
        "chapter_title": "光与暗的界限",
        "source_file": sf,
        "scenes": [
            {
                "scene_id": "ep06_s01_music_box",
                "section_anchor": "【1.6.1】",
                "stage_id": "e3_water_tank",
                "lighting": "clinical_bright",
                "protagonist": "xiaoyi",
                "actors": [
                    actor_def("xiaoyi", "e3_clean_pod", "down", "lie_bed"),
                ],
                "beats": s1_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaoyi", "hotspots": []},
            },
            {
                "scene_id": "ep06_s02_exhausted_atrium",
                "section_anchor": "【1.6.1】",
                "stage_id": "atrium_center",
                "lighting": "clinical_bright",
                "protagonist": "xiaoyi",
                "actors": [
                    actor_def("xiaoyi", "test_desk", "right", "stand"),
                    actor_def("no53", "glass_cell_center", "left", "crouch"),
                    actor_def("liulan", "upper_gallery_1", "down", "stand"),
                    actor_def("kishi", "upper_gallery_2", "down", "stand"),
                ],
                "beats": s2_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaoyi", "hotspots": []},
            },
            {
                "scene_id": "ep06_s03_e3_party_echo",
                "section_anchor": "【1.6.1】",
                "stage_id": "e3_water_tank",
                "lighting": "clinical_dim",
                "protagonist": "xiaoyi",
                "actors": [
                    actor_def("xiaoyi", "e3_room_center", "down", "lie_bed"),
                ],
                "beats": s3_beats,
                "free_roam": {
                    "enabled": True,
                    "protagonist": "xiaoyi",
                    "advance_anchor": [272, 176],
                    "hotspots": [
                        {
                            "id": "hs_ep06_clean_pod",
                            "anchor": "e3_clean_pod",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(10),
                            "fragment_id": "C58",
                        },
                        {
                            "id": "hs_ep06_music_box",
                            "anchor": [396, 106],
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(108),
                            "fragment_id": "C03",
                        },
                        {
                            "id": "hs_ep06_scattered_candy",
                            "anchor": "e3_corner",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(178),
                            "fragment_id": "",
                        },
                    ],
                },
            },
            {
                "scene_id": "ep06_s04_departure_pill",
                "section_anchor": "【1.6.3】",
                "stage_id": "ward_dual",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "left_bed", "right", "stand"),
                    actor_def("liulan", "left_center", "left", "akimbo"),
                ],
                "beats": s4_beats,
                "free_roam": {"enabled": False, "protagonist": "xiaolin", "hotspots": []},
            },
            {
                "scene_id": "ep06_s05_sky_tree_outings",
                "section_anchor": "【1.6.3】",
                "stage_id": "sky_tree",
                "lighting": "clinical_bright",
                "protagonist": "xiaolin",
                "actors": [
                    actor_def("xiaolin", "limo_pos", "right", "stand"),
                    actor_def("yangdai", "limo_pos", "right", "stand"),
                    actor_def("nurse", "limo_pos", "right", "stand"),
                ],
                "beats": s5_beats,
                "free_roam": {
                    "enabled": True,
                    "protagonist": "xiaolin",
                    "advance_anchor": "limo_pos",
                    "hotspots": [
                        {
                            "id": "hs_ep06_limo",
                            "anchor": [158, 156],
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": "中央空调的冷风混着香水气息从摇下的车窗吹进来，窗里窗外，仿佛两个世界。",
                            "fragment_id": "C99",
                        },
                        {
                            "id": "hs_ep06_crosswalk",
                            "anchor": "crosswalk",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": "十字路口的瘤无形消融，跑车缓缓驶过，从远而近，像烧红的铁球坠入冰块，杨代轻轻鼓掌。",
                            "fragment_id": "C106",
                        },
                        {
                            "id": "hs_ep06_cafe",
                            "anchor": "cafe_window",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(320),
                            "fragment_id": "",
                        },
                        {
                            "id": "hs_ep06_playground",
                            "anchor": "playground_rail",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": "堆满海洋球的充气城堡，结构复杂的立体迷宫滑梯，上下攀爬的网，水上悠波球对对碰……哇，好想玩。",
                            "fragment_id": "C56",
                        },
                    ],
                },
            },
        ],
    }


def build_ep07(lines: list[str]) -> dict:
    sf = EP07_FILE
    assert len(lines) <= 87

    def L(n: int) -> str:
        assert 1 <= n <= 86, f"Line {n} out of formal text boundary (1..86)"
        return lines[n - 1]

    s1_beats = [
        make_line(sf, L(10), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(12), "xiaoyi", "单小伊", "broken", "speech", [op_micro("xiaoyi", "tremble")]),
        make_line(sf, L(14), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(16), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(18), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(20), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(22), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(24), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(26), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(28), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(30), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(32), "", "", "", "narration"),
        make_line(sf, L(34), "", "", "", "narration", [op_pose("xiaoyi", "lie_bed", "down")]),
        make_line(sf, L(36), "", "", "", "narration"),
        make_line(sf, L(38), "", "", "", "narration"),
        {
            "type": "choice",
            "choice_id": "ep07_c01_abyss_prayer",
            "options": [
                {
                    "option_id": "opt_pray_kaguya",
                    "source_file": sf,
                    "label_text": "辉夜……救救我。",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 0,
                        "sanity": 0,
                        "bond": 5,
                        "truth": 10,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(40), "xiaoyi", "单小伊", "broken", "speech"),
                    ],
                },
                {
                    "option_id": "opt_call_father",
                    "source_file": sf,
                    "label_text": "爸爸、爸爸……！",
                    "stat_delta": {
                        "exp_value": 0,
                        "authority": 0,
                        "sanity": 5,
                        "bond": 0,
                        "truth": 10,
                    },
                    "grant_fragment": "",
                    "branch_lines": [
                        make_branch_line(sf, L(40), "xiaoyi", "单小伊", "broken", "speech"),
                    ],
                },
            ],
        },
        make_line(
            sf,
            L(42),
            "",
            "",
            "",
            "narration",
            [op_lighting("neon_memory"), op_fx("neon_memory"), op_sfx("water")],
        ),
        make_line(sf, L(44), "xiaoyi", "单小伊", "worried", "speech"),
        make_line(sf, L(46), "ye", "苍老的恶魔", "mock", "speech"),
        make_line(sf, L(48), "", "", "", "narration"),
        make_line(sf, L(50), "", "", "", "narration"),
        make_line(sf, L(52), "", "", "", "narration"),
        make_line(sf, L(54), "", "", "", "narration"),
        make_line(sf, L(56), "", "", "", "narration", [op_stats(bond=8)]),
        make_line(sf, L(58), "xiaoyi", "", "broken", "monologue"),
        make_line(sf, L(60), "", "", "", "narration", [op_fx("neon_memory"), op_sfx("music_box")]),
        make_line(sf, L(62), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(64), "", "爸爸", "", "speech"),
        make_line(sf, L(66), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(68), "xiaoyi", "", "worried", "monologue"),
        make_line(sf, L(70), "", "", "", "narration"),
        make_line(sf, L(72), "", "邱部长", "", "speech"),
        make_line(sf, L(74), "", "爸爸", "", "speech"),
        make_line(sf, L(76), "", "", "", "narration"),
        make_line(sf, L(78), "xiaoyi", "", "normal", "monologue"),
        make_line(sf, L(80), "", "", "", "narration"),
        make_line(sf, L(82), "", "", "", "narration"),
        make_line(sf, L(84), "", "清谷天", "", "speech"),
        make_line(
            sf,
            L(86),
            "",
            "",
            "",
            "narration",
            [op_pose("xiaoyi", "stand", "down"), op_stats(truth=15)],
        ),
    ]

    return {
        "episode_id": "ep07",
        "episode_num": 7,
        "episode_key": "Episode-07",
        "chapter_title": "夜色喧嚣落幕",
        "source_file": sf,
        "scenes": [
            {
                "scene_id": "ep07_s01_abyss_neon_memory",
                "section_anchor": "【1.7.1】",
                "stage_id": "e3_water_tank",
                "lighting": "clinical_dim",
                "protagonist": "xiaoyi",
                "actors": [
                    actor_def("xiaoyi", "e3_room_center", "down", "sit_curl"),
                ],
                "beats": s1_beats,
                "free_roam": {
                    "enabled": True,
                    "protagonist": "xiaoyi",
                    "advance_anchor": [272, 176],
                    "hotspots": [
                        {
                            "id": "hs_ep07_monorail",
                            "anchor": "e3_corner",
                            "radius": 22,
                            "source_file": sf,
                            "quote_text": L(60),
                            "fragment_id": "C98",
                        },
                        {
                            "id": "hs_ep07_customs_memory",
                            "anchor": [396, 106],
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(82),
                            "fragment_id": "",
                        },
                        {
                            "id": "hs_ep07_prayer_spot",
                            "anchor": "e3_clean_pod",
                            "radius": 20,
                            "source_file": sf,
                            "quote_text": L(38),
                            "fragment_id": "",
                        },
                    ],
                },
            },
        ],
    }


def check_anchor_or_coord(val: str | list, stg: str) -> None:
    if isinstance(val, str):
        assert val in STAGE_ANCHORS[stg], f"Unknown anchor '{val}' for stage '{stg}'"
    elif isinstance(val, list):
        assert len(val) == 2 and all(isinstance(v, (int, float)) for v in val), f"Invalid coord {val}"
    else:
        raise AssertionError(f"Unsupported anchor type: {val}")


def validate_episode_dict(ep: dict, raw_src: str, expected_frags: set[str]) -> None:
    found_frags = set()
    assert ep["chapter_title"] in raw_src
    for sc in ep["scenes"]:
        stg = sc["stage_id"]
        assert stg in STAGE_ANCHORS, f"Unknown stage_id: {stg}"
        assert sc["section_anchor"] in raw_src
        for act_init in sc["actors"]:
            check_anchor_or_coord(act_init["anchor"], stg)
            assert act_init["id"] in VALID_PORTRAITS, f"Invalid actor id {act_init['id']}"
        for beat in sc["beats"]:
            btype = beat["type"]
            if btype == "line":
                assert beat["text"].strip() and beat["text"] in raw_src, f"Text not in raw: {beat['text']}"
                if beat["speaker_label"]:
                    assert beat["speaker_label"] in raw_src, f"Speaker label not in raw: {beat['speaker_label']}"
                for op_item in beat["actions"]:
                    if op_item["op"] == "move":
                        check_anchor_or_coord(op_item["to"], stg)
                    elif op_item["op"] == "spawn":
                        check_anchor_or_coord(op_item["at"], stg)
                    elif op_item["op"] == "grant_fragment":
                        found_frags.add(op_item["fragment_id"])
            elif btype == "walk_interact":
                check_anchor_or_coord(beat["target"], stg)
            elif btype == "choice":
                for opt in beat["options"]:
                    assert opt["label_text"] in raw_src, f"Choice label not in raw: {opt['label_text']}"
                    if opt.get("grant_fragment"):
                        found_frags.add(opt["grant_fragment"])
                    for bl in opt["branch_lines"]:
                        assert bl["text"] in raw_src, f"Branch line not in raw: {bl['text']}"
                        if bl["speaker_label"]:
                            assert bl["speaker_label"] in raw_src
        fr = sc["free_roam"]
        if fr["enabled"]:
            if "advance_anchor" in fr:
                check_anchor_or_coord(fr["advance_anchor"], stg)
            for hs in fr["hotspots"]:
                check_anchor_or_coord(hs["anchor"], stg)
                assert hs["quote_text"] in raw_src, f"Hotspot quote not in raw: {hs['quote_text']}"
                if hs["fragment_id"]:
                    found_frags.add(hs["fragment_id"])

    missing = expected_frags - found_frags
    assert not missing, f"{ep['episode_id']} missing fragments: {missing}"


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(ROOT, "data", "memory_catalog.json"), "r", encoding="utf-8") as f:
        catalog = json.load(f)

    frag_by_ep = {}
    for item in catalog["fragments"]:
        frag_by_ep.setdefault(item["episode_key"], set()).add(item["id"])

    raw04, lines04 = load_lines(EP04_FILE)
    raw05, lines05 = load_lines(EP05_FILE)
    raw06, lines06 = load_lines(EP06_FILE)
    raw07, lines07 = load_lines(EP07_FILE)

    ep04 = build_ep04(lines04)
    ep05 = build_ep05(lines05)
    ep06 = build_ep06(lines06)
    ep07 = build_ep07(lines07)

    validate_episode_dict(ep04, raw04, frag_by_ep["Episode-04"])
    validate_episode_dict(ep05, raw05, frag_by_ep["Episode-05"])
    validate_episode_dict(ep06, raw06, frag_by_ep["Episode-06"])
    validate_episode_dict(ep07, raw07, frag_by_ep["Episode-07"])

    outputs = [
        ("ep04.json", ep04),
        ("ep05.json", ep05),
        ("ep06.json", ep06),
        ("ep07.json", ep07),
    ]
    for fn, payload in outputs:
        out_path = os.path.join(OUT_DIR, fn)
        serialized = json.dumps(payload, ensure_ascii=False, indent=2)
        assert SEMI_ASCII not in serialized and SEMI_FULL not in serialized, f"Semicolon detected in {fn}"
        with open(out_path, "w", encoding="utf-8") as f:
            f.write(serialized + "\n")
        total_beats = sum(len(s["beats"]) for s in payload["scenes"])
        print(f"Generated {fn}: {len(payload['scenes'])} scenes, {total_beats} beats")

    print("All Ep04..Ep07 scripts built and verified with 25/25 memory fragments.")


if __name__ == "__main__":
    main()
