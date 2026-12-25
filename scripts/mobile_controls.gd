extends Control

signal move_changed(value: Vector2)
signal look_changed(delta: Vector2)
signal jump_requested

var _stick_id := -1
var _look_id := -1
var _stick_origin := Vector2.ZERO
var _stick_value := Vector2.ZERO
var _last_look := Vector2.ZERO
var _jump_rect := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	var base := Vector2(112.0, size.y - 118.0)
	var knob := base + _stick_value * 58.0
	draw_circle(base, 66.0, Color(0.05, 0.07, 0.10, 0.30))
	draw_arc(base, 66.0, 0.0, TAU, 48, Color(0.82, 0.90, 1.0, 0.42), 3.0)
	draw_circle(knob, 29.0, Color(0.78, 0.86, 0.96, 0.55))
	draw_circle(Vector2(size.x - 94.0, size.y - 102.0), 43.0, Color(0.12, 0.18, 0.24, 0.45))
	draw_arc(Vector2(size.x - 94.0, size.y - 102.0), 43.0, 0.0, TAU, 48, Color(0.9, 0.95, 1.0, 0.6), 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(size.x - 109.0, size.y - 94.0), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < size.x * 0.48 and _stick_id == -1:
				_stick_id = event.index
				_stick_origin = Vector2(112.0, size.y - 118.0)
				_update_stick(event.position)
			elif event.position.distance_to(Vector2(size.x - 94.0, size.y - 102.0)) < 58.0:
				jump_requested.emit()
			elif event.position.x > size.x * 0.50 and _look_id == -1:
				_look_id = event.index
				_last_look = event.position
		else:
			if event.index == _stick_id:
				_stick_id = -1
				_stick_value = Vector2.ZERO
				move_changed.emit(Vector2.ZERO)
				queue_redraw()
			if event.index == _look_id:
				_look_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_update_stick(event.position)
		elif event.index == _look_id:
			look_changed.emit(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_last_look = event.position
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		look_changed.emit(event.relative)

func _update_stick(position: Vector2) -> void:
	var base := Vector2(112.0, size.y - 118.0)
	_stick_value = (position - base).limit_length(58.0) / 58.0
	move_changed.emit(_stick_value)
	queue_redraw()
