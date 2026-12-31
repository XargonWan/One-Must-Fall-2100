# BK sprite dump

`tools/dev/bk_dump_frames.py END.BK [END1.BK ...] [--out DIR] [--pal N]` writes every sprite of an original
OMF 2097 .BK (read via `tools/extraction/omf_formats.py`) to `<out>/<BK>/a<anim>_<frame>.png` plus `background.png`.
Palette 0 by default, colour index 0 transparent. Default out: `reference/local/ending` (git-ignored; original data is never committed).
Needs pillow: `env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow python tools/dev/bk_dump_frames.py END1.BK`.
