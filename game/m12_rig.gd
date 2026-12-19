extends RefCounted
## Calibration is opt-in. A GUID + device name selects a device, never its old
## session index. Identical devices are intentionally not guessed after hotplug.
const AXES := ["steer", "gas", "brake", "clutch"]
const GEARS := [-1, 1, 2, 3, 4, 5]
const FILE := "user://m12-rigs.cfg"
const UNAVAILABLE := -99
var storage_path := FILE
var slot := 0
var profiles: Array = []
var registry := {} # Godot instance ID -> stable identity
var active := {}   # action -> currently unique instance
var reserved := {} # devices claimed by configured bindings, including duplicates
var gate_ready := false
var last_gate := UNAVAILABLE
var keyboard_gas := 0.0
var keyboard_brake := 0.0

static func fresh() -> Dictionary:
	return {"axes":{}, "gears":{}, "dead":0.04, "curve":1.0, "range":1.0, "mouse":false, "smooth":0.0}

func _init() -> void:
	for i in 3: profiles.append(fresh())

static func bounded(value: Variant, low: float, high: float, fallback: float) -> float:
	if not (value is float or value is int) or not is_finite(float(value)): return fallback
	return clampf(float(value), low, high)

static func axis_ok(action: String, b: Variant) -> bool:
	if not b is Dictionary or not b.get("device") is String or b.device.is_empty(): return false
	if not b.get("axis") is int or b.axis < 0 or b.axis >= JOY_AXIS_MAX: return false
	for field in ["a","b","c"]:
		if not (b.get(field) is float or b.get(field) is int) or not is_finite(float(b[field])) or absf(float(b[field]))>1.001: return false
	if action == "steer":
		return absf(b.a-b.b)>=0.12 and absf(b.c-b.b)>=0.12 and (b.a-b.b)*(b.c-b.b)<0
	return absf(b.c-b.a)>=0.24

static func gear_ok(b: Variant) -> bool:
	return b is Dictionary and b.get("device") is String and not b.device.is_empty() and b.get("button") is int and b.button>=0 and b.button<JOY_BUTTON_MAX

static func sanitize(raw: Variant) -> Dictionary:
	var out := fresh()
	if not raw is Dictionary: return out
	out.dead = bounded(raw.get("dead"),0,0.35,0.04)
	out.curve = bounded(raw.get("curve"),0.4,2.5,1)
	out.range = bounded(raw.get("range"),0.2,1,1)
	out.smooth = bounded(raw.get("smooth"),0,1.5,0)
	out.mouse = raw.get("mouse") == true
	var axes: Variant = raw.get("axes")
	if axes is Dictionary:
		for a in AXES:
			if axis_ok(a,axes.get(a)): out.axes[a] = axes[a].duplicate(true)
	var gates: Variant = raw.get("gears")
	if gates is Dictionary:
		for g in GEARS:
			var id := str(g)
			if gear_ok(gates.get(id)) and not gates[id] in out.gears.values(): out.gears[id] = gates[id].duplicate(true)
	return out

func restore(path := "") -> void:
	if path.is_empty(): path=storage_path
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK or cfg.get_value("rig","version",-1)!=1: return
	var n: Variant=cfg.get_value("rig","selected",0)
	slot = clampi(n,0,2) if n is int else 0
	for i in 3: profiles[i]=sanitize(cfg.get_value("rig",str(i),{}))
	resolve()

func save(path := "") -> Error:
	if path.is_empty(): path=storage_path
	var cfg := ConfigFile.new()
	cfg.set_value("rig","version",1)
	cfg.set_value("rig","selected",slot)
	for i in 3: cfg.set_value("rig",str(i),sanitize(profiles[i]))
	return cfg.save(path)

func current() -> Dictionary: return profiles[slot]

func use_profile(n: int) -> void:
	slot = clampi(n,0,2)
	resolve()

func discover() -> void:
	var found := {}
	for id in Input.get_connected_joypads():
		var name := Input.get_joy_name(id)
		var guid := Input.get_joy_guid(id)
		if not (guid.is_empty() and name.is_empty()): found[id] = guid+" | "+name
	set_devices(found)

func set_devices(found: Dictionary) -> void:
	registry = found.duplicate()
	resolve()

func reset_latches() -> void:
	last_gate=UNAVAILABLE
	gate_ready=false
	keyboard_gas=0
	keyboard_brake=0

func resolve() -> void:
	active.clear()
	reserved.clear()
	var profile := current()
	for group in ["axes","gears"]:
		for action in profile[group]:
			var key: String=profile[group][action].device
			var found := -1
			var count := 0
			for id in registry:
				if registry[id]==key:
					reserved[id]=true
					found=id
					count+=1
			if count==1: active[action]=found
	reset_latches()

func fallback_pad() -> int:
	for id in registry:
		if not reserved.has(id): return id
	return -1

func steering_device() -> int: return int(active.get("steer",-1))

static func axis_value(action: String, raw: float, b: Dictionary, profile: Dictionary) -> float:
	if not is_finite(raw): return 0.0
	var n: float
	if action=="steer":
		var d:float = raw-b.b
		var left:bool = d*(b.a-b.b)>0.0
		var endpoint:float = b.a if left else b.c
		n = clampf(absf(d/(endpoint-b.b))/float(profile.range),0,1)
		var amount:=pow(maxf(0.0,(n-float(profile.dead))/(1.0-float(profile.dead))),float(profile.curve))
		return amount if left else -amount # physics uses positive left
	n=clampf((raw-b.a)/(b.c-b.a),0,1)
	return clampf((n-float(profile.dead))/(1.0-float(profile.dead)),0,1)

func sample(read_axis: Callable, read_button: Callable) -> Dictionary:
	var profile := current()
	var frame := {"steer":0.0,"gas":0.0,"brake":0.0,"clutch":0.0,"gate":UNAVAILABLE}
	for action in AXES:
		if not active.has(action): continue
		var b:Dictionary=profile.axes[action]
		frame[action] = axis_value(action,float(read_axis.call(active[action],b.axis)),b,profile)
	var held := 0
	if profile.gears.is_empty(): return frame
	for key in profile.gears:
		if not active.has(key): return frame
		if read_button.call(active[key],profile.gears[key].button):
			if held!=0: return frame # neither ambiguous contacts nor disconnect mean neutral
			held=int(key)
	frame.gate=held
	return frame

func select_gate(sim, gate:int) -> void:
	if gate==UNAVAILABLE:
		gate_ready=false
		last_gate=UNAVAILABLE
		return
	if not gate_ready:
		if gate==0:
			gate_ready=true
			last_gate=0
			sim.select(0)
		return
	if gate==last_gate: return
	last_gate=gate
	sim.select(gate) # clutch, reverse speed and ratio checks remain authoritative

func smooth_keys(gas:float, brake:float, dt:float) -> Vector2:
	var sec:float=current().smooth
	keyboard_gas=gas if sec<=0.0 else move_toward(keyboard_gas,gas,dt/sec)
	keyboard_brake=brake if sec<=0.0 else move_toward(keyboard_brake,brake,dt/sec)
	return Vector2(keyboard_gas,keyboard_brake)
