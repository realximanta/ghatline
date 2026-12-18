extends SceneTree
## Integration through the shipped scene/menu, not an isolated model fixture.
## Synthetic speed is supplied to the player solver for reproducible offence timing.
const DT := 1.0 / 60.0
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error("M5: " + label)
	else:
		print("PASS M5 ", label)

func step(scene, frames: int, speed_ms := -1.0) -> void:
	for i in frames:
		if speed_ms >= 0.0:
			scene.sim.speed = speed_ms
		scene._physics_process(DT)
	scene._process(DT)

func choose_density(menu, level: int) -> void:
	menu.traffic_density.select(level)
	menu.traffic_density.item_selected.emit(level)

func run() -> void:
	var packed = load("res://pass.tscn")
	if packed == null:
		quit(1)
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	check(scene.menu.visible and not scene.driving, "cold boot opens the playable menu")
	# Explicitly set the option, ignoring any saved user preference.
	choose_density(scene.menu, 0)
	scene.menu.enforcement_switch.button_pressed = true
	scene.menu.enforcement_switch.toggled.emit(true)
	scene.menu.launch.pressed.emit()
	var cold_clock: float = scene.traffic.clock
	step(scene, 10)
	check(scene.traffic.clock > cold_clock, "road signal clock advances even with no NPCs")
	check(scene.driving and not scene.menu.visible, "actual Start button enters driving")
	check(scene.traffic.cars.is_empty() and scene.traffic_view.bodies.instance_count == 0, "off removes both AI and rendered instances")
	scene.handle(KEY_ESCAPE)
	var change_clock: float = scene.traffic.clock
	choose_density(scene.menu, 1)
	check(is_equal_approx(change_clock, scene.traffic.clock), "changing density preserves signal cycle")
	scene.menu.launch.pressed.emit()
	step(scene, 1)
	var count: int = scene.traffic.cars.size()
	check(count > 0 and count <= 20, "light density populates a bounded pool")
	if count == 0:
		quit(1)
		return
	var npc := float(scene.traffic.cars[0].s)
	step(scene, 40)
	check(absf(float(scene.traffic.cars[0].s) - npc) > 0.05, "traffic advances during the actual fixed step")
	check(scene.traffic_view.bodies.instance_count >= count, "NPC visual instances allocated")
	var road_sign_count: int = scene.road_signs.get_child_count()
	check(road_sign_count > 32, "physical signs include speed zones and junctions")
	scene.place(5800.0)
	step(scene, 1, 0.0)
	check(int(scene.limit_state.limit) == 30 and scene.road_hud_text.text.contains("30"), "village HUD posts 30 km/h")
	check(scene.road_hud_text.is_visible_in_tree(), "road rules HUD visible while driving")
	var ledger: int = scene.enforcement.violation_count
	step(scene, 90, 13.9) # 50 km/h in a 30 km/h zone; under citation grace period.
	check(scene.enforcement.violation_count == ledger and not str(scene.enforcement.feedback).is_empty(), "speeding warns before a fine")
	scene.handle(KEY_ESCAPE)
	var frozen := float(scene.traffic.clock)
	var npc_at_pause := float(scene.traffic.cars[0].s)
	step(scene, 300)
	check(is_equal_approx(frozen, scene.traffic.clock) and is_equal_approx(npc_at_pause, scene.traffic.cars[0].s) and scene.enforcement.violation_count == ledger, "paused traffic and enforcement timers stay frozen")
	scene.menu.launch.pressed.emit()
	step(scene, 300, 13.9)
	check(scene.enforcement.violation_count == ledger + 1 and scene.enforcement.last_event.get("kind","") == "speeding" and scene.enforcement.total_fines > 0, "sustained speed issues one actual session fine")
	step(scene, 120, 13.9)
	check(scene.enforcement.violation_count == ledger + 1, "no per-frame repeat fines")
	step(scene, 160, 0.0)
	step(scene, 260, 13.9)
	check(scene.enforcement.violation_count == ledger + 2, "legal interval rearms a separate offence")
	var recovery_clock: float = scene.traffic.clock
	scene.handle(KEY_R)
	check(is_equal_approx(recovery_clock, scene.traffic.clock), "recovery preserves signal cycle")
	scene.place(11999.0)
	step(scene, 8, 0.0)
	scene.place(1.0)
	step(scene, 8, 0.0)
	check(int(scene.limit_state.limit) == 70 and scene.road_hud_text.text.contains("70"), "open-road HUD remains 70 at circuit seam")
	check(scene.enforcement.violation_count == ledger + 2, "recovery and seam teleports never issue phantom fines")
	scene.handle(KEY_ESCAPE)
	scene.menu.enforcement_switch.button_pressed = false
	scene.menu.launch.pressed.emit()
	scene.place(5800.0)
	var saved_count: int = scene.enforcement.violation_count
	step(scene,350,14.0)
	check(scene.enforcement.violation_count == saved_count and scene.road_hud_text.text.contains("FINES OFF"), "free-roam toggle disables penalties but retains posted limit")
	# Leave the default fines mode on for the remaining entry-point smoke.
	scene.handle(KEY_ESCAPE)
	scene.menu.enforcement_switch.button_pressed = true
	print("GHATLINE_M5_FAILED" if failed else "GHATLINE_M5_SCENE_PASS")
	quit(1 if failed else 0)
