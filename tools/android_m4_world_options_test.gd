extends SceneTree
## Run with a fresh XDG_DATA_HOME. Use the production driving scene, weather,
## instanced precipitation and traffic simulation rather than stubs.
const W := preload("res://android_m4_world_options.gd")
var checks := 0
var failed := false
func _initialize() -> void:
	run.call_deferred()
func expect(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error(why)
func run() -> void:
	var road = load("res://pass.tscn").instantiate()
	root.add_child(road)
	await process_frame
	W.restore(road)
	expect(W.snapshot(road).size()==6,"world menu covers six options")
	expect(W.snapshot(road).weather=="Clear" and W.snapshot(road).time=="16:30" and W.snapshot(road).day=="Frozen","first launch Alpine afternoon")
	expect(road.traffic.density==1 and road.traffic.cars.size()>0 and road.enforcement.enabled,"light traffic with live AI and road fines")
	expect(not road.precipitation.enabled and is_equal_approx(road.precipitation.budget,0.50),"balanced particles preset")
	expect(W.particle_budget(0)==0.25 and W.particle_budget(2)==0.75,"tier budget")
	W.cycle(road,"weather")
	expect(road.weather.preset=="Rain" and road.weather.wetness>0.6 and road.weather.visibility_m<420.0,"live rain and surface physics")
	W.cycle(road,"particles")
	road.precipitation.update_weather(0.1,road.camera,1.0,0.0,true)
	expect(road.precipitation.rain_batch.multimesh.visible_instance_count==96,"balanced visible rain pool")
	W.cycle(road,"particles")
	expect(not road.precipitation.enabled and road.weather.wetness>0.6,"effects off preserves wet grip")
	for i in 6: W.cycle(road,"weather")
	expect(road.weather.preset=="Clear","all seven original weather presets cycle")
	W.cycle(road,"time")
	expect(W.snapshot(road).time=="18:00","dusk")
	W.cycle(road,"day")
	road.weather.tick(0.25)
	expect(road.weather.day_length_s==1440.0 and road.weather.hour>18,"day clock advances")
	W.cycle(road,"traffic")
	expect(road.traffic.cars.size()==road.traffic.COUNTS[2],"active traffic model repopulated")
	W.cycle(road,"fines")
	expect(not road.enforcement.enabled and not road._free_fines,"optional free roam fines")
	road.menu.mode_select.select(3)
	road.start()
	expect(road.mode_id=="career" and road.enforcement.enabled,"career mandatory enforcement")
	var weather_before: String = road.weather.preset
	expect(W.cycle(road,"weather").begins_with("Pause") and road.weather.preset==weather_before,"no hidden changes while driving")
	road.handle(KEY_ESCAPE)
	expect(W.cycle(road,"fines").contains("locked") and road.enforcement.enabled,"cannot drop career rules from pause")
	expect(W.cycle(road,"traffic").contains("locked") and road.traffic.density==2,"cannot clear career traffic from pause")
	road.menu.mode_select.select(0)
	road.start()
	road.handle(KEY_ESCAPE)
	expect(not road.enforcement.enabled,"free roam preference restored after career")
	expect(road.select_region("lago_bruma"),"switch to exploration region")
	expect(W.snapshot(road).traffic=="Val Sera only" and W.cycle(road,"traffic").contains("Val Sera") and road.traffic.density==0,"no fictitious expansion traffic")
	expect(road.select_region("val_sera") and road.traffic.density==2,"traffic restored on return")
	road.queue_free()
	await process_frame
	await process_frame
	var second = load("res://pass.tscn").instantiate()
	root.add_child(second)
	await process_frame
	W.restore(second)
	expect(W.snapshot(second).time=="18:00" and W.snapshot(second).day=="24 min" and W.snapshot(second).traffic=="Normal" and not second.enforcement.enabled,"M4 preferences survive fresh scene")
	second.queue_free()
	await process_frame
	if not failed: print("GHATLINE_ANDROID_M4_WORLD_OPTIONS_OK ",checks)
	quit(1 if failed else 0)
