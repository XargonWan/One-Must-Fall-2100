"""Thin wrapper kept for old command lines: same as har_chan_metric.py (HAR is the first argument, e.g. nova).

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_chan_metric.py <har> [views=0,3,5,10]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from har_chan_metric import metric  # noqa: E402

if __name__ == "__main__":
    metric(sys.argv[1], [int(v) for v in sys.argv[2].split(",")] if len(sys.argv) > 2 else [0, 3, 5, 10])
