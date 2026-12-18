extends RefCounted
## A yield sign is advance notice, not proof that priority traffic was impeded.
## Only a vehicle seen leaving the minor approach can commit a merge offence.
const Alps = preload("res://alps.gd")
var _id := ""
var _target := 0.0
var _marker := 0.0
var _dir := 0

func reset() -> void:
	_id = ""
	_dir = 0

## Returns non-yield samples unchanged, plus a single yield event at the
## physical merge. Runs independently of the camera and any traffic density.
func at_merge(previous: Vector3, current: Vector3, approaches: Array) -> Array:
	var output := []
	var s0 := Alps.station(previous)
	var s1 := Alps.station(current)
	if Vector2(previous.x-current.x, previous.z-current.z).length_squared() > 225.0:
		reset()
		return output
	var ds := wrapf(s1-s0, -Alps.LENGTH*0.5, Alps.LENGTH*0.5)
	for sample in approaches:
		if sample.kind != "yield":
			output.append(sample)
		elif sample.crossed and sample.lateral_ok and not is_zero_approx(ds):
			_id = sample.id
			_target = sample.conflict_station
			_marker = s1
			_dir = 1 if ds>0.0 else -1
	if _dir==0:
		return output
	var before := wrapf(_target-s0, -Alps.LENGTH*0.5, Alps.LENGTH*0.5)*_dir
	var after := wrapf(_target-s1, -Alps.LENGTH*0.5, Alps.LENGTH*0.5)*_dir
	var from_marker := wrapf(s1-_marker, -Alps.LENGTH*0.5, Alps.LENGTH*0.5)*_dir
	# Abandoned the minor approach or left the road corridor entirely.
	var radial := Alps.offset_at(current, s1)
	if from_marker < -5.0 or after < -15.0 or absf(radial-Alps.spur(s1))>5.5:
		reset()
	elif before>0.0 and after<=0.0:
		# Restrict to the inbound half of the spur. A mainline car which
		# happens to drive alongside the gravel sign never armed this watch.
		var fraction := clampf(before/(before-after),0.0,1.0)
		var x := lerpf(Alps.offset_at(previous,s0), radial, fraction)
		var lane_x := (x-Alps.spur(_target))*_dir
		if lane_x >= -0.2 and lane_x <= 3.9:
			var scale_m := Alps.point(_target-0.5).distance_to(Alps.point(_target+0.5))
			output.append({"id":_id+"_merge", "kind":"yield", "before":before*scale_m,
				"after":after*scale_m, "lateral_ok":true, "crossed":true,
				"conflict_station":_target, "direction":_dir})
		reset()
	return output
