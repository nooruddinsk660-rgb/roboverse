class_name Pages
extends RefCounted
## The app's screens. Each only reads the session and asks the router to move.


class Welcome extends Page:
	var portrait: PipPortrait = null
	var _waking: bool = false

	func build() -> void:
		var box: VBoxContainer = _column(6)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		_words(box, _t("ui.app_title"), 72, GameTheme.WARN)
		_words(box, _t("ui.app_sub"), 30)
		portrait = PipPortrait.new(Progress.PAINTS[session.get_paint()]["colour"], 320)
		portrait.awake = 1.0 if _calm() else 0.0
		portrait.reduced_motion = _calm()
		box.add_child(portrait)
		var button: Button = _button(box, "wake", _t("ui.wake"), _wake, GameTheme.GOOD, 84)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size.x = 420

	func _wake() -> void:
		if _calm():
			go.emit("home", 0)
			return
		if _waking:
			go.emit("home", 0)  # a second tap never has to wait
			return
		_waking = true
		sfx.play("pickup")
		var tween: Tween = create_tween()
		tween.tween_property(portrait, "awake", 1.0, 0.5)
		tween.tween_interval(0.35)
		tween.tween_callback(func() -> void: go.emit("home", 0))


class Home extends Page:
	func build() -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 40)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_column().add_child(row)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var left := VBoxContainer.new()
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(left)
		var brain := PipBrain.new()
		var pip := Button.new()  # tap Pip and it answers
		pip.custom_minimum_size = Vector2(400, 400)
		pip.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "focus"]:
			pip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		left.add_child(pip)
		buttons["pip"] = pip
		var portrait := PipPortrait.new(Progress.PAINTS[session.get_paint()]["colour"], 400)
		portrait.reduced_motion = _calm()
		portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
		pip.add_child(portrait)
		var spoken: Label = _words(left, " ", 28)
		pip.pressed.connect(func() -> void:
			var what: Dictionary = brain.say("tap")
			sfx.play(what["sound"])
			portrait.react(what["mood"])
			spoken.text = _t(what["key"]))
		_words(left, _t("ui.stars_total", {"used": Progress.total_stars(session),
				"total": session.get_mission_ids().size() * 3}), 30, GameTheme.WARN)
		var menu := VBoxContainer.new()
		menu.alignment = BoxContainer.ALIGNMENT_CENTER
		menu.add_theme_constant_override("separation", 14)
		menu.custom_minimum_size = Vector2(440, 0)
		row.add_child(menu)
		var next: int = Progress.next_to_play(session)
		_button(menu, "play", _t("ui.play"), func() -> void:
			if next < 0:
				go.emit("map", 0)
			else:
				go.emit("brief", next), GameTheme.GOOD, 110).add_theme_font_size_override("font_size", 44)
		var places := HBoxContainer.new()
		menu.add_child(places)
		_button(places, "map", _t("ui.map"), func() -> void: go.emit("map", 0)).size_flags_horizontal = SIZE_EXPAND_FILL
		_button(places, "yard", _t("ui.free_yard"), func() -> void: go.emit("yard", 0)).size_flags_horizontal = SIZE_EXPAND_FILL
		var pair := HBoxContainer.new()
		menu.add_child(pair)
		for id: String in ["garage", "journal"]:
			_button(pair, id, _t("ui." + id), func() -> void: go.emit(id, 0)).size_flags_horizontal = SIZE_EXPAND_FILL
		var small := HBoxContainer.new()
		menu.add_child(small)
		_button(small, "settings", _t("ui.settings"), func() -> void: go.emit("settings", 0)).size_flags_horizontal = SIZE_EXPAND_FILL
		_button(small, "parent", _t("ui.grownups_short"), func() -> void: go.emit("parent", 0)).size_flags_horizontal = SIZE_EXPAND_FILL


class Map extends Page:
	const PER_YARD: int = 5
	var view: MapView = null
	var yard: int = 0
	var _title: Label = null
	var _box: VBoxContainer = null

	func build() -> void:
		yard = maxi(Progress.next_to_play(session), 0) / PER_YARD
		_box = _column()
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 10)
		_box.add_child(bar)
		_button(bar, "back", _t("ui.back"), func() -> void: go.emit("back", 0), GameTheme.BUTTON, 62)
		_title = _words(bar, "", 34, GameTheme.WARN)
		_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(bar, "previous_yard", "<", func() -> void: _turn(-1), GameTheme.BUTTON, 62)
		_button(bar, "next_yard", ">", func() -> void: _turn(1), GameTheme.BUTTON, 62)
		for id: String in ["previous_yard", "next_yard"]:
			buttons[id].custom_minimum_size.x = 84
		_words(_box, _t("ui.map_help"), 24, GameTheme.INK_DIM)
		_show_yard()

	func _yards() -> int:
		return ceili(session.get_mission_ids().size() / float(PER_YARD))

	func _turn(step: int) -> void:
		yard = clampi(yard + step, 0, _yards() - 1)
		_show_yard()

	func _show_yard() -> void:
		if view != null:
			_box.remove_child(view)
			view.queue_free()
		view = MapView.new(session, _calm(), yard * PER_YARD)
		view.pad_pressed.connect(func(index: int) -> void:
			sfx.play("tap")
			go.emit("brief", index))
		_box.add_child(view)
		_box.move_child(view, 1)
		_title.text = _t("ui.yard_%d" % (yard + 1))
		buttons["previous_yard"].disabled = yard == 0
		buttons["next_yard"].disabled = yard == _yards() - 1


