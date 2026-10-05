extends Node
## Herramienta de pruebas: juega sola y guarda capturas.
## Uso: godot -- --autoplay [--shots=ruta] [--seconds=N] [--miss=0.0..1.0]

var main: Node
var shots_dir := ""
var seconds := 60.0
var miss := 0.0
var _t := 0.0
var _next_shot := 3.0
var _shot_i := 0
var _deaths := 0
var _best := 0
var _menu_shot_done := false
var die_at := -1.0
var _over_shot := false
var _busy := false


func setup(m: Node, args: PackedStringArray) -> void:
	main = m
	for a in args:
		if a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
		elif a.begins_with("--seconds="):
			seconds = float(a.trim_prefix("--seconds="))
		elif a.begins_with("--die-at="):
			die_at = float(a.trim_prefix("--die-at="))
		elif a.begins_with("--miss="):
			miss = float(a.trim_prefix("--miss="))
	main.game.died.connect(func(): _deaths += 1; print("DEATH ", main.game.death_reason, " at ", main.game.reached))


func _process(delta: float) -> void:
	_t += delta
	if _busy:
		return
	var g = main.game
	if shots_dir != "" and not _menu_shot_done and _t > 1.5:
		_menu_shot_done = true
		_shot("menu")
		main._play()
	elif shots_dir == "" and main.screen == main.Screen.MENU:
		main._play()
	if die_at > 0.0 and _t > die_at and main.screen == main.Screen.PLAYING:
		die_at = -1.0
		g.die("test")
	if main.screen == main.Screen.OVER and shots_dir != "" and not _over_shot:
		_over_shot = true
		_busy = true
		await get_tree().create_timer(0.4).timeout
		_shot("gameover")
		main.ui.show_shop()
		await get_tree().create_timer(0.4).timeout
		_shot("shop")
		main.ui.show_over(main.game.score, false, main.game.run_coins, true, true, true, false)
		_busy = false
		return
	if main.screen == main.Screen.OVER:
		_best = maxi(_best, g.score)
		if g.can_revive():
			main._revive()
		else:
			main._play()
	if main.screen == main.Screen.PLAYING and g.state == g.State.ORBIT:
		var p: Dictionary = g.planets[g.cur]
		var target: Dictionary = {}
		for q in g.planets:
			if q.idx == p.idx + 1:
				target = q
		if not target.is_empty():
			var tg := Vector2(-sin(g.angle), cos(g.angle)) * signf(g._spin(p))
			var to: Vector2 = (target.pos - g.spark).normalized()
			if tg.angle_to(to) < 0.03 and tg.angle_to(to) > -0.03 and randf() > miss:
				g.tap()
	if shots_dir != "" and _t > _next_shot and main.screen == main.Screen.PLAYING:
		_next_shot = _t + 4.0
		_shot("play")
	if _t > seconds:
		print("AUTOPLAY score=%d best=%d reached=%d deaths=%d coins=%d" % [g.score, maxi(_best, g.score), g.reached, _deaths, Save.coins])
		get_tree().quit()


func _shot(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%02d-%s.png" % [shots_dir, _shot_i, tag]
	_shot_i += 1
	img.save_png(path)
	print("shot ", path)
