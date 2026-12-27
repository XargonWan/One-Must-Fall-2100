"""Run: env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow --with numpy --with pytest python -m pytest tests/showcase"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "comparison"))
import hangar_overlay as h  # noqa: E402


def _rect(shape, x0, y0, x1, y1):
    m = np.zeros(shape, dtype=bool)
    m[y0:y1, x0:x1] = True
    return m


def test_iou_identical_and_disjoint():
    a = _rect((40, 40), 5, 5, 15, 15)
    assert h.iou(a, a) == 1.0
    assert h.iou(a, _rect((40, 40), 20, 20, 30, 30)) == 0.0
    assert h.iou(np.zeros((4, 4), bool), np.zeros((4, 4), bool)) == 1.0


def test_diff_stats_partial_overlap():
    a = _rect((20, 20), 0, 0, 10, 10)  # 100 px
    b = _rect((20, 20), 5, 0, 15, 10)  # 100 px, overlap 50
    s = h.diff_stats(a, b)
    assert abs(s["iou"] - 50 / 150) < 1e-9
    assert abs(s["sprite_only_pct"] - 100 * 50 / 150) < 1e-9
    assert abs(s["model_only_pct"] - 100 * 50 / 150) < 1e-9


def _figure(head_top):
    """Synthetic 'robot': head column, torso, legs; native scale 1 (S ignored via scale=1)."""
    m = np.zeros((100, 60), bool)
    m[head_top:20, 25:35] = True   # head
    m[20:55, 20:40] = True         # torso
    m[55:100, 22:38] = True        # legs
    return m


def test_regions_find_a_short_head():
    sprite, model = _figure(0), _figure(6)  # model head 6 px shorter
    rep = h.region_report(sprite, model, scale=1)
    assert rep["head"]["delta"]["top"] == 6.0
    assert rep["head"]["delta"]["height"] == -6.0
    assert rep["head"]["mismatch_bbox"] is not None
    worst = h.worst_regions(rep, 1)[0]
    assert worst["region"] == "head"
    assert rep["feet"]["sprite_only_px"] == 0 and rep["feet"]["model_only_px"] == 0


def test_regions_cover_each_pixel_at_most_once():
    reg = h.split_regions(_figure(0))
    stack = sum(m.astype(int) for m in reg.values())
    assert stack.max() <= 1


def test_channel_mismatch_only_counts_overlap():
    sp = np.zeros((4, 4), np.uint8)
    md = np.zeros((4, 4), np.uint8)
    md[0, :2] = 1
    both = np.ones((4, 4), bool)
    both[3, :] = False
    r = h.channel_mismatch(sp, md, both)
    assert abs(r["pct"] - 100 * 2 / 12) < 1e-9
    assert h.channel_mismatch(np.full((2, 2), 255, np.uint8), md[:2, :2], np.ones((2, 2), bool))["pct"] == 0.0


def test_ch_codes_classifies_unlit_channel_render():
    rgb = np.array([[[200, 10, 10], [10, 200, 10], [10, 10, 200], [120, 120, 120]]], np.uint8)
    a = np.array([[255, 255, 255, 0]], np.uint8)
    assert list(h.ch_codes(rgb, a)[0]) == [0, 1, 2, 255]


def test_calibrated_is_default_and_rect_is_one_to_one():
    import inspect
    assert inspect.signature(h.run_har).parameters["scale"].default == "calibrated"
    assert inspect.signature(h.eval_tt).parameters["scale"].default == "calibrated"
    # texture side = viewport ortho size (world units) / hull_s (world units per sprite px): 1 sprite px per px
    tdr = (10.0, 20.0, 300.0, 300.0)
    x, y, w, hh = h.calibrated_rect(tdr, tt_ext=6.0, hull_s=0.05)
    assert abs(w - 120.0) < 1e-9 and w == hh
    assert abs((x + w / 2) - 160.0) < 1e-9 and abs((y + hh / 2) - 170.0) < 1e-9  # same centre as the game rect


def test_game_scale_ratio_flags_a_shrunk_hangar_model():
    meta = {"tdr": [0, 0, 270.0, 270.0], "tt_ext": 6.0}  # game px/unit 45 vs calibrated 1/0.05 = 20 -> ratio 0.9 with s=0.02
    r = h.game_scale_ratio(meta, 0.02, {"rep_k": 2.0}, {"rep_k": 3.0})
    assert abs(r["hangar"] - 0.9) < 1e-9 and abs(r["repair"] - 1.5) < 1e-9
