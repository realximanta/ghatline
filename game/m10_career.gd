extends RefCounted
## Offline single-player economy. 1 credit = 1000 ledger units. The reader takes
## the newest valid generation of two independent slots; the current valid slot
## is never replaced by a half-written file. The file contains JSON data only.
const Alps = preload("res://alps.gd")
const VERSION := 1
const UNIT := 1000
const START := 100 * UNIT
const LIMIT := 1000000000
const MAX_BYTES := 16384
const PRICES := {"kaveri":0,"nilgiri":280,"satpura":430,"konkan":200}
const FARES := {"mira":["larch","larch_petrol",60],"luca":["bell","pine_petrol",120]}
const AWARDS := ["road_trip","off_road","driving_school"]
const DEPOTS := [120.0,380.0,1040.0]
const DEPOT_NAMES := ["Larch village","Larch petrol","Lake viaduct"]
const ROUTES := [[0,1,70],[1,2,100],[2,0,145]]

var active := false
var generation := 0
var wallet := START
var jobs := 0
var services := 0
var total_fine_units := 0
var fuel_paid_units := 0
var owned := {"kaveri":true}
var rides := {}
var awards := {}
var garage := {}
var note := ""
var save_warning := ""
var _path := ""
var _last_slot := ""
var _locked := false
var _dirty := false
var _clock := 0.0
var _fine_seen := 0
var _rider := ""
var _loaded := false
var _armed := false
var _from_last := Vector3.ZERO
var _have_last := false
var _travel := 0.0
var _fee_remainder := 0.0

func _defaults() -> void:
	generation=0; wallet=START; jobs=0; services=0; total_fine_units=0; fuel_paid_units=0
	owned={"kaveri":true}; rides={}; awards={}; garage={}; _last_slot=""; _locked=false
	active=false; _dirty=false; _clock=0; _fee_remainder=0; note=""; save_warning=""
	interrupt_trip()

func _snapshot() -> Dictionary:
	return {"version":VERSION,"generation":generation,"wallet":wallet,"jobs":jobs,"services":services,
		"fines":total_fine_units,"fuel":fuel_paid_units,"owned":owned.duplicate(),"rides":rides.duplicate(),
		"awards":awards.duplicate(),"garage":garage.duplicate(true),"fuel_fraction":_fee_remainder}

func _integer(v: Variant, low: int, high: int) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and float(v)==floor(float(v)) and float(v)>=float(low) and float(v)<=float(high)

func _flags_ok(data: Variant, keys: Array) -> bool:
	if not data is Dictionary or data.size()>keys.size():
		return false
	for k in data:
		if not k in keys or not data[k] is bool or not data[k]:
			return false
	return true

func _valid(d: Dictionary) -> bool:
	for k in ["generation","wallet","jobs","services","fines","fuel"]:
		if not _integer(d.get(k),-LIMIT if k=="wallet" else 0,LIMIT):
			return false
	var f: Variant=d.get("fuel_fraction",0.0)
	if not _garage_ok(d.get("garage",{}),d.get("owned")):
		return false
	if not (f is float or f is int) or not is_finite(float(f)) or float(f)<0 or float(f)>=1.0:
		return false
	return _integer(d.get("version"),VERSION,VERSION) and _flags_ok(d.get("owned"),PRICES.keys()) and d.owned.has("kaveri") and _flags_ok(d.get("rides"),FARES.keys()) and _flags_ok(d.get("awards"),AWARDS)

