extends SceneTree
## This deliberately uses the actual generated mesh and actual encoded samples.
const Visuals := preload("res://m9_vehicle_visuals.gd")
const Tones := preload("res://m9_engine_tones.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var body := Node3D.new()
	root.add_child(body)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("cb4c26")
	var panel := MeshInstance3D.new()
	var prototype := BoxMesh.new()
	prototype.material = paint
	panel.mesh = prototype
	body.add_child(panel)
	# Preserve even a pre-existing user override on reverting to the hatch.
	var previous := StandardMaterial3D.new()
	panel.material_override = previous
	var door := Node3D.new()
	body.add_child(door)
	var pivot := door.transform
	var orig := AudioStreamWAV.new()
	var seen_data := {}
	var seen_colors := {}
	for id in ["nilgiri", "satpura", "konkan"]:
		Visuals.apply(body,id)
		var item := body.get_node_or_null("M9Coachwork") as MeshInstance3D
		check(item != null, id + " has dimensional trim")
		if item == null:
			continue
		var shell := item.mesh
		var faces := shell.get_faces().size()/3
		print(id, " coachwork triangles=", faces, " surfaces=", shell.get_surface_count())
		check(faces > 60 and faces < 1600 and shell.get_surface_count() <= 4, id+" bounded detail")
		for i in shell.get_surface_count():
			check(shell.surface_get_material(i) != null, id+" material assigned")
		check(not seen_colors.has(panel.material_override.albedo_color), id+" unique paint")
		seen_colors[panel.material_override.albedo_color] = true
		Visuals.apply(body, id)
		check(body.get_node("M9Coachwork").mesh == shell and body.get_child_count() == 3,id+" cached single mesh")
		check(pivot.is_equal_approx(door.transform) and panel.mesh == prototype,id+" original controls and geometry unchanged")
		var wav := Tones.for_profile(id,orig) as AudioStreamWAV
		check(wav != orig and wav == Tones.for_profile(id,orig),id+" cached distinct engine")
		var data := wav.data
		var count := data.size()/2
		check(count == wav.loop_end and count*2 == wav.mix_rate and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,id+" loop length")
		var power := 0.0
		var mean := 0.0
		var peak := 0
		for i in count:
			var sample := data.decode_s16(2*i)
			power += pow(sample/32768.0, 2)
			mean += sample/32768.0
			peak = maxi(peak, absi(sample))
		var rms := sqrt(power/count)
		check(rms > 0.12 and rms < 0.50 and peak < 32000 and absf(mean/count)<0.005,id+" balanced PCM with headroom")
		check(absi(data.decode_s16(0)-data.decode_s16(data.size()-2)) < 3500,id+" no large loop seam")
		var sig := hash(data)
		check(not seen_data.has(sig),id+" independent PCM")
		seen_data[sig] = true
	Visuals.apply(body,"kaveri")
	check(body.get_child_count() == 2 and panel.material_override == previous and panel.mesh.material == paint, "stock trim restored")
	check(Tones.for_profile("kaveri", orig) == orig and Tones.for_profile("unknown", orig) == orig, "stock tone preserved")
	body.free()
	print("M9_IDENTITY ", checks, " checks; ", failures, " failures")
	quit(1 if failures else 0)
