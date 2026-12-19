extends RefCounted
## Two generations protect banked Road Trip and Off-road checkpoints. A failed
## save may lose the latest stamp, never the last valid generation. Local data
## is JSON only; a newer or unrecognizable store is never silently replaced.
const Objectives = preload("res://m10_objectives.gd")
const LIMIT := 16384
const MAX_GENERATION := 1000000000
const ROUTES := {"road_trip/0": true, "road_trip/1": true, "off_road/0": true}
var warning := ""
var path := ""
var legacy := ""
var _generation := 0
var _last := ""
var _records := {}
var _locked := false
var _repair := false

func _key(mode: String, trip: int) -> String:
	return "%s/%d" % [mode,trip]

func _finite_int(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and float(value)>=low and float(value)<=high

func _normalized(key: String, snapshot: Variant) -> Dictionary:
	if not ROUTES.has(key) or not snapshot is Dictionary: return {}
	if not _finite_int(snapshot.get("v"),1,1): return {}
	var objective := Objectives.new()
	if not objective.restore(snapshot) or _key(objective.mode_id,objective.trip_id)!=key: return {}
	return objective.snapshot()

func _read_text(file: String) -> String:
	var f := FileAccess.open(file,FileAccess.READ)
	if f==null or f.get_length()==0 or f.get_length()>LIMIT: return ""
	return f.get_as_text()

func _read_slot(file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(_read_text(file))!=OK or not json.data is Dictionary: return {}
	var data: Dictionary=json.data
	if _finite_int(data.get("version"),2,MAX_GENERATION): return {"future":true}
	if not _finite_int(data.get("version"),1,1) or not _finite_int(data.get("generation"),1,MAX_GENERATION): return {}
	var routes: Variant=data.get("routes")
	if not routes is Dictionary or routes.is_empty() or routes.size()>ROUTES.size(): return {}
	var clean := {}
	for key: String in routes:
		var value := _normalized(key,routes[key])
		if value.is_empty(): return {}
		clean[key]=value
	return {"generation":int(data.generation),"routes":clean}

# Parse only the bounded ConfigFile subset emitted by M10: section headers and
# JSON dictionaries (possibly multiline). Never deserialize arbitrary Variants.
func _read_legacy() -> bool:
	var text := _read_text(legacy)
	if text.is_empty(): return false
	var section := ""
	var key := ""
	var body := ""
	var cleaned := {}
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty(): continue
		if key.is_empty():
			if line in ["[road_trip]","[off_road]"]:
				section=line.trim_prefix("[").trim_suffix("]")
				continue
			var pair := line.split("=",true,1)
			if pair.size()!=2 or not pair[0] in ["0","1"] or section.is_empty(): return false
			key=section+"/"+pair[0]; body=pair[1].strip_edges()
			if not ROUTES.has(key) or cleaned.has(key) or not body.begins_with("{"): return false
		else:
			body+="\n"+line
		if body.ends_with("}"):
			var json := JSON.new()
			if json.parse(body)!=OK: return false
			var value:= _normalized(key,json.data)
			if value.is_empty(): return false
			cleaned[key]=value
			key=""; body=""
	if not key.is_empty() or cleaned.is_empty(): return false
	_records=cleaned
	return true

func open(save_path := "user://trip-progress.json", old_path := "user://m10_trip.cfg") -> bool:
	path=save_path; legacy=old_path; _generation=0; _records={}; _last=""; _locked=false; _repair=false; warning=""
	var broken := false
	for file: String in [path,path+".bak"]:
		if not FileAccess.file_exists(file): continue
		var data := _read_slot(file)
		if data.has("future"):
			_locked=true; _records={}; warning="Newer trip save found. Files left unchanged."; return false
		if data.is_empty():
			broken=true
		elif int(data.generation)>_generation:
			_records=data.routes; _generation=data.generation; _last=file
	if broken and _last.is_empty():
		_locked=true; warning="Trip saves unreadable. Files left unchanged."; return false
	if broken:
		_repair=true; warning="Trip progress recovered from the surviving save."
	if _last.is_empty() and FileAccess.file_exists(legacy) and not _read_legacy():
		_locked=true; warning="Older trip save unreadable. File left unchanged."; return false
	return true

func checkpoint(mode: String, trip: int) -> Dictionary:
	return _records.get(_key(mode,trip),{}).duplicate(true)

func write(snapshot: Dictionary) -> bool:
	if _locked or path.is_empty(): return false
	if not snapshot.get("mode") is String or not _finite_int(snapshot.get("trip"),0,1): return false
	var key:=_key(snapshot.mode,int(snapshot.trip))
	var value:=_normalized(key,snapshot)
	if value.is_empty(): return false
	if not _repair and _generation>0 and _records.get(key)==value: return true
	if _generation>=MAX_GENERATION:
		warning="Trip save generation limit reached."; return false
	var next:=_records.duplicate(true)
	next[key]=value
	var target:=path+".bak" if _last==path else path
	var pending:=target+".tmp"
	var payload:=JSON.stringify({"version":1,"generation":_generation+1,"routes":next})
	var file:=FileAccess.open(pending,FileAccess.WRITE)
	if file==null:
		warning="Trip progress could not be saved."; return false
	file.store_string(payload); file.flush()
	var err:=file.get_error()
	file.close()
	var validated:=_read_slot(pending)
	if err!=OK or validated.get("generation",0)!=_generation+1 or validated.get("routes")!=next:
		warning="Trip save verification failed."; return false
	var src:=ProjectSettings.globalize_path(pending)
	var dst:=ProjectSettings.globalize_path(target)
	err=DirAccess.rename_absolute(src,dst)
	# Windows may decline rename over a stale destination. Never unlink the
	# surviving good slot. Losing all power here still leaves that slot valid.
	if err!=OK and not _last.is_empty() and target!=_last and FileAccess.file_exists(target):
		if DirAccess.remove_absolute(dst)==OK: err=DirAccess.rename_absolute(src,dst)
	if err!=OK:
		warning="Trip save could not be committed."; return false
	_generation+=1; _last=target; _records=next; _repair=false; warning=""
	return true
