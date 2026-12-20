extends RefCounted
## Android M3: vector instrument binnacle and touch controls. Coordinates come
## directly from AndroidTouch.layout() after its logical-space transform.
## No Control nodes, textures, viewports, shader passes, or independent inputs.
const INK := Color("#0a1820dc")
const EDGE := Color("#8aafb395")
const LIT := Color("#f4f7eb")
const SOFT := Color("#bed2d0")
const TEAL := Color("#80e8c6")
const AMBER := Color("#ffbd79")
const ALERT := Color("#ff907a")
const RAIL := Color("#57716f")
const DARK := Color("#183734")
const DIAL_START := PI * 0.73
const DIAL_SWEEP := PI * 1.54
const SPEED_SPAN := 180.0

var glass := _skin(INK, EDGE, 8)
var pressed := _skin(Color("#174f49ee"), TEAL, 8)
var dash := _skin(Color("#0a1922ef"), EDGE, 11)
var dial_vectors := PackedVector2Array()

func _init() -> void:
	for i in 13:
		dial_vectors.append(Vector2.from_angle(DIAL_START + DIAL_SWEEP * i / 12.0))

func _skin(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.corner_detail = 3
	return s

static func gear_label(gear: int) -> String:
	return "R" if gear < 0 else ("N" if gear == 0 else str(gear))

func _label(c: Control, p: Vector2, s: String, pt: int, color := LIT) -> void:
	c._caption(p, s, pt, color)

func _dial(c: Control, mid: Vector2, value: float, span: float, label: String, unit: String, accent: Color, warn_ratio := 1.0) -> void:
	var radius := 23.0
	var ratio := clampf(value / maxf(span, 1.0), 0.0, 1.0)
	var end := DIAL_START + DIAL_SWEEP
	c.draw_arc(mid, radius, DIAL_START, end, 36, RAIL, 2.5, true)
	if warn_ratio < 1.0:
		c.draw_arc(mid, radius, DIAL_START + DIAL_SWEEP * warn_ratio, end, 9, ALERT, 2.5, true)
	if ratio > 0.004:
		c.draw_arc(mid, radius, DIAL_START, DIAL_START + ratio * DIAL_SWEEP, maxi(3, ceili(36 * ratio)), accent, 2.5, true)
	for i in dial_vectors.size():
		var n := dial_vectors[i]
		c.draw_line(mid + n * (radius - (5.3 if i % 3 == 0 else 3.4)), mid + n * (radius - 1.7), SOFT, 1.0, true)
	# Short outer pointer leaves the digits readable even near the top of a dial.
	var pointer := Vector2.from_angle(DIAL_START + ratio * DIAL_SWEEP)
	c.draw_line(mid + pointer * 16.5, mid + pointer * 25.0, LIT, 2.0, true)
	_label(c, mid + Vector2(0, -0.5), label, 15)
	_label(c, mid + Vector2(0, 13), unit, 8, SOFT)

func _cluster(c: Control) -> void:
	var speed := absf(float(c.road.sim.speed)) * 3.6
	var rpm := maxf(0.0, float(c.road.sim.rpm))
	var limit := maxf(1000.0, float(c.road.vehicle_profile.redline))
	var tach_span := ceilf((limit + 500.0) / 1000.0) * 1000.0
	# Same top-row origin as navigation; keep the road in the centre clear.
	c.draw_style_box(dash, Rect2(14, 14, 176, 72))
	_dial(c, Vector2(45, 48), speed, SPEED_SPAN, str(roundi(speed)), "km/h", TEAL)
	_dial(c, Vector2(102, 48), rpm, tach_span, "%.1f" % (rpm / 1000.0), "×1k rpm", AMBER, limit / tach_span)
	c.draw_line(Vector2(134, 24), Vector2(134, 74), RAIL, 1.0)
	_label(c, Vector2(161, 29), "GEAR", 9, SOFT)
	_label(c, Vector2(161, 48), gear_label(int(c.road.sim.gear)), 22)
	var on := bool(c.road.sim.running)
	c.draw_circle(Vector2(148, 69), 2.3, TEAL if on else AMBER)
	_label(c, Vector2(165, 69), "RUN" if on else "OFF", 9)

func _nav(c: Control, rect: Rect2, id: String, title: String) -> void:
	var lamp_on := id == "lights" and int(c.road.kit.lights) > 0
	c.draw_style_box(pressed if c._held(id) or lamp_on else glass, rect)
	var p := rect.get_center() - Vector2(0, 6)
	match id:
		"pause":
			c.draw_rect(Rect2(p - Vector2(5, 5), Vector2(3, 11)), LIT)
			c.draw_rect(Rect2(p + Vector2(2, -5), Vector2(3, 11)), LIT)
		"camera":
			c.draw_rect(Rect2(p - Vector2(7, 4), Vector2(14, 9)), LIT, false, 1.5)
			c.draw_line(p + Vector2(-3, -6), p + Vector2(3, -6), LIT, 1.5)
			c.draw_circle(p, 2.0, TEAL, false, 1.0, true)
		"lights":
			var tint := TEAL if lamp_on else SOFT
			# Beam angle matches dipped/high setting. Zero keeps an unlit outline.
			c.draw_arc(p + Vector2(2, 0), 5.0, -PI/2, PI/2, 10, tint, 1.5, true)
			c.draw_line(p + Vector2(2, -5), p + Vector2(2, 5), tint, 1.5)
			for i in 3:
				var y := -3.5 + i * 3.5
				c.draw_line(p + Vector2(-1, y), p + Vector2(-7, y+1.7 if int(c.road.kit.lights) == 1 else y), tint, 1.2, true)
		"reset":
			c.draw_arc(p, 5.3, -PI * 0.57, PI, 14, LIT, 1.6, true)
			c.draw_line(p + Vector2(-5, 0), p + Vector2(-8, -2), LIT, 1.5, true)
			c.draw_line(p + Vector2(-5, 0), p + Vector2(-3, -3), LIT, 1.5, true)
	_label(c, rect.get_center() + Vector2(0, 10), title, 10, SOFT)

func _pedal(c: Control, rect: Rect2, id: String, title: String, amt: float, color: Color) -> void:
	c.draw_style_box(pressed if c._held(id) else glass, rect)
	var mid := rect.get_center()
	# Accelerator has a narrow three-rib tread. Brake's wide horizontal grooves
	# distinguish the pedals by shape, not just by colour.
	if id == "gas":
		for i in range(-1, 2):
			var x := mid.x + 6 * i
			c.draw_line(Vector2(x, mid.y - 19), Vector2(x, mid.y + 3), color, 2.4, true)
	else:
		for i in 3:
			var y := mid.y - 16 + i * 6.2
			c.draw_line(Vector2(mid.x - 13, y), Vector2(mid.x + 13, y), color, 2.4, true)
	_label(c, Vector2(mid.x, rect.end.y - 19), title, 12)
	var a := Vector2(rect.position.x + 11, rect.end.y - 6)
	var b := Vector2(rect.end.x - 11, a.y)
	c.draw_line(a, b, RAIL, 2.0)
	if amt > 0.01:
		c.draw_line(a, a.lerp(b, clampf(amt, 0.0, 1.0)), color, 2.5)

func _wheel(c: Control, rect: Rect2) -> void:
	var mid := rect.get_center()
	var r := rect.size.x * 0.5 - 3.0
	var rotation := -float(c.steering) * 1.22
	c.draw_circle(mid, r, Color("#0b1a21b0"), true, -1.0, true)
	c.draw_arc(mid, r-3, 0.0, TAU, 64, EDGE, 6.0, true)
	c.draw_arc(mid, r-4, 0.0, TAU, 64, DARK, 4.0, true)
	for a: float in [-2.83, -0.31, 1.57]:
		var n := Vector2.from_angle(a + rotation)
		c.draw_line(mid + n * 14, mid + n * (r-7), EDGE, 5.3, true)
	c.draw_circle(mid, 15.5, INK, true, -1.0, true)
	c.draw_arc(mid, 15.5, PI*1.04, PI*1.96, 13, TEAL, 1.4, true)
	# A short crown stripe visibly rotates with tyre input.
	var crown := -PI*0.5 + rotation
	c.draw_arc(mid, r-3.0, crown-0.085, crown+0.085, 7, TEAL, 5.8, true)
	c.draw_line(mid + Vector2(-6, 3), mid + Vector2(0, -3), SOFT, 1.4, true)
	c.draw_line(mid + Vector2(0, -3), mid + Vector2(6, 3), SOFT, 1.4, true)

func paint(c: Control, regions: Dictionary) -> void:
	_cluster(c)
	_nav(c, regions.pause, "pause", "PAUSE")
	_nav(c, regions.camera, "camera", "VIEW")
	_nav(c, regions.reset, "reset", "RESET")
	_nav(c, regions.lights, "lights", ["LIGHTS", "DIPPED", "HIGH"][clampi(int(c.road.kit.lights),0,2)])
	var rect: Rect2 = regions.ignition
	c.draw_style_box(pressed if c._held("ignition") else glass, rect)
	var mid := rect.get_center()
	var p := mid + Vector2(-25, 0)
	c.draw_arc(p, 5, -1.0, 4.14, 15, TEAL if c.road.sim.running else AMBER, 1.5, true)
	c.draw_line(p - Vector2(0, 7), p - Vector2(0, 1), LIT, 1.5)
	_label(c, mid + Vector2(7, 0), "Ignition", 12)
	for id: String in ["upshift", "downshift"]:
		rect = regions[id]
		c.draw_style_box(pressed if c._held(id) else glass, rect)
		p = rect.get_center()
		c.draw_line(p - Vector2(5, 0), p + Vector2(5, 0), LIT, 2.0)
		if id == "upshift":
			c.draw_line(p - Vector2(0, 5), p + Vector2(0, 5), LIT, 2.0)
	_pedal(c, regions.gas, "gas", "GAS", float(c.gas_value), TEAL)
	_pedal(c, regions.brake, "brake", "BRAKE", float(c.brake_value), AMBER)
	if regions.has("wheel"):
		_wheel(c, regions.wheel)
	else:
		for id: String in ["left", "right"]:
			rect = regions[id]
			c.draw_style_box(pressed if c._held(id) else glass, rect)
			p = rect.get_center()
			var d := -1.0 if id == "left" else 1.0
			c.draw_line(p + Vector2(-5*d, -9), p + Vector2(5*d, 0), TEAL, 2.7, true)
			c.draw_line(p + Vector2(5*d, 0), p + Vector2(-5*d, 9), TEAL, 2.7, true)
