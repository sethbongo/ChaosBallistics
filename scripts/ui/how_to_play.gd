extends Control
## How-to-play pages (HOW TO PLAY on the main menu).

const PAGES := [
	["AIMING", "robin", "throw", "PUT YOUR FINGER ANYWHERE ON THE BATTLEFIELD AND DRAG BACK LIKE A SLINGSHOT.\n\nFARTHER = MORE POWER (0-100%). DIRECTION = ANGLE (0-180).\n\nRELEASE TO FIRE. DRAG BACK TO THE START TO CANCEL."],
	["REMEMBER YOUR SHOT", "circe", "idle", "THE GAME DOES NOT SHOW YOUR LAST ANGLE OR POWER. YOU MUST REMEMBER IT.\n\nWATCH WHERE EACH SHOT LANDS, THEN ADJUST: A LITTLE MORE POWER, A DEGREE OR TWO HIGHER..."],
	["WIND + STAGES", "zeus", "special", "THE WIND GAUGE SHOWS DIRECTION AND STRENGTH 0-10. IT CHANGES EVERY TURN.\n\nEVERY STAGE BENDS THE PHYSICS: LOW GRAVITY ON THE MOON, WATER DRAG, CURRENTS, HEAT COLUMNS, RICOCHET WALLS..."],
	["HEADSHOTS + KNOCKBACK", "hercules", "headshot", "FIGHTERS HAVE HEAD, BODY AND LEG HITBOXES. A DIRECT HEAD HIT DEALS DOUBLE DAMAGE.\n\nEXPLOSIONS KNOCK FIGHTERS BACK. AFTER A BIG HIT YOUR TARGET HAS MOVED - RECALCULATE!"],
	["WEAPONS + SPECIALS", "loki", "special", "PICK A WEAPON AT THE BOTTOM. YOUR SIGNATURE WEAPON HAS A SPECIAL: TAP THE SCREEN WHILE IT FLIES.\n\nSPECIALS RECHARGE EVERY OTHER TURN. HOLD < > TO WALK BEFORE YOU SHOOT."],
	["FINISH THEM!", "ashen_spartan", "victory", "AT 0 HP THE WINNER GETS ONE FREE SHOT.\n\nHEADSHOT = FATALITY. DIRECT HIT = BRUTALITY. BOUNCE OR SPECIAL = STYLE SHOT. BONUS COINS!"],
	["MODES", "max_alloy", "idle", "CAMPAIGN: 10 STAGES, EACH UNLOCKS THE NEXT.\nQUICK MATCH: YOU VS CPU.\nLOCAL VS: PASS THE PHONE.\nONLINE VS: TWO PHONES ON THE SAME WI-FI OR HOTSPOT."],
]

var _page := 0
var _title: Label
var _text: Label
var _sprite: CharacterPortrait
var _count: Label


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "sun")
	root.add_child(UITheme.header("HOW TO PLAY", go_back))
	var p := UITheme.panel("steel")
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(p)
	var h := UITheme.hbox(10)
	p.add_child(h)
	_sprite = CharacterPortrait.new()
	_sprite.mode = "sprite"
	_sprite.px_scale = 3
	_sprite.custom_minimum_size = Vector2(150, 190)
	h.add_child(_sprite)
	var v := UITheme.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UITheme.label("", 16, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(_title)
	_text = UITheme.body("", 8, UITheme.TEXT)
	_text.custom_minimum_size = Vector2(400, 0)
	v.add_child(_text)
	h.add_child(v)
	var nav := UITheme.hbox(8)
	var prev := UITheme.button("< PREV", "blue", Vector2(110, 28))
	prev.pressed.connect(func() -> void: _show(_page - 1))
	_count = UITheme.label("", 8, UITheme.TEXT)
	_count.custom_minimum_size = Vector2(60, 0)
	var nxt := UITheme.button("NEXT >", "red", Vector2(110, 28))
	nxt.pressed.connect(func() -> void: _show(_page + 1))
	nav.add_child(prev)
	nav.add_child(_count)
	nav.add_child(nxt)
	root.add_child(nav)
	_show(0)


func _show(i: int) -> void:
	_page = (i + PAGES.size()) % PAGES.size()
	var pg: Array = PAGES[_page]
	_title.text = pg[0]
	_sprite.char_id = pg[1]
	_sprite.anim = pg[2]
	_text.text = pg[3]
	_count.text = "%d/%d" % [_page + 1, PAGES.size()]


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
