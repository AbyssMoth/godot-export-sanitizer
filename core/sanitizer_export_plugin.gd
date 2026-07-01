@tool
extends EditorExportPlugin

# Чистильщик сборки на основе конфига. Работает только во время экспорта
# (в редакторе все инструменты остаются включёнными).
#
# 1) _export_begin - собирает активный набор под features (платформа), сташит и
#    убирает из ProjectSettings dev-следы (autoload, editor_plugins/enabled).
# 2) _export_file - скипает файлы, попавшие под активные префиксы/точные пути.
# 3) _export_end - возвращает настройки и кэш классов как было.
# Меняется только память и .godot-кэш, project.godot на диске не трогается.

const Config := preload("res://addons/abyss_moth/export_sanitizer/core/sanitizer_config.gd")
const SELF_PREFIX := "res://addons/abyss_moth/export_sanitizer/"
const SCRIPT_CLASS_CACHE_PATH := "res://.godot/global_script_class_cache.cfg"

var _active: Dictionary = {}
var _stashed_settings: Dictionary = {}
var _stashed_class_cache: PackedByteArray = PackedByteArray()
var _has_stashed_class_cache := false

func _get_name() -> String:
	return "AbyssMothExportSanitizer"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_active = Config.build_active(Config.load_config(), features)
	_stashed_settings.clear()
	for setting_name in _active.get("strip", []):
		var s := str(setting_name)
		if ProjectSettings.has_setting(s):
			_stashed_settings[s] = ProjectSettings.get_setting(s)
			# null удаляет настройку (только в памяти, без save) - в project.binary её не будет.
			ProjectSettings.set_setting(s, null)
	if bool(_active.get("sanitize_class_cache", true)):
		_sanitize_script_class_cache()

func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _is_skipped(path):
		skip()

func _export_end() -> void:
	for setting_name in _stashed_settings.keys():
		ProjectSettings.set_setting(setting_name, _stashed_settings[setting_name])
	_stashed_settings.clear()
	_restore_script_class_cache()
	_active = {}

func _is_skipped(path: String) -> bool:
	# Сам аддон и его конфиг никогда не попадают в сборку.
	if path.begins_with(SELF_PREFIX) or path == Config.CONFIG_PATH:
		return true
	for x in _active.get("exact", []):
		if path == str(x):
			return true
	for prefix in _active.get("prefixes", []):
		if path.begins_with(str(prefix)):
			return true
	return false

func _sanitize_script_class_cache() -> void:
	if not FileAccess.file_exists(SCRIPT_CLASS_CACHE_PATH):
		return
	var config := ConfigFile.new()
	if config.load(SCRIPT_CLASS_CACHE_PATH) != OK:
		push_warning("ExportSanitizer: не смог прочитать кэш классов, пропускаю его чистку.")
		return
	var class_list: Array = config.get_value("", "list", [])
	var filtered := class_list.filter(
		func(entry: Dictionary) -> bool:
			return not _is_skipped(str(entry.get("path", "")))
	)
	if filtered.size() == class_list.size():
		return
	_stashed_class_cache = FileAccess.get_file_as_bytes(SCRIPT_CLASS_CACHE_PATH)
	_has_stashed_class_cache = true
	config.set_value("", "list", filtered)
	config.save(SCRIPT_CLASS_CACHE_PATH)

func _restore_script_class_cache() -> void:
	if not _has_stashed_class_cache:
		return
	var file := FileAccess.open(SCRIPT_CLASS_CACHE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_buffer(_stashed_class_cache)
		file.close()
	_has_stashed_class_cache = false
	_stashed_class_cache = PackedByteArray()
