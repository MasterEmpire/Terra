extends Node3D

const WALK_SPEED := 5.6
const FLY_SPEED := 11.0
const JUMP_VELOCITY := 6.2
const GRAVITY := 18.0

var _session := {
	"world_name": "Bole Starter Plaza & Cafe",
	"world_path": "",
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
var _fly_mode := false
var _is_night := false
var _wave_timer := 0.0
var _walk_phase := 0.0

var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _cam_index := -1
var _cam_last := Vector2.ZERO

var _status_label: Label
var _fly_btn: Button
var _time_btn: Button
var _joy_knob: ColorRect
var _joy_base: ColorRect

func _ready() -> void:
	print("TERRA_LOG: _ready start")
	_read_session()
	print("TERRA_LOG: session world=", _session.get("world_name", ""), " path=", _session.get("world_path", ""))
	_setup_atmosphere()
	_setup_hud()
	_setup_player()
	_load_active_world()
	print("TERRA_LOG: _ready done")

func _read_session() -> void:
	if Engine.has_singleton("TerraBridge"):
		var bridge = Engine.get_singleton("TerraBridge")
		var raw: String = str(bridge.getSessionJson())
		var parsed = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			for k in parsed.keys():
				_session[k] = parsed[k]

func _safe_color(hex_val: Variant, fallback: Color) -> Color:
	var s := str(hex_val)
	if s.is_valid_html_color():
		return Color.html(s)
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
		_world_env.environment.ambient_light_energy = 0.48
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
	_player.position = Vector3(0.0, 2.0, 9.0)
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
	name_tag.position = Vector3(0.0, 2.05, 0.0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 34
	name_tag.outline_size = 8
	_avatar_root.add_child(name_tag)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.45, 0.0)
	_player.add_child(_cam_pivot)

	_cam = Camera3D.new()
	_cam.position = Vector3(0.0, 0.6, 4.8)
	_cam.far = 450.0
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
	_status_label.add_theme_font_size_override("font_size", 20)
	top_hbox.add_child(_status_label)

	var actions := HBoxContainer.new()
	actions.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	actions.offset_left = -350
	actions.offset_top = 18
	actions.offset_right = -20
	actions.offset_bottom = 72
	actions.add_theme_constant_override("separation", 10)
	root.add_child(actions)

	_time_btn = _make_hud_btn("Night", _on_time_pressed)
	actions.add_child(_time_btn)

	_fly_btn = _make_hud_btn("Walk", _on_fly_pressed)
	actions.add_child(_fly_btn)

	var exit_btn := _make_hud_btn("Exit", _on_exit_pressed)
	actions.add_child(exit_btn)

	var right_btns := HBoxContainer.new()
	right_btns.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_btns.offset_left = -250
	right_btns.offset_top = -104
	right_btns.offset_right = -24
	right_btns.offset_bottom = -28
	right_btns.add_theme_constant_override("separation", 14)
	root.add_child(right_btns)

	var wave_btn := _make_hud_btn("Wave", _on_wave_pressed)
	wave_btn.custom_minimum_size = Vector2(102, 66)
	right_btns.add_child(wave_btn)

	var jump_btn := _make_hud_btn("Jump", _on_jump_pressed)
	jump_btn.custom_minimum_size = Vector2(102, 66)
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
	btn.custom_minimum_size = Vector2(94, 48)
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(cb)
	return btn

func _on_time_pressed() -> void:
	_is_night = not _is_night
	_apply_day_night()

func _on_fly_pressed() -> void:
	_fly_mode = not _fly_mode
	_fly_btn.text = "Fly" if _fly_mode else "Walk"
	_player.velocity = Vector3.ZERO

func _on_exit_pressed() -> void:
	if Engine.has_singleton("TerraBridge"):
		Engine.get_singleton("TerraBridge").exitWorld()
	else:
		get_tree().quit()

func _on_wave_pressed() -> void:
	_wave_timer = 1.6

func _on_jump_pressed() -> void:
	if _fly_mode:
		_player.position.y += 1.8
	elif _player.is_on_floor():
		_player.velocity.y = JUMP_VELOCITY

func _load_active_world() -> void:
	var world_path := str(_session.get("world_path", ""))
	if world_path.is_empty():
		_build_starter_bole_plaza()
		return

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
	var mesh_count := _attach_trimesh_collisions(scene, 0)
	_add_safety_floor(-35.0)
	_player.position = Vector3(0.0, 6.0, 0.0)
	_status_label.text = "  %s (%d meshes)  " % [str(_session.get("world_name", "World")), mesh_count]

func _attach_trimesh_collisions(node: Node, count: int) -> int:
	var c := count
	if node is MeshInstance3D and node.mesh != null and c < 250:
		node.create_trimesh_collision()
		c += 1
	for child in node.get_children():
		c = _attach_trimesh_collisions(child, c)
	return c

func _add_safety_floor(y_pos: float) -> void:
	var sb := StaticBody3D.new()
	sb.position = Vector3(0, y_pos, 0)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	col.shape = box
	sb.add_child(col)
	_world_root.add_child(sb)

func _build_starter_bole_plaza() -> void:
	_spawn_solid_box(Vector3(0, -0.5, 0), Vector3(64, 1.0, 64), Color(0.22, 0.24, 0.27))
	_spawn_solid_box(Vector3(0, 0.02, 4), Vector3(14, 0.06, 14), Color(0.32, 0.34, 0.38))
	_spawn_solid_box(Vector3(0, 0.01, 18), Vector3(64, 0.04, 7.5), Color(0.13, 0.14, 0.16))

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

	for tx in [-3.5, 2.5]:
		for tz in [-6.5, -9.2]:
			_spawn_solid_box(Vector3(tx, 0.45, tz), Vector3(1.1, 0.08, 1.1), Color(0.75, 0.56, 0.36))
			_spawn_solid_box(Vector3(tx, 0.22, tz), Vector3(0.18, 0.44, 0.18), Color(0.18, 0.18, 0.20))
			_spawn_solid_box(Vector3(tx - 0.95, 0.28, tz), Vector3(0.48, 0.44, 0.48), Color(0.10, 0.62, 0.46))
			_spawn_solid_box(Vector3(tx + 0.95, 0.28, tz), Vector3(0.48, 0.44, 0.48), Color(0.10, 0.62, 0.46))

	_spawn_solid_box(Vector3(-20, 5.5, -10), Vector3(11, 11, 12), Color(0.24, 0.34, 0.50))
	_spawn_solid_box(Vector3(20, 6.5, -10), Vector3(11, 13, 12), Color(0.48, 0.27, 0.32))
	_spawn_solid_box(Vector3(-21, 4.0, 6), Vector3(9, 8, 10), Color(0.62, 0.46, 0.25))
	_spawn_solid_box(Vector3(21, 4.5, 6), Vector3(9, 9, 10), Color(0.22, 0.44, 0.40))

	for pos in [Vector3(-10, 0, 5), Vector3(10, 0, 5), Vector3(-12, 0, 13), Vector3(12, 0, 13)]:
		_spawn_tree(pos)

	for lx in [-11.0, 11.0]:
		_spawn_lamp(Vector3(lx, 0.0, 13.5))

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
		if event.pressed:
			if event.position.x < vp_w * 0.42 and _joy_index == -1:
				_joy_index = event.index
				_joy_origin = event.position
				_joy_vec = Vector2.ZERO
			elif _cam_index == -1:
				_cam_index = event.index
				_cam_last = event.position
		else:
			if event.index == _joy_index:
				_joy_index = -1
				_joy_vec = Vector2.ZERO
				_joy_knob.position = Vector2(38, 38)
			elif event.index == _cam_index:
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
	_cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	var move_2d := _joy_vec
	if move_2d.length() < 0.05:
		var kx := Input.get_axis("ui_left", "ui_right")
		var ky := Input.get_axis("ui_up", "ui_down")
		move_2d = Vector2(kx, ky)

	var basis := Basis(Vector3.UP, _cam_yaw)
	var forward := -basis.z
	var right := basis.x
	var move_dir := (right * move_2d.x + forward * (-move_2d.y))

	if _fly_mode:
		var fly_dir := move_dir
		if move_2d.length() > 0.1:
			fly_dir.y = -sin(_cam_pitch) * (-move_2d.y)
		_player.velocity = fly_dir * FLY_SPEED
	else:
		if not _player.is_on_floor():
			_player.velocity.y -= GRAVITY * delta
		_player.velocity.x = move_dir.x * WALK_SPEED
		_player.velocity.z = move_dir.z * WALK_SPEED

	_player.move_and_slide()

	if _player.position.y < -30.0:
		_player.position = Vector3(0.0, 6.0, 0.0)
		_player.velocity = Vector3.ZERO

	var horiz_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if horiz_speed > 0.35:
		var target_yaw := atan2(-_player.velocity.x, -_player.velocity.z)
		_avatar_root.rotation.y = lerp_angle(_avatar_root.rotation.y, target_yaw, 10.0 * delta)
		_walk_phase += delta * horiz_speed * 2.2
		var swing := sin(_walk_phase) * 0.55
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.8
		if _wave_timer <= 0.0:
			_right_arm.rotation.x = swing * 0.8
	else:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, 10.0 * delta)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, 10.0 * delta)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, 10.0 * delta)
		if _wave_timer <= 0.0:
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, 10.0 * delta)

	if _wave_timer > 0.0:
		_wave_timer -= delta
		_right_arm.rotation.z = -2.4 + sin(_wave_timer * 14.0) * 0.45
	else:
		_right_arm.rotation.z = lerpf(_right_arm.rotation.z, 0.0, 12.0 * delta)