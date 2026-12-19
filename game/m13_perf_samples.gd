extends RefCounted
## At most 18k frames per recording (~5 min at 60 Hz). No per-frame dictionary,
## disk I/O, sorting or network. Optional driver counters keep their own count.
const CAP := 18000
var frames := PackedFloat32Array()
var cpu := PackedFloat32Array()
var gpu := PackedFloat32Array()
var physics := PackedFloat32Array()
var active_peak := 0
var jobs_peak := 0
var draws_peak := 0
var static_peak := 0
var available_video_peak := 0
var traffic_peak := 0
var scale_floor := 1.0

func add(frame_ms: float, cpu_ms: float, gpu_ms: float, physics_ms: float) -> void:
	if frames.size() >= CAP or not is_finite(frame_ms) or frame_ms <= 0: return
	frames.append(frame_ms)
	if cpu_ms > 0 and is_finite(cpu_ms): cpu.append(cpu_ms)
	if gpu_ms > 0 and is_finite(gpu_ms): gpu.append(gpu_ms)
	if physics_ms > 0 and is_finite(physics_ms): physics.append(physics_ms)

static func percentile(sorted: PackedFloat32Array, fraction: float) -> float:
	return sorted[clampi(ceili(sorted.size()*fraction)-1, 0, sorted.size()-1)]

static func distribution(values: PackedFloat32Array) -> Variant:
	if values.is_empty(): return null
	var sorted := values.duplicate()
	sorted.sort()
	return {"samples":sorted.size(),"p50":percentile(sorted,0.50),
		"p95":percentile(sorted,0.95),"p99":percentile(sorted,0.99),"max":sorted[-1]}

func summary() -> Dictionary:
	var frame: Variant = distribution(frames)
	var over := 0
	for duration in frames:
		if duration > 50.0: over += 1
	return {"frame_interval_ms":frame, "median_fps":1000.0/frame.p50 if frame!=null else null,
		"p99_interval_equivalent_fps":1000.0/frame.p99 if frame!=null else null,
		"frames_over_50ms":over,"main_viewport_render_cpu_ms":distribution(cpu),
		"main_viewport_render_gpu_ms":distribution(gpu),"physics_step_ms":distribution(physics),
		"peak_engine_static_bytes":static_peak if static_peak>0 else null,
		"peak_renderer_reported_video_bytes":available_video_peak if available_video_peak>0 else null,
		"peak_draws":draws_peak if draws_peak>0 else null,
		"peak_traffic":traffic_peak,"peak_cells":active_peak,"peak_jobs":jobs_peak,
		"minimum_render_scale":scale_floor}
