## Crowd bus: own volume row, live toggle, default mix under the music.
extends TestBase

const SettingsScript = preload("res://src/core/settings.gd")
const TP: String = "user://test_crowd.cfg"


func test_crowd_bus_and_row() -> void:
	var s: Node = SettingsScript.new()
	s.path = TP
	s.values = SettingsScript.defaults(false)
	assert_eq(s.get_value("audio/crowd"), 30, "default crowd volume")
	assert_eq(s.option("audio/crowd").label, "CROWD CHEER VOLUME", "uppercase label")
	assert_eq(s.values_for("audio/crowd").size(), 11, "volume steps")
	s._apply_audio()
	var ci: int = AudioServer.get_bus_index("Crowd")
	var mi: int = AudioServer.get_bus_index("Music")
	assert_true(ci >= 0, "Crowd bus exists")
	assert_eq(AudioServer.get_bus_send(ci), &"Master", "Crowd is child of Master")
	assert_true(AudioServer.get_bus_volume_db(ci) <= AudioServer.get_bus_volume_db(mi) - 6.0, "default cheer >= 6 dB under music")
	s.set_value("audio/crowd", 60)
	s._apply_audio()
	assert_true(absf(AudioServer.get_bus_volume_db(ci) - SettingsScript.volume_db(60)) < 0.01, "volume applied")
	s.set_value("gameplay/crowd_cheering", false)
	s._apply_audio()
	assert_true(AudioServer.is_bus_mute(ci), "toggle OFF mutes the bus")
	s.set_value("gameplay/crowd_cheering", true)
	s._apply_audio()
	assert_true(not AudioServer.is_bus_mute(ci), "toggle ON unmutes")
	# persisted + migration
	s.set_value("audio/crowd", 40)
	s.save_to()
	var t: Node = SettingsScript.new()
	t.path = TP
	t.values = SettingsScript.defaults(false)
	t.load_from(TP)
	assert_eq(t.get_value("audio/crowd"), 40, "persisted")
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "music", 50)
	cfg.save(TP)
	t.load_from(TP)
	assert_eq(t.get_value("audio/crowd"), 30, "old file gets default")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TP))
	s.free()
	t.free()
