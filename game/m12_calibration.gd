extends PanelContainer
## Nonblocking setup overlay. No DLLs, administrator privileges or network.
signal closed
const Rig = preload("res://m12_rig.gd")
const ACTIONS := ["steer","gas","brake","clutch","-1","1","2","3","4","5"]
const TITLES := ["Steering","Accelerator","Brake","Clutch","Reverse","Gear 1","Gear 2","Gear 3","Gear 4","Gear 5"]
var rig: Rig
var editing: Array
var index:=0
var samples:Dictionary={}
var profile:=OptionButton.new()
var action:=OptionButton.new()
var device:=OptionButton.new()
var channel:=OptionButton.new()
var hint:=Label.new()
var readout:=Label.new()
var binding:=Label.new()
var note:=Label.new()
var apply_mapping:=Button.new()
var capture_buttons:Array[Button]=[]
var tuning:Dictionary={}
var mouse:=CheckButton.new()
var save_button:=Button.new()
var timer:=0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back:=StyleBoxFlat.new()
	back.bg_color=Color("11201ffa")
	back.set_content_margin_all(12)
	add_theme_stylebox_override("panel",back)
	var scroll:=ScrollContainer.new()
	add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var title:=Label.new()
	title.text="DRIVER SETUP   /   M12"
	col.add_child(title)
	var row:=HBoxContainer.new()
	col.add_child(row)
	for i in 3: profile.add_item("Rig %d"%(i+1))
	row.add_child(profile)
	for name_ in TITLES: action.add_item(name_)
	row.add_child(action)
	row.add_child(device)
	row.add_child(channel)
	col.add_child(binding)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(readout)
	var snap:=HBoxContainer.new()
	col.add_child(snap)
	for i in 3:
		var b:=Button.new()
		snap.add_child(b)
		capture_buttons.append(b)
		b.pressed.connect(_capture.bind(i))
	apply_mapping.text="Apply binding"
	snap.add_child(apply_mapping)
	apply_mapping.pressed.connect(_apply)
	var clear:=Button.new()
	clear.text="Clear binding"
	snap.add_child(clear)
	clear.pressed.connect(func():
		var a:String=ACTIONS[action.selected]
		editing[index]["axes" if action.selected<4 else "gears"].erase(a)
		_load_action())
	var sliders:=HBoxContainer.new()
	col.add_child(sliders)
	for spec in [["dead","Dead zone",0.0,0.35,0.01],["curve","Steer curve",0.4,2.5,0.05],["range","Steer travel¹",0.2,1.0,0.05],["smooth","Pedal ramp (s)",0.0,1.5,0.05]]:
		var group:=VBoxContainer.new()
		sliders.add_child(group)
		var label:=Label.new()
		label.text=spec[1]
		group.add_child(label)
		var spin:=SpinBox.new()
		spin.min_value=spec[2]
		spin.max_value=spec[3]
		spin.step=spec[4]
		group.add_child(spin)
		tuning[spec[0]]=spin
		spin.value_changed.connect(func(v:float): editing[index][spec[0]]=v)
	mouse.text="Mouse steering (cursor position; RMB still looks)"
	col.add_child(mouse)
	mouse.toggled.connect(func(on:bool): editing[index].mouse=on)
	var legend:=Label.new()
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	legend.text="¹ Fraction of calibrated travel for full lock. F9 while driving arms/disarms low-gain force feedback on a compatible wheel; force is OFF each session. Physical devices must be visible to Godot. Identical device names + GUIDs are not auto-assigned."
	col.add_child(legend)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	var footer:=HBoxContainer.new()
	col.add_child(footer)
	save_button.text="Save and return"
	footer.add_child(save_button)
	save_button.pressed.connect(_save)
	var cancel:=Button.new()
	cancel.text="Cancel"
	footer.add_child(cancel)
	cancel.pressed.connect(_close)
	profile.item_selected.connect(func(i:int):index=i; _load_profile())
	action.item_selected.connect(func(_i:int):_load_action())
	device.item_selected.connect(func(_i:int):samples.clear(); _labels())
	channel.item_selected.connect(func(_i:int):samples.clear(); _labels())
	hide()

func open(with_rig:Rig) -> void:
	rig=with_rig
	editing=rig.profiles.duplicate(true)
	index=rig.slot
	note.text=""
	show()
	profile.select(index)
	refresh_devices()
	_load_profile()
	profile.grab_focus()

func _load_profile() -> void:
	for key in tuning: (tuning[key] as SpinBox).set_value_no_signal(editing[index][key])
	mouse.set_pressed_no_signal(editing[index].mouse)
	_load_action()

