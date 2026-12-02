import glob
import json
import os
import re
import shutil

SEMI_ASCII = chr(59)
SEMI_FULL = chr(65307)

ROOT = r"F:\苍白有瑕的囚笼\godot_v3_rpg"
GODOT_MAIN = r"F:\苍白有瑕的囚笼\godot"
NOVEL_DIR = r"F:\苍白有瑕的囚笼\原著小说与设定集\01_第一季_逃离圣心医院"


def clean_svg_text(txt: str) -> str:
    if SEMI_ASCII not in txt and SEMI_FULL not in txt:
        return txt

    def repl_style(m):
        parts = [kv.strip() for kv in m.group(1).split(SEMI_ASCII) if ":" in kv]
        attrs = []
        for item in parts:
            k, v = item.split(":", 1)
            attrs.append(f'{k.strip()}="{v.strip()}"')
        return " ".join(attrs)

    txt = re.sub(r'style="([^"]*)"', repl_style, txt)
    txt = txt.replace(SEMI_ASCII, "").replace(SEMI_FULL, "")
    return txt


def main() -> None:
    subdirs = [
        "assets/fonts",
        "assets/icons",
        "assets/pixel/characters",
        "assets/pixel/portraits",
        "assets/pixel/stages",
        "assets/pixel/ui",
        "data/episodes",
        "scenes",
        "scripts/core",
        "scripts/stage",
        "scripts/ui",
        "scripts/fx",
        "tests",
        "tools",
        "screenshots",
    ]
    for sub in subdirs:
        os.makedirs(os.path.join(ROOT, sub), exist_ok=True)

    for fn in ["clinical_regular.ttf", "clinical_bold.ttf"]:
        shutil.copy2(
            os.path.join(GODOT_MAIN, "assets/fonts", fn),
            os.path.join(ROOT, "assets/fonts", fn),
        )

    for p in glob.glob(os.path.join(GODOT_MAIN, "assets/icons/*.svg")):
        with open(p, "r", encoding="utf-8") as f:
            txt = f.read()
        cleaned = clean_svg_text(txt)
        out_p = os.path.join(ROOT, "assets/icons", os.path.basename(p))
        with open(out_p, "w", encoding="utf-8") as f:
            f.write(cleaned)

    for fn in ["app_icon.png", "app_icon.ico"]:
        src = os.path.join(GODOT_MAIN, "assets/icons", fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(ROOT, "assets/icons", fn))

    with open(os.path.join(GODOT_MAIN, "data/game_data.json"), "r", encoding="utf-8") as f:
        gd = json.load(f)

    eps = {}
    for p in sorted(glob.glob(os.path.join(NOVEL_DIR, "Episode-*.md"))):
        with open(p, "r", encoding="utf-8") as f:
            eps[os.path.basename(p)] = f.read()

    catalog = []
    for c in gd.get("cards", []):
        q = c.get("memoryQuote", "")
        if not q:
            continue
        for ep_file, txt in eps.items():
            if q in txt and SEMI_ASCII not in q and SEMI_FULL not in q:
                catalog.append(
                    {
                        "id": c["id"],
                        "name": c["name"],
                        "pack": c.get("pack", "memory"),
                        "tags": c.get("tags", []),
                        "episode_key": ep_file[:10],
                        "source_file": ep_file,
                        "memory_quote": q,
                    }
                )
                break

    out_cat = {
        "version": "3.0.0",
        "tag_labels": gd["labels"]["tags"],
        "fragments": sorted(catalog, key=lambda x: (x["episode_key"], x["id"])),
    }
    with open(os.path.join(ROOT, "data/memory_catalog.json"), "w", encoding="utf-8") as f:
        json.dump(out_cat, f, ensure_ascii=False, indent=2)

    print("Workspace initialized successfully. Exported fragments:", len(catalog))


if __name__ == "__main__":
    main()
