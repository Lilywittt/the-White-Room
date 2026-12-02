# -*- coding: utf-8 -*-
import json
import os
import sys

SEMI_ASCII = chr(59)
SEMI_FULL = chr(65307)

ROOT = r"F:\苍白有瑕的囚笼\godot_v3_rpg"
NOVEL_DIR = r"F:\苍白有瑕的囚笼\原著小说与设定集\01_第一季_逃离圣心医院"
OUT_DIR = os.path.join(ROOT, "data", "episodes")

SRC_EP01 = "Episode-01 苍白有瑕的囚笼.md"
SRC_EP02 = "Episode-02 铁锈晕染的喜欢.md"
SRC_EP03 = "Episode-03 二者难兼的希望.md"

VALID_PORTRAITS = {
    "": {""},
    "xiaolin": {"normal", "pain", "smile", "cold", "shock", "sad"},
    "xiaoyi": {"normal", "happy", "worried", "angry", "broken", "sleep"},
    "nurse": {"normal", "smile"},
    "ye": {"normal", "mock", "shock"},
    "liulan": {"normal", "angry", "tired"},
    "yangdai": {"normal", "serious"},
    "kishi": {"normal"},
    "no53": {"normal", "fear"},
    "guard": {"", "normal"},
    "gold_prof": {"", "normal"},
    "vip_yang": {"", "normal"},
    "child": {""},
    "rabbit": {""},
}

VALID_STAGES = {
    "ward_dual",
    "corridor_ring",
    "surgery_room",
    "atrium_center",
    "e3_water_tank",
    "exit_sunlight",
    "sky_tree",
}

VALID_POSES = {
    "idle",
    "lie_bed",
    "sit_curl",
    "lean_wall",
    "knock_wall",
    "clutch_head",
    "collapsed",
}

VALID_FACING = {"down", "left", "right", "up"}

VALID_MICRO = {
    "hesitate",
    "step_back",
    "shiver",
    "turn_away",
    "nod",
    "jump_startle",
}

VALID_EMOTES = {
    "exclaim",
    "question",
    "dots",
    "heart_wave",
    "pain_spark",
    "music_note",
}

VALID_FX = {
    "door_open_left",
    "door_close_left",
    "door_open_right",
    "door_close_right",
    "knock_ripple",
    "lights_off",
    "lights_on",
    "wall_doodle_cats",
    "wall_doodle_rabbits",
    "wall_doodle_map",
    "telepathy_stars",
    "headache_pulse",
    "transparent_wall_on",
    "transparent_wall_off",
    "alarm_flash",
}

VALID_SFX = {"knock", "shatter", "tinnitus", "alarm", "door", "pickup"}


def actor_setup(actor: str, at, pose: str = "idle", facing: str = "down") -> dict:
    assert pose in VALID_POSES, f"Invalid pose: {pose}"
    assert facing in VALID_FACING, f"Invalid facing: {facing}"
    return {
        "actor": actor,
        "at": at,
        "pose": pose,
        "facing": facing,
    }


def act_move(actor: str, to, speed: int = 68) -> dict:
    return {"op": "move", "actor": actor, "to": to, "speed": speed}


def act_pose(actor: str, pose: str, facing: str = "down") -> dict:
    assert pose in VALID_POSES, f"Invalid pose: {pose}"
    assert facing in VALID_FACING, f"Invalid facing: {facing}"
    return {"op": "pose", "actor": actor, "pose": pose, "facing": facing}


def act_micro(actor: str, act_name: str) -> dict:
    assert act_name in VALID_MICRO, f"Invalid micro: {act_name}"
    return {"op": "micro", "actor": actor, "act": act_name}


def act_emote(actor: str, emote_name: str) -> dict:
    assert emote_name in VALID_EMOTES, f"Invalid emote: {emote_name}"
    return {"op": "emote", "actor": actor, "emote": emote_name}


def act_fx(name: str) -> dict:
    assert name in VALID_FX, f"Invalid fx: {name}"
    return {"op": "fx", "name": name}


def act_sfx(name: str) -> dict:
    assert name in VALID_SFX, f"Invalid sfx: {name}"
    return {"op": "sfx", "name": name}


def act_frag(fragment_id: str) -> dict:
    return {"op": "grant_fragment", "fragment_id": fragment_id}


def act_stat(exp_value: int = 0, authority: int = 0, sanity: int = 0, bond: int = 0, truth: int = 0) -> dict:
    return {
        "op": "stat_delta",
        "exp_value": exp_value,
        "authority": authority,
        "sanity": sanity,
        "bond": bond,
        "truth": truth,
    }


def narr(text: str, src: str, actions: list = None) -> dict:
    return {
        "type": "line",
        "speaker": "",
        "speaker_label": "",
        "portrait": "",
        "mode": "monologue",
        "telepathy": False,
        "channel": "narration",
        "text": text,
        "source_file": src,
        "actions": actions or [],
    }


def say(
    speaker: str,
    label: str,
    portrait: str,
    text: str,
    src: str,
    telepathy: bool = False,
    actions: list = None,
) -> dict:
    assert speaker in VALID_PORTRAITS, f"Unknown speaker: {speaker}"
    assert portrait in VALID_PORTRAITS[speaker], f"Invalid portrait '{portrait}' for '{speaker}'"
    return {
        "type": "line",
        "speaker": speaker,
        "speaker_label": label,
        "portrait": portrait,
        "mode": "telepathy" if telepathy else "normal",
        "telepathy": telepathy,
        "channel": "telepathy" if telepathy else "voice",
        "text": text,
        "source_file": src,
        "actions": actions or [],
    }


def walk_to(
    actor: str,
    target,
    radius: int = 18,
    on_reach_fx: str = "knock_ripple",
    on_reach_sfx: str = "knock",
) -> dict:
    if on_reach_fx:
        assert on_reach_fx in VALID_FX, f"Invalid on_reach_fx: {on_reach_fx}"
    if on_reach_sfx:
        assert on_reach_sfx in VALID_SFX, f"Invalid on_reach_sfx: {on_reach_sfx}"
    return {
        "type": "walk_interact",
        "actor": actor,
        "target": target,
        "radius": radius,
        "on_reach_fx": on_reach_fx,
        "on_reach_sfx": on_reach_sfx,
    }


def choice_opt(
    label_text: str,
    src: str,
    branch_lines: list,
    exp_value: int = 0,
    authority: int = 0,
    sanity: int = 0,
    bond: int = 0,
    truth: int = 0,
    grant_fragment: str = "",
) -> dict:
    clean_lines = []
    for bl in branch_lines:
        item = dict(bl)
        item.pop("type", None)
        clean_lines.append(item)
    return {
        "label_text": label_text,
        "source_file": src,
        "stat_delta": {
            "exp_value": exp_value,
            "authority": authority,
            "sanity": sanity,
            "bond": bond,
            "truth": truth,
        },
        "grant_fragment": grant_fragment,
        "branch_lines": clean_lines,
    }


def choice_beat(options: list) -> dict:
    return {
        "type": "choice",
        "options": options,
    }


def make_hotspot(hs_id: str, at: list, fragment_id: str, quote_text: str, src: str) -> dict:
    return {
        "id": hs_id,
        "at": at,
        "fragment_id": fragment_id,
        "quote_text": quote_text,
        "source_file": src,
    }


def make_scene(
    scene_id: str,
    section_anchor: str,
    stage_id: str,
    lighting: str,
    protagonist: str,
    setup_actors: list,
    beats: list,
    free_roam: dict = None,
) -> dict:
    assert stage_id in VALID_STAGES, f"Invalid stage_id: {stage_id}"
    if free_roam is None:
        free_roam = {
            "enabled": False,
            "protagonist": protagonist,
            "advance_point": {"at": "left_bed"},
            "hotspots": [],
        }
    return {
        "scene_id": scene_id,
        "section_anchor": section_anchor,
        "stage_id": stage_id,
        "lighting": lighting,
        "protagonist": protagonist,
        "setup_actors": setup_actors,
        "beats": beats,
        "free_roam": free_roam,
    }


