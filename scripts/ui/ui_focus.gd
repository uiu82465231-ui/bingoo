class_name UiFocus
extends RefCounted
## Phase 4W-05D D3: keyboard focus helpers shared by every modal (Esc menu, [I] [O] [J] [H] [8] panels, dialogue, civ, Beacon).
## Godot gives Tab nothing to move from while no control owns the focus, and a HUD button keeps the focus after a mouse click (so
## Space, the dash key, then re-presses it). ForestLanding uses these helpers to (a) give the open modal its first focus,
## (b) answer the first Tab / arrow key with that focus, and (c) release the focus when the last modal closes.


## First (or last) visible, enabled, focusable control under `root`, in tree order (= the visual order of the panel).
static func first_focusable(root: Node, from_end := false) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	var found: Control = null
	var stack: Array = [root]
	var order: Array = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		order.append(n)
		var kids := n.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append(kids[i])
	for n in order:
		if n is Control and _can_focus(n as Control):
			found = n as Control
			if not from_end:
				return found
	return found


static func _can_focus(c: Control) -> bool:
	if c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree():   # FOCUS_ACCESSIBILITY controls warn on grab_focus() unless a screen reader runs
		return false
	if c is BaseButton and (c as BaseButton).disabled:
		return false
	return true


static func focus_first(root: Node, from_end := false) -> bool:
	var c := first_focusable(root, from_end)
	if c == null:
		return false
	c.grab_focus()
	return true


## Number of focusable controls under `root` (diagnostics / tests).
static func count_focusable(root: Node) -> int:
	var n := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for ch in c.get_children():
			stack.append(ch)
		if c is Control and _can_focus(c as Control):
			n += 1
	return n
