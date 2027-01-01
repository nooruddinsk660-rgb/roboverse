class_name App
extends Control
## The router. It owns what outlives a single screen (the session, the save,
## sound and music) and shows exactly one page at a time.

const NO_SAVE: String = "none"
const FADE: float = 0.18

var save_path: String = ""
var session: GameSession = null
var sfx: SfxPlayer = null
var music: MusicDirector = null
var page_name: String = ""
var page: Control = null           # a Page, or the GameScreen when on the bench
var _settings: SettingsPanel = null
var _fade: ColorRect = null


func _ready() -> void:
	theme = GameTheme.build()
	get_tree().set_quit_on_go_back(false)
	session = GameSession.create_default()
	add_child(session)
	if save_path.is_empty() and DisplayServer.get_name() != "headless":
		save_path = SaveStore.DEFAULT_PATH
	if not save_path.is_empty() and save_path != NO_SAVE:
		session.attach_store(SaveStore.new(save_path))
	sfx = SfxPlayer.new()
	add_child(sfx)
	music = MusicDirector.new()
	add_child(music)
	if DisplayServer.get_name() != "headless":
		music.start_building.call_deferred()
	PipModel.paint = Progress.PAINTS[session.get_paint()]["colour"]
	_settings = SettingsPanel.new(session.get_text())
	_settings.show_start_over(false)
	_settings.toggled.connect(_toggle)
	add_child(_settings)
	_fade = ColorRect.new()
	_fade.color = Look.BACKDROP
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	add_child(_fade)
	_apply_sound()
	go("welcome")


func go(where: String, arg: int = 0) -> void:
	match where:
		"back":
			back()
			return
		"settings":
			_settings.open(_values())
			return
		"toggle_sound":
			_toggle("sound")
			return
		"start_over":
			session.reset_progress()
			PipModel.paint = Progress.PAINTS[0]["colour"]
			where = "home"
		"next":
			if session.get_mission_number() >= session.get_mission_ids().size():
				where = "finale"
			else:
				where = "brief"
				arg = session.get_mission_number()  # numbers start at 1
	_settings.close()
	if page != null:
		remove_child(page)
		page.queue_free()
	page_name = where
	page = _make(where, arg)
	if page.get_parent() == null:
		add_child(page)
	move_child(page, 0)
	if not session.get_setting("reduced_motion"):
		_fade.modulate.a = 1.0
		create_tween().tween_property(_fade, "modulate:a", 0.0, FADE)


func _make(where: String, arg: int) -> Control:
	if where == "bench" or where == "yard_play":
		var bench: GameScreen = load("res://scenes/game/game_screen.tscn").instantiate()
		bench.in_app = true
		bench.session = session
		bench.sfx = sfx
		bench.music = music
		bench.save_path = GameScreen.NO_SAVE  # the session is already attached
		if where == "yard_play":
			bench.yard_mission = FreeYard.from_dict(session.get_yard()).build()
			if bench.yard_mission == null:  # the saved yard cannot be won
				bench.free()
				page_name = "yard"
				return _make("yard", 0)
		else:
			bench.start_mission = session.get_mission_ids()[arg]
		bench.leave_requested.connect(func(to: String) -> void: go.call_deferred(to))
		add_child(bench)
		return bench
	var made: Page = null
	match where:
		"welcome": made = Pages.Welcome.new()
		"home": made = Pages.Home.new()
		"map": made = Pages.Map.new()
		"brief":
			made = Pages.Brief.new()
			(made as Pages.Brief).index = arg
		"garage": made = Pages.Garage.new()
		"journal": made = Pages.Journal.new()
		"finale": made = Pages.Finale.new()
		"yard": made = YardPage.new()
		"parent": made = Pages.Parent.new()
	made.go.connect(func(to: String, value: int) -> void: go.call_deferred(to, value))
	add_child(made)
	made.setup(session, sfx)
	return made


## The Android back button and every "Back". False means "leave the app".
func back() -> bool:
	if _settings.visible:
		_settings.close()
		return true
	if page is GameScreen:
		if not (page as GameScreen).close_overlay():
			go("yard" if page_name == "yard_play" else "map")
		return true
	if (page as Page).step_back():
		return true
	match page_name:
		"welcome", "home":
			return false
		"brief":
			go("map")
		_:
			go("home")
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and page != null:
		if not back():
			get_tree().quit()


func _values() -> Dictionary:
	return {"sound": session.get_setting("sound"), "reduced_motion": session.get_setting("reduced_motion"),
			"large_text": session.get_setting("large_text")}


func _toggle(key: String) -> void:
	session.set_setting(key, not session.get_setting(key))
	_apply_sound()
	_settings.refresh(_values())
	if key != "sound" and page is Page:
		go(page_name)  # rebuild so the words and motion change at once
		_settings.open(_values())


func _apply_sound() -> void:
	sfx.muted = not session.get_setting("sound")
	music.set_muted(sfx.muted)
