extends RefCounted
class_name Sound

const RATE := 22050

static func bell() -> AudioStreamWAV:
	return _make(1.2, func(t: float) -> float:
		return (sin(TAU * 880 * t) + 0.5 * sin(TAU * 2217 * t)) * exp(-4 * t) * 0.4)

static func hammer() -> AudioStreamWAV:
	return _make(0.3, func(t: float) -> float:
		return (sin(TAU * 140 * t) * exp(-18 * t) + randf_range(-0.5, 0.5) * exp(-60 * t)) * 0.7)

static func _make(length: float, wave: Callable) -> AudioStreamWAV:
	var count := int(length * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var v: float = wave.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

# ติ๊กเบาๆ บอกจังหวะที่ต้องการ
static func tick() -> AudioStreamWAV:
	return _make(0.08, func(t: float) -> float:
		return sin(TAU * 1600 * t) * exp(-70 * t) * 0.35)
