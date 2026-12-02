import glob
import json
import os
import re
import subprocess
import sys

SEMI_ASCII = chr(59)
SEMI_FULL = chr(65307)

REPO_ROOT = r"F:\苍白有瑕的囚笼"
ROOT = r"F:\苍白有瑕的囚笼\godot_v3_rpg"
GODOT_CARD_DATA = r"F:\苍白有瑕的囚笼\godot\data\game_data.json"
NOVEL_DIR = r"F:\苍白有瑕的囚笼\原著小说与设定集\01_第一季_逃离圣心医院"

ALLOWED_UI_TOKENS = {
    "白屋",
    "开始",
    "继续",
    "章节",
    "记忆",
    "状态",
    "快进",
    "跳过",
    "存档",
    "读档",
    "返回",
    "确定",
    "关闭",
    "实验价值",
    "权限",
    "理智",
    "羁绊",
    "真相",
    "—",
}

ALLOWED_UI_PATTERNS = {
    "Episode-07  夜色喧嚣落幕",
    "记忆  %d / %d",
    "理智 %d    羁绊 %d    真相 %d    记忆 %d",
}


def load_novel_sources() -> tuple[dict[str, str], list[str]]:
    sources: dict[str, str] = {}
    ep07_outline_lines: list[str] = []
    for p in sorted(glob.glob(os.path.join(NOVEL_DIR, "Episode-*.md"))):
        fn = os.path.basename(p)
        with open(p, "r", encoding="utf-8") as f:
            raw = f.read()
        if fn == "Episode-07 夜色喧嚣落幕.md":
            all_lines = raw.splitlines()
            raw = "\n".join(all_lines[:87])
            ep07_outline_lines = [ln.strip() for ln in all_lines[87:] if ln.strip()]
        sources[fn] = raw
    return sources, ep07_outline_lines


def exact_substring_in_source(sub: str, raw: str) -> bool:
    if sub == "":
        return True
    return sub in raw


def exact_substring_in_any_source(sub: str, sources: dict[str, str]) -> bool:
    for raw in sources.values():
        if sub in raw:
            return True
    return False


def collect_action_fragments(actions: list, bucket: list[str], non_choice_bucket: set[str] | None = None) -> None:
    if not isinstance(actions, list):
        return
    for act in actions:
        if not isinstance(act, dict):
            continue
        op = act.get("op") or act.get("type") or act.get("action") or ""
        if op in ("grant_fragment", "unlock_fragment"):
            fid = str(act.get("fragment_id") or act.get("id") or act.get("card_id") or "").strip()
            if fid:
                bucket.append(fid)
                if non_choice_bucket is not None:
                    non_choice_bucket.add(fid)