def build_ep01() -> dict:
    s = SRC_EP01
    scenes = [
        make_scene(
            "ep01_s00_prologue",
            "【序】",
            "ward_dual",
            "night_dark",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "lie_bed", "down"),
                actor_setup("xiaoyi", "right_bed", "lie_bed", "down"),
            ],
            [
                narr("仲夏的风", s),
                narr("呼啦啦啦吹起来", s),
                narr("平淡无趣的人生", s),
                narr("仿佛自由的囹圄", s),
                narr("苍白有瑕的囚笼", s),
                narr("在天幕间无形笼盖着", s),
                narr("一旦向着月光伸手", s),
                narr("便倏忽拉远距离", s),
                narr("在一天又一天的颓唐与寂寥中", s),
                narr("消磨着……", s),
            ],
        ),
        make_scene(
            "ep01_s01a_wake",
            "【1.1.1】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "lie_bed", "down"),
                actor_setup("xiaoyi", "right_bed", "lie_bed", "down"),
            ],
            [
                narr("我从梦中醒来。", s, [act_fx("lights_on"), act_pose("xiaolin", "idle", "down"), act_emote("xiaolin", "question")]),
                narr("四面都是苍白光洁的墙，没有门，也没有窗户。", s, [act_move("xiaolin", "left_center", 56)]),
                narr("我抖掉身上冰凉的被单，光滑的墙上映着幼小的身躯，稚嫩的脸。", s),
                say("xiaolin", "单小林", "shock", "这里是什么地方？我是谁？", s),
                narr("一时间，什么都想不起来。", s, [act_micro("xiaolin", "hesitate")]),
                narr("墙面忽然裂开，缓缓推移。", s, [act_fx("door_open_left"), act_sfx("door"), act_pose("xiaolin", "idle", "up")]),
                narr("我强装镇定。", s, [act_micro("xiaolin", "step_back")]),
            ],
        ),
        make_scene(
            "ep01_s01b_porridge_spill",
            "【1.1.1】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "up"),
                actor_setup("xiaoyi", "right_bed", "lie_bed", "down"),
                actor_setup("nurse", "left_door", "idle", "down"),
            ],
            [
                narr("一名少女护士端着托盘走进来。", s, [act_move("nurse", [140, 112], 62), act_fx("door_close_left")]),
                narr("她的胸口佩戴着一个徽章，图案像棵倒垂的树，枝桠两边分岔。", s),
                narr("我望过去，她对我的目光没有反应，只是走过来，一言不发，把勺子凑到我嘴边。", s, [act_move("nurse", [140, 124], 54)]),
                say("xiaolin", "单小林", "shock", "“你要干什么！”", s, False, [act_micro("xiaolin", "jump_startle"), act_emote("xiaolin", "exclaim")]),
                narr("只是粥而已。", s),
                say("xiaolin", "单小林", "normal", "“我自己来吧。”", s),
                narr("护士愣了一瞬，我把碗和勺子接过来。", s),
                narr("我还不适应自己的身体，动作极其笨拙。", s),
                narr("“哐啷！”", s, [act_sfx("shatter"), act_micro("xiaolin", "step_back"), act_emote("xiaolin", "exclaim")]),
                narr("碗掉在地上，粥洒了出来。", s),
                narr("我带着歉意，害怕地看着她，不敢说话。", s, [act_micro("xiaolin", "shiver")]),
                say("nurse", "护士", "normal", "“没关系，我再去做一份。”", s),
                narr("护士抿着红唇轻轻说，听不出喜怒。", s),
                narr(
                    "她白皙的手印在墙面上，它如之前一般裂开，然后合上，护士已经离去，墙壁光洁如初，依然冷淡地泛着白光。",
                    s,
                    [act_fx("door_open_left"), act_sfx("door"), act_move("nurse", "left_door", 66)],
                ),
            ],
        ),
        make_scene(
            "ep01_s02_corn_porridge",
            "【1.1.2】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "idle", "right"),
                actor_setup("xiaoyi", "right_bed", "lie_bed", "down"),
                actor_setup("nurse", [124, 108], "idle", "left"),
            ],
            [
                narr("吃饭时，护士一直盯着我，像观察小动物一样。", s),
                narr("粥里面加了玉米粒，我很喜欢。", s),
                narr("遥远的记忆不知从何方泛起。", s),
                narr("我以前，是现在这幅样子吗？十一二岁的身体？", s),
                narr(
                    "头突然好痛。",
                    s,
                    [act_pose("xiaolin", "clutch_head", "down"), act_fx("headache_pulse"), act_sfx("tinnitus"), act_emote("xiaolin", "pain_spark")],
                ),
                narr("具体地说，是头颅中心深处，脑仁疼。", s),
                narr("回忆自动被大脑切断，却一定漏掉了什么重要的东西。", s, [act_pose("xiaolin", "idle", "right")]),
                say("xiaolin", "单小林", "normal", "“护士姐姐，你能不能不要走？我想和你说说话。”", s),
                say("nurse", "护士", "normal", "“可以。”", s),
                say("xiaolin", "单小林", "normal", "“你知道我是谁吗？”", s),
                say("nurse", "护士", "normal", "“你是实验体51号。”", s, False, [act_emote("xiaolin", "exclaim")]),
                say("xiaolin", "单小林", "shock", "“这里是什么地方？”", s),
                say("nurse", "护士", "normal", "“圣心医院E2区5号病房。”", s),
                say("xiaolin", "单小林", "normal", "“医院？我是病人吗？”", s),
                say("nurse", "护士", "normal", "“不，你是实验体51号。”", s),
                say("xiaolin", "单小林", "normal", "“实验体是什么东西？”", s),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“主人的实验用人类。第三阶段及以前的实验体都住在E2区。”",
                    s,
                    False,
                    [act_stat(truth=2, sanity=-2)],
                ),
                narr(
                    "我没有再问其他问题，护士让墙壁裂开，然后离去。",
                    s,
                    [act_fx("door_open_left"), act_sfx("door"), act_move("nurse", "left_door", 66)],
                ),
                narr(
                    "这间病房，如同软禁之囚笼，不见天日，只有四面墙发出的柔柔白光，清冷而苍白。",
                    s,
                    [act_fx("door_close_left"), act_move("xiaolin", "left_center", 58)],
                ),
                narr("我闭上眼，尝试回忆一些小事。", s),
                narr("兔子也爱啃土豆。", s),
                narr("我家养过兔子。", s),
                narr("墙上的白光灭了，我渐渐坠入梦境。", s, [act_fx("lights_off")]),
                narr("是坠落的感觉、冰冷的感觉。", s),
                narr("明明说好不要分开的。", s),
                narr("我有一个同伴。", s),
                narr(
                    "剧痛如意料一般传来了。",
                    s,
                    [act_pose("xiaolin", "clutch_head", "down"), act_fx("headache_pulse"), act_sfx("tinnitus"), act_emote("xiaolin", "pain_spark")],
                ),
                choice_beat(
                    [
                        choice_opt(
                            "我是谁？",
                            s,
                            [
                                narr("我捂着脑袋，疼得叫不出声。", s),
                            ],
                            sanity=-6,
                            bond=1,
                            truth=2,
                        ),
                        choice_opt(
                            "不能再想了！",
                            s,
                            [
                                say("xiaolin", "单小林", "pain", "不，停下！", s),
                            ],
                            exp_value=2,
                            sanity=4,
                        ),
                    ]
                ),
                narr("一时间，什么都想不起来。", s, [act_fx("lights_on"), act_pose("xiaolin", "idle", "down")]),
            ],
            free_roam={
                "enabled": True,
                "protagonist": "xiaolin",
                "advance_point": {"at": "left_bed"},
                "hotspots": [
                    make_hotspot("ep01_hs_porridge", [116, 172], "C84", "粥里面加了玉米粒，我很喜欢。", s),
                    make_hotspot(
                        "ep01_hs_emblem",
                        [198, 92],
                        "C35",
                        "她的胸口佩戴着一个徽章，图案像棵倒垂的树，枝桠两边分岔。",
                        s,
                    ),
                    make_hotspot(
                        "ep01_hs_door",
                        [140, 78],
                        "C67",
                        "护士的手掌印上去，墙面便左右分开，待她通过后，自动合上。",
                        s,
                    ),
                    make_hotspot(
                        "ep01_hs_probe",
                        [72, 168],
                        "C37",
                        "对于我的提问，护士一般都会快速给出答案，或者快速拒绝回答。",
                        s,
                    ),
                ],
            },
        ),
        make_scene(
            "ep01_s03a_knock_wall",
            "【1.1.3】",
            "ward_dual",
            "night_dark",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "idle", "right"),
                actor_setup("xiaoyi", "right_bed", "sit_curl", "left"),
            ],
            [
                narr("白色房间渐渐黯淡下来。", s),
                narr("闭上眼睛，一个女孩子的声音突然从心中响起。", s, [act_fx("telepathy_stars"), act_pose("xiaoyi", "idle", "left")]),
                say("xiaoyi", "单小伊", "worried", "“单小林！你怎么样了？那个护士走了吗？”", s, True),
                say("xiaolin", "单小林", "shock", "“你是谁？！”", s, False, [act_micro("xiaolin", "jump_startle"), act_emote("xiaolin", "exclaim")]),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“嘘——别出声！用心灵来说话！”",
                    s,
                    True,
                    [act_frag("C50")],
                ),
                say("xiaolin", "单小林", "shock", "你是谁？", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "happy",
                    "“还能是谁？我单小伊啊！你妹妹！不然呢？哪来这么多能力者？”",
                    s,
                    True,
                    [act_stat(bond=6)],
                ),
                narr("我有妹妹吗？", s),
                say("xiaolin", "单小林", "sad", "“我好像失去了一部分记忆。到底发生什么事了？”", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“我们被坏人抓了！我刚醒过来，你看，我就在你的隔壁！”",
                    s,
                    True,
                    [act_move("xiaoyi", "right_wall_edge", 76)],
                ),
                narr(
                    "某处传来笃笃的声音，我循声望去，一定是小伊在拍打着那边的墙壁。",
                    s,
                    [act_pose("xiaoyi", "knock_wall", "left"), act_fx("knock_ripple"), act_sfx("knock")],
                ),
                walk_to("xiaolin", "left_wall_edge", 18, "knock_ripple", "knock"),
                say(
                    "xiaoyi",
                    "单小伊",
                    "normal",
                    "“小林，我们得想办法逃出去！”",
                    s,
                    True,
                    [act_pose("xiaolin", "lean_wall", "right"), act_pose("xiaoyi", "lean_wall", "left")],
                ),
                say("xiaolin", "单小林", "normal", "“怎么办呢？”", s, True),
                narr("有机会的时候，向护士套取一些情报吧。", s),
                narr("这一晚，我的心里不断传来单小伊的声音。", s),
                narr("她睡不着，于是找我聊天。", s, [act_frag("C48"), act_emote("xiaoyi", "heart_wave")]),
                narr("要是让小伊知道，她认为的哥哥失忆得这么彻底，一定会非常伤心吧。", s),
                narr("我倒情愿是她认错人了。", s),
                narr("一个没有人会因此受伤的误会。", s),
                say(
                    "xiaolin",
                    "单小林",
                    "normal",
                    "“小伊，你可以通过心灵给我说话，也可以听见我在心里说的话。那你能不能，在别人不知道的情况下，听见她心里想的是什么？”",
                    s,
                    True,
                ),
                say(
                    "xiaoyi",
                    "单小伊",
                    "normal",
                    "“必须对方配合才行。不配合的话，只能搞清楚大概的情绪啦，有没有说假话之类的就容易搞错，至于读心，就绝对不可能。”",
                    s,
                    True,
                ),
                say("xiaolin", "单小林", "normal", "“我也是能力者……我该怎么进去到别人的心灵？”", s, True),
                say("xiaoyi", "单小伊", "happy", "“你以前一直都不行，只能连接到我的，”", s, True),
                say("xiaoyi", "单小伊", "happy", "“我想这大概是因为，我比你要厉害一些。”", s, True),
                say("xiaolin", "单小林", "smile", "“给它取个名字吧，我们的超能力。就叫‘通晓因果之力’如何！”", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "happy",
                    "“噗哈哈哈哈我不行了，单小林，你个中二病！”",
                    s,
                    True,
                    [act_emote("xiaoyi", "music_note"), act_stat(sanity=4, bond=5)],
                ),
                narr("单小伊陷入了一阵狂笑，弄得我很羞耻，再也不好意思提这个称呼。", s),
            ],
        ),
        make_scene(
            "ep01_s03b_morning_clock",
            "【1.1.3】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "up"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
                actor_setup("nurse", [140, 108], "idle", "down"),
            ],
            [
                narr("第二天早上，我从护士手里接过餐盘。", s),
                say("xiaolin", "单小林", "smile", "“你是专门服侍我…吃饭的吗？”", s),
                say("nurse", "护士", "normal", "“是的，你暂时并不需要医学上的护理，我对你的主要职责就只是送饭。”", s),
                say("xiaoyi", "单小伊", "angry", "“你行不行呀，不行我来！”", s, True),
                say("xiaolin", "单小林", "normal", "“护士姐姐，现在是什么时间？”", s),
                say("nurse", "护士", "normal", "“现在是129年5月23日8时25分57秒。”", s),
                narr("护士一股脑说了出来，像精准报时的闹钟。", s, [act_frag("C92")]),
                say("nurse", "护士", "normal", "“不是第51个实验体，而是实验体51号，”", s),
                say("nurse", "护士", "normal", "“目前的圣心医院E2区，一共产出过203个存活的实验体。”", s),
                say("xiaolin", "单小林", "shock", "“目前？存活？有人死了吗？”", s, False, [act_micro("xiaolin", "shiver")]),
                say("nurse", "护士", "normal", "“死亡是普遍存在的现象。”", s, False, [act_stat(sanity=-4, truth=1)]),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“没有那么多。我负责的只有51到59号，而你和相邻房间的52号都恢复了基本的自理能力，为我省了不少工作量。”",
                    s,
                ),
                say("xiaolin", "单小林", "smile", "“那你可得感谢我。”", s),
                narr("“谢谢你。”护士傻傻地说。", s, [act_frag("C79"), act_stat(authority=2)]),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“你的猜想对了一部分。这层楼的走廊是一个很大的环形区域，外环一圈都是你们的病房，内环是手术室、实验室、数据中心等研究设施。”",
                    s,
                ),
                say("xiaolin", "单小林", "normal", "“那你们怎么出去呢？”", s),
                say("nurse", "护士", "normal", "“通过甬道。甬道会自动载着我们到达想去的单元。”", s, False, [act_stat(truth=2)]),
            ],
        ),
        make_scene(
            "ep01_s04a_palm_intel",
            "【1.1.4】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_wall_edge", "lean_wall", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
            ],
            [
                narr("等护士把单小伊的餐盘也收走之后，我们迫不及待地交换起情报。", s),
                say("xiaoyi", "单小伊", "normal", "“小林，你知道吗，门的密码是护士右手的掌纹！”", s, True),
                narr("也就是说，不存在她忘记把门关好，然后我们偷偷逃出去的可能性。", s),
                say("xiaoyi", "单小伊", "worried", "“爸爸妈妈现在，一定在满世界找我们。”", s, True),
                say("xiaoyi", "单小伊", "worried", "“好想爸爸，好想妈妈。”", s, True),
                say("xiaolin", "单小林", "sad", "“嗯，我也想。”", s, True),
                say("xiaoyi", "单小伊", "normal", "“喂，你说我们可不可以，把护士打晕，然后用她的掌纹跑出去？”", s, True),
                narr("十一二岁的少年身体。", s),
                say("xiaolin", "单小林", "smile", "“怎么想都打不过吧。”", s, True),
                narr("没等我们想出更实际的办法，走廊外就传来了护士的脚步声。", s, [act_pose("xiaolin", "idle", "up"), act_emote("xiaolin", "exclaim")]),
                narr("不，脚步声不止一个人。", s, [act_fx("door_open_left"), act_sfx("door")]),
            ],
        ),
        make_scene(
            "ep01_s04b_drug_towel",
            "【1.1.4】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "up"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
                actor_setup("nurse", "left_door", "idle", "down"),
                actor_setup("ye", [140, 76], "idle", "down"),
            ],
            [
                narr(
                    "护士打开通道走向我，身后跟着一个穿着白袍的干瘦老头，脸上沟壑纵横，秃顶，微微佝偻，手背在身后。",
                    s,
                    [act_move("nurse", [140, 122], 66), act_move("ye", [140, 94], 48)],
                ),
                narr(
                    "护士把手里的毛巾往我脸上捂，我变得晕乎乎的，就要失去意识。",
                    s,
                    [act_pose("xiaolin", "collapsed", "down"), act_sfx("tinnitus"), act_frag("C91")],
                ),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“喂！喂！小林哥哥，你怎么了，你还好吗？”",
                    s,
                    True,
                    [act_pose("xiaoyi", "knock_wall", "left"), act_fx("knock_ripple"), act_sfx("knock")],
                ),
                narr("干瘦老头的脑袋上戴着一样奇怪的装置，显得头很大，像一个蘑菇。", s),
                say("nurse", "护士", "normal", "“主人，手术条件已经准备好了。”", s),
                say("ye", "主人", "normal", "“了解。监控好实验体52号的恢复情况。他们两个是最特殊的。”", s, False, [act_stat(exp_value=5)]),
                say(
                    "ye",
                    "主人",
                    "normal",
                    "“没有关系，只要有利于其自我意识恢复的行为，都应当鼓励。但是，不可提及β密级以上的事务。”",
                    s,
                    False,
                    [act_stat(truth=2)],
                ),
                narr("干枯的手指伸向我的脸。", s, [act_move("ye", [140, 114], 42)]),
                narr("眼前渐渐黑下去了。", s, [act_fx("lights_off")]),
            ],
        ),
        make_scene(
            "ep01_s04c_surgery_eavesdrop",
            "【1.1.4】",
            "surgery_room",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "op_bed", "lie_bed", "down"),
                actor_setup("ye", "op_console", "idle", "left"),
                actor_setup("nurse", "op_side", "idle", "right"),
            ],
            [
                narr("再次醒过来的时候，头顶隐隐作痛。", s, [act_sfx("tinnitus")]),
                narr("在天花板晃眼的白光下，我闻到了消毒药水特有的刺鼻味道。", s),
                say(
                    "ye",
                    "主人",
                    "normal",
                    "“阿尔贝区的修复完成得很顺利，实验体51号进入观察期，时长15到30天，视数据可能缩短。另外，预计下周二和下周五，分别对实验体53号和52号进行第二阶段手术，把准备工作都做好。”",
                    s,
                    False,
                    [act_stat(sanity=-5, truth=3)],
                ),
                say("nurse", "护士", "normal", "“是，主人。”", s),
                say("ye", "主人", "mock", "“至于实验体54号到59号，连自我意识都还没有，移送到E3区处理掉吧。”", s),
                narr("我躺着的床忽然动了起来，我这才发现，自己已经不在原来的房间。", s, [act_move("nurse", "op_door", 58), act_move("xiaolin", "op_door", 58)]),
            ],
        ),
        make_scene(
            "ep01_s04d_corridor_passage",
            "【1.1.4】",
            "corridor_ring",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "passage_left", "lie_bed", "right"),
                actor_setup("nurse", [76, 142], "idle", "right"),
            ],
            [
                narr("护士推着我，经由甬道回到漫长的走廊。", s, [act_move("xiaolin", "door_51", 64), act_move("nurse", [148, 108], 64)]),
                narr("甬道就像一个电梯间，只不过电梯是上下移动，而它兼具了水平移动。", s, [act_frag("C25")]),
            ],
        ),
        make_scene(
            "ep01_s04e_post_surgery_qa",
            "【1.1.4】",
            "ward_dual",
            "clinical_dim",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "lie_bed", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
                actor_setup("nurse", [122, 108], "idle", "left"),
            ],
            [
                say("nurse", "护士", "normal", "“你醒了，感觉怎么样，想起什么来了吗？”", s, False, [act_pose("xiaolin", "idle", "right")]),
                say("nurse", "护士", "normal", "“主人对你的阿尔贝区进行了一些修复，”", s),
                say("xiaolin", "单小林", "shock", "“阿尔贝区？修复？我的记忆原来是被你们弄没的吗？这是实验的一部分？”", s),
                say(
                    "nurse",
                    "护士",
                    "smile",
                    "“是的，恭喜你，最危险的流程已经过去了，只要在观察期内没有崩坏，你就完全通过了第二阶段实验。”",
                    s,
                    False,
                    [act_stat(exp_value=5)],
                ),
                choice_beat(
                    [
                        choice_opt(
                            "“那失败了会怎样？”",
                            s,
                            [
                                say("nurse", "护士", "normal", "“移送到E3区。事实上，实验体54号到58号就是这样的情况。”", s),
                            ],
                            sanity=-3,
                            truth=2,
                        ),
                        choice_opt(
                            "“‘主人’是谁？”",
                            s,
                            [
                                say("nurse", "护士", "smile", "“主人是个好人，你放心吧，他很喜欢你们这些实验体。”", s),
                            ],
                            authority=2,
                            truth=1,
                        ),
                    ]
                ),
                say("xiaolin", "单小林", "shock", "“那52号……和53号呢？”", s),
                say("nurse", "护士", "normal", "“52号的进度比你落后一些，第二阶段的实验预计在下个星期进行。”", s),
                say("xiaolin", "单小林", "normal", "“最后一个问题，现在是什么时间？”", s),
                say("nurse", "护士", "normal", "“129年5月24日19时19分8秒。”", s),
                narr(
                    "护士转身走了，而我在心灵里急切地呼唤着单小伊。",
                    s,
                    [act_fx("door_open_left"), act_sfx("door"), act_move("nurse", "left_door", 68)],
                ),
            ],
        ),
        make_scene(
            "ep01_s05_starlight",
            "【1.1.5】",
            "ward_dual",
            "night_dark",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_wall_edge", "lean_wall", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
            ],
            [
                say("xiaoyi", "单小伊", "happy", "“小林哥哥！太好了，你终于回来了！你没事吧！”", s, True, [act_emote("xiaoyi", "heart_wave")]),
                say("xiaoyi", "单小伊", "worried", "“都过去一整天了！担心死我了！”", s, True, [act_frag("C97")]),
                narr("关于这个妹妹，我皱着眉头，还是没有任何关于她的回忆。", s),
                say("xiaolin", "单小林", "sad", "“那么，他们马上要对你的大脑动手术，时间是下周五。”", s, True),
                narr("我把坏消息告诉单小伊，隔着墙壁，我感觉到她有点害怕的情绪。", s, [act_micro("xiaoyi", "step_back"), act_micro("xiaoyi", "shiver")]),
                say(
                    "xiaolin",
                    "单小林",
                    "cold",
                    "“不，不一样，护士告诉我，我刚刚那是第二阶段实验的最后收尾，而你的第二阶段还没开始。”",
                    s,
                    True,
                ),
                say("xiaoyi", "单小伊", "normal", "“小林哥哥，你不在的时候，我做了一些尝试。”", s, True, [act_move("xiaoyi", "right_wall_edge", 56)]),
                narr("在我的疑惑中，单小伊让我闭上眼睛，用心感受。", s, [act_fx("telepathy_stars")]),
                narr("在黑暗中，眼前变得星光点点，有一团模糊的光晕。", s),
                say("xiaoyi", "单小伊", "happy", "“感觉到了吗？我的隔壁还有人！有一个别人的心灵！”", s, True),
                say("xiaoyi", "单小伊", "normal", "“她在我的隔壁病房，你看不到，应该是距离太远了的原因。”", s, True),
                narr("我明白了，小伊在我的隔壁，那个人在小伊的隔壁，我们中间隔了两堵墙。", s, [act_move("xiaolin", "left_center", 58)]),
                say("xiaoyi", "单小伊", "happy", "“她的心灵一看就是女生。”", s, True),
                say("xiaoyi", "单小伊", "happy", "“我们女生的感觉啦，你不懂的。”", s, True, [act_stat(bond=4)]),
            ],
            free_roam={
                "enabled": True,
                "protagonist": "xiaolin",
                "advance_point": {"at": "left_bed"},
                "hotspots": [
                    make_hotspot("ep01_hs_starlight", [214, 136], "C95", "在黑暗中，眼前变得星光点点，有一团模糊的光晕。", s),
                    make_hotspot("ep01_hs_patience", [198, 88], "C82", "护士说得没错，失忆的恢复再急也没有用，只能慢慢来。", s),
                ],
            },
        ),
    ]
    return {
        "episode_id": "ep01",
        "episode_num": 1,
        "episode_key": "Episode-01",
        "chapter_title": "苍白有瑕的囚笼",
        "source_file": s,
        "scenes": scenes,
    }


