# https://yandex.ru/dev/metrika/ru/data-import/measurement-upload

extends Node
class_name YMClient

signal page_view_event_completed(success: bool)
signal event_completed(event_name: String, success: bool)

const PAGEVIEW_FAKE_PATH = "/_prefetch"
const PAGEVIEW_FAKE_TITLE = '_prefetch'
const ANALYTICS_URL: String = "https://mc.yandex.ru/collect/"
const REQUEST_HEADERS = ["Content-Type: application/x-www-form-urlencoded"]
const CID_LIFETIME_OFFSET = 2 # 2 seconds to avoid ponential delays

var _root_node: Node = null
var _tid: int
var _ms: String
var _root_url: String
var _referer: String
var _session_lifetime: int
var _not_verbose_print: bool

var _ym_cid: int = _cid()
var _ym_cid_last_update: int

var retry_queue: Array = []
var max_retries: int = 1
var retry_delay: float = 0.1

var pending_events: Dictionary = {}


func _init(
		root_node: Node,
		tid: int,
		ms: String,
		root_url: String,
		referer: String,
		session_lifetime: int,
		not_verbose_print: bool
	) -> void:
		_debug_log("Initializing YM client with tid: %s" % tid)
		_root_node = root_node
		_tid = tid
		_ms = ms
		_root_url = root_url
		_referer = referer
		_session_lifetime = session_lifetime
		_not_verbose_print = not_verbose_print
		_cid()


func track_page_view(page_title: String, page_location: String) -> void:
	var request_params = {
		"t": "pageview",
		"dl": _root_url + page_location,
		"dt": page_title
	}
	_debug_log("Sending pageview event: " + _root_url + page_location)
	_send_request_with_retry(request_params, 0, "pageview")


func _send_page_view_prefetch_event() -> void:
	track_page_view(PAGEVIEW_FAKE_TITLE, PAGEVIEW_FAKE_PATH)


func track_event(event_name: String, custom_params: Dictionary = {}, referer_path: String = "") -> Signal:
	var event_id = str(Time.get_ticks_msec()) + "_" + event_name
	pending_events[event_id] = event_name

	if _is_cid_outdated():
		_send_page_view_prefetch_event()

		var success = await page_view_event_completed
		if success:
			_refresh_cid_lifetime()
		else:
			_debug_log("Prefetch page view event failed, aborting tracking %s" % event_name)
			event_completed.emit(event_name, false)
			pending_events.erase(event_id)
			return event_completed

	var request_params = {
		"t": "event",
		"ea": event_name,
		"dr": (_referer + referer_path),
		"params": custom_params
	}

	_debug_log("Sending event " + event_name + " with: " + str(custom_params) + " at: " + (_referer + referer_path))
	_send_request_with_retry(request_params, 0, event_id)

	return event_completed


func _cid() -> int:
	if _ym_cid == 0:
		_ym_cid = _generate_cid()

	return _ym_cid


func _is_cid_outdated() -> bool:
	var current_time = Time.get_unix_time_from_system() - CID_LIFETIME_OFFSET
	return current_time - _ym_cid_last_update >= _session_lifetime


func _refresh_cid_lifetime() -> void:
	_ym_cid_last_update = Time.get_unix_time_from_system()


func _generate_cid() -> int:
	var rng = RandomNumberGenerator.new()
	var unix_time_sec = Time.get_unix_time_from_system()
	var unix_time_msec = int(unix_time_sec * 1000)
	rng.randomize()

	# initially ym creates cid as 1756637515583.6201 (where 6201 is randi_range(1, 9999))
	# but sending it as url param making request not valid (400)
	# valid only with integer part
	# so random part reduced to randi_range(1, 999) to keep uniq per client part and timestamp
	return unix_time_msec + rng.randi_range(1, 999)


func _build_request_body(params: Dictionary) -> String:
	var request_body = ""

	for key in params:
		if key == "params":
			request_body += key.uri_encode() + "=" + JSON.stringify(params[key]) + "&"
		else:
			request_body += key.uri_encode() + "=" + str(params[key]).uri_encode() + "&"

	return request_body


func _build_request_data(data: Dictionary) -> Dictionary:
	var request_data = {
		"dr": _referer,
		"tid": str(_tid),
		"ms": _ms,
		"cid": str(_ym_cid)
	}
	request_data.merge(data, true)
	return request_data


func _send_request_with_retry(params: Dictionary, retry_count: int = 0, event_id: String = "") -> void:
	var request_data = _build_request_data(params)
	var request_body = _build_request_body(request_data)
	var http_request = HTTPRequest.new()

	_root_node.add_child(http_request)

	http_request.request_completed.connect(
		_on_request_completed.bind(http_request, request_data, retry_count, event_id)
	)

	var response = http_request.request(ANALYTICS_URL, REQUEST_HEADERS, HTTPClient.METHOD_POST, request_body)
	if response != OK:
		push_error("[YM] HTTP request error: " + str(response))
		_handle_request_failure(http_request, request_data, retry_count, event_id)


func _on_request_completed(
		result: int,
		response_code: int,
		headers: PackedStringArray,
		body: PackedByteArray,
		http_request: HTTPRequest,
		params: Dictionary,
		retry_count: int,
		event_id: String) -> void:

	http_request.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		push_warning("[YM] Request failed. Result: %d, Response: %d" % [result, response_code])
		_handle_request_failure(null, params, retry_count, event_id)
	else:
		_emit_pageview(params, true, event_id)
		_debug_log("Event sent successfully: " + _event_name(params))


func _emit_pageview(params: Dictionary, success: bool, event_id: String) -> void:
	if params.get("t") == "pageview":
		page_view_event_completed.emit(success)
	else:
		if event_id in pending_events:
			event_completed.emit(pending_events[event_id], success)
			pending_events.erase(event_id)


func _event_name(params: Dictionary) -> String:
	return str(params.get("ea", params.get("t")))


func _handle_request_failure(
		http_request: HTTPRequest,
		params: Dictionary,
		retry_count: int,
		event_id: String) -> void:

	if http_request != null:
		http_request.queue_free()

	if retry_count < max_retries:
		retry_queue.push_back({
			"params": params,
			"retry_count": retry_count + 1,
			"timestamp": Time.get_unix_time_from_system(),
			"event_id": event_id
		})

		_schedule_retry()
	else:
		_emit_pageview(params, false, event_id)
		push_error("[YM] Failed to send event after %d attempts: %s" % [max_retries, _event_name(params)])


func _schedule_retry() -> void:
	if retry_queue.size() > 0:
		var timer = Timer.new()
		timer.one_shot = true
		timer.wait_time = retry_delay
		timer.timeout.connect(_process_retry_queue)
		_root_node.add_child(timer)
		timer.start()


func _process_retry_queue() -> void:
	if retry_queue.size() == 0:
		return

	var request_data = retry_queue.pop_front()
	_send_request_with_retry(request_data.params, request_data.retry_count, request_data.event_id)


func emit_temp_success(signal_obj: Signal, event_name: String) -> void:
	event_completed.emit(event_name, true)


func _debug_log(message: String) -> void:
	if _not_verbose_print or OS.is_stdout_verbose():
		print("[YM] %s" % message)
