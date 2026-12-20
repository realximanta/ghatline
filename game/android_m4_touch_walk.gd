extends RefCounted
## Input adapter: emits a normalized movement request, never moves the person
## around the physics controller. The regular walker owns collision and speed.
const DEAD := 0.10
const LOOK_RAD_PER_UNIT := 0.0045    # logical 360-height units
const ACCENT := Color("d4eea0")
const PALE := Color("eff4e9")
const SHADE := Color("102224da")
var _stick_id := -1
var _look_id := -1
var _button_id := -1
var _button := ""
var _last_look := Vector2.ZERO
var _direction := Vector2.ZERO
var _fuel_hold := false

func layout(w: float, h: float) -> Dictionary:
	# Sizes are in logical units. Keep all hit boxes disjoint; a second
	# finger can pan even when the left thumb is already steering the stick.
	var radius := minf(58.0, w * 0.14)
	var diameter := radius * 2.0 + 12.0
	var bw := minf(98.0, (w - 40.0) * 0.29)
	var edge := 12.0
	var bottom := h - edge
	return {
		"walk_stick": Rect2(edge, bottom-diameter, diameter, diameter),
		"walk_interact": Rect2(w-edge-bw*2.0-6.0,bottom-46.0,bw,46.0),
		"walk_return": Rect2(w-edge-bw,bottom-46.0,bw,46.0),
		"walk_look": Rect2(w*0.49,72.0,w*0.51-edge,maxf(1.0,h-138.0))
	}

func clear() -> void:
	_stick_id = -1
	_look_id = -1
	_button_id = -1
	_button = ""
	_fuel_hold = false
	_direction = Vector2.ZERO
	_last_look = Vector2.ZERO

func movement() -> Vector2:
	return _direction

func interacting() -> bool:
	return _fuel_hold

func _rects(c) -> Dictionary:
	return layout(c.size.x / c.ui_scale(),c.size.y / c.ui_scale())

func _stick(rect: Rect2, point: Vector2) -> void:
	var local := ((point - rect.get_center()) / maxf(1.0,(rect.size.x-12.0)*0.5)).limit_length(1.0)
	var amount := local.length()
	_direction = Vector2.ZERO if amount < DEAD else Vector2(local.x,-local.y) * ((amount - DEAD) / ((1.0 - DEAD)*amount))

func press(c, id: String, index: int, point: Vector2) -> void:
	if not c.road.driving or not c.road.walker.on_foot or not point.is_finite() or index < 0:
		return
	match id:
		"walk_stick":
			if _stick_id == -1:
				_stick_id = index
				_stick(_rects(c).walk_stick,point)
		"walk_look":
			if _look_id == -1:
				_look_id = index
				_last_look = point
		"walk_interact", "walk_return":
			if _button_id == -1:
				_button_id = index
				_button = id
				if id == "walk_interact" and _at_pump(c) and _passenger_prompt(c).is_empty():
					# F selects the real pump; keeping this specific finger
					# down feeds the regular physics-time refuelling path.
					c.road.handle(KEY_F)
					_fuel_hold = bool(c.road.walk_fuel_selected)

func drag(c, id: String, index: int, point: Vector2) -> void:
	if not c.road.driving or not c.road.walker.on_foot or not point.is_finite():
		clear()
		return
	if id == "walk_stick" and index == _stick_id:
		_stick(_rects(c).walk_stick,point)
	elif id == "walk_look" and index == _look_id:
		var delta := point - _last_look
		_last_look = point
		c.road.walker.look(-delta.x*LOOK_RAD_PER_UNIT, -delta.y*LOOK_RAD_PER_UNIT)
		c.road._walk_view()
	elif index == _button_id and id == _button and not (_rects(c)[id] as Rect2).has_point(point):
		# Sliding off cancels this button for the rest of the contact.
		_fuel_hold = false
		_button = ""

func release(c, id: String, index: int, _point: Vector2, activate: bool) -> void:
	if id == "walk_stick" and index == _stick_id:
		_stick_id = -1
		_direction = Vector2.ZERO
	elif id == "walk_look" and index == _look_id:
		_look_id = -1
	elif index == _button_id:
		var action := _button
		var was_fuel := _fuel_hold
		_button_id = -1
		_button = ""
		_fuel_hold = false
		if activate and not was_fuel and action == id and c.road.driving and c.road.walker.on_foot:
			if id == "walk_interact":
				c.road.handle(KEY_F)
			elif id == "walk_return":
				c.road.handle(KEY_P)
				if not c.road.walker.on_foot:
					clear()

func _passenger_prompt(c) -> String:
	if c.road._is_expansion():
		return ""
	return c.road.passengers.prompt(true,c.road.walker.position,c.road.sim.position,c.road.sim.speed)

func _at_pump(c) -> bool:
	return c.road._on_foot_at_pump()

func paint(c, regions: Dictionary) -> void:
	var center: Vector2 = regions.walk_stick.get_center()
	var radius: float = (regions.walk_stick.size.x - 12.0) * 0.5
	c.draw_circle(center,radius,SHADE,true,-1.0,true)
	c.draw_arc(center, radius-1.0,0.0,TAU,40,ACCENT,2.0,true)
	c.draw_circle(center + Vector2(_direction.x,-_direction.y)*(radius-17.0),16.0,PALE,true,-1.0,true)
	var offer := _passenger_prompt(c)
	var use := "Interact"
	if not offer.is_empty():
		use = "Drop off" if c.road.passengers.seated_count() else "Pick up"
	elif _at_pump(c):
		use = "Hold: fuel"
	c._button(regions.walk_interact,use,_button == "walk_interact")
	c._button(regions.walk_return,"Enter car",_button == "walk_return")
	c._caption(center-Vector2(0,radius+14.0),"WALK",12,PALE)
	c._caption(regions.walk_look.get_center()+Vector2(0,regions.walk_look.size.y*0.38),"SWIPE TO LOOK",11,PALE)
