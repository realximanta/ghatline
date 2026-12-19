extends RefCounted
## Session-only directional wheel feedback, not gamepad motor vibration.
## Requires the selected wheel's real USB IDs and a unique matching Windows motor.
const LIMIT := 0.18
const PERIOD := 0.05
var status := "Wheel feedback off"
var active := false
var _ready := false
var _device := -1
var _gain := 0.0
var _timer := 0.0
var _phase := 0.0
var _last_force := 0.0
var _opened_ms := 0
var _process := {}

static func force_target(steer: float, speed: float, grip: float, roughness: float, phase: float, gain: float) -> float:
	for v: float in [steer, speed, grip, roughness, phase, gain]:
		if not is_finite(v):
			return 0.0
	var motion := smoothstep(0.5, 12.0, absf(speed))
	var grip01 := clampf(grip, 0.0, 1.0)
	var scrub := -clampf(steer, -1.0, 1.0) * grip01
	var surface := sin(phase) * clampf(roughness, 0.0, 1.0) * 0.10
	return clampf(scrub + surface, -1.0, 1.0) * motion * LIMIT * clampf(gain, 0.0, 1.0)

func arm(device_id: int, gain: float = 0.25) -> bool:
	stop()
	if OS.get_name() != "Windows":
		status = "Directional feedback needs Windows"
		return false
	if not Input.get_connected_joypads().has(device_id) or not is_finite(gain) or gain <= 0:
		status = "Calibrate and select a wheel before arming feedback"
		return false
	var info := Input.get_joy_info(device_id)
	var vendor := int(info.get("vendor_id", 0))
	var product := int(info.get("product_id", 0))
	if vendor < 1 or vendor > 65535 or product < 1 or product > 65535:
		status = "Wheel USB identity unavailable; feedback off"
		return false
	for id: int in Input.get_connected_joypads():
		if id == device_id:
			continue
		var other := Input.get_joy_info(id)
		if int(other.get("vendor_id", 0)) == vendor and int(other.get("product_id", 0)) == product:
			status = "Identical wheel IDs: disconnect the duplicate before enabling feedback"
			return false
	var helper := OS.get_executable_path().get_base_dir().path_join("GhatlineWheel.exe")
	if not FileAccess.file_exists(helper):
		status = "Wheel helper unavailable; steering still works"
		return false
	_process = OS.execute_with_pipe(helper, PackedStringArray(["--wheel", str(OS.get_process_id()), str(vendor), str(product)]), false)
	if _process.is_empty():
		status = "Wheel helper could not start"
		return false
	_opened_ms = Time.get_ticks_msec()
	_device = device_id
	_gain = clampf(gain, 0.0, 1.0)
	active = true
	status = "Checking selected wheel motor…"
	return true

func stop() -> void:
	if not _process.is_empty():
		var stream: FileAccess = _process.get("stdio")
		if stream:
			stream.store_buffer("Q\n".to_ascii_buffer())
			stream.close()
		var errors: FileAccess = _process.get("stderr")
		if errors:
			errors.close()
	_process = {}
	active = false
	_ready = false
	_device = -1
	_gain = 0.0
	_timer = 0.0
	_phase = 0.0
	_last_force = 0.0
	status = "Wheel feedback off"

func _fail(why: String) -> void:
	stop()
	status = why

func tick(dt: float, driving: bool, device_id: int, steer: float, speed_mps: float, grip: float, roughness: float) -> void:
	if not active:
		return
	if not driving or not DisplayServer.window_is_focused() or device_id != _device or not Input.get_connected_joypads().has(_device):
		_fail("Feedback disarmed; re-enable when driving")
		return
	if not is_finite(dt) or dt <= 0 or dt > 0.30:
		_fail("Feedback disarmed after a frame interruption")
		return
	var io: FileAccess = _process.stdio
	var response := io.get_buffer(1) if io.get_length() > 0 else PackedByteArray()
	if not response.is_empty():
		var code := response.get_string_from_ascii()
		if code != "R":
			var statuses := {"N":"No matching Windows racing wheel", "A":"Ambiguous wheel identity", "M":"No supported directional motor", "F":"Game lost focus", "D":"Wheel disconnected", "T":"Feedback stream timed out", "E":"Driver refused feedback"}
			_fail(str(statuses.get(code, "Wheel feedback unavailable")))
			return
		_ready = true
		status = "Directional feedback on (limited)"
	if not _ready:
		if Time.get_ticks_msec() - _opened_ms > 6500 or not OS.is_process_running(int(_process.pid)):
			_fail("Wheel helper unavailable or timed out")
		return
	if not OS.is_process_running(int(_process.pid)):
		_fail("Wheel helper stopped")
		return
	_timer += dt
	_phase = fmod(_phase + dt * clampf(absf(speed_mps), 0.0, 65.0) * 0.45, TAU)
	if _timer < PERIOD:
		return
	var target := force_target(steer, speed_mps, grip, roughness, _phase, _gain)
	# Rate limit rapid changes; disarm/stop and near-zero speed bypass the slew delay.
	_last_force = move_toward(_last_force, target, minf(_timer, 0.10) * 0.45) if absf(speed_mps) > 0.5 else 0.0
	_timer = 0.0
	var stamp := int(Time.get_unix_time_from_system() * 1000.0)
	io.store_buffer(("F %d %d\n" % [stamp, roundi(_last_force * 1000.0)]).to_ascii_buffer())
	if io.get_error() != OK:
		_fail("Wheel command pipe unavailable")
