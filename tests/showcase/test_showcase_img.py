"""Run: env -u PYTHONPATH -u VIRTUAL_ENV uv run -q --no-project --with pillow --with pytest python -m pytest tests/showcase"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "dev"))
import showcase_img as s  # noqa: E402


def _busy() -> Image.Image:
    im = Image.new("RGB", (640, 360), (10, 10, 30))
    d = ImageDraw.Draw(im)
    for i in range(0, 640, 20):
        d.rectangle([i, 0, i + 10, 360], fill=(i % 255, (i * 3) % 255, 200))
    return im


def test_uniform_grey_is_blank():
    assert s.is_blank(Image.new("RGB", (640, 360), (49, 49, 49)))


def test_black_is_blank():
    assert s.is_blank(Image.new("RGB", (640, 360), (0, 0, 0)))


def test_real_frame_is_not_blank():
    assert not s.is_blank(_busy())


def test_stamp_changes_only_corner_and_keeps_size():
    im = _busy()
    out = s.stamp(im)
    assert out.size == im.size
    assert out.getpixel((5, 5)) == im.getpixel((5, 5))  # top-left untouched
    assert out.getpixel((630, 355)) != im.getpixel((630, 355))  # banner bottom-right


def test_gallery_replaces_block_and_keeps_rest(tmp_path):
    d = tmp_path / "docs" / "showcase"
    d.mkdir(parents=True)
    _busy().save(d / "01_main_menu.png")
    r = tmp_path / "README.md"
    r.write_text("# T\n\nintro\n\n## Play\nx\n")
    s.update_readme(r, s.gallery_block(d, tmp_path))
    s.update_readme(r, s.gallery_block(d, tmp_path))  # idempotent
    t = r.read_text()
    assert t.count(s.START) == 1 and "docs/showcase/01_main_menu.png" in t and s.NOTE in t
    assert t.index("## Screenshots") < t.index("## Play")
