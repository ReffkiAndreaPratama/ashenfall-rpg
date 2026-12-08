extends Node2D
## Ashenfall - village/dungeon connected by overworld.

@onready var player: Sprite2D = $Player
@onready var objective_label: Label = $UI/Objective
@onready var hp_label: Label = $UI/HP
@onready var coins_label: Label = $UI/Coins
@onready var hint_label: Label = $UI/Hint
@onready var status_label: Label = $UI/Status
@onready var boss_hp_label: Label = $UI/BossHP
@onready var enemies_root: Node2D = $Enemies
@onready var pickups_root: Node2D = $Pickups
@onready var ground: ColorRect = $Ground
@onready var bg: ColorRect = $Background
@onready var map_root: Node2D = $MapRoot
@onready var npc: Sprite2D = $NPC
@onready var dialog_label: Label = $UI/Dialog
@onready var cam: Camera2D = $Camera2D
@onready var weapon_sprite: Sprite2D = $Player/WeaponSprite
@onready var shop_panel: Panel = $UI/ShopPanel
@onready var shop_info: Label = $UI/ShopPanel/ShopInfo
@onready var cutscene_panel: Panel = $UI/Cutscene
@onready var cutscene_portrait: TextureRect = $UI/Cutscene/Portrait
@onready var cutscene_speaker: Label = $UI/Cutscene/Speaker
@onready var cutscene_text: Label = $UI/Cutscene/Text
@onready var minimap_label: Label = $UI/MiniMap/MapLabel
@onready var pause_panel: Panel = $UI/PausePanel
@onready var quest_panel: Panel = $UI/QuestPanel
@onready var quest_label: Label = $UI/QuestPanel/QuestLabel
@onready var credits_panel: Panel = $UI/CreditsPanel
@onready var credits_label: Label = $UI/CreditsPanel/CreditsLabel
var projectiles_root: Node2D
var minimap_ui: Control

var speed := 120.0
var attack_cd := 0.0
var invuln := 0.0
var game_over := false
var won := false
var mode := "village" # village | overworld | dungeon
var door_pos := Vector2(720, 240)
var door_active := false
var facing := "down"
var bob_t := 0.0
var shop_open := false

# story / cutscene
var cutscene_open := false
var cutscene_queue: Array = []
var cutscene_index := 0
var story_stage := 0 # 0 intro,1 village quest,2 dungeon unlocked,3 boss defeated,4 ending
var quest_kills_needed := 3
var quest_kills := 0
var intro_done := false
var paused := false
var potions := 0
var materials := 0
var quest_stage := 1 # 1 kill goblins,2 visit forest,3 defeat boss
var side_material_goal := 5
var side_reward_claimed := false
var dash_cd := 0.0
var skill_cd := 0.0
var lore_overworld_seen := false
var lore_castle_seen := false

# equipment
var weapon_idx := 0
var armor_idx := 0
var weapons = [
	{"name":"Pedang Kayu","tile":103,"atk":1,"price":0},
	{"name":"Pedang Besi","tile":104,"atk":2,"price":30},
	{"name":"Kapak","tile":118,"atk":3,"price":60},
	{"name":"Pedang Kristal","tile":107,"atk":4,"price":100},
]
var armors = [
	{"name":"Baju Biasa","tile":101,"def":0,"price":0},
	{"name":"Perisai Kayu","tile":101,"def":1,"price":25},
	{"name":"Perisai Besi","tile":102,"def":2,"price":55},
	{"name":"Jubah Kristal","tile":105,"def":3,"price":90},
]
var owned_weapons := [true,false,false,false]
var owned_armors := [true,false,false,false]

# overworld nodes positions
var village_gate := Vector2(260, 360)
var dungeon_gate := Vector2(1680, 520)
var forest_gate := Vector2(960, 300)
var ruins_gate := Vector2(1500, 760)
var cave_gate := Vector2(2100, 260)
var coast_gate := Vector2(700, 980)
var castle_gate := Vector2(2200, 900)

func _style_panel(panel: Panel) -> void:
	if panel == null:
		return
	# Neobrutalism panel with red accent border
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0x1a, 0x1a, 0x1a)  # dark background
	sb.overlay_color = Color(0xff, 0x6b, 0x6b, 0.1)  # red tint
	sb.border_color = Color(0xff, 0x6b, 0x6b)  # red border
	sb.border_size = 2
	sb.corner_radius = 20
	panel.add_theme_stylebox_override("panel", sb)

func _apply_modern_ui() -> void:
	_style_panel(shop_panel)
	_style_panel(cutscene_panel)
	_style_panel(pause_panel)
	_style_panel(quest_panel)
	var mm := get_node_or_null("UI/MiniMap") as Panel
	_style_panel(mm)
	# tint labels for readability with Neobrutalism red accent
	for lbl in [dialog_label, status_label, hint_label, cutscene_speaker, cutscene_text, minimap_label, quest_label, shop_info]:
		if lbl:
			lbl.add_theme_color_override("font_color", Color(0xff, 0x6b, 0x6b))  # red text
			lbl.add_theme_color_override("font_outline_color", Color(0x1a, 0x1a, 0x1a, 0.8))  # dark outline
			lbl.add_theme_constant_override("outline_size", 1)

func _save_run_state() -> void:
	Game.has_save = true
	Game.saved_mode = mode
	Game.saved_pos = player.global_position
	var cf := ConfigFile.new()
	cf.load(Game.SAVE_PATH)
	cf.set_value("save", "has_save", true)
	cf.set_value("save", "mode", mode)
	cf.set_value("save", "x", player.global_position.x)
	cf.set_value("save", "y", player.global_position.y)
	cf.set_value("save", "hp", Game.hp)
	cf.set_value("save", "max_hp", Game.max_hp)
	cf.set_value("save", "coins", Game.coins)
	cf.set_value("save", "run_time", Game.run_time)
	cf.set_value("save", "quest_stage", quest_stage)
	cf.set_value("save", "materials", materials)
	cf.set_value("save", "potions", potions)
	cf.set_value("save", "weapon_idx", weapon_idx)
	cf.set_value("save", "armor_idx", armor_idx)
	cf.set_value("save", "side_reward_claimed", side_reward_claimed)
	cf.set_value("save", "intro_done", intro_done)
	cf.set_value("save", "owned_weapons", owned_weapons)
	cf.set_value("save", "owned_armors", owned_armors)
	cf.set_value("audio", "muted", Game.muted)
	cf.set_value("progress", "best_time", Game.best_time)
	cf.save(Game.SAVE_PATH)

func _load_saved_run() -> void:
	var cf := ConfigFile.new()
	if cf.load(Game.SAVE_PATH) == OK:
		Game.hp = int(cf.get_value("save", "hp", Game.hp))
		Game.max_hp = int(cf.get_value("save", "max_hp", Game.max_hp))
		Game.coins = int(cf.get_value("save", "coins", Game.coins))
		Game.run_time = float(cf.get_value("save", "run_time", Game.run_time))
		quest_stage = int(cf.get_value("save", "quest_stage", quest_stage))
		materials = int(cf.get_value("save", "materials", materials))
		potions = int(cf.get_value("save", "potions", potions))
		weapon_idx = int(cf.get_value("save", "weapon_idx", weapon_idx))
		armor_idx = int(cf.get_value("save", "armor_idx", armor_idx))
		side_reward_claimed = bool(cf.get_value("save", "side_reward_claimed", side_reward_claimed))
		intro_done = bool(cf.get_value("save", "intro_done", quest_stage > 1 or quest_kills > 0))
		var ow = cf.get_value("save", "owned_weapons", owned_weapons)
		var oa = cf.get_value("save", "owned_armors", owned_armors)
		if typeof(ow) == TYPE_ARRAY:
			owned_weapons = ow
		if typeof(oa) == TYPE_ARRAY:
			owned_armors = oa
		Game.saved_mode = str(cf.get_value("save", "mode", Game.saved_mode))
		Game.saved_pos = Vector2(float(cf.get_value("save", "x", Game.saved_pos.x)), float(cf.get_value("save", "y", Game.saved_pos.y)))
		Game.has_save = true
	_on_hp_changed(Game.hp, Game.max_hp)
	_on_coins_changed(Game.coins)
	match Game.saved_mode:
		"forest":
			_enter_forest()
		"ruins":
			_enter_ruins()
		"cave":
			_enter_cave()
		"coast":
			_enter_coast()
		"castle":
			_enter_castle()
		"dungeon":
			_enter_dungeon()
		"overworld":
			_enter_overworld("dari desa")
		_:
			_enter_village(false)
	player.global_position = Game.saved_pos
	_update_weapon_visual()
	status_label.text = "Lanjut dari save."

func _show_credits() -> void:
	if credits_panel == null:
		return
	credits_label.text = "ASHENFALL\n\nTerima kasih sudah bermain!\n\nStory:\nDesa Ashenfall diselamatkan dari Rangkull.\nHutan, Reruntuhan, dan Gua Kristal telah ditaklukkan.\n\nCredits:\nGame Design & Code: Kamu + AI assistant\nPublic Assets (CC0): Kenney Tiny Dungeon, Tiny Town, UI Pack RPG\nEngine: Godot 4\n\nR = Main lagi   |   T = Menu Utama"
	credits_panel.visible = true

func _update_pause_text() -> void:
	var lbl = get_node_or_null("UI/PausePanel/PauseLabel")
	if lbl:
		lbl.text = "PAUSE\n\nEsc: lanjut\nF5: simpan\nT: menu utama\nQ: keluar\nM: mute"
func _toggle_quest_log() -> void:
	quest_panel.visible = not quest_panel.visible
	if quest_panel.visible:
		_refresh_quest_log()

