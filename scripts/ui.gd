extends CanvasLayer
## Interfaz: marcador, menú, pausa, fin de partida y tienda de chispas. Todo construido en código.

signal play_pressed
signal menu_pressed
signal pause_pressed
signal resume_pressed
signal revive_pressed
signal double_pressed

var theme := Theme.new()
var root := Control.new()
var hud := Control.new()
var score_lbl := Label.new()
var coin_lbl := Label.new()
var combo_lbl := Label.new()
var hint_lbl := Label.new()
var menu := Control.new()
var best_lbl := Label.new()
var menu_coins_lbl := Label.new()
var sound_btn := Button.new()
var over := Control.new()
var over_score := Label.new()
var over_best := Label.new()
var over_coins := Label.new()
var revive_btn := Button.new()
var double_btn := Button.new()
var pause_panel := Control.new()
var shop := Control.new()
var shop_coins := Label.new()
var shop_grid := GridContainer.new()
var _combo_tween: Tween


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_theme()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()
	_build_menu()
	_build_over()
	_build_pause()
	_build_shop()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	show_menu()


func _build_theme() -> void:
	theme.default_font_size = 34
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.08)
	normal.border_color = Color(1, 1, 1, 0.55)
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(40)
	normal.content_margin_left = 36
	normal.content_margin_right = 36
	normal.content_margin_top = 20
	normal.content_margin_bottom = 20
	var hover := normal.duplicate()
	hover.bg_color = Color(1, 1, 1, 0.16)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(1, 1, 1, 0.28)
	var disabled := normal.duplicate()
	disabled.border_color = Color(1, 1, 1, 0.18)
	disabled.bg_color = Color(1, 1, 1, 0.03)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(1, 1, 1))
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	theme.set_color("font_color", "Label", Color(1, 1, 1))
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	theme.set_constant("shadow_offset_y", "Label", 3)
	theme.set_constant("separation", "VBoxContainer", 22)


func _label(lbl: Label, size: int, text := "") -> Label:
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _button(text: String, cb: Callable, btn: Button = null, big := false) -> Button:
	if btn == null:
		btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(440, 96 if big else 80)
	if big:
		btn.add_theme_font_size_override("font_size", 44)
	btn.pressed.connect(cb)
	btn.pressed.connect(func(): Sfx.note(5))
	return btn


func _screen(c: Control, dim := 0.0) -> VBoxContainer:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP if dim > 0.0 else Control.MOUSE_FILTER_IGNORE
	if dim > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(0.0, 0.0, 0.03, dim)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)
	root.add_child(c)
	return box


func _build_hud() -> void:
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	_label(score_lbl, 88, "0")
	score_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	score_lbl.position.y = 40
	hud.add_child(score_lbl)
	_label(combo_lbl, 40, "")
	combo_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	combo_lbl.position.y = 160
	combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	hud.add_child(combo_lbl)
	_label(coin_lbl, 36, "● 0")
	coin_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	coin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coin_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	coin_lbl.offset_left = -260
	coin_lbl.offset_right = -36
	coin_lbl.offset_top = 64
	hud.add_child(coin_lbl)
	_label(hint_lbl, 34, "Toca para soltarte de la órbita")
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_lbl.offset_top = -260
	hint_lbl.modulate.a = 0.8
	hud.add_child(hint_lbl)
	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(88, 88)
	pause_btn.position = Vector2(28, 52)
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	pause_btn.focus_mode = Control.FOCUS_NONE
	hud.add_child(pause_btn)


func _build_menu() -> void:
	var box := _screen(menu)
	box.add_child(_label(Label.new(), 120, "ÓRBITA"))
	box.add_child(_label(Label.new(), 32, "Un toque. Un salto. Sin fin."))
	box.add_child(_label(best_lbl, 36))
	box.add_child(_label(menu_coins_lbl, 32))
	menu_coins_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	var sp := Control.new()
	sp.custom_minimum_size.y = 400
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sp)
	box.add_child(_button("JUGAR", func(): play_pressed.emit(), null, true))
	box.add_child(_button("CHISPAS", show_shop))
	box.add_child(_button("", _toggle_sound, sound_btn))
	if Ads.is_active():
		box.add_child(_button("PRIVACIDAD", func(): Ads.show_privacy_options()))


func _build_over() -> void:
	var box := _screen(over, 0.55)
	box.add_child(_label(Label.new(), 48, "FIN DE LA PARTIDA"))
	box.add_child(_label(over_score, 120))
	box.add_child(_label(over_best, 36))
	box.add_child(_label(over_coins, 34))
	over_coins.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	box.add_child(_button("", func(): revive_pressed.emit(), revive_btn, true))
	box.add_child(_button("", func(): double_pressed.emit(), double_btn))
	box.add_child(_button("JUGAR OTRA VEZ", func(): play_pressed.emit(), null, true))
	box.add_child(_button("MENÚ", func(): menu_pressed.emit()))