def build_ep02() -> dict:
    s = SRC_EP02
    scenes = [
        make_scene(
            "ep02_s01_blank_mind",
            "【1.2.1】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "up"),
                actor_setup("xiaoyi", "right_far_wall", "lean_wall", "right"),
                actor_setup("nurse", [140, 108], "idle", "down"),
            ],
            [
                say("xiaoyi", "单小伊", "happy", "“喂——你好——能听见吗——我叫单小伊——”", s, True, [act_emote("xiaoyi", "music_note")]),
                narr("这两天，小伊一直在努力与她隔壁的女生（？）交流，而我把注意力放在护士身上。", s),
                narr("我和她混熟了一些之后，说话也不像刚开始那么拘谨。", s, [act_frag("C09"), act_stat(authority=2)]),
                say("nurse", "护士", "normal", "“我很喜欢和人说话，但我不擅长说话，所以我需要学习。”", s),
                say("xiaolin", "小林", "smile", "“嗯，我也喜欢和你说话。”", s),
                narr("她笑了。", s),
                narr("其实护士平日里也总是温柔的，只是这次的笑在我眼里，显得尤其明媚了些。", s),
                narr("最直接的方法就是闭上眼睛，用单小伊教我的方法，可是，什么都没有感觉到。", s, [act_fx("telepathy_stars")]),
                narr("一片空白。", s, [act_stat(truth=2)]),
                say(
                    "xiaolin",
                    "小林",
                    "normal",
                    "“护士会不会也是能力者，因为比我们厉害很多，所以我们才找不到她的心灵？”",
                    s,
                    True,
                    [act_fx("door_open_left"), act_move("nurse", "left_door", 64)],
                ),
                say("xiaoyi", "单小伊", "angry", "“不要！”", s, True, [act_fx("door_close_left"), act_move("xiaoyi", "right_wall_edge", 70)]),
                say("xiaoyi", "单小伊", "worried", "“这些坏人不一定知道我们有心灵通话能力！要藏起来当秘密武器！”", s, True),
                say("xiaolin", "小林", "cold", "“不太可能，我觉得我们的能力，恰恰和圣心医院的实验有关。”", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "angry",
                    "“除非我们出生前被就动了手脚！基因工程，我在书上看过！对人类做这种事情可是非法的！”",
                    s,
                    True,
                ),
                say("xiaolin", "小林", "normal", "“还有一种可能性，不是坏人赋予我们能力，而是我们因为天生的能力被发现了，才被坏人抓进来。”", s, True),
                say("xiaoyi", "单小伊", "worried", "“坏人连这都没发现的话，为什么还要抓我们。”", s, True),
            ],
        ),
        make_scene(
            "ep02_s02a_no53_voice",
            "【1.2.2】",
            "ward_dual",
            "clinical_dim",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "sit_curl", "right"),
                actor_setup("xiaoyi", "right_far_wall", "lean_wall", "right"),
            ],
            [
                narr("和护士说的一样，那次手术之后，我的头脑里偶尔会闪回一些零零碎碎的记忆片段。", s),
                narr("令人不安的是，这些片段里，从来没有出现单小伊的身影。", s),
                say("xiaoyi", "单小伊", "happy", "“小林哥哥！告诉你一个好消息！”", s, True, [act_move("xiaoyi", "right_wall_edge", 72)]),
                say(
                    "xiaoyi",
                    "单小伊",
                    "happy",
                    "“Bingo！我隔壁的女生清醒过来了！她说她是53号，不知道几岁，不知道读几年级，不知道爸爸妈妈在哪里。”",
                    s,
                    True,
                ),
                say("xiaoyi", "单小伊", "worried", "“生在这里，长在这里，逃出去，去哪里。”", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "normal",
                    "“不，不是，和她的心灵通话一直是我在单向维持，所以和她说话有点累。不过，问题不大，只要睡一觉，精神就回来了。”",
                    s,
                    True,
                ),
                say("no53", "53号", "fear", "“医生，弄得我痛。我，很痛。我，怕痛。”", s, True, [act_stat(sanity=-3)]),
                say("xiaoyi", "单小伊", "angry", "“我们要帮帮她！”", s, True, [act_stat(bond=3)]),
            ],
        ),
        make_scene(
            "ep02_s02b_rabbits_and_like",
            "【1.2.2】",
            "ward_dual",
            "clinical_dim",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_bed", "idle", "right"),
                actor_setup("xiaoyi", "right_far_wall", "sit_curl", "right"),
                actor_setup("nurse", [124, 108], "idle", "left"),
            ],
            [
                narr("5月25日晚上，小伊在陪53号，我和护士闲聊。", s),
                say("nurse", "护士", "normal", "“吃这个，温开水送服，有助于恢复记忆。”", s, False, [act_frag("C53")]),
                narr(
                    "她注视着我把药片吞了下去，然后让我张开嘴巴，确保药片没有被藏在舌头下方或是别的地方，而后偷偷吐掉。",
                    s,
                    [act_frag("C24")],
                ),
                say("nurse", "护士", "smile", "“你知道的，有些小孩吃药会不乖。”", s),
                narr("到了十点整，四面墙壁和天花板发出的白光准时熄灭。", s, [act_fx("lights_off"), act_frag("C74")]),
                narr("病房里漆黑一片，只有某处的电子仪器发出些微的蓝色光晕。", s),
                say("xiaolin", "小林", "normal", "“护士姐姐，电灯在哪里？”", s),
                say("nurse", "护士", "normal", "“墙壁上涂了荧光漆，只需要特定频率的电信号就能发光、熄灭。”", s),
                narr("白色的笔尖在墙上接触到哪里，哪里就发光，黑色的则是熄灭。", s, [act_frag("C54")]),
                narr("先把全房间置为黑暗，就能用白色笔尖在墙上画画。", s),
                narr("“给你玩。”护士像哄小孩一样对我。", s, [act_sfx("pickup"), act_move("nurse", "left_bed", 52), act_pose("nurse", "lie_bed", "down")]),
                narr("她见我一时半会不睡，便在床上坐下了，不一会就变成半躺。", s, [act_move("xiaolin", "left_corner", 66)]),
                narr("我画了一只乌龟，一条狗，一只猫，两只猫，三只猫……一共九只猫在争抢一个毛线团，九龙戏珠，我想。", s, [act_fx("wall_doodle_cats")]),
                say("xiaolin", "小林", "smile", "“好看吗？”", s),
                say("nurse", "护士", "normal", "“好看。”", s),
                say("nurse", "护士", "smile", "“我喜欢猫。”", s),
                say("xiaolin", "小林", "normal", "“护士姐姐，你知道什么叫喜欢吗？”", s),
                say("nurse", "护士", "normal", "“可以概括为大脑里产生的一种信号，它让人在面对特定事物时产生愉悦的情绪。”", s),
                say("xiaolin", "小林", "smile", "“护士姐姐，我喜欢兔子。”", s),
                walk_to("xiaolin", "left_wall_edge", 18, "wall_doodle_rabbits", "pickup"),
                narr(
                    "我换了一面空白的墙，画了好多好多兔子，有蹲着的，有趴着的，有提着前爪竖起耳朵的，有的在吃草，有的在嚼油菜花，一只耳朵支棱起来，另一只耳朵耷拉在背上……",
                    s,
                    [act_fx("wall_doodle_rabbits")],
                ),
                narr("记忆片段倏忽而来。", s),
                say(
                    "xiaolin",
                    "小林",
                    "smile",
                    "“我小学时养了一只白兔，天天放学回家陪它玩，它每天晚上都来刨我的房门，偶尔还在厨房偷花生、翻土豆……”",
                    s,
                ),
                say("xiaolin", "小林", "sad", "“有一天，它被大人宰来吃了。”", s),
                say(
                    "xiaolin",
                    "小林",
                    "sad",
                    "“后来陆陆续续又养了三只，一只白的，两只灰的，我最喜欢的灰兔说是被小区里的狗叼走了，另外两只也不长久，不知是又被捉来吃了还是如何，大人说是跑掉了，在后面山上打洞呢，可我总觉得他们骗我。”",
                    s,
                ),
                narr(
                    "记忆如潮水般涌来，头好疼啊，我想切断回忆，可是,可是——",
                    s,
                    [act_pose("xiaolin", "clutch_head", "down"), act_fx("headache_pulse"), act_sfx("tinnitus"), act_emote("xiaolin", "pain_spark")],
                ),
                narr("我终于想起了妈妈的脸。", s, [act_stat(sanity=-5, truth=3)]),
                narr("我捂着额头，声音开始颤抖。护士握住我的手。", s, [act_pose("nurse", "idle", "right"), act_move("nurse", [192, 136], 62)]),
                say("xiaolin", "小林", "sad", "“你知道吗，失去了会伤心的感觉，就叫喜欢。”", s, False, [act_frag("C93"), act_stat(bond=4)]),
                say("nurse", "护士", "normal", "“我从表情可以察觉到，你很痛苦。喜欢居然会带来痛苦，我需要一定的思考才能理解其间逻辑。”", s),
                say("xiaolin", "小林", "pain", "“护士姐姐，我主要是头疼，可以给我一些止痛药吗？”", s, False, [act_frag("C72")]),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“止痛药的成分与你服用的spp-301试剂有少许冲突，会拖慢实验的进度，但实验体的情绪状态也是重要的影响因子，所以如果你坚持，我会给你提供。”",
                    s,
                ),
                say("xiaolin", "小林", "pain", "“对记忆恢复有影响吗？”", s),
                say("nurse", "护士", "normal", "“可能有。”", s),
                choice_beat(
                    [
                        choice_opt(
                            "“那还是不用了，谢谢你。”",
                            s,
                            [
                                say("xiaolin", "小林", "sad", "“护士姐姐，我很担心，我不知道你们最后会对我做什么……”", s),
                            ],
                            sanity=-4,
                            bond=2,
                            truth=2,
                        ),
                        choice_opt(
                            "“护士姐姐，我主要是头疼，可以给我一些止痛药吗？”",
                            s,
                            [
                                say("nurse", "护士", "normal", "“主人很喜欢你。”", s),
                            ],
                            authority=1,
                            sanity=5,
                            truth=-1,
                        ),
                    ]
                ),
                say("xiaolin", "小林", "cold", "“我要是死掉了，他眉头都不会皱一下吧。”", s, False, [act_pose("xiaolin", "idle", "left")]),
                say("nurse", "护士", "normal", "“不，还是会皱的。请相信我的判断。”", s),
                narr("我还是没能想起来这个妹妹，我感觉很对不起她。", s),
            ],
        ),
        make_scene(
            "ep02_s03a_midnight_scream",
            "【1.2.3】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "left"),
                actor_setup("xiaoyi", "right_far_wall", "lean_wall", "right"),
                actor_setup("nurse", [104, 114], "idle", "left"),
            ],
            [
                say("nurse", "护士", "normal", "“不要着急，spp-301试剂有一定的副作用，需要控制服用剂量和间隔时间。”", s),
                say("nurse", "护士", "normal", "“主要是成瘾性。”", s),
                narr("回收餐盘的时候，她弯下腰，从床底下的缝隙里摸出一把叉子。", s, [act_emote("xiaolin", "exclaim")]),
                say("xiaolin", "小林", "normal", "“不小心搞掉了。”", s),
                narr("那里无论如何都是视觉死角，她却毫无悬念地发现了。", s, [act_fx("door_open_left"), act_move("nurse", "left_door", 64)]),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“护士进53号的房间了！她在害怕。”",
                    s,
                    True,
                    [act_fx("door_close_left"), act_emote("xiaoyi", "exclaim")],
                ),
                say("xiaoyi", "单小伊", "worried", "“有！一团模模糊糊的心灵，我来不及看，他们把她带走了！”", s, True),
                say("xiaolin", "小林", "shock", "“今天是星期二！他们开始对53号做第二阶段的实验了！”", s, True, [act_fx("lights_off")]),
                narr("持续探测周围的心灵非常耗费精力，单小伊昏昏沉沉地睡着了。", s, [act_move("xiaoyi", "right_bed", 52), act_pose("xiaoyi", "lie_bed", "down")]),
                narr(
                    "深夜，嘶哑的惨叫声从走廊里传来。",
                    s,
                    [act_fx("alarm_flash"), act_sfx("tinnitus"), act_pose("xiaolin", "clutch_head", "down"), act_frag("C94"), act_stat(sanity=-8)],
                ),
                narr(
                    "这是我第一次感受到53号的心灵，每一个神经元都仿佛在诉说着“痛”这个概念，我睁开眼睛大口喘着气，只是与她的心灵接触，就仿佛自己也遭受了那种折磨。",
                    s,
                    [act_emote("xiaolin", "pain_spark")],
                ),
                narr("另一团模糊的心灵缓缓跟过来，那一定就是“主人”了，我带着怒意控制着自己的精神触须向那边发起冲击，却无论如何也突破不进去。", s),
                say("xiaolin", "小林", "shock", "“小伊！单小伊！快醒醒！53号她回来了！”", s, True, [act_move("xiaolin", "left_wall_edge", 76)]),
                narr("单小伊从床上弹起来。", s, [act_pose("xiaoyi", "idle", "left"), act_micro("xiaoyi", "jump_startle"), act_move("xiaoyi", "right_wall_edge", 76)]),
                say("xiaoyi", "单小伊", "broken", "“全是一团乱麻，听不到，除了痛什么都没有……小林，我感觉她的心灵已经被弄坏了……”", s, True),
                narr("我们都再也睡不着了，铁锈味似笼罩着两个房间。", s),
                say("xiaoyi", "单小伊", "worried", "“我知道的，三天后的星期五，他们会对我做同样的实验。”", s, True),
                narr("注意到她心灵异常的颤抖，我明白了，小伊一直维持着和53号的心灵连接。", s, [act_micro("xiaoyi", "shiver")]),
                choice_beat(
                    [
                        choice_opt(
                            "“那也请给我分三分之一吧。”",
                            s,
                            [
                                narr("这一刻，我们的心灵，彼此敞开着。", s),
                            ],
                            sanity=-4,
                            bond=8,
                            truth=1,
                        ),
                        choice_opt(
                            "“把连接断开吧，会受不了的。”",
                            s,
                            [
                                say("xiaoyi", "单小伊", "broken", "“她很痛……我想陪陪她。”", s, True),
                            ],
                            sanity=3,
                            bond=2,
                        ),
                    ]
                ),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“痛楚这种东西，一人分一半承担，就会没有那么难以忍受。”",
                    s,
                    True,
                    [act_frag("C33"), act_fx("telepathy_stars")],
                ),
                narr("小伊在心里给我画了一个笑脸。", s, [act_emote("xiaoyi", "heart_wave"), act_emote("xiaolin", "heart_wave")]),
                say("xiaoyi", "单小伊", "normal", "“真奇怪，你发现了吗，他的心灵是封闭的，我怎么都进不去。”", s, True),
                say(
                    "xiaolin",
                    "小林",
                    "shock",
                    "“封闭的……我知道了！我上次看到他的头上戴着一个奇怪的装置，像个大头娃娃，那个装置说不定就是用来屏蔽我们的能力！”",
                    s,
                    True,
                    [act_stat(truth=3)],
                ),
                say("xiaoyi", "单小伊", "normal", "“那也得让他把头上的乌龟壳摘掉。”", s, True),
                say("xiaolin", "小林", "cold", "“是啊，前提是处理掉屏蔽装置。”", s, True),
            ],
        ),
        make_scene(
            "ep02_s03b_hot_milk",
            "【1.2.3】",
            "ward_dual",
            "night_dark",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_wall_edge", "idle", "right"),
                actor_setup("xiaoyi", "right_corner", "sit_curl", "left"),
                actor_setup("nurse", [152, 112], "idle", "down"),
            ],
            [
                narr("5月27日，星期三，距离小伊被带走还有两天半。", s),
                narr("53号现在还深陷在持续不断的痛苦中，她已经哭得没有声音了。", s),
                narr("她的遭遇，打破了我对护士抱有的最后一点幻想。", s),
                narr(
                    "现在看来，53号的痛楚当然缺不了她的一份功劳，亲眼目睹了这一切却无动于衷的她，或许也洗不掉指尖沾染的那抹黯色吧。",
                    s,
                ),
                narr("晚上，我拿着那支钝头笔在墙上写写画画。", s, [act_fx("wall_doodle_rabbits")]),
                narr("护士为我端了一杯热牛奶过来。", s, [act_move("nurse", [186, 136], 58)]),
                say("nurse", "护士", "normal", "“喝吧，助眠的，要加糖我这里有。”", s),
                narr(
                    "我接受着她的善意，张了张嘴，但终究只是低着头沉默抿着有点烫的牛奶，脑袋埋在阴影里。",
                    s,
                    [act_micro("xiaolin", "turn_away"), act_fx("door_open_left"), act_move("nurse", "left_door", 62), act_move("xiaolin", "left_center", 54)],
                ),
            ],
            free_roam={
                "enabled": True,
                "protagonist": "xiaolin",
                "advance_point": {"at": "left_bed"},
                "hotspots": [
                    make_hotspot("ep02_hs_fork", [96, 138], "C21", "回收餐盘的时候，她弯下腰，从床底下的缝隙里摸出一把叉子。", s),
                    make_hotspot("ep02_hs_milk", [198, 90], "C76", "“喝吧，助眠的，要加糖我这里有。”", s),
                ],
            },
        ),
    ]
    return {
        "episode_id": "ep02",
        "episode_num": 2,
        "episode_key": "Episode-02",
        "chapter_title": "铁锈晕染的喜欢",
        "source_file": s,
        "scenes": scenes,
    }


