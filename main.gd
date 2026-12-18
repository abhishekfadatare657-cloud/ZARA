extends Node3D

const SAVE_PATH := "user://zara_save.json"

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var ui: CanvasLayer
var menu_layer: Control
var hud_layer: Control
var pause_layer: Control
var settings_layer: Control
var status_label: Label
var is_playing := false
var is_paused := false
var move_flags := {"forward": false, "back": false, "left": false, "right": false}
var look_dragging := false
var last_touch := Vector2.ZERO
var yaw := 0.0
var pitch := -0.18
var player_money := 1000
var day_count := 1
var saved_exists := false

func _ready() -> void:
	_build_world()
	_build_player()
	_build_ui()
	_show_main_menu()
	set_process(true)

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240, 240)
	ground.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.22, 0.34, 0.25)
	ground.material_override = ground_mat
	add_child(ground)
	# Roads and a small procedural city district for the first playable build.
	_add_box("Main Road", Vector3(0, 0.04, 0), Vector3(14, 0.08, 180), Color(0.12, 0.13, 0.15))
	_add_box("Cross Road", Vector3(0, 0.05, 0), Vector3(180, 0.08, 14), Color(0.12, 0.13, 0.15))
	for i in range(8):
		var x := -42.0 + float(i % 4) * 28.0
		var z := -42.0 + float(i / 4) * 72.0
		var h := 10.0 + float((i * 7) % 4) * 5.0
		_add_box("City Building %d" % i, Vector3(x, h / 2.0, z), Vector3(14, h, 14), Color(0.38 + 0.04 * float(i % 3), 0.42, 0.5))
	for i in range(12):
		var x2 := -50.0 + float(i % 6) * 20.0
		var z2 := 25.0 + float(i / 6) * 28.0
		_add_box("Street Prop %d" % i, Vector3(x2, 1.0, z2), Vector3(2.0, 2.0, 2.0), Color(0.75, 0.62, 0.32))

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_instance.material_override = mat
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 1.2, 18)
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.45
	capsule_shape.height = 1.8
	capsule.shape = capsule_shape
	player.add_child(capsule)
	var avatar := MeshInstance3D.new()
	var avatar_mesh := CapsuleMesh.new()
	avatar_mesh.radius = 0.42
	avatar_mesh.height = 1.8
	avatar.mesh = avatar_mesh
	var avatar_mat := StandardMaterial3D.new()
	avatar_mat.albedo_color = Color(0.25, 0.48, 0.82)
	avatar.material_override = avatar_mat
	avatar.position.y = 0.0
	player.add_child(avatar)
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.35
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.0, 6.0)
	camera.rotation.x = -0.18
	camera.current = true
	camera_pivot.add_child(camera)
	add_child(player)

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	menu_layer = _panel_layer()
	hud_layer = _panel_layer()
	pause_layer = _panel_layer()
	settings_layer = _panel_layer()
	_build_menu_contents()
	_build_hud()
	_build_pause_menu()
	_build_settings()

func _panel_layer() -> Control:
	var root := Control.new()
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)
	return root

func _make_panel(parent: Control, title_text: String) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.065, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)
	return box

