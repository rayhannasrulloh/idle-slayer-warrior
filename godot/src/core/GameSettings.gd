class_name GameSettings
extends RefCounted
## Device-local display preferences (not part of the save, never synced).
## Defaults keep the headless tests and the balance sim on the classic look:
## only LoadingScreen and GameHUD call load_from_disk(), so a player's choices never leak into them.

const SETTINGS_PATH: String = "user://settings.cfg"
const NOTATION_SUFFIX: String = "suffix"
const NOTATION_SCIENTIFIC: String = "scientific"

static var damage_numbers: bool = true
static var screen_shake: bool = true
static var notation: String = NOTATION_SUFFIX
static var reduce_motion: bool = false
static var language: String = Loc.ENGLISH


static func reset_defaults() -> void:
	damage_numbers = true
	screen_shake = true
	reduce_motion = false
	set_language(Loc.ENGLISH)
	set_notation(NOTATION_SUFFIX)


static func set_notation(value: String) -> void:
	notation = NOTATION_SCIENTIFIC if value == NOTATION_SCIENTIFIC else NOTATION_SUFFIX
	BigNumber.scientific_notation = (notation == NOTATION_SCIENTIFIC)


static func set_language(value: String) -> void:
	language = Loc.INDONESIAN if value == Loc.INDONESIAN else Loc.ENGLISH
	Loc.apply(language)


static func load_from_disk(path: String = SETTINGS_PATH) -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		reset_defaults()
		set_language(Loc.device_language())
		return
	damage_numbers = bool(cf.get_value("display", "damage_numbers", true))
	screen_shake = bool(cf.get_value("display", "screen_shake", true))
	reduce_motion = bool(cf.get_value("display", "reduce_motion", false))
	set_language(str(cf.get_value("display", "language", Loc.device_language())))
	set_notation(str(cf.get_value("display", "notation", NOTATION_SUFFIX)))


static func save_to_disk(path: String = SETTINGS_PATH) -> void:
	var cf := ConfigFile.new()
	cf.load(path)  # keep sections other builds may have written
	cf.set_value("display", "damage_numbers", damage_numbers)
	cf.set_value("display", "screen_shake", screen_shake)
	cf.set_value("display", "notation", notation)
	cf.set_value("display", "reduce_motion", reduce_motion)
	cf.set_value("display", "language", language)
	cf.save(path)
