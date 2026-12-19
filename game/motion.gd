extends "res://dynamics.gd"

var surface := "Dry"
var record: FileAccess
var sample := 0

func update_surface(center: float) -> void:
	var wet := fposmod(-position.z,1200.0)
	if absf(position.x-center)>4.5:
		surface = "Grass"
		grip = 0.39
	elif wet>=500 and wet<800:
		surface = "Wet"
		grip = 0.52
	else:
		surface = "Dry"
		grip = 0.95
	bumps = surface != "Grass"

func toggle_log() -> void:
	if record:
		record.close()
		record = null
	else:
		record = FileAccess.open("user://drive-%d.csv" % Time.get_ticks_msec(),FileAccess.WRITE)
		if record:
			sample = 0
			record.store_line("time_s,x_m,z_m,speed_m_s,yaw_rad,rpm,gear,clutch,torque_Nm,grip,pitch_rad,roll_rad,FL_N,FR_N,RL_N,RR_N,FL_slip,FR_slip,RL_slip,RR_slip")

func log_tick() -> void:
	if record:
		sample += 1
		if sample % 3 == 0:
			var row := [sample/60.0,position.x,position.z,speed,yaw,rpm,gear,clutch,transferred,grip,pitch,roll]+normal+slip
			record.store_csv_line(PackedStringArray(row))
			if sample % 60 == 0:
				record.flush()