func _number(v:Variant, lo:float, hi:float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

func _garage_ok(value:Variant, ownership:Variant) -> bool:
	if not value is Dictionary or not ownership is Dictionary or value.size()>PRICES.size(): return false
	for id in value:
		if not PRICES.has(id) or not ownership.has(id) or not value[id] is Dictionary: return false
		var v:Dictionary=value[id]
		for k in ["battery","wear","oil","damage","flood_exposure"]:
			if not _number(v.get(k),0.0,1.0): return false
		if not _number(v.get("fuel"),0,200) or not _number(v.get("odometer"),0,1.0e10) or not _number(v.get("coolant"),-60,300) or not _number(v.get("dry_remaining"),0,120):
			return false
		if not v.get("flooded") is bool or not v.get("assist") is bool: return false
		for key in ["air","tread","temp","punctured","suspension","pressure"]:
			var arr:Variant=v.get(key)
			if not arr is Array or arr.size()!=4: return false
			for element in arr:
				if key=="punctured":
					if not element is bool: return false
				elif key=="temp":
					if not _number(element,-60,200): return false
				elif key=="pressure":
					if not _number(element,0,1000): return false
				elif not _number(element,0,1):
					return false
	return true

## Capture at a station/vehicle swap, pause, and a bounded background checkpoint.
## Only owned Career cars are serialized. Never serialize executable Variant objects.
func park_vehicle(id:String, engine, tyres, ford, fuel_l:float, odometer_m:float) -> bool:
	if not active or not owned.has(id): return false
	var v:Dictionary={"fuel":fuel_l,"odometer":odometer_m,"battery":engine.battery_soc,
		"coolant":engine.coolant_c,"wear":engine.wear,"oil":engine.oil_condition,
		"damage":tyres.body_damage,"air":tyres._air.duplicate(),"tread":tyres.wear.duplicate(),
		"temp":tyres.temperature_c.duplicate(),"punctured":tyres.punctured.duplicate(),
		"suspension":tyres.suspension_damage.duplicate(),"pressure":tyres.pressure_kpa.duplicate(),
		"flooded":ford.flooded,"flood_exposure":ford.flood_exposure,"assist":ford.traction_assist,
		"dry_remaining":ford.dry_remaining}
	if not _garage_ok({id:v},owned): return false
	if not garage.has(id) or garage[id]!=v: garage[id]=v; _dirty=true
	return true

## Restore by value into the active simulation, never instantiate save-supplied types.
## The caller must configure this car's tank, pressure, redline and battery first.
func restore_vehicle(id:String, engine, tyres, ford, nav, kit) -> bool:
	if not active or not owned.has(id): return false
	if not garage.has(id):
		# Free Roam remains an independent sandbox, not a free fuel/repair source.
		engine.battery_soc=0.90; engine.coolant_c=20.0; engine.wear=0.0; engine.oil_condition=1.0
		tyres.repair(); ford.recover(); ford.traction_assist=false
		nav.fuel=float(nav.tank_capacity)*0.60; kit.odometer=0.0
		return true
	var v:Dictionary=garage[id]
	if not _garage_ok({id:v},owned): return false
	engine.battery_soc=v.battery; engine.coolant_c=v.coolant; engine.wear=v.wear; engine.oil_condition=v.oil
	tyres.body_damage=v.damage
	for i in 4:
		tyres._air[i]=float(v.air[i]); tyres.wear[i]=float(v.tread[i]); tyres.temperature_c[i]=float(v.temp[i])
		tyres.punctured[i]=bool(v.punctured[i]); tyres.suspension_damage[i]=float(v.suspension[i]); tyres.pressure_kpa[i]=float(v.pressure[i])
	ford.flooded=v.flooded; ford.flood_exposure=v.flood_exposure; ford.dry_remaining=v.dry_remaining; ford.traction_assist=v.assist
	nav.fuel=clampf(float(v.fuel),0,float(nav.tank_capacity)); kit.odometer=float(v.odometer)
	return true

func _read(file: String) -> Dictionary:
	var f:=FileAccess.open(file,FileAccess.READ)
	if f==null or f.get_length()>MAX_BYTES:
		return {}
	var j:=JSON.new()
	if j.parse(f.get_as_text())!=OK or not j.data is Dictionary:
		return {}
	var d:Dictionary=j.data
	if _integer(d.get("version"),VERSION+1,LIMIT):
		return {"future":true}
	# First shipped schema. Future readers should migrate here before validation;
	# old clients never replace a save from a newer version.
	return d if _valid(d) else {}

func load_profile(path: String="user://m10_career.json") -> bool:
	if _loaded and _dirty and not save_now():
		return false
	_defaults()
	_path=path; _loaded=true
	var chosen:Dictionary={}
	var invalid:=false
	for file in [_path,_path+".bak"]:
		if not FileAccess.file_exists(file):
			continue
		var d:=_read(file)
		if d.has("future"):
			_locked=true
			save_warning="Newer career save: not overwritten."
			return false
		if d.is_empty():
			invalid=true
		elif chosen.is_empty() or int(d.generation)>int(chosen.generation):
			chosen=d; _last_slot=file
	if chosen.is_empty():
		if invalid:
			_locked=true
			save_warning="Career files unreadable; originals preserved. Using temporary progress."
		return not invalid
	generation=int(chosen.generation); wallet=int(chosen.wallet); jobs=int(chosen.jobs)
	services=int(chosen.services); total_fine_units=int(chosen.fines); fuel_paid_units=int(chosen.fuel)
	owned=chosen.owned; rides=chosen.rides; awards=chosen.awards; garage=chosen.get("garage",{}); _fee_remainder=float(chosen.get("fuel_fraction",0))
	if invalid:
		save_warning="Recovered career from the surviving save."
	return true

func save_now() -> bool:
	if _locked or not _loaded:
		return false
	if not _dirty and generation>0:
		return true
	if generation>=LIMIT:
		save_warning="Career save generation limit reached."
		return false
	var target:=_path+".bak" if _last_slot==_path else _path
	var pending:=target+".tmp"
	var d:=_snapshot()
	d.generation=generation+1
	var f:=FileAccess.open(pending,FileAccess.WRITE)
	if f==null:
		save_warning="Can't write career save."; return false
	var payload:=JSON.stringify(d, "", true, true)
	f.store_string(payload); f.flush()
	var err:=f.get_error()
	f.close()
	var check:=_read(pending)
	if err!=OK or not _valid(check) or FileAccess.get_file_as_string(pending)!=payload:
		save_warning="Career save write could not be verified."; return false
	var src:=ProjectSettings.globalize_path(pending)
	var dst:=ProjectSettings.globalize_path(target)
	err=DirAccess.rename_absolute(src,dst)
	# Some Windows filesystems cannot rename over an existing destination.
	# The alternate slot remains intact while the stale generation is replaced.
	if err!=OK and not _last_slot.is_empty() and target!=_last_slot and FileAccess.file_exists(target):
		if DirAccess.remove_absolute(dst)==OK:
			err=DirAccess.rename_absolute(src,dst)
	if err!=OK:
		save_warning="Can't rotate career save."; return false
	generation=int(d.generation); _last_slot=target; _dirty=false; _clock=0; save_warning=""
	return true

func tick(dt:float) -> void:
	if _dirty and is_finite(dt) and dt>0 and not _locked:
		_clock+=minf(dt,1)
		if _clock>=3.0:
			if not save_now():
				_clock=0.0 # Retry later, not every frame.

func set_active(is_career:bool, fine_total:int=0) -> void:
	if active and not is_career and _dirty:
		save_now()
	if active!=is_career:
		interrupt_trip()
	active=is_career; _fine_seen=maxi(fine_total,0)

func credits() -> float:
	return float(wallet)/float(UNIT)

func price(id:String) -> int:
	return int(PRICES.get(id,-1))

func can_drive(id:String) -> bool:
	return PRICES.has(id) and (not active or owned.has(id))

func purchase_vehicle(id:String) -> bool:
	if not active or not PRICES.has(id): return false
	if owned.has(id): return true
	var cost:=price(id)*UNIT
	if wallet<cost:
		note="Need %d cr to own %s."%[price(id),id.capitalize()]; return false
	wallet-=cost; owned[id]=true; note="%s purchased."%id.capitalize(); _dirty=true; save_now()
	return true

func buy_fuel(litres:float) -> float:
	if not is_finite(litres) or litres<=0 or litres>200: return 0.0
	if not active: return litres
	# Charge the exact delivered quantity, carrying sub-millicredit fractions.
	var due:=litres*2.0*UNIT+_fee_remainder
	var whole:=floori(due)
	_fee_remainder=due-whole
	wallet=maxi(-LIMIT,wallet-whole); fuel_paid_units=mini(LIMIT,fuel_paid_units+whole)
	_dirty=true
	return litres

func pay_service() -> bool:
	if not active: return true
	wallet=maxi(-LIMIT,wallet-15*UNIT); services=mini(services+1,LIMIT)
	note="Service: 15 cr (tab available)."; _dirty=true; save_now()
	return true

func observe_fines(total:int) -> void:
	if total<0: return
	var change:=total-_fine_seen
	_fine_seen=total
	if not active or change<=0: return
	var amount:=mini(change,LIMIT/UNIT)*UNIT
	total_fine_units=mini(LIMIT,total_fine_units+amount); wallet=maxi(-LIMIT,wallet-amount)
	note="Citation: %d cr."%change; _dirty=true; save_now()

func boarded(id:String, stop:String) -> void:
	if active and FARES.has(id) and FARES[id][0]==stop and not rides.has(id):
		_rider=id

func alighted(id:String, stop:String) -> void:
	if not active or _rider!=id or not FARES.has(id) or FARES[id][1]!=stop or rides.has(id): return
	_rider=""; rides[id]=true
	var payout:=int(FARES[id][2]); wallet=mini(LIMIT,wallet+payout*UNIT)
	note="Passenger fare: +%d cr."%payout; _dirty=true; save_now()

func record_completion(id:String) -> bool:
	if not id in AWARDS or awards.has(id): return false
	awards[id]=true; _dirty=true; save_now(); return true

func interrupt_trip() -> void:
	_armed=false; _travel=0; _have_last=false; _rider=""

func record_drive(dt:float,speed_mps:float,station:float,pos:Vector3,seated:bool) -> void:
	if not active: return
	if not seated:
		_have_last=false
		return # The passenger pickup requires exiting the vehicle; don't drop the fare.
	if not pos.is_finite() or not is_finite(dt) or not is_finite(speed_mps) or not is_finite(station) or dt<=0 or dt>0.5:
		interrupt_trip(); return
	var gap:=pos.distance_to(_from_last) if _have_last else 0.0
	_from_last=pos; _have_last=true
	if gap>maxf(2.0,(absf(speed_mps)+4.0)*dt*1.5):
		interrupt_trip(); return
	var route:Array=ROUTES[jobs%ROUTES.size()]
	var from:float=DEPOTS[route[0]]
	var to:float=DEPOTS[route[1]]
	var stopped:=absf(speed_mps)<0.8 and absf(Alps.offset_at(pos,station))<=24.0
	if not _armed:
		if stopped and absf(station-from)<=12.0:
			_armed=true; _travel=0.0; note="Courier parcel on board."
		return
	if absf(speed_mps)>0.3: _travel+=gap
	if stopped and absf(station-to)<=12.0 and _travel>=absf(to-from)*0.72:
		jobs=mini(LIMIT,jobs+1); wallet=mini(LIMIT,wallet+int(route[2])*UNIT); _armed=false; _travel=0.0
		note="Parcel delivered: +%d cr."%int(route[2]); _dirty=true; save_now()

func summary() -> String:
	var route:Array=ROUTES[jobs%ROUTES.size()]
	var i:int=route[1] if _armed else route[0]
	var action:="Deliver" if _armed else "Collect"
	var balance:="%.1f cr"%credits() if wallet>=0 else "Tab %.1f cr"%-credits()
	var msg:="Career  |  %s  |  %s parcel: stop at %s (%d m)."%[balance,action,DEPOT_NAMES[i],roundi(DEPOTS[i])]
	if not save_warning.is_empty(): msg+="  /  "+save_warning
	return msg
