extends Node
## Event-driven music: tracks play at dramatic or emotional moments only
## (discoveries, danger, summit, intro, ending), never as a constant score.

var player_a: AudioStreamPlayer
var player_b: AudioStreamPlayer
var current := ""
var _last_event_t := -999.0
var _played := {}
var combat := false
var _combat_clear_t := 0.0
var heart: AudioStreamPlayer
const VOL := -6.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player_a = AudioStreamPlayer.new(); add_child(player_a)
	player_b = AudioStreamPlayer.new(); add_child(player_b)
	heart = AudioStreamPlayer.new(); add_child(heart)
	heart.volume_db = -80.0
	var hb := Sfx.pick("heartbeat")
	if hb is AudioStreamOggVorbis:
		hb.loop = true
		heart.stream = hb

func _stream(track: String, loop: bool) -> AudioStream:
	var st = load("res://assets/audio/music/%s.ogg" % track)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		st.loop = loop
	return st

## Play a track with a cross-fade. `once` tracks play only once per session.
func play(track: String, loop: bool = false, once: bool = true, fade: float = 2.5) -> void:
	if track == current and player_a.playing: return
	if once and _played.has(track): return
	_played[track] = true
	current = track
	var old := player_a
	player_a = player_b; player_b = old
	player_a.stream = _stream(track, loop)
	player_a.volume_db = -40.0
	player_a.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player_a, "volume_db", VOL, fade)
	tw.tween_property(player_b, "volume_db", -60.0, fade)
	tw.chain().tween_callback(player_b.stop)
	_last_event_t = Time.get_ticks_msec() / 1000.0

func stop(fade: float = 3.0) -> void:
	current = ""
	var tw := create_tween()
	tw.tween_property(player_a, "volume_db", -60.0, fade)
	tw.tween_callback(player_a.stop)

## Discovery-type event music; skipped if something else played very recently.
func event(track: String) -> void:
	if combat: return
	var now := Time.get_ticks_msec() / 1000.0
	if player_a.playing and now - _last_event_t < 40.0: return
	play(track, false, true)

func set_combat(on: bool) -> void:
	if on:
		_combat_clear_t = 9.0
		if not combat:
			combat = true
			play("combat", true, false, 1.2)
	elif combat:
		_combat_clear_t -= 1.0
		if _combat_clear_t <= 0.0:
			combat = false
			stop(5.0)

func set_heartbeat(health: float) -> void:
	if heart.stream == null: return
	var target := -80.0
	if health < 28.0 and health > 0.0: target = lerpf(-6.0, -22.0, health / 28.0)
	if target > -70.0 and not heart.playing: heart.play()
	heart.volume_db = move_toward(heart.volume_db, target, 4.0)
	if target <= -79.0 and heart.volume_db <= -79.0: heart.stop()
