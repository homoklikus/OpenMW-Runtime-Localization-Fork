class_name MWPerfProbe
extends Node
## Diagnostic subtree profiler for --perf=1 (measurement only, never active in normal play).
## Probe nodes are inserted before selected children in tree order. Godot processes nodes of equal
## process_priority in tree order, so the time between two consecutive probes is the time spent in
## _process / internal process (scripts, animation mixers, particles...) of the subtree between them.
## A first probe (lowest priority) and a last probe (highest priority) bound the whole node pass;
## process time outside that span is spent in deferred calls and notifications.

const MIN_PROCESSING := 1        # a subtree is probed if it has at least this many processing nodes
const MAX_DEPTH := 8
const SPLIT_ABOVE := 1           # a child whose subtree has more processing nodes is split further

var label := ""
var shared: Dictionary = {}      # {"t": last tick, "label": current slot label, "acc": {label: usec}}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if label == "#begin":
		if shared.has("post") and shared.has("phase"):
			var ph: Dictionary = shared.phase
			ph.between = int(ph.get("between", 0)) + now - int(shared.post)
		shared.frame_begin = now
	elif not String(shared.get("label", "")).is_empty():
		var acc: Dictionary = shared.acc
		var l: String = shared.label
		acc[l] = int(acc.get(l, 0)) + now - int(shared.t)
	if label == "#end":
		shared.frame_end = now
		shared.span = int(shared.get("span", 0)) + now - int(shared.get("frame_begin", now))
		shared.label = ""
	else:
		shared.label = "other" if label == "#begin" else label
	shared.t = now

## Number of nodes in the subtree (inclusive) that take part in the idle process pass.
static func processing_count(n: Node) -> int:
	var c := 1 if (n.is_processing() or n.is_processing_internal()) else 0
	for ch in n.get_children():
		c += processing_count(ch)
	return c

## Removes all probes and inserts fresh ones (called at every report; new cells move the tree).
static func install(root: Node, shared: Dictionary) -> void:
	remove_all(root)
	shared.acc = {}
	shared.label = ""
	shared.span = 0
	var script: Script = load("res://scripts/mw/mw_perf_probe.gd")
	var b: Node = script.new()
	b.label = "#begin"
	b.shared = shared
	b.name = "PerfProbeBegin"
	b.process_priority = -2147483647
	root.add_child(b)
	var e: Node = script.new()
	e.label = "#end"
	e.shared = shared
	e.name = "PerfProbeEnd"
	e.process_priority = 2147483647
	root.add_child(e)
	_split(root, "", 0, script, shared)

static func _split(parent: Node, prefix: String, depth: int, script: Script, shared: Dictionary) -> void:
	var kids := parent.get_children()
	var groups := {}                  # nodes of the same kind with few processing nodes are pooled by class
	for ch in kids:
		if ch.has_meta("mw_perf_probe"):
			continue
		var pc := processing_count(ch)
		if pc < MIN_PROCESSING:
			continue
		var nm := _name_of(ch)
		var lbl := prefix + nm + "(" + str(pc) + ")"
		var p: Node = script.new()
		p.set_meta("mw_perf_probe", true)
		p.label = lbl
		p.shared = shared
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.add_child(p)
		parent.move_child(p, ch.get_index())
		if pc > SPLIT_ABOVE and depth < MAX_DEPTH:
			if ch.is_processing() or ch.is_processing_internal():
				# the node itself runs before its children: give it its own slot
				p.label = prefix + nm + ".self"
				_split(ch, prefix + nm + "/", depth + 1, script, shared)
			else:
				p.label = prefix + nm + "/-"
				_split(ch, prefix + nm + "/", depth + 1, script, shared)
	var tail: Node = script.new()            # children added later end up here, not in the last sibling
	tail.set_meta("mw_perf_probe", true)
	tail.label = prefix + "+tail"
	tail.shared = shared
	parent.add_child(tail)

static func _name_of(n: Node) -> String:
	var s: Script = n.get_script()
	if s != null and not s.resource_path.is_empty():
		return String(n.name) + ":" + s.resource_path.get_file().get_basename()
	return String(n.name) + ":" + n.get_class()

static func remove_all(root: Node) -> void:
	var stack: Array[Node] = [root]
	var found: Array[Node] = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			if ch.has_meta("mw_perf_probe") or String(ch.name).begins_with("PerfProbe"):
				found.append(ch)
			else:
				stack.append(ch)
	for f in found:
		f.get_parent().remove_child(f)
		f.free()
