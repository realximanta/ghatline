extends SceneTree

const Limits = preload("res://speed_limits.gd")
const Alps = preload("res://alps.gd")
var failed := 0

func check(condition: bool, description: String) -> void:
	if not condition:
		printerr("FAIL: ", description)
		failed += 1

func _initialize() -> void:
	var posts := Limits.sign_posts()
	check(posts.size() == 32, "both approaches signed at all 16 transitions")
	for post in posts:
		var s := float(post.station)
		var d := int(post.direction)
		check(Limits.speed_limit(s, d) == post.limit, "sign matches incoming zone at %s dir %d" % [s,d])
		check(Limits.speed_limit(s + 0.01*d, d) == post.limit, "zone after each sign")
		check(Limits.speed_limit(s - 0.01*d, d) != post.limit, "zone before each sign")
		check(Limits.speed_limit(s - Alps.LENGTH, d) == post.limit, "wrapped boundary")
	check(Limits.speed_limit(100.0) == 30, "Larch village")
	check(Limits.speed_limit(1600.0) == 50, "Pass tunnel")
	check(Limits.speed_limit(12001.0) == 70, "positive wrap")
	check(Limits.speed_limit(-1.0, -1) == 70, "negative wrap")
	var hud := Limits.hud_state(100.0, -31.0)
	check(hud.over and hud.limit == 30, "reversing counts by magnitude")
	check(not Limits.hud_state(100.0, 30.0).over, "at limit is not over")
	check(Limits.hud_state(65.0, 0.0, -1).limit == 70, "HUD honors reverse approach")
	if failed == 0:
		print("Speed limits: all boundary, wrap, sign, and HUD checks passed.")
	quit(1 if failed > 0 else 0)
