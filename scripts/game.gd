extends Node
## State global game: skor, HP, level, mute, save.

signal hp_changed(hp: int, max_hp: int)
signal coins_changed(coins: int)
signal objective_changed(text: String)

const SAVE_PATH := "user://ashenfall_save.cfg"

var max_hp := 5
var hp := 5
var coins := 0
var kills := 0
var level := "village" # "village" | "dungeon"
var boss_defeated := false
var muted := false
var best_time := 0.0 # detik tercepat kalahkan boss (0 = belum pernah)
var run_time := 0.0
var has_save := false
var saved_mode := "village"
var saved_pos := Vector2(140, 260)
var continue_requested := false

func _ready() -> void:
	load_save()

func reset_run() -> void:
	max_hp = 5
	hp = 5
	coins = 0
	kills = 0
	level = "village"
	boss_defeated = false
	run_time = 0.0
	hp_changed.emit(hp, max_hp)
	coins_changed.emit(coins)

func damage_player(amount: int = 1) -> bool:
	## true jika mati
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	return hp <= 0

func heal_player(amount: int) -> void:
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)

func add_coins(n: int) -> void:
	coins += n
	coins_changed.emit(coins)

func set_objective(text: String) -> void:
	objective_changed.emit(text)

func toggle_mute() -> bool:
	muted = not muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
	save_save()
	return muted

func save_save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "muted", muted)
	cf.set_value("progress", "best_time", best_time)
	cf.set_value("save", "has_save", has_save)
	cf.set_value("save", "mode", saved_mode)
	cf.set_value("save", "x", saved_pos.x)
	cf.set_value("save", "y", saved_pos.y)
	cf.set_value("save", "hp", hp)
	cf.set_value("save", "max_hp", max_hp)
	cf.set_value("save", "coins", coins)
	cf.set_value("save", "run_time", run_time)
	cf.save(SAVE_PATH)

func load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		muted = cf.get_value("audio", "muted", false)
		best_time = cf.get_value("progress", "best_time", 0.0)
		has_save = cf.get_value("save", "has_save", false)
		saved_mode = cf.get_value("save", "mode", "village")
		saved_pos = Vector2(cf.get_value("save", "x", 140), cf.get_value("save", "y", 260))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
