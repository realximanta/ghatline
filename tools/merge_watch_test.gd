extends SceneTree
const A=preload("res://alps.gd")
const J=preload("res://junctions.gd")
const L=preload("res://junction_layout.gd")
const W=preload("res://merge_watch.gd")
const E=preload("res://enforcement.gd")
var bad := 0

func expect(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		bad+=1
	else:
		print("PASS ", label)

func drive(dir: int, from_minor: bool, occupied: bool, recover: bool) -> void:
	var w:=W.new()
	var e:=E.new()
	var mark:float = L.YIELD_HIGH if dir==1 else L.YIELD_LOW
	var merge:float = L.MERGE_HIGH if dir==1 else L.MERGE_LOW
	var s := mark-dir*2
	var x := func(at: float) -> float: return A.spur(at)+dir*2.15 if from_minor else dir*2.15
	var notices:=0
	var early:=0
	for i in int(absf(merge-mark))+6:
		var cur := s+dir
		var prev := A.point(s,x.call(s))
		var now := A.point(cur,x.call(cur))
		var events:=w.at_merge(prev,now,J.player_approaches(prev,now))
		var conflicts: Dictionary={}
		for ev in events:
			if ev.kind=="yield" and ev.crossed:
				notices+=1
				conflicts[ev.id]=occupied
				if (merge-cur)*dir>1.0: early+=1
		e.step(1.0/60.0,15,50, events,0.0,Callable(),conflicts)
		if recover and (cur-mark)*dir>2.0:
			w.reset()
		s=cur
	expect(early==0,"no fine at advance sign in direction %d" % dir)
	expect(notices==(1 if from_minor and not recover else 0),"eligible crossings, side %d minor %s recovery %s" % [dir,from_minor,recover])
	expect(e.violation_count==(1 if occupied and from_minor and not recover else 0),"actual conflict: dir %d minor %s busy %s recovery %s" % [dir,from_minor,occupied,recover])

func _initialize() -> void:
	for dir in [-1,1]:
		drive(dir,true,true,false)
		drive(dir,true,false,false)
		drive(dir,false,true,false)
		drive(dir,true,true,true)
	print("MERGE_WATCH_RESULT ",bad)
	quit(1 if bad else 0)
