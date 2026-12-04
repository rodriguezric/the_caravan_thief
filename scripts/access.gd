class_name Access
## Accessibility settings (Settings > Accessibility; godot-jrpg-style options
## rule 7), read by the code they change, never as Game.settings keys. All
## live in Game.settings and take effect at once.
##
##   reduced_motion  no slides, bobs, punches or pops (kept from before)
##   shake           Off / Low / Full screen shake
##   flashes         Full / Reduced: screen flashes at about a third, no
##                   jittering stealth meter
##   run_toggle      Run is held (default) or toggled with one press
##                   (keyboard and pad; touch keeps push-far-to-run)
##   auto_advance    dialog pages move on by themselves after a reading pause
##                   (choices still wait for you)
##   colour_assist   danger cues (the stealth meter, a mark's eye, slips and
##                   twitches) go bright orange against calm blue instead of
##                   red against yellow, so they don't depend on seeing red
##   assist          half the damage your crew takes, minigames at 80% pace.
##                   Story, choice and ending achievements still unlock; the
##                   ones that measure doing it unaided (SKILLED) don't.
## Text speed and battle speed stay where they were (Game.text_cps,
## Game.battle_speed).

const SHAKES := ["Off", "Low", "Full"]
const FLASHES := ["Full", "Reduced"]
const DEFAULTS := {"reduced_motion": false, "shake": 2, "flashes": 0, "run_toggle": false, "auto_advance": false,
	"colour_assist": false, "assist": false}
## Achievements that measure skill, locked while assist is on.
const SKILLED := ["untouchable", "ghost", "lock_perfect", "pick_perfect", "loot_full"]
## Colour assist's pair: orange for danger, blue for calm.
const ASSIST_DANGER := Color("ff9a1f")
const ASSIST_CALM := Color("7fb4ff")


static func clean_settings(s: Dictionary) -> void:
	for k in DEFAULTS:
		if not s.has(k):
			s[k] = DEFAULTS[k]
	# older files saved screen shake as on/off
	s.shake = (2 if s.shake else 0) if s.shake is bool else clampi(int(s.shake), 0, SHAKES.size() - 1)
	s.flashes = clampi(int(s.flashes), 0, FLASHES.size() - 1)
	for k in ["reduced_motion", "run_toggle", "auto_advance", "colour_assist", "assist"]:
		s[k] = bool(s[k])


static func _s(k: String):
	return Game.settings.get(k, DEFAULTS[k])


static func reduced_motion() -> bool:
	return bool(_s("reduced_motion"))


static func shake_k() -> float:
	## Multiplies every screen shake: 0, 0.4 or 1 (0 with reduced motion).
	return 0.0 if reduced_motion() else [0.0, 0.4, 1.0][int(_s("shake"))]


static func flash_k() -> float:
	## Multiplies the opacity of full-screen flashes.
	return 1.0 if int(_s("flashes")) == 0 else 0.35


static func jitter() -> bool:
	## Jittering meters and blinking warnings.
	return int(_s("flashes")) == 0 and not reduced_motion()


## Toggle run: whether you're running right now. Kept here, not on the
## World, so it survives map changes; reset when the option changes.
static var running_on := false
static var _run_frame := -1


static func run_toggle() -> bool:
	return bool(_s("run_toggle"))


static func running() -> bool:
	## Is Run on this frame? Held, or toggled by a press. Touch players push
	## the stick far, which holds Run, so touch always reads it held.
	if not run_toggle() or Game.touch_active:
		return Input.is_action_pressed("run")
	var f := Engine.get_process_frames()
	if f != _run_frame:
		_run_frame = f
		if Input.is_action_just_pressed("run"):
			running_on = not running_on
	return running_on


static func auto_advance() -> bool:
	return bool(_s("auto_advance"))


static func reading_pause(text: String) -> float:
	## How long an auto-advanced page stays up after it has finished typing.
	return clampf(1.2 + text.length() * 0.045, 1.6, 6.0)


static func colour_assist() -> bool:
	return bool(_s("colour_assist"))


static func danger(normal: Color = Pal.BLOOD) -> Color:
	return ASSIST_DANGER if colour_assist() else normal


static func calm(normal: Color) -> Color:
	return ASSIST_CALM if colour_assist() else normal


static func assist() -> bool:
	return bool(_s("assist"))


static func damage_k() -> float:
	## Damage your crew takes.
	return 0.5 if assist() else 1.0


static func pace_k() -> float:
	## Minigame time runs at this rate.
	return 0.8 if assist() else 1.0


static func blocks_achievement(id: String) -> bool:
	return assist() and id in SKILLED