func _make_button(parent: VBoxContainer, text_value: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _build_menu_contents() -> void:
	var box := _make_panel(menu_layer, "Z A R A")
	var subtitle := Label.new()
	subtitle.text = "A Living City • Your Story Begins"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	_make_button(box, "NEW GAME", _new_game)
	_make_button(box, "CONTINUE", _continue_game)
	_make_button(box, "SETTINGS", _open_settings_from_menu)
	_make_button(box, "EXIT", _exit_game)
	var note := Label.new()
	note.text = "Early playable prototype"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

func _build_hud() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_top = 14
	top.offset_right = -18
	hud_layer.add_child(top)
	status_label = Label.new()
	status_label.text = "Zara City  |  Day 1  |  $1,000"
	status_label.add_theme_font_size_override("font_size", 20)
	top.add_child(status_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var pause_btn := Button.new()
	pause_btn.text = "Ⅱ  PAUSE"
	pause_btn.custom_minimum_size = Vector2(145, 54)
	pause_btn.pressed.connect(_pause_game)
	top.add_child(pause_btn)
	var controls := HBoxContainer.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_left = 18
	controls.offset_right = -18
	controls.offset_bottom = -18
	hud_layer.add_child(controls)
	var dpad := GridContainer.new()
	dpad.columns = 3
	dpad.add_theme_constant_override("h_separation", 6)
	dpad.add_theme_constant_override("v_separation", 6)
	controls.add_child(dpad)
	_add_dpad_spacer(dpad)
	_add_hold_button(dpad, "▲", "forward")
	_add_dpad_spacer(dpad)
	_add_hold_button(dpad, "◀", "left")
	_add_hold_button(dpad, "▼", "back")
	_add_hold_button(dpad, "▶", "right")
	var hint := Label.new()
	hint.text = "Drag the open screen area to look around"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(hint)

func _add_dpad_spacer(parent: GridContainer) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(66, 58)
	parent.add_child(spacer)

func _add_hold_button(parent: GridContainer, label_text: String, direction: String) -> void:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(66, 58)
	b.button_down.connect(func(): move_flags[direction] = true)
	b.button_up.connect(func(): move_flags[direction] = false)
	parent.add_child(b)

func _build_pause_menu() -> void:
	var box := _make_panel(pause_layer, "PAUSED")
	_make_button(box, "RESUME", _resume_game)
	_make_button(box, "SAVE GAME", _save_game)
	_make_button(box, "LOAD GAME", _load_game)
	_make_button(box, "SETTINGS", _open_settings_from_pause)
	_make_button(box, "MAIN MENU", _return_to_menu)

func _build_settings() -> void:
	var box := _make_panel(settings_layer, "SETTINGS")
	var info := Label.new()
	info.text = "Display: Landscape (horizontal)\nTouch controls: enabled\nGraphics: Mobile-friendly"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	_make_button(box, "BACK", _close_settings)

func _show_main_menu() -> void:
	is_playing = false
	is_paused = false
	menu_layer.visible = true
	hud_layer.visible = false
	pause_layer.visible = false
	settings_layer.visible = false

func _new_game() -> void:
	player.position = Vector3(0, 1.2, 18)
	yaw = 0.0
	pitch = -0.18
	player_money = 1000
	day_count = 1
	_update_status()
	_start_playing()

func _continue_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		_load_game()
	else:
		_new_game()

func _start_playing() -> void:
	get_tree().paused = false
	is_playing = true
	is_paused = false
	menu_layer.visible = false
	hud_layer.visible = true
	pause_layer.visible = false
	settings_layer.visible = false
	_update_status()

func _pause_game() -> void:
	if not is_playing:
		return
	is_paused = true
	get_tree().paused = true
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_layer.visible = true

func _resume_game() -> void:
	pause_layer.visible = false
	settings_layer.visible = false
	is_paused = false
	get_tree().paused = false

func _save_game() -> void:
	var data := {
		"version": 1,
		"player_position": [player.position.x, player.position.y, player.position.z],
		"player_rotation_y": yaw,
		"player_money": player_money,
		"day_count": day_count
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()
		status_label.text = "GAME SAVED  |  Day %d  |  $%d" % [day_count, player_money]

func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var p = parsed.get("player_position", [0.0, 1.2, 18.0])
		if p.size() == 3:
			player.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		yaw = float(parsed.get("player_rotation_y", 0.0))
		player_money = int(parsed.get("player_money", 1000))
		day_count = int(parsed.get("day_count", 1))
		_update_status()
		_start_playing()
		if is_paused:
			get_tree().paused = false

func _return_to_menu() -> void:
	get_tree().paused = false
	_show_main_menu()

func _open_settings_from_menu() -> void:
	menu_layer.visible = false
	settings_layer.visible = true

func _open_settings_from_pause() -> void:
	pause_layer.visible = false
	settings_layer.visible = true

func _close_settings() -> void:
	settings_layer.visible = false
	if is_playing:
		pause_layer.visible = true
	else:
		menu_layer.visible = true

func _exit_game() -> void:
	get_tree().quit()

func _update_status() -> void:
	if status_label:
		status_label.text = "Zara City  |  Day %d  |  $%d" % [day_count, player_money]

func _process(delta: float) -> void:
	if not is_playing or is_paused:
		return
	var direction := Vector3.ZERO
	if move_flags.forward:
		direction.z -= 1.0
	if move_flags.back:
		direction.z += 1.0
	if move_flags.left:
		direction.x -= 1.0
	if move_flags.right:
		direction.x += 1.0
	direction = direction.normalized()
	var basis_dir := Basis(Vector3.UP, yaw) * direction
	player.velocity.x = basis_dir.x * 5.0
	player.velocity.z = basis_dir.z * 5.0
	player.velocity.y -= 20.0 * delta
	player.move_and_slide()
	camera_pivot.rotation.y = yaw
	camera.rotation.x = pitch

func _input(event: InputEvent) -> void:
	if not is_playing or is_paused:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			last_touch = event.position
			look_dragging = event.position.x > get_viewport().get_visible_rect().size.x * 0.38
		else:
			look_dragging = false
	elif event is InputEventScreenDrag and look_dragging:
		var delta_pos := event.position - last_touch
		last_touch = event.position
		yaw -= delta_pos.x * 0.006
		pitch = clamp(pitch - delta_pos.y * 0.004, -0.85, 0.25)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		yaw -= event.relative.x * 0.004
		pitch = clamp(pitch - event.relative.y * 0.003, -0.85, 0.25)
