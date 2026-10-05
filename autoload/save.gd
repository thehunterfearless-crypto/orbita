extends Node
## Guarda el progreso del jugador: mejor marca, monedas, chispas y ajustes.

const PATH := "user://save.cfg"

## Chispas desbloqueables: nombre, color y precio en monedas.
const SKINS := [
	{"name": "Clásica", "color": Color(1.0, 0.95, 0.75), "price": 0},
	{"name": "Cian", "color": Color(0.35, 0.95, 1.0), "price": 40},
	{"name": "Menta", "color": Color(0.45, 1.0, 0.6), "price": 80},
	{"name": "Coral", "color": Color(1.0, 0.45, 0.4), "price": 150},
	{"name": "Lavanda", "color": Color(0.75, 0.55, 1.0), "price": 250},
	{"name": "Oro", "color": Color(1.0, 0.8, 0.2), "price": 400},
	{"name": "Rosa", "color": Color(1.0, 0.45, 0.85), "price": 600},
	{"name": "Arcoíris", "color": Color(1, 1, 1), "price": 1000, "rainbow": true},
]

var best := 0
var coins := 0
var skin := 0
var owned: Array = [0]
var sound := true
var runs_total := 0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	best = cfg.get_value("p", "best", 0)
	coins = cfg.get_value("p", "coins", 0)
	skin = cfg.get_value("p", "skin", 0)
	owned = cfg.get_value("p", "owned", [0])
	sound = cfg.get_value("p", "sound", true)
	runs_total = cfg.get_value("p", "runs_total", 0)
	if skin < 0 or skin >= SKINS.size() or not owned.has(skin):
		skin = 0


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("p", "best", best)
	cfg.set_value("p", "coins", coins)
	cfg.set_value("p", "skin", skin)
	cfg.set_value("p", "owned", owned)
	cfg.set_value("p", "sound", sound)
	cfg.set_value("p", "runs_total", runs_total)
	cfg.save(PATH)


func skin_color(t: float = 0.0) -> Color:
	var s: Dictionary = SKINS[skin]
	if s.get("rainbow", false):
		return Color.from_hsv(fmod(t * 0.25, 1.0), 0.55, 1.0)
	return s.color


func buy_or_select(i: int) -> bool:
	if owned.has(i):
		skin = i
		save()
		return true
	var price: int = SKINS[i].price
	if coins < price:
		return false
	coins -= price
	owned.append(i)
	skin = i
	save()
	return true
