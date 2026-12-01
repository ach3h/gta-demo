class_name NightLights
extends CanvasLayer
## gta6/05 P1 V2 + V3: lightweight night glow, no Light2D. A separate CanvasLayer that follows
## the camera (follow_viewport_enabled) so the world's CanvasModulate does not darken it;
## every sprite uses GlowTextures.add_material() (BLEND_MODE_ADD, unshaded).
## Pools (on-screen budget 40 ADD sprites, Q2):
##   cones   <= 10  headlight cones on the cars nearest the screen centre (dusk / night, driven,
##                  not wrecked), local (+15, 0) rotating with the car
##   tails   <=  8  2 per car (4 cars): 0.55 x headlights normally, 1.0 braking, white reversing
##   sirens  <=  4  police light bars: red / blue frames at the siren phase (0.35 by day)
##   statics <= 18  street lamps along the road graph, building neon overlays (manifest
##                  building_glow at their layer_index, following the stack perspective) and
##                  warm windows / shop neon (热铅枪械、闪色喷漆铺 ...), nearest first
## Strength follows DayNightCycle.glow_factor() (19:00 fade in / 05:00 fade out) and
## headlight_factor(); "夜景特效 关" hides the whole layer.

const CONES_MAX := 10
const TAILS_MAX := 8
const SIRENS_MAX := 4
const STATICS_MAX := 18
const BUDGET := CONES_MAX + TAILS_MAX + SIRENS_MAX + STATICS_MAX
const LAMP_SPACING := 112.0
const LAMP_SIDE := 36.0
const TAIL_NORMAL := 0.55
const REVERSE_COLOR := Color8(0xf2, 0xf0, 0xe6)

var cycle: DayNightCycle
var city: CityMap
var root: Node2D
var cones: Array[Sprite2D] = []
var tails: Array[Sprite2D] = []
var sirens: Array[Sprite2D] = []
var statics: Array[Sprite2D] = []
## [{pos, tex, kind, color, scale, building (Building or null), layer}]
var static_lights: Array[Dictionary] = []
var _static_pick: Array[Dictionary] = []
var _pick_timer: float = 0.0
## Test / perf counters (visible sprites last frame).
var visible_counts: Dictionary = {"cones": 0, "tails": 0, "sirens": 0, "statics": 0}
var lit_vehicles: Array[VehicleController] = []


func _init() -> void:
	layer = 1
	follow_viewport_enabled = true
	name = "NightGlow"


func _ready() -> void:
	root = Node2D.new()
	root.name = "Glow"
	add_child(root)
	for i in CONES_MAX:
		cones.append(_sprite("headlight_cone", Vector2(-2, -16), false))
	for i in TAILS_MAX:
		tails.append(_sprite("taillight_glow", Vector2.ZERO, true))
	for i in SIRENS_MAX:
		var s := _sprite("siren_glow_sheet", Vector2.ZERO, true)
		s.hframes = 2
		sirens.append(s)
	for i in STATICS_MAX:
		statics.append(_sprite("streetlight_glow", Vector2.ZERO, true))


