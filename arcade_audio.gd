extends Node

const MENU_MUSIC = preload("res://assets/audio/menu_loop.wav")
const BATTLE_MUSIC = preload("res://assets/audio/battle_loop.wav")
const SELECT = preload("res://assets/audio/select.wav")
const HIT = preload("res://assets/audio/hit.wav")
const HURT = preload("res://assets/audio/hurt.wav")
const VICTORY = preload("res://assets/audio/victory.wav")
const DEFEAT = preload("res://assets/audio/defeat.wav")
const REWIND = preload("res://assets/audio/rewind.wav")
const COUNTDOWN = preload("res://assets/audio/countdown.wav")
const TIMEOUT = preload("res://assets/audio/timeout.wav")
const KNOCKOUT = preload("res://assets/audio/knockout.wav")

const STYLE_FILES := {
	"Arcade": "",
	"Post-Punk": "res://assets/audio/post_punk",
	"Thrash Metal": "res://assets/audio/thrash_metal",
	"Power Metal": "res://assets/audio/power_metal",
}
var music_style := "Arcade"
var active_scene := ""
var style_tracks: Dictionary = {}

const MUSIC_VOLUME_DB := -16.0
const SETTINGS_PATH := "user://audio.cfg"

var preferences := ConfigFile.new()
var music_enabled := true
var effects_enabled := true
var music_level := 100
var effects_level := 100
var fade_db := 0.0:
	set(value):
		fade_db = value
		update_music_volume()

var music := AudioStreamPlayer.new()
var selection := AudioStreamPlayer.new()
var clock := AudioStreamPlayer.new()
var announcer := AudioStreamPlayer.new()
var action := AudioStreamPlayer.new()
var track: AudioStream
var menu_loop: AudioStreamWAV
var battle_loop: AudioStreamWAV
var music_fade: Tween

func _ready() -> void:
	preferences.load(SETTINGS_PATH)
	for title in STYLE_FILES:
		var base: String = STYLE_FILES[title]
		if base.is_empty():
			continue
		var battle := load_style_track(base)
		var menu := load_style_track(base + "_menu")
		if battle or menu:
			style_tracks[title] = {"menu": menu if menu else battle, "battle": battle if battle else menu}
	var saved := str(preferences.get_value("audio", "music_style", "Arcade"))
	if has_style(saved):
		music_style = saved
	music_enabled = bool(preferences.get_value("audio", "music_enabled", true))
	effects_enabled = bool(preferences.get_value("audio", "effects_enabled", true))
	music_level = clampi(int(preferences.get_value("audio", "music_level", 100)), 0, 100)
	effects_level = clampi(int(preferences.get_value("audio", "effects_level", 100)), 0, 100)
	music.volume_db = MUSIC_VOLUME_DB
	selection.volume_db = -14
	selection.stream = SELECT
	action.volume_db = -9
	menu_loop = loop_ready(MENU_MUSIC)
	battle_loop = loop_ready(BATTLE_MUSIC)
	add_child(music)
	add_child(selection)
	add_child(clock)
	add_child(announcer)
	announcer.stream = load_style_track("res://assets/audio/ko_voice")
	add_child(action)
	apply_preferences()

func update_music_volume() -> void:
	music.volume_db = MUSIC_VOLUME_DB + fade_db + linear_to_db(maxf(0.001, music_level / 100.0))

func apply_preferences() -> void:
	music.stream_paused = not music_enabled or music_level == 0
	update_music_volume()
	var gain := linear_to_db(maxf(0.001, effects_level / 100.0))
	selection.volume_db = -14.0 + gain
	clock.volume_db = -12.0 + gain
	announcer.volume_db = -2.0 + gain
	action.volume_db = -9.0 + gain
	if not effects_enabled or effects_level == 0:
		selection.stop()
		clock.stop()
		announcer.stop()
		action.stop()

func save_preferences() -> void:
	preferences.set_value("audio", "music_style", music_style)
	preferences.set_value("audio", "music_enabled", music_enabled)
	preferences.set_value("audio", "effects_enabled", effects_enabled)
	preferences.set_value("audio", "music_level", music_level)
	preferences.set_value("audio", "effects_level", effects_level)
	if preferences.save(SETTINGS_PATH) != OK:
		push_warning("Unable to save audio settings.")

func has_style(title: String) -> bool:
	return title == "Arcade" or style_tracks.has(title)

func select_style(title: String) -> void:
	if not has_style(title) or title == music_style:
		return
	music_style = title
	save_preferences()
	enter_scene(active_scene)

func enter_scene(scene_name: String) -> void:
	active_scene = scene_name
	clock.stop()
	announcer.stop()
	if scene_name in ["results", "knockout"]:
		play_music(null)
		return
	if action.stream == VICTORY or action.stream == DEFEAT:
		action.stop()
	if music_style == "Arcade":
		play_music(BATTLE_MUSIC if scene_name == "battle" else MENU_MUSIC)
	else:
		var pair: Dictionary = style_tracks[music_style]
		play_music(pair.battle if scene_name == "battle" else pair.menu)

func play_music(next: AudioStream) -> void:
	if track == next:
		return
	track = next
	if music_fade and music_fade.is_valid():
		music_fade.kill()
	music.stop()
	if next == null:
		return

	if next == BATTLE_MUSIC:
		music.stream = battle_loop
	elif next == MENU_MUSIC:
		music.stream = menu_loop
	else:
		music.stream = loop_ready(next)
	fade_db = -21.0
	music.play()
	music.stream_paused = not music_enabled or music_level == 0
	music_fade = create_tween().bind_node(self)
	music_fade.tween_property(self, "fade_db", 0.0, 0.28)

func load_style_track(base: String) -> AudioStream:
	for extension in ["ogg", "mp3", "wav"]:
		var path: String = base + "." + extension
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path) as AudioStream
		if stream and stream.get_length() > 0:
			return stream
	return null

func loop_ready(source: AudioStream) -> AudioStream:
	var loop := source.duplicate() as AudioStream
	if loop is AudioStreamWAV:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	elif loop is AudioStreamOggVorbis or loop is AudioStreamMP3:
		loop.loop = true
		loop.loop_offset = 0.0
	return loop

func select() -> void:
	if effects_enabled and effects_level > 0:
		selection.play()

func play_effect(effect: AudioStreamWAV) -> void:
	action.stop()
	if effects_enabled and effects_level > 0:
		action.stream = effect
		action.play()

func hit(koala_hit: bool) -> void:
	play_effect(HIT if koala_hit else HURT)

func result(won: bool) -> void:
	play_effect(VICTORY if won else DEFEAT)

func rewind() -> void:
	play_effect(REWIND)

func knockout() -> void:
	play_effect(KNOCKOUT)
	if effects_enabled and effects_level > 0 and announcer.stream:
		announcer.play()

func play_clock(expired: bool) -> void:
	clock.stop()
	if effects_enabled and effects_level > 0:
		clock.stream = TIMEOUT if expired else COUNTDOWN
		clock.play()


