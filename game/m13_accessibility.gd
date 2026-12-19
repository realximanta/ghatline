extends Node
## Optional presentation controls. Neither option modifies the vehicle solver,
## weather grip, camera choice, or the driver's existing bindings.
const FILE := "user://accessibility.json"
var steady := false
var large := false
var steady_check := CheckButton.new()
var large_check := CheckButton.new()
var dialog := AcceptDialog.new()
var anchor := Node3D.new()
var file := FILE
var scene
var _button: Button

func bind(game, button: Button, path := FILE) -> void:
	scene=game; _button=button; file=path
	load_preferences()
	anchor.name="SteadyChaseMount"
	scene.add_child(anchor)
	dialog.title="Accessibility"
	dialog.exclusive=true
	dialog.transient=true
	dialog.get_ok_button().text="Back"
	scene.menu.add_child(dialog)
	var layout:=VBoxContainer.new()
	dialog.add_child(layout)
	steady_check.text="Steady chase camera"
	steady_check.tooltip_text="Follow the road without the suspension roll or bounce. Cockpit and bonnet stay attached to the car."
	large_check.text="Larger road and on-foot text"
	large_check.tooltip_text="Enlarge speed limits, weather, rule warnings and walking prompts."
	layout.add_child(steady_check); layout.add_child(large_check)
	steady_check.set_pressed_no_signal(steady); large_check.set_pressed_no_signal(large)
	steady_check.toggled.connect(func(on:bool):
		steady=on; update_view(); save_preferences())
	large_check.toggled.connect(func(on:bool):
		large=on; apply_text(); save_preferences())
	button.pressed.connect(func():
		dialog.popup_centered(Vector2i(335,155)); steady_check.grab_focus())
	dialog.visibility_changed.connect(func():
		if not dialog.visible and is_instance_valid(_button) and _button.is_visible_in_tree(): _button.grab_focus())
	apply_text(); update_view()

func load_preferences() -> void:
	steady=false; large=false
	if not FileAccess.file_exists(file): return
	var f:=FileAccess.open(file,FileAccess.READ)
	if f==null or f.get_length()>1024: return
	var json:=JSON.new()
	if json.parse(f.get_as_text())!=OK or not json.data is Dictionary: return
	var data:Dictionary=json.data
	if data.get("version")!=1: return
	if data.get("steady") is bool: steady=data.steady
	if data.get("large") is bool: large=data.large

func save_preferences() -> void:
	var f:=FileAccess.open(file,FileAccess.WRITE)
	if f!=null: f.store_string(JSON.stringify({"version":1,"steady":steady,"large":large}))

func apply_text() -> void:
	scene.road_hud_text.add_theme_font_size_override("font_size",18 if large else 13)
	scene.walk_hud.add_theme_font_size_override("font_size",20 if large else 16)

func update_view() -> void:
	if not is_instance_valid(scene) or not is_instance_valid(scene.camera): return
	var cam:Camera3D=scene.camera
	var enabled:bool=steady and not scene.cockpit and not scene.bonnet
	if enabled:
		# The camera's own look-around rotation and offsets stay local to its
		# mount. Stabilize only the body transform, keeping road grade and yaw.
		var base_y:float=scene.body.position.y-scene.sim.heave+scene.sim.pitch*1.2
		anchor.position=Vector3(scene.body.position.x,base_y,scene.body.position.z)
		anchor.basis=Basis.from_euler(Vector3(scene.sim.grade,scene.sim.yaw,0.0)).scaled_local(scene.body.scale)
		if cam.get_parent()!=anchor:
			var active:=cam.current
			cam.reparent(anchor,false)
			if active: cam.make_current()
			anchor.reset_physics_interpolation()
	elif cam.get_parent()==anchor:
		var active:=cam.current
		cam.reparent(scene.body,false)
		if active: cam.make_current()

func dispose() -> void:
	# Both nodes are owned by the same pass scene; no orphan floats between
	# sessions. This method intentionally does not save unless an option changed.
	scene=null
