class_name SettingsPopup
extends HudPopup
## Settings, cloud sync, account linking and leaderboard popup.

var _cloud_overlay: Control
var _lbl_cloud_status: Label
var _edit_display_name: LineEdit
var _lbl_account: Label
var _edit_email: LineEdit
var _edit_code: LineEdit
var _btn_secure: Button
var _btn_signin: Button
var _btn_verify: Button
var _account_flow: String = ""  # "", "link" or "signin": which code we are waiting for
var _account_busy: bool = false
var _btn_cloud_sync: Button
var _btn_cloud_refresh: Button
var _btn_sfx_toggle: Button
var _btn_bgm_toggle: Button
var _btn_dmg_toggle: Button
var _btn_shake_toggle: Button
var _btn_notation_toggle: Button
var _btn_motion_toggle: Button
var _btn_language: Button
var _lb_list: VBoxContainer


func build() -> void:
	var root_ctrl := hud.get_parent() as Control
	if root_ctrl == null:
		return
	_cloud_overlay = ColorRect.new()
	_cloud_overlay.color = Color(0.05, 0.04, 0.09, 0.80)
	_cloud_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloud_overlay.visible = false
	_cloud_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child.call_deferred(_cloud_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloud_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316, 500)
	panel.add_theme_stylebox_override("panel", _kit.style_panel)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49))
	title.text = "SETTINGS, CLOUD & RANK"
	var close_btn := _kit.make_btn("X", Vector2(28, 22), 8)
	close_btn.pressed.connect(close)
	hdr.add_child(title)
	hdr.add_child(close_btn)
	vb.add_child(hdr)

	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 6)
	_btn_sfx_toggle = _kit.make_btn("", Vector2(0, 24), 8)
	_btn_sfx_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sfx_toggle.pressed.connect(_on_toggle_sfx)
	_btn_bgm_toggle = _kit.make_btn("", Vector2(0, 24), 8)
	_btn_bgm_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_bgm_toggle.pressed.connect(_on_toggle_bgm)
	audio_row.add_child(_btn_sfx_toggle)
	audio_row.add_child(_btn_bgm_toggle)
	vb.add_child(audio_row)

	var display_row := HBoxContainer.new()
	display_row.add_theme_constant_override("separation", 4)
	_btn_dmg_toggle = _kit.make_btn("", Vector2(0, 24), 7)
	_btn_dmg_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_dmg_toggle.pressed.connect(_on_toggle_damage_numbers)
	_btn_shake_toggle = _kit.make_btn("", Vector2(0, 24), 7)
	_btn_shake_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shake_toggle.pressed.connect(_on_toggle_shake)
	_btn_notation_toggle = _kit.make_btn("", Vector2(0, 24), 7)
	_btn_notation_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_notation_toggle.pressed.connect(_on_toggle_notation)
	display_row.add_child(_btn_dmg_toggle)
	display_row.add_child(_btn_shake_toggle)
	display_row.add_child(_btn_notation_toggle)
	vb.add_child(display_row)

	var comfort_row := HBoxContainer.new()
	comfort_row.add_theme_constant_override("separation", 4)
	_btn_motion_toggle = _kit.make_btn("", Vector2(0, 24), 7)
	_btn_motion_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_motion_toggle.pressed.connect(_on_toggle_motion)
	_btn_language = _kit.make_btn("", Vector2(0, 24), 7)
	_btn_language.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_language.pressed.connect(_on_toggle_language)
	comfort_row.add_child(_btn_motion_toggle)
	comfort_row.add_child(_btn_language)
	vb.add_child(comfort_row)

	_lbl_cloud_status = Label.new()
	_lbl_cloud_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_cloud_status.add_theme_font_size_override("font_size", 8)
	_lbl_cloud_status.add_theme_color_override("font_color", Color(0.75, 0.73, 0.84))
	vb.add_child(_lbl_cloud_status)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 4)
	_edit_display_name = LineEdit.new()
	_edit_display_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_display_name.max_length = 20
	_edit_display_name.placeholder_text = "Display name"
	_edit_display_name.text = str(SupabaseClient.display_name)
	_edit_display_name.add_theme_font_size_override("font_size", 8)
	name_row.add_child(_edit_display_name)
	_btn_cloud_sync = _kit.make_btn("SYNC NOW", Vector2(82, 24), 8)
	_btn_cloud_sync.pressed.connect(_on_cloud_sync_pressed)
	name_row.add_child(_btn_cloud_sync)
	vb.add_child(name_row)

	_lbl_account = Label.new()
	_lbl_account.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_account.add_theme_font_size_override("font_size", 8)
	vb.add_child(_lbl_account)
	_edit_email = LineEdit.new()
	_edit_email.placeholder_text = "Email"
	_edit_email.max_length = 254
	_edit_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_edit_email.add_theme_font_size_override("font_size", 8)
	vb.add_child(_edit_email)
	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 4)
	_btn_secure = _kit.make_btn("SECURE ACCOUNT", Vector2(0, 24), 7)
	_btn_secure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_secure.pressed.connect(_on_account_request.bind("link"))
	_btn_signin = _kit.make_btn("SIGN IN (OTHER DEVICE)", Vector2(0, 24), 7)
	_btn_signin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_signin.pressed.connect(_on_account_request.bind("signin"))
	acc_row.add_child(_btn_secure)
	acc_row.add_child(_btn_signin)
	vb.add_child(acc_row)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 4)
	_edit_code = LineEdit.new()
	_edit_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_code.placeholder_text = "6-digit code"
	_edit_code.max_length = 10
	_edit_code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_edit_code.add_theme_font_size_override("font_size", 8)
	code_row.add_child(_edit_code)
	_btn_verify = _kit.make_btn("VERIFY", Vector2(72, 24), 8)
	_btn_verify.pressed.connect(_on_account_verify)
	code_row.add_child(_btn_verify)
	vb.add_child(code_row)

	var lb_hdr := HBoxContainer.new()
	var lb_title := Label.new()
	lb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb_title.add_theme_font_size_override("font_size", 9)
	lb_title.add_theme_color_override("font_color", Color(0.44, 0.78, 0.91))
	lb_title.text = "TOP SLAYERS"
	_btn_cloud_refresh = _kit.make_btn("REFRESH", Vector2(72, 22), 8)
	_btn_cloud_refresh.pressed.connect(_on_cloud_refresh_pressed)
	lb_hdr.add_child(lb_title)
	lb_hdr.add_child(_btn_cloud_refresh)
	vb.add_child(lb_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_lb_list = VBoxContainer.new()
	_lb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_lb_list)

	refresh()


