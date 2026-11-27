extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.
## A children's game: settings sit behind the grown-ups gate, there are no
## links, ads or purchases, and every sound can be switched off at once.

const HOW_TO_PLAY := "For grown-ups: Burger Bots is a calm cooking game for young children.\n\nA robot shows a picture of the burger it wants. Your child drags ingredients from the tray onto the bun, from the bottom up, then swipes the burger up to the robot (or taps Serve). Undo takes the last ingredient off.\n\nA wrong burger is never a failure: the robot says exactly what is wrong (\"Just one Cheese, please!\") and the burger stays on the plate to fix. After two tries, a Fix it button helps. Right first time earns two stars, fixed earns one; stars open new kitchens, ingredients and robots.\n\nJunior mode has no timer. Challenge mode adds a gentle battery that runs down; when it's empty the robot still waits, and the burger earns one star.\n\nThe game works offline, shows no ads, has no purchases, no chat, no links and collects nothing. Settings are behind this grown-ups question."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/LilitaOne-Regular.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), display, 22.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	Save.settings_changed.connect(_on_setting)
	apply_mute()
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"kitchens": load("res://scenes/kitchens.tscn"),
			"counter": load("res://scenes/counter.tscn"),
			"book": load("res://scenes/book.tscn"),
		},
		"first": "home",
		"bg": Pal.CREAM,
		"gate_settings": true,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"extra_toggles": [{"label": "All sound off", "key": "mute_all", "icon": "sound_on"}],
		"version": "Burger Bots %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Burger Bots\nGame design, recipes, code, art and sound are original to this project.\n\nFonts: Nunito and Lilita One, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("For grown-ups", HOW_TO_PLAY))


## The pause menu: nothing is lost by leaving - the shift waits on the home screen.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 360.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Start this burger again", "secondary", func() -> void:
		var sure: bool = await App.confirm("Start again?", "The plate is cleared for this order. Stars you've earned stay.", "Start again", "Keep going")
		if sure and App.current != null and App.current.has_method("restart"):
			m.close("restart")
			App.resume()
			App.current.call("restart"), "retry")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Home", "ghost", func() -> void:
		m.close("home")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("home"), "home")
	return m


func _on_setting(key: String) -> void:
	if key == "mute_all":
		apply_mute()


## "All sound off" silences everything at once: music, sounds, every bus.
static func apply_mute() -> void:
	AudioServer.set_bus_mute(0, bool(Save.setting("mute_all", false)))