def check_episode_json(
    ep_path: str,
    sources: dict[str, str],
    ep07_outline_lines: list[str],
    valid_frag_ids: set[str],
    granted_all: list[str],
    granted_deterministic: set[str],
) -> tuple[int, int, list[str]]:
    errors: list[str] = []
    checked_count = 0
    beat_count = 0
    bn = os.path.basename(ep_path)

    with open(ep_path, "r", encoding="utf-8") as f:
        data = json.load(f)

    ep_src = data.get("source_file", "")
    if ep_src not in sources:
        errors.append(f"{bn}: invalid episode source_file '{ep_src}'")
        return 0, 0, errors

    ch_title = data.get("chapter_title", "")
    if not ch_title or not exact_substring_in_source(ch_title, sources[ep_src]):
        errors.append(f"{bn}: chapter_title {ch_title!r} is NOT exact substring of {ep_src}")
    checked_count += 1

    for sc in data.get("scenes", []):
        sc_id = sc.get("scene_id", "?")
        anchor = sc.get("section_anchor", "")
        if anchor and not exact_substring_in_source(anchor, sources[ep_src]):
            errors.append(f"{bn} [{sc_id}]: section_anchor {anchor!r} not in {ep_src}")

        for idx, beat in enumerate(sc.get("beats", [])):
            beat_count += 1
            btype = beat.get("type", "line")

            top_gf = str(beat.get("grant_fragment", "")).strip()
            if top_gf:
                granted_all.append(top_gf)
                granted_deterministic.add(top_gf)
                if top_gf not in valid_frag_ids:
                    errors.append(f"{bn} [{sc_id}#{idx}]: invalid grant_fragment '{top_gf}'")

            reach_gf = str(beat.get("on_reach_fragment", "")).strip()
            if reach_gf:
                granted_all.append(reach_gf)
                granted_deterministic.add(reach_gf)
                if reach_gf not in valid_frag_ids:
                    errors.append(f"{bn} [{sc_id}#{idx}]: invalid on_reach_fragment '{reach_gf}'")

            before_len = len(granted_all)
            collect_action_fragments(beat.get("actions", []), granted_all, granted_deterministic)
            collect_action_fragments(beat.get("on_reach_actions", []), granted_all, granted_deterministic)
            for new_fid in granted_all[before_len:]:
                if new_fid not in valid_frag_ids:
                    errors.append(f"{bn} [{sc_id}#{idx}]: invalid action fragment_id '{new_fid}'")

            if btype == "line":
                sf = beat.get("source_file", ep_src)
                txt = beat.get("text", "")
                spk_lbl = beat.get("speaker_label", "")
                if sf not in sources:
                    errors.append(f"{bn} [{sc_id}#{idx}]: unknown source_file '{sf}'")
                    continue
                if not txt or not exact_substring_in_source(txt, sources[sf]):
                    errors.append(f"{bn} [{sc_id}#{idx}]: line.text NOT exact substring of {sf}: {txt!r}")
                if spk_lbl and not exact_substring_in_source(spk_lbl, sources[sf]):
                    errors.append(f"{bn} [{sc_id}#{idx}]: speaker_label {spk_lbl!r} not in {sf}")
                if sf == "Episode-07 夜色喧嚣落幕.md":
                    for bad_ln in ep07_outline_lines:
                        if bad_ln and bad_ln in txt:
                            errors.append(f"{bn} [{sc_id}#{idx}]: leaked Ep07 outline note: {bad_ln!r}")
                checked_count += 1

            elif btype == "choice":
                p_txt = beat.get("prompt") or beat.get("text") or ""
                p_sf = beat.get("source_file", ep_src)
                p_spk = beat.get("speaker_label", "")
                if p_txt:
                    if p_sf not in sources or not exact_substring_in_source(p_txt, sources[p_sf]):
                        errors.append(f"{bn} [{sc_id}#{idx}]: choice prompt NOT exact substring of {p_sf}: {p_txt!r}")
                    checked_count += 1
                if p_spk and (p_sf not in sources or not exact_substring_in_source(p_spk, sources[p_sf])):
                    errors.append(f"{bn} [{sc_id}#{idx}]: choice speaker_label {p_spk!r} not in {p_sf}")

                opt_frag_sets: list[set[str]] = []
                for c_idx, opt in enumerate(beat.get("options", [])):
                    opt_local_frags: list[str] = []
                    sf = opt.get("source_file", ep_src)
                    lbl = opt.get("label_text", "")
                    if sf not in sources or not lbl or not exact_substring_in_source(lbl, sources[sf]):
                        errors.append(
                            f"{bn} [{sc_id}#{idx} opt{c_idx}]: option.label_text NOT exact substring of {sf}: {lbl!r}"
                        )
                    checked_count += 1

                    fid = str(opt.get("grant_fragment", "")).strip()
                    if fid:
                        granted_all.append(fid)
                        opt_local_frags.append(fid)
                        if fid not in valid_frag_ids:
                            errors.append(f"{bn} [{sc_id}#{idx} opt{c_idx}]: invalid fragment_id '{fid}'")

                    collect_action_fragments(opt.get("actions", []), opt_local_frags, None)
                    for afid in opt_local_frags:
                        if afid not in granted_all:
                            granted_all.append(afid)
                        if afid not in valid_frag_ids:
                            errors.append(f"{bn} [{sc_id}#{idx} opt{c_idx}]: invalid action fragment_id '{afid}'")

                    for b_idx, bline in enumerate(opt.get("branch_lines", [])):
                        bsf = bline.get("source_file", sf)
                        btxt = bline.get("text", "")
                        bspk = bline.get("speaker_label", "")
                        if bsf not in sources or not btxt or not exact_substring_in_source(btxt, sources[bsf]):
                            errors.append(
                                f"{bn} [{sc_id}#{idx} opt{c_idx} line{b_idx}]: branch_line.text NOT exact substring of {bsf}: {btxt!r}"
                            )
                        if bspk and not exact_substring_in_source(bspk, sources[bsf]):
                            errors.append(
                                f"{bn} [{sc_id}#{idx} opt{c_idx} line{b_idx}]: speaker_label {bspk!r} not in {bsf}"
                            )
                        checked_count += 1

                        bgf = str(bline.get("grant_fragment", "")).strip()
                        if bgf:
                            granted_all.append(bgf)
                            opt_local_frags.append(bgf)
                            if bgf not in valid_frag_ids:
                                errors.append(f"{bn} [{sc_id}#{idx} opt{c_idx} line{b_idx}]: invalid fragment '{bgf}'")
                        collect_action_fragments(bline.get("actions", []), opt_local_frags, None)
                    opt_frag_sets.append(set(opt_local_frags))

                if opt_frag_sets:
                    common_frags = set.intersection(*opt_frag_sets)
                    granted_deterministic.update(common_frags)

            elif btype == "free_roam":
                for hs in beat.get("hotspots", []):
                    sf = hs.get("source_file", ep_src)
                    qtxt = hs.get("quote_text", "")
                    hspk = hs.get("speaker_label", "")
                    fid = str(hs.get("fragment_id") or hs.get("grant_fragment") or "").strip()
                    if sf not in sources or not qtxt or not exact_substring_in_source(qtxt, sources[sf]):
                        errors.append(f"{bn} [{sc_id}#{idx} hotspot {hs.get('id')}]: quote_text NOT in {sf}: {qtxt!r}")
                    if hspk and (sf not in sources or not exact_substring_in_source(hspk, sources[sf])):
                        errors.append(f"{bn} [{sc_id}#{idx} hotspot {hs.get('id')}]: speaker_label {hspk!r} not in {sf}")
                    if fid:
                        granted_all.append(fid)
                        granted_deterministic.add(fid)
                        if fid not in valid_frag_ids:
                            errors.append(f"{bn} [{sc_id}#{idx} hotspot {hs.get('id')}]: invalid fragment_id '{fid}'")
                    checked_count += 1

        fr = sc.get("free_roam", {})
        if isinstance(fr, dict) and fr.get("enabled"):
            for hs in fr.get("hotspots", []):
                sf = hs.get("source_file", ep_src)
                qtxt = hs.get("quote_text", "")
                hspk = hs.get("speaker_label", "")
                fid = str(hs.get("fragment_id") or hs.get("grant_fragment") or "").strip()
                if sf not in sources or not qtxt or not exact_substring_in_source(qtxt, sources[sf]):
                    errors.append(f"{bn} [{sc_id} hotspot {hs.get('id')}]: quote_text NOT exact substring of {sf}: {qtxt!r}")
                if hspk and (sf not in sources or not exact_substring_in_source(hspk, sources[sf])):
                    errors.append(f"{bn} [{sc_id} hotspot {hs.get('id')}]: speaker_label {hspk!r} not in {sf}")
                if sf == "Episode-07 夜色喧嚣落幕.md":
                    for bad_ln in ep07_outline_lines:
                        if bad_ln and bad_ln in qtxt:
                            errors.append(f"{bn} [{sc_id} hotspot {hs.get('id')}]: leaked Ep07 outline note: {bad_ln!r}")
                if fid:
                    granted_all.append(fid)
                    granted_deterministic.add(fid)
                    if fid not in valid_frag_ids:
                        errors.append(f"{bn} [{sc_id} hotspot {hs.get('id')}]: invalid fragment_id '{fid}'")
                checked_count += 1

    return checked_count, beat_count, errors


