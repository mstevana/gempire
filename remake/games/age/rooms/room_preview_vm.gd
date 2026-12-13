class_name AgeRoomPreviewVM
extends RefCounted
## STAND-IN for the AGE event VM, for the room scene alone (viewer, screenshots, tests) until the real VM
## (the "AGE scripts" work: EventVM + ops 0x27..0x4A) drives the room. It runs a trigger's instructions from the
## level script and only acts on what the room shows: ANIM_START / ANIM_SET / ANIM_STOP / ANIM_RESUME, HOTSPOT,
## SET_CLICK_ACTION, with the control flow IF_VAR / SKIP / CALL / CALL_VAR / END. Variables are a local copy
## (globals seeded from the game state when there is one; object vars 0); everything else (messages, SAY,
## items, sounds, EXTERN, AFTER timers...) is ignored. Never used when a real VM is attached (AgeRoom.vm).

const MAX_STEPS := 2000
const MAX_DEPTH := 8

var room                     # AgeRoom
var data: AgeRoomData
var gvars := {}              # n -> value (local)
var ovars := {}              # object index -> value (local)
var _pc_index := {}
var ran: Array = []          # triggers run, in order


func _init(p_room, p_data: AgeRoomData, state = null) -> void:
	room = p_room
	data = p_data
	for i in data.code.size():
		_pc_index[int(data.code[i][0])] = i
	if state != null and state.has_method("get_var"):
		for n in range(1, 101):
			gvars[n] = int(state.get_var(n))


func get_var(x: int) -> int:
	return int(gvars.get(x, 0)) if x > 0 else int(ovars.get(-x, 0))


func run_trigger(index: int, depth := 0) -> void:
	var t := data.trigger(index)
	if t.is_empty() or depth > MAX_DEPTH:
		return
	ran.append(index)
	var i: int = _pc_index.get(int(t.offset), -1)
	var steps := 0
	while i >= 0 and i < data.code.size() and steps < MAX_STEPS:
		steps += 1
		var ins: Array = data.code[i]
		var a: Array = ins[3]
		i += 1
		match str(ins[2]):
			"END":
				return
			"IF_VAR":
				if get_var(int(a[0])) != int(a[1]):
					i += 1
			"SKIP":
				i += int(a[0])
			"ANIM_START":
				room.anim_start(int(a[0]), int(a[1]), int(a[2]))
			"ANIM_SET":
				room.anim_set(int(a[0]), int(a[1]), int(a[2]))
			"ANIM_STOP":
				room.anim_stop(int(a[0]))
			"ANIM_RESUME":
				room.anim_resume(int(a[0]))
			"HOTSPOT":
				room.set_hotspot(int(a[0]), int(a[1]) == 1)
			"SET_CLICK_ACTION":
				room.set_click_action(get_var(int(a[0])) + 50)
			"SET_GVAR":
				gvars[int(a[0])] = int(a[1])
			"SET_VAR":
				if int(a[0]) > 0:
					gvars[int(a[0])] = int(a[1])
				else:
					ovars[-int(a[0])] = int(a[1])
			"INC_VAR":
				if int(a[0]) > 0:
					gvars[int(a[0])] = get_var(int(a[0])) + 1
				else:
					ovars[-int(a[0])] = get_var(int(a[0])) + 1
			"CALL":
				call_label(int(a[0]), depth + 1)
			"CALL_VAR":
				call_label(get_var(int(a[0])) + int(a[1]), depth + 1)


## CALL: run the first label trigger with key = label.
func call_label(label: int, depth := 0) -> void:
	for t in data.triggers:
		if t.event == "label" and int(t.key) == label:
			run_trigger(int(t.index), depth)
			return
