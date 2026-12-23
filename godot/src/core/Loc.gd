class_name Loc
extends RefCounted
## Translation of composed text. English source strings are the keys and
## `res://locale/id.po` holds the Indonesian text.
##
## Labels and buttons translate a fixed text on their own (Godot auto-translate).
## A text with values in it does not match a key any more, so translate the
## pattern first: `Loc.t("Reach Stage %d") % stage`.

const ENGLISH: String = "en"
const INDONESIAN: String = "id"


static func t(text: String) -> String:
	return "" if text.is_empty() else str(TranslationServer.translate(text))


## The device language when the game has it, English otherwise.
static func device_language() -> String:
	return INDONESIAN if OS.get_locale_language() in ["id", "in"] else ENGLISH


static func apply(language: String) -> void:
	TranslationServer.set_locale(INDONESIAN if language == INDONESIAN else ENGLISH)
