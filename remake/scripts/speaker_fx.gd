class_name SpeakerFx
extends RefCounted
## The original's PC-speaker effects (EMPIRE.MUS, reveng ge/docs/format_music.md; data exported to
## data/sounds/speaker_fx.json by reveng ge/tools/speaker_fx_json.py). A sound index above 0x80 plays effect
## 0x100 - n (20C2:0019 -> 2FCC:007B): the items' sound 255 is effect 1. Each effect is a list of
## [freq Hz, ticks, slope] records run by the speaker ISR (395C:00C6) at 1000.15 Hz (PIT divisor 0x4A9,
## 395C:00B1). Rendered as a plain square wave, like DebugTools.speaker_tone.

const PATH := "res://data/sounds/speaker_fx.json"
const TICK_HZ := 1193182.0 / 0x4A9
const MIX_RATE := 22050
const AMP := 0.25  # as DebugTools.speaker_tone

static var _bank := {}
static var _streams := {}


static func _load() -> void:
	if not _bank.is_empty():
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_warning("SpeakerFx: %s missing" % PATH)
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		_bank = d.get("effects", {})


static func has(id: int) -> bool:
	_load()
	return _bank.has(str(id))


## The speaker tone of every ISR tick (Hz, 0 = speaker off), as 395C:00C6 runs it. Per tick: freq 0
## switches the speaker off (00D4); otherwise the tone becomes 0x1234DD / freq (skipped for freq <= 0x12,
## the old tone keeps sounding, 010C) and freq += slope as 8.8 fixed point, the fraction kept in
## cs:[0x1CE] (00DC..0102). Then the record's tick count: 0 loads the next record (0xFFFF ends the effect,
## 0184), else it counts down (0159), so a record lasts ticks + 1 interrupts.
static func freqs(id: int) -> PackedFloat32Array:
	_load()
	var out := PackedFloat32Array()
	var recs: Array = _bank.get(str(id), [])
	if recs.is_empty():
		return out
	var idx := 0
	var freq := int(recs[0][0])
	var cnt := int(recs[0][1])
	var slope := int(recs[0][2])
	var frac := 0
	var tone := 0.0
	var on := false
	while true:
		if freq == 0:
			on = false
		else:
			var old := freq
			var acc := ((freq << 8) | frac) + slope  # add ax, slope / adc dx, sign (24 bits used)
			acc &= 0xFFFFFF
			frac = acc & 0xFF
			freq = (acc >> 8) & 0xFFFF
			if old > 0x12:
				tone = 1193182.0 / float(0x1234DD / old)
				on = true
		out.append(tone if on else 0.0)
		if cnt == 0:
			idx += 1
			if idx >= recs.size():
				break
			freq = int(recs[idx][0])
			cnt = int(recs[idx][1])
			slope = int(recs[idx][2])
			frac = 0
		else:
			cnt -= 1
	return out


## Effect `id` as a 16-bit mono square wave (cached).
static func stream(id: int) -> AudioStreamWAV:
	if _streams.has(id):
		return _streams[id]
	var fr := freqs(id)
	if fr.is_empty():
		return null
	var n := int(fr.size() * MIX_RATE / TICK_HZ)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var phase := 0.0
	var hi := int(AMP * 32767.0)
	for i in n:
		var f := fr[mini(int(i * TICK_HZ / MIX_RATE), fr.size() - 1)]
		var v := 0
		if f > 0.0:
			phase = fmod(phase + f / MIX_RATE, 1.0)
			v = hi if phase < 0.5 else -hi
		pcm.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = pcm
	_streams[id] = s
	return s
