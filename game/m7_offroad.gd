extends RefCounted
## Optional Val Sera gravel ford. SI units; the sample is independent of graphics
## and weather and is exactly neutral elsewhere. Intake and drag parameters are
## fictional Kaveri tuning, not real-world wading specifications.
const Alps := preload("res://alps.gd")
const Car := preload("res://kaveri.gd")
const FORD_STATION := 3060.0
const FORD_HALF_LENGTH := 24.0
const FORD_HALF_WIDTH := 4.5
const INTAKE_HEIGHT := 0.49
const DRY_SECONDS := 18.0

var vehicle_mass := Car.MASS
var intake_height := INTAKE_HEIGHT
var water_depth := 0.0
var drag_mps2 := 0.0 # Magnitude. Move signed speed TOWARD zero, never subtract blindly.
var grip_multiplier := 1.0 # Apply once to current surface grip, not the preceding tick.
var flooded := false
var flood_exposure := 0.0 # Dimensionless intake dose; reaching 1 stalls and inhibits restart.
var dry_remaining := 0.0
var traction_assist := false # Optional FWD throttle modulation, not 4WD, lock or low range.

## road_offset is measured from the MAIN road, not from the gravel centerline.
## level=1 is the authored ford. level=0 makes it dry (scenario/testing).
static func depth_at(station: float, road_offset: float, level := 1.0) -> float:
	if not is_finite(station) or not is_finite(road_offset) or not is_finite(level):
		return 0.0
	var longitudinal := absf(station - FORD_STATION)
	if longitudinal >= FORD_HALF_LENGTH or level <= 0.0:
		return 0.0
	var cross := road_offset - Alps.spur(station)
	if absf(cross) >= FORD_HALF_WIDTH:
		return 0.0
	var bank := 1.0 - smoothstep(2.65, FORD_HALF_WIDTH, absf(cross))
	var approach := 1.0 - smoothstep(5.0, FORD_HALF_LENGTH, longitudinal)
	# The negative-offset side carries a shallow shelf in both driving directions.
	var bed := lerpf(0.20, 0.69, smoothstep(-1.65, 1.65, cross))
	return bed * bank * approach * clampf(level, 0.0, 1.5)

## running=true when the engine is spinning under power (or being cranked).
## Never restarts the engine; clearing a flood merely permits a future manual start.
func step(dt: float, depth: float, signed_speed_mps: float, running: bool) -> void:
	if not is_finite(dt) or dt <= 0.0 or not is_finite(depth) or not is_finite(signed_speed_mps):
		return
	water_depth = clampf(depth, 0.0, 1.1)
	var speed := absf(signed_speed_mps)
	# Quadratic water drag using increasing submerged frontal area; the cap
	# avoids enormous impulses if a test vehicle enters the ford at road speed.
	var area := water_depth * 1.4
	drag_mps2 = minf(6.0, 0.5 * 1000.0 * 0.72 * area * speed * speed / vehicle_mass)
	# Approximate lost tyre loading/bed grip; this does not simulate body flotation.
	grip_multiplier = lerpf(1.0, 0.48, smoothstep(0.0, 0.8, water_depth))
	if flooded:
		if water_depth > 0.02:
			dry_remaining = DRY_SECONDS
		else:
			dry_remaining = maxf(0.0, dry_remaining - dt)
			if dry_remaining <= 0.00001:
				dry_remaining = 0.0
				flood_exposure = 0.0
				flooded = false
		return
	# A small bow wave rises with speed only when actually in water. Engine
	# ingestion accumulates with height above intake, not a timer at a waypoint.
	var wave := minf(speed * 0.012, 0.14) * smoothstep(0.0, 0.25, water_depth)
	var head := water_depth + wave - intake_height
	if running and head > 0.0:
		flood_exposure = minf(1.0, flood_exposure + head * dt * 2.5)
	else:
		flood_exposure = maxf(0.0, flood_exposure - dt * 0.40)
	if flood_exposure >= 1.0:
		flooded = true
		dry_remaining = DRY_SECONDS

## The optional driver aid feathers the accelerator only at low speed when the
## driven front wheels are spinning on loose ground. No extra grip or axle drive.
func assisted_throttle(request: float, loose_surface: bool, speed_mps: float, front_slip: float) -> float:
	if not traction_assist or not loose_surface:
		return request
	if not is_finite(speed_mps) or not is_finite(front_slip):
		return request
	var low_speed := 1.0 - smoothstep(4.0, 8.0, absf(speed_mps))
	var spin := smoothstep(0.18, 0.85, absf(front_slip))
	return request * (1.0 - 0.65 * low_speed * spin)

## Call after a successful tow or repair; preserve the user's aid setting.
func recover() -> void:
	water_depth = 0.0
	drag_mps2 = 0.0
	grip_multiplier = 1.0
	flooded = false
	flood_exposure = 0.0
	dry_remaining = 0.0
