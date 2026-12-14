extends Node3D

const WALK_SPEED := 5.2
const SPRINT_SPEED := 8.8
const FLY_SPEED := 12.5
const JUMP_VELOCITY := 6.5
const GRAVITY := 18.5
const MAX_GLB_COLLIDERS := 3000

var _session := {
	"world_name": "Bole Starter Plaza & Cafe",
	"world_path": "",
	"world_format": "BUILTIN",
	"worlds_dir": "",
	"player_name": "Explorer",
	"shirt_hex": "#10B981",
	"pants_hex": "#1E293B",
	"skin_hex": "#C68642"
}

var _world_root: Node3D
var _sun: DirectionalLight3D
var _world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial

var _player: CharacterBody3D
var _avatar_root: Node3D
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D
var _left_leg: MeshInstance3D
var _right_leg: MeshInstance3D
var _cam_pivot: Node3D
var _cam: Camera3D

var _cam_yaw := 0.0
var _cam_pitch := -0.28
var _cam_dist := 4.8
var _fly_mode := false
var _is_night := false
var _is_sitting := false
var _dance_mode := false
var _wave_timer := 0.0
var _walk_phase := 0.0
var _spawn_pos := Vector3(0.0, 2.5, 9.0)
var _pending_spawn_raycast := false
var _raycast_target_xz := Vector2.ZERO
var _raycast_top_y := 80.0

var _seats: Array = []
var _active_seat_pos := Vector3.ZERO

var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _cam_index := -1
var _cam_last := Vector2.ZERO

var _status_label: Label
var _fly_btn: Button
var _time_btn: Button
var _sit_btn: Button
var _dance_btn: Button
var _zoom_btn: Button
var _joy_knob: ColorRect
var _joy_base: ColorRect

func _ready() -> void:
	print("TERRA_LOG: v0.2 _ready start")
	_read_session()
	_setup_atmosphere()
	_setup_hud()
	_setup_player()
	_load_active_world()
	print("TERRA_LOG: v0.2 _ready done")

func _read_session() -> void:
	if Engine.has_singleton("TerraBridge"):
		var bridge = Engine.get_singleton("TerraBridge")
		var raw: String = str(bridge.getSessionJson())
		var parsed = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			for k in parsed.keys():
				_session[k] = parsed[k]

func _safe_color(hex_val: Variant, fallback: Color) -> Color:
	var s: String = str(hex_val)
	if s.is_valid_html_color():
		return Color.html(s)
	return fallback

func _vec3_from(val: Variant, fallback: Vector3) -> Vector3:
	if typeof(val) == TYPE_ARRAY:
		var arr: Array = val
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback

func _setup_atmosphere() -> void:
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_sun = get_node_or_null("Sun") as DirectionalLight3D

	if _world_env and _world_env.environment and _world_env.environment.sky:
		_sky_mat = _world_env.environment.sky.sky_material as ProceduralSkyMaterial

	if _sky_mat == null:
		_sky_mat = ProceduralSkyMaterial.new()
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.75
		if _world_env == null:
			_world_env = WorldEnvironment.new()
			add_child(_world_env)
		_world_env.environment = env

	if _sun == null:
		_sun = DirectionalLight3D.new()
		_sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
		add_child(_sun)

	_sun.shadow_enabled = false
	_apply_day_night()

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

func _apply_day_night() -> void:
	if _is_night:
		_sky_mat.sky_top_color = Color(0.03, 0.05, 0.14)
		_sky_mat.sky_horizon_color = Color(0.10, 0.13, 0.28)
		_sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.07)
		_sun.light_energy = 0.45
		_sun.light_color = Color(0.65, 0.78, 1.0)
		_world_env.environment.ambient_light_energy = 0.50
	else:
		_sky_mat.sky_top_color = Color(0.19, 0.52, 0.92)
		_sky_mat.sky_horizon_color = Color(0.68, 0.84, 0.96)
		_sky_mat.ground_bottom_color = Color(0.18, 0.22, 0.25)
		_sun.light_energy = 1.25
		_sun.light_color = Color(1.0, 0.97, 0.90)
		_world_env.environment.ambient_light_energy = 0.75

	if _time_btn:
		_time_btn.text = "Day" if _is_night else "Night"

