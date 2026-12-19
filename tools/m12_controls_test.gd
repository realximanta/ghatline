extends SceneTree
const Rig = preload("res://m12_rig.gd")
const Motion = preload("res://motion.gd")
const W := "wheel_guid | Wheel"
const P := "pedals_guid | Pedals"
const H := "shifter_guid | Shifter"
var checks := 0
var failures:=0
var axes:Dictionary={}
var buttons:Dictionary={}
func expect(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func axis(id:int,n:int)->float: return axes.get(Vector2i(id,n),0.0)
func btn(id:int,n:int)->bool: return buttons.get(Vector2i(id,n),false)
func wheel(source:String=W)->Dictionary: return {"device":source,"axis":0,"a":-0.94,"b":0.1,"c":0.84}
func pedal(source:String, n:int, rest:float, full:float)->Dictionary: return {"device":source,"axis":n,"a":rest,"b":rest,"c":full}
func gear(source:String,n:int)->Dictionary: return {"device":source,"button":n}
func _initialize()->void: run.call_deferred()
func run()->void:
	var rig:=Rig.new()
	var prof:=rig.current()
	prof.axes={"steer":wheel(),"gas":pedal(P,1,1,-1),"brake":pedal(P,2,-1,1),"clutch":pedal(P,3,0,1)}
	prof.gears={"1":gear(H,2),"2":gear(H,3),"-1":gear(H,0)}
	rig.set_devices({2:W,4:P,7:H,1:"pad"})
	expect(rig.fallback_pad()==1 and rig.steering_device()==2,"one pad remains untouched by the rig")
	axes={Vector2i(2,0):0.1,Vector2i(4,1):1.0,Vector2i(4,2):-1.0}
	var f:=rig.sample(axis,btn)
	expect(f.steer==0.0 and f.gas==0.0 and f.brake==0.0 and f.clutch==0.0 and f.gate==0,"calibrated rest / neutral")
	axes[Vector2i(2,0)]=-0.94; axes[Vector2i(4,1)]=-1.0
	axes[Vector2i(4,2)]=1; axes[Vector2i(4,3)]=1
	f=rig.sample(axis,btn)
	expect(f.steer==1 and f.gas==1 and f.brake==1 and f.clutch==1,"independent, mixed polarity pedals")
	axes[Vector2i(2,0)]=0.84
	expect(rig.sample(axis,btn).steer==-1,"right is negative in existing solver")
	axes[Vector2i(2,0)]=0.11
	expect(rig.sample(axis,btn).steer==0,"asymmetric centre deadzone")
	expect(not Rig.axis_ok("steer",pedal(P,0,0,0)),"zero span not accepted")
	var same_side:=wheel(); same_side.b=-1
	expect(not Rig.axis_ok("steer",same_side),"centre outside signed span rejected")
	var bad:=wheel(); bad.c=NAN
	expect(not Rig.axis_ok("steer",bad),"non-finite calibration rejected")
	expect(Rig.sanitize({"axes":{"steer":bad},"curve":INF}).axes.is_empty(),"malformed file fails to default")
	var cfg:=Rig.sanitize({"gears":{"1":gear(H,2),"2":gear(H,2)}})
	expect(cfg.gears.size()==1,"duplicate gate rejected")
	buttons[Vector2i(7,3)]=true
	var sim:=Motion.new(); sim.assist=true; sim.gear=1
	rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==1,"held gear on connect is not selected")
	buttons.clear(); rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==0,"returning shifter to neutral synchronizes safely")
	buttons[Vector2i(7,3)]=true; rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==2,"engaged H gate reaches existing gearbox")
	buttons[Vector2i(7,2)]=true; rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==2 and not rig.gate_ready,"overlap is not treated as neutral or a shift")
	buttons.clear(); rig.select_gate(sim,rig.sample(axis,btn).gate)
	sim.assist=false;sim.clutch=1
	buttons[Vector2i(7,2)]=true; rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==0,"clutch interlock not bypassed")
	sim.clutch=0; rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==0,"a rejected shift must be reselected")
	buttons.clear(); rig.select_gate(sim,rig.sample(axis,btn).gate)
	buttons[Vector2i(7,2)]=true; rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==1,"clutch down permits deliberate selection")
	buttons.clear();rig.select_gate(sim,0);sim.speed=12
	buttons[Vector2i(7,0)]=true;rig.select_gate(sim,rig.sample(axis,btn).gate)
	expect(sim.gear==0,"reverse lockout while moving forward")
	rig.set_devices({5:W,3:P,1:"pad"})
	expect(rig.sample(axis,btn).gate==Rig.UNAVAILABLE and rig.steering_device()==5,"unplugged shifter cannot issue neutral / re-enumeration works")
	rig.set_devices({2:W,5:W,3:P,7:H,1:"pad"})
	expect(rig.steering_device()==-1 and rig.reserved.has(2) and rig.reserved.has(5),"ambiguous wheel cannot move or arm; not treated as legacy pad")
	rig.use_profile(1)
	expect(rig.current().axes.is_empty() and not rig.current().mouse,"profile isolation")
	rig.current().smooth=0.5
	expect(is_equal_approx(rig.smooth_keys(1,1,0.1).x,0.2),"optional keyboard ramp")
	rig.use_profile(0)
	expect(rig.smooth_keys(1,0,0.1)==Vector2(1,0),"default keyboard unchanged")
	var path:="user://m12-test-"+str(Time.get_ticks_usec())+".cfg"
	expect(rig.save(path)==OK,"writes versioned profile")
	var reread:=Rig.new(); reread.restore(path)
	expect(reread.profiles==rig.profiles and reread.slot==0,"profile round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var scene = load("res://pass.tscn").instantiate()
	scene.rig.storage_path=path
	root.add_child(scene)
	scene.set_process(false);scene.set_physics_process(false)
	expect(scene.menu.visible and not scene.rig_setup.visible,"normal launch unaffected")
	scene.rig_button.pressed.emit()
	expect(scene.rig_setup.visible and not scene.menu.visible and not scene.driving,"actual menu opens calibration without starting drive")
	var ui=scene.rig_setup
	scene.rig.set_devices({2:W,4:P})
	ui.refresh_devices()
	ui.device.select(1)
	ui.record_sample(0,-1);ui.record_sample(1,0);ui.record_sample(2,1)
	ui.apply_mapping.pressed.emit()
	expect(ui.editing[ui.index].axes.has("steer"),"visible record/apply controls produce valid binding")
	ui._close()
	expect(scene.rig.current().axes.is_empty() and scene.menu.visible,"cancel restores old profile / menu")
	scene.rig_button.pressed.emit()
	ui.profile.select(2);ui.profile.item_selected.emit(2)
	ui.mouse.button_pressed=true
	ui.save_button.pressed.emit()
	expect(scene.rig.slot==2 and scene.rig.current().mouse and scene.menu.visible,"save plus switching profile actually applied")
	scene.menu.launch.pressed.emit()
	expect(scene.driving and not ui.visible,"user can drive after returning from setup")
	scene.handle(KEY_F9)
	expect(not scene.rig_armed,"unmapped wheel refuses feedback")
	scene.handle(KEY_ESCAPE)
	expect(not scene.driving and not scene.rig_armed,"pausing disarms")
	# Feed real Godot joypad events into the playable fixed-step input sampler.
	scene.rig.profiles[0]=prof
	scene.rig.use_profile(0)
	scene.rig.set_devices({2:W,4:P,7:H})
	scene.menu.launch.pressed.emit()
	axis_event(2,0,0.84);axis_event(4,1,-1.0);axis_event(4,2,-1.0);axis_event(4,3,0.0)
	expect(is_equal_approx(Input.get_joy_axis(2,0),0.84),"synthesized axis is visible to the actual Godot input backend")
	for i in 14: scene._physics_process(1.0/60.0)
	expect(scene.sim.rack< -0.01 and scene.sim.throttle>0.5,"actual wheel + gas input move steering rack and throttle")
	axis_event(4,2,1.0)
	scene._physics_process(1.0/60.0)
	expect(scene.braking>0.99,"brake pedal reaches actual lamp and solver path")
	var ev:=InputEventJoypadButton.new()
	ev.button_index=3;ev.pressed=true;ev.device=7
	Input.parse_input_event(ev);Input.flush_buffered_events()
	scene._physics_process(1.0/60.0)
	expect(scene.sim.gear==2,"actual H contact selects second without triggering stock gamepad buttons")
	var released:=ev.duplicate() as InputEventJoypadButton
	released.pressed=false
	Input.parse_input_event(released);Input.flush_buffered_events()
	scene._physics_process(1.0/60.0)
	expect(scene.sim.gear==0,"actual release returns to neutral")
	scene.rig.set_devices({})
	for i in 24:scene._physics_process(1.0/60.0)
	expect(scene.sim.rack==0 and scene.sim.throttle==0 and scene.braking==0,"disconnected inputs no longer drive solver")
	scene.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await process_frame
	print("M12 controls: %d/%d checks"%[checks-failures, checks])
	if failures==0: print("GHATLINE_M12_CONTROLS_PASS")
	quit(int(failures>0))


func axis_event(id:int,n:int,reading:float)->void:
	var ev:=InputEventJoypadMotion.new()
	ev.device=id
	ev.axis=n as JoyAxis
	ev.axis_value=reading
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
