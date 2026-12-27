"""Nova kick reach check: rightmost/leftmost mask column (sprite px) of sprite vs model render for the given frames.

    uv run -q --no-project --with numpy --with pillow python tools/comparison/nova_reach.py <render_dir> m:f,m:f
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

rd = Path(sys.argv[1])
for p in sys.argv[2].split(","):
    m, f = (int(v) for v in p.split(":"))
    sp = Image.open(f"reference/local/hars/10/channels/m{m:02d}_f{f:02d}.png").convert("RGBA")
    w, h = sp.size
    A = np.asarray(sp)[:, :, 3] > 40
    B = np.asarray(Image.open(rd / f"p3d_m{m}_f{f}.png").convert("RGBA").resize((w, h), Image.BOX))[:, :, 3] > 127
    ca, cb = np.where(A.any(0))[0], np.where(B.any(0))[0]
    print(f"m{m}f{f}: sprite cols {ca.min()}-{ca.max()} model cols {cb.min()}-{cb.max()}  (frame w {w}) area {A.sum()} / {B.sum()}")
