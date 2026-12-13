class_name ModalFreeze
extends RefCounted
## Phase 4Y (Issue M): one rule for every creature/enemy ticker. While the explorer has any
## blocking modal open ([I], [O], [H], dialogue, civ, Beacon, Esc menu, Star Map) creatures
## hold their position, state and timers (no delta is spent), so closing the panel resumes
## them exactly where they stood. The decision is `ForestLanding.combat_paused()`; scenes
## without that method (the 1A greybox) never freeze.

static func frozen(node: Node) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	var tree := node.get_tree()
	var sc: Node = tree.current_scene
	if sc != null and sc.has_method("combat_paused"):
		return frozen_host(sc)
	# Hosted scene (tests, embeds): the first root child that owns the policy.
	for child in tree.root.get_children():
		if child.has_method("combat_paused"):
			return frozen_host(child)
	return false


static func frozen_host(host: Object) -> bool:
	return host != null and host.has_method("combat_paused") and bool(host.call("combat_paused"))
