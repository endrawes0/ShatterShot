extends Node
class_name ImpactAudio

# Short procedural effects on separate voices so a collected ball can retire immediately.
const RATE: int = 22050
const TONES: Dictionary = {
	"shield": [1460, 970, 0.075],
	"curse": [475, 100, 0.16],
	"regen": [330, 610, 0.10],
	"blast": [155, 38, 0.22],
	"link": [760, 500, 0.085],
	"pierce": [640, 1300, 0.09],
	"catch": [480, 1120, 0.18]
}
var _voices: Dictionary = {}
var _last: Dictionary = {}

func _ready() -> void:
	for key: String in TONES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = "SFX"
		voice.volume_db = -10 if key == "catch" else -15
		voice.stream = _build(TONES[key])
		add_child(voice)
		_voices[key] = voice

func _build(spec: Array) -> AudioStreamWAV:
	var count: int = roundi(RATE * spec[2])
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / count
		phase += TAU * lerpf(spec[0], spec[1], t) / RATE
		var envelope: float = minf(1.0, i / 36.0) * (1.0 - t) * (1.0 - t)
		bytes.encode_s16(2 * i, roundi((sin(phase) + 0.28 * sin(2.04 * phase)) * envelope * 23000))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream

func play(key: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - int(_last.get(key, -100)) >= 50:
		_last[key] = now
		_voices[key].play()
