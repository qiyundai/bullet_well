class_name Languages

const NAMES := {
	"": "Automatic",
	"en": "English",
	"es": "Español",
	"fr": "Français",
	"de": "Deutsch",
	"it": "Italiano",
	"pt_BR": "Português (Brasil)",
	"ru": "Русский",
	"pl": "Polski",
	"tr": "Türkçe",
	"ja": "日本語",
	"ko": "한국어",
	"zh_CN": "简体中文",
	"zh_TW": "繁體中文",
	"id": "Bahasa Indonesia",
	"ar": "العربية",
	"hi": "हिन्दी",
	"th": "ไทย",
	"vi": "Tiếng Việt",
}
const LATIN := preload("res://assets/fonts/noto/NotoSans.ttf")
const SCRIPT_FONTS := {
	"zh_CN": preload("res://assets/fonts/noto/NotoSansSC.ttf"),
	"zh_TW": preload("res://assets/fonts/noto/NotoSansTC.ttf"),
	"ja": preload("res://assets/fonts/noto/NotoSansJP.ttf"),
	"ko": preload("res://assets/fonts/noto/NotoSansKR.ttf"),
	"ar": preload("res://assets/fonts/noto/NotoSansArabic.ttf"),
	"hi": preload("res://assets/fonts/noto/NotoSansDevanagari.ttf"),
	"th": preload("res://assets/fonts/noto/NotoSansThai.ttf"),
}

static var current := "en"
static var _system_locale := TranslationServer.get_locale()
static var _fonts := {}


static func resolve(locale: String) -> String:
	var tag := locale.replace("-", "_").to_lower().split("_")
	match tag[0]:
		"zh":
			return "zh_TW" if "hant" in tag or "tw" in tag or "hk" in tag or "mo" in tag else "zh_CN"
		"pt": return "pt_BR"
		"in": return "id"
		_: return tag[0] if tag[0] != "" and tag[0] in NAMES else "en"


static func apply(choice: String) -> void:
	current = resolve(_system_locale if choice == "" else choice)
	TranslationServer.set_locale(current)


static func text(message: String) -> String:
	return TranslationServer.translate(message)


static func font(locale: String) -> Font:
	if not SCRIPT_FONTS.has(locale):
		return LATIN
	if not _fonts.has(locale):
		var family := FontVariation.new()
		family.base_font = LATIN
		family.fallbacks = [SCRIPT_FONTS[locale]]
		_fonts[locale] = family
	return _fonts[locale]
