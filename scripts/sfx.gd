class_name Sfx
## All sound is synthesised at startup: no audio files in the project.

const RATE := 22050
static var _streams: Dictionary = {}
static var _pool: Array[AudioStreamPlayer] = []
static var _next := 0
static var _music: AudioStreamPlayer = null
static var _crowd: AudioStreamPlayer = null


static func setup(parent: Node) -> void:
	_pool.clear()
	_streams["kick"] = _tone(0.07, 190.0, 70.0, 0.9, 0.35, 0.5)
	_streams["pass"] = _tone(0.05, 340.0, 200.0, 0.5, 0.05, 0.5)
	_streams["shot"] = _tone(0.18, 300.0, 70.0, 1.0, 0.45, 0.5)
	_streams["tackle"] = _tone(0.16, 130.0, 50.0, 1.0, 0.7, 0.5)
	_streams["bonk"] = _tone(0.22, 520.0, 90.0, 0.9, 0.2, 0.25)
	_streams["bumper"] = _tone(0.12, 500.0, 900.0, 0.6, 0.0, 0.5)
	_streams["wall"] = _tone(0.05, 120.0, 90.0, 0.5, 0.3, 0.5)
	_streams["whistle"] = _whistle()
	_streams["goal"] = _goal()
	_streams["boom"] = _tone(0.5, 110.0, 25.0, 1.0, 0.95, 0.5)
	_streams["pickup"] = _arp([523.0, 659.0, 784.0, 1047.0], 0.05, 0.5)
	_streams["perfect"] = _arp([880.0, 1319.0], 0.06, 0.5)
	_streams["comet"] = _tone(0.8, 120.0, 1500.0, 1.0, 0.3, 0.35)
	_streams["save"] = _tone(0.12, 240.0, 460.0, 0.7, 0.15, 0.5)
	_streams["freeze"] = _arp([1568.0, 1319.0, 1047.0, 1319.0], 0.04, 0.4)
	_streams["spring"] = _tone(0.25, 200.0, 1100.0, 0.7, 0.0, 0.5)
	_streams["soda"] = _arp([392.0, 523.0, 659.0, 784.0, 1047.0], 0.04, 0.5)
	_streams["blip"] = _tone(0.04, 880.0, 880.0, 0.4, 0.0, 0.5)
	_streams["ok"] = _arp([660.0, 990.0], 0.05, 0.45)
	for i in 10:
		var p := AudioStreamPlayer.new()
		parent.add_child(p)
		_pool.append(p)
	_crowd = AudioStreamPlayer.new()
	_crowd.stream = _crowd_loop()
	_crowd.volume_db = -22.0
	parent.add_child(_crowd)
	_music = AudioStreamPlayer.new()
	_music.stream = _song()
	_music.volume_db = -13.0
	parent.add_child(_music)


static func play(name: String, db := 0.0) -> void:
	if _pool.is_empty() or not _streams.has(name):
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[name]
	p.volume_db = db - 4.0
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()


static func music(on: bool) -> void:
	if _music == null:
		return
	if on and not _music.playing:
		_music.play()
	elif not on:
		_music.stop()


static func crowd(on: bool, hype := false) -> void:
	if _crowd == null:
		return
	_crowd.volume_db = -11.0 if hype else -22.0
	if on and not _crowd.playing:
		_crowd.play()
	elif not on:
		_crowd.stop()


