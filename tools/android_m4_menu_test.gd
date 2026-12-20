extends SceneTree

var checks := 0
var fails := 0
var book: Control
var road: Node
var shell: Control
var press_id := 2

func _initialize() -> void:
	_test.call_deferred()

func check(ok: bool, info: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL mobile menu: ",info)

func touch(point: Vector2, down: bool, cancel := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = press_id
	event.position = point
	event.pressed = down
	event.canceled = cancel
	root.push_input(event,true)

func tap(id: String, cancel := false) -> void:
	var point: Vector2 = book.buttons[id].get_global_rect().get_center()
	touch(point,true)
	touch(point,false,cancel)
	press_id += 1

func _test() -> void:
	root.size = Vector2i(1040,468)
	road = load("res://pass.tscn").instantiate()
	root.add_child(road)
	shell = road.android_touch
	book = shell.get_node_or_null("M4Menu")
	if book == null:
		book = load("res://android_m4_menu.gd").new()
		book.setup(road,shell)
		shell.add_child(book)
	await process_frame
	check(book.is_visible_in_tree() and not road.driving,"visible on launch")
	for viewport in [Vector2i(800,360),Vector2i(1040,468),Vector2i(1280,576)]:
		root.size = viewport
		await process_frame
		for id in ["tab0","tab1","tab2","tab3","prev0","next0","launch"]:
			var rect: Rect2 = book.buttons[id].get_global_rect()
			check(book.get_global_rect().encloses(rect),"%s %s onscreen" % [viewport,id])
		check(not book.buttons.launch.get_global_rect().intersects(book.buttons.next0.get_global_rect()),"separate controls")
	tap("tab1",true)
	check(book.page==0,"cancel leaves prior page")
	tap("tab1")
	check(book.page==1,"raw touch opens garage")
	tap("next0")
	check(road.selected_vehicle!="kaveri","raw button selects a real vehicle")
	tap("prev0")
	check(road.selected_vehicle=="kaveri","return to Kaveri")
	tap("next1")
	check(road.Alps.region_id!="val_sera","real region selection")
	tap("prev1")
	check(road.Alps.region_id=="val_sera","return to original region")
	tap("tab3")
	check(book.page==3 and book.labels.value0.text=="Climate","World tab and climate controls")
	var old_weather: String = book.labels.value1.text
	tap("next1")
	check(book.labels.value1.text!=old_weather,"weather changes from a real tap")
	tap("prev1")
	tap("next0")
	check(book.labels.value0.text=="Road conditions","World road controls reachable")
	var old_traffic: String = book.labels.value2.text
	tap("next2")
	check(book.labels.value2.text!=old_traffic,"traffic control changes")
	tap("prev2")
	tap("tab2")
	var original: int = shell.steering_mode
	tap("next0")
	check(shell.steering_mode!=original,"steering mode changes from Settings")
	tap("prev0")
	check(shell.steering_mode==original,"restores original steering")
	var tier: int = road.android_quality
	tap("next2")
	check(road.android_quality!=tier and shell.quality==road.android_quality,"quality updates actual viewport")
	tap("prev2")
	tap("tab0")
	tap("next0")
	check(book.modes.status().mode=="road_trip" and book.buttons.next1.is_visible_in_tree(),"road trip itinerary reachable")
	tap("next1")
	check(book.modes.status().trip==1,"second itinerary selected")
	tap("launch")
	check(road.driving and road.mode_id=="road_trip" and road.trip_choice==1,"launch through Android raw screen touch")
	check(not book.is_visible_in_tree(),"screen unobstructed when driving")
	road.handle(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(book.is_visible_in_tree(),"pause returns mobile book")
	if fails == 0: print("GHATLINE_ANDROID_M4_MENU_OK ",checks)
	quit(1 if fails else 0)
