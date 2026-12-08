extends Control

@onready var best_label: Label = $Panel/Best
@onready var start_btn: Button = $Panel/Start
@onready var continue_btn: Button = $Panel/Continue
@onready var settings_btn: Button = $Panel/SettingsBtn
@onready var controls_btn: Button = $Panel/ControlsBtn
@onready var controls_panel: TextureRect = $ControlsPanel
@onready var quit_btn: Button = $Panel/Quit
@onready var banner: TextureRect = $Banner
@onready var menu_panel: TextureRect = $MenuPanel
@onready var art_town: TextureRect = $ArtTown
@onready var art_dungeon: TextureRect = $ArtDungeon
@onready var settings_panel: TextureRect = $SettingsPanel
@onready var mute_btn: Button = $SettingsPanel/SettingsBox/MuteBtn
@onready var fullscreen_btn: Button = $SettingsPanel/SettingsBox/FullscreenBtn
@onready var back_btn: Button = $SettingsPanel/SettingsBox/BackBtn

var parallax_t := 0.0

func _ready() -> void:
	start_btn.pressed.connect(_on_new_game)
	continue_btn.pressed.connect(_on_continue)
	settings_btn.pressed.connect(_on_settings)
	controls_btn.pressed.connect(_on_controls)
	quit_btn.pressed.connect(_on_quit)
	mute_btn.pressed.connect(_on_toggle_mute)
	fullscreen_btn.pressed.connect(_on_toggle_fullscreen)
	back_btn.pressed.connect(_on_back)
	for b in [continue_btn, start_btn, settings_btn, controls_btn, quit_btn, mute_btn, fullscreen_btn, back_btn]:
		b.mouse_entered.connect(func(): _hover_sfx())
		b.pressed.connect(func(): _click_sfx())
	continue_btn.grab_focus()
	_refresh_labels()
	_style_menu()
	_spawn_hero_art()
	_intro_anim()

func _process(delta: float) -> void:
	parallax_t += delta
	art_town.position.x = 380.0 + sin(parallax_t * 0.25) * 8.0
	art_town.position.y = 20.0 + cos(parallax_t * 0.18) * 4.0
	art_dungeon.position.x = 500.0 + sin(parallax_t * 0.2 + 1.0) * 10.0
	art_dungeon.position.y = 200.0 + cos(parallax_t * 0.22) * 5.0

func _refresh_labels() -> void:
	if Game.best_time > 0:
		best_label.text = "Best time: %.1f detik" % Game.best_time
	else:
		best_label.text = "Best time: -"
	continue_btn.disabled = not Game.has_save
	mute_btn.text = "Audio: " + ("OFF" if Game.muted else "ON")
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen_btn.text = "Fullscreen: " + ("ON" if fs else "OFF")

func _style_menu() -> void:
	for b in [continue_btn, start_btn, settings_btn, quit_btn, mute_btn, fullscreen_btn, back_btn]:
		b.add_theme_color_override("font_color", Color(0xff, 0x6b, 0x6b))  # Neobrutalism red
		b.add_theme_color_override("font_hover_color", Color(0xff, 0x8c, 0x8c))  # hover red
		b.add_theme_color_override("font_pressed_color", Color(0xe6, 0x5c, 0x5c))  # pressed darker red
		b.add_theme_color_override("bg_color", Color(0x1a, 0x1a, 0x1a))  # dark background
		b.add_theme_color_override("bg_hover_color", Color(0x2a, 0x2a, 0x2a))  # hover darker
		b.add_theme_color_override("bg_pressed_color", Color(0x3a, 0x3a, 0x3a))  # pressed even darker
		b.border_color_color = Color(0xff, 0x6b, 0x6b)  # red border
		b.border_size = 2
		b.corner_radius = 15
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT

func _spawn_hero_art() -> void:
	var hero := TextureRect.new()
	hero.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0096.png")
	hero.position = Vector2(560, 250)
	hero.size = Vector2(120, 120)
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.name = "HeroArt"
	add_child(hero)
	var boss := TextureRect.new()
	boss.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0120.png")
	boss.position = Vector2(660, 220)
	boss.size = Vector2(140, 140)
	boss.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boss.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss.modulate = Color(1,0.85,0.85,0.9)
	boss.name = "BossArt"
	add_child(boss)
	var sword := TextureRect.new()
	sword.texture = load("res://assets/kenney_tiny_dungeon/Tiles/tile_0103.png")
	sword.position = Vector2(520, 300)
	sword.size = Vector2(64, 64)
	sword.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sword.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(sword)
	var tw := create_tween().set_loops()
	tw.tween_property(hero, "position:y", 242.0, 1.2)
	tw.tween_property(hero, "position:y", 250.0, 1.2)
	var twb := create_tween().set_loops()
	twb.tween_property(boss, "position:y", 228.0, 1.4)
	twb.tween_property(boss, "position:y", 220.0, 1.4)

func _intro_anim() -> void:
	modulate = Color(1,1,1,0)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.5)
	var tw2 := create_tween().set_loops()
	tw2.tween_property(banner, "modulate:a", 0.92, 1.2)
	tw2.tween_property(banner, "modulate:a", 1.0, 1.2)

func _hover_sfx() -> void:
	if Engine.get_main_loop() == null:
		return
	if has_node("/root/Sfx"):
		var s = get_node("/root/Sfx")
		if s.has_method("play"):
			s.play("ui_hover", -10.0)

func _click_sfx() -> void:
	if has_node("/root/Sfx"):
		var s = get_node("/root/Sfx")
		if s.has_method("play"):
			s.play("ui_click", -8.0)

func _on_new_game() -> void:
	Game.continue_requested = false
	Game.reset_run()
	_go_play()

func _on_continue() -> void:
	Game.continue_requested = true
	_go_play()

func _on_settings() -> void:
	settings_panel.visible = not settings_panel.visible
	controls_panel.visible = false
	_refresh_labels()

func _on_controls() -> void:
	controls_panel.visible = not controls_panel.visible
	settings_panel.visible = false

func _on_toggle_mute() -> void:
	Game.toggle_mute()
	_refresh_labels()

func _on_toggle_fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh_labels()

func _on_back() -> void:
	settings_panel.visible = false
	controls_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (settings_panel.visible or controls_panel.visible):
		settings_panel.visible = false
		controls_panel.visible = false
		return
	if event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
		if not settings_panel.visible and not controls_panel.visible:
			_on_new_game()

func _go_play() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	await tw.finished
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _on_quit() -> void:
	get_tree().quit()
