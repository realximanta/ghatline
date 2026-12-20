extends SceneTree
## Run with a fresh data directory and -- --android-m3 --android-m4.
const ART = preload("res://android_m4_car.gd")
var checks := 0
var bad := 0
func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		push_error(msg)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var scene: Node = load("res://pass.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	if not scene.android_drive or not scene.android_m3_enabled():
		check(false, "test requires M3+M4 mobile flags")
		quit(1)
		return
	var ext: Node3D = scene.m91_exterior
	check(ext.has_node("RallyFinish"), "production entry point must install M4 without test helpers")
	if not ext.has_node("RallyFinish"):
		quit(1)
		return
	var count := ext.get_child_count()
	ART.install(scene)
	check(ext.get_child_count() == count,"install duplicated the trim")
	var shell: MeshInstance3D = ext.get_node("PressedBody")
	var slot: int = shell.mesh.surface_find_by_name("paint")
	check(slot >= 0 and shell.get_surface_override_material(slot) is ShaderMaterial, "lacquer must be fitted to same Kaveri body")
	check(shell.mesh.surface_get_material(slot) is StandardMaterial3D,"must not mutate desktop material cache")
	var skin: MeshInstance3D = scene.m91_door_skin.get_node("DoorShell")
	check(skin.get_surface_override_material(skin.mesh.surface_find_by_name("paint")) == shell.get_surface_override_material(slot), "hinged door should share the same paint")
	var panes: MeshInstance3D = ext.get_node("FixedGlazing")
	check(panes.get_surface_override_material(panes.mesh.surface_find_by_name("glass")) == null, "do not darken front windscreen")
	check(panes.get_surface_override_material(panes.mesh.surface_find_by_name("glass_rear")) is StandardMaterial3D, "rear glass should pick up sky")
	check(ext.get_node("TailLightBlades").material_override == scene.brake_lamps[0], "rear blades need live brake state")
	var blob: MeshInstance3D = ext.get_node("TyreContactShade")
	var mat: StandardMaterial3D = blob.mesh.material
	var map := mat.albedo_texture.get_image()
	check(map.get_width() == 64 and map.get_height() == 128 and map.has_mipmaps(), "small bounded mipmapped contact texture")
	var center := map.get_pixel(32,64).a
	check(map.get_pixel(0,0).a == 0.0 and center > 0.12 and center < 0.22,
		"no rectangular dark border or dense undertray")
	check(map.get_pixel(53,101).a > center * 1.8, "tyre footprint should anchor the wheel")
	check(map.get_pixel(55,68).a < 0.04 and map.get_pixel(32,126).a < 0.04,
		"shadow feathers beneath the cabin and ends before the bumper")
	scene.place(89.0)
	scene.sim.position = scene.Alps.point(89.0,0.0)
	blob.step()
	var before := blob.global_position
	scene.body.position.y += 0.5
	blob.step()
	check(blob.global_position.distance_to(before) < .001 and blob.visible, "suspension heave should not lift road shade")
	scene.set_view()
	check(scene.camera.position.is_equal_approx(Vector3(0,2.12,4.85)) and is_equal_approx(scene.camera.fov,57), "chase view should frame vehicle lower and larger")
	scene.cockpit = true
	scene.set_view()
	blob.step()
	check(not blob.visible and is_equal_approx(scene.camera.fov,68), "cockpit camera should stay original")
	scene.cockpit = false
	scene.sim.position = scene.Alps.point(89.0,20.0)
	blob.step()
	check(not blob.visible, "do not project a floating card on arbitrary hillsides")
	scene.queue_free()
	await process_frame
	if bad == 0: print("GHATLINE_ANDROID_M4_CAR_OK ",checks)
	quit(0 if bad == 0 else 1)