func _refresh_quest_log() -> void:
	var q := ""
	if quest_stage == 1:
		q = "- Q1: Basmi goblin di Desa (%d/%d)" % [quest_kills, quest_kills_needed]
	elif quest_stage == 2:
		q = "- Q2: Selidiki Hutan Ashenfall dan kalahkan ancamannya"
	elif quest_stage == 3:
		q = "- Q3: Telusuri Reruntuhan Kuno untuk petunjuk artefak"
	elif quest_stage == 4:
		q = "- Q4: Masuk Gua Kristal dan kalahkan Crystal Dragon"
	elif quest_stage == 5:
		q = "- Q5: Masuk Dungeon dan kalahkan Rangkull"
	else:
		q = "- Semua quest utama selesai"
	var story := "Cerita: Ashenfall dulunya damai. Saat Rangkull bangkit, kabut gelap menelan hutan, reruntuhan, gua, dan pantai. Elder memilihmu sebagai pahlawan untuk mengumpulkan artefak, menyatukan kekuatan wilayah, dan mengakhiri kegelapan."
	var lines := []
	lines.append("JURNAL PETUALANG")
	lines.append("")
	lines.append(story)
	lines.append("")
	lines.append("Lokasi: %s" % mode.to_upper())
	lines.append("HP: %d/%d   Koin: %d   Mat: %d   Potion: %d" % [Game.hp, Game.max_hp, Game.coins, materials, potions])
	lines.append("Senjata: %s   Armor: %s" % [weapons[weapon_idx].name, armors[armor_idx].name])
	lines.append("Skill: Dash %.1fs | Area %.1fs" % [maxf(dash_cd,0.0), maxf(skill_cd,0.0)])
	lines.append("")
	lines.append("QUEST AKTIF")
	lines.append(q)
	var side := "- Side Quest: Kumpulkan material %d/%d (lapor ke Elder)" % [min(materials, side_material_goal), side_material_goal]
	if side_reward_claimed:
		side = "- Side Quest: Selesai (hadiah diterima)"
	lines.append(side)
	lines.append("- Opsional: Bersihkan semua area untuk loot tambahan")
	lines.append("")
	lines.append("KONTROL")
	lines.append("WASD/Arrow gerak | Spasi serang | E interaksi")
	lines.append("I shop | H potion | Tab jurnal | Esc pause | M mute | R restart")
	quest_label.text = "\n".join(lines)
func _ready() -> void:
	randomize()
	if not Game.continue_requested:
		Game.reset_run()
	Game.hp_changed.connect(_on_hp_changed)
	Game.coins_changed.connect(_on_coins_changed)
	Game.objective_changed.connect(_on_objective)
	_on_hp_changed(Game.hp, Game.max_hp)
	_on_coins_changed(Game.coins)
	hint_label.text = "WASD gerak | Spasi serang | Shift dash | K skill | E interaksi/shop | I inventori | H potion | Tab jurnal"
	_apply_modern_ui()
	projectiles_root = Node2D.new()
	projectiles_root.name = "Projectiles"
	add_child(projectiles_root)
	_setup_minimap_ui()
	_set_player_tex()
	if Game.continue_requested and Game.has_save:
		_load_saved_run()
	else:
		_enter_village(true)

func _set_player_tex() -> void:
	var ptex := "res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png"
	if ResourceLoader.exists(ptex):
		player.texture = load(ptex)
		player.scale = Vector2(2.0, 2.0)
	_update_weapon_visual()

func _update_weapon_visual() -> void:
	if not weapon_sprite:
		return
	var tile: int = int(weapons[weapon_idx].tile)
	weapon_sprite.texture = _atlas_tex(tile)
	weapon_sprite.position = Vector2(10, 2)

func _physicsish_process(delta: float) -> void:
	pass

func _process(delta: float) -> void:
	if game_over or won:
		return
	if paused:
		return
	attack_cd = maxf(attack_cd - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)
	dash_cd = maxf(dash_cd - delta, 0.0)
	skill_cd = maxf(skill_cd - delta, 0.0)
	if shop_open or cutscene_open:
		_update_camera()
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		player.position += dir * speed * delta
		_clamp_player()
		_update_facing(dir)
		bob_t += delta * 10.0
		player.scale.y = 2.0 + sin(bob_t) * 0.08
		player.scale.x = 2.0 + cos(bob_t * 0.5) * 0.03
		player.rotation_degrees = lerpf(player.rotation_degrees, sin(bob_t) * 2.0, 0.2)
	else:
		player.scale.y = lerpf(player.scale.y, 2.0, 0.2)
		player.scale.x = lerpf(player.scale.x, 2.0, 0.2)
		player.rotation_degrees = lerpf(player.rotation_degrees, 0.0, 0.2)
	if npc.visible:
		npc.scale.y = 2.0 + sin(Time.get_ticks_msec() / 250.0) * 0.04
	_update_camera()
	Game.run_time += delta
	_move_enemies(delta)
	_move_projectiles(delta)
	_check_pickups()
	_check_progress()
	_check_overworld_gates()
	_update_minimap()

var world_w := 800.0
var world_h := 480.0

func _clamp_player() -> void:
	player.position.x = clampf(player.position.x, 80, world_w - 80)
	player.position.y = clampf(player.position.y, 100, world_h - 100)

func _update_camera() -> void:
	var target_zoom := Vector2(1.6, 1.6) if mode == "overworld" else Vector2(2.2, 2.2)
	cam.zoom = cam.zoom.lerp(target_zoom, 0.08)
	var half := Vector2(400, 240) / cam.zoom
	var tx = clampf(player.global_position.x, half.x, world_w - half.x)
	var ty = clampf(player.global_position.y, half.y, world_h - half.y)
	cam.global_position = cam.global_position.lerp(Vector2(tx, ty), 0.1)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		var muted := Game.toggle_mute()
		hint_label.text = "Audio: " + ("mute" if muted else "on")
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif won and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		get_tree().change_scene_to_file("res://scenes/title.tscn")
		return
	elif event.is_action_pressed("pause"):
		paused = not paused
		pause_panel.visible = paused
		if paused:
			_update_pause_text()
		return
	elif paused:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_T:
				get_tree().change_scene_to_file("res://scenes/title.tscn")
				return
			elif event.keycode == KEY_Q:
				get_tree().quit()
				return
			elif event.keycode == KEY_F5:
				_save_run_state()
				status_label.text = "Game disimpan."
				_update_pause_text()
				return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_toggle_quest_log()
		return
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		if potions > 0 and Game.hp < Game.max_hp:
			potions -= 1
			Game.heal_player(2)
			Sfx.play("potion", -4.0)
			_spawn_fx_text(player.global_position, "+HP", Color(0.5,1,0.5))
		return
	elif cutscene_open:
		if event.is_action_pressed("attack") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_advance_cutscene()
		return
	elif event.is_action_pressed("attack") and not shop_open:
		_do_attack()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SHIFT and not shop_open:
		_do_dash()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_K and not shop_open:
		_do_skill()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I:
			_toggle_shop()
		elif shop_open and event.keycode == KEY_1:
			_buy_or_equip_weapon(1)
		elif shop_open and event.keycode == KEY_2:
			_buy_or_equip_weapon(2)
		elif shop_open and event.keycode == KEY_3:
			_buy_or_equip_weapon(3)
		elif shop_open and event.keycode == KEY_4:
			_buy_or_equip_armor(1)
		elif shop_open and event.keycode == KEY_5:
			_buy_or_equip_armor(2)
		elif shop_open and event.keycode == KEY_6:
			_buy_or_equip_armor(3)
		elif shop_open and event.keycode == KEY_7:
			_buy_potion()
		elif shop_open and event.keycode == KEY_8:
			_upgrade_max_hp()
	elif event.is_action_pressed("interact"):
		if shop_open:
			_toggle_shop()
			return
		_handle_interact()

