extends RefCounted
## Val Sera's authored in-game limits, in km/h (not a real traffic code).
## Station units are from Alps.station(), not odometer metres. The two roads
## around the gravel spur share signposted limits at the fork and rejoin.
const Alps = preload("res://alps.gd")
const OPEN_ROAD := 70
# Each boundary takes effect when its sign is crossed. Implicit open road
# before the first boundary also continues seamlessly across the circuit seam.
const BOUNDARIES := [
	[65, 30], [265, 70],       # Larch village
	[960, 50], [1180, 70],    # Lake viaduct
	[1510, 50], [1820, 70],   # Pass tunnel
	[2150, 50], [4000, 70],   # Gravel turnoff, ridge and rejoin
	[5700, 30], [6100, 70],   # Bell village
	[8420, 50], [8780, 70],   # Stone tunnel
	[9530, 50], [9800, 70],   # Lake crossing
	[10600, 30], [10780, 70], # Meadow village
]

static func speed_limit(s: float, direction: int = 1) -> int:
	var wrapped := fposmod(s, Alps.LENGTH)
	# Find last boundary we have entered. Exactly at a sign, use the zone
	# we are entering, not the one we just left, in either direction.
	var left := 0
	var right := BOUNDARIES.size()
	while left < right:
		var mid := (left + right) >> 1
		var edge := float(BOUNDARIES[mid][0])
		if edge < wrapped or (edge == wrapped and direction >= 0):
			left = mid + 1
		else:
			right = mid
	return OPEN_ROAD if left == 0 else int(BOUNDARIES[left - 1][1])

## Build sign descriptors once, outside the physics loop. Both travel
## directions need their own face: values generally differ at one station.
static func sign_posts() -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for boundary in BOUNDARIES:
		var s := float(boundary[0])
		for dir: int in [1, -1]:
			posts.append({"station": s, "direction": dir, "limit": speed_limit(s, dir)})
	return posts

## Informational HUD state only: do not issue fines here. Pass the player's
## signed speed already converted to km/h. Reverse motion counts by magnitude.
static func hud_state(s: float, speed_kmh: float, direction: int = 1) -> Dictionary:
	var limit := speed_limit(s, direction)
	var over := absf(speed_kmh) > float(limit)
	return {"limit": limit, "over": over, "text": "LIMIT %d km/h" % limit}
