extends RefCounted
# Village access lane: a short loop on the outer side of the main road. Metres
# in the same station/radial coordinates as Alps. Pure data; safe on cell jobs.
const SIGNAL_S := 120.0
const STOP_S := 260.0
const SIDE_X := 21.0
const HALF := 3.5
const SIDE_LINE_X := 9.0
const MAIN_PLUS := SIGNAL_S - 9.0
const MAIN_MINUS := SIGNAL_S + 9.0
# Gravel approach lines where the spur and main lanes are still distinct.
const YIELD_LOW := 2400.0
const YIELD_HIGH := 3790.0

static func mouth(s: float, pad := 0.0) -> bool:
	return minf(absf(s-SIGNAL_S), absf(s-STOP_S)) <= HALF+pad

static func blocks(s: float, x: float, pad := 0.0) -> bool:
	if x < 4.0-pad or x > SIDE_X+HALF+pad:
		return false
	return mouth(s,pad) or (s >= SIGNAL_S-pad and s <= STOP_S+pad and absf(x-SIDE_X) <= HALF+pad)

# Return non-overlapping rectangles [s_start,s_end,x_left,x_right].
# Render at coarse station intervals; clipping makes road edges line up
# with the physics query even when the cell slice straddles the junction.
static func pavement() -> Array:
	return [[SIGNAL_S-HALF,SIGNAL_S+HALF,4.0,SIDE_X+HALF],
			[SIGNAL_S+HALF,STOP_S-HALF,SIDE_X-HALF,SIDE_X+HALF],
			[STOP_S-HALF,STOP_S+HALF,4.0,SIDE_X+HALF]]

# Stop/yield paint is upstream on still-distinct asphalt/gravel; traffic
# priority is judged farther downstream where the two lane envelopes overlap.
const MERGE_LOW := 2350.0
const MERGE_HIGH := 3860.0
