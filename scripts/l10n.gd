extends RefCounted
## English locale dictionary. Russian text is the source and fallback.
static var _en: Dictionary = {}
static var _enabled := false

static func activate(locale: String) -> void:
	_enabled = locale == "en"
	if not _enabled or not _en.is_empty():
		return
	for i in 8:
		var path := "res://assets/locale/en_%d.json" % i
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			_en.merge(data)
		else:
			push_error("Missing or invalid localisation catalogue: " + path)


static func message(value: String) -> String:
	return _en.get(value, value) if _enabled else value