class Brief extends Page:
	var index: int = 0

	func build() -> void:
		var id: String = session.get_mission_ids()[index]
		var mission: MissionDefinition = session.get_campaign().get_mission(id)
		var box: VBoxContainer = _column()
		_header(box, "%d. %s" % [index + 1, _t("mission.%s.name" % id)])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(row)
		var left := VBoxContainer.new()
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(left)
		var portrait := PipPortrait.new(Progress.PAINTS[session.get_paint()]["colour"], 340)
		portrait.reduced_motion = _calm()
		left.add_child(portrait)
		var start: Button = _button(left, "start", _t("ui.start"), func() -> void: go.emit("bench", index), GameTheme.GOOD, 100)
		start.add_theme_font_size_override("font_size", 40)
		var card: VBoxContainer = _panel(row)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		_words(card, _t("mission.%s.story_1" % id), 28)
		_words(card, _t("mission.%s.story_2" % id), 28)
		_words(card, _t("mission.%s.task" % id), 32, GameTheme.WARN)
		var mask: int = session.get_best_mask(id)
		var lines: Array = StarSummary.lines(MissionScore.new(), mission, session.get_text())
		for i: int in lines.size():
			var goal := HBoxContainer.new()
			goal.alignment = BoxContainer.ALIGNMENT_CENTER
			goal.add_child(StarIcon.new(30.0, mask & (1 << i) != 0))
			var label: Label = _words(goal, lines[i]["text"], 24)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			card.add_child(goal)


