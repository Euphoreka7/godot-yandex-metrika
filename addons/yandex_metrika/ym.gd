@tool
extends EditorPlugin

const SETTINGS_PATH = "addons/yandex_metrika"
const AUTOLOAD_NAME = "YandexMetrika"
const YM_SINGLETON_PATH = "res://addons/yandex_metrika/ym_singleton.gd"

func _enter_tree() -> void:
	print("YM plugin entered tree")
	# Add project settings for YM configuration
	add_project_setting("tid", "", TYPE_INT)
	add_project_setting("ms", "", TYPE_STRING)
	add_project_setting("root_url", "app://game", TYPE_STRING)
	add_project_setting("referer", "app://game", TYPE_STRING)
	add_project_setting("session_lifetime", 1800, TYPE_INT)
	add_project_setting("not_verbose_print", false, TYPE_BOOL)

	# Add YM singleton
	add_autoload_singleton(AUTOLOAD_NAME, YM_SINGLETON_PATH)


func _exit_tree() -> void:
	# Remove YM singleton
	remove_autoload_singleton(AUTOLOAD_NAME)


func add_project_setting(name: String, default_value, type: int) -> void:
	var setting_path = SETTINGS_PATH + "/" + name
	if not ProjectSettings.has_setting(setting_path):
		ProjectSettings.set_setting(setting_path, default_value)
		ProjectSettings.set_initial_value(setting_path, default_value)
		ProjectSettings.add_property_info({
			"name": setting_path,
			"type": type,
			"hint": PROPERTY_HINT_NONE,
			"hint_string": "",
		})

		ProjectSettings.save()
