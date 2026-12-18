extends SceneTree
const Effect := preload("res://precipitation.gd")
var checked := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		printerr("FAIL precipitation: ",label)
func _run() -> void:
	var fx := Effect.new()
	var cam := Camera3D.new()
	root.add_child(cam)
	root.add_child(fx)
	check(fx.get_child_count()==2,"two draw batches")
	check(not fx.rain_batch.visible and not fx.snow_batch.visible,"starts dry")
	fx.update_weather(0.1,cam,2.0,-1.0)
	check(fx.rain_batch.multimesh.visible_instance_count==Effect.RAIN_CAP and fx.rain_batch.visible,"bounded rain")
	check(not fx.snow_batch.visible,"negative snow clamped")
	fx.update_weather(0.1,cam,0.5,0.5)
	check(fx.rain_batch.multimesh.visible_instance_count==Effect.RAIN_CAP/2,"mixed rain density")
	check(fx.snow_batch.multimesh.visible_instance_count==Effect.SNOW_CAP/2,"mixed snow density")
	check(fx.rain_batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and fx.snow_batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no shadows")
	var saved := fx.elapsed
	fx.update_weather(10.0,cam,1.0,1.0,false)
	check(fx.elapsed==saved and not fx.rain_batch.visible and not fx.snow_batch.visible,"pause hides + freezes")
	cam.position = Vector3(-15005,550,24007)
	fx.update_weather(15.0,cam,0,1)
	check(fx.global_position.is_equal_approx(cam.global_position),"follows recovered camera")
	check(fx.elapsed-saved<=0.201,"no resume time jump")
	check(fx.snow_batch.visible and not fx.rain_batch.visible,"resumes correct kind")
	check(fx.snow_batch.multimesh.visible_instance_count==Effect.SNOW_CAP,"bounded snow")
	var mat := fx.snow_batch.material_override as ShaderMaterial
	var off: Vector3 = mat.get_shader_parameter("camera_offset")
	check(off.x>=0 and off.x<Effect.SPAN.x and off.z>=0 and off.z<Effect.SPAN.z,"small wrapped coordinates")
	var pool_id := fx.rain_batch.multimesh.get_instance_id()
	for i in 120:
		fx.update_weather(1.0/60,cam,0.7,0.6)
	check(fx.get_child_count()==2 and fx.rain_batch.multimesh.get_instance_id()==pool_id,"fixed pool reused")
	fx.set_enabled(false)
	check(not fx.rain_batch.visible and not fx.snow_batch.visible,"settings off immediately")
	fx.update_weather(0.1,cam,1,1)
	check(not fx.rain_batch.visible,"off cannot be reactivated by tick")
	fx.set_enabled(true)
	fx.update_weather(0.1,cam,1,0)
	check(fx.rain_batch.visible,"re-enabled")
	fx.update_weather(0.1,null,1,1)
	check(not fx.rain_batch.visible and not fx.snow_batch.visible,"camera lost")
	fx.update_weather(0.1,cam,0,0)
	check(fx.rain_batch.multimesh.visible_instance_count==0 and fx.snow_batch.multimesh.visible_instance_count==0,"clear consumes no draws")
	print("PRECIPITATION_PASS %d/%d" % [checked-failed, checked])
	quit(1 if failed else 0)