func open() -> void:
	if _cloud_overlay == null:
		return
	_cloud_overlay.visible = true
	_edit_display_name.text = str(SupabaseClient.display_name)
	refresh()
	if SupabaseClient.is_enabled():
		SupabaseClient.fetch_leaderboard(10)


func close() -> void:
	if _cloud_overlay != null:
		_cloud_overlay.visible = false


func _on_cloud_sync_pressed() -> void:
	var raw_name: String = _edit_display_name.text.strip_edges()
	if raw_name.length() >= 2:
		SupabaseClient.set_display_name(raw_name.left(20))
	if not SaveManager.sync_cloud_now():
		hud.show_toast("LOCAL_ONLY: configure godot/config.gd")
		return
	refresh()


func _on_cloud_refresh_pressed() -> void:
	if not SupabaseClient.is_enabled():
		hud.show_toast("LOCAL_ONLY: configure godot/config.gd")
		return
	SupabaseClient.fetch_leaderboard(10)


func on_cloud_status_changed(_status: String) -> void:
	refresh()


func on_leaderboard_updated(_entries: Array) -> void:
	refresh()


func _on_toggle_sfx() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("toggle_sfx")
	refresh()


func _on_toggle_bgm() -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("toggle_bgm")
	refresh()


func refresh() -> void:
	if _cloud_overlay == null:
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if _btn_sfx_toggle != null and am != null:
		_btn_sfx_toggle.text = "SFX: %s" % _on_off(bool(am.get("sfx_enabled")))
	if _btn_bgm_toggle != null and am != null:
		_btn_bgm_toggle.text = "BGM: %s" % _on_off(bool(am.get("bgm_enabled")))
	if _btn_dmg_toggle != null:
		_btn_dmg_toggle.text = Loc.t("DMG NUM: %s") % _on_off(GameSettings.damage_numbers)
		_btn_shake_toggle.text = Loc.t("SHAKE: %s") % _on_off(GameSettings.screen_shake)
		_btn_motion_toggle.text = Loc.t("REDUCE MOTION: %s") % _on_off(GameSettings.reduce_motion)
		_btn_language.text = "BAHASA: INDONESIA" if GameSettings.language == Loc.INDONESIAN else "LANGUAGE: ENGLISH"
		_btn_notation_toggle.text = Loc.t("NUM: %s") % ("1.2e3" if GameSettings.notation == GameSettings.NOTATION_SCIENTIFIC else "1.2K")
	var enabled: bool = SupabaseClient.is_enabled()
	_btn_cloud_sync.disabled = not enabled
	_btn_cloud_refresh.disabled = not enabled
	_edit_display_name.editable = enabled
	if enabled:
		var uid_short: String = SupabaseClient.user_id.left(8) if not SupabaseClient.user_id.is_empty() else Loc.t("GUEST")
		_lbl_cloud_status.text = Loc.t("Status: %s | ID: %s") % [Loc.t(SupabaseClient.status_text), uid_short]
	else:
		_lbl_cloud_status.text = "Mode: LOCAL_ONLY (user://save.json)\nSet godot/config.gd to enable Supabase sync."

	_refresh_account_section(enabled)

	_kit.clear_container(_lb_list)
	var entries: Array = SupabaseClient.leaderboard
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.add_theme_font_size_override("font_size", 8)
		empty_lbl.add_theme_color_override("font_color", Color(0.65, 0.63, 0.74))
		empty_lbl.text = "No leaderboard entries yet." if enabled else "Leaderboard requires cloud mode."
		_lb_list.add_child(empty_lbl)
		return
	for i in range(entries.size()):
		var entry: Variant = entries[i]
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var row := _kit.make_card()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(24, 0)
		rank_lbl.add_theme_font_size_override("font_size", 8)
		rank_lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.49) if i < 3 else Color(0.85, 0.84, 0.92))
		rank_lbl.text = "#%d" % (i + 1)

		var nm_lbl := Label.new()
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.add_theme_font_size_override("font_size", 8)
		nm_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a name, not a text
		nm_lbl.text = str(d.get("display_name", "Slayer"))

		var st_lbl := Label.new()
		st_lbl.add_theme_font_size_override("font_size", 8)
		st_lbl.add_theme_color_override("font_color", Color(0.44, 0.78, 0.91))
		var asc: int = int(d.get("ascensions", 0))
		st_lbl.text = "%sSTG %d | Lv.%d" % ["ASC %d | " % asc if asc > 0 else "", int(d.get("max_stage_reached", 1)), int(d.get("level", 1))]

		hb.add_child(rank_lbl)
		hb.add_child(nm_lbl)
		hb.add_child(st_lbl)
		_lb_list.add_child(row)