def check_memory_catalog_vs_game_data(sources: dict[str, str]) -> tuple[set[str], list[str]]:
    errors: list[str] = []
    cat_path = os.path.join(ROOT, "data/memory_catalog.json")
    if not os.path.exists(cat_path):
        return set(), ["data/memory_catalog.json does not exist"]
    if not os.path.exists(GODOT_CARD_DATA):
        return set(), [f"{GODOT_CARD_DATA} does not exist"]

    with open(cat_path, "r", encoding="utf-8") as f:
        cat = json.load(f)
    with open(GODOT_CARD_DATA, "r", encoding="utf-8") as f:
        gd = json.load(f)

    frags = cat.get("fragments", [])
    if len(frags) != 60:
        errors.append(f"memory_catalog.json expected 60 fragments, got {len(frags)}")

    gd_cards_by_id = {c["id"]: c for c in gd.get("cards", []) if isinstance(c, dict) and "id" in c}
    expected_s1_ids: set[str] = set()
    for c in gd.get("cards", []):
        q = c.get("memoryQuote", "")
        if not q or SEMI_ASCII in q or SEMI_FULL in q:
            continue
        if exact_substring_in_any_source(q, sources):
            expected_s1_ids.add(c["id"])

    cat_ids: set[str] = set()
    for item in frags:
        fid = item.get("id", "")
        cat_ids.add(fid)
        if fid not in gd_cards_by_id:
            errors.append(f"Fragment {fid} missing from game_data.json")
            continue
        gcard = gd_cards_by_id[fid]
        if item.get("name") != gcard.get("name"):
            errors.append(f"Fragment {fid} name mismatch: {item.get('name')!r} != {gcard.get('name')!r}")
        if item.get("tags") != gcard.get("tags", []):
            errors.append(f"Fragment {fid} tags mismatch: {item.get('tags')!r} != {gcard.get('tags')!r}")
        mq = item.get("memory_quote", "")
        if mq != gcard.get("memoryQuote", ""):
            errors.append(f"Fragment {fid} memory_quote mismatch with game_data.json")
        sf = item.get("source_file", "")
        if sf not in sources or not exact_substring_in_source(mq, sources[sf]):
            errors.append(f"Fragment {fid} memory_quote not exact substring of {sf}: {mq!r}")

    if cat_ids != expected_s1_ids:
        missing = sorted(expected_s1_ids - cat_ids)
        extra = sorted(cat_ids - expected_s1_ids)
        errors.append(f"Season-1 memory set mismatch vs game_data.json: missing={missing}, extra={extra}")

    if cat.get("tag_labels") != gd.get("labels", {}).get("tags", {}):
        errors.append("tag_labels in memory_catalog.json does not match game_data.json labels.tags")

    return cat_ids, errors


