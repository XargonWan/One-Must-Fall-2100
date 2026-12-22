"""Append HAR-specific joints/parts/extra bones to tools/blender/hars/<har>.json (stdlib).

    python3 tools/blender/add_parts.py <har> '<json {"joints":{...},"extra_bones":{...},"parts":[...],"set":{part:{...}}}>'
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import har_model as hm  # noqa: E402
import tune_har  # noqa: E402

har, add = sys.argv[1], json.loads(sys.argv[2])
p = hm.ROOT / f"tools/blender/hars/{har}.json"
raw = json.loads(p.read_text())
raw["joints"].update(add.get("joints", {}))
raw.setdefault("extra_bones", {}).update(add.get("extra_bones", {}))
names = {q["name"]: q for q in raw["parts"]}
for q in add.get("parts", []):
    if q["name"] in names:
        names[q["name"]].clear()
        names[q["name"]].update(q)
    else:
        raw["parts"].append(q)
for n, upd in add.get("set", {}).items():
    names[n].update(upd)
for n in add.get("remove", []):
    raw["parts"] = [q for q in raw["parts"] if q["name"] != n]
p.write_text(tune_har.dump(raw))
