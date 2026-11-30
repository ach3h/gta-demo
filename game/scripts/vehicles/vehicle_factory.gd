class_name VehicleFactory
extends RefCounted
## Builds configured VehicleController instances. Ids and handling numbers follow
## docs/design/02 §2.2 (compact / taxi / muscle / cruiser / van); legacy aliases
## (sports, sedan, police) are accepted.

const PRESETS := {
	"compact": {"display_name": "街车 Compact", "mass": 900.0, "accel": 260.0, "top_speed": 190.0, "reverse_speed": 70.0, "reverse_accel": 130.0,
		"brake_decel": 420.0, "coast_drag": 60.0, "turn_rate": 200.0, "grip": 7.0, "handbrake_grip": 1.8, "handbrake_decel": 180.0,
		"max_hp": 600.0, "burn_time": 4.0, "explode_radius": 40.0},
	"taxi": {"display_name": "出租车 Taxi", "mass": 1200.0, "accel": 240.0, "top_speed": 210.0, "reverse_speed": 75.0, "reverse_accel": 120.0,
		"brake_decel": 400.0, "coast_drag": 60.0, "turn_rate": 180.0, "grip": 6.5, "handbrake_grip": 1.6, "handbrake_decel": 180.0,
		"max_hp": 800.0, "burn_time": 5.0, "explode_radius": 48.0},
	"muscle": {"display_name": "肌肉跑车 Muscle", "mass": 1300.0, "accel": 320.0, "top_speed": 260.0, "reverse_speed": 80.0, "reverse_accel": 160.0,
		"brake_decel": 440.0, "coast_drag": 50.0, "turn_rate": 170.0, "grip": 5.0, "handbrake_grip": 1.2, "handbrake_decel": 160.0,
		"max_hp": 750.0, "burn_time": 5.0, "explode_radius": 48.0},
	"cruiser": {"display_name": "警车 Cruiser", "mass": 1400.0, "accel": 300.0, "top_speed": 240.0, "reverse_speed": 80.0, "reverse_accel": 150.0,
		"brake_decel": 460.0, "coast_drag": 60.0, "turn_rate": 185.0, "grip": 7.5, "handbrake_grip": 1.8, "handbrake_decel": 180.0,
		"max_hp": 1000.0, "burn_time": 5.0, "explode_radius": 48.0},
	"van": {"display_name": "厢式货车 Van", "mass": 2000.0, "accel": 170.0, "top_speed": 160.0, "reverse_speed": 60.0, "reverse_accel": 85.0,
		"brake_decel": 340.0, "coast_drag": 80.0, "turn_rate": 140.0, "grip": 8.0, "handbrake_grip": 2.2, "handbrake_decel": 220.0,
		"max_hp": 1400.0, "burn_time": 6.0, "explode_radius": 56.0},
	# --- GTA 6 special vehicles (gta6/03 §5.1, re-skins on the shared controller)
	"bus": {"display_name": "公交车 Bus", "mass": 4000.0, "accel": 120.0, "top_speed": 150.0, "reverse_speed": 50.0, "reverse_accel": 70.0,
		"brake_decel": 300.0, "coast_drag": 90.0, "turn_rate": 110.0, "grip": 8.5, "handbrake_grip": 2.4, "handbrake_decel": 220.0,
		"max_hp": 2400.0, "burn_time": 7.0, "explode_radius": 64.0},
	"swat_van": {"display_name": "SWAT 装甲车", "mass": 3000.0, "accel": 200.0, "top_speed": 200.0, "reverse_speed": 70.0, "reverse_accel": 100.0,
		"brake_decel": 380.0, "coast_drag": 70.0, "turn_rate": 140.0, "grip": 8.5, "handbrake_grip": 2.2, "handbrake_decel": 220.0,
		"max_hp": 2200.0, "burn_time": 7.0, "explode_radius": 56.0},
	"armored": {"display_name": "运钞车 Armored", "mass": 3200.0, "accel": 150.0, "top_speed": 170.0, "reverse_speed": 60.0, "reverse_accel": 85.0,
		"brake_decel": 340.0, "coast_drag": 80.0, "turn_rate": 130.0, "grip": 8.5, "handbrake_grip": 2.2, "handbrake_decel": 220.0,
		"max_hp": 2600.0, "burn_time": 7.0, "explode_radius": 56.0},
	"ambulance": {"display_name": "救护车 Ambulance", "mass": 2200.0, "accel": 200.0, "top_speed": 200.0, "reverse_speed": 65.0, "reverse_accel": 95.0,
		"brake_decel": 360.0, "coast_drag": 75.0, "turn_rate": 150.0, "grip": 8.0, "handbrake_grip": 2.0, "handbrake_decel": 210.0,
		"max_hp": 1400.0, "burn_time": 6.0, "explode_radius": 56.0},
	"catering": {"display_name": "餐饮车 Catering", "mass": 2000.0, "accel": 170.0, "top_speed": 160.0, "reverse_speed": 60.0, "reverse_accel": 85.0,
		"brake_decel": 340.0, "coast_drag": 80.0, "turn_rate": 140.0, "grip": 8.0, "handbrake_grip": 2.2, "handbrake_decel": 220.0,
		"max_hp": 1400.0, "burn_time": 6.0, "explode_radius": 56.0},
}
## Police-type ids (siren, police AI, cop seats).
const POLICE_IDS := ["cruiser", "swat_van"]


static func create(id: String, color_variant: int = -1, color: Color = Color(0, 0, 0, 0)) -> VehicleController:
	id = ProceduralSlices.normalize_vehicle_id(id)
	var v := VehicleController.new()
	v.vehicle_id = id
	v.name = id.capitalize()
	v.is_police = POLICE_IDS.has(id)
	v.color_variant = color_variant
	v.body_color = color
	if id == "compact" and color_variant < 0 and color.a == 0.0:
		v.color_variant = randi() % GBAPalette.CAR_COLORS.size()
	var preset: Dictionary = PRESETS.get(id, PRESETS["compact"])
	for key: String in preset:
		v.set(key, preset[key])
	return v
