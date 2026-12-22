## Fixed-point arithmetic matching OpenOMF's `fixedpt` (src/utils/fixedpt.h):
## 32-bit signed, 24 whole bits + 8 fractional bits (e.g. 0x800 == 8.0).
## Values are plain GDScript ints so simulation stays integer-only and deterministic.
class_name Fixedpt
extends RefCounted

const FBITS: int = 8
const ONE: int = 1 << FBITS
const MIN: int = -2147483648
const MAX: int = 2147483647


## Wraps an int to signed 32 bit, as C does for fixedpt.
static func wrap32(v: int) -> int:
	v &= 0xFFFFFFFF
	return v - 0x100000000 if v >= 0x80000000 else v


static func from_int(v: int) -> int:
	return wrap32(v << FBITS)


static func to_int(v: int) -> int:
	# fixedptc: fixedpt_toint(F) = F / FIXEDPT_ONE, C division truncates toward zero.
	var q: int = absi(v) >> FBITS
	return -q if v < 0 else q


static func mul(a: int, b: int) -> int:
	return wrap32((a * b) >> FBITS)


static func div(a: int, b: int) -> int:
	# fixedpt_xdiv: (a << FBITS) / b with C truncation toward zero.
	var n: int = a << FBITS
	var q: int = absi(n) / absi(b)
	return wrap32(-q if (n < 0) != (b < 0) else q)


static func to_float(v: int) -> float:
	return float(v) / float(ONE)


## fixedpt_sqrt (vendored fixedptc.h, Newton iterations); -1 on negative input.
static func sqrt_fp(a: int) -> int:
	var invert: bool = false
	var iters: int = FBITS
	if a < 0:
		return -1
	if a == 0 or a == ONE:
		return a
	if a < ONE and a > 6:
		invert = true
		a = div(ONE, a)
	if a > ONE:
		var s: int = a
		iters = 0
		while s > 0:
			s >>= 2
			iters += 1
	var l: int = (a >> 1) + 1
	for i: int in iters:
		l = (l + div(a, l)) >> 1
	if invert:
		return div(ONE, l)
	return l