def check_gdscript_quotes_and_ui_strings(sources: dict[str, str]) -> tuple[int, list[str]]:
    errors: list[str] = []
    checked_strings = 0
    scripts_dir = os.path.join(ROOT, "scripts")
    cjk_str_re = re.compile(r'"([^"]*[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef][^"]*)"')

    for dirpath, _, filenames in os.walk(scripts_dir):
        for fn in sorted(filenames):
            if not fn.endswith(".gd"):
                continue
            full_p = os.path.join(dirpath, fn)
            rel_p = os.path.relpath(full_p, ROOT)
            with open(full_p, "r", encoding="utf-8") as f:
                lines = f.read().splitlines()

            for ln_no, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("#"):
                    continue
                for m in cjk_str_re.finditer(line):
                    val = m.group(1)
                    checked_strings += 1
                    if val in ALLOWED_UI_TOKENS or val in ALLOWED_UI_PATTERNS:
                        continue
                    if val in sources:
                        continue
                    if exact_substring_in_any_source(val, sources):
                        continue
                    errors.append(f"Unauthorized or fabricated Chinese string in {rel_p}:{ln_no}: {val!r}")

    return checked_strings, errors


def check_used_svg_zero_text() -> list[str]:
    errors: list[str] = []
    required_svgs = [
        "action_arrow.svg",
        "res_expValue.svg",
        "res_authority.svg",
        "res_sanity.svg",
        "res_bond.svg",
        "res_memory.svg",
        "tag_bond.svg",
        "tag_clue.svg",
        "tag_event.svg",
        "tag_freedom.svg",
        "tag_item.svg",
        "tag_none.svg",
        "tag_outside.svg",
        "tag_place.svg",
        "tag_psy.svg",
        "tag_sanity.svg",
        "tag_scheme.svg",
        "tag_trust.svg",
        "tag_truth.svg",
    ]
    for fn in required_svgs:
        p = os.path.join(ROOT, "assets/icons", fn)
        if not os.path.exists(p):
            errors.append(f"Missing required icon SVG: {fn}")
            continue
        with open(p, "r", encoding="utf-8") as f:
            txt = f.read().lower()
        if "<text" in txt or "<tspan" in txt:
            errors.append(f"Forbidden <text> element found in active UI icon SVG: {fn}")
    return errors