func _sprite(tex_id: String, ofs: Vector2, centered: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = GlowTextures.get_texture(tex_id)
	s.material = GlowTextures.add_material()
	s.centered = centered
	s.offset = ofs
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.visible = false
	root.add_child(s)
	return s


func setup(map: CityMap, day_night: DayNightCycle) -> void:
	city = map
	cycle = day_night
	build_static_lights()


func build_static_lights() -> void:
	static_lights.clear()
	if city == null:
		return
	# street lamps: both sidewalks of every road segment, staggered every LAMP_SPACING px
	var done := {}
	for a: String in city.road_graph:
		for n: Variant in city.road_graph[a].get("next", []):
			var b := String(n)
			if not city.road_graph.has(b):
				continue
			var key := a + "|" + b if a < b else b + "|" + a
			if done.has(key):
				continue
			done[key] = true
			var pa := Vector2(city.road_graph[a]["position"])
			var pb := Vector2(city.road_graph[b]["position"])
			var seg := pb - pa
			var length := seg.length()
			if length < 48.0:
				continue
			var dir := seg / length
			var side := dir.orthogonal()
			var count := int(length / LAMP_SPACING)
			for i in count:
				var t := (float(i) + 0.5) * LAMP_SPACING
				var s := 1.0 if i % 2 == 0 else -1.0
				var p := pa + dir * t + side * LAMP_SIDE * s
				if city.is_passable(city.world_to_cell(p), false) and not city.is_road(city.world_to_cell(p)):
					static_lights.append({"pos": p, "tex": GlowTextures.get_texture("streetlight_glow"), "kind": "lamp", "color": Color(1, 1, 1, 0.8), "scale": 1.0})
	# buildings: art neon overlays, otherwise warm windows on landmarks / shop fronts
	for node in get_tree().get_nodes_in_group(Building.GROUP):
		var b := node as Building
		if b == null:
			continue
		var art_id := String(ArtLibrary.MANIFEST_ALIASES.get(b.building_id, b.building_id))
		var glow := GlowTextures.building_glow(art_id) if b.uses_art else null
		if glow:
			static_lights.append({"pos": b.global_position, "tex": glow, "kind": "neon", "color": Color.WHITE,
				"scale": b.art_scale, "building": b, "layer": GlowTextures.building_glow_layer(art_id)})
		elif b.landmark_id != "" or b.building_id in ["shop_a", "gas_shop", "rooftop_bar", "y_hotel", "spray", "clinic"]:
			var tint := Color(1, 0.85, 0.7, 0.85)
			match b.building_id:
				"y_hotel": tint = Color(UIStyle.MIAMI_CYAN, 0.9)
				"rooftop_bar", "spray": tint = Color(UIStyle.NEON_PINK, 0.9)
			static_lights.append({"pos": b.global_position + Vector2(0, b.footprint.y * 0.5 - 4.0), "tex": GlowTextures.get_texture("window_warm_glow"),
				"kind": "window", "color": tint, "scale": 2.0, "building": b, "layer": 0})
	for node in get_tree().get_nodes_in_group(AmmuNation.GROUP):
		var gs := node as Node2D
		static_lights.append({"pos": gs.global_position, "tex": GlowTextures.get_texture("window_warm_glow"), "kind": "neon",
			"color": Color(GBAPalette.RED_L, 1.0), "scale": 2.0})
	for node in get_tree().get_nodes_in_group(SprayShop.GROUP):
		var sp := node as Node2D
		static_lights.append({"pos": sp.global_position, "tex": GlowTextures.get_texture("window_warm_glow"), "kind": "neon",
			"color": Color(UIStyle.NEON_PINK, 1.0), "scale": 2.0})


func view_rect() -> Rect2:
	var vp := get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	var r := vp.get_visible_rect()
	return Rect2(inv * r.position, inv.basis_xform(r.size)).abs()


func _physics_process(delta: float) -> void:
	if cycle == null:
		return
	visible = GameSettings.night_fx
	if not visible:
		_hide_all()
		return
	var g := cycle.glow_factor()
	var h := cycle.headlight_factor()
	var view := view_rect()
	var center := view.get_center()
	_update_vehicles(view.grow(48.0), center, g, h)
	_pick_timer -= delta
	if _pick_timer <= 0.0:
		_pick_timer = 0.2
		_pick_statics(view.grow(64.0), center)
	_update_statics(g)


func _hide_all() -> void:
	for arr: Array[Sprite2D] in [cones, tails, sirens, statics]:
		for s in arr:
			s.visible = false
	for k: String in visible_counts:
		visible_counts[k] = 0


func _update_vehicles(view: Rect2, center: Vector2, g: float, h: float) -> void:
	var cars: Array[VehicleController] = []
	for node in get_tree().get_nodes_in_group(VehicleController.GROUP):
		var v := node as VehicleController
		if v and v.is_inside_tree() and view.has_point(v.global_position) and not v.is_destroyed() and v.damage_stage < VehicleController.DamageStage.BURNING:
			cars.append(v)
	cars.sort_custom(func(a: VehicleController, b: VehicleController) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	lit_vehicles.clear()
	var ci := 0
	var ti := 0
	var si := 0
	for v in cars:
		var driven := v.driver_mode != VehicleController.DriverMode.NONE
		var half := v.size.x * 0.5
		var fwd := v.get_forward()
		if driven and h > 0.01 and ci < CONES_MAX:
			var c := cones[ci]
			c.global_position = v.global_position + fwd * (half - 1.0)
			c.rotation = v.rotation
			c.modulate = Color(1, 1, 1, h)
			c.visible = true
			ci += 1
			lit_vehicles.append(v)
		var light := v.light_state()
		var a := TAIL_NORMAL * h if driven else 0.0
		var col := Color.WHITE
		if light == "brake":
			a = maxf(a, 1.0 if h > 0.01 else 0.7)
		elif light == "reverse":
			a = maxf(a, 0.85)
			col = REVERSE_COLOR
		if a > 0.01 and ti + 1 < TAILS_MAX:
			for s in [-1.0, 1.0]:
				var t := tails[ti]
				t.global_position = v.global_position + (-fwd * (half - 1.0)) + fwd.orthogonal() * 4.0 * s
				t.modulate = Color(col, a)
				t.visible = true
				ti += 1
		if v.is_police and v.siren_on and si < SIRENS_MAX:
			var sp := sirens[si]
			sp.global_position = v.global_position + Vector2(0, -9)
			sp.frame = maxi(0, v.get_siren_phase())
			sp.modulate = Color(1, 1, 1, 0.35 + 0.65 * g)
			sp.visible = true
			si += 1
	for i in range(ci, CONES_MAX):
		cones[i].visible = false
	for i in range(ti, TAILS_MAX):
		tails[i].visible = false
	for i in range(si, SIRENS_MAX):
		sirens[i].visible = false
	visible_counts["cones"] = ci
	visible_counts["tails"] = ti
	visible_counts["sirens"] = si


func _pick_statics(view: Rect2, center: Vector2) -> void:
	_static_pick.clear()
	for l in static_lights:
		var b: Variant = l.get("building")
		if b != null and not is_instance_valid(b):
			continue
		if view.has_point(Vector2(l["pos"])):
			_static_pick.append(l)
	_static_pick.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a["pos"]).distance_squared_to(center) < Vector2(b["pos"]).distance_squared_to(center))
	if _static_pick.size() > STATICS_MAX:
		_static_pick.resize(STATICS_MAX)


func _update_statics(g: float) -> void:
	var n := 0
	if g > 0.01:
		for l in _static_pick:
			var s := statics[n]
			var pos := Vector2(l["pos"])
			var b := l.get("building") as Building
			s.rotation = 0.0
			if b and is_instance_valid(b) and b.stack:
				var st := b.stack
				var hgt := float(int(l.get("layer", 0))) * st.layer_spacing
				pos += st.get_layer_offset(hgt, b.global_position - st.get_camera_center())
				if String(l["kind"]) == "neon":
					s.rotation = st.stack_rotation
			s.texture = l["tex"]
			s.global_position = pos
			s.scale = Vector2.ONE * float(l.get("scale", 1.0))
			var c: Color = l["color"]
			s.modulate = Color(c, c.a * g)
			s.visible = true
			n += 1
			if n >= STATICS_MAX:
				break
	for i in range(n, STATICS_MAX):
		statics[i].visible = false
	visible_counts["statics"] = n


func total_visible() -> int:
	var t := 0
	for k: String in visible_counts:
		t += int(visible_counts[k])
	return t


func static_alpha() -> float:
	## Brightness of the nearest visible static glow (tests: rises with the night factor).
	for s in statics:
		if s.visible:
			return s.modulate.a
	return 0.0
