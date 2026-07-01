@tool
extends EditorPlugin

# Abyss Moth Export Sanitizer.
# Регистрирует EditorExportPlugin, который чистит сборку от dev-инструментов
# по редактируемому конфигу, и dock-панель для управления конфигом.

const ExportPluginScript := preload("res://addons/abyss_moth/export_sanitizer/core/sanitizer_export_plugin.gd")
const SanitizerPanel := preload("res://addons/abyss_moth/export_sanitizer/ui/sanitizer_panel.gd")

var _export_plugin: EditorExportPlugin
var _panel: Control

func _enter_tree() -> void:
	_export_plugin = ExportPluginScript.new()
	add_export_plugin(_export_plugin)
	_panel = SanitizerPanel.new()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _panel)

func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
	if _panel != null:
		remove_control_from_docks(_panel)
		_panel.queue_free()
		_panel = null
