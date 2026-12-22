extends TestBase


func test_last_used_then_default() -> void:
	var had: bool = FileAccess.file_exists(MenuHarPreference.PATH)
	var backup: String = FileAccess.get_file_as_string(MenuHarPreference.PATH) if had else ""
	MenuHarPreference.record_used(5)
	var cur: Dictionary = MenuHarPreference.current()
	if cur.source != "tournament":
		assert_eq(cur.har_id, 5, "last used HAR")
	if had:
		var f: FileAccess = FileAccess.open(MenuHarPreference.PATH, FileAccess.WRITE)
		f.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MenuHarPreference.PATH))