def scan_semicolons() -> tuple[int, int, int, list[str]]:
    semi_errors: list[str] = []
    ascii_total = 0
    full_total = 0
    scanned_files = 0
    text_exts = {".gd", ".json", ".md", ".tscn", ".tres", ".cfg", ".godot", ".svg", ".py", ".import", ".uid"}
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in {".godot", "__pycache__", "saves"}]
        for fn in filenames:
            ext = os.path.splitext(fn)[1].lower()
            if ext not in text_exts:
                continue
            full_p = os.path.join(dirpath, fn)
            try:
                with open(full_p, "r", encoding="utf-8") as f:
                    content = f.read()
            except Exception:
                continue
            scanned_files += 1
            for line_no, line in enumerate(content.splitlines(), 1):
                c_a = line.count(SEMI_ASCII)
                c_f = line.count(SEMI_FULL)
                if c_a > 0 or c_f > 0:
                    ascii_total += c_a
                    full_total += c_f
                    semi_errors.append(
                        f"Semicolon in {os.path.relpath(full_p, ROOT)}:{line_no} (ascii={c_a}, full={c_f})"
                    )
    return scanned_files, ascii_total, full_total, semi_errors


def check_novel_isolation() -> list[str]:
    errors: list[str] = []
    try:
        proc = subprocess.run(
            ["git", "-C", REPO_ROOT, "status", "--porcelain", "--", "原著小说与设定集"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            check=False,
        )
        if proc.returncode == 0 and proc.stdout.strip():
            errors.append(f"Novel directory has unexpected git modifications:\n{proc.stdout.strip()}")
    except Exception as exc:
        errors.append(f"Failed to check git status for novel directory: {exc}")
    return errors


def main() -> int:
    sources, ep07_outline_lines = load_novel_sources()
    all_errors: list[str] = []

    valid_frags, cat_errs = check_memory_catalog_vs_game_data(sources)
    all_errors.extend(cat_errs)

    ep_files = sorted(glob.glob(os.path.join(ROOT, "data/episodes/ep*.json")))
    if len(ep_files) != 7:
        all_errors.append(f"Expected 7 episode JSON files, found {len(ep_files)}")

    total_text_nodes = 0
    total_beats = 0
    granted_all: list[str] = []
    granted_deterministic: set[str] = set()

    for ep_f in ep_files:
        cnt, b_cnt, errs = check_episode_json(
            ep_f,
            sources,
            ep07_outline_lines,
            valid_frags,
            granted_all,
            granted_deterministic,
        )
        total_text_nodes += cnt
        total_beats += b_cnt
        all_errors.extend(errs)

    unique_granted = set(granted_all)
    missing_frags = sorted(valid_frags - unique_granted)
    if missing_frags:
        all_errors.append(f"Memory fragments NOT obtainable in ep01..ep07: {missing_frags}")

    gd_str_count, gd_errs = check_gdscript_quotes_and_ui_strings(sources)
    all_errors.extend(gd_errs)

    svg_errs = check_used_svg_zero_text()
    all_errors.extend(svg_errs)

    scanned_files, semi_ascii_cnt, semi_full_cnt, semi_errs = scan_semicolons()
    all_errors.extend(semi_errs)

    iso_errs = check_novel_isolation()
    all_errors.extend(iso_errs)

    print("=== WHITE HOUSE v3.0.0 SCRIPT FIDELITY & ISOLATION AUDIT ===")
    print(f"1. Episodes audited          : {len(ep_files)} (Total beats: {total_beats})")
    print(f"2. Episode text nodes exact  : {total_text_nodes} (100.00% exact substring check)")
    print(f"3. GDScript strings audited  : {gd_str_count} (story_state + ui + core)")
    print(
        f"4. Memory fragments coverage : {len(unique_granted)}/{len(valid_frags)} obtainable "
        f"(single-run deterministic: {len(granted_deterministic)}/{len(valid_frags)})"
    )
    print(
        f"5. Workspace semicolon scan  : {scanned_files} files | "
        f"ASCII semicolons={semi_ascii_cnt} | Fullwidth semicolons={semi_full_cnt}"
    )
    print(f"6. Total audit errors        : {len(all_errors)}")

    if all_errors:
        for e in all_errors[:60]:
            print("  [ERROR]", e)
        return 1

    print("ALL FIDELITY, MEMORY CATALOG, UI VOCABULARY, SVG, SEMICOLON & ISOLATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
