extends PanelContainer
signal drive
signal density_changed(level: int)
var traffic_density := OptionButton.new()
var enforcement_switch := CheckButton.new()
var launch := Button.new()
var resolutions := [Vector2i(854,480),Vector2i(960,540),Vector2i(1280,720)]

func _ready() -> void:
	position = Vector2(28,36)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0b201ff6")
	style.set_content_margin_all(24)
	style.border_width_top = 3
	style.border_color = Color("bbec96")
	add_theme_stylebox_override("panel",style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",7)
	add_child(box)
	line(box,"01    /    VAL SERA       +       M5",13,"b9e89a")
	line(box,"GHATLINE",36,"fff6e5")
	line(box,"Every road. Every gear. Every journey.",14,"e4e7dc")
	line(box,"\nKaveri  1.0    /    Indian compact    /    RHD\n13.2 km    •    5-speed manual    •    Keep right",14,"cfdbd5")
	var options := HBoxContainer.new()
	box.add_child(options)
	options.add_theme_constant_override("separation",16)
	var display_column := VBoxContainer.new()
	var traffic_column := VBoxContainer.new()
	options.add_child(display_column)
	options.add_child(traffic_column)
	line(display_column,"RESOLUTION",12,"b9e89a")
	line(traffic_column,"TRAFFIC DENSITY",12,"b9e89a")
	var select := OptionButton.new()
	for size in resolutions:
		select.add_item("%d  ×  %d" % [size.x,size.y])
	select.item_selected.connect(resize)
	display_column.add_child(select)
	for density in ["Off", "Light", "Normal", "Busy"]:
		traffic_density.add_item(density)
	traffic_density.select(1)
	traffic_density.item_selected.connect(func(level: int): density_changed.emit(level))
	traffic_column.add_child(traffic_density)
	var full := CheckButton.new()
	full.text = "Fullscreen"
	full.toggled.connect(func(on): get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED)
	var toggles := HBoxContainer.new()
	box.add_child(toggles)
	toggles.add_child(full)
	enforcement_switch.text = "Traffic fines"
	enforcement_switch.button_pressed = true
	toggles.add_child(enforcement_switch)
	launch.text = "Start drive     →"
	launch.custom_minimum_size.y = 42
	launch.pressed.connect(func(): drive.emit())
	launch.add_theme_color_override("font_color",Color("bbec96"))
	box.add_child(launch)
	var leave := Button.new()
	leave.text = "Exit game"
	leave.pressed.connect(func(): get_tree().quit())
	box.add_child(leave)
	launch.grab_focus()

func resize(i: int) -> void:
	get_window().content_scale_size = resolutions[i]
	if get_window().mode == Window.MODE_WINDOWED:
		get_window().size = resolutions[i]

func line(box: Control, value: String, size: int, tint: String) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size)
	label.modulate = Color(tint)
	box.add_child(label)
