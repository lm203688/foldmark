extends Node
## Paper sound kit for Foldmark M2. Four synthesized WAVs, no licensed audio.
## WAV files are parsed here directly so the kit also works from a raw source
## checkout that has not run the editor import step yet.

const SOUNDS := {
	"fold": "res://assets/audio/fold.wav",
	"place": "res://assets/audio/place.wav",
	"stamp": "res://assets/audio/stamp.wav",
	"thread": "res://assets/audio/thread.wav",
}

var enabled: bool = true
var _players: Dictionary = {}
var _streams: Dictionary = {}


func _ready() -> void:
	for key in SOUNDS.keys():
		var stream: AudioStream = _load_wav(String(SOUNDS[key]))
		if stream == null:
			continue
		_streams[key] = stream
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = "Master"
		p.volume_db = -8.0 if key == "fold" else -6.0
		add_child(p)
		_players[key] = p


func _load_wav(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var head: PackedByteArray = f.get_buffer(12)
	if head.size() < 12 or head.slice(0, 4).get_string_from_ascii() != "RIFF":
		f.close()
		return null
	var mix_rate := 44100
	var channels := 1
	var bits := 16
	var pcm: PackedByteArray = PackedByteArray()
	while f.get_position() + 8 <= f.get_length():
		var id: String = f.get_buffer(4).get_string_from_ascii()
		var size: int = f.get_32()
		if id == "fmt ":
			var fmt: PackedByteArray = f.get_buffer(size)
			if fmt.size() >= 16:
				channels = fmt.decode_u16(2)
				mix_rate = fmt.decode_u32(4)
				bits = fmt.decode_u16(14)
		elif id == "data":
			pcm = f.get_buffer(size)
		else:
			f.seek(f.get_position() + size)
	f.close()
	if pcm.is_empty():
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = mix_rate
	stream.stereo = channels == 2
	stream.data = pcm
	return stream


func play(key: String) -> void:
	if not enabled:
		return
	var p: AudioStreamPlayer = _players.get(key)
	if p != null:
		p.play()


func set_enabled(value: bool) -> void:
	enabled = value


func has_sound(key: String) -> bool:
	return _streams.has(key)