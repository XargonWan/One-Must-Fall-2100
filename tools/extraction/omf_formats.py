"""Readers for original OMF:2097 data files (AF, BK, sprites).

Logical Python port of OpenOMF's parsers (src/formats/*.c, MIT,
Copyright (C) 2097 Tuomas Virtanen, Andrew Thompson, Hunter and others).
Original game data is never committed; read it from reference/omf2097-data/.
"""
from __future__ import annotations

import struct
from dataclasses import dataclass, field

MAX_AF_MOVES = 70
MAX_BK_ANIMS = 50
REMAP_COUNT = 19


class Reader:
    def __init__(self, data: bytes) -> None:
        self.d = data
        self.p = 0

    def take(self, n: int) -> bytes:
        if self.p + n > len(self.d):
            raise EOFError(f"read {n} at {self.p} past {len(self.d)}")
        b = self.d[self.p:self.p + n]
        self.p += n
        return b

    def u8(self) -> int: return self.take(1)[0]
    def u16(self) -> int: return struct.unpack("<H", self.take(2))[0]
    def i16(self) -> int: return struct.unpack("<h", self.take(2))[0]
    def u32(self) -> int: return struct.unpack("<I", self.take(4))[0]
    def eof(self) -> bool: return self.p >= len(self.d)

    def terminated_str(self) -> str:
        n = self.u16()
        return self.take(n + 1)[:n].decode("latin-1")

    def padded_str(self) -> str:
        n = self.u16()
        return self.take(n).decode("latin-1")


@dataclass
class Sprite:
    x: int
    y: int
    w: int
    h: int
    index: int
    missing: int
    data: bytes | None


@dataclass
class Coord:
    x: int
    y: int
    null: int
    frame_id: int


@dataclass
class Animation:
    start_x: int
    start_y: int
    coords: list[Coord]
    anim_string: str
    extra_strings: list[str]
    sprites: list[Sprite]


@dataclass
class BKAnim:
    chain_hit: int
    chain_no_hit: int
    repeat: int
    probability: int
    hazard_damage: int
    footer: str
    animation: Animation


@dataclass
class BK:
    file_id: int
    width: int
    height: int
    anims: dict[int, BKAnim]
    background: bytes
    palettes: list[list[tuple[int, int, int]]]
    sound_table: bytes = field(default=b"")


def read_sprite(r: Reader) -> Sprite:
    ln = r.u16()
    x, y = r.i16(), r.i16()
    w, h = r.u16(), r.u16()
    index, missing = r.u8(), r.u8()
    data = r.take(ln) if missing == 0 and ln else None
    return Sprite(x, y, w, h, index, missing, data)


def read_animation(r: Reader) -> Animation:
    sx, sy = r.i16(), r.i16()
    r.u32()
    ncoord = r.u16()
    nspr = r.u8()
    coords = []
    for _ in range(ncoord):
        t = r.u32()
        a, b = t & 0xFFFF, t >> 16
        coords.append(Coord(((a & 0x3FF) ^ 0x200) - 0x200, ((b & 0x3FF) ^ 0x200) - 0x200, a >> 10, b >> 10))
    s = r.terminated_str()
    extras = [r.terminated_str() for _ in range(r.u8())]
    sprites = [read_sprite(r) for _ in range(nspr)]
    return Animation(sx, sy, coords, s, extras, sprites)


def read_palette(r: Reader) -> list[tuple[int, int, int]]:
    raw = r.take(768)
    # COLOR_6TO8: (c << 2) | (c >> 4)
    c = [((v & 0x3F) << 2) | ((v & 0x3F) >> 4) for v in raw]
    return [(c[i], c[i + 1], c[i + 2]) for i in range(0, 768, 3)]


def read_bk(data: bytes) -> BK:
    r = Reader(data)
    file_id = r.u32()
    r.u8()
    w, h = r.u16(), r.u16()
    anims: dict[int, BKAnim] = {}
    while True:
        r.take(4)
        no = r.u8()
        if no >= MAX_BK_ANIMS:
            break
        r.u8()
        ch, cn, rep = r.u8(), r.u8(), r.u8()
        prob = r.u16()
        hz = r.u8()
        foot = r.padded_str()
        anims[no] = BKAnim(ch, cn, rep, prob, hz, foot, read_animation(r))
    bg = r.take(w * h)
    pals = []
    for _ in range(r.u8()):
        pals.append(read_palette(r))
        r.take(256 * REMAP_COUNT)
    return BK(file_id, w, h, anims, bg, pals, r.take(30))


def read_af(data: bytes) -> dict:
    """Fighter file: header + moves {no: {animation, move fields}} (src/formats/af.c, move.c)."""
    r = Reader(data)
    h = {"fighter_id": r.u16(), "exec_window": r.u16(), "endurance": r.u32(), "jump_frame_limit": r.u8(),
         "health": r.u16(), "forward_speed": r.u32(), "reverse_speed": r.u32(), "jump_speed": r.u32(),
         "fall_speed": r.u32(), "version": r.u8(), "ai_projectile_y_threshold": r.u8()}
    moves: dict[int, dict] = {}
    while not r.eof():
        no = r.u8()
        if no >= MAX_AF_MOVES:
            break
        anim = read_animation(r)
        m = {"ai_flags": r.u16(), "pos_constraint": r.u16(), "unknown": list(r.take(8))}
        for k in ("play_if_hit", "category", "block_damage", "block_stun", "successor_id", "damage_amount",
                  "throw_duration", "extra_string_selector", "points"):
            m[k] = r.u8()
        m["move_string"] = r.take(21).split(b"\0")[0].decode("latin-1")
        m["footer"] = r.padded_str()
        m["animation"] = anim
        moves[no] = m
    h["moves"] = moves
    return h


def decode_sprite(s: Sprite, palette: list[tuple[int, int, int]]) -> bytes:
    """RGBA bytes of a sprite (transparent where not drawn)."""
    out = bytearray(s.w * s.h * 4)
    d = s.data or b""
    i = x = y = 0
    while i + 1 < len(d):
        c = d[i] | (d[i + 1] << 8)
        op, val = c % 4, c // 4
        i += 2
        if op == 0:
            x = val
        elif op == 2:
            y = val
        elif op == 1:
            for _ in range(val):
                p = (y * s.w + x) * 4
                if 0 <= p < len(out):
                    out[p:p + 4] = bytes((*palette[d[i]], 255))
                i += 1
                x += 1
            x = 0
        else:
            break
    return bytes(out)
