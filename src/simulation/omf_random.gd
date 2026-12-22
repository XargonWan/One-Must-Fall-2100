## OpenOMF-compatible LCG (src/utils/random.c):
##   seed = seed * 1664525 + 1013904223 (uint32), result = new seed.
class_name OmfRandom
extends RefCounted

var seed: int = 1


func _init(initial_seed: int = 1) -> void:
	seed = initial_seed & 0xFFFFFFFF


func next_u32() -> int:
	seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF
	return seed


## [0, upper_bound) like random_int().
func next_int(upper_bound: int) -> int:
	return next_u32() % upper_bound


func serialize() -> Dictionary:
	return {"seed": seed}


func deserialize(d: Dictionary) -> void:
	seed = int(d["seed"]) & 0xFFFFFFFF
