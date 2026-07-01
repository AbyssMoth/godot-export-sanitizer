@tool
extends RefCounted

# Конфиг Export Sanitizer: загрузка/сохранение JSON и сборка активного набора
# исключений под текущие features экспорта.
#
# Конфиг лежит В КОРНЕ ПРОЕКТА (не внутри аддона), чтобы обновление аддона
# через abyss_moth_kit (атомарная замена папки) не затирало пользовательские правила.

const CONFIG_PATH := "res://export_sanitizer.config.json"
const STUDIO_EXAMPLE_PATH := "res://addons/abyss_moth/export_sanitizer/data/presets/studio_example.json"

static func default_config() -> Dictionary:
	return {
		"schema": 1,
		"common": {"skip_prefixes": [], "skip_exact": [], "strip_settings": [], "sanitize_class_cache": true},
		"targets": {},
	}

static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return default_config()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return default_config()
	if typeof(data.get("common")) != TYPE_DICTIONARY:
		data["common"] = {}
	if typeof(data.get("targets")) != TYPE_DICTIONARY:
		data["targets"] = {}
	return data

static func save_config(cfg: Dictionary) -> Error:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return FAILED
	f.store_string(JSON.stringify(cfg, "\t"))
	f.close()
	return OK

# Резолвит uid:// в res:// путь; обычный путь возвращает как есть; "" если не резолвится.
static func resolve_path(entry: String) -> String:
	var e := entry.strip_edges()
	if e.begins_with("uid://"):
		var id := ResourceUID.text_to_id(e)
		if ResourceUID.has_id(id):
			return ResourceUID.get_id_path(id)
		return ""
	return e

# Собирает активный набор: common + все targets, чьё имя есть в features экспорта.
# Возвращает { prefixes: Array, exact: Array, strip: Array, sanitize_class_cache: bool }.
static func build_active(cfg: Dictionary, features: PackedStringArray) -> Dictionary:
	var prefixes: Array = []
	var exact: Array = []
	var strip: Array = []
	var sanitize_cache := true

	var sections: Array = []
	sections.append(cfg.get("common", {}))
	var targets: Dictionary = cfg.get("targets", {})
	for feat in features:
		if targets.has(feat):
			sections.append(targets[feat])

	for sec in sections:
		if typeof(sec) != TYPE_DICTIONARY:
			continue
		for p in sec.get("skip_prefixes", []):
			var rp := resolve_path(str(p))
			if rp != "" and not prefixes.has(rp):
				prefixes.append(rp)
		for x in sec.get("skip_exact", []):
			var rx := resolve_path(str(x))
			if rx != "" and not exact.has(rx):
				exact.append(rx)
		for s in sec.get("strip_settings", []):
			var rs := str(s)
			if not strip.has(rs):
				strip.append(rs)
		if sec.has("sanitize_class_cache"):
			sanitize_cache = bool(sec["sanitize_class_cache"])

	return {"prefixes": prefixes, "exact": exact, "strip": strip, "sanitize_class_cache": sanitize_cache}
