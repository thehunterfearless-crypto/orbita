extends Node
## Une el mundo de juego, la interfaz y los anuncios.

const Game := preload("res://scripts/game.gd")
const UI := preload("res://scripts/ui.gd")

enum Screen { MENU, PLAYING, PAUSED, OVER }

var game: Game
var ui: UI
var screen := Screen.MENU
var _credited_coins := 0
var _run_open := false
var _doubled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	ui = UI.new()
	add_child(ui)
	ui.play_pressed.connect(_play)
	ui.menu_pressed.connect(_to_menu)
	ui.pause_pressed.connect(_pause)
	ui.resume_pressed.connect(_resume)
	ui.revive_pressed.connect(_revive)
	ui.double_pressed.connect(_double)
	game.scored.connect(func(s, m, p): ui.set_score(s, m, p); ui.hide_hint())
	game.coins_changed.connect(ui.set_coins)
	game.died.connect(_on_died)
	var args := OS.get_cmdline_user_args()
	if args.has("--autoplay"):
		var bot: Node = load("res://scripts/autoplay.gd").new()
		add_child(bot)
		bot.setup(self, args)


func _unhandled_input(event: InputEvent) -> void:
	var tap := false
	# Los toques llegan como clic emulado, así los botones de la interfaz los consumen primero.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event.is_action_pressed("jump"):
		tap = true
	if not tap:
		return
	match screen:
		Screen.PLAYING:
			game.tap()
		Screen.MENU:
			if event.is_action_pressed("jump"):
				_play()
		Screen.OVER:
			if event.is_action_pressed("jump"):
				_play()
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			match screen:
				Screen.PLAYING:
					_pause()
				Screen.PAUSED:
					_resume()
				Screen.OVER:
					_to_menu()
				Screen.MENU:
					if ui.shop.visible:
						ui.show_menu()
					else:
						get_tree().quit()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if screen == Screen.PLAYING:
				_pause()
			Save.save()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_close_run()
			Save.save()


func _play() -> void:
	_close_run()
	if screen == Screen.OVER:
		Ads.maybe_show_interstitial()
	get_tree().paused = false
	game.reset()
	game.begin()
	_credited_coins = 0
	_doubled = false
	_run_open = true
	screen = Screen.PLAYING
	ui.show_hud(Save.runs_total < 3)


func _to_menu() -> void:
	_close_run()
	get_tree().paused = false
	game.reset()
	screen = Screen.MENU
	ui.show_menu()


func _pause() -> void:
	if screen != Screen.PLAYING:
		return
	screen = Screen.PAUSED
	get_tree().paused = true
	ui.show_pause()


func _resume() -> void:
	screen = Screen.PLAYING
	get_tree().paused = false
	ui.hide_pause()


func _on_died() -> void:
	# Acredita las monedas al morir (por si el jugador cierra la app).
	Save.coins += game.run_coins - _credited_coins
	_credited_coins = game.run_coins
	var record := game.score > Save.best
	if record:
		Save.best = game.score
	Save.save()
	await get_tree().create_timer(0.7).timeout
	if screen != Screen.PLAYING:
		return
	screen = Screen.OVER
	_show_over(record)


func _show_over(record: bool) -> void:
	ui.show_over(game.score, record, game.run_coins, game.can_revive(), game.run_coins > 0 and not _doubled,
		Ads.can_reward(), Ads.is_active())
	if Ads.is_active() and not Ads.can_reward():
		# Reintenta habilitar los botones cuando el anuncio termine de cargar.
		_poll_ad_ready(record)


func _poll_ad_ready(record: bool) -> void:
	for i in 20:
		await get_tree().create_timer(0.5).timeout
		if screen != Screen.OVER:
			return
		if Ads.can_reward():
			_show_over(record)
			return


func _revive() -> void:
	Ads.show_rewarded(_on_revive_reward)


func _on_revive_reward(earned: bool) -> void:
	if earned and screen == Screen.OVER:
		game.revive()
		screen = Screen.PLAYING
		ui.show_hud(false)
		ui.set_score(game.score, 1, false)
		ui.set_coins(game.run_coins)


func _double() -> void:
	Ads.show_rewarded(_on_double_reward)


func _on_double_reward(earned: bool) -> void:
	if earned and not _doubled:
		_doubled = true
		Save.coins += game.run_coins
		Save.save()
		_show_over(false)


func _close_run() -> void:
	if not _run_open:
		return
	_run_open = false
	Save.runs_total += 1
	Save.save()
	Ads.run_finished(game.run_time)
