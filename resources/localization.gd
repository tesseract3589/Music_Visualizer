extends RefCounted

const Labels = preload("res://resources/label_text.gd")
const Messages = preload("res://resources/message_text.gd")
const Tooltips = preload("res://resources/tooltip_text.gd")
const Formats = preload("res://resources/format_text.gd")
const DEFAULT := "ko"
const PACKS := {
	"ko": {
		"labels": preload("res://resources/labels.tres"),
		"messages": preload("res://resources/messages.tres"),
		"tooltips": preload("res://resources/tooltips.tres"),
		"formats": preload("res://resources/formats.tres"),
	},
	"en": {
		"labels": preload("res://resources/en/labels.tres"),
		"messages": preload("res://resources/en/messages.tres"),
		"tooltips": preload("res://resources/en/tooltips.tres"),
		"formats": preload("res://resources/en/formats.tres"),
	},
}

# One language for the whole application. Never overwrite a cached resource
# with another language's strings, including when switching back to Korean.
static var locale := DEFAULT
static var labels: Labels:
	get: return PACKS[locale].labels
static var messages: Messages:
	get: return PACKS[locale].messages
static var tooltips: Tooltips:
	get: return PACKS[locale].tooltips
static var formats: Formats:
	get: return PACKS[locale].formats


static func select(code: String) -> void:
	locale = code if code in PACKS else DEFAULT
	TranslationServer.set_locale(locale)
