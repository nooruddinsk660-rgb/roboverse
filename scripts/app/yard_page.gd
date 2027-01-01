class_name YardPage
extends Page
## The Free Yard builder: pick a tool, tap squares, press Play.

const TOOLS: Array[String] = ["crate", "pip", "flag", "bolt"]

var yard: FreeYard = null
var view: TopView = null
var tool: String = "crate"
var status: Label = null


func build() -> void:
	yard = FreeYard.from_dict(session.get_yard())
	var box: VBoxContainer = _column()
	_header(box, _t("ui.free_yard"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	view = TopView.new()
	view.picking = true
	view.any_square = true
	view.paint = Progress.PAINTS[session.get_paint()]["colour"]
	view.square_picked.connect(_place)
	row.add_child(view)
	var side: VBoxContainer = _panel(row)
	side.custom_minimum_size = Vector2(360, 0)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	side.add_child(grid)
	for name: String in TOOLS:
		_button(grid, name, "", func() -> void:
			tool = name
			_mark(), GameTheme.BUTTON, 72).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status = _words(side, "", 24, GameTheme.WARN)
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_button(side, "clear", _t("ui.yard_clear"), _clear, GameTheme.BUTTON, 66)
	_button(side, "play", _t("ui.play"), _play, GameTheme.GOOD, 90)
	_mark()
	_redraw()


## The chosen tool is marked with words, not only colour.
func _mark() -> void:
	for name: String in TOOLS:
		var words: String = _t("ui.tool_%s" % name)
		buttons[name].text = "> %s <" % words if name == tool else words
	status.text = _t("ui.help_%s" % tool)


func _place(square: Vector2i) -> void:
	if not yard.paint(square, tool):
		return
	sfx.play("drop")
	session.set_yard(yard.to_dict())
	status.text = _t("ui.help_%s" % tool)
	_redraw()


func _clear() -> void:
	yard = FreeYard.new()
	session.set_yard(yard.to_dict())
	_redraw()


func _redraw() -> void:
	view.start_angle = Heading.angle(yard.heading)
	view.show_world(WorldGrid.parse(Array(yard.rows())).grid, null)


func _play() -> void:
	if yard.build() == null:
		status.text = _t("ui.yard_blocked")
		sfx.play("nope")
		return
	go.emit("yard_play", 0)
