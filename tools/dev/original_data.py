#!/usr/bin/env python3
"""Original OMF 2097 data set used by the bundled (rolling) builds.

  original_data.py stage <dir>            copy the minimal set from this checkout's assets/ into <dir>
  original_data.py manifest <dir>         (re)write tools/dev/original_data_manifest.json from <dir>
  original_data.py verify <dir>           check <dir> against the manifest (names + sha256, no extras missing)
  original_data.py install <dir>          verify, then copy <dir>/assets into ./assets (CI)

Only names, sizes and hashes go into the manifest; the files themselves never enter this repo.
"""
import hashlib, json, shutil, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = Path(__file__).with_name("original_data_manifest.json")
# repo-relative roots of the set (all git-ignored here); skip Godot .import files and dev-only items
SOURCES = [
    ("assets/original/unlicensed", None),
    ("assets/audio/unlicensed/original", {".ogg"}),
    ("assets/ui/unlicensed/fonts", {".png"}),
    ("assets/ui/unlicensed/main", {".png", ".json"}),  # main/frames is not shipped (export exclude)
]


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def stage_files():
    out = []
    for rel, exts in SOURCES:
        base = ROOT / rel
        for p in sorted(base.iterdir()):
            if p.is_file() and p.suffix != ".import" and (exts is None or p.suffix in exts):
                out.append(p.relative_to(ROOT).as_posix())
    return out


def scan(d: Path):
    return {p.relative_to(d).as_posix(): p for p in sorted(d.rglob("*"))
            if p.is_file() and ".git/" not in p.as_posix() + "/" and p.relative_to(d).parts[0] == "assets"}


def main():
    cmd, d = sys.argv[1], Path(sys.argv[2]).resolve()
    if cmd == "stage":
        for rel in stage_files():
            (d / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / rel, d / rel)
        print(f"staged {len(stage_files())} files")
    elif cmd == "manifest":
        files = {k: {"sha256": sha(p), "size": p.stat().st_size} for k, p in scan(d).items()}
        MANIFEST.write_text(json.dumps({"files": files}, indent=1, sort_keys=True) + "\n")
        print(f"manifest: {len(files)} files, {sum(v['size'] for v in files.values())} bytes")
    elif cmd in ("verify", "install"):
        want = json.loads(MANIFEST.read_text())["files"]
        have = scan(d)
        bad = [k for k in want if k not in have or sha(have[k]) != want[k]["sha256"]]
        extra = [k for k in have if k not in want]
        if bad or extra:
            print("MISMATCH missing/changed:", bad, "unexpected:", extra)
            sys.exit(1)
        print(f"verified {len(want)} files")
        if cmd == "install":
            for k, p in have.items():
                (ROOT / k).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(p, ROOT / k)
            print("installed into assets/")


main()
