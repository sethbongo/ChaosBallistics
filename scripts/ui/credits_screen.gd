extends Control
## In-game credits: every asset, its author and license (see docs/CREDITS.md).

const TEXT := """[center][color=#f2b632]CHAOS BALLISTICS[/color]
ITSD 85 - SPECIAL TOPICS IN SOFTWARE DEVELOPMENT

[color=#4ad8f0]ENGINE[/color]
GODOT ENGINE 4.7 - MIT LICENSE

[color=#4ad8f0]PIXEL ART[/color]
ALL FIGHTERS, STAGES, PROJECTILES, EFFECTS AND UI
ARE ORIGINAL PIXEL ART MADE FOR THIS PROJECT WITH
OUR OWN TOOL (TOOLS/PIXEL_ART). NO THIRD-PARTY ART.
MYTHOLOGICAL FIGHTERS ARE TAKES ON PUBLIC-DOMAIN
LEGENDS. OTHER FIGHTERS ARE ORIGINAL ARCHETYPES,
NOT OFFICIAL VERSIONS OF ANY COPYRIGHTED CHARACTER.
THE VICTORIAN PHANTOM AND THE DARK PRISON BUTCHER
ARE COMPLETELY FICTIONAL.

[color=#4ad8f0]MUSIC + SOUND[/color]
ORIGINAL, SYNTHESIZED FOR THIS PROJECT
(TOOLS/GEN_AUDIO.PY). RELEASED AS CC0.

[color=#4ad8f0]FONTS[/color]
PRESS START 2P - CODEMAN38 - SIL OFL 1.1
SILKSCREEN - JASON KOTTKE - SIL OFL 1.1

[color=#4ad8f0]NETWORKING[/color]
GODOT HIGH-LEVEL MULTIPLAYER + ENET (MIT)

[color=#4ad8f0]TOOLS[/color]
GODOT 4.7, OPENJDK 17, ANDROID SDK,
PYTHON 3 + NUMPY/SCIPY/PILLOW, GIT, VS CODE

NO REAL-MONEY PURCHASES. NO ADS. NO TRACKING.
THANKS TO EVERY PLAYTESTER![/center]"""


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "atlantis")
	root.add_child(UITheme.header("CREDITS", go_back))
	var p := UITheme.panel("steel")
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = TEXT
	rt.scroll_active = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(rt)
	root.add_child(p)


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