def build_ep03() -> dict:
    s = SRC_EP03
    scenes = [
        make_scene(
            "ep03_s01_escape_plan",
            "【1.3.1】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_wall_edge", "lean_wall", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
            ],
            [
                say("xiaolin", "单小林", "normal", "“我们应该在地底下吧。”", s, True),
                say(
                    "xiaoyi",
                    "单小伊",
                    "normal",
                    "“我也这么觉得，你看，没有窗子，一点太阳光都看不到，哪里有房子这么修的，所以这里一定是地下室，所以，要逃出去必须往上。”",
                    s,
                    True,
                ),
                say("xiaoyi", "单小伊", "happy", "“小林哥哥是夜猫子。”", s, True),
                say("xiaolin", "单小林", "smile", "“小伊是夜狗子。”", s, True),
                narr("单小伊忽然乐了起来，嘻嘻嘻笑个不停。", s, [act_emote("xiaoyi", "music_note")]),
                narr("今天是5月28日，星期四。", s),
                narr("只有一天了。", s),
                say("xiaoyi", "单小伊", "worried", "“呐，我说，实在没有办法的话，要不就算了吧。”", s, True, [act_micro("xiaoyi", "turn_away")]),
                say(
                    "xiaoyi",
                    "单小伊",
                    "broken",
                    "“连一点机会都找不到，想不出该怎么逃出去，最后只能……他们对我做什么，我就默默承受下来好了，不就是第二阶段实验吗，既然已经经历过来的你能安然无恙，那我也可以……”",
                    s,
                    True,
                ),
                choice_beat(
                    [
                        choice_opt(
                            "“不，不是这样的！”",
                            s,
                            [
                                narr("虽然兄妹的身份犹待商榷，但一想到同样的惨叫可能会出自小伊，心就微微刺痛。", s),
                            ],
                            sanity=2,
                            bond=6,
                            truth=1,
                        ),
                        choice_opt(
                            "算……了？",
                            s,
                            [
                                narr("安然无恙吗？", s),
                            ],
                            sanity=-4,
                            bond=2,
                        ),
                    ]
                ),
                say("xiaoyi", "单小伊", "angry", "“不行！小林，我什么都不想忘记！”", s, True, [act_pose("xiaoyi", "lean_wall", "left")]),
                say("xiaolin", "单小林", "cold", "“我们要被关在这里多久，一辈子吗？”", s, True),
                say("xiaoyi", "单小伊", "worried", "“小林，我不想死，也不想在这里待一辈子。医生把我们关起来，是不对的，是犯法的。”", s, True),
                narr("房间外，脚步声由远及近，又由近及远。", s, [act_frag("C68"), act_emote("xiaolin", "dots")]),
                narr("54号之后都是失败品，会被移送到E3区处理掉。", s),
                say("xiaolin", "单小林", "cold", "“医生和护士是敌人。”", s, True),
                say("xiaoyi", "单小伊", "normal", "“也就是说，如果屏住呼吸，能多坚持一会儿对吧？”", s, True),
                say("xiaoyi", "单小伊", "happy", "“学游泳的时候我玩过憋气，最多能憋一分多钟！”", s, True),
                say("xiaolin", "单小林", "normal", "“护士年轻力壮，我们不是对手，但医生已经老了，如果突然逃跑，医生未必能追上。”", s, True),
                say("xiaoyi", "单小伊", "normal", "“这样的话，必须先把护士引开。”", s, True),
                say("xiaolin", "单小林", "cold", "“就由我来做吧。”", s, True),
                say(
                    "xiaolin",
                    "单小林",
                    "smile",
                    "“我会给他们一个，不得不管这边的理由。剩下的就交给你，护士说，走廊的尽头是甬道，出口没可能在别的地方了。”",
                    s,
                    True,
                ),
                say("xiaoyi", "单小伊", "worried", "“那你呢，你怎么办？你搞完破坏，他们会对你做什么？”", s, True),
                say("xiaolin", "单小林", "smile", "“不重要了。你只要能出去，找到爸爸妈妈，找到警察，就能把我救出来。”", s, True),
                say("xiaoyi", "单小伊", "normal", "“嗯，小林哥哥你放心，我不会犹豫的。”", s, True, [act_stat(bond=5)]),
            ],
        ),
        make_scene(
            "ep03_s02a_unexpected_visit",
            "【1.3.2】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "up"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
                actor_setup("nurse", "left_door", "idle", "down"),
                actor_setup("ye", [140, 78], "idle", "down"),
            ],
            [
                narr("当天上午，意外发生了。", s, [act_fx("door_open_left"), act_sfx("door")]),
                narr(
                    "护士和她的“主人”，也就是医生，来到了我的房间。",
                    s,
                    [act_move("nurse", [140, 114], 64), act_move("ye", [140, 90], 48), act_emote("xiaoyi", "exclaim")],
                ),
                narr("“主人”的心灵像是一团雾，如果想强行探进去，会被一堵墙挡在外面。", s),
                narr("而护士的心灵则是根本不存在。", s),
                narr("单小伊是这样形容护士的：", s),
                say("xiaoyi", "单小伊", "worried", "用眼睛看，护士就站在这里", s, True),
                say("xiaoyi", "单小伊", "worried", "用心灵看，根本没有这个人。", s, True, [act_stat(truth=3)]),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“接下来是一些比较常规的测试，其实在房间里也可以完成，但主人希望做个展示。”",
                    s,
                    False,
                    [act_move("nurse", "left_door", 62), act_move("xiaolin", "left_door", 62)],
                ),
            ],
        ),
        make_scene(
            "ep03_s02b_atrium_showcase",
            "【1.3.2】",
            "atrium_center",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "test_desk", "idle", "up"),
                actor_setup("nurse", [198, 148], "idle", "left"),
                actor_setup("no53", "glass_cell_center", "sit_curl", "left"),
                actor_setup("ye", "upper_gallery_2", "idle", "down"),
                actor_setup("gold_prof", "upper_gallery_1", "idle", "down"),
            ],
            [
                narr(
                    "最终我被带到一个环形中厅，垂直高度约两层楼，面积比病房大，内部构筑类似会议室或教室，中厅的四周墙壁在约三米之下的材质和病房一样，而那之上的部分由单向透光的玻璃构成。",
                    s,
                ),
                narr("护士给我戴上一个头盔，头盔上拖着一根数据线，连接到房间里的计算机设备。", s, [act_sfx("pickup"), act_frag("C01")]),
                narr("大屏幕的右下角，倒计时的数字以秒为单位跳动着。", s),
                narr("倒计时还剩下600秒左右时，难度陡然攀升，给了我一些压力。", s, [act_frag("C04")]),
                narr("算下来感觉额头都在隐隐发烫，我写出答案，放下触控笔，看向护士。", s, [act_stat(exp_value=8)]),
                narr(
                    "接下来倒计时刷新，大屏幕上出现一百张图片，护士要求我记住他们，一段时间后，数百张相似但各有特征的图片混杂进来，然后打乱，我需要在其中选出之前记忆的那些。",
                    s,
                ),
                say("nurse", "护士", "normal", "“玻璃管里已经被抽成了真空，里面放着一根羽毛，你需要在不接触玻璃管的情况下，让羽毛移动。”", s),
                narr("我直接拍了一下桌子底部，羽毛弹起来。", s, [act_sfx("knock")]),
                say("nurse", "护士", "smile", "“不是这样的，桌底也不能接触，你要试着用意念。”", s),
                say("xiaolin", "单小林", "normal", "“做不到。”", s),
                narr(
                    "她伸手一按，那一角的墙壁忽然变得透明。",
                    s,
                    [act_move("xiaolin", "glass_wall_left", 66), act_move("nurse", [276, 134], 66), act_fx("transparent_wall_on")],
                ),
                narr("一名年龄与我相仿的女生环抱着双膝，缩在墙壁另一端的角落发抖，脑袋埋在膝盖间。", s, [act_micro("no53", "shiver")]),
                say("nurse", "护士", "normal", "“你能告诉我，她在想什么吗？”", s),
                say("xiaolin", "单小林", "sad", "“她在害怕。”", s),
                say("xiaolin", "单小林", "sad", "“她的头很疼，给她点止痛药吧。”", s),
                say("xiaolin", "单小林", "normal", "“她在想今天中午吃什么。”", s),
                say(
                    "nurse",
                    "护士",
                    "normal",
                    "“你能驱使着她做出特定动作吗？例如，站起来，原地旋转两周半，然后蹲下。”",
                    s,
                    False,
                    [act_emote("xiaolin", "question")],
                ),
                narr("上方的单向玻璃突然变得透明，医生向护士示意：“就到这里吧。”", s, [act_frag("C100")]),
                say("gold_prof", "同僚", "normal", "“Guess who he reminds of me?”", s),
                say("ye", "医生", "mock", "“与当年的珂珂比起来，呵呵，”", s),
                say("ye", "医生", "normal", "“圣心的道路几乎被她改变。你也当过她的信徒，不是吗？”", s, False, [act_stat(truth=3)]),
                say("ye", "医生", "normal", "“是的，事实已经证明，能力的运用需要经过训练，而算力决定的是上限。”", s),
            ],
        ),
        make_scene(
            "ep03_s02c_corridor_empty",
            "【1.3.2】",
            "corridor_ring",
            "clinical_dim",
            "xiaolin",
            [
                actor_setup("xiaolin", "corridor_mid", "idle", "left"),
                actor_setup("nurse", [196, 142], "idle", "left"),
            ],
            [
                say("xiaolin", "单小林", "normal", "“刚刚那算什么？”", s),
                say("xiaolin", "单小林", "smile", "“没想到在这里也要考试，真是无处可逃。”", s),
                narr("路过走廊时，我留意了与我和单小伊邻近的另外7个房间。", s),
                narr("失败品失去一切，胜者活到最后。", s, [act_stat(sanity=-3)]),
                narr("而谁又能一直赢下去呢？", s, [act_move("nurse", "door_51", 62)]),
            ],
            free_roam={
                "enabled": True,
                "protagonist": "xiaolin",
                "advance_point": {"at": "door_51"},
                "hotspots": [
                    make_hotspot("ep03_hs_empty_ward", [316, 108], "C69", "里面已不再有活生生的心灵。", s),
                ],
            },
        ),
        make_scene(
            "ep03_s03_ring_sketch",
            "【1.3.3】",
            "ward_dual",
            "night_dark",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
            ],
            [
                say("xiaoyi", "单小伊", "worried", "“你走后不久，53号也被带走了！”", s, True),
                say("xiaolin", "单小林", "normal", "“嗯，我知道，我见到她了。”", s, True),
                narr("一边在墙上画图，我一边和小伊推测着周围的结构。", s, [act_move("xiaolin", "left_corner", 66), act_fx("wall_doodle_map")]),
                narr(
                    "最后，我们的猜想是，整个圣心医院E区由多段同心圆环构成，我们房间外走廊向左弯曲，也就是一段弧，走廊的尽头有通往内层圆环、外层圆环的通道，对应三岔路口的不同甬道，往左的甬道通向更内层的实验机构，另外两条不知道哪一个是出口。",
                    s,
                ),
                narr("我们的心灵，难道不止可以传递信息吗？", s, [act_move("xiaolin", "left_center", 62)]),
                say("xiaoyi", "单小伊", "happy", "“让我来试试！”", s, True),
                narr("她让我把右手食指插在左鼻孔，左手食指插在右鼻孔里。", s),
                say("xiaolin", "单小林", "smile", "“我才不。”", s, True),
                say("xiaoyi", "单小伊", "normal", "“她是我的朋友，我们要把她也救出去。”", s, True, [act_stat(bond=4)]),
                narr("在那个破绽百出的计划中，我和单小伊缝缝补补，像两个走投无路的裁缝。", s),
            ],
            free_roam={
                "enabled": True,
                "protagonist": "xiaolin",
                "advance_point": {"at": "left_bed"},
                "hotspots": [
                    make_hotspot("ep03_hs_ring_map", [76, 94], "C17", "走廊是一段圆弧，两端都有甬道。", s),
                ],
            },
        ),
        make_scene(
            "ep03_s04a_call_me_sister",
            "【1.3.4】",
            "ward_dual",
            "clinical_bright",
            "xiaolin",
            [
                actor_setup("xiaolin", "left_center", "idle", "right"),
                actor_setup("xiaoyi", "right_wall_edge", "lean_wall", "left"),
            ],
            [
                narr("5月29日，星期五，倒计时归零了。", s),
                narr("哥哥的计划，一点都没有考虑到自己的安危吧。", s),
                narr("除非她能拿出属于自己的方案。", s),
                say("xiaoyi", "单小伊", "normal", "“呐，小林，护士说，你已经恢复了很多记忆，要进入第三阶段的实验了。”", s, True),
                say("xiaoyi", "单小伊", "worried", "“那，你想起我了吗？”", s, True, [act_micro("xiaolin", "hesitate")]),
                say(
                    "xiaoyi",
                    "单小伊",
                    "worried",
                    "“我们一起去过的公园，写过的作业，吃过的冰激凌，挨过的打，受过的欺负和欺负别人……关于我们的一切，你都想起来了吗？”",
                    s,
                    True,
                ),
                say("xiaoyi", "单小伊", "normal", "“不用再假装了，我很聪明的。”", s, True),
                say("xiaoyi", "单小伊", "happy", "“但尽管如此，我还是非常肯定你就是单小林。”", s, True),
                say("xiaoyi", "单小伊", "happy", "“因为心灵与心灵之间，是不一样的。”", s, True, [act_fx("telepathy_stars")]),
                walk_to("xiaolin", "left_wall_edge", 18, "knock_ripple", "knock"),
                say("xiaoyi", "单小伊", "worried", "“可以叫我一声妹妹吗？”", s, True, [act_frag("C47"), act_pose("xiaolin", "lean_wall", "right")]),
                narr("这些天里，他还从来没有说出这个称呼。", s),
                choice_beat(
                    [
                        choice_opt(
                            "“小伊……妹妹。你是我的妹妹……”",
                            s,
                            [
                                say("xiaoyi", "单小伊", "happy", "“嗯！”", s, True),
                            ],
                            sanity=4,
                            bond=12,
                        ),
                        choice_opt(
                            "“……”",
                            s,
                            [
                                say("xiaolin", "单小林", "sad", "“小伊……妹妹。你是我的妹妹……”", s, True),
                            ],
                            sanity=-3,
                            bond=6,
                            truth=1,
                        ),
                    ]
                ),
                narr("单小伊作出满意的回应。", s, [act_emote("xiaoyi", "heart_wave")]),
                narr("隔壁，拍打墙壁的声音猛烈地响起。", s, [act_pose("xiaolin", "knock_wall", "right"), act_fx("knock_ripple"), act_sfx("knock")]),
                narr(
                    "浸着迷药的毛巾捂住她的口鼻，单小伊头一歪软倒下去，在那前一刻，她做出了生命中最深的一次呼吸。",
                    s,
                    [act_fx("door_open_right"), act_sfx("door"), act_pose("xiaoyi", "collapsed", "down")],
                ),
            ],
        ),
        make_scene(
            "ep03_s04b_corridor_breakout",
            "【1.3.4】",
            "corridor_ring",
            "clinical_bright",
            "xiaoyi",
            [
                actor_setup("xiaoyi", "door_52", "lie_bed", "right"),
                actor_setup("nurse", [202, 112], "idle", "right"),
                actor_setup("ye", "corridor_mid", "idle", "left"),
            ],
            [
                narr("毛巾被移走，天花板开始移动，戴着屏蔽心感力场的仪器，年老的医生背着手注视着这一切。", s, [act_move("xiaoyi", [228, 136], 54)]),
                narr("什么东西破碎的声音传来，接着是刺耳的警报声。", s, [act_sfx("shatter"), act_fx("alarm_flash"), act_sfx("alarm"), act_frag("C63")]),
                narr("护士转身，向着哥哥的房间匆匆而去，医生独自把转运床推向甬道。", s, [act_move("nurse", "door_51", 112)]),
                narr("既然这样，她将执行自己的方案。", s),
                narr(
                    "单小伊闪电般从转运床上弹起，这一击，精准地命中在医生的头顶。",
                    s,
                    [act_pose("xiaoyi", "idle", "right"), act_move("xiaoyi", "corridor_mid", 120), act_sfx("knock")],
                ),
                narr(
                    "伴随着惊诧与怒吼，单小伊和医生一起翻倒在地，无视了碰撞带来的痛楚，在扭打中，她死死地掐住了医生的喉咙。",
                    s,
                    [act_pose("ye", "collapsed", "down"), act_emote("ye", "exclaim")],
                ),
                narr(
                    "医生抓住单小伊的手指，一根根地掰开，然后用力一扭，整个手臂几乎被拧了一圈，她疼得眼泪溢出来，身体趔趔趄趄被医生牵制住，然而她的脸上毫无痛苦的神情，相反，是胜利的笑容。",
                    s,
                    [act_emote("xiaoyi", "pain_spark")],
                ),
                narr("在冰凉的地板上，躺着医生头部佩戴的屏蔽仪器。", s, [act_frag("C08")]),
                narr("局势瞬间逆转。", s, [act_fx("telepathy_stars"), act_sfx("tinnitus")]),
                narr(
                    "医生的呼救在下一刻就变成了乱码一样难以辨听的喊声，单小伊的精神力量席卷而来，海量的混乱信息向他的脑海疯狂涌入，脑电波陷入紊乱，这瞬间的失神是致命的，单小伊跪在医生身上，膝盖抵住他的胸口，充满青春活力的双手死死扼住苍老的咽喉，他已无力反击。",
                    s,
                ),
                say("xiaoyi", "单小伊", "angry", "“小林！快跑——”", s, True, [act_stat(bond=8)]),
                narr("与此同时，护士以非人的速度掠向走廊。", s, [act_move("nurse", [196, 138], 138)]),
                narr("引开所有人的事情，由我来做就好了。", s),
                narr("然而，她却迟迟没有看见病房门口出现人影。", s),
                narr("腿上传来刺痛，单小伊松开即将窒息的医生，拔腿向甬道飞奔。", s, [act_emote("xiaoyi", "pain_spark"), act_move("xiaoyi", [316, 142], 106)]),
                say(
                    "ye",
                    "医生",
                    "shock",
                    "“不用管她了，她根本通不过自律安保机关的身份认证。先抢救51号，把他拘束起来。”",
                    s,
                    False,
                    [act_move("nurse", "door_51", 128)],
                ),
                narr("抢救？", s),
                narr("单小伊懂了。", s),
                narr("隐瞒了一部分方案的，不止她一个人。", s, [act_frag("C49"), act_stat(sanity=-6, truth=4)]),
                narr("为了把护士从第二阶段实验体面前引开，哥哥采用的方案，是以某种方式毁坏更珍贵的第三阶段实验体——他自己。", s),
                narr(
                    "泪水在眼眶中打转，下一瞬，目光扫清所有犹豫，单小伊向右方的甬道冲去，复杂的按键令人眼花缭乱，凭着直觉，她用力地拍打着向上的箭头。",
                    s,
                ),
                walk_to("xiaoyi", "passage_right", 20, "alarm_flash", "door"),
            ],
        ),
        make_scene(
            "ep03_s04c_sunlight_fall",
            "【1.3.4】",
            "exit_sunlight",
            "clinical_bright",
            "xiaoyi",
            [
                actor_setup("xiaoyi", "tunnel_mouth", "idle", "right"),
            ],
            [
                narr("客观时间上大约流逝了不到一分钟，主观上长得像一生。", s),
                say("xiaoyi", "单小伊", "broken", "“啊，啊……啊……”", s, False, [act_move("xiaoyi", "sunlight_edge", 56)]),
                narr("指缝间漏下金黄，那是久违的阳光啊。", s, [act_frag("C51"), act_emote("xiaoyi", "heart_wave")]),
                narr(
                    "她飞扑出去，却不慎一头栽倒，弄得脸上全是泥土，还有青草的味道。",
                    s,
                    [act_move("xiaoyi", "grass_fall", 88), act_pose("xiaoyi", "collapsed", "down")],
                ),
                narr("不行，不能放松，圣心医院的安保很快就要四处搜捕她这个实验体，必须跑回瀚海城的家，把一切告诉爸爸妈妈，告诉警察！", s),
                narr("可是身体，无论如何也使不上劲。", s),
                narr("单小伊疑惑地看向她右边的小腿。", s),
                narr("一根麻醉针，静静地插在那里。", s, [act_sfx("tinnitus"), act_stat(sanity=-6)]),
                say("xiaoyi", "单小伊", "angry", "“真是……可恶。”", s),
                narr("她不喜欢这样的游戏，一点意思也没有。", s),
                narr("单小伊失去了意识。", s, [act_fx("lights_off")]),
            ],
        ),
    ]
    return {
        "episode_id": "ep03",
        "episode_num": 3,
        "episode_key": "Episode-03",
        "chapter_title": "二者难兼的希望",
        "source_file": s,
        "scenes": scenes,
    }


