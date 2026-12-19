extends PanelContainer
signal drive
signal density_changed(level: int)
var traffic_density := OptionButton.new()
var enforcement_switch := CheckButton.new()
const PRESETS := ["Clear", "Rain", "Heavy Rain", "Fog", "Snow", "Auto", "Cloudy"]
const START_HOURS := [6.0, 12.0, 18.0, 0.0]
const DAY_SECONDS := [1440.0, 720.0, 2880.0, 0.0]
var weather_preset := OptionButton.new()
var time_of_day := OptionButton.new()
var day_length := OptionButton.new()
var weather_effects := CheckButton.new()
var launch := Button.new()
var vehicle_select := OptionButton.new()
var mode_select := OptionButton.new()
var trip_select := OptionButton.new()
var buy_vehicle := Button.new()
var mode_hint := Label.new()
var region_select := OptionButton.new()
var access_options := Button.new()
var vehicle_caption: Label
var resolutions := [Vector2i(854,480),Vector2i(960,540),Vector2i(1280,720)]

func _ready() -> void:
	position = Vector2(20,18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0b201ff6")
	style.set_content_margin_all(16)
	style.border_width_top = 3
	style.border_color = Color("bbec96")
	add_theme_stylebox_override("panel",style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",5)
	add_child(box)
	line(box,"01    /    VAL SERA       +       M6",13,"b9e89a")
	line(box,"GHATLINE",32,"fff6e5")
	vehicle_caption = line(box,"Kaveri    /    Val Sera    /    13.2 km    /    Keep right",14,"cfdbd5")
	var options := HBoxContainer.new()
	box.add_child(options)
	options.add_theme_constant_override("separation",16)
	var display_column := VBoxContainer.new()
	var traffic_column := VBoxContainer.new()
	options.add_child(display_column)
	options.add_child(traffic_column)
	_choice(options,"VEHICLE",vehicle_select,["Kaveri · hatchback","Nilgiri · crossover","Satpura · off-road SUV","Konkan · touring hatchback"])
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
	var gameplay := HBoxContainer.new()
	gameplay.add_theme_constant_override("separation",12)
	box.add_child(gameplay)
	_choice(gameplay,"GAME MODE",mode_select,["Free Roam","Road Trip","Off-road","Career","Driving School"])
	_choice(gameplay,"ROAD TRIP",trip_select,["Summit Lookout","Bell village"])
	buy_vehicle.text = "Buy selected car"
	buy_vehicle.hide()
	gameplay.add_child(buy_vehicle)
	mode_hint.add_theme_font_size_override("font_size",12)
	mode_hint.modulate = Color("cfdbd5")
	mode_hint.hide()
	box.add_child(mode_hint)
	_choice(gameplay,"ALPINE REGION",region_select,["Val Sera","Lago Bruma","Col Vetro"])
	var climate := HBoxContainer.new()
	climate.add_theme_constant_override("separation",12)
	box.add_child(climate)
	_choice(climate,"WEATHER",weather_preset,PRESETS)
	_choice(climate,"START TIME",time_of_day,["Dawn · 06:00","Noon · 12:00","Dusk · 18:00","Night · 00:00"])
	time_of_day.select(1)
	time_of_day.allow_reselect = true # Rewind to this start time even after a day has elapsed.
	_choice(climate,"DAY LENGTH",day_length,["24 min","12 min","48 min","Frozen"])
	var full := CheckButton.new()
	full.text = "Fullscreen"
	full.toggled.connect(func(on): get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED)
	var toggles := HBoxContainer.new()
	box.add_child(toggles)
	toggles.add_child(full)
	enforcement_switch.text = "Traffic fines"
	enforcement_switch.button_pressed = true
	toggles.add_child(enforcement_switch)
	weather_effects.text = "Rain / snow FX"
	weather_effects.set_pressed_no_signal(true)
	weather_effects.tooltip_text = "Toggle falling particles. Weather still affects grip, visibility and traffic."
	toggles.add_child(weather_effects)
	access_options.text = "Accessibility…"
	toggles.add_child(access_options)
	launch.text = "Start drive     →"
	launch.custom_minimum_size.y = 42
	launch.pressed.connect(func(): drive.emit())
	launch.add_theme_color_override("font_color",Color("bbec96"))
	box.add_child(launch)
	var leave := Button.new()
	leave.text = "Exit game"
	leave.pressed.connect(func(): get_tree().quit())
	box.add_child(leave)
	# Explicit Tab / Shift+Tab order survives resolution and fullscreen changes.
	var order: Array[Control] = [launch,select,traffic_density,vehicle_select,region_select,mode_select,trip_select,buy_vehicle,weather_preset,time_of_day,day_length,full,enforcement_switch,weather_effects,access_options,leave]
	for i in order.size():
		order[i].focus_next = order[i].get_path_to(order[(i+1)%order.size()])
		order[i].focus_previous = order[i].get_path_to(order[posmod(i-1,order.size())])
	launch.grab_focus()

func _choice(container: Control, title: String, button: OptionButton, items: Array) -> void:
	var column := VBoxContainer.new()
	container.add_child(column)
	line(column,title,12,"b9e89a")
	for item in items:
		button.add_item(item)
	column.add_child(button)

func resize(i: int) -> void:
	get_window().content_scale_size = resolutions[i]
	if get_window().mode == Window.MODE_WINDOWED:
		get_window().size = resolutions[i]

func line(box: Control, value: String, size: int, tint: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size)
	label.modulate = Color(tint)
	box.add_child(label)
	return label
