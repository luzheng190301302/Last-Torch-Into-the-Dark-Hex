extends RefCounted
## UIControlScaler - shared helpers for scaling Control trees using stored base metadata.

const TEXT_SCALE_MULTIPLIER := 1.2

static func set_base_font_size(control: Control, size_value: int) -> void:
	control.set_meta("base_font_size", size_value)
	_apply_font_override(control, scale_font_size(size_value, _get_current_scale()))

static func set_base_min_size(control: Control, min_size: Vector2) -> void:
	control.set_meta("base_custom_minimum_size", min_size)
	control.custom_minimum_size = min_size * _get_current_scale()

static func apply_scale_recursive(node: Node, scale: float) -> void:
	if node is Control:
		var control := node as Control
		if control.has_meta("base_font_size"):
			_apply_font_override(control, scale_font_size(int(control.get_meta("base_font_size")), scale))
		if control.has_meta("base_custom_minimum_size"):
			control.custom_minimum_size = (control.get_meta("base_custom_minimum_size") as Vector2) * scale
	for child in node.get_children():
		apply_scale_recursive(child, scale)

static func apply_dialog_scale(dialog: Window, scale: float, content_font_size: int = 12, title_font_size: int = 13) -> void:
	var scaled_content_size = scale_font_size(content_font_size, scale)
	var scaled_title_size = scale_font_size(title_font_size, scale)
	dialog.add_theme_font_size_override("font_size", scaled_content_size)
	dialog.add_theme_font_size_override("title_font_size", scaled_title_size)
	dialog.add_theme_constant_override("title_height", max(28, roundi(float(scaled_title_size) * 1.6)))
	_apply_dialog_child_fonts(dialog, scale, content_font_size)
	_apply_dialog_child_sizes(dialog, scale)
	if dialog is AcceptDialog:
		var accept_dialog := dialog as AcceptDialog
		if accept_dialog.get_ok_button():
			accept_dialog.get_ok_button().add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	if dialog is ConfirmationDialog:
		var confirmation_dialog := dialog as ConfirmationDialog
		if confirmation_dialog.get_cancel_button():
			confirmation_dialog.get_cancel_button().add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))

static func popup_center_scaled(window: Window, base_size: Vector2, scale: float) -> void:
	window.popup_centered(base_size * scale)

static func scale_font_size(size_value: int, scale: float = 1.0) -> int:
	return max(8, roundi(float(size_value) * TEXT_SCALE_MULTIPLIER * scale))

static func _get_current_scale() -> float:
	return maxf(0.1, float(GameData.get_ui_scale()))

static func _apply_font_override(control: Control, size_value: int) -> void:
	if control is RichTextLabel:
		(control as RichTextLabel).add_theme_font_size_override("normal_font_size", size_value)
	else:
		control.add_theme_font_size_override("font_size", size_value)

static func _apply_dialog_child_fonts(node: Node, scale: float, content_font_size: int) -> void:
	if node is Label:
		(node as Label).add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	elif node is Button:
		(node as Button).add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	elif node is LineEdit:
		(node as LineEdit).add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	elif node is TextEdit:
		(node as TextEdit).add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	elif node is OptionButton:
		(node as OptionButton).add_theme_font_size_override("font_size", scale_font_size(content_font_size, scale))
	elif node is RichTextLabel:
		(node as RichTextLabel).add_theme_font_size_override("normal_font_size", scale_font_size(content_font_size, scale))
	for child in node.get_children():
		_apply_dialog_child_fonts(child, scale, content_font_size)

static func _apply_dialog_child_sizes(node: Node, scale: float) -> void:
	if node is Control:
		var control := node as Control
		if control.has_meta("base_custom_minimum_size"):
			control.custom_minimum_size = (control.get_meta("base_custom_minimum_size") as Vector2) * scale
	for child in node.get_children():
		_apply_dialog_child_sizes(child, scale)
