extends RefCounted
# Fictional engineering assumptions, SI except rpm and dimensionless ratios.
const MASS := 960.0
const WHEELBASE := 2.4
const TRACK := 1.46
const FRONT := 1.02
const HEIGHT := 0.49
const RADIUS := 0.30
const WHEEL_INERTIA := 1.05
const ENGINE_INERTIA := 0.19
const FINAL := 4.10
const RATIOS := [-3.35,0.0,3.55,1.95,1.28,0.97,0.78]
const RPM := [0,900,1800,3200,4600,6000,6600]
const NM := [54,69,84,94,91,76,50]

static func torque(rpm: float) -> float:
	for i in range(1,RPM.size()):
		if rpm <= RPM[i]:
			return lerpf(NM[i-1],NM[i],inverse_lerp(RPM[i-1],RPM[i],rpm))
	return 0.0