func refresh_devices() -> void:
	if not visible or rig==null: return
	device.clear()
	device.add_item("Choose device",0)
	for id in rig.registry:
		var name_:=str(rig.registry[id]).get_slice(" | ",1)
		device.add_item("%s (#%d)"%[name_.left(24), id],int(id)+1)
	device.select(0)
	samples.clear()
	if not editing.is_empty(): _load_action()

func _load_action() -> void:
	var a:String=ACTIONS[maxi(action.selected,0)]
	var axis:=action.selected<4
	channel.clear()
	for n in (JOY_AXIS_MAX if axis else JOY_BUTTON_MAX):
		channel.add_item(("Axis %d" if axis else "Button %d")%n)
	channel.select(0)
	device.select(0)
	samples.clear()
	var b:Dictionary=editing[index]["axes" if axis else "gears"].get(a,{})
	if b.is_empty(): binding.text="Current binding: none"
	else:
		var key:String=b.device
		binding.text="Current binding: %s   /   %s %d"%[key.get_slice(" | ",1),"axis" if axis else "button",int(b.axis if axis else b.button)]
		channel.select(b.axis if axis else b.button)
		for j in range(1,device.item_count):
			if rig.registry.get(device.get_item_id(j)-1,"")==key:
				device.select(j)
				break
		if axis: samples={0:b.a,1:b.b,2:b.c}
	_labels()

func _labels() -> void:
	var steer:=action.selected==0
	var axis:=action.selected<4
	hint.text=("Turn the wheel to each position and record it. Choose the axis that moves in the live readout." if steer else ("Release the pedal and record Rest, then depress it fully and record Full. Reversed axes work naturally." if axis else "Move the lever into this gear; identify the held button from the readout. Leave neutral unassigned."))
	for i in 3:
		capture_buttons[i].visible=axis and (steer or i!=1)
		capture_buttons[i].text=(["Left","Centre","Right"][i] if steer else ["Rest","","Full"][i])+(" ✓" if samples.has(i) else "")
	var id:=device.get_selected_id()-1
	apply_mapping.disabled=not rig.registry.has(id) or (axis and not (samples.has(0) and samples.has(2) and (not steer or samples.has(1))))
	for b in capture_buttons: b.disabled=not rig.registry.has(id)

func _capture(i:int) -> void:
	var id:=device.get_selected_id()-1
	if rig.registry.has(id): record_sample(i,Input.get_joy_axis(id,channel.selected as JoyAxis))

func record_sample(i:int, value:float) -> void:
	samples[i]=value
	_labels()

func _apply() -> void:
	var id:=device.get_selected_id()-1
	if not rig.registry.has(id): return
	var key:String=rig.registry[id]
	if rig.registry.values().count(key)!=1:
		note.text="Ambiguous identical devices; no binding applied. Disconnect the duplicate."
		return
	var a:String=ACTIONS[action.selected]
	if action.selected<4:
		if not samples.has(0) or not samples.has(2) or (a=="steer" and not samples.has(1)): return
		var b:={"device":key,"axis":channel.selected,"a":samples[0],"b":samples.get(1,samples[0]),"c":samples[2]}
		if not Rig.axis_ok(a,b):
			note.text="Travel too small or centre not between limits; record the samples again."
			return
		editing[index].axes[a]=b
	else:
		var b:={"device":key,"button":channel.selected}
		for g in editing[index].gears:
			if g!=a and editing[index].gears[g]==b:
				note.text="That button is already assigned to a gear. Clear the old binding first."
				return
		editing[index].gears[a]=b
	note.text="Binding staged. Save and return to use this rig."
	_load_action()

func _process(dt:float) -> void:
	if not visible or rig==null: return
	timer-=dt
	if timer>0: return
	timer=0.15
	var id:=device.get_selected_id()-1
	if not rig.registry.has(id):
		readout.text="No selected device. Keyboard and mouse remain available."
		return
	var bits:=PackedStringArray()
	if action.selected<4:
		for i in JOY_AXIS_MAX: bits.append("%d:%+.2f"%[i,Input.get_joy_axis(id,i as JoyAxis)])
	else:
		for i in JOY_BUTTON_MAX:
			if Input.is_joy_button_pressed(id,i as JoyButton): bits.append(str(i))
	readout.text=("Axes   " if action.selected<4 else "Held buttons   ")+("none" if bits.is_empty() else "   ".join(bits))

func _save() -> void:
	var old:=rig.profiles
	var old_slot:=rig.slot
	for i in 3: editing[i]=Rig.sanitize(editing[i])
	rig.profiles=editing.duplicate(true)
	rig.use_profile(index)
	var err:=rig.save()
	if err!=OK:
		rig.profiles=old
		rig.use_profile(old_slot)
		note.text="Profile could not be saved: "+error_string(err)
		return
	_close()

func _close() -> void:
	hide()
	closed.emit()
