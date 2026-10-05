extends Node
## Capa fina sobre el plugin de AdMob (godot-sdk-integrations/godot-admob).
## En PC o si el plugin no está instalado, no hay anuncios: las recompensas se dan gratis
## (así la versión de Steam reutiliza este mismo código sin cambios).

const ADMOB_SCRIPT := "res://addons/AdmobPlugin/Admob.gd"
const CONFIG := "res://config/ads.cfg"

var _admob: Node
var _cfg := ConfigFile.new()
var _rewarded_ready := false
var _interstitial_ready := false
var _reward_cb: Callable
var _earned := false
var _runs_since_interstitial := 0
var _seconds_since_interstitial := 0.0
var _retry := {"rewarded": 0, "interstitial": 0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg.load(CONFIG)
	if not OS.has_feature("android") or not ResourceLoader.exists(ADMOB_SCRIPT):
		return
	var is_real: bool = _cfg.get_value("ads", "is_real", false)
	var sec := "real" if is_real else "test"
	_admob = load(ADMOB_SCRIPT).new()
	_admob.is_real = is_real
	_admob.android_debug_application_id = _cfg.get_value("test", "app_id", "")
	_admob.android_debug_interstitial_id = _cfg.get_value("test", "interstitial_id", "")
	_admob.android_debug_rewarded_id = _cfg.get_value("test", "rewarded_id", "")
	_admob.android_real_application_id = _cfg.get_value("real", "app_id", "")
	_admob.android_real_interstitial_id = _cfg.get_value("real", "interstitial_id", "")
	_admob.android_real_rewarded_id = _cfg.get_value("real", "rewarded_id", "")
	add_child(_admob)
	_admob.initialization_completed.connect(func(_s): _request_consent())
	_admob.consent_info_updated.connect(_on_consent_info_updated)
	_admob.consent_info_update_failed.connect(func(_e): _load_all())
	_admob.consent_form_loaded.connect(func(): _admob.show_consent_form())
	_admob.consent_form_failed_to_load.connect(func(_e): _load_all())
	_admob.consent_form_dismissed.connect(func(_e): _load_all())
	_admob.rewarded_ad_loaded.connect(func(_i, _r): _rewarded_ready = true; _retry.rewarded = 0)
	_admob.rewarded_ad_failed_to_load.connect(func(_i, _e): _retry_load("rewarded"))
	_admob.rewarded_ad_user_earned_reward.connect(func(_i, _r): _earned = true)
	_admob.rewarded_ad_showed_full_screen_content.connect(func(_i): _mute(true))
	_admob.rewarded_ad_dismissed_full_screen_content.connect(func(_i): _finish_reward())
	_admob.rewarded_ad_failed_to_show_full_screen_content.connect(func(_i, _e): _finish_reward())
	_admob.interstitial_ad_loaded.connect(func(_i, _r): _interstitial_ready = true; _retry.interstitial = 0)
	_admob.interstitial_ad_failed_to_load.connect(func(_i, _e): _retry_load("interstitial"))
	_admob.interstitial_ad_showed_full_screen_content.connect(func(_i): _mute(true))
	_admob.interstitial_ad_dismissed_full_screen_content.connect(func(_i): _mute(false); _load_interstitial())
	_admob.interstitial_ad_failed_to_show_full_screen_content.connect(func(_i, _e): _mute(false); _load_interstitial())
	_admob.initialize()
	print_verbose("Ads: AdMob iniciado (%s)" % sec)


func is_active() -> bool:
	return _admob != null


## ¿Se puede ofrecer ahora una recompensa (revivir, x2 monedas)?
func can_reward() -> bool:
	return _admob == null or _rewarded_ready


## Muestra un anuncio recompensado y llama a cb(earned: bool) al cerrarse.
func show_rewarded(cb: Callable) -> void:
	if _admob == null:
		cb.call(true)
		return
	if not _rewarded_ready:
		cb.call(false)
		return
	_reward_cb = cb
	_earned = false
	_rewarded_ready = false
	_admob.show_rewarded_ad()


## Llamar al terminar cada partida, con los segundos jugados.
func run_finished(seconds: float) -> void:
	_runs_since_interstitial += 1
	_seconds_since_interstitial += seconds


## Llamar justo antes de empezar una partida nueva. Muestra un intersticial solo si toca.
func maybe_show_interstitial() -> void:
	if _admob == null or not _interstitial_ready:
		return
	if Save.runs_total < int(_cfg.get_value("ads", "interstitial_min_runs", 4)):
		return
	if _runs_since_interstitial < int(_cfg.get_value("ads", "interstitial_every_runs", 3)):
		return
	if _seconds_since_interstitial < float(_cfg.get_value("ads", "interstitial_min_seconds", 120)):
		return
	_runs_since_interstitial = 0
	_seconds_since_interstitial = 0.0
	_interstitial_ready = false
	_admob.show_interstitial_ad()


## Botón "Privacidad" del menú: vuelve a abrir el formulario de consentimiento (RGPD).
func show_privacy_options() -> void:
	if _admob and _admob.is_consent_form_available():
		_admob.load_consent_form()


func _request_consent() -> void:
	_admob.update_consent_info()


func _on_consent_info_updated() -> void:
	var st = _admob.get_consent_status()
	# Status.REQUIRED == 2 en UserConsent.gd
	if st != null and st.status == 2 and _admob.is_consent_form_available():
		_admob.load_consent_form()
	else:
		_load_all()


func _load_all() -> void:
	if not _rewarded_ready:
		_admob.load_rewarded_ad()
	_load_interstitial()


func _load_interstitial() -> void:
	if not _interstitial_ready:
		_admob.load_interstitial_ad()


func _retry_load(kind: String) -> void:
	_retry[kind] += 1
	var wait := minf(60.0, pow(2.0, _retry[kind]) * 2.0)
	await get_tree().create_timer(wait, true, false, true).timeout
	if kind == "rewarded":
		_admob.load_rewarded_ad()
	else:
		_admob.load_interstitial_ad()


func _finish_reward() -> void:
	_mute(false)
	var cb := _reward_cb
	_reward_cb = Callable()
	_admob.load_rewarded_ad()
	if cb.is_valid():
		cb.call(_earned)


func _mute(on: bool) -> void:
	AudioServer.set_bus_mute(0, on or not Save.sound)