func _setup_player() -> void:
	_player = CharacterBody3D.new()
	_player.position = _spawn_pos
	add_child(_player)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	_player.add_child(col)

	_avatar_root = Node3D.new()
	_player.add_child(_avatar_root)

	var shirt_col := _safe_color(_session.get("shirt_hex", "#10B981"), Color(0.06, 0.72, 0.50))
	var pants_col := _safe_color(_session.get("pants_hex", "#1E293B"), Color(0.12, 0.16, 0.23))
	var skin_col := _safe_color(_session.get("skin_hex", "#C68642"), Color(0.78, 0.53, 0.26))

	_avatar_root.add_child(_make_body_part(Vector3(0.46, 0.62, 0.26), Vector3(0, 1.06, 0), shirt_col))
	_avatar_root.add_child(_make_body_part(Vector3(0.34, 0.34, 0.34), Vector3(0, 1.58, 0), skin_col))
	_avatar_root.add_child(_make_body_part(Vector3(0.30, 0.08, 0.06), Vector3(0, 1.60, -0.16), Color(0.08, 0.1, 0.14)))

	_left_arm = _make_body_part(Vector3(0.15, 0.56, 0.15), Vector3(-0.33, 1.06, 0), shirt_col)
	_right_arm = _make_body_part(Vector3(0.15, 0.56, 0.15), Vector3(0.33, 1.06, 0), shirt_col)
	_left_leg = _make_body_part(Vector3(0.18, 0.66, 0.18), Vector3(-0.12, 0.35, 0), pants_col)
	_right_leg = _make_body_part(Vector3(0.18, 0.66, 0.18), Vector3(0.12, 0.35, 0), pants_col)

	_avatar_root.add_child(_left_arm)
	_avatar_root.add_child(_right_arm)
	_avatar_root.add_child(_left_leg)
	_avatar_root.add_child(_right_leg)

	var name_tag := Label3D.new()
	name_tag.text = str(_session.get("player_name", "Explorer"))
	name_tag.position = Vector3(0.0, 2.08, 0.0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 34
	name_tag.outline_size = 8
	_avatar_root.add_child(name_tag)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.45, 0.0)
	_player.add_child(_cam_pivot)

	_cam = Camera3D.new()
	_cam.position = Vector3(0.0, 0.6, _cam_dist)
	_cam.far = 650.0
	_cam_pivot.add_child(_cam)
	_cam.make_current()

	var fallback_cam := get_node_or_null("FallbackCamera") as Camera3D
	if fallback_cam:
		fallback_cam.queue_free()

func _make_body_part(sz: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.7
	box.material = mat
	mi.mesh = box
	mi.position = pos
	return mi

func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(20, 18)
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_panel.add_child(top_hbox)

	_status_label = Label.new()
	_status_label.text = "  " + str(_session.get("world_name", "Terra")) + "  "
	_status_label.add_theme_font_size_override("font_size", 19)
	top_hbox.add_child(_status_label)

	var actions := HBoxContainer.new()
	actions.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	actions.offset_left = -450
	actions.offset_top = 18
	actions.offset_right = -20
	actions.offset_bottom = 72
	actions.add_theme_constant_override("separation", 8)
	root.add_child(actions)

	_zoom_btn = _make_hud_btn("Zoom", _on_zoom_pressed)
	actions.add_child(_zoom_btn)

	_time_btn = _make_hud_btn("Night", _on_time_pressed)
	actions.add_child(_time_btn)

	_fly_btn = _make_hud_btn("Walk", _on_fly_pressed)
	actions.add_child(_fly_btn)

	var exit_btn := _make_hud_btn("Exit", _on_exit_pressed)
	actions.add_child(exit_btn)

	var right_btns := HBoxContainer.new()
	right_btns.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_btns.offset_left = -470
	right_btns.offset_top = -104
	right_btns.offset_right = -24
	right_btns.offset_bottom = -28
	right_btns.add_theme_constant_override("separation", 10)
	root.add_child(right_btns)

	_sit_btn = _make_hud_btn("Sit", _on_sit_pressed)
	_sit_btn.custom_minimum_size = Vector2(92, 66)
	_sit_btn.visible = false
	right_btns.add_child(_sit_btn)

	_dance_btn = _make_hud_btn("Dance", _on_dance_pressed)
	_dance_btn.custom_minimum_size = Vector2(96, 66)
	right_btns.add_child(_dance_btn)

	var wave_btn := _make_hud_btn("Wave", _on_wave_pressed)
	wave_btn.custom_minimum_size = Vector2(96, 66)
	right_btns.add_child(wave_btn)

	var jump_btn := _make_hud_btn("Jump", _on_jump_pressed)
	jump_btn.custom_minimum_size = Vector2(96, 66)
	right_btns.add_child(jump_btn)

	_joy_base = ColorRect.new()
	_joy_base.color = Color(1, 1, 1, 0.16)
	_joy_base.size = Vector2(124, 124)
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 40
	_joy_base.offset_top = -158
	_joy_base.offset_right = 164
	_joy_base.offset_bottom = -34
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_joy_base)

	_joy_knob = ColorRect.new()
	_joy_knob.color = Color(0.06, 0.72, 0.50, 0.88)
	_joy_knob.size = Vector2(48, 48)
	_joy_knob.position = Vector2(38, 38)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(_joy_knob)

