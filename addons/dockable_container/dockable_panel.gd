@tool
class_name DockablePanel
extends TabContainer

signal tab_layout_changed(tab)

var leaf: DockableLayoutPanel:
	get:
		return get_leaf()
	set(value):
		set_leaf(value)
var show_tabs := true:
	get:
		return _show_tabs
	set(value):
		_show_tabs = value
		_handle_tab_visibility()
var hide_single_tab := false:
	get:
		return _hide_single_tab
	set(value):
		_hide_single_tab = value
		_handle_tab_visibility()

var _leaf: DockableLayoutPanel
var _show_tabs := true
var _hide_single_tab := false
var _drag_start_tab: int = -1
var _drag_start_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	drag_to_rearrange_enabled = true
	clip_tabs = true
	var tb := get_tab_bar()
	if tb:
		tb.clip_tabs = true
		tb.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS


func _enter_tree() -> void:
	active_tab_rearranged.connect(_on_tab_changed)
	tab_selected.connect(_on_tab_selected)
	tab_changed.connect(_on_tab_changed)
	var tb := get_tab_bar()
	if tb:
		if not tb.gui_input.is_connected(_on_tab_bar_gui_input):
			tb.gui_input.connect(_on_tab_bar_gui_input)
		if not tb.tab_close_pressed.is_connected(_on_tab_close_pressed):
			tb.tab_close_pressed.connect(_on_tab_close_pressed)


func _exit_tree() -> void:
	active_tab_rearranged.disconnect(_on_tab_changed)
	tab_selected.disconnect(_on_tab_selected)
	tab_changed.disconnect(_on_tab_changed)
	var tb := get_tab_bar()
	if tb:
		if tb.gui_input.is_connected(_on_tab_bar_gui_input):
			tb.gui_input.disconnect(_on_tab_bar_gui_input)
		if tb.tab_close_pressed.is_connected(_on_tab_close_pressed):
			tb.tab_close_pressed.disconnect(_on_tab_close_pressed)


func _on_tab_close_pressed(tab: int) -> void:
	_close_tab(tab)


func _on_tab_bar_gui_input(event: InputEvent) -> void:
	var tb := get_tab_bar()
	if not tb:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and drag_to_rearrange_enabled:
				_drag_start_tab = tb.get_tab_idx_at_point(event.position)
				_drag_start_pos = event.position
			else:
				_drag_start_tab = -1
		elif event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
			var tab_idx := tb.get_tab_idx_at_point(event.position)
			if tab_idx >= 0:
				_close_tab(tab_idx)
	elif event is InputEventMouseMotion and _drag_start_tab >= 0:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_drag_start_tab = -1
		elif not get_viewport().gui_is_dragging() and event.position.distance_to(_drag_start_pos) > 10.0:
			# Fallback for platforms (e.g. macOS) where InputEventMouseMotion.relative is zero during GUI drags
			var tab_idx := _drag_start_tab
			_drag_start_tab = -1
			if tab_idx < get_tab_count():
				var drag_data := {
					"type": "tab",
					"tab_type": "tab_container_tab",
					"tab_index": tab_idx,
					"from_path": tb.get_path(),
				}
				var preview := Label.new()
				preview.text = get_tab_title(tab_idx)
				tb.force_drag(drag_data, preview)


func _close_tab(tab: int) -> void:
	var control := get_tab_control(tab)
	if control is DockableReferenceControl and control.reference_to:
		control = control.reference_to
	if is_instance_valid(control):
		control.visible = false
	var container := get_parent()
	while container and not (container is DockableContainer):
		container = container.get_parent()
	if container and container.has_method("set_control_hidden"):
		container.set_control_hidden(control, true)


func track_nodes(nodes: Array[Control], new_leaf: DockableLayoutPanel) -> void:
	_leaf = null  # avoid using previous leaf in tab_changed signals
	var min_size := mini(nodes.size(), get_child_count())
	# remove spare children
	for i in range(min_size, get_child_count()):
		var child := get_child(min_size) as DockableReferenceControl
		child.reference_to = null
		remove_child(child)
		child.queue_free()
	# add missing children
	for i in range(min_size, nodes.size()):
		var ref_control := DockableReferenceControl.new()
		add_child(ref_control)
	assert(nodes.size() == get_child_count(), "FIXME")
	# setup children
	for i in nodes.size():
		var ref_control := get_child(i) as DockableReferenceControl
		ref_control.reference_to = nodes[i]
		set_tab_title(i, nodes[i].name)
	set_leaf(new_leaf)
	_handle_tab_visibility()
	var tb := get_tab_bar()
	if tb:
		tb.clip_tabs = true
		tb.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
		if not tb.gui_input.is_connected(_on_tab_bar_gui_input):
			tb.gui_input.connect(_on_tab_bar_gui_input)
		if not tb.tab_close_pressed.is_connected(_on_tab_close_pressed):
			tb.tab_close_pressed.connect(_on_tab_close_pressed)
	# Ensure the active tab control is visible and others hidden
	_refresh_tab_control_visibility()


func get_child_rect() -> Rect2:
	var control := get_current_tab_control()
	return Rect2(position + control.position, control.size)


func set_leaf(value: DockableLayoutPanel) -> void:
	_leaf = value
	if get_tab_count() > 0 and value:
		current_tab = clampi(value.current_tab, 0, get_tab_count() - 1)
	_refresh_tab_control_visibility()


func _refresh_tab_control_visibility() -> void:
	var active_tab_idx := current_tab
	for i in range(get_child_count()):
		var ref_ctl := get_child(i) as DockableReferenceControl
		if ref_ctl and is_instance_valid(ref_ctl.reference_to):
			ref_ctl.reference_to.visible = (i == active_tab_idx)


func get_leaf() -> DockableLayoutPanel:
	return _leaf


func get_layout_minimum_size() -> Vector2:
	return get_combined_minimum_size()


func _on_tab_selected(tab: int) -> void:
	if _leaf:
		_leaf.current_tab = tab


func _on_tab_changed(tab: int) -> void:
	if not _leaf:
		return
	var control := get_tab_control(tab)
	if not control:
		return
	var tab_name := control.name
	var name_index_in_leaf := _leaf.find_name(tab_name)
	if name_index_in_leaf != tab:  # NOTE: this handles added tabs (index == -1)
		tab_layout_changed.emit(tab)


func _handle_tab_visibility() -> void:
	if _hide_single_tab and get_tab_count() == 1:
		tabs_visible = false
	else:
		tabs_visible = _show_tabs