func _build_pause() -> void:
	var box := _screen(pause_panel, 0.6)
	box.add_child(_label(Label.new(), 72, "PAUSA"))
	box.add_child(_button("CONTINUAR", func(): resume_pressed.emit(), null, true))
	box.add_child(_button("MENÚ", func(): menu_pressed.emit()))


func _build_shop() -> void:
	var box := _screen(shop, 0.75)
	box.add_child(_label(Label.new(), 64, "CHISPAS"))
	box.add_child(_label(shop_coins, 36))
	shop_coins.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	shop_grid.columns = 2
	shop_grid.add_theme_constant_override("h_separation", 20)
	shop_grid.add_theme_constant_override("v_separation", 20)
	box.add_child(shop_grid)
	box.add_child(_button("VOLVER", show_menu))


func _refresh_shop() -> void:
	shop_coins.text = "● %d" % Save.coins
	for c in shop_grid.get_children():
		c.queue_free()
	for i in Save.SKINS.size():
		var s: Dictionary = Save.SKINS[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 110)
		b.focus_mode = Control.FOCUS_NONE
		var col: Color = s.color
		if i == Save.skin:
			b.text = "✓ " + s.name
		elif Save.owned.has(i):
			b.text = s.name
		else:
			b.text = "%s  ● %d" % [s.name, s.price]
			b.disabled = Save.coins < s.price
		b.add_theme_font_size_override("font_size", 30)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(col, 0.22 if i == Save.skin else 0.1)
		st.border_color = col if not s.get("rainbow", false) else Color(1, 0.6, 0.9)
		st.set_border_width_all(4 if i == Save.skin else 2)
		st.set_corner_radius_all(30)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.pressed.connect(_on_skin.bind(i))
		shop_grid.add_child(b)


func _on_skin(i: int) -> void:
	if Save.buy_or_select(i):
		Sfx.coin()
	_refresh_shop()


func _toggle_sound() -> void:
	Save.sound = not Save.sound
	Save.save()
	Sfx.apply_sound()
	_refresh_menu()


func _refresh_menu() -> void:
	best_lbl.text = "Mejor marca: %d" % Save.best if Save.best > 0 else ""
	menu_coins_lbl.text = "● %d" % Save.coins
	sound_btn.text = "SONIDO: SÍ" if Save.sound else "SONIDO: NO"


func _hide_all() -> void:
	for c in [hud, menu, over, pause_panel, shop]:
		c.visible = false


func show_menu() -> void:
	_hide_all()
	_refresh_menu()
	menu.visible = true


func show_shop() -> void:
	_hide_all()
	_refresh_shop()
	shop.visible = true


func show_hud(first_run: bool) -> void:
	_hide_all()
	hud.visible = true
	score_lbl.text = "0"
	coin_lbl.text = "● 0"
	combo_lbl.text = ""
	hint_lbl.visible = first_run


func show_pause() -> void:
	pause_panel.visible = true


func hide_pause() -> void:
	pause_panel.visible = false


func show_over(score: int, is_record: bool, run_coins: int, can_revive: bool, can_double: bool, ad_ready: bool, ads_on: bool) -> void:
	_hide_all()
	over.visible = true
	over_score.text = str(score)
	over_best.text = "¡NUEVO RÉCORD!" if is_record else "Mejor marca: %d" % Save.best
	over_coins.text = "+%d %s  (total ● %d)" % [run_coins, "moneda" if run_coins == 1 else "monedas", Save.coins]
	revive_btn.visible = can_revive
	revive_btn.disabled = not ad_ready
	revive_btn.text = ("REVIVIR  ▶ anuncio" if ad_ready else "Cargando anuncio…") if ads_on else "REVIVIR"
	double_btn.visible = can_double
	double_btn.disabled = not ad_ready
	double_btn.text = "x2 MONEDAS  ▶ anuncio" if ads_on else "x2 MONEDAS"


func hide_hint() -> void:
	hint_lbl.visible = false


func set_score(score: int, mult: int, perfect: bool) -> void:
	score_lbl.text = str(score)
	score_lbl.pivot_offset = score_lbl.size * 0.5
	var t := create_tween()
	t.tween_property(score_lbl, "scale", Vector2(1.18, 1.18), 0.06)
	t.tween_property(score_lbl, "scale", Vector2.ONE, 0.12)
	if perfect:
		combo_lbl.text = "PERFECTO" + (" x%d" % mult if mult > 1 else "")
		combo_lbl.modulate.a = 1.0
		if _combo_tween:
			_combo_tween.kill()
		_combo_tween = create_tween()
		_combo_tween.tween_interval(0.7)
		_combo_tween.tween_property(combo_lbl, "modulate:a", 0.0, 0.4)


func set_coins(n: int) -> void:
	coin_lbl.text = "● %d" % n


## Respeta el notch / zona segura del móvil.
func _apply_safe_area() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	var vp := get_viewport().get_visible_rect().size
	if screen.y <= 0 or safe.size.y <= 0:
		return
	var top := float(safe.position.y) / screen.y * vp.y
	hud.offset_top = clampf(top, 0.0, 120.0)