func _make_hud_btn(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(88, 48)
	btn.add_theme_font_size_override("font_size", 17)
	btn.pressed.connect(cb)
	return btn

func _on_zoom_pressed() -> void:
	if _cam_dist < 5.5:
		_cam_dist = 8.5
	elif _cam_dist < 10.0:
		_cam_dist = 13.5
	else:
		_cam_dist = 4.6
	_cam.position.z = _cam_dist

func _on_time_pressed() -> void:
	_is_night = not _is_night
	_apply_day_night()

func _on_fly_pressed() -> void:
	_is_sitting = false
	_fly_mode = not _fly_mode
	_fly_btn.text = "Fly" if _fly_mode else "Walk"
	_player.velocity = Vector3.ZERO

func _on_exit_pressed() -> void:
	if Engine.has_singleton("TerraBridge"):
		Engine.get_singleton("TerraBridge").exitWorld()
	else:
		get_tree().quit()

func _on_wave_pressed() -> void:
	_dance_mode = false
	_wave_timer = 1.6

func _on_dance_pressed() -> void:
	_is_sitting = false
	_dance_mode = not _dance_mode
	_dance_btn.text = "Stop" if _dance_mode else "Dance"

func _on_sit_pressed() -> void:
	if _is_sitting:
		_is_sitting = false
		_player.position += Vector3(0, 0.4, 0.7)
		_sit_btn.text = "Sit"
		return
	if _active_seat_pos != Vector3.ZERO:
		_dance_mode = false
		_fly_mode = false
		_fly_btn.text = "Walk"
		_is_sitting = true
		_player.velocity = Vector3.ZERO
		_player.position = _active_seat_pos
		_sit_btn.text = "Stand"

func _on_jump_pressed() -> void:
	_is_sitting = false
	if _fly_mode:
		_player.position.y += 2.0
	elif _player.is_on_floor():
		_player.velocity.y = JUMP_VELOCITY

func _load_active_world() -> void:
	var world_path := str(_session.get("world_path", ""))
	var world_fmt := str(_session.get("world_format", "BUILTIN")).to_upper()

	if world_path.is_empty():
		_build_starter_bole_plaza()
		return

	var lower := world_path.to_lower()
	if world_fmt == "JSON" or lower.ends_with(".json") or lower.ends_with(".terra"):
		_load_json_world_file(world_path)
	else:
		_load_glb_world(world_path)

func _load_json_world_file(world_path: String) -> void:
	var raw := FileAccess.get_file_as_string(world_path)
	if raw.is_empty():
		_status_label.text = "  Empty JSON file - Starter Plaza  "
		_build_starter_bole_plaza()
		return

	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		_status_label.text = "  Invalid JSON format - Starter Plaza  "
		_build_starter_bole_plaza()
		return

	var data: Dictionary = parsed
	if data.has("atmosphere") and typeof(data["atmosphere"]) == TYPE_DICTIONARY:
		_apply_json_atmosphere(data["atmosphere"])

	if data.has("spawn"):
		_spawn_pos = _vec3_from(data["spawn"], Vector3(0.0, 2.0, 10.0))
		_player.position = _spawn_pos

	var spawned_count := 0
	if data.has("nodes") and typeof(data["nodes"]) == TYPE_ARRAY:
		var nodes: Array = data["nodes"]
		for item in nodes:
			if typeof(item) == TYPE_DICTIONARY:
				spawned_count += _spawn_json_node(item, _world_root)

	_add_safety_floor(-45.0)
	var title: String = str(data.get("name", _session.get("world_name", "Terra JSON")))
	_status_label.text = "  %s (%d parts)  " % [title, spawned_count]

func _apply_json_atmosphere(atmo: Dictionary) -> void:
	_is_night = bool(atmo.get("night", false))
	_apply_day_night()

	if atmo.has("sky_top"):
		_sky_mat.sky_top_color = _safe_color(atmo["sky_top"], _sky_mat.sky_top_color)
	if atmo.has("sky_horizon"):
		_sky_mat.sky_horizon_color = _safe_color(atmo["sky_horizon"], _sky_mat.sky_horizon_color)
	if atmo.has("ground"):
		_sky_mat.ground_bottom_color = _safe_color(atmo["ground"], _sky_mat.ground_bottom_color)
	if atmo.has("sun_energy"):
		_sun.light_energy = float(atmo["sun_energy"])
	if atmo.has("sun_color"):
		_sun.light_color = _safe_color(atmo["sun_color"], _sun.light_color)
	if atmo.has("sun_rotation"):
		_sun.rotation_degrees = _vec3_from(atmo["sun_rotation"], _sun.rotation_degrees)
	if atmo.has("ambient_energy"):
		_world_env.environment.ambient_light_energy = float(atmo["ambient_energy"])
	if bool(atmo.get("fog_enabled", false)):
		_world_env.environment.fog_enabled = true
		_world_env.environment.fog_light_color = _safe_color(atmo.get("fog_color", "#64748B"), Color(0.4, 0.45, 0.55))
		_world_env.environment.fog_density = float(atmo.get("fog_density", 0.008))

func _make_json_material(spec: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _safe_color(spec.get("color", "#94A3B8"), Color(0.58, 0.64, 0.72))
	mat.roughness = float(spec.get("roughness", 0.8))
	mat.metallic = float(spec.get("metallic", 0.0))

	var alpha: float = float(spec.get("alpha", 1.0))
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = clampf(alpha, 0.05, 0.99)

	if spec.has("emission"):
		mat.emission_enabled = true
		mat.emission = _safe_color(spec["emission"], Color.WHITE)
		mat.emission_energy_multiplier = float(spec.get("emission_energy", 1.5))

	return mat

func _spawn_json_node(spec: Dictionary, parent: Node3D) -> int:
	var ntype: String = str(spec.get("type", "box")).to_lower()
	var pos: Vector3 = _vec3_from(spec.get("pos", null), Vector3.ZERO)
	var rot: Vector3 = _vec3_from(spec.get("rot", null), Vector3.ZERO)
	var scl: Vector3 = _vec3_from(spec.get("scale", null), Vector3.ONE)
	var solid: bool = bool(spec.get("solid", true))

	if ntype == "group":
		var grp := Node3D.new()
		grp.position = pos
		grp.rotation_degrees = rot
		grp.scale = scl
		parent.add_child(grp)
		var count := 0
		if spec.has("children") and typeof(spec["children"]) == TYPE_ARRAY:
			var children: Array = spec["children"]
			for ch in children:
				if typeof(ch) == TYPE_DICTIONARY:
					count += _spawn_json_node(ch, grp)
		return count

	if ntype == "label":
		var lbl := Label3D.new()
		lbl.text = str(spec.get("text", "TERRA"))
		lbl.position = pos
		lbl.rotation_degrees = rot
		lbl.font_size = int(spec.get("font_size", 64))
		lbl.modulate = _safe_color(spec.get("color", "#FFFFFF"), Color.WHITE)
		lbl.outline_size = int(spec.get("outline", 8))
		if bool(spec.get("billboard", false)):
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		parent.add_child(lbl)
		return 1

	if ntype == "light":
		var ltype: String = str(spec.get("light_type", "omni")).to_lower()
		var light_node: Light3D
		if ltype == "spot":
			var sp := SpotLight3D.new()
			sp.spot_range = float(spec.get("range", 18.0))
			sp.spot_angle = float(spec.get("angle", 45.0))
			light_node = sp
		else:
			var om := OmniLight3D.new()
			om.omni_range = float(spec.get("range", 14.0))
			light_node = om
		light_node.position = pos
		light_node.rotation_degrees = rot
		light_node.light_color = _safe_color(spec.get("color", "#FDE68A"), Color(1.0, 0.9, 0.65))
		light_node.light_energy = float(spec.get("energy", 1.8))
		parent.add_child(light_node)
		return 1

	if ntype == "glb":
		var prop_ref: String = str(spec.get("path", spec.get("file", "")))
		if prop_ref.is_empty():
			return 0
		var resolved := prop_ref
		if not FileAccess.file_exists(resolved):
			var wdir := str(_session.get("worlds_dir", ""))
			if not wdir.is_empty():
				resolved = wdir.path_join(prop_ref)
		if not FileAccess.file_exists(resolved):
			return 0
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(resolved, state) == OK:
			var prop_scene: Node = doc.generate_scene(state)
			if prop_scene != null:
				var holder := Node3D.new()
				holder.position = pos
				holder.rotation_degrees = rot
				holder.scale = scl
				holder.add_child(prop_scene)
				parent.add_child(holder)
				if solid:
					_attach_trimesh_collisions(prop_scene, 0)
				return 1
		return 0

	# Mesh shapes: box, cylinder, sphere, capsule, prism/wedge, seat
	var sz: Vector3 = _vec3_from(spec.get("size", null), Vector3(1, 1, 1))
	var mat := _make_json_material(spec)
	var mesh_res: Mesh
	var col_shape_res: Shape3D

	if ntype == "cylinder":
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(spec.get("top_radius", spec.get("radius", 0.5)))
		cyl.bottom_radius = float(spec.get("bottom_radius", spec.get("radius", 0.5)))
		cyl.height = float(spec.get("height", sz.y))
		cyl.material = mat
		mesh_res = cyl
		var cs := CylinderShape3D.new()
		cs.radius = maxf(cyl.top_radius, cyl.bottom_radius)
		cs.height = cyl.height
		col_shape_res = cs
	elif ntype == "sphere":
		var sph := SphereMesh.new()
		sph.radius = float(spec.get("radius", 0.5))
		sph.height = float(spec.get("height", sph.radius * 2.0))
		sph.material = mat
		mesh_res = sph
		var ss := SphereShape3D.new()
		ss.radius = sph.radius
		col_shape_res = ss
	elif ntype == "capsule":
		var capm := CapsuleMesh.new()
		capm.radius = float(spec.get("radius", 0.4))
		capm.height = float(spec.get("height", 1.6))
		capm.material = mat
		mesh_res = capm
		var caps := CapsuleShape3D.new()
		caps.radius = capm.radius
		caps.height = capm.height
		col_shape_res = caps
	elif ntype == "prism" or ntype == "wedge":
		var pm := PrismMesh.new()
		pm.size = sz
		pm.left_to_right = 0.0 if ntype == "wedge" else float(spec.get("peak", 0.5))
		pm.material = mat
		mesh_res = pm
		col_shape_res = null
	else:
		var bm := BoxMesh.new()
		bm.size = sz
		bm.material = mat
		mesh_res = bm
		var bs := BoxShape3D.new()
		bs.size = sz
		col_shape_res = bs

	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res

	if solid:
		var sb := StaticBody3D.new()
		sb.position = pos
		sb.rotation_degrees = rot
		sb.scale = scl
		sb.add_child(mi)
		if col_shape_res != null:
			var cs_node := CollisionShape3D.new()
			cs_node.shape = col_shape_res
			sb.add_child(cs_node)
		else:
			mi.create_convex_collision()
		parent.add_child(sb)
		if ntype == "seat":
			var seat_marker := Node3D.new()
			seat_marker.position = Vector3(0.0, sz.y * 0.55, 0.0)
			sb.add_child(seat_marker)
			_seats.append(seat_marker)
	else:
		mi.position = pos
		mi.rotation_degrees = rot
		mi.scale = scl
		parent.add_child(mi)

	return 1

func _load_glb_world(world_path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(world_path, state)
	if err != OK:
		_status_label.text = "  GLB load failed (%d) - Starter Plaza  " % err
		_build_starter_bole_plaza()
		return

	var scene: Node = doc.generate_scene(state)
	if scene == null:
		_status_label.text = "  Empty GLB scene - Starter Plaza  "
		_build_starter_bole_plaza()
		return

	_world_root.add_child(scene)

	# Auto-normalize scale & center so huge/tiny Sketchfab worlds fit cleanly
	var aabb_info := {"valid": false, "aabb": AABB()}
	_collect_aabb(scene, Transform3D.IDENTITY, aabb_info)

	if bool(aabb_info["valid"]) and scene is Node3D:
		var box: AABB = aabb_info["aabb"]
		var max_span := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var scale_factor := 1.0
		if max_span > 0.01:
			if max_span < 4.0:
				scale_factor = 14.0 / max_span
			elif max_span > 320.0:
				scale_factor = 160.0 / max_span

		var s3d := scene as Node3D
		s3d.scale = Vector3.ONE * scale_factor
		var center := box.get_center() * scale_factor
		var bottom_y := box.position.y * scale_factor
		s3d.position = Vector3(-center.x, -bottom_y, -center.z)

		_raycast_target_xz = Vector2.ZERO
		_raycast_top_y = (box.size.y * scale_factor) + 8.0
		_pending_spawn_raycast = true
		_player.position = Vector3(0.0, _raycast_top_y, 0.0)
	else:
		_player.position = Vector3(0.0, 12.0, 0.0)

	var mesh_count := _attach_trimesh_collisions(scene, 0)
	_add_safety_floor(-45.0)
	_status_label.text = "  %s (%d solid parts)  " % [str(_session.get("world_name", "World")), mesh_count]

func _collect_aabb(node: Node, xform: Transform3D, acc: Dictionary) -> void:
	var cur := xform
	if node is Node3D:
		cur = xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local_box := mi.mesh.get_aabb()
			var world_box := cur * local_box
			if not bool(acc["valid"]):
				acc["valid"] = true
				acc["aabb"] = world_box
			else:
				acc["aabb"] = (acc["aabb"] as AABB).merge(world_box)
	for child in node.get_children():
		_collect_aabb(child, cur, acc)

func _attach_trimesh_collisions(node: Node, count: int) -> int:
	var c := count
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0 and c < MAX_GLB_COLLIDERS:
			mi.create_trimesh_collision()
			c += 1
	for child in node.get_children():
		c = _attach_trimesh_collisions(child, c)
	return c

func _add_safety_floor(y_pos: float) -> void:
	var sb := StaticBody3D.new()
	sb.position = Vector3(0, y_pos, 0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	col.shape = box
	sb.add_child(col)
	_world_root.add_child(sb)

func _build_starter_bole_plaza() -> void:
	# Main paved plaza & road
	_spawn_solid_box(Vector3(0, -0.5, 0), Vector3(72, 1.0, 72), Color(0.22, 0.24, 0.27))
	_spawn_solid_box(Vector3(0, 0.02, 4), Vector3(14, 0.06, 14), Color(0.32, 0.34, 0.38))
	_spawn_solid_box(Vector3(0, 0.01, 18), Vector3(72, 0.04, 8.0), Color(0.12, 0.13, 0.16))
	for cx in [-18, -9, 0, 9, 18]:
		_spawn_solid_box(Vector3(cx, 0.03, 18), Vector3(3.2, 0.02, 0.4), Color(0.95, 0.80, 0.25))

	# Terra Coffee Cafe Building
	_spawn_solid_box(Vector3(0, 0.08, -8), Vector3(16, 0.16, 12), Color(0.55, 0.40, 0.28))
	_spawn_solid_box(Vector3(0, 4.3, -8), Vector3(17.2, 0.35, 13.2), Color(0.16, 0.20, 0.26))
	_spawn_solid_box(Vector3(0, 2.2, -13.8), Vector3(16, 4.2, 0.4), Color(0.88, 0.85, 0.78))
	_spawn_solid_box(Vector3(-7.8, 2.2, -8), Vector3(0.4, 4.2, 12), Color(0.88, 0.85, 0.78))
	_spawn_solid_box(Vector3(7.8, 2.2, -8), Vector3(0.4, 4.2, 12), Color(0.88, 0.85, 0.78))

	var sign_lbl := Label3D.new()
	sign_lbl.text = "BOLE CAFE - TERRA"
	sign_lbl.position = Vector3(0, 5.1, -1.3)
	sign_lbl.font_size = 72
	sign_lbl.modulate = Color(0.15, 0.95, 0.65)
	_world_root.add_child(sign_lbl)

	_spawn_solid_box(Vector3(-3.8, 0.6, -11.4), Vector3(6.0, 1.1, 1.1), Color(0.36, 0.22, 0.12))
	_spawn_solid_box(Vector3(-4.5, 1.4, -11.4), Vector3(0.9, 0.6, 0.7), Color(0.75, 0.78, 0.82))

	# Cafe Tables & Interactive Sit Chairs!
	for tx in [-3.5, 2.5]:
		for tz in [-6.5, -9.2]:
			_spawn_solid_box(Vector3(tx, 0.45, tz), Vector3(1.1, 0.08, 1.1), Color(0.75, 0.56, 0.36))
			_spawn_solid_box(Vector3(tx, 0.22, tz), Vector3(0.18, 0.44, 0.18), Color(0.18, 0.18, 0.20))
			_spawn_seat_box(Vector3(tx - 0.95, 0.28, tz), Vector3(0.48, 0.44, 0.48), Color(0.10, 0.62, 0.46))
			_spawn_seat_box(Vector3(tx + 0.95, 0.28, tz), Vector3(0.48, 0.44, 0.48), Color(0.10, 0.62, 0.46))

	# Parked Retro Taxi on the street
	_spawn_json_node({
		"type": "group",
		"pos": [7.5, 0.0, 18.0],
		"rot": [0, 8, 0],
		"children": [
			{ "type": "box", "pos": [0, 0.55, 0], "size": [3.8, 0.7, 1.8], "color": "#2563EB", "metallic": 0.4, "roughness": 0.35 },
			{ "type": "box", "pos": [-0.2, 1.15, 0], "size": [2.0, 0.65, 1.6], "color": "#E2E8F0" },
			{ "type": "cylinder", "pos": [-1.15, 0.32, 0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
			{ "type": "cylinder", "pos": [1.15, 0.32, 0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
			{ "type": "cylinder", "pos": [-1.15, 0.32, -0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" },
			{ "type": "cylinder", "pos": [1.15, 0.32, -0.92], "rot": [90, 0, 0], "radius": 0.32, "height": 0.22, "color": "#111827" }
		]
	}, _world_root)

	# Surrounding buildings
	_spawn_solid_box(Vector3(-20, 5.5, -10), Vector3(11, 11, 12), Color(0.24, 0.34, 0.50))
	_spawn_solid_box(Vector3(20, 6.5, -10), Vector3(11, 13, 12), Color(0.48, 0.27, 0.32))
	_spawn_solid_box(Vector3(-21, 4.0, 6), Vector3(9, 8, 10), Color(0.62, 0.46, 0.25))
	_spawn_solid_box(Vector3(21, 4.5, 6), Vector3(9, 9, 10), Color(0.22, 0.44, 0.40))

	for pos in [Vector3(-10, 0, 5), Vector3(10, 0, 5), Vector3(-12, 0, 13), Vector3(12, 0, 13)]:
		_spawn_tree(pos)

	for lx in [-11.0, 11.0]:
		_spawn_lamp(Vector3(lx, 0.0, 13.5))

func _spawn_seat_box(pos: Vector3, sz: Vector3, col: Color) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	box.material = mat
	mi.mesh = box
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	cs.shape = shape
	sb.add_child(cs)
	var seat_marker := Node3D.new()
	seat_marker.position = Vector3(0.0, sz.y * 0.55, 0.0)
	sb.add_child(seat_marker)
	_seats.append(seat_marker)
	_world_root.add_child(sb)

func _spawn_solid_box(pos: Vector3, sz: Vector3, col: Color) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos

	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	box.material = mat
	mi.mesh = box
	sb.add_child(mi)

	var col_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col_shape.shape = shape
	sb.add_child(col_shape)

	_world_root.add_child(sb)

func _spawn_tree(pos: Vector3) -> void:
	_spawn_solid_box(pos + Vector3(0, 1.4, 0), Vector3(0.45, 2.8, 0.45), Color(0.40, 0.26, 0.14))
	var canopy := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.65
	sph.height = 2.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.56, 0.28)
	mat.roughness = 0.85
	sph.material = mat
	canopy.mesh = sph
	canopy.position = pos + Vector3(0, 3.5, 0)
	_world_root.add_child(canopy)

func _spawn_lamp(pos: Vector3) -> void:
	_spawn_solid_box(pos + Vector3(0, 2.2, 0), Vector3(0.18, 4.4, 0.18), Color(0.15, 0.17, 0.20))
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 4.4, 0)
	light.light_color = Color(1.0, 0.85, 0.55)
	light.light_energy = 1.8
	light.omni_range = 14.0
	_world_root.add_child(light)

func _unhandled_input(event: InputEvent) -> void:
	var vp_w := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.x < vp_w * 0.42 and _joy_index == -1:
				_joy_index = touch.index
				_joy_origin = touch.position
				_joy_vec = Vector2.ZERO
			elif _cam_index == -1:
				_cam_index = touch.index
				_cam_last = touch.position
		else:
			if touch.index == _joy_index:
				_joy_index = -1
				_joy_vec = Vector2.ZERO
				_joy_knob.position = Vector2(38, 38)
			elif touch.index == _cam_index:
				_cam_index = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _joy_index:
			var delta: Vector2 = (drag.position - _joy_origin) / 80.0
			if delta.length() > 1.0:
				delta = delta.normalized()
			_joy_vec = delta
			_joy_knob.position = Vector2(38, 38) + delta * 34.0
		elif drag.index == _cam_index:
			var diff: Vector2 = drag.position - _cam_last
			_cam_last = drag.position
			_cam_yaw -= diff.x * 0.0065
			_cam_pitch = clampf(_cam_pitch - diff.y * 0.0055, -1.15, 0.45)

func _physics_process(delta: float) -> void:
	if _pending_spawn_raycast:
		_pending_spawn_raycast = false
		var space := get_world_3d().direct_space_state
		var found := false
		for offset in [Vector2(0, 0), Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
			var start := Vector3(offset.x, _raycast_top_y, offset.y)
			var end := Vector3(offset.x, -40.0, offset.y)
			var q := PhysicsRayQueryParameters3D.create(start, end)
			q.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				_player.position = hp + Vector3(0.0, 0.3, 0.0)
				_player.velocity = Vector3.ZERO
				found = true
				break
		if not found:
			_player.position = Vector3(0.0, 3.0, 0.0)

	_cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	# Check nearby interactive seats
	var nearest_seat := Vector3.ZERO
	var best_dist := 2.4
	for s in _seats:
		if is_instance_valid(s):
			var sn := s as Node3D
			var d := _player.global_position.distance_to(sn.global_position)
			if d < best_dist:
				best_dist = d
				nearest_seat = sn.global_position

	if _is_sitting:
		_sit_btn.visible = true
		_sit_btn.text = "Stand"
	elif nearest_seat != Vector3.ZERO:
		_active_seat_pos = nearest_seat
		_sit_btn.visible = true
		_sit_btn.text = "Sit"
	else:
		_active_seat_pos = Vector3.ZERO
		_sit_btn.visible = false

	var move_2d := _joy_vec
	if move_2d.length() < 0.05:
		var kx := Input.get_axis("ui_left", "ui_right")
		var ky := Input.get_axis("ui_up", "ui_down")
		move_2d = Vector2(kx, ky)

	if _is_sitting and move_2d.length() > 0.35:
		_is_sitting = false
		_player.position += Vector3(0, 0.35, 0.6)

	var basis := Basis(Vector3.UP, _cam_yaw)
	var forward := -basis.z
	var right := basis.x
	var move_dir := (right * move_2d.x + forward * (-move_2d.y))
	var speed := SPRINT_SPEED if move_2d.length() > 0.78 else WALK_SPEED

	if _is_sitting:
		_player.velocity = Vector3.ZERO
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, -1.35, 12.0 * delta)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, -1.35, 12.0 * delta)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, -0.45, 10.0 * delta)
		if _wave_timer <= 0.0:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, -0.45, 10.0 * delta)
		return

	if _fly_mode:
		var fly_dir := move_dir
		if move_2d.length() > 0.1:
			fly_dir.y = -sin(_cam_pitch) * (-move_2d.y)
		_player.velocity = fly_dir * FLY_SPEED
	else:
		if not _player.is_on_floor():
			_player.velocity.y -= GRAVITY * delta
		_player.velocity.x = move_dir.x * speed
		_player.velocity.z = move_dir.z * speed

	_player.move_and_slide()

	if _player.position.y < -40.0:
		_player.position = Vector3(0.0, 6.0, 0.0)
		_player.velocity = Vector3.ZERO

	var horiz_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if horiz_speed > 0.35:
		_dance_mode = false
		_dance_btn.text = "Dance"
		var target_yaw := atan2(-_player.velocity.x, -_player.velocity.z)
		_avatar_root.rotation.y = lerp_angle(_avatar_root.rotation.y, target_yaw, 10.0 * delta)
		_walk_phase += delta * horiz_speed * 2.1
		var swing := sin(_walk_phase) * 0.58
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.8
		if _wave_timer <= 0.0:
			_right_arm.rotation.x = swing * 0.8
		_left_arm.rotation.z = lerpf(_left_arm.rotation.z, 0.0, 10.0 * delta)
	elif _dance_mode:
		_walk_phase += delta * 8.5
		_avatar_root.position.y = absf(sin(_walk_phase)) * 0.14
		_left_arm.rotation.z = 1.6 + sin(_walk_phase) * 0.6
		_right_arm.rotation.z = -1.6 + sin(_walk_phase) * 0.6
		_left_leg.rotation.x = sin(_walk_phase) * 0.35
		_right_leg.rotation.x = -sin(_walk_phase) * 0.35
	else:
		_avatar_root.position.y = lerpf(_avatar_root.position.y, 0.0, 12.0 * delta)
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, 10.0 * delta)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, 10.0 * delta)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, 10.0 * delta)
		_left_arm.rotation.z = lerpf(_left_arm.rotation.z, 0.0, 10.0 * delta)
		if _wave_timer <= 0.0:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, 10.0 * delta)

	if _wave_timer > 0.0:
		_wave_timer -= delta
		_right_arm.rotation.z = -2.4 + sin(_wave_timer * 14.0) * 0.45
	elif not _dance_mode:
		_right_arm.rotation.z = lerpf(_right_arm.rotation.z, 0.0, 12.0 * delta)