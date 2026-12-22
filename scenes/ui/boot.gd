## Prototype boot / title screen. Plays the local menu music placeholder if present.
extends Control

const MENU_MUSIC: String = "res://assets/audio/unlicensed/menu_theme.ogg"


func _ready() -> void:
	var title: Label = $Center/Box/Title
	var info: Label = $Center/Box/Info
	title.text = "ONE MUST FALL: 2100"
	info.text = "Prototype %s  -  not final, work in progress\nGodot %s" % [
		ProjectSettings.get_setting("application/config/version", "dev"),
		Engine.get_version_info()["string"]]
	if ResourceLoader.exists(MENU_MUSIC):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		var stream: AudioStream = load(MENU_MUSIC)
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		player.stream = stream
		add_child(player)
		player.play()
