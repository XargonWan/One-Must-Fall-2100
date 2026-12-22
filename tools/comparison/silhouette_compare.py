"""Silhouette overlay + IoU between an original sprite frame and a 3D render.

    python3 tools/comparison/silhouette_compare.py <sprite.png> <render.png> <out.png>

The render must use the same framing as the sprite (ortho, sprite bounds, integer
upscale). Output: red = sprite only, green = render only, yellow = both; prints IoU.
IoU is a guide only: final evaluation is human review (brief §13).
"""
import sys

from PIL import Image


def mask(img: Image.Image, size: tuple[int, int]) -> list[bool]:
    a = img.convert("RGBA").resize(size, Image.NEAREST).getchannel("A")
    return [v > 32 for v in a.getdata()]


def main(sprite_p: str, render_p: str, out_p: str, scale: int = 8) -> float:
    sprite = Image.open(sprite_p)
    size = (sprite.width * scale, sprite.height * scale)
    ms, mr = mask(sprite, size), mask(Image.open(render_p), size)
    inter = sum(a and b for a, b in zip(ms, mr))
    union = sum(a or b for a, b in zip(ms, mr))
    out = Image.new("RGB", size)
    out.putdata([(255, 220, 0) if a and b else (230, 40, 40) if a else (40, 200, 60) if b else (12, 12, 18)
                 for a, b in zip(ms, mr)])
    side = Image.new("RGB", (size[0] * 3, size[1]), (12, 12, 18))
    side.paste(sprite.convert("RGBA").resize(size, Image.NEAREST), (0, 0), sprite.convert("RGBA").resize(size, Image.NEAREST))
    r = Image.open(render_p).convert("RGBA").resize(size, Image.NEAREST)
    side.paste(r, (size[0], 0), r)
    side.paste(out, (size[0] * 2, 0))
    side.save(out_p)
    iou = inter / union if union else 0.0
    print(f"IoU {iou:.3f}")
    return iou


if __name__ == "__main__":
    main(*sys.argv[1:4])
