"""Unit test of the connectivity audit primitives (synthetic geometry, no Godot): run with
env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with numpy --with scipy --with pillow python tests/tools/test_har_connectivity.py
"""
import sys
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "comparison"))
import har_connectivity as hc  # noqa: E402

CUBE_T = np.array([[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1], [3, 2, 6], [3, 6, 7], [0, 3, 7], [0, 7, 4], [1, 5, 6], [1, 6, 2]])


def cube(x0: float, size: float = 1.0) -> np.ndarray:
    v = np.array([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]], float) * size
    return v + np.array([x0, 0, 0])


def isl(pos: np.ndarray) -> hc.Island:
    return hc.Island("c", 0, np.arange(len(pos)), CUBE_T, "b")


def pts(x0: float, size: float = 1.0) -> np.ndarray:
    p = cube(x0, size)
    i = isl(p)
    return hc.points(p, i, hc.sample_plan(p, i, 0.05))


class ConnectivityTest(unittest.TestCase):
    def test_gap_between_cubes(self) -> None:
        self.assertAlmostEqual(hc.min_dist(pts(0.0), pts(1.2)), 0.2, places=2)

    def test_touching_is_zero(self) -> None:
        self.assertLess(hc.min_dist(pts(0.0), pts(1.0)), 0.01)

    def test_penetration_depth(self) -> None:
        a, b = cube(0.0), cube(0.7)
        pen = hc.penetration(pts(0.0), pts(0.7), b[CUBE_T])
        self.assertAlmostEqual(pen, 0.3, delta=0.06)  # deepest A sample inside B: 0.3 from B's near face
        self.assertEqual(hc.penetration(pts(0.0), pts(2.0), cube(2.0)[CUBE_T]), 0.0)

    def test_islands_split_and_weld(self) -> None:
        # two cubes with duplicated (unwelded) vertices -> two islands, owner bone from skin weights
        glb = {"joint_names": ["root", "arm"], "meshes": [{"name": "m", "pos": np.r_[cube(0), cube(3)],
               "idx": np.r_[CUBE_T, CUBE_T + 8], "joints": np.tile([[0, 0, 0, 0]], (16, 1)) + np.r_[np.zeros(8), np.ones(8)][:, None].astype(int),
               "weights": np.tile([[1.0, 0, 0, 0]], (16, 1))}]}
        islands, *_ = hc.build_islands(glb)
        self.assertEqual(sorted(i.bone for i in islands), ["arm", "root"])

    def test_skin_identity_and_translate(self) -> None:
        rest = np.array([[1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]], float)
        glob = rest.copy(); glob[0, 9] = 2.0
        M, alive = hc.skin_matrices(rest, glob)
        out = hc.skinned(np.array([[1.0, 1, 1]]), np.zeros((1, 4), int), np.array([[1.0, 0, 0, 0]]), M)
        self.assertTrue(np.allclose(out, [[3, 1, 1]]))
        self.assertTrue(alive[0])
        glob[0, :9] *= 1e-4
        self.assertFalse(hc.skin_matrices(rest, glob)[1][0])


if __name__ == "__main__":
    unittest.main()