func _handle_interact() -> void:
	if mode == "village":
		if npc.visible and player.global_position.distance_to(npc.global_position) < 60.0:
			if quest_stage == 1 and enemies_root.get_child_count() > 0:
				_start_cutscene([
					{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Goblin masih berkeliaran di desa! Basmi mereka dulu."},
					{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Siap. Aku akan membersihkannya."},
					{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Setelah itu, kembali padaku atau buka shop untuk persiapan perjalanan."},
				])
				return
			if not side_reward_claimed and materials >= side_material_goal:
				side_reward_claimed = true
				materials -= side_material_goal
				Game.add_coins(25)
				potions += 1
				_start_cutscene([
					{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Terima kasih! Material ini membantu desa. Ini hadiah untukmu."},
					{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Aku akan lanjut melindungi Ashenfall."},
				])
				status_label.text = "Side quest selesai! +25 koin, +1 potion."
				return
			_toggle_shop()
			return
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari desa")
			return
	elif mode == "overworld":
		if player.global_position.distance_to(village_gate) < 70.0:
			_enter_village(false)
		elif player.global_position.distance_to(dungeon_gate) < 70.0:
			_enter_dungeon()
		elif player.global_position.distance_to(forest_gate) < 70.0:
			_enter_forest()
		elif player.global_position.distance_to(ruins_gate) < 70.0:
			_enter_ruins()
		elif player.global_position.distance_to(cave_gate) < 70.0:
			_enter_cave()
		elif player.global_position.distance_to(coast_gate) < 70.0:
			_enter_coast()
		elif player.global_position.distance_to(castle_gate) < 70.0:
			_enter_castle()
		else:
			status_label.text = "Dekati gerbang area lalu tekan E untuk masuk."
	elif mode == "dungeon":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari dungeon")
	elif mode == "forest":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari hutan")
	elif mode == "ruins":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari reruntuhan")
	elif mode == "cave":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari gua")
	elif mode == "coast":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari pantai")
	elif mode == "castle":
		if player.global_position.distance_to(door_pos) < 90.0:
			_enter_overworld("dari castle")

func _start_cutscene(lines: Array) -> void:
	cutscene_queue = lines
	cutscene_index = 0
	cutscene_open = true
	cutscene_panel.visible = true
	_show_cutscene_line()

func _show_cutscene_line() -> void:
	if cutscene_index >= cutscene_queue.size():
		_end_cutscene()
		return
	var line: Dictionary = cutscene_queue[cutscene_index]
	cutscene_speaker.text = str(line.get("speaker",""))
	cutscene_text.text = str(line.get("text",""))
	var portrait_path := str(line.get("portrait",""))
	if portrait_path != "" and ResourceLoader.exists(portrait_path):
		cutscene_portrait.texture = load(portrait_path)
	else:
		cutscene_portrait.texture = null

func _advance_cutscene() -> void:
	if not cutscene_open:
		return
	cutscene_index += 1
	if cutscene_index >= cutscene_queue.size():
		_end_cutscene()
	else:
		_show_cutscene_line()

func _end_cutscene() -> void:
	cutscene_open = false
	cutscene_panel.visible = false
	cutscene_queue = []
	_on_cutscene_finished()

func _on_cutscene_finished() -> void:
	if story_stage == 0 and not intro_done:
		intro_done = true
		story_stage = 1
		Game.set_objective("Quest 1: Basmi goblin di desa lalu lapor ke Elder.")
		dialog_label.text = "Elder: Bersihkan goblin di desa dulu. Setelah itu aku beri arah berikutnya."
	elif story_stage == 3:
		story_stage = 4
		_start_cutscene([
			{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Kamu berhasil! Rangkull tumbang dan Ashenfall kembali tenang."},
			{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Perjalanan ini panjang... tapi desa akhirnya aman."},
			{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Dengan artefak hutan, reruntuhan, dan gua, pahlawan memutus rantai kegelapan. TAMAT. (R untuk main lagi)"},
		])
	elif story_stage == 4:
		won = true
		status_label.text = "TAMAT - Ashenfall terselamatkan! (R restart / T menu)"
		_show_credits()

func _toggle_shop() -> void:
	if mode != "village":
		status_label.text = "Shop hanya ada di desa."
		return
	shop_open = not shop_open
	shop_panel.visible = shop_open
	if shop_open:
		_refresh_shop()

func _refresh_shop() -> void:
	var w: Dictionary = weapons[weapon_idx]
	var a: Dictionary = armors[armor_idx]
	var lines := []
	lines.append("Koin: %d" % Game.coins)
	lines.append("")
	lines.append("Senjata: %s (ATK %d)" % [w.name, w.atk])
	lines.append("Armor: %s (DEF %d)" % [a.name, a.def])
	lines.append("")
	lines.append("[1] Beli/Pakai %s (ATK %d) - %s" % [weapons[1].name, weapons[1].atk, "OK" if owned_weapons[1] else str(weapons[1].price)+" koin"])
	lines.append("[2] Beli/Pakai %s (ATK %d) - %s" % [weapons[2].name, weapons[2].atk, "OK" if owned_weapons[2] else str(weapons[2].price)+" koin"])
	lines.append("[3] Beli/Pakai %s (ATK %d) - %s" % [weapons[3].name, weapons[3].atk, "OK" if owned_weapons[3] else str(weapons[3].price)+" koin"])
	lines.append("[4] Beli/Pakai %s (DEF %d) - %s" % [armors[1].name, armors[1].def, "OK" if owned_armors[1] else str(armors[1].price)+" koin"])
	lines.append("[5] Beli/Pakai %s (DEF %d) - %s" % [armors[2].name, armors[2].def, "OK" if owned_armors[2] else str(armors[2].price)+" koin"])
	lines.append("[6] Beli/Pakai %s (DEF %d) - %s" % [armors[3].name, armors[3].def, "OK" if owned_armors[3] else str(armors[3].price)+" koin"])
	lines.append("[7] Beli Potion (+1) - 15 koin")
	lines.append("[8] Upgrade Max HP (+1) - 3 material")
	shop_info.text = "\n".join(lines)

func _buy_or_equip_weapon(i: int) -> void:
	if owned_weapons[i]:
		weapon_idx = i
		_update_weapon_visual()
		status_label.text = "Pakai " + weapons[i].name
	else:
		if Game.coins >= weapons[i].price:
			Game.coins -= weapons[i].price
			Game.coins_changed.emit(Game.coins)
			owned_weapons[i] = true
			weapon_idx = i
			_update_weapon_visual()
			status_label.text = "Beli " + weapons[i].name
			Sfx.play("coin", -6.0)
		else:
			status_label.text = "Koin kurang."
	_refresh_shop()

func _buy_or_equip_armor(i: int) -> void:
	if owned_armors[i]:
		armor_idx = i
		status_label.text = "Pakai " + armors[i].name
	else:
		if Game.coins >= armors[i].price:
			Game.coins -= armors[i].price
			Game.coins_changed.emit(Game.coins)
			owned_armors[i] = true
			armor_idx = i
			status_label.text = "Beli " + armors[i].name
			Sfx.play("coin", -6.0)
		else:
			status_label.text = "Koin kurang."
	_refresh_shop()

func _buy_potion() -> void:
	if Game.coins >= 15:
		Game.coins -= 15
		Game.coins_changed.emit(Game.coins)
		potions += 1
		status_label.text = "Beli potion (+1)."
		Sfx.play("coin", -6.0)
	else:
		status_label.text = "Koin kurang untuk potion."
	_refresh_shop()

func _upgrade_max_hp() -> void:
	if materials >= 3:
		materials -= 3
		Game.max_hp += 1
		Game.hp = Game.max_hp
		Game.hp_changed.emit(Game.hp, Game.max_hp)
		status_label.text = "Max HP naik!"
		Sfx.play("potion", -4.0)
	else:
		status_label.text = "Material kurang (butuh 3)."
	_refresh_shop()
func _enter_village(from_start: bool) -> void:
	mode = "village"
	world_w = 800
	world_h = 480
	Game.level = "village"
	door_active = true
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_map(false)
	player.position = Vector2(140, 260) if from_start else Vector2(640, 260)
	npc.visible = true
	npc.position = Vector2(240, 260)
	var npc_tex := "res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png"
	if ResourceLoader.exists(npc_tex):
		npc.texture = load(npc_tex); npc.modulate = Color(1,1,1,1); npc.scale = Vector2(2.0,2.0)
	dialog_label.text = "Elder: Selamat datang! Tekan E untuk Shop. Keluar ke kanan untuk ke Map Utama."
	Sfx.play_music("res://assets/audio/theme_village.ogg")
	_spawn_village_enemies()
	_spawn_coins([Vector2(300,180), Vector2(520,180), Vector2(420,320)])
	_spawn_chest(Vector2(400, 150), 25)
	_spawn_coins([Vector2(180,320)]) # extra pickup near start
	status_label.text = "DESA"
	door_pos = Vector2(720, 260)
	_save_run_state()
	if not intro_done:
		Game.set_objective("Dengarkan cerita...")
		_start_cutscene([
			{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Dahulu Ashenfall adalah desa damai di antara hutan dan laut. Lalu Rangkull bangkit dari dungeon kuno."},
			{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Kabut gelap menyebar. Goblin menyerang, jalan ke wilayah lain terputus, dan monster makin liar."},
			{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Aku datang untuk melindungi desa ini. Apa yang harus kulakukan?"},
			{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Mulai dari desa: basmi goblin. Lalu jelajahi Hutan, Reruntuhan, Gua, Pantai, Castle, dan akhirnya Dungeon."},
			{"speaker":"Elder","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Kumpulkan koin dan material, beli senjata/armor di shop, dan gunakan artefak harapan untuk mengalahkan Rangkull."},
		])
	else:
		Game.set_objective("Siapkan diri di desa. Pergi ke map utama (kanan) atau buka shop (E dekat Elder).")

func _enter_dungeon() -> void:
	mode = "dungeon"
	world_w = 800
	world_h = 480
	Game.level = "dungeon"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_map(true)
	player.position = Vector2(140, 260)
	npc.visible = false
	dialog_label.text = "Dungeon Rangkull: hadapi kegelapan terakhir."
	Game.set_objective("Quest 5: Kalahkan Rangkull dan selamatkan Ashenfall.")
	Sfx.play_music("res://assets/audio/theme_dungeon.ogg")
	_spawn_dungeon_enemies()
	_spawn_coins([Vector2(400,140), Vector2(400,360), Vector2(250,260), Vector2(600,340)])
	_spawn_chest(Vector2(400, 240), 40)
	status_label.text = "DUNGEON"
	door_pos = Vector2(120, 260)
	_start_cutscene([
		{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Dungeon bergetar. Rangkull menunggu di kedalaman."},
		{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Semua perjalanan ini berakhir di sini. Untuk Ashenfall!"},
	])

func _enter_forest() -> void:
	mode = "forest"
	world_w = 1200
	world_h = 800
	Game.level = "forest"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_forest()
	player.position = Vector2(140, 400)
	npc.visible = false
	dialog_label.text = "Hutan Ashenfall: cari jejak artefak dan kalahkan penjaga hutan."
	Game.set_objective("Quest 2: Selidiki Hutan Ashenfall dan kalahkan ancamannya.")
	Sfx.play_music("res://assets/audio/theme_village.ogg")
	_spawn_forest_enemies()
	_spawn_coins([Vector2(300,250), Vector2(700,200), Vector2(900,500), Vector2(500,600)])
	_spawn_chest(Vector2(980, 180), 20)
	status_label.text = "HUTAN"
	door_pos = Vector2(120, 400)
	if quest_stage < 2:
		quest_stage = 2
	_start_cutscene([
		{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Hutan Ashenfall menyimpan jejak pertama menuju kekuatan Rangkull."},
		{"speaker":"Elder (ingat)","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0085.png","text":"Carilah petunjuk di hutan. Jangan masuk dungeon sebelum siap."},
		{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Baik. Aku akan bersihkan hutan ini."},
	])

func _enter_ruins() -> void:
	mode = "ruins"
	world_w = 1200
	world_h = 800
	Game.level = "ruins"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_ruins()
	player.position = Vector2(140, 400)
	npc.visible = false
	dialog_label.text = "Reruntuhan Kuno: cari Artefak Cahaya dan kalahkan penjaganya."
	Game.set_objective("Quest 3: Telusuri Reruntuhan Kuno untuk petunjuk artefak.")
	Sfx.play_music("res://assets/audio/theme_dungeon.ogg")
	_spawn_ruins_enemies()
	_spawn_coins([Vector2(350,220), Vector2(600,420), Vector2(950,260), Vector2(850,620)])
	_spawn_chest(Vector2(1000, 400), 35)
	_spawn_chest(Vector2(260, 560), 20)
	status_label.text = "RERUNTUHAN"
	door_pos = Vector2(120, 400)
	if quest_stage < 3:
		quest_stage = 3
	_start_cutscene([
		{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Reruntuhan Kuno menyimpan artefak yang bisa melemahkan Rangkull."},
		{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Aku harus menemukan artefak itu."},
	])

func _enter_coast() -> void:
	mode = "coast"
	world_w = 1200
	world_h = 800
	Game.level = "coast"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_coast()
	player.position = Vector2(140, 400)
	npc.visible = false
	dialog_label.text = "Pantai Ashen: area terbuka dengan monster pesisir. Kumpulkan loot!"
	Game.set_objective("Jelajahi Pantai Ashen dan amankan area.")
	Sfx.play_music("res://assets/audio/theme_village.ogg")
	_spawn_coast_enemies()
	_spawn_coins([Vector2(300,260), Vector2(700,500), Vector2(950,260), Vector2(1050,560)])
	_spawn_chest(Vector2(980, 220), 30)
	_spawn_coins([Vector2(200,560)])
	status_label.text = "PANTAI"
	door_pos = Vector2(120, 400)
	_start_cutscene([
		{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Pantai Ashen dulunya jalur dagang desa. Sekarang monster pesisir menguasainya."},
		{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Kalau pantai aman, suplai dan harapan Ashenfall bisa kembali."},
	])

func _enter_cave() -> void:
	mode = "cave"
	world_w = 1200
	world_h = 800
	Game.level = "cave"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_cave()
	player.position = Vector2(140, 400)
	npc.visible = false
	dialog_label.text = "Gua Kristal: hadapi Crystal Dragon untuk memutus sumber kegelapan."
	Game.set_objective("Quest 4: Kalahkan Crystal Dragon di Gua Kristal.")
	Sfx.play_music("res://assets/audio/theme_dungeon.ogg")
	_spawn_cave_enemies()
	_spawn_coins([Vector2(320,240), Vector2(620,200), Vector2(900,420), Vector2(760,620), Vector2(1000,260)])
	_spawn_chest(Vector2(980, 560), 50)
	status_label.text = "GUA KRISTAL"
	door_pos = Vector2(120, 400)
	_start_cutscene([
		{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Gua Kristal berdenyut dengan energi gelap."},
		{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Crystal Dragon... kalau aku menang, jalan ke Rangkull akan terbuka."},
	])

func _enter_overworld(from: String) -> void:
	mode = "overworld"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_overworld()
	npc.visible = false
	dialog_label.text = "Map Utama: jelajahi Ashenfall. Setiap wilayah menyimpan petunjuk untuk mengalahkan Rangkull."
	Game.set_objective("Jelajahi Ashenfall. Ikuti urutan quest di jurnal.")
	Sfx.play_music("res://assets/audio/theme_village.ogg")
	status_label.text = "MAP UTAMA"
	world_w = 2400
	world_h = 1200
	if from == "dari desa":
		player.position = village_gate + Vector2(50,0)
	elif from == "dari dungeon":
		player.position = dungeon_gate + Vector2(-50,0)
	elif from == "dari hutan":
		player.position = forest_gate + Vector2(0, 50)
	elif from == "dari reruntuhan":
		player.position = ruins_gate + Vector2(0, -50)
	elif from == "dari gua":
		player.position = cave_gate + Vector2(-50, 0)
	elif from == "dari pantai":
		player.position = coast_gate + Vector2(0, -50)
	elif from == "dari castle":
		player.position = castle_gate + Vector2(-50, 0)
	else:
		player.position = Vector2(500, 360)

func _build_overworld() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	# bigger grass/sand base
	for y in range(0, 38):
		for x in range(0, 75):
			var idx := 0
			var r := (x*7 + y*13) % 10
			if y > 26:
				idx = [48,49,50,51,48,49,50,52,48,49][r] # darker/wild ground
			elif x > 50:
				idx = [0,1,2,3,0,1,2,4,1,0][r]
			elif y < 8:
				idx = [1,2,1,2,3,1,2,0,1,2][r]
			else:
				idx = [1,2,3,4,1,2,3,0,1,2][r]
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	# main road east-west
	for x in range(8, 70):
		_place_tile(3, Vector2(x*32+16, 11*32+16), 2.0, null, "town")
		_place_tile(4, Vector2(x*32+16, 12*32+16), 2.0, null, "town")
	# branch to forest (north)
	for y in range(6, 12):
		_place_tile(3, Vector2(30*32+16, y*32+16), 2.0, null, "town")
	# branch to ruins (south)
	for y in range(12, 24):
		_place_tile(3, Vector2(47*32+16, y*32+16), 2.0, null, "town")
	# village area
	for y in range(9, 15):
		for x in range(6, 12):
			_place_tile(2, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	_place_tile(60, village_gate, 2.0, null, "town")
	# forest area
	for y in range(4, 10):
		for x in range(26, 38):
			_place_tile(1, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	_place_tile(67, forest_gate, 2.0, null, "town")
	# dungeon area
	for y in range(13, 20):
		for x in range(50, 58):
			_place_tile(50, Vector2(x*32+16, y*32+16), 2.0)
	_place_tile(36, dungeon_gate, 2.0)
	# ruins area
	for y in range(22, 29):
		for x in range(42, 52):
			_place_tile(49, Vector2(x*32+16, y*32+16), 2.0)
	_place_tile(58, ruins_gate, 2.0)
	# cave area
	for y in range(6, 12):
		for x in range(62, 70):
			_place_tile(50, Vector2(x*32+16, y*32+16), 2.0)
	_place_tile(36, cave_gate, 2.0)
	# coast area
	for y in range(28, 36):
		for x in range(18, 30):
			_place_tile(49, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	_place_tile(60, coast_gate, 2.0, null, "town")
	# castle area
	for y in range(24, 31):
		for x in range(64, 72):
			_place_tile(52, Vector2(x*32+16, y*32+16), 2.0)
	_place_tile(58, castle_gate, 2.0)
	# decor
	var trees = [Vector2(5,6),Vector2(7,5),Vector2(10,5),Vector2(14,6),Vector2(18,7),Vector2(22,5),Vector2(24,8),Vector2(35,6),Vector2(37,5),Vector2(40,7),Vector2(44,6),Vector2(46,9),Vector2(20,18),Vector2(26,20),Vector2(34,18),Vector2(42,21),Vector2(58,8),Vector2(62,10),Vector2(66,18),Vector2(12,24),Vector2(18,28),Vector2(30,30),Vector2(60,28)]
	for i in trees.size():
		_place_tile(67 if i%2==0 else 68, trees[i]*32 + Vector2(16,16), 2.0, null, "town")
	# labels
	var l1 := Label.new(); l1.text = "DESA"; l1.position = village_gate + Vector2(-20,-60); l1.add_theme_font_size_override("font_size", 10); map_root.add_child(l1)
	var l2 := Label.new(); l2.text = "HUTAN"; l2.position = forest_gate + Vector2(-20,-60); l2.add_theme_font_size_override("font_size", 10); map_root.add_child(l2)
	var l3 := Label.new(); l3.text = "DUNGEON"; l3.position = dungeon_gate + Vector2(-28,-60); l3.add_theme_font_size_override("font_size", 10); map_root.add_child(l3)
	var l5 := Label.new(); l5.text = "RERUNTUHAN"; l5.position = ruins_gate + Vector2(-34,-60); l5.add_theme_font_size_override("font_size", 10); map_root.add_child(l5)
	var l6 := Label.new(); l6.text = "GUA"; l6.position = cave_gate + Vector2(-14,-60); l6.add_theme_font_size_override("font_size", 10); map_root.add_child(l6)
	var l7 := Label.new(); l7.text = "PANTAI"; l7.position = coast_gate + Vector2(-24,-60); l7.add_theme_font_size_override("font_size", 10); map_root.add_child(l7)
	var l8 := Label.new(); l8.text = "CASTLE"; l8.position = castle_gate + Vector2(-24,-60); l8.add_theme_font_size_override("font_size", 10); map_root.add_child(l8)
	var l4 := Label.new(); l4.text = "Jalan Utama Ashenfall (jelajahi semua area)"; l4.position = Vector2(760, 420); l4.add_theme_font_size_override("font_size", 8); map_root.add_child(l4)
	# extra Tiny Town props on overworld
	_place_house(Vector2(180, 420))
	_place_house(Vector2(320, 420))
	_place_house(Vector2(600, 700))
	_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0085.png", Vector2(520, 520), 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0086.png", Vector2(552, 520), 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0097.png", Vector2(1000, 520), 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0098.png", Vector2(1032, 520), 2.0)
	for p in [Vector2(700,260), Vector2(760,260), Vector2(820,260), Vector2(1400,700), Vector2(1460,700), Vector2(1700,300), Vector2(1760,300), Vector2(1200,900)]:
		_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0104.png", p, 2.0)
	# roaming enemies on overworld (mixed types)
	_spawn_enemy("Slime", Vector2(900, 420), 2, 35.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0108.png", 1.8, "normal", 1, 5)
	_spawn_enemy("Goblin", Vector2(1200, 260), 3, 42.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0109.png", 2.0, "normal", 1, 6)
	_spawn_enemy("Bandit", Vector2(1450, 520), 5, 48.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.3, "regular", 1, 10)
	_spawn_enemy("Bandit", Vector2(1800, 760), 5, 48.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.3, "regular", 1, 10)
	_spawn_enemy("Wolf", Vector2(1000, 760), 4, 62.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0122.png", 2.1, "normal", 1, 8)
	_spawn_enemy("Forest Troll", Vector2(2100, 520), 10, 30.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0110.png", 3.0, "boss", 2, 20)
	_spawn_enemy("Dark Knight", Vector2(1850, 420), 12, 34.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0121.png", 2.8, "boss", 2, 22)
	_spawn_coins([Vector2(700,300),Vector2(1100,420),Vector2(1500,260),Vector2(500,500),Vector2(1300,600),Vector2(1700,900),Vector2(2000,500),Vector2(2100,340)])
	_spawn_chest(Vector2(2050, 300), 30)

func _check_overworld_gates() -> void:
	if mode != "overworld":
		return
	if player.global_position.distance_to(village_gate) < 70.0:
		status_label.text = "Gerbang Desa - tekan E"
	elif player.global_position.distance_to(dungeon_gate) < 70.0:
		status_label.text = "Gerbang Dungeon - tekan E"
	elif player.global_position.distance_to(forest_gate) < 70.0:
		status_label.text = "Hutan Ashenfall - tekan E (masuk)"
	elif player.global_position.distance_to(ruins_gate) < 70.0:
		status_label.text = "Reruntuhan Kuno - tekan E (masuk)"
	elif player.global_position.distance_to(cave_gate) < 70.0:
		status_label.text = "Gua Kristal - tekan E (masuk)"
	elif player.global_position.distance_to(coast_gate) < 70.0:
		status_label.text = "Pantai Ashen - tekan E (masuk)"
	elif player.global_position.distance_to(castle_gate) < 70.0:
		status_label.text = "Castle Ruins - tekan E (masuk)"
	else:
		status_label.text = "MAP UTAMA (jelajahi ke gerbang area)"

func _check_progress() -> void:
	_update_boss_hp()
	if mode == "village" and enemies_root.get_child_count() == 0:
		door_active = true
		Game.set_objective("Desa aman. Pergi ke kanan untuk ke Map Utama, atau buka shop.")
		dialog_label.text = "Elder: Bagus! Buka shop (E) atau lanjut ke Map Utama (kanan)."
	if mode == "dungeon" and enemies_root.get_child_count() == 0 and not won:
		door_active = true
		status_label.text = "Dungeon bersih! Kembali ke pintu kiri (E)."
		Game.set_objective("Dungeon aman. Kembali ke Map Utama lewat pintu kiri.")
	if mode == "forest" and enemies_root.get_child_count() == 0:
		door_active = true
		status_label.text = "Hutan aman! Kembali ke gerbang (E)."
		if quest_stage <= 2:
			quest_stage = 3
			Game.set_objective("Quest 3: Telusuri Reruntuhan Kuno untuk petunjuk artefak.")
			dialog_label.text = "Kamu menemukan jejak artefak. Lanjut ke Reruntuhan Kuno."
			_start_cutscene([
				{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Di hutan, kamu menemukan pecahan peta kuno menuju Reruntuhan."},
				{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Reruntuhan ini pasti menyimpan petunjuk untuk mengalahkan Rangkull."},
			])
		else:
			Game.set_objective("Hutan aman. Lanjutkan petualanganmu.")
	if mode == "ruins" and enemies_root.get_child_count() == 0:
		door_active = true
		status_label.text = "Reruntuhan aman! Kembali ke gerbang (E)."
		if quest_stage <= 3:
			quest_stage = 4
			Game.set_objective("Quest 4: Masuk Gua Kristal dan kalahkan Crystal Dragon.")
			dialog_label.text = "Artefak ditemukan! Sekarang pergi ke Gua Kristal."
			_start_cutscene([
				{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Di reruntuhan, kamu menemukan Artefak Cahaya yang bergetar."},
				{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Artefak ini bereaksi... sumber kekuatannya ada di Gua Kristal."},
			])
		else:
			Game.set_objective("Reruntuhan aman. Lanjut ke tujuan berikutnya.")
	if mode == "cave" and enemies_root.get_child_count() == 0:
		door_active = true
		status_label.text = "Gua aman! Kembali ke gerbang (E)."
		if quest_stage <= 4:
			quest_stage = 5
			Game.set_objective("Quest 5: Masuk Dungeon dan kalahkan Rangkull.")
			dialog_label.text = "Crystal Dragon tumbang! Saatnya menghadapi Rangkull."
			_start_cutscene([
				{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Crystal Dragon runtuh. Energi kegelapan melemah."},
				{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Ini saatnya. Aku akan mengakhiri teror Rangkull di Dungeon."},
			])
		else:
			Game.set_objective("Gua Kristal aman. Kembali ke Map Utama.")
	if mode == "coast" and enemies_root.get_child_count() == 0:
		door_active = true
		status_label.text = "Pantai aman! Kembali ke gerbang (E)."
		Game.set_objective("Pantai Ashen aman. Kamu dapat tambahan loot untuk persiapan.")
	if mode == "castle" and enemies_root.get_child_count() == 0:
		door_active = true
		status_label.text = "Castle aman! Kembali ke gerbang (E)."
		Game.set_objective("Castle Ruins ditaklukkan. Loot besar didapat!")

func _do_dash() -> void:
	if dash_cd > 0.0 or game_over or won:
		return
	dash_cd = 1.2
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = Vector2.LEFT if player.flip_h else Vector2.RIGHT
	player.position += dir * 90.0
	_clamp_player()
	Sfx.play("swing", -10.0)
	_spawn_fx_text(player.global_position, "DASH", Color(0.7,0.9,1.0))

func _do_skill() -> void:
	if skill_cd > 0.0 or game_over or won:
		return
	skill_cd = 3.5
	Sfx.play("roar", -10.0)
	_spawn_fx_text(player.global_position, "SKILL!", Color(1,0.8,0.3))
	_screen_shake(6.0)
	for e in enemies_root.get_children():
		if not is_instance_valid(e):
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d < 90.0:
			var dmg: int = int(weapons[weapon_idx].atk) + 1
			e.hp -= dmg
			_spawn_fx_text(e.global_position, "-%d" % dmg, Color(1,0.9,0.4))
			e.modulate = Color(1,0.4,0.4)
			var t2 := create_tween()
			t2.tween_property(e, "modulate", Color(1,1,1), 0.12)
			if e.is_boss:
				_screen_shake(3.0)
			if e.hp <= 0:
				_handle_enemy_killed(e)

func _handle_enemy_killed(e) -> void:
	Game.kills += 1
	var reward: int = int(e.reward)
	Game.add_coins(reward)
	materials += 1
	if randf() < 0.25:
		potions += 1
		_spawn_fx_text(e.global_position, "+POT", Color(0.5,1,0.5))
	_spawn_fx_text(e.global_position, "+%d" % reward, Color(1,1,0.4))
	Sfx.play("enemy_die", -6.0)
	if mode == "village" and quest_stage == 1 and not e.is_boss:
		quest_kills += 1
		if quest_kills >= quest_kills_needed:
			quest_stage = 2
			status_label.text = "Quest 1 selesai! Pergi ke Hutan di Map Utama."
			dialog_label.text = "Elder: Bagus! Sekarang cek Hutan Ashenfall di Map Utama."
	if e.is_boss:
		Sfx.play("roar", -8.0)
		Game.boss_defeated = true
		Sfx.stop_music(true)
		var t := Game.run_time
		if Game.best_time <= 0.0 or t < Game.best_time:
			Game.best_time = t
			Game.save_save()
		status_label.text = "Boss kalah!"
		Game.set_objective("Ashenfall aman. Waktu: %.1f detik" % t)
		story_stage = 3
		quest_stage = 4
		_start_cutscene([
			{"speaker":"Rangkull","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png","text":"Tidak... kekuatanku... runtuh..."},
			{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Ini akhir dari terormu, Rangkull."},
			{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Cahaya kembali ke Ashenfall. Dungeon perlahan sunyi."},
		])
	e.queue_free()

func _do_attack() -> void:
	if game_over or won or attack_cd > 0.0:
		return
	attack_cd = 0.35
	Sfx.play("swing", -6.0)
	var tw := create_tween()
	tw.tween_property(player, "rotation_degrees", -18.0 if not player.flip_h else 18.0, 0.05)
	tw.tween_property(player, "rotation_degrees", 0.0, 0.1)
	var hit_pos := player.global_position + Vector2(24 if not player.flip_h else -24, 0)
	_slash_fx(hit_pos)
	var atk: int = int(weapons[weapon_idx].atk)
	for e in enemies_root.get_children():
		if not is_instance_valid(e):
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d < 58.0:
			e.hp -= atk
			Sfx.play("hit", -8.0)
			_spawn_fx_text(e.global_position, "-%d" % atk, Color(1,0.7,0.3))
			e.modulate = Color(1, 0.4, 0.4)
			var t2 := create_tween()
			t2.tween_property(e, "modulate", Color(1, 1, 1), 0.12)
			if e.is_boss:
				_screen_shake(3.0)
			if e.hp <= 0:
				Game.kills += 1
				var reward: int = int(e.reward)
				Game.add_coins(reward)
				materials += 1
				if randf() < 0.25:
					potions += 1
					_spawn_fx_text(e.global_position, "+POT", Color(0.5,1,0.5))
				_spawn_fx_text(e.global_position, "+%d" % reward, Color(1,1,0.4))
				Sfx.play("enemy_die", -6.0)
				if mode == "village" and quest_stage == 1 and not e.is_boss:
					quest_kills += 1
					if quest_kills >= quest_kills_needed:
						quest_stage = 2
						status_label.text = "Quest 1 selesai! Pergi ke Hutan di Map Utama."
						dialog_label.text = "Elder: Bagus! Sekarang cek Hutan Ashenfall di Map Utama."
				if e.is_boss:
					Sfx.play("roar", -8.0)
					Game.boss_defeated = true
					Sfx.stop_music(true)
					var t := Game.run_time
					if Game.best_time <= 0.0 or t < Game.best_time:
						Game.best_time = t
						Game.save_save()
					status_label.text = "Boss kalah!"
					Game.set_objective("Ashenfall aman. Waktu: %.1f detik" % t)
					story_stage = 3
					quest_stage = 4
					_start_cutscene([
						{"speaker":"Rangkull","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png","text":"Tidak... kekuatanku... runtuh..."},
						{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Ini akhir dari terormu, Rangkull."},
						{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Cahaya kembali ke Ashenfall. Dungeon perlahan sunyi."},
					])
				e.queue_free()

func _spawn_enemy_projectile(pos: Vector2, dir: Vector2, tier: String) -> void:
	if projectiles_root == null:
		return
	var p := Area2D.new()
	p.position = pos
	p.set_meta("vel", dir * (140.0 if tier == "dragon" else 120.0))
	p.set_meta("life", 2.2)
	p.set_meta("tier", tier)
	var s := Sprite2D.new()
	s.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0114.png") if ResourceLoader.exists("res://assets/kenney_tiny_dungeon/Tiles/tile_0114.png") else null
	s.scale = Vector2(1.2, 1.2)
	s.modulate = Color(1.0, 0.5, 0.3) if tier == "dragon" else Color(0.9, 0.4, 0.9)
	p.add_child(s)
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 8.0
	shape.shape = c
	p.add_child(shape)
	projectiles_root.add_child(p)

func _move_projectiles(delta: float) -> void:
	if projectiles_root == null:
		return
	for p in projectiles_root.get_children():
		if not is_instance_valid(p):
			continue
		var vel: Vector2 = p.get_meta("vel")
		p.position += vel * delta
		p.set_meta("life", float(p.get_meta("life")) - delta)
		if p.position.distance_to(player.global_position) < 16.0 and invuln <= 0.0:
			invuln = 0.8
			Sfx.play("hurt", -4.0)
			player.modulate = Color(1, 0.3, 0.3)
			var tw := create_tween()
			tw.tween_property(player, "modulate", Color(1, 1, 1), 0.2)
			var tier := str(p.get_meta("tier"))
			var dmg := 2 if tier == "dragon" else 1
			dmg = maxi(1, dmg - int(armors[armor_idx].def))
			var dead := Game.damage_player(dmg)
			p.queue_free()
			if dead:
				_game_over()
			continue
		if float(p.get_meta("life")) <= 0.0:
			p.queue_free()

func _move_enemies(delta: float) -> void:
	for e in enemies_root.get_children():
		if not is_instance_valid(e):
			continue
		# simple bob animation
		var spr = e.get_node_or_null("Sprite2D")
		if spr == null and e.get_child_count() > 0:
			for ch in e.get_children():
				if ch is Sprite2D:
					spr = ch
					break
		if spr:
			spr.scale.y = e.base_scale + sin(Time.get_ticks_msec()/180.0 + e.global_position.x) * 0.05
		var to_player: Vector2 = player.global_position - e.global_position
		var dist: float = to_player.length()
		var speed_e: float = e.spd
		if e.tier == "boss" and dist < 180.0:
			speed_e = e.spd * 1.25
		elif e.tier == "dragon":
			speed_e = e.spd * (1.15 if dist < 220.0 else 0.9)
		elif e.tier == "regular" and dist < 160.0:
			speed_e = e.spd * 1.1
		# special attacks for boss/dragon
		if e.tier in ["boss", "dragon"]:
			e.shoot_cd -= delta
			e.charge_cd -= delta
			var enraged: bool = e.max_hp > 0 and float(e.hp) <= float(e.max_hp) * 0.45
			if enraged:
				speed_e *= 1.25
			if e.charging > 0.0:
				e.charging -= delta
				speed_e = speed_e * (2.4 if enraged else 2.2)
				if spr:
					spr.modulate = Color(1,0.25,0.25)
			elif spr:
				# restore tint
				if enraged:
					spr.modulate = Color(1.0, 0.35, 0.35)
				elif e.tier == "boss":
					spr.modulate = Color(1.0, 0.7, 0.7)
				else:
					spr.modulate = Color(1.0, 0.55, 0.4)
			if e.charge_cd <= 0.0 and dist < 240.0:
				e.charging = 0.35
				e.charge_cd = (2.0 if enraged else 2.8) if e.tier == "boss" else (2.2 if enraged else 3.5)
				_spawn_fx_text(e.global_position, "ENRAGE!" if enraged else "CHARGE!", Color(1,0.4,0.3))
			if e.shoot_cd <= 0.0 and dist < 280.0:
				var base_dir: Vector2 = (player.global_position - e.global_position).normalized()
				_spawn_enemy_projectile(e.global_position, base_dir, e.tier)
				if enraged:
					_spawn_enemy_projectile(e.global_position, base_dir.rotated(0.25), e.tier)
					_spawn_enemy_projectile(e.global_position, base_dir.rotated(-0.25), e.tier)
				elif e.tier == "dragon":
					_spawn_enemy_projectile(e.global_position, base_dir.rotated(0.18), e.tier)
				e.shoot_cd = (1.2 if enraged else 2.0) if e.tier == "boss" else (1.0 if enraged else 1.6)
		if dist > 20.0:
			e.global_position += to_player.normalized() * speed_e * delta
			if spr and absf(to_player.x) > 1:
				spr.flip_h = to_player.x < 0
		var touch_range: float = 30.0 if e.tier == "dragon" else (28.0 if e.is_boss else 22.0)
		if dist < touch_range and invuln <= 0.0:
			invuln = 0.8
			Sfx.play("hurt", -4.0)
			player.modulate = Color(1, 0.3, 0.3)
			var tw := create_tween()
			tw.tween_property(player, "modulate", Color(1, 1, 1), 0.2)
			var dmg: int = maxi(1, int(e.touch_damage) - int(armors[armor_idx].def))
			var dead := Game.damage_player(dmg)
			if dead:
				_game_over()

func _check_pickups() -> void:
	for c in pickups_root.get_children():
		if not is_instance_valid(c):
			continue
		if c.global_position.distance_to(player.global_position) < 24.0:
			if c.heal > 0:
				Game.heal_player(c.heal)
				_spawn_fx_text(c.global_position, "+HP", Color(0.5,1,0.5))
				Sfx.play("potion", -6.0)
			else:
				Game.add_coins(c.value)
				_spawn_fx_text(c.global_position, "+%d" % c.value, Color(1,1,0.4))
				Sfx.play("coin", -6.0)
			c.queue_free()

func _spawn_village_enemies() -> void:
	# normal monsters
	_spawn_enemy("Goblin", Vector2(420,140), 3, 50.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0109.png", 2.0, "normal", 1, 6)
	_spawn_enemy("Goblin", Vector2(560,340), 3, 54.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0109.png", 2.0, "normal", 1, 6)
	_spawn_enemy("Slime", Vector2(520,160), 2, 38.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0108.png", 1.8, "normal", 1, 5)

func _spawn_dungeon_enemies() -> void:
	# boss + regular mobs
	_spawn_enemy("Rangkull", Vector2(620, 250), 18, 45.0, true, "res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png", 3.0, "boss", 2, 30)
	_spawn_enemy("Knight", Vector2(500, 150), 5, 58.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0122.png", 2.2, "regular", 1, 10)
	_spawn_enemy("Knight", Vector2(500, 360), 5, 58.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0122.png", 2.2, "regular", 1, 10)
	_spawn_enemy("Slime", Vector2(350, 250), 2, 55.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0108.png", 1.8, "normal", 1, 5)
	_spawn_enemy("Dungeon Warden", Vector2(420, 400), 10, 40.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0121.png", 2.8, "regular", 2, 18)

func _spawn_forest_enemies() -> void:
	_spawn_enemy("Wolf", Vector2(500, 260), 3, 68.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0122.png", 2.0, "normal", 1, 7)
	_spawn_enemy("Wolf", Vector2(780, 520), 3, 68.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0122.png", 2.0, "normal", 1, 7)
	_spawn_enemy("Slime", Vector2(900, 300), 2, 40.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0108.png", 1.8, "normal", 1, 5)
	_spawn_enemy("Bandit", Vector2(650, 620), 6, 52.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.4, "regular", 2, 12)
	_spawn_enemy("Forest Brute", Vector2(300, 560), 9, 34.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0110.png", 2.8, "regular", 2, 16)

func _spawn_ruins_enemies() -> void:
	_spawn_enemy("Guard", Vector2(520, 260), 5, 52.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.2, "regular", 1, 10)
	_spawn_enemy("Guard", Vector2(820, 320), 5, 52.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.2, "regular", 1, 10)
	_spawn_enemy("Wraith", Vector2(700, 560), 7, 48.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0121.png", 2.5, "regular", 2, 14)
	_spawn_enemy("Stone Giant", Vector2(980, 500), 12, 34.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0110.png", 3.2, "boss", 2, 22)

func _spawn_cave_enemies() -> void:
	_spawn_enemy("Bat", Vector2(500, 260), 3, 78.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png", 1.8, "normal", 1, 6)
	_spawn_enemy("Bat", Vector2(760, 520), 3, 78.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png", 1.8, "normal", 1, 6)
	_spawn_enemy("Cave Ogre", Vector2(980, 340), 10, 36.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0110.png", 2.8, "regular", 2, 16)
	_spawn_enemy("Crystal Dragon", Vector2(650, 620), 22, 30.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0124.png", 3.8, "dragon", 3, 40)

func _spawn_enemy(n: String, pos: Vector2, hp: int, spd: float, is_boss: bool, tex_path: String, scale_v: float, tier: String = "normal", touch_damage: int = 1, reward: int = 6) -> void:
	var e := Area2D.new()
	e.set_script(load("res://scripts/enemy.gd"))
	e.name = n
	e.position = pos
	e.hp = hp
	e.max_hp = hp
	e.spd = spd
	e.is_boss = is_boss
	e.base_scale = scale_v
	e.tier = tier
	e.touch_damage = touch_damage
	e.reward = reward
	var sprite := Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	else:
		sprite.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0109.png")
	sprite.scale = Vector2(scale_v, scale_v)
	# visual tint per tier
	match tier:
		"regular":
			sprite.modulate = Color(1.0, 0.95, 0.8)
		"boss":
			sprite.modulate = Color(1.0, 0.7, 0.7)
		"dragon":
			sprite.modulate = Color(1.0, 0.55, 0.4)
		_:
			sprite.modulate = Color(1,1,1)
	e.add_child(sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0 if tier == "dragon" else (22.0 if is_boss else 14.0)
	shape.shape = circle
	e.add_child(shape)
	# name tag for bigger monsters
	if tier in ["boss", "dragon", "regular"]:
		var lbl := Label.new()
		lbl.text = n
		lbl.position = Vector2(-20, -34 if tier != "normal" else -24)
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.modulate = Color(1,0.9,0.7) if tier != "dragon" else Color(1,0.6,0.4)
		e.add_child(lbl)
	enemies_root.add_child(e)

func _spawn_chest(pos: Vector2, value: int) -> void:
	var c := Node2D.new()
	c.set_script(load("res://scripts/pickup.gd"))
	c.name = "Chest"
	c.position = pos
	c.value = value
	c.heal = 0
	var sprite := Sprite2D.new()
	sprite.texture = _atlas_tex(89)
	sprite.scale = Vector2(2.0, 2.0)
	c.add_child(sprite)
	pickups_root.add_child(c)

func _spawn_coins(positions: Array) -> void:
	for i in positions.size():
		var c := Node2D.new()
		c.set_script(load("res://scripts/pickup.gd"))
		c.name = "Pickup%d" % i
		c.position = positions[i]
		c.value = 10
		c.heal = 1 if (i % 2 == 1) else 0
		var sprite := Sprite2D.new()
		var tex_path := "res://assets/kenney_tiny_dungeon/Tiles/tile_0114.png" if c.heal > 0 else "res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png"
		if ResourceLoader.exists(tex_path):
			sprite.texture = load(tex_path)
		sprite.scale = Vector2(1.8, 1.8)
		c.add_child(sprite)
		pickups_root.add_child(c)

func _clear_nodes() -> void:
	for n in enemies_root.get_children():
		n.queue_free()
	for n in pickups_root.get_children():
		n.queue_free()
	if projectiles_root:
		for n in projectiles_root.get_children():
			n.queue_free()

func _screen_shake(amount: float = 4.0) -> void:
	var tw := create_tween()
	tw.tween_property(cam, "offset", Vector2(amount, 0), 0.03)
	tw.tween_property(cam, "offset", Vector2(-amount, 0), 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.03)

func _spawn_fx_text(pos: Vector2, text: String, color: Color = Color(1,1,1)) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos + Vector2(-10, -20)
	l.modulate = color
	l.z_index = 20
	l.add_theme_font_size_override("font_size", 8)
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 24, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(l.queue_free)

func _slash_fx(pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0103.png")
	s.position = pos
	s.scale = Vector2(1.5, 1.5)
	s.z_index = 15
	add_child(s)
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.2)
	tw.tween_callback(s.queue_free)

func _atlas_tex(index: int, tileset: String = "dungeon") -> AtlasTexture:
	var atlas := AtlasTexture.new()
	var path := "res://assets/kenney_tiny_dungeon/Tilemap/tilemap_packed.png"
	if tileset == "town":
		path = "res://assets/kenney_tinytown/Tilemap/tilemap_packed.png"
	atlas.atlas = load(path)
	var col := index % 12
	var row := int(index / 12)
	atlas.region = Rect2(col * 16, row * 16, 16, 16)
	return atlas

func _place_tile(index: int, pos: Vector2, scale_v: float = 2.0, parent: Node = null, tileset: String = "dungeon") -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _atlas_tex(index, tileset)
	s.position = pos
	s.scale = Vector2(scale_v, scale_v)
	(parent if parent != null else map_root).add_child(s)
	return s

func _place_tile_file(path: String, pos: Vector2, scale_v: float = 2.0, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	if ResourceLoader.exists(path):
		s.texture = load(path)
	s.position = pos
	s.scale = Vector2(scale_v, scale_v)
	(parent if parent != null else map_root).add_child(s)
	return s

func _build_forest() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	for y in range(0, 25):
		for x in range(0, 38):
			var idx: int = int([0,1,2,1,0,2,3,1][(x + y*5) % 8])
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	# paths
	for x in range(4, 34):
		_place_tile(3, Vector2(x*32+16, 12*32+16), 2.0, null, "town")
		_place_tile(4, Vector2(x*32+16, 13*32+16), 2.0, null, "town")
	for y in range(6, 20):
		_place_tile(3, Vector2(18*32+16, y*32+16), 2.0, null, "town")
	# dense trees/bushes
	var trees = [Vector2(5,5),Vector2(7,6),Vector2(9,4),Vector2(12,6),Vector2(24,5),Vector2(28,7),Vector2(32,5),Vector2(6,18),Vector2(10,20),Vector2(15,18),Vector2(22,19),Vector2(27,17),Vector2(31,20),Vector2(16,8),Vector2(20,8),Vector2(14,16),Vector2(24,15)]
	for i in trees.size():
		var tname := "tile_0044.png" if i % 3 == 0 else ("tile_0045.png" if i % 3 == 1 else "tile_0056.png")
		_place_tile_file("res://assets/kenney_tinytown/Tiles/" + tname, trees[i] * 32 + Vector2(16,16), 2.0)
	# gate back marker
	_place_tile(67, door_pos, 2.0, null, "town")
	var l := Label.new(); l.text = "KELUAR"; l.position = door_pos + Vector2(-20,-40); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)

func _build_ruins() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	for y in range(0, 25):
		for x in range(0, 38):
			var idx: int = int([48,49,50,51,48,50,49,52][(x + y*3) % 8])
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0)
	# broken structures
	for x in range(4, 34):
		if x % 6 == 0:
			continue
		_place_tile(52, Vector2(x*32+16, 5*32+16), 2.0)
		_place_tile(52, Vector2(x*32+16, 20*32+16), 2.0)
	for y in range(5, 21):
		if y % 5 == 0:
			continue
		_place_tile(52, Vector2(6*32+16, y*32+16), 2.0)
		_place_tile(52, Vector2(31*32+16, y*32+16), 2.0)
	# decor
	var decos = [Vector2(10,8),Vector2(14,14),Vector2(18,10),Vector2(24,16),Vector2(28,9),Vector2(22,18),Vector2(9,18),Vector2(30,14)]
	for i in decos.size():
		_place_tile(58 if i % 2 == 0 else 59, decos[i]*32 + Vector2(16,16), 2.0)
	_place_tile(36, door_pos, 2.0)
	var l := Label.new(); l.text = "KELUAR"; l.position = door_pos + Vector2(-20,-40); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)

func _enter_castle() -> void:
	mode = "castle"
	world_w = 1200
	world_h = 800
	Game.level = "castle"
	door_active = false
	shop_open = false
	shop_panel.visible = false
	_clear_nodes()
	_build_castle()
	player.position = Vector2(140, 400)
	npc.visible = false
	dialog_label.text = "Castle Ruins: benteng tua penuh monster elit."
	Game.set_objective("Taklukkan Castle Ruins dan kalahkan penguasa benteng.")
	Sfx.play_music("res://assets/audio/theme_dungeon.ogg")
	_spawn_castle_enemies()
	_spawn_coins([Vector2(350,220), Vector2(600,420), Vector2(950,260), Vector2(850,620)])
	_spawn_chest(Vector2(980, 400), 50)
	_spawn_coins([Vector2(260,560)])
	status_label.text = "CASTLE RUINS"
	door_pos = Vector2(120, 400)
	if not lore_castle_seen:
		lore_castle_seen = true
		_start_cutscene([
			{"speaker":"Narator","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0116.png","text":"Castle Ruins adalah benteng tua yang dulu melindungi Ashenfall. Sekarang jadi sarang pengikut Rangkull."},
			{"speaker":"Hero","portrait":"res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png","text":"Kalau benteng ini jatuh, jalan ke Dungeon akan terbuka lebih aman."},
		])

func _build_castle() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	for y in range(0, 25):
		for x in range(0, 38):
			var idx: int = int([48,50,51,52,48,50,51,49][(x + y*3) % 8])
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0)
	for x in range(4, 34):
		_place_tile(52, Vector2(x*32+16, 4*32+16), 2.0)
		_place_tile(52, Vector2(x*32+16, 20*32+16), 2.0)
	for y in range(4, 21):
		_place_tile(52, Vector2(4*32+16, y*32+16), 2.0)
		_place_tile(52, Vector2(33*32+16, y*32+16), 2.0)
	for p in [Vector2(10,8),Vector2(18,10),Vector2(26,8),Vector2(14,16),Vector2(24,16)]:
		_place_tile(58 if int(p.x)%2==0 else 59, p*32 + Vector2(16,16), 2.0)
	_place_tile(36, door_pos, 2.0)
	var l := Label.new(); l.text = "KELUAR"; l.position = door_pos + Vector2(-20,-40); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)

func _spawn_castle_enemies() -> void:
	_spawn_enemy("Castle Guard", Vector2(500, 260), 7, 50.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.4, "regular", 2, 14)
	_spawn_enemy("Castle Guard", Vector2(820, 320), 7, 50.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.4, "regular", 2, 14)
	_spawn_enemy("Dark Mage", Vector2(700, 560), 9, 42.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0121.png", 2.6, "regular", 2, 18)
	_spawn_enemy("Castle Lord", Vector2(980, 420), 24, 32.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0124.png", 3.8, "dragon", 3, 45)

func _build_coast() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	for y in range(0, 25):
		for x in range(0, 38):
			var idx: int = int([1,2,3,2,1,2,3,2][(x + y*3) % 8])
			if y > 16:
				idx = int([48,49,50,49,48,50,49,48][(x + y*5) % 8])
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0, null, "town")
	# shoreline
	for x in range(0, 38):
		_place_tile(4, Vector2(x*32+16, 16*32+16), 2.0, null, "town")
	# props
	for p in [Vector2(6,6),Vector2(10,8),Vector2(20,6),Vector2(28,9),Vector2(32,7)]:
		_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0044.png", p*32 + Vector2(16,16), 2.0)
	_place_tile(67, door_pos, 2.0, null, "town")
	var l := Label.new(); l.text = "KELUAR"; l.position = door_pos + Vector2(-20,-40); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)

func _spawn_coast_enemies() -> void:
	_spawn_enemy("Crab", Vector2(500, 300), 3, 45.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0108.png", 2.0, "normal", 1, 7)
	_spawn_enemy("Pirate", Vector2(800, 260), 5, 52.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.2, "regular", 1, 12)
	_spawn_enemy("Pirate", Vector2(950, 560), 5, 52.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0111.png", 2.2, "regular", 1, 12)
	_spawn_enemy("Sea Beast", Vector2(700, 620), 12, 34.0, false, "res://assets/kenney_tiny_dungeon/Tiles/tile_0124.png", 3.2, "boss", 2, 24)

func _build_cave() -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	for y in range(0, 25):
		for x in range(0, 38):
			var idx: int = int([40,41,52,40,41,52,53,41][(x + y*7) % 8])
			_place_tile(idx, Vector2(x*32+16, y*32+16), 2.0)
	# cave walls / crystals decor
	for x in range(3, 35):
		if x % 5 == 0:
			_place_tile(56, Vector2(x*32+16, 3*32+16), 2.0)
			_place_tile(56, Vector2(x*32+16, 21*32+16), 2.0)
	for p in [Vector2(8,6),Vector2(14,10),Vector2(20,7),Vector2(26,12),Vector2(30,8),Vector2(12,17),Vector2(22,18),Vector2(28,16)]:
		_place_tile(58 if int(p.x) % 2 == 0 else 59, p*32 + Vector2(16,16), 2.0)
	_place_tile(36, door_pos, 2.0)
	var l := Label.new(); l.text = "KELUAR"; l.position = door_pos + Vector2(-20,-40); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)

func _build_map(dungeon: bool) -> void:
	for n in map_root.get_children():
		n.queue_free()
	ground.visible = false
	bg.visible = false
	if not dungeon:
		# village uses Tiny Town assets
		var floor_tiles: Array = [0, 1, 2, 0, 1, 2, 1, 0, 2, 1]
		for y in range(2, 15):
			for x in range(2, 24):
				var idx: int = int(floor_tiles[(x + y * 7) % floor_tiles.size()])
				_place_tile(idx, Vector2(x * 32 + 16, y * 32 + 16), 2.0, null, "town")
		# dirt path
		for x in range(3, 23):
			_place_tile(3, Vector2(x * 32 + 16, 8 * 32 + 16), 2.0, null, "town")
			_place_tile(4, Vector2(x * 32 + 16, 9 * 32 + 16), 2.0, null, "town")
		# border trees/fences (town)
		for x in range(2, 24):
			_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0104.png", Vector2(x * 32 + 16, 2 * 32 + 16), 2.0)
			_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0104.png", Vector2(x * 32 + 16, 14 * 32 + 16), 2.0)
		for y in range(2, 15):
			_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0104.png", Vector2(2 * 32 + 16, y * 32 + 16), 2.0)
			_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0104.png", Vector2(23 * 32 + 16, y * 32 + 16), 2.0)
		# houses (Tiny Town tiles)
		_place_house(Vector2(5*32+16, 5*32+16))
		_place_house(Vector2(16*32+16, 5*32+16))
		# trees / decor
		var decos = [Vector2(9,4), Vector2(12,4), Vector2(6,11), Vector2(18,11), Vector2(10,11), Vector2(14,6)]
		for i in decos.size():
			var tname := "tile_0044.png" if i % 2 == 0 else "tile_0045.png"
			_place_tile_file("res://assets/kenney_tinytown/Tiles/" + tname, decos[i] * 32 + Vector2(16,16), 2.0)
		# exit sign to overworld
		_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0089.png", Vector2(22 * 32 + 16, 8 * 32 + 16), 2.0)
		_place_tile(60, Vector2(22 * 32 + 16, 9 * 32 + 16), 2.0) # keep dungeon arrow as clear exit marker
		var l := Label.new(); l.text = "KELUAR"; l.position = Vector2(22*32-10, 7*32); l.add_theme_font_size_override("font_size", 8); map_root.add_child(l)
		_place_tile_file("res://assets/kenney_tinytown/Tiles/tile_0087.png", Vector2(8*32+16, 6*32+16), 2.0)
		var qb := Label.new(); qb.text = "QUEST BOARD"; qb.position = Vector2(7*32-10, 5*32); qb.add_theme_font_size_override("font_size", 7); map_root.add_child(qb)
	else:
		var floor_tiles: Array = [48, 50, 51, 48, 50, 51, 48, 49]
		var wall_top := 40
		var wall_fill := 52
		for y in range(2, 15):
			for x in range(2, 24):
				var idx: int = int(floor_tiles[(x + y * 7) % floor_tiles.size()])
				_place_tile(idx, Vector2(x * 32 + 16, y * 32 + 16), 2.0)
		# walls
		for x in range(2, 24):
			_place_tile(wall_top, Vector2(x * 32 + 16, 2 * 32 + 16), 2.0)
			_place_tile(wall_fill, Vector2(x * 32 + 16, 14 * 32 + 16), 2.0)
		for y in range(2, 15):
			_place_tile(wall_fill, Vector2(2 * 32 + 16, y * 32 + 16), 2.0)
			_place_tile(wall_fill, Vector2(23 * 32 + 16, y * 32 + 16), 2.0)
		# decor
		var decos2 = [Vector2(10,5), Vector2(14,9), Vector2(7,10), Vector2(18,6), Vector2(16,4), Vector2(8,12)]
		for i in decos2.size():
			_place_tile(58 if i % 2 == 0 else 59, decos2[i] * 32 + Vector2(16,16), 2.0)
		_place_tile(36, Vector2(3 * 32 + 16, 8 * 32 + 16), 2.0) # exit to overworld
		_place_tile(42, Vector2(20 * 32 + 16, 8 * 32 + 16), 2.0)
		var l2 := Label.new(); l2.text = "KELUAR"; l2.position = Vector2(3*32-10, 7*32); l2.add_theme_font_size_override("font_size", 8); map_root.add_child(l2)

func _place_house(pos: Vector2) -> void:
	# simple 2x2 house using Tiny Town tiles (roof + body)
	var roof = ["tile_0060.png", "tile_0061.png"]
	var body = ["tile_0072.png", "tile_0073.png"]
	_place_tile_file("res://assets/kenney_tinytown/Tiles/" + roof[0], pos + Vector2(0, -32), 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/" + roof[1], pos + Vector2(32, -32), 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/" + body[0], pos, 2.0)
	_place_tile_file("res://assets/kenney_tinytown/Tiles/" + body[1], pos + Vector2(32, 0), 2.0)

func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.01:
		player.flip_h = dir.x < 0.0
		if weapon_sprite:
			weapon_sprite.flip_h = player.flip_h
			weapon_sprite.position.x = -10 if player.flip_h else 10

func _update_boss_hp() -> void:
	if mode != "dungeon":
		boss_hp_label.text = ""
		return
	for e in enemies_root.get_children():
		if is_instance_valid(e) and e.is_boss:
			boss_hp_label.text = "BOSS HP: %d" % e.hp
			return
	boss_hp_label.text = ""

func _objective_marker_text() -> String:
	var target := Vector2.ZERO
	var label := ""
	if mode == "overworld":
		if quest_stage <= 1:
			target = village_gate; label = "Desa"
		elif quest_stage == 2:
			target = forest_gate; label = "Hutan"
		elif quest_stage == 3:
			target = ruins_gate; label = "Reruntuhan"
		elif quest_stage == 4:
			target = cave_gate; label = "Gua"
		else:
			target = dungeon_gate; label = "Dungeon"
	elif mode == "village":
		target = door_pos; label = "Keluar"
	elif mode in ["forest", "ruins", "cave", "dungeon"]:
		target = door_pos; label = "Keluar"
	else:
		return "Marker: -"
	var d := target - player.global_position
	var dir := ""
	if absf(d.x) > absf(d.y):
		dir = "Timur" if d.x > 0 else "Barat"
	else:
		dir = "Selatan" if d.y > 0 else "Utara"
	return "Tujuan: %s (%s)" % [label, dir]

func _setup_minimap_ui() -> void:
	var panel = get_node_or_null("UI/MiniMap")
	if panel == null:
		return
	minimap_ui = Control.new()
	minimap_ui.set_script(load("res://scripts/minimap_ui.gd"))
	minimap_ui.position = Vector2(8, 18)
	minimap_ui.size = Vector2(134, 74)
	panel.add_child(minimap_ui)
	# move label below drawing
	minimap_label.position = Vector2(6, 96)
	minimap_label.size = Vector2(140, 60)
	panel.size = Vector2(150, 160)

func _update_minimap_ui() -> void:
	if minimap_ui == null:
		return
	minimap_ui.player_pos = player.global_position
	minimap_ui.world_size = Vector2(world_w, world_h)
	var markers := []
	if mode == "overworld":
		markers.append({"pos": village_gate, "color": Color(0.4,1,0.4), "label":"Desa"})
		markers.append({"pos": forest_gate, "color": Color(0.3,0.9,0.3), "label":"Hutan"})
		markers.append({"pos": ruins_gate, "color": Color(0.9,0.8,0.4), "label":"Reruntuhan"})
		markers.append({"pos": cave_gate, "color": Color(0.6,0.8,1.0), "label":"Gua"})
		markers.append({"pos": coast_gate, "color": Color(0.9,0.9,0.5), "label":"Pantai"})
		markers.append({"pos": castle_gate, "color": Color(0.8,0.5,1.0), "label":"Castle"})
		markers.append({"pos": dungeon_gate, "color": Color(1.0,0.4,0.4), "label":"Dungeon"})
	else:
		markers.append({"pos": door_pos, "color": Color(1,1,0.5), "label":"Keluar"})
	minimap_ui.markers = markers
	minimap_ui.queue_redraw()

func _update_minimap() -> void:
	if not minimap_label:
		return
	var pos := Vector2i(int(player.position.x/32), int(player.position.y/32))
	var q := ""
	if quest_stage == 1:
		q = "Q1: Basmi goblin (%d/%d)" % [quest_kills, quest_kills_needed]
	elif quest_stage == 2:
		q = "Q2: Cek Hutan Ashenfall"
	elif quest_stage == 3:
		q = "Q3: Kalahkan boss dungeon"
	else:
		q = "Quest selesai"
	var marker := _objective_marker_text()
	minimap_label.text = "Area:%s  Pos:%d,%d\n%s\n%s" % [mode.to_upper(), pos.x, pos.y, q, marker]
	_update_minimap_ui()
	if quest_panel.visible:
		_refresh_quest_log()

func _game_over() -> void:
	game_over = true
	Sfx.stop_music(true)
	status_label.text = "KALAH! Tekan R untuk coba lagi."
	Game.set_objective("Kamu tumbang di Ashenfall. Tips: upgrade gear di shop, pakai potion (H), dan selesaikan area untuk loot.")
	Sfx.play("enemy_die", -2.0)

func _on_hp_changed(hp: int, max_hp: int) -> void:
	hp_label.text = "HP: %d/%d" % [hp, max_hp]

func _on_coins_changed(coins: int) -> void:
	coins_label.text = "Koin: %d" % coins

func _on_objective(text: String) -> void:
	objective_label.text = text