func _refresh_account_section(enabled: bool) -> void:
	if _lbl_account == null:
		return
	var anon: bool = bool(SupabaseClient.is_anonymous)
	var email: String = str(SupabaseClient.account_email)
	if not enabled:
		_lbl_account.text = "ACCOUNT: cloud mode required."
	elif _account_flow == "link":
		_lbl_account.text = "ACCOUNT: code sent to your email. Enter it to secure this account."
	elif _account_flow == "signin":
		_lbl_account.text = "ACCOUNT: code sent. Signing in REPLACES this device's progress with the account's cloud save."
	elif not anon and not email.is_empty():
		_lbl_account.text = Loc.t("ACCOUNT: secured (%s). Use SIGN IN with this email on another device.") % _mask_email(email)
	else:
		_lbl_account.text = "ACCOUNT: guest. Secure it with your email to keep your save and play on other devices."
	_lbl_account.add_theme_color_override("font_color", Color(0.56, 0.90, 0.56) if (enabled and not anon) else Color(0.75, 0.73, 0.84))
	var idle: bool = enabled and not _account_busy
	_edit_email.editable = idle
	_btn_secure.disabled = not idle or not anon
	_btn_signin.disabled = not idle
	_edit_code.editable = idle and not _account_flow.is_empty()
	_btn_verify.disabled = not idle or _account_flow.is_empty()