class Garage extends Page:
	var portrait: PipPortrait = null

	func build() -> void:
		var box: VBoxContainer = _column()
		_header(box, _t("ui.garage"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(row)
		portrait = PipPortrait.new(Progress.PAINTS[session.get_paint()]["colour"], 420)
		portrait.reduced_motion = _calm()
		row.add_child(portrait)
		var card: VBoxContainer = _panel(row)
		card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		_words(card, _t("ui.choose_paint"), 30)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		card.add_child(grid)
		for i: int in Progress.PAINTS.size():
			var open: bool = Progress.paint_unlocked(session, i)
			var words: String = _t("ui.paint_%d" % i) if open else _t("ui.paint_locked", {"min": Progress.PAINTS[i]["stars"]})
			var button: Button = _button(grid, "paint%d" % i, words, _choose.bind(i),
					Progress.PAINTS[i]["colour"] if open else Color("39414f"), 90)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.disabled = not open
			button.add_theme_color_override("font_disabled_color", GameTheme.INK_DIM)  # readable while locked
		_mark()

	func _choose(index: int) -> void:
		if not session.set_paint(index):
			return
		sfx.play("star")
		portrait.colour = Progress.PAINTS[index]["colour"]
		_mark()

	## The chosen paint is marked with words, not only colour.
	func _mark() -> void:
		for i: int in Progress.PAINTS.size():
			if Progress.paint_unlocked(session, i):
				buttons["paint%d" % i].text = ("> %s <" if i == session.get_paint() else "%s") % _t("ui.paint_%d" % i)


class Journal extends Page:
	var cards: Array[String] = []  # what each card shows, one card per idea

	func build() -> void:
		var box: VBoxContainer = _column()
		_header(box, _t("ui.journal_title"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(row)
		var ids: Array = session.get_mission_ids()
		var ideas: Dictionary = {}  # concept -> {"first": mission index, "done": bool}
		for i: int in ids.size():
			var concept: String = session.get_campaign().get_mission_meta(ids[i]).concept
			if not ideas.has(concept):
				ideas[concept] = {"first": i, "done": false}
			if Progress.completed(session, i):
				ideas[concept]["done"] = true
		var number: int = 0
		for concept: String in ideas:
			number += 1
			var first: int = ideas[concept]["first"]
			var known: bool = ideas[concept]["done"]
			var card: VBoxContainer = _panel(row)
			card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.alignment = BoxContainer.ALIGNMENT_CENTER
			_words(card, str(number), 40, GameTheme.WARN)
			_words(card, _t("mission.%s.concept" % ids[first]) if known else "?", 28)
			var body: String = _t("mission.%s.reflection" % ids[first]) if known else _t("ui.card_locked", {"min": first + 1})
			_words(card, body, 22, GameTheme.INK_DIM).custom_minimum_size.x = 180
			cards.append(body)


class Parent extends Page:
	var gate: ParentGate = null
	var _menu: VBoxContainer = null
	var _reading: VBoxContainer = null
	var _text_body: Label = null
	var _confirm: VBoxContainer = null

	func build() -> void:
		var box: VBoxContainer = _column()
		_header(box, _t("ui.grownups_short"))
		var centre := CenterContainer.new()
		centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(centre)
		var card: VBoxContainer = _panel(centre)
		card.custom_minimum_size = Vector2(640, 0)

		gate = ParentGate.new(session.get_text())
		card.add_child(gate)
		buttons.merge(gate.buttons)
		gate.buttons["back"].visible = false  # the header already has Back
		gate.passed.connect(func() -> void: _show(_menu))
		gate.closed.connect(func() -> void: go.emit("back", 0))

		_menu = _sub(card)
		_button(_menu, "sound", "", func() -> void:
			go.emit("toggle_sound", 0)
			_refresh_sound(), GameTheme.BUTTON, 66)
		for id: String in ["privacy", "support", "licences"]:
			_button(_menu, id, _t("ui." + id), _read.bind(id), GameTheme.BUTTON, 66)
		_button(_menu, "start_over", _t("ui.start_over"), func() -> void: _show(_confirm), GameTheme.BUTTON, 66)

		_reading = _sub(card)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(600, 340)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_reading.add_child(scroll)
		_text_body = _words(scroll, "", 21)
		_text_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(_reading, "close_text", _t("ui.close"), func() -> void: _show(_menu), GameTheme.BUTTON, 62)

		_confirm = _sub(card)
		_words(_confirm, _t("ui.erase_question"), 28)
		_button(_confirm, "keep", _t("ui.keep"), func() -> void: _show(_menu))
		_button(_confirm, "erase", _t("ui.erase"), func() -> void: go.emit("start_over", 0), GameTheme.BAD)

		_refresh_sound()
		gate.start()
		_show(gate)

	func _sub(parent: Control) -> VBoxContainer:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		parent.add_child(page)
		return page

	func _show(which: Control) -> void:
		for other: Control in [gate, _menu, _reading, _confirm]:
			other.visible = other == which

	func _refresh_sound() -> void:
		buttons["sound"].text = _t("ui.sound_on" if session.get_setting("sound") else "ui.sound_off")

	func _read(what: String) -> void:
		_text_body.text = licences() if what == "licences" else _t("parent.%s_text" % what)
		_show(_reading)

	func step_back() -> bool:
		if _reading.visible or _confirm.visible:
			_show(_menu)
			return true
		return false

	## The licences of what ships in the app, read from the engine and the font.
	static func licences() -> String:
		var parts: PackedStringArray = ["Godot Engine\n\n" + Engine.get_license_text()]
		parts.append("Fredoka font\n\n" + FileAccess.get_file_as_string("res://assets/fonts/FREDOKA_LICENSE.txt"))
		var third: PackedStringArray = []
		for part: Dictionary in Engine.get_copyright_info():
			var names: PackedStringArray = []
			for piece: Dictionary in part["parts"]:
				if not names.has(piece["license"]):
					names.append(piece["license"])
			third.append("%s (%s)" % [part["name"], ", ".join(names)])
		parts.append("Parts inside the engine\n\n" + "\n".join(third))
		for name: String in Engine.get_license_info():
			parts.append("%s\n\n%s" % [name, Engine.get_license_info()[name]])
		return "\n\n----\n\n".join(parts)


## The end of World 1: the delivery is done and the child is an engineer.
class Finale extends Page:
	var portrait: PipPortrait = null

	func build() -> void:
		var box: VBoxContainer = _column(8)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		_words(box, _t("ui.finale_title"), 56, GameTheme.WARN)
		portrait = PipPortrait.new(Progress.PAINTS[session.get_paint()]["colour"], 260)
		portrait.reduced_motion = _calm()
		portrait.react("proud")
		box.add_child(portrait)
		_words(box, _t("pip.done_%d" % session.get_mission_ids().size()), 32)
		var learned := HBoxContainer.new()
		learned.alignment = BoxContainer.ALIGNMENT_CENTER
		learned.add_theme_constant_override("separation", 10)
		box.add_child(learned)
		var seen: PackedStringArray = []
		for id: String in session.get_mission_ids():
			var concept: String = session.get_campaign().get_mission_meta(id).concept
			if seen.has(concept):
				continue
			seen.append(concept)
			var badge: VBoxContainer = _panel(learned)
			badge.get_parent().custom_minimum_size = Vector2(220, 0)
			badge.add_child(StarIcon.new(34.0, true))
			_words(badge, _t("mission.%s.concept" % id), 22)
		_words(box, _t("ui.finale_line"), 28)
		var home: Button = _button(box, "home", _t("ui.home"), func() -> void: go.emit("home", 0), GameTheme.GOOD, 80)
		home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		home.custom_minimum_size.x = 360
		var confetti := ScreenConfetti.new()
		confetti.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(confetti)
		if not _calm():
			sfx.play("success")
			confetti.burst.call_deferred(Rect2(Vector2.ZERO, Vector2(1280, 720)))