static func _wav(samples: PackedFloat32Array, rate := RATE, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w


## Square-wave sweep mixed with crushed noise.
static func _tone(len_s: float, f0: float, f1: float, vol: float, noise: float, duty: float) -> AudioStreamWAV:
	var n := int(len_s * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var held := 0.0
	for i in n:
		var t := float(i) / n
		ph = fmod(ph + lerpf(f0, f1, t) / RATE, 1.0)
		if i % 4 == 0:
			held = randf_range(-1.0, 1.0)
		var sq := 1.0 if ph < duty else -1.0
		s[i] = (sq * (1.0 - noise) + held * noise) * vol * pow(1.0 - t, 1.4) * 0.6
	return _wav(s)


static func _arp(notes: Array, step: float, vol: float) -> AudioStreamWAV:
	var per := int(step * RATE)
	var s := PackedFloat32Array()
	s.resize(per * notes.size())
	var ph := 0.0
	for j in notes.size():
		var f: float = notes[j]
		for i in per:
			ph = fmod(ph + f / RATE, 1.0)
			s[j * per + i] = (0.5 if ph < 0.5 else -0.5) * vol * (1.0 - float(i) / per * 0.6)
	return _wav(s)


static func _whistle() -> AudioStreamWAV:
	var n := int(0.4 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph = fmod(ph + (2100.0 + sin(t * 180.0) * 130.0) / RATE, 1.0)
		var env := minf(1.0, (0.4 - t) * 12.0)
		s[i] = (0.35 if ph < 0.5 else -0.35) * env
	return _wav(s)


static func _goal() -> AudioStreamWAV:
	var n := int(1.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	var fan := [523.0, 659.0, 784.0, 1047.0, 784.0, 1047.0, 1319.0, 1319.0]
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		low += (randf_range(-1.0, 1.0) - low) * 0.22
		var f: float = fan[mini(int(float(i) / RATE / 0.09), fan.size() - 1)]
		ph = fmod(ph + f / RATE, 1.0)
		var lead := (0.28 if ph < 0.5 else -0.28) * (1.0 if float(i) / RATE < 0.72 else 0.0)
		s[i] = lead + low * 1.2 * sin(t * PI)
	return _wav(s)


static func _crowd_loop() -> AudioStreamWAV:
	var n := int(1.6 * 11025)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	for i in n:
		low += (randf_range(-1.0, 1.0) - low) * 0.09
		s[i] = low * 1.6
	return _wav(s, 11025, true)


static func _note_hz(semi: int) -> float:
	return 220.0 * pow(2.0, semi / 12.0)


## An original eight-bar chiptune loop built from three voices.
static func _song() -> AudioStreamWAV:
	var rate := 16000
	var step := 0.105
	var per := int(step * rate)
	# Bass roots per bar, in semitones from A3.
	var roots := [-12, -12, -16, -16, -19, -19, -14, -10]
	# Lead: 16 steps per bar, -99 = rest.
	var r := -99
	var lead := [
		12, r, 12, 15, r, 12, 19, r, 17, r, 15, 12, r, 10, 12, r,
		12, r, 12, 15, r, 17, 19, r, 22, r, 19, 17, r, 15, 17, r,
		8, r, 8, 12, r, 8, 15, r, 13, r, 12, 8, r, 7, 8, r,
		8, r, 12, 15, r, 17, 15, r, 12, r, 10, 8, r, 10, 12, r,
		5, r, 5, 8, r, 5, 12, r, 10, r, 8, 5, r, 3, 5, r,
		5, r, 8, 12, r, 15, 12, r, 17, r, 15, 12, r, 8, 10, r,
		10, r, 10, 14, r, 10, 17, r, 15, r, 14, 10, r, 8, 10, r,
		14, r, 17, 14, r, 19, 17, r, 22, r, 19, 17, 22, r, 24, r,
	]
	var total := per * lead.size()
	var s := PackedFloat32Array()
	s.resize(total)
	var ph_l := 0.0
	var ph_b := 0.0
	var noise := 0.0
	for st in lead.size():
		var bar := st / 16
		var beat := st % 16
		var root: int = roots[bar]
		var bass_note: int = root + (12 if beat % 4 == 2 else 0)
		var fb := _note_hz(bass_note)
		var ln: int = lead[st]
		var fl := 0.0 if ln == r else _note_hz(ln)
		var hat := st % 2 == 0
		var kick := beat % 8 == 0
		var snare := beat % 8 == 4
		for i in per:
			var a := float(i) / per
			var v := 0.0
			ph_b = fmod(ph_b + fb / rate, 1.0)
			v += (1.0 if ph_b < 0.5 else -1.0) * 0.24 * (1.0 - a * 0.5)
			if fl > 0.0:
				ph_l = fmod(ph_l + fl / rate, 1.0)
				v += (1.0 if ph_l < 0.25 else -1.0) * 0.2 * (1.0 - a * 0.7)
			if i % 3 == 0:
				noise = randf_range(-1.0, 1.0)
			if hat and a < 0.25:
				v += noise * 0.07
			if snare and a < 0.7:
				v += noise * 0.22 * (1.0 - a)
			if kick and a < 0.5:
				v += sin(float(i) / rate * TAU * (120.0 - a * 140.0)) * 0.42 * (1.0 - a * 2.0)
			s[st * per + i] = v
	return _wav(s, rate, true)