static func _on_off(on: bool) -> String:
	return Loc.t("ON" if on else "OFF")


static func _mask_email(email: String) -> String:
	var at: int = email.find("@")
	if at <= 1:
		return email
	return email.left(1) + "***" + email.substr(at)


func _on_account_request(flow: String) -> void:
	var email: String = _edit_email.text.strip_edges()
	_account_busy = true
	_refresh_account_section(SupabaseClient.is_enabled())
	if flow == "link":
		SupabaseClient.request_link_email(email, _on_account_code_sent.bind(flow))
	else:
		SupabaseClient.request_signin_code(email, _on_account_code_sent.bind(flow))


func _on_account_code_sent(res: Dictionary, flow: String) -> void:
	_account_busy = false
	if bool(res.get("ok", false)):
		_account_flow = flow
		_edit_code.text = ""
		hud.show_toast("Code sent! Check your email.")
	else:
		hud.show_toast(Loc.t("Account: %s") % str(res.get("error", "ERR")))
	_refresh_account_section(SupabaseClient.is_enabled())


func _on_account_verify() -> void:
	var email: String = _edit_email.text.strip_edges()
	var code: String = _edit_code.text.strip_edges()
	_account_busy = true
	_refresh_account_section(SupabaseClient.is_enabled())
	if _account_flow == "link":
		SupabaseClient.verify_link_email(email, code, _on_account_verified.bind("link"))
	else:
		SupabaseClient.verify_signin_code(email, code, _on_account_verified.bind("signin"))


func _on_account_verified(res: Dictionary, flow: String) -> void:
	_account_busy = false
	if not bool(res.get("ok", false)):
		hud.show_toast(Loc.t("Code rejected: %s") % str(res.get("error", "ERR")))
		_refresh_account_section(SupabaseClient.is_enabled())
		return
	_account_flow = ""
	_edit_code.text = ""
	if flow == "signin":
		hud.show_toast("Signed in! Loading your cloud save...")
		SaveManager.load_account_save()
	else:
		hud.show_toast("Account secured!")
		SaveManager.save_game(SaveManager.DEFAULT_SAVE_PATH, "manual")
	refresh()


func _on_toggle_damage_numbers() -> void:
	GameSettings.damage_numbers = not GameSettings.damage_numbers
	GameSettings.save_to_disk()
	refresh()


func _on_toggle_shake() -> void:
	GameSettings.screen_shake = not GameSettings.screen_shake
	GameSettings.save_to_disk()
	refresh()


func _on_toggle_motion() -> void:
	GameSettings.reduce_motion = not GameSettings.reduce_motion
	GameSettings.save_to_disk()
	refresh()


func _on_toggle_language() -> void:
	GameSettings.set_language(Loc.ENGLISH if GameSettings.language == Loc.INDONESIAN else Loc.INDONESIAN)
	GameSettings.save_to_disk()
	hud.on_language_changed()
	refresh()


func _on_toggle_notation() -> void:
	var sci: bool = GameSettings.notation == GameSettings.NOTATION_SCIENTIFIC
	GameSettings.set_notation(GameSettings.NOTATION_SUFFIX if sci else GameSettings.NOTATION_SCIENTIFIC)
	GameSettings.save_to_disk()
	# Every number on screen is formatted text: redraw the views that show them.
	hud.refresh_all()
	hud.equip_tab.refresh()
	hud.skill_tab.rebuild()
	hud.quest_tab.rebuild()
	refresh()


func is_open() -> bool:
	return _cloud_overlay != null and _cloud_overlay.visible


func on_back() -> void:
	close()