def collect_episode_fragments(ep_data: dict) -> list:
    found = []
    for sc in ep_data["scenes"]:
        for b in sc["beats"]:
            if b["type"] == "line":
                for act in b.get("actions", []):
                    if act.get("op") == "grant_fragment":
                        found.append(act["fragment_id"])
            elif b["type"] == "choice":
                for opt in b.get("options", []):
                    fid = opt.get("grant_fragment", "")
                    if fid:
                        found.append(fid)
        fr = sc.get("free_roam", {})
        if fr and fr.get("enabled"):
            for hs in fr.get("hotspots", []):
                fid = hs.get("fragment_id", "")
                if fid:
                    found.append(fid)
    return found


def verify_and_write(episodes: list) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    raw_map = {}
    for src_fn in [SRC_EP01, SRC_EP02, SRC_EP03]:
        with open(os.path.join(NOVEL_DIR, src_fn), "r", encoding="utf-8") as f:
            raw_map[src_fn] = f.read()

    with open(os.path.join(ROOT, "data", "memory_catalog.json"), "r", encoding="utf-8") as f:
        cat = json.load(f)

    expected_by_ep = {}
    for item in cat["fragments"]:
        ek = item["episode_key"]
        if ek in {"Episode-01", "Episode-02", "Episode-03"}:
            expected_by_ep.setdefault(ek, set()).add(item["id"])

    for ep in episodes:
        ek = ep["episode_key"]
        src_fn = ep["source_file"]
        raw = raw_map[src_fn]
        assert ep["chapter_title"] in raw, f"chapter_title mismatch in {ek}"

        beat_total = 0
        for sc in ep["scenes"]:
            anc = sc["section_anchor"]
            assert anc in raw, f"anchor {anc} not in {src_fn}"
            for b in sc["beats"]:
                beat_total += 1
                if b["type"] == "line":
                    txt = b["text"]
                    lbl = b["speaker_label"]
                    assert txt in raw, f"[{sc['scene_id']}] text not in {src_fn}: {txt!r}"
                    if lbl:
                        assert lbl in raw, f"[{sc['scene_id']}] speaker_label not in {src_fn}: {lbl!r}"
                elif b["type"] == "choice":
                    for opt in b["options"]:
                        assert opt["label_text"] in raw, f"[{sc['scene_id']}] choice label not in {src_fn}: {opt['label_text']!r}"
                        for bl in opt["branch_lines"]:
                            assert bl["text"] in raw, f"[{sc['scene_id']}] branch text not in {src_fn}: {bl['text']!r}"
                            if bl["speaker_label"]:
                                assert bl["speaker_label"] in raw, f"[{sc['scene_id']}] branch speaker not in {src_fn}: {bl['speaker_label']!r}"
            fr = sc.get("free_roam", {})
            if fr and fr.get("enabled"):
                for hs in fr["hotspots"]:
                    assert hs["quote_text"] in raw, f"[{sc['scene_id']}] hotspot quote not in {src_fn}: {hs['quote_text']!r}"

        found_list = collect_episode_fragments(ep)
        found_set = set(found_list)
        exp_set = expected_by_ep[ek]
        assert len(found_list) == len(found_set), f"Duplicate fragments in {ek}: {found_list}"
        assert found_set == exp_set, f"Fragment mismatch in {ek}: missing={exp_set - found_set}, extra={found_set - exp_set}"

        json_text = json.dumps(ep, ensure_ascii=False, indent=2)
        assert SEMI_ASCII not in json_text and SEMI_FULL not in json_text, f"Semicolon detected in {ek} JSON!"

        out_path = os.path.join(OUT_DIR, f"{ep['episode_id']}.json")
        with open(out_path, "w", encoding="utf-8") as f:
            f.write(json_text + "\n")

        print(f"[OK] Wrote {out_path} | scenes={len(ep['scenes'])} | beats={beat_total} | fragments={len(found_set)}/{len(exp_set)}")


def main() -> int:
    with open(__file__, "r", encoding="utf-8") as self_f:
        self_src = self_f.read()
    assert SEMI_ASCII not in self_src and SEMI_FULL not in self_src, "Semicolon found in build_ep01_03.py itself!"

    eps = [build_ep01(), build_ep02(), build_ep03()]
    verify_and_write(eps)
    return 0


if __name__ == "__main__":
    sys.exit(main())
