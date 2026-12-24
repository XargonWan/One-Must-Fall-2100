## Access to the Settings autoload from class_name scripts, which may be compiled in `-s`
## test runs where autoload identifiers are unknown. Returns null outside the game tree.
class_name SettingsRef
extends RefCounted


static func node() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Settings") if tree != null else null
