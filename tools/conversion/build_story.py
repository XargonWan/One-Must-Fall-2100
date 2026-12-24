#!/usr/bin/env python3
"""Build a story slideshow from the owner's ODT storyboard + scene images.

  env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow \
      python tools/conversion/build_story.py [story_id]

Reads art_source/story/OMF2100_Historical_Prologue.odt (story_id 'prologue'):
  heading level 1 "Chapter X"       -> chapter label
  heading level 2 "NN. Title"       -> scene NN
  paragraph "Textbox NN | text"     -> one page (text kept exactly as written)
Other paragraphs (asset names, Italian illustration notes) are ignored, and the
"Note di ..." section at the end stops the parse.

Scene image: art_source/story/<N>.png (or NN.png, or the 'Asset:' file name) ->
assets/ui/story/<story_id>_NN.webp (<=1920 wide). Scenes without an image yet get
"" in the JSON; the player then keeps the previous image (or a dark holo backdrop).
Writes data/story/<story_id>.json.
"""
import json
import re
import sys
import zipfile
from html import unescape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art_source/story"
SOURCES = {"prologue": "OMF2100_Historical_Prologue.odt"}
MAX_W = 1920


def paragraphs(odt: Path):
    xml = zipfile.ZipFile(odt).read("content.xml").decode("utf-8")
    body = xml[xml.find("<office:text"):]
    for m in re.finditer(r"<text:(h|p)([^>]*)>(.*?)</text:\1>", body, re.S):
        inner = m.group(3)
        inner = re.sub(r'<text:s(?: text:c="(\d+)")?/>', lambda s: " " * int(s.group(1) or 1), inner)
        inner = re.sub(r"<text:(tab|line-break)/>", " ", inner)
        text = unescape(re.sub(r"<[^>]+>", "", inner)).strip()
        lvl = re.search(r'text:outline-level="(\d+)"', m.group(2))
        yield (int(lvl.group(1)) if m.group(1) == "h" and lvl else 0), text


def parse(odt: Path):
    scenes, chapter, title = [], "", ""
    for lvl, text in paragraphs(odt):
        if lvl == 1:
            if text.lower().startswith("note"):
                break
            if text.lower().startswith("chapter"):
                chapter = text
            else:
                title = text
        elif lvl == 2:
            if text.lower().startswith("note"):
                break
            m = re.match(r"(\d+)\.\s*(.*)", text)
            scenes.append({"num": int(m.group(1)) if m else len(scenes) + 1,
                           "title": m.group(2) if m else text, "chapter": chapter,
                           "asset": "", "texts": []})
        elif scenes:
            if text.startswith("Asset:"):
                scenes[-1]["asset"] = text.split(":", 1)[1].strip()
            m = re.match(r"Textbox\s*\d+\s*\|\s*(.*)", text, re.S)
            if m:
                scenes[-1]["texts"].append(m.group(1).strip())
    return title, scenes


def find_image(scene):
    n = scene["num"]
    for name in (f"{n}.png", f"{n:02d}.png", f"{n}.jpg", f"{n:02d}.jpg", f"{n}.webp", scene["asset"]):
        if name and (SRC / name).is_file():
            return SRC / name
    return None


def main():
    story_id = sys.argv[1] if len(sys.argv) > 1 else "prologue"
    from PIL import Image
    title, scenes = parse(SRC / SOURCES.get(story_id, story_id + ".odt"))
    out_img = ROOT / "assets/ui/story"
    out_img.mkdir(parents=True, exist_ok=True)
    pages = []
    for sc in scenes:
        img = ""
        src = find_image(sc)
        if src:
            dst = out_img / f"{story_id}_{sc['num']:02d}.webp"
            im = Image.open(src).convert("RGB")
            if im.width > MAX_W:
                im = im.resize((MAX_W, round(im.height * MAX_W / im.width)), Image.LANCZOS)
            im.save(dst, "WEBP", quality=82, method=6)
            # Import as LOSSY: lossless .ctex of full-screen art bloats the AppImage (~1 MB per image).
            imp = dst.with_name(dst.name + ".import")
            if imp.exists():
                imp.write_text(imp.read_text().replace("compress/mode=0", "compress/mode=1").replace("compress/lossy_quality=0.7", "compress/lossy_quality=0.85"))
            else:
                imp.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                               'compress/mode=1\ncompress/lossy_quality=0.85\nmipmaps/generate=false\n')
            img = "res://" + dst.relative_to(ROOT).as_posix()
            print(f"scene {sc['num']:02d}: {src.name} -> {dst.name} {dst.stat().st_size // 1024} KB")
        for i, t in enumerate(sc["texts"]):
            pages.append({"scene": sc["num"], "chapter": sc["chapter"], "title": sc["title"],
                          "image": img, "text": t})
    # Owner: images follow the TEXT, not the ODT scene numbers. art_source/story/images.json maps
    # image number -> first page (1-based) it appears on; it stays until the next mapped image.
    mp = ROOT / "art_source/story/images.json"
    if mp.exists():
        starts = sorted((int(v), int(k)) for k, v in json.loads(mp.read_text()).items() if not k.startswith("_"))
        for i, pg in enumerate(pages):
            cur = [n for first, n in starts if first <= i + 1]
            f = out_img / f"{story_id}_{cur[-1]:02d}.webp" if cur else None
            pg["image"] = "res://" + f.relative_to(ROOT).as_posix() if f and f.exists() else pg["image"]
    out = ROOT / f"data/story/{story_id}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"id": story_id, "title": title, "pages": pages},
                              ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"{out.relative_to(ROOT)}: {len(scenes)} scenes, {len(pages)} pages")


if __name__ == "__main__":
    main()
