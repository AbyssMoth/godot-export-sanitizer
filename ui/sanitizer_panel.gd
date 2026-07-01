@tool
extends VBoxContainer

# Dock-панель Export Sanitizer: правка конфига исключений из UI.
# Профили: common (всегда) + web / android (добавляются к common на своей платформе).
# Записи можно задавать путём res:// или uid:// (резолвится при экспорте).

const Config := preload("res://addons/abyss_moth/export_sanitizer/core/sanitizer_config.gd")

const CATEGORIES := ["skip_prefixes", "skip_exact", "strip_settings"]
const PROFILES := ["common", "web", "android"]

var _cfg: Dictionary = {}
var _profile := "common"
var _profile_select: OptionButton
var _lists: Dictionary = {}
var _inputs: Dictionary = {}
var _cache_check: CheckBox
var _status: Label
var _built := false

func _ready() -> void:
	if _built:
		return
	_built = true
	name = "Export Sanitizer"
	custom_minimum_size = Vector2(300, 0)
	_cfg = Config.load_config()
	_build_ui()
	_reload_lists()

func _build_ui() -> void:
	add_theme_constant_override("separation", 6)

	var title := Label.new()
	title.text = "Export Sanitizer"
	title.add_theme_font_size_override("font_size", 16)
	add_child(title)

	var hint := Label.new()
	hint.text = "Что не должно попасть в сборку"
	hint.modulate = Color(1, 1, 1, 0.6)
	add_child(hint)

	var prow := HBoxContainer.new()
	add_child(prow)
	var plabel := Label.new()
	plabel.text = "Профиль:"
	prow.add_child(plabel)
	_profile_select = OptionButton.new()
	for p in PROFILES:
		_profile_select.add_item(p)
	_profile_select.item_selected.connect(_on_profile_changed)
	_profile_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(_profile_select)

	add_child(HSeparator.new())

	_build_section("skip_prefixes", "Папки/префиксы (res:// или uid://)")
	_build_section("skip_exact", "Точные файлы (res:// или uid://)")
	_build_section("strip_settings", "Настройки (autoload/..., editor_plugins/enabled)")

	_cache_check = CheckBox.new()
	_cache_check.text = "Чистить кэш классов (common)"
	_cache_check.toggled.connect(_on_cache_toggled)
	add_child(_cache_check)

	add_child(HSeparator.new())

	var actions := HBoxContainer.new()
	add_child(actions)
	var example_btn := Button.new()
	example_btn.text = "Загрузить пример студии"
	example_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	example_btn.pressed.connect(_on_load_example)
	actions.add_child(example_btn)
	var save_btn := Button.new()
	save_btn.text = "Сохранить"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(_on_save)
	actions.add_child(save_btn)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 1, 1, 0.7)
	add_child(_status)

func _build_section(cat: String, header_text: String) -> void:
	var header := Label.new()
	header.text = header_text
	add_child(header)

	var list := ItemList.new()
	list.custom_minimum_size = Vector2(0, 82)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.select_mode = ItemList.SELECT_MULTI
	add_child(list)
	_lists[cat] = list

	var row := HBoxContainer.new()
	add_child(row)
	var input := LineEdit.new()
	input.placeholder_text = "res://addons/tool/ или uid://..."
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_t): _on_add(cat))
	row.add_child(input)
	_inputs[cat] = input
	var add_btn := Button.new()
	add_btn.text = "Добавить"
	add_btn.pressed.connect(_on_add.bind(cat))
	row.add_child(add_btn)

	var del_btn := Button.new()
	del_btn.text = "Удалить выбранные"
	del_btn.pressed.connect(_on_remove.bind(cat))
	add_child(del_btn)

func _section() -> Dictionary:
	if _profile == "common":
		if typeof(_cfg.get("common")) != TYPE_DICTIONARY:
			_cfg["common"] = {}
		return _cfg["common"]
	var targets: Dictionary = _cfg.get("targets", {})
	if typeof(targets.get(_profile)) != TYPE_DICTIONARY:
		targets[_profile] = {}
	_cfg["targets"] = targets
	return targets[_profile]

func _reload_lists() -> void:
	var sec := _section()
	for cat in CATEGORIES:
		var list: ItemList = _lists[cat]
		list.clear()
		for v in sec.get(cat, []):
			list.add_item(str(v))
	if _cache_check != null:
		var common: Dictionary = _cfg.get("common", {})
		_cache_check.button_pressed = bool(common.get("sanitize_class_cache", true))

func _on_profile_changed(index: int) -> void:
	_profile = PROFILES[index]
	_reload_lists()

func _on_add(cat: String) -> void:
	var text: String = _inputs[cat].text.strip_edges()
	if text == "":
		return
	var sec := _section()
	var arr: Array = sec.get(cat, [])
	if not arr.has(text):
		arr.append(text)
	sec[cat] = arr
	_inputs[cat].text = ""
	_reload_lists()
	_set_status("Добавлено в [%s / %s]. Не забудьте Сохранить." % [_profile, cat])

func _on_remove(cat: String) -> void:
	var list: ItemList = _lists[cat]
	var selected := list.get_selected_items()
	if selected.is_empty():
		return
	var values: Array = []
	for idx in selected:
		values.append(list.get_item_text(idx))
	var sec := _section()
	var arr: Array = sec.get(cat, [])
	for v in values:
		arr.erase(v)
	sec[cat] = arr
	_reload_lists()
	_set_status("Удалено из [%s / %s]. Не забудьте Сохранить." % [_profile, cat])

func _on_cache_toggled(pressed: bool) -> void:
	if typeof(_cfg.get("common")) != TYPE_DICTIONARY:
		_cfg["common"] = {}
	_cfg["common"]["sanitize_class_cache"] = pressed

func _on_load_example() -> void:
	if not FileAccess.file_exists(Config.STUDIO_EXAMPLE_PATH):
		_set_status("Пример не найден.")
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Config.STUDIO_EXAMPLE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		_set_status("Пример повреждён.")
		return
	_cfg = data
	_profile = "common"
	_profile_select.select(0)
	_reload_lists()
	_set_status("Пример студии загружен. Нажмите Сохранить, чтобы применить.")

func _on_save() -> void:
	var err := Config.save_config(_cfg)
	if err == OK:
		_set_status("Сохранено: %s" % Config.CONFIG_PATH)
	else:
		_set_status("Ошибка сохранения (err=%s)" % err)

func _set_status(msg: String) -> void:
	if _status != null:
		_status.text = msg
	print("[ExportSanitizer] ", msg)
