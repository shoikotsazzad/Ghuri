class_name Sfx
extends RefCounted
## Sound effects synthesised at runtime (the scrape, the snap, the thud, the clicks), so they
## need no audio files; the music and ambience recordings are in assets/audio/

const RATE := 22050

static var _cache: Dictionary = {}


## Drop the cached streams (called on exit so nothing is reported as leaked).
static func clear() -> void:
	_cache.clear()


## Gritty, looping scrape for two lines sawing at each other.
static func saw_loop() -> AudioStreamWAV:
	if not _cache.has("saw"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var n := RATE  # 1 s loop
		var samples := PackedFloat32Array()
		samples.resize(n)
		var low := 0.0
		var prev := 0.0
		for i in n:
			var t := float(i) / RATE
			var white := rng.randf_range(-1.0, 1.0)
			low += (white - low) * 0.35
			var high := low - prev
			prev = low
			# Grains of glass catching: fast irregular amplitude bursts.
			var grit := 0.55 + 0.45 * sin(TAU * 37.0 * t + 3.0 * sin(TAU * 5.0 * t))
			samples[i] = clampf(high * 2.2 * grit, -1.0, 1.0)
		_cache["saw"] = _to_wav(samples, true)
	return _cache["saw"]


## Sharp crack when a line parts.
static func snap() -> AudioStreamWAV:
	if not _cache.has("snap"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var n := int(RATE * 0.35)
		var samples := PackedFloat32Array()
		samples.resize(n)
		for i in n:
			var t := float(i) / RATE
			var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 38.0)
			var thump := sin(TAU * 95.0 * t) * exp(-t * 14.0) * 0.6
			samples[i] = clampf(crack * 0.9 + thump, -1.0, 1.0)
		_cache["snap"] = _to_wav(samples, false)
	return _cache["snap"]


## Dull thud of a kite slamming into the ground.
static func thud() -> AudioStreamWAV:
	if not _cache.has("thud"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var n := int(RATE * 0.45)
		var samples := PackedFloat32Array()
		samples.resize(n)
		var low := 0.0
		for i in n:
			var t := float(i) / RATE
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.08
			var body := sin(TAU * (70.0 - 30.0 * t) * t) * exp(-t * 9.0)
			var rustle := low * 3.0 * exp(-t * 7.0)
			samples[i] = clampf(body * 0.8 + rustle * 0.5, -1.0, 1.0)
		_cache["thud"] = _to_wav(samples, false)
	return _cache["thud"]


## Soft wooden tick when a button is hovered or focused.
static func ui_tick() -> AudioStreamWAV:
	if not _cache.has("ui_tick"):
		var n := int(RATE * 0.05)
		var samples := PackedFloat32Array()
		samples.resize(n)
		for i in n:
			var t := float(i) / RATE
			samples[i] = sin(TAU * 1750.0 * t) * exp(-t * 120.0) * 0.35 + sin(TAU * 880.0 * t) * exp(-t * 90.0) * 0.2
		_cache["ui_tick"] = _to_wav(samples, false)
	return _cache["ui_tick"]


## Rounder "tock" when a button is pressed.
static func ui_click() -> AudioStreamWAV:
	if not _cache.has("ui_click"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var n := int(RATE * 0.12)
		var samples := PackedFloat32Array()
		samples.resize(n)
		for i in n:
			var t := float(i) / RATE
			var body := sin(TAU * (520.0 - 900.0 * t) * t) * exp(-t * 38.0) * 0.55
			var tap := rng.randf_range(-1.0, 1.0) * exp(-t * 260.0) * 0.25
			samples[i] = clampf(body + tap, -1.0, 1.0)
		_cache["ui_click"] = _to_wav(samples, false)
	return _cache["ui_click"]


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
