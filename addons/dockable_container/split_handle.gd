@tool
class_name SplitHandle
extends Control

const SPLIT_THEME_CLASS: PackedStringArray = [
	"HSplitContainer",  # SPLIT_THEME_CLASS[DockableLayoutSplit.Direction.HORIZONTAL]
	"VSplitContainer",  # SPLIT_THEME_CLASS[DockableLayoutSplit.Direction.VERTICAL]
]

const SPLIT_MOUSE_CURSOR_SHAPE: Array[Control.CursorShape] = [
	Control.CURSOR_HSPLIT,  # SPLIT_MOUSE_CURSOR_SHAPE[DockableLayoutSplit.Direction.HORIZONTAL]
	Control.CURSOR_VSPLIT,  # SPLIT_MOUSE_CURSOR_SHAPE[DockableLayoutSplit.Direction.VERTICAL]
]

@export var custom_separation: int = -1:
	set(value):
		_custom_separation = value
		queue_redraw()
	get:
		return _custom_separation

@export var handle_width: int = -1:
	set(value):
		_handle_width = value
		queue_redraw()
	get:
		return _handle_width

var _custom_separation := -1
var _handle_width := -1

var layout_split: DockableLayoutSplit
var first_minimum_size: Vector2
var second_minimum_size: Vector2

var _parent_rect: Rect2
var _mouse_hovering := false
var _dragging := false


func _ready() -> void:
	set_process_input(false)


func _draw() -> void:
	var theme_class := SPLIT_THEME_CLASS[layout_split.direction]
	var icon := get_theme_icon("grabber", theme_class)
	var autohide := bool(get_theme_constant("autohide", theme_class))
	if not icon or (autohide and not _mouse_hovering and not _dragging):
		return

	draw_texture(icon, (size - icon.get_size()) * 0.5)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			layout_split.percent = 0.5
			_stop_dragging()
			accept_event()
		elif event.is_pressed():
			_start_dragging()
			accept_event()
		else:
			_stop_dragging()
			accept_event()


func _input(event: InputEvent) -> void:
	if not _dragging:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
		_stop_dragging()
	elif event is InputEventMouseMotion:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_stop_dragging()
			return

		var parent := get_parent_control()
		if not parent or not layout_split or _parent_rect.size.x <= 0.0 or _parent_rect.size.y <= 0.0:
			return

		var mouse_in_parent := parent.get_local_mouse_position()
		if layout_split.is_horizontal():
			layout_split.percent = clampf(
				(mouse_in_parent.x - _parent_rect.position.x) / _parent_rect.size.x,
				0.0,
				1.0
			)
		else:
			layout_split.percent = clampf(
				(mouse_in_parent.y - _parent_rect.position.y) / _parent_rect.size.y,
				0.0,
				1.0
			)


func _start_dragging() -> void:
	_dragging = true
	set_split_cursor(true)
	set_process_input(true)
	if bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
		queue_redraw()


func _stop_dragging() -> void:
	if not _dragging:
		return
	_dragging = false
	set_process_input(false)
	if not _mouse_hovering:
		set_split_cursor(false)
	if layout_split and bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		_mouse_hovering = true
		set_split_cursor(true)
		if layout_split and bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
			queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_mouse_hovering = false
		if not _dragging:
			set_split_cursor(false)
		if layout_split and bool(get_theme_constant("autohide", SPLIT_THEME_CLASS[layout_split.direction])):
			queue_redraw()
	elif (
		what == NOTIFICATION_FOCUS_EXIT
		or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT
		or what == NOTIFICATION_APPLICATION_FOCUS_OUT
		or what == NOTIFICATION_EXIT_TREE
		or what == NOTIFICATION_VISIBILITY_CHANGED
	):
		_stop_dragging()


func get_layout_minimum_size() -> Vector2:
	if not layout_split:
		return Vector2.ZERO
	var separation := _get_separation()
	if layout_split.is_horizontal():
		return Vector2(
			first_minimum_size.x + separation + second_minimum_size.x,
			maxf(first_minimum_size.y, second_minimum_size.y)
		)
	else:
		return Vector2(
			maxf(first_minimum_size.x, second_minimum_size.x),
			first_minimum_size.y + separation + second_minimum_size.y
		)


func set_split_cursor(value: bool) -> void:
	if value:
		mouse_default_cursor_shape = SPLIT_MOUSE_CURSOR_SHAPE[layout_split.direction]
	else:
		mouse_default_cursor_shape = CURSOR_ARROW


func _get_separation() -> int:
	if _custom_separation >= 0:
		return _custom_separation
	return get_theme_constant("separation", SPLIT_THEME_CLASS[layout_split.direction])


func _get_handle_width() -> int:
	if _handle_width >= 0:
		return _handle_width
	return _get_separation()


func get_split_rects(rect: Rect2) -> Dictionary:
	_parent_rect = rect
	var separation := _get_separation()
	var handle_width := _get_handle_width()
	var origin := rect.position
	var percent := layout_split.percent
	if layout_split.is_horizontal():
		var split_offset := clampf(
			rect.size.x * percent - separation * 0.5,
			first_minimum_size.x,
			rect.size.x - second_minimum_size.x - separation
		)
		var second_width := rect.size.x - split_offset - separation
		var handle_offset := (handle_width - separation) * 0.5

		return {
			"first": Rect2(origin.x, origin.y, split_offset, rect.size.y),
			"self": Rect2(origin.x + split_offset - handle_offset, origin.y, handle_width, rect.size.y),
			"second":
			Rect2(origin.x + split_offset + separation, origin.y, second_width, rect.size.y),
		}
	else:
		var split_offset := clampf(
			rect.size.y * percent - separation * 0.5,
			first_minimum_size.y,
			rect.size.y - second_minimum_size.y - separation
		)
		var second_height := rect.size.y - split_offset - separation
		var handle_offset := (handle_width - separation) * 0.5

		return {
			"first": Rect2(origin.x, origin.y, rect.size.x, split_offset),
			"self": Rect2(origin.x, origin.y + split_offset - handle_offset, rect.size.x, handle_width),
			"second":
			Rect2(origin.x, origin.y + split_offset + separation, rect.size.x, second_height),
		}
