extends RefCounted
## Pure strip-fold rules for Foldmark (M0/M1).
## A state is an Array of cells; each cell is an Array of panel ids from bottom to top.


static func start_state(n: int) -> Array:
	var s: Array = []
	for i in range(n):
		s.append([i])
	return s


static func copy_state(state: Array) -> Array:
	var out: Array = []
	for cell in state:
		out.append((cell as Array).duplicate())
	return out


static func fold(state: Array, side: String, k: int) -> Array:
	var n: int = state.size()
	if k < 1 or k >= n:
		return []
	var left: int = k
	var right: int = n - k
	var out: Array = []
	if side == "L":
		if left > right:
			return []
		for j in range(right):
			var stack: Array = (state[k + j] as Array).duplicate()
			if j < left:
				var folded: Array = (state[k - 1 - j] as Array).duplicate()
				folded.reverse()
				stack.append_array(folded)
			out.append(stack)
		return out
	if side == "R":
		if right > left:
			return []
		for i in range(left):
			var stack2: Array = (state[i] as Array).duplicate()
			if i >= left - right:
				var src_idx: int = 2 * k - 1 - i
				var folded2: Array = (state[src_idx] as Array).duplicate()
				folded2.reverse()
				stack2.append_array(folded2)
			out.append(stack2)
		return out
	return []


static func legal_moves(state: Array) -> Array:
	var n: int = state.size()
	var out: Array = []
	for k in range(1, n):
		var left: int = k
		var right: int = n - k
		if left <= right:
			out.append(["L", k])
		if right <= left:
			out.append(["R", k])
	return out


static func legal_sides_at(state: Array, k: int) -> Array:
	var out: Array = []
	for m in legal_moves(state):
		if int(m[1]) == k:
			out.append(String(m[0]))
	return out


static func holes_in_cell(cell: Array, holes: Array) -> int:
	var count := 0
	for p in cell:
		if holes.has(p):
			count += 1
	return count


static func cells_with_holes(state: Array, holes: Array) -> int:
	var count := 0
	for cell in state:
		var has_hole := false
		for p in cell:
			if holes.has(p):
				has_hole = true
				break
		if has_hole:
			count += 1
	return count


static func solved(state: Array, holes: Array) -> bool:
	return cells_with_holes(state, holes) == 1


static func apply_moves(state: Array, moves: Array) -> Array:
	var cur: Array = copy_state(state)
	for m in moves:
		var nxt: Array = fold(cur, String(m[0]), int(m[1]))
		if nxt.is_empty():
			return []
		cur = nxt
	return cur


static func render(state: Array, holes: Array) -> String:
	var parts: Array = []
	for cell in state:
		var s := ""
		for p in cell:
			if holes.has(p):
				s += str(p) + "*"
			else:
				s += str(p)
			s += " "
		parts.append("(" + s.strip_edges() + ")")
	return " | ".join(parts)