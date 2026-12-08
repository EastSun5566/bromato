class_name CombatFeedback
extends Node2D

enum Cue { NONE, HIT, DASHER, ANCHOR, HURT }

const HIT_MARK_TIME := 0.12
const HIT_GAP := 0.08
const MAX_MARKS := 48
const SAMPLE_RATE := 22050
const NOTE_GAP := 0.035
const MARK_DIRECTIONS := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]

class HitMark:
	var position: Vector2
	var time_left := HIT_MARK_TIME

	func _init(at: Vector2) -> void:
		position = at

var enabled := true
var marks: Array[HitMark] = []
var player := AudioStreamPlayer.new()
var clips: Dictionary[Cue, AudioStreamWAV] = {}
var pending := Cue.NONE
var playing := Cue.NONE
var hit_gap_left := 0.0

func _ready() -> void:
	z_index = 2
	add_child(player)
	player.volume_db = -8.0
	clips[Cue.HIT] = _tone([920.0], 0.045)
	clips[Cue.HURT] = _tone([135.0], 0.14)
	clips[Cue.DASHER] = _tone([390.0, 585.0], 0.07)
	clips[Cue.ANCHOR] = _tone([155.0, 155.0], 0.11)

func mark_hit(at: Vector2) -> void:
	if marks.size() == MAX_MARKS:
		marks.pop_front()
	marks.append(HitMark.new(at))
	queue_redraw()

func tick(delta: float) -> void:
	hit_gap_left = maxf(0.0, hit_gap_left - delta)
	if marks.is_empty():
		return
	for i in range(marks.size() - 1, -1, -1):
		marks[i].time_left -= delta
		if marks[i].time_left <= 0.0:
			marks.remove_at(i)
	queue_redraw()

func request_cue(cue: Cue) -> void:
	if enabled and _priority(cue) > _priority(pending):
		pending = cue

func flush_audio() -> void:
	var cue := pending
	pending = Cue.NONE
	if cue == Cue.NONE or not enabled:
		return
	if cue == Cue.HIT and hit_gap_left > 0.0:
		return
	if player.playing and _priority(playing) > _priority(cue):
		return
	if cue == Cue.HIT:
		hit_gap_left = HIT_GAP
	playing = cue
	player.stream = clips[cue]
	player.play()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		stop_audio()

func stop_audio() -> void:
	pending = Cue.NONE
	playing = Cue.NONE
	player.stop()

func reset() -> void:
	stop_audio()
	hit_gap_left = 0.0
	marks.clear()
	queue_redraw()

func _priority(cue: Cue) -> int:
	match cue:
		Cue.HURT: return 3
		Cue.DASHER, Cue.ANCHOR: return 2
		Cue.HIT: return 1
		_: return 0

func _draw() -> void:
	for mark in marks:
		var alpha := clampf(mark.time_left / HIT_MARK_TIME, 0.0, 1.0)
		var ink := Color(1.0, 1.0, 1.0, alpha)
		for direction: Vector2 in MARK_DIRECTIONS:
			draw_line(mark.position + direction * 4.0, mark.position + direction * (11.0 - alpha * 3.0), ink, 2.0, true)

func _tone(notes: Array[float], duration: float) -> AudioStreamWAV:
	var frames_per_note := roundi(duration * SAMPLE_RATE)
	var gap_frames := roundi(NOTE_GAP * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize((frames_per_note * notes.size() + gap_frames * (notes.size() - 1)) * 2)
	for note in range(notes.size()):
		for frame in range(frames_per_note):
			var time := float(frame) / SAMPLE_RATE
			var envelope := minf(time / 0.008, 1.0) * pow(1.0 - float(frame) / frames_per_note, 2.0)
			var angle := TAU * notes[note] * time
			var sample := roundi((sin(angle) * 0.74 + sin(angle * 2.0) * 0.26) * envelope * 20000.0)
			var index := note * (frames_per_note + gap_frames) + frame
			data.encode_s16(index * 2, sample)
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = SAMPLE_RATE
	clip.data = data
	return clip
