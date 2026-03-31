extends RefCounted
## DialogFactory - lightweight popup builders for simple message/confirmation dialogs.

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")

static func show_message(parent: Node, title: String, message: String, scale: float, base_size: Vector2 = Vector2(520, 260)) -> AcceptDialog:
	var dialog = AcceptDialog.new()
	dialog.title = title
	parent.add_child(dialog)
	_attach_dialog_body(dialog, message, base_size)
	UIControlScaler.apply_dialog_scale(dialog, scale)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	UIControlScaler.popup_center_scaled(dialog, base_size, scale)
	return dialog

static func create_confirmation(parent: Node, title: String, message: String, ok_text: String, cancel_text: String, scale: float, base_size: Vector2 = Vector2(560, 220)) -> ConfirmationDialog:
	var dialog = ConfirmationDialog.new()
	dialog.title = title
	dialog.ok_button_text = ok_text
	dialog.cancel_button_text = cancel_text
	parent.add_child(dialog)
	_attach_dialog_body(dialog, message, base_size)
	UIControlScaler.apply_dialog_scale(dialog, scale)
	dialog.set_meta("popup_base_size", base_size)
	return dialog

static func create_choice_dialog(parent: Node, title: String, message: String, choices: Array, scale: float, base_size: Vector2 = Vector2(700, 360)) -> AcceptDialog:
	var dialog = AcceptDialog.new()
	dialog.title = title
	parent.add_child(dialog)
	_attach_dialog_body(dialog, message, base_size)
	if dialog.get_ok_button():
		dialog.get_ok_button().hide()
	for choice in choices:
		if not (choice is Dictionary):
			continue
		var action_id = str(choice.get("id", "")).strip_edges()
		var label = str(choice.get("label", action_id)).strip_edges()
		if action_id == "" or label == "":
			continue
		dialog.add_button(label, false, action_id)
	UIControlScaler.apply_dialog_scale(dialog, scale)
	dialog.set_meta("popup_base_size", base_size)
	return dialog

static func _attach_dialog_body(dialog: Window, message: String, base_size: Vector2) -> void:
	if dialog.has_meta("custom_dialog_body"):
		var existing_body = dialog.get_meta("custom_dialog_body")
		if existing_body is RichTextLabel:
			existing_body.text = message
		return

	if dialog is AcceptDialog:
		(dialog as AcceptDialog).dialog_text = ""
	if dialog is ConfirmationDialog:
		(dialog as ConfirmationDialog).dialog_text = ""

	var body_margin = MarginContainer.new()
	body_margin.add_theme_constant_override("margin_left", 12)
	body_margin.add_theme_constant_override("margin_right", 12)
	body_margin.add_theme_constant_override("margin_top", 10)
	body_margin.add_theme_constant_override("margin_bottom", 10)
	body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialog.add_child(body_margin)

	var body = RichTextLabel.new()
	body.bbcode_enabled = false
	body.fit_content = false
	body.scroll_active = true
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(body, Vector2(max(260.0, base_size.x - 72.0), max(100.0, base_size.y - 110.0)))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(body, 12)
	body.add_theme_font_size_override("normal_font_size", UIControlScaler.scale_font_size(12, 1.0))
	body.text = message
	body_margin.add_child(body)

	dialog.set_meta("custom_dialog_body", body)
