extends Node

var _client: YMClient = null
var _pending_events: Array = []


func _ready() -> void:
	var tid = ProjectSettings.get_setting_with_override("addons/yandex_metrika/tid")
	var ms = ProjectSettings.get_setting_with_override("addons/yandex_metrika/ms")
	var root_url = ProjectSettings.get_setting_with_override("addons/yandex_metrika/root_url")
	var referer = ProjectSettings.get_setting("addons/yandex_metrika/referer", "app://game")
	var session_lifetime = ProjectSettings.get_setting("addons/yandex_metrika/session_lifetime", 1800)
	var not_verbose_print = ProjectSettings.get_setting("addons/yandex_metrika/not_verbose_print", false)

	if tid == null or ms == null or root_url.is_empty() or referer.is_empty():
		push_warning("[YM] Yandex Metrika settings are not configured. Events will not be tracked.")
		return

	_client = YMClient.new(self, tid, ms, root_url, referer, session_lifetime, not_verbose_print)
	add_child(_client)
	_process_pending_events()


func _process_pending_events() -> void:
	for event in _pending_events:
		if event.get("type") == "page_view":
			track_page_view(event.page_title, event.page_location)
		elif event.get("type") == "event":
			track_event(event.event_name, event.params, event.referer_path)
	_pending_events.clear()


func track_page_view(page_title: String, page_location: String = "") -> void:
	if _client:
		await _client.track_page_view(page_title, page_location)
	else:
		_pending_events.append({
			"type": "page_view",
			"page_title": page_title,
			"page_location": page_location
		})


func track_event(event_name: String, params: Dictionary = {}, referer_path: String = "") -> void:
	if _client:
		await _client.track_event(event_name, params, referer_path)
	else:
		_pending_events.append({
			"type": "event",
			"event_name": event_name,
			"params": params,
			"referer_path": referer_path
		})
