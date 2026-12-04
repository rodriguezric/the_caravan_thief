class_name Build
## What this build is and runs on (godot-jrpg-style: platform text rule 4).
## Every platform or build check that decides what the game says or does goes
## through here, never OS.has_feature() directly, so there is one place to
## change. The Caravan Thief has one edition and no storefront builds, so
## there is no demo or store here yet; add them the Protektor way (custom
## feature tags on the export presets) if that changes.
##
## Developer switches (the CT_* environment variables the autotests use,
## ./run_scene and ./faces arguments) are read only through dev_env() and
## dev_args(), so a release export ignores them all. CT_WEB=1 makes a debug
## run answer as a web build, for checking the web-only text.
##
## Saves: Godot names the user:// folder after application/config/name, so
## the name is never changed per build; the window title is set in code
## (window_title()).

const TITLE := "The Caravan Thief"


static func is_web() -> bool:
	return OS.has_feature("web") or dev_env("CT_WEB") not in ["", "0"]


static func is_mobile() -> bool:
	## A phone or tablet: the native app or a browser on one.
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func is_native_mobile() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


static func saves_note() -> String:
	## Where saves live, when the player needs telling: a browser keeps them
	## for this site only, and clearing site data deletes them.
	return "Saves are kept in this browser only." if is_web() else ""


static func window_title() -> String:
	return TITLE


static func apply_window_title() -> void:
	if not OS.has_feature("web") and not is_native_mobile():
		(Engine.get_main_loop() as SceneTree).root.title = window_title()


static func describe() -> String:
	## For logs, e.g. "web", "android", "desktop".
	if is_web():
		return "web"
	if is_native_mobile():
		return "android" if OS.has_feature("android") else "ios"
	return "desktop"


# ------------------------------------------------------------- dev hooks ---

static func dev_env(name: String) -> String:
	## The CT_* variable's value in debug builds, "" in release builds.
	if not OS.is_debug_build():
		return ""
	return OS.get_environment(name).strip_edges()


static func dev_args() -> PackedStringArray:
	## Command-line user args (after --) in debug builds, none in release.
	return OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
