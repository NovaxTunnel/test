extends Node
## Checks GitHub Releases and applies signed-by-hash Godot PCK patches before scenes load.

const MANIFEST_URL := "https://github.com/NovaxTunnel/test/releases/latest/download/update.json"
const UPDATE_DIR := "user://updates"
const PATCH_PREFIX := "patch_"

var _manifest_request: HTTPRequest
var _download_request: HTTPRequest
var _dialog: ConfirmationDialog
var _status_dialog: AcceptDialog
var _update_info: Dictionary = {}
var _local_version := ""

func _init() -> void:
	_load_installed_patches()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_manifest_request = HTTPRequest.new()
	_manifest_request.timeout = 30.0
	add_child(_manifest_request)
	_manifest_request.request_completed.connect(_on_manifest_completed)
	_download_request = HTTPRequest.new()
	_download_request.timeout = 180.0
	add_child(_download_request)
	_download_request.request_completed.connect(_on_patch_downloaded)
	_build_dialogs()
	call_deferred("_check_for_updates")

func _build_dialogs() -> void:
	_dialog = ConfirmationDialog.new()
	_dialog.title = "به‌روزرسانی شهر مهرآوا"
	_dialog.get_ok_button().text = "دانلود آپدیت"
	_dialog.get_cancel_button().text = "بعداً"
	add_child(_dialog)
	_dialog.confirmed.connect(_on_update_confirmed)
	_status_dialog = AcceptDialog.new()
	_status_dialog.title = "به‌روزرسانی"
	_status_dialog.get_ok_button().text = "باشه"
	add_child(_status_dialog)

func _load_installed_patches() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPDATE_DIR))
	var app_version := str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	_local_version = app_version
	var dir := DirAccess.open(UPDATE_DIR)
	if dir == null:
		return
	var names: Array[String] = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.begins_with(PATCH_PREFIX) and name.ends_with(".pck"):
			names.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	names.sort_custom(func(a: String, b: String) -> bool:
		return _version_is_newer(_version_from_filename(a), _version_from_filename(b)))
	for patch_name in names:
		var patch_version := _version_from_filename(patch_name)
		if not _version_is_newer(patch_version, app_version):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_DIR.path_join(patch_name)))
			continue
		if ProjectSettings.load_resource_pack(UPDATE_DIR.path_join(patch_name)):
			_local_version = patch_version
		else:
			push_warning("Could not load installed update pack: " + patch_name)
			break

func _version_from_filename(file_name: String) -> String:
	return file_name.trim_prefix(PATCH_PREFIX).trim_suffix(".pck").replace("_", ".")

func _version_is_newer(a: String, b: String) -> bool:
	var aa := a.split(".")
	var bb := b.split(".")
	for i in maxi(aa.size(), bb.size()):
		var av := int(aa[i]) if i < aa.size() else 0
		var bv := int(bb[i]) if i < bb.size() else 0
		if av != bv:
			return av > bv
	return false

func _check_for_updates() -> void:
	var err := _manifest_request.request(MANIFEST_URL, ["Cache-Control: no-cache", "User-Agent: Mehrava-Android"])
	if err != OK:
		push_warning("Update check could not start: %s" % err)

func _on_manifest_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		return
	var latest := str(parsed.get("version", ""))
	if latest.is_empty() or not _version_is_newer(latest, _local_version):
		return
	_update_info = parsed
	var patch_available := bool(parsed.get("patch_available", false))
	var base_version := str(parsed.get("base_version", ""))
	if patch_available and base_version == _local_version and not str(parsed.get("patch_url", "")).is_empty():
		_dialog.dialog_text = "نسخهٔ جدید شهر مهرآوا (%s) آماده است. فقط فایل‌های تغییرکرده دانلود می‌شوند؛ پس از دریافت، بازی را دوباره باز کنید." % latest
	else:
		_dialog.dialog_text = "نسخهٔ جدید شهر مهرآوا (%s) منتشر شده است و برای این نسخه نصب APK لازم است." % latest
	_dialog.popup_centered(Vector2i(720, 280))

func _on_update_confirmed() -> void:
	if _update_info.is_empty():
		return
	if bool(_update_info.get("patch_available", false)) and str(_update_info.get("base_version", "")) == _local_version:
		_start_patch_download()
	else:
		var apk_url := str(_update_info.get("apk_url", ""))
		if not apk_url.is_empty():
			OS.shell_open(apk_url)

func _start_patch_download() -> void:
	var patch_url := str(_update_info.get("patch_url", ""))
	if patch_url.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPDATE_DIR))
	var temp_path := UPDATE_DIR.path_join("update.tmp")
	_download_request.download_file = temp_path
	_dialog.hide()
	_status_dialog.dialog_text = "در حال دریافت فایل‌های جدید بازی..."
	_status_dialog.popup_centered(Vector2i(620, 220))
	var err := _download_request.request(patch_url, ["User-Agent: Mehrava-Android"])
	if err != OK:
		_status_dialog.dialog_text = "شروع دانلود ناموفق بود. اتصال اینترنت را بررسی کنید."
		push_warning("Patch download could not start: %s" % err)

func _on_patch_downloaded(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_status_dialog.hide()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_status_dialog.dialog_text = "دریافت آپدیت ناموفق بود. بعداً دوباره تلاش کنید."
		_status_dialog.popup_centered()
		return
	var temp_path := UPDATE_DIR.path_join("update.tmp")
	var file := FileAccess.open(temp_path, FileAccess.READ)
	if file == null:
		_status_dialog.dialog_text = "فایل آپدیت ذخیره نشد."
		_status_dialog.popup_centered()
		return
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	hash_context.update(bytes)
	var actual_hash := hash_context.finish().hex_encode()
	var expected_hash := str(_update_info.get("patch_sha256", ""))
	if expected_hash.is_empty() or actual_hash.to_lower() != expected_hash.to_lower():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		_status_dialog.dialog_text = "اعتبارسنجی فایل آپدیت ناموفق بود؛ فایل حذف شد."
		_status_dialog.popup_centered()
		return
	var version := str(_update_info.get("version", ""))
	var safe_version := version.replace(".", "_")
	var final_path := UPDATE_DIR.path_join(PATCH_PREFIX + safe_version + ".pck")
	var rename_error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(final_path))
	if rename_error != OK:
		_status_dialog.dialog_text = "ذخیرهٔ آپدیت ناموفق بود."
		_status_dialog.popup_centered()
		return
	_status_dialog.dialog_text = "آپدیت دانلود و بررسی شد. برای اعمال تغییرات، بازی را ببندید و دوباره باز کنید."
	_status_dialog.popup_centered()
