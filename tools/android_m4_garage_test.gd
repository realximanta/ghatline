extends SceneTree
const Garage = preload("res://android_m4_garage.gd")
const Fleet = preload("res://m9_vehicles.gd")
const Regions = preload("res://m11_regions.gd")
const Alps = preload("res://alps.gd")
var errors := 0
var checks := 0
var profile_path := "user://test_m4_garage_%s_%s.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	_run.call_deferred()

func verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)

func _run() -> void:
	var road: Node = load("res://pass.tscn").instantiate()
	root.add_child(road)
	road.set_process(false)
	road.set_physics_process(false)
	if not OS.get_cmdline_user_args().has("--android-m4"):
		verify(Garage.snapshot(road).is_empty(), "Legacy path has no M4 garage")
		Garage.choose_vehicle(road,"konkan")
		verify(road.selected_vehicle == "kaveri", "M3 default unchanged")
	else:
		verify(road.career.load_profile(profile_path), "Isolated fresh career profile")
		var first := Garage.snapshot(road)
		verify(first.vehicle_id == "kaveri" and first.region_id == "val_sera", "Defaults")
		verify(first.vehicle_ids == Fleet.IDS and first.region_ids == Regions.IDS,"Complete native roster")
		verify(first.vehicles[2].drivetrain == "2H/4H" and first.vehicles[3].price == 200,"Fleet/economy metadata")
		for id: String in Fleet.IDS:
			Garage.choose_vehicle(road,id)
			verify(road.selected_vehicle == id and road.sim.vehicle_id == id, "Real simulation for "+id)
		var original_fuel: float = road.nav.fuel - 4.1
		road.nav.fuel = original_fuel
		Garage.choose_vehicle(road, "nilgiri")
		Garage.choose_vehicle(road, "konkan")
		verify(is_equal_approx(road.nav.fuel, original_fuel), "Per-vehicle fuel survives swaps")
		for id: String in Regions.IDS:
			Garage.choose_region(road,id)
			verify(Alps.region_id == id and not road.terrain.active.is_empty(), "Streamed real route for "+id)
		Garage.choose_region(road,"val_sera")
		Garage.choose_region(road,"bad")
		Garage.choose_vehicle(road,"bad")
		verify(Alps.region_id == "val_sera" and road.selected_vehicle == "konkan","Invalid IDs ignored")
		road.start()
		verify("Pause" in Garage.choose_vehicle(road,"nilgiri") and road.selected_vehicle == "konkan","Cannot swap while driving")
		road.handle(KEY_ESCAPE)
		road.sim.lateral = 1.0
		verify("stop" in Garage.choose_region(road,"col_vetro") and Alps.region_id == "val_sera","Cannot travel from paused skid")
		road.sim.lateral = 0.0
		road.menu.mode_select.select(3)
		road._preview_mode(3)
		verify("Start Career" in Garage.choose_vehicle(road,"satpura") and road.pending_purchase == "","Career preview does not authorize purchase")
		road.start()
		road.handle(KEY_ESCAPE)
		verify(road.career.active and road.selected_vehicle == "kaveri","Career enters with owned Kaveri")
		verify("Free Roam" in Garage.choose_region(road,"lago_bruma"),"Career restricted to route")
		Garage.choose_vehicle(road,"konkan")
		verify(road.pending_purchase == "konkan" and road.selected_vehicle == "kaveri","Locked car previews price only")
		var before: int = road.career.wallet
		verify("Select" in Garage.buy_vehicle(road,"nilgiri") and road.career.wallet == before,"Stale purchase cannot debit")
		verify("Need" in Garage.buy_vehicle(road,"konkan") and road.career.wallet == before and not road.career.owned.has("konkan"),"Insufficient balance retained")
		# Wallet fixture only; actual purchase, save writer and subsequent load are production paths.
		road.career.wallet = 390 * road.career.UNIT
		road.sim.yaw_rate = 0.4
		Garage.buy_vehicle(road,"konkan")
		verify(not road.career.owned.has("konkan"),"Cannot spend when car still rotating")
		road.sim.yaw_rate = 0.0
		Garage.buy_vehicle(road,"konkan")
		verify(road.career.credits() == 190.0 and road.selected_vehicle == "konkan","Active career purchase and real simulation")
		Garage.buy_vehicle(road,"konkan")
		verify(road.career.credits() == 190.0,"No repeated debit")
		var loaded = preload("res://m10_career.gd").new()
		verify(loaded.load_profile(profile_path) and loaded.owned.has("konkan") and loaded.credits() == 190.0,"Owned vehicle persists offline")
	road.free()
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(profile_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path + suffix))
	print("GHATLINE_ANDROID_M4_GARAGE_OK %d checks; %d failures" % [checks,errors])
	quit(1 if errors > 0 else 0)
