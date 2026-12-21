extends SceneTree

const Concert = preload("res://scripts/concert_voicing.gd")
const AudioEngine = preload("res://scripts/audio_engine.gd")
const SheetParser = preload("res://scripts/sheet_parser.gd")
const MainScene = preload("res://scenes/main.tscn")

var checks: int = 0
var failures: int = 0
var engine: Node = null

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	_test_step_voicing()
	_test_live_voicing()
	await _test_audio_engine()
	await _test_left_hand_melody_inversion()
	_test_real_sheet_voicing()
	await _test_audio_separation_and_capture()
	await _test_howls_headroom_regression()
	await _test_campanella_melody_and_sample_consistency()
	await _test_main_integration()
	_test_role_buses()
	_test_tail_limits()
	_test_bass_damping()
	if engine != null:
		engine.stop_all()
		await create_timer(0.15).timeout
		engine.queue_free()
		await process_frame
	print("Concert voicing: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _test_real_sheet_voicing() -> void:
	var fixture_sheet: String = "[ts] [Yo] [YoD] [Yo] [ts] [Yo] [YoD] [Yo] [Yo] [^V] [qEy]"
	var steps: Array[Dictionary] = SheetParser.parse(fixture_sheet, true)
	Concert.voice_steps(steps)
	check(steps.size() > 8, "Concert waltz fixture parses into enough steps for regression analysis")
	if steps.size() <= 8:
		return
	var vels: Dictionary = steps[0]["voiced_velocities"]
	var roles: Dictionary = steps[0]["voice_roles"]
	check(steps[0]["notes"] == [60, 72], "Beloved Idyll step 0 is [ts]")
	check(roles.get(72, "") == "lead" and roles.get(60, "") == "bass", "[ts] assigns lead to 72 and bass to 60")
	check(int(vels.get(72, 0)) > int(vels.get(60, 0)) and int(vels.get(60, 0)) >= 90, "[ts] lead leads above a present, audible bass >= 90")
	vels = steps[1]["voiced_velocities"]
	roles = steps[1]["voice_roles"]
	check(steps[1]["notes"] == [63, 67], "Beloved Idyll step 1 is [Yo]")
	check(roles.get(63, "") == "inner" and roles.get(67, "") == "inner", "[Yo] notes are both inner voices")
	check(int(vels.get(63, 0)) >= 78 and int(vels.get(67, 127)) <= 94, "[Yo] velocities stay audible between 78 and 94")
	check(int(steps[8]["voiced_velocities"].get(63, 127)) < int(steps[7]["voiced_velocities"].get(63, 127)), "Consecutive [Yo] step 8 attenuates below step 7")
	vels = steps[2]["voiced_velocities"]
	roles = steps[2]["voice_roles"]
	check(steps[2]["notes"] == [63, 67, 75], "Beloved Idyll step 2 is [YoD]")
	check(roles.get(75, "") == "lead" and int(vels.get(75, 0)) >= 106, "[YoD] D is a lead at velocity 106 or above")
	check(roles.get(67, "") == "inner" and int(vels.get(67, 0)) >= 78 and int(vels.get(67, 127)) <= 92, "[YoD] o is inner within 78..92")
	var yod_spread: int = int(vels.get(75, 0)) - int(vels.get(67, 127))
	check(yod_spread >= 16 and yod_spread <= 32, "[YoD] lead exceeds inner cleanly within 16..32 velocity spread")
	var climax_index: int = -1
	for i: int in range(steps.size() - 1):
		if steps[i].get("token", "") == "[^V]" and steps[i + 1].get("token", "") == "[qEy]":
			climax_index = i
			break
	check(climax_index >= 0, "Climax [^V] is immediately followed by [qEy]")
	if climax_index >= 0:
		vels = steps[climax_index]["voiced_velocities"]
		roles = steps[climax_index]["voice_roles"]
		check(steps[climax_index]["notes"] == [46, 92], "Climax [^V] resolves to MIDI 46 and 92")
		check(roles.get(92, "") == "lead" and int(vels.get(92, 0)) >= 110, "Climax V is lead at velocity 110 or above")
		check(roles.get(46, "") == "bass" and int(vels.get(46, 0)) >= 98, "Climax ^ is bass at velocity 98 or above")
		vels = steps[climax_index + 1]["voiced_velocities"]
		roles = steps[climax_index + 1]["voice_roles"]
		var qey_notes: Array = steps[climax_index + 1]["notes"]
		var root_midi: int = int(qey_notes[0])
		check(roles.get(root_midi, "") == "bass" and int(vels.get(root_midi, 0)) >= 90, "[qEy] bass root receives bass role >= 90")
		var inner_audible: bool = qey_notes.size() >= 2
		for j: int in range(1, qey_notes.size()):
			var inner_m: int = int(qey_notes[j])
			inner_audible = inner_audible and roles.get(inner_m, "") == "inner" and int(vels.get(inner_m, 0)) >= 78 and int(vels.get(inner_m, 127)) <= 94
		check(inner_audible, "Every upper [qEy] accompaniment note is inner within 78..94")

func _test_audio_separation_and_capture() -> void:
	# Keep the capture deterministic: earlier routing tests intentionally leave
	# held voices active, which must not become part of this level measurement.
	if engine != null:
		engine.stop_all()
	var local_engine: Node = AudioEngine.new()
	root.add_child(local_engine)
	await process_frame
	local_engine.set_volume(100)
	local_engine.stop_all()
	local_engine.note_on(401, 75, 110, "lead")
	local_engine.note_on(402, 67, 86, "inner")
	var voices: Dictionary = local_engine.get("voices")
	var lead_drive: float = float(voices[401]["gain"]) * float(voices[401]["weight"])
	var inner_drive: float = float(voices[402]["gain"]) * float(voices[402]["weight"])
	var sep_db: float = linear_to_db(lead_drive / inner_drive)
	check(sep_db >= 3.0 and sep_db <= 6.0, "Lead voicing drive exceeds inner in a complementary 3.0..6.0 dB range")
	local_engine.stop_all()
	local_engine.set_sustain(true)
	local_engine.note_on(410, 75, 110, "lead")
	local_engine.note_on(411, 41, 96, "bass")
	local_engine.note_off(411)
	local_engine.note_on(412, 46, 96, "bass")
	voices = local_engine.get("voices")
	check(bool(voices[411]["stolen"]), "F2 released under sustain is stolen by harmonic A#2")
	check(not bool(voices[410]["stolen"]), "Held lead 75 survives bass harmonic half-pedal stealing")
	local_engine.stop_all()
	local_engine.set_sustain(true)
	var master_index: int = AudioServer.get_bus_index("Master")
	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 3.0
	var capture_index: int = AudioServer.get_bus_effect_count(master_index)
	AudioServer.add_bus_effect(master_index, capture)
	local_engine.set_volume(200)
	var rms: Array[float] = []
	var peaks: Array[float] = []
	var clipped_counts: Array[int] = []
	for case_index: int in range(3):
		local_engine.stop_all()
		await create_timer(0.2).timeout
		capture.clear_buffer()
		if case_index == 0:
			local_engine.note_on(420, 69, 110, "lead")
			local_engine.note_off(420)
		elif case_index == 1:
			local_engine.note_on(421, 69, 86, "inner")
			local_engine.note_off(421)
		else:
			local_engine.note_on(430, 46, 102, "bass")
			local_engine.note_on(431, 58, 88, "inner")
			local_engine.note_on(432, 63, 90, "inner")
			local_engine.note_on(433, 67, 92, "inner")
			local_engine.note_on(434, 92, 112, "lead")
		await create_timer(0.8).timeout
		var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
		var peak: float = 0.0
		var energy: float = 0.0
		var clipped: int = 0
		for frame: Vector2 in frames:
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			energy += frame.length_squared()
			if absf(frame.x) >= 1.0 or absf(frame.y) >= 1.0:
				clipped += 1
		rms.append(sqrt(energy / maxf(1.0, float(frames.size() * 2))))
		peaks.append(peak)
		clipped_counts.append(clipped)
		check(not frames.is_empty(), "Master capture receives audio for case %d" % case_index)
		check(peak <= db_to_linear(-0.3) + 0.001, "Live full-chain peak stays under -0.3 dBFS ceiling for case %d" % case_index)
	var captured_sep_db: float = linear_to_db(rms[0] / maxf(rms[1], 0.000001))
	var chord_crest_db: float = linear_to_db(peaks[2] / maxf(rms[2], 0.000001))
	check(peaks.size() == 3 and peaks[0] <= db_to_linear(-2.5) and peaks[1] <= db_to_linear(-4.5), "Single lead and inner notes preserve clean headroom below -2.5 / -4.5 dBFS at 100% volume")
	check(rms.size() == 3 and captured_sep_db >= 2.5 and captured_sep_db <= 6.5, "Captured lead vs inner RMS stays balanced within 2.5..6.5 dB")
	check(chord_crest_db >= 6.0, "Two-hand 5-note climax chord preserves >= 6 dB crest factor without saturation")
	check(clipped_counts.size() == 3 and clipped_counts[0] == 0 and clipped_counts[1] == 0 and clipped_counts[2] == 0, "Lead, inner, and climax Master captures have zero clipped frames")
	local_engine.stop_all()
	await create_timer(0.15).timeout
	AudioServer.remove_bus_effect(master_index, capture_index)
	local_engine.queue_free()
	await process_frame

func _test_howls_headroom_regression() -> void:
	var file: FileAccess = FileAccess.open("res://assets/library/youtube_songs.json", FileAccess.READ)
	check(file != null, "Public YouTube library opens for Howl's Moving Castle headroom regression")
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	var howl_sheet: String = ""
	if parsed is Dictionary:
		for entry: Variant in (parsed as Dictionary).get("songs", []):
			if entry is Dictionary and str((entry as Dictionary).get("id", "")) == "yt-howls-tiktok":
				howl_sheet = str((entry as Dictionary).get("sheet", ""))
				break
	var steps: Array[Dictionary] = SheetParser.parse(howl_sheet, true)
	check(steps.size() >= 24, "Howl's Moving Castle supplies a representative sustain phrase")
	if steps.size() < 24:
		return
	Concert.voice_steps(steps)
	var local_engine: Node = AudioEngine.new()
	root.add_child(local_engine)
	await process_frame
	local_engine.set_sustain(true)
	var master_index: int = AudioServer.get_bus_index("Master")
	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 4.0
	var capture_index: int = AudioServer.get_bus_effect_count(master_index)
	AudioServer.add_bus_effect(master_index, capture)
	for volume_percent: int in [48, 62, 100]:
		local_engine.stop_all()
		await create_timer(0.15).timeout
		capture.clear_buffer()
		# UI volume slider 0..100 maps to audio.set_volume(slider * 2).
		local_engine.set_volume(volume_percent * 2)
		var token: int = 8000 + volume_percent * 100
		for step_index: int in range(24):
			var st: Dictionary = steps[step_index]
			var notes: Array = st.get("notes", [])
			var vels: Dictionary = st.get("voiced_velocities", {})
			var roles: Dictionary = st.get("voice_roles", {})
			var tr_val: Variant = st.get("transposition", 0)
			var tr: int = 0 if tr_val == null else int(tr_val)
			for note: Variant in notes:
				var raw_n: int = int(note)
				var pitch: int = raw_n + tr
				if pitch >= 21 and pitch <= 108:
					local_engine.note_on(token, pitch, int(vels.get(raw_n, 108)), str(roles.get(raw_n, "")), 108)
					local_engine.note_off(token)
					token += 1
			await create_timer(0.08).timeout
		await create_timer(0.45).timeout
		var frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
		var peak: float = 0.0
		var energy: float = 0.0
		var left_energy: float = 0.0
		var right_energy: float = 0.0
		var mid_energy: float = 0.0
		var side_energy: float = 0.0
		var clipped: int = 0
		for frame: Vector2 in frames:
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			energy += frame.length_squared()
			left_energy += frame.x * frame.x
			right_energy += frame.y * frame.y
			var mid_val: float = 0.5 * (frame.x + frame.y)
			var side_val: float = 0.5 * (frame.x - frame.y)
			mid_energy += mid_val * mid_val
			side_energy += side_val * side_val
			if absf(frame.x) >= 1.0 or absf(frame.y) >= 1.0:
				clipped += 1
		var frame_count: float = maxf(1.0, float(frames.size()))
		var rms: float = sqrt(energy / maxf(1.0, float(frames.size() * 2)))
		var crest_db: float = linear_to_db(peak / maxf(rms, 0.000001))
		var lr_diff_db: float = absf(linear_to_db(sqrt(right_energy / frame_count) / maxf(sqrt(left_energy / frame_count), 0.000001)))
		var side_to_mid_db: float = linear_to_db(sqrt(side_energy / frame_count) / maxf(sqrt(mid_energy / frame_count), 0.000001))
		check(not frames.is_empty() and clipped == 0, "Howl's %d%% playback has zero clipped frames" % volume_percent)
		check(crest_db >= (11.0 if volume_percent <= 62 else 10.5), "Howl's %d%% playback preserves acoustic crest factor" % volume_percent)
		check(lr_diff_db <= 2.5, "Howl's %d%% playback keeps L/R stereo balance within 2.5 dB" % volume_percent)
		check(side_to_mid_db <= -5.0, "Howl's %d%% playback keeps Side-to-Mid <= -5.0 dB for clean 5.1/7.1 upmixing" % volume_percent)
		if volume_percent <= 62:
			check(peak < db_to_linear(-3.45), "Howl's %d%% playback stays cleanly below the -3.5 dBFS Master ceiling" % volume_percent)
	local_engine.stop_all()
	local_engine.set_reverb_preset("cathedral")
	local_engine.set_volume(200)
	await create_timer(0.15).timeout
	capture.clear_buffer()
	var cath_tok: int = 9200
	for step_index: int in range(24):
		var st_c: Dictionary = steps[step_index]
		var notes_c: Array = st_c.get("notes", [])
		var vels_c: Dictionary = st_c.get("voiced_velocities", {})
		var roles_c: Dictionary = st_c.get("voice_roles", {})
		var tr_c: int = int(st_c.get("transposition", 0)) if st_c.get("transposition", 0) != null else 0
		for note_c: Variant in notes_c:
			var raw_c: int = int(note_c)
			var pitch_c: int = raw_c + tr_c
			if pitch_c >= 21 and pitch_c <= 108:
				local_engine.note_on(cath_tok, pitch_c, int(vels_c.get(raw_c, 108)), str(roles_c.get(raw_c, "")), 108)
				local_engine.note_off(cath_tok)
				cath_tok += 1
		await create_timer(0.08).timeout
	await create_timer(0.45).timeout
	var cath_frames: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var cath_pk: float = 0.0
	var cath_energy: float = 0.0
	var cath_mid: float = 0.0
	var cath_side: float = 0.0
	var cath_clip: int = 0
	for frame_c: Vector2 in cath_frames:
		cath_pk = maxf(cath_pk, maxf(absf(frame_c.x), absf(frame_c.y)))
		cath_energy += frame_c.length_squared()
		var mc: float = 0.5 * (frame_c.x + frame_c.y)
		var sc: float = 0.5 * (frame_c.x - frame_c.y)
		cath_mid += mc * mc
		cath_side += sc * sc
		if absf(frame_c.x) >= 1.0 or absf(frame_c.y) >= 1.0:
			cath_clip += 1
	var cath_rms: float = sqrt(cath_energy / maxf(1.0, float(cath_frames.size() * 2)))
	var cath_crest: float = linear_to_db(cath_pk / maxf(cath_rms, 0.000001))
	var cath_side_mid: float = linear_to_db(sqrt(cath_side / maxf(1.0, float(cath_frames.size()))) / maxf(sqrt(cath_mid / maxf(1.0, float(cath_frames.size()))), 0.000001))
	check(cath_clip == 0 and cath_pk <= db_to_linear(-3.45) and cath_crest >= 10.5 and cath_side_mid <= -6.0, "Howl's 100% Cathedral playback preserves >=10.5 dB crest factor and <=-6.0 dB Side/Mid for 7.1 surround")
	local_engine.stop_all()
	await create_timer(0.15).timeout
	AudioServer.remove_bus_effect(master_index, capture_index)
	local_engine.queue_free()
	await process_frame

func _test_main_integration() -> void:
	root.size = Vector2i(1600, 900)
	var app: Node = MainScene.instantiate()
	root.add_child(app)
	await process_frame
	var menu: Node = app.get("menu")
	var toggle: CheckButton = menu.get("concert_voicing_toggle")
	var app_audio: Node = app.get("audio")
	check(bool(app.get("concert_voicing_enabled")) and bool(app_audio.get("concert_voicing_enabled")), "Concert voicing starts enabled in app and audio")
	check(toggle != null and toggle.text == "Peso de teclas y realce de melodía" and toggle.button_pressed, "Concert voicing menu toggle starts labeled and enabled")
	app.set("auto_enabled", false)
	app.set("user_transposition", 0)
	app.set("transposition", 0)
	var manual_keys: Array[int] = [KEY_8, KEY_T, KEY_U, KEY_O]
	for key_code: int in manual_keys:
		var down_ev: InputEventKey = InputEventKey.new()
		down_ev.keycode = key_code
		down_ev.physical_keycode = key_code
		down_ev.pressed = true
		app.call("_input", down_ev)
	var live_voices: Dictionary = app_audio.get("voices")
	var roles_by_midi: Dictionary = {}
	var buses_by_midi: Dictionary = {}
	for v_data: Variant in live_voices.values():
		var vd: Dictionary = v_data
		if not bool(vd.get("released", false)):
			var m_pitch: int = int(vd.get("midi", -1))
			roles_by_midi[m_pitch] = str(vd.get("role", ""))
			var v_player: AudioStreamPlayer = vd.get("player")
			buses_by_midi[m_pitch] = str(v_player.bus) if v_player != null else ""
	check(roles_by_midi.get(48, "") == "bass" and roles_by_midi.get(60, "") == "inner" and roles_by_midi.get(64, "") == "inner" and roles_by_midi.get(67, "") == "lead", "Manual QWERTY chord assigns bass, inner, and lead roles across separate key events")
	check(buses_by_midi.get(48, "") == "PianoBass" and buses_by_midi.get(60, "") == "PianoWarm" and buses_by_midi.get(64, "") == "PianoWarm" and buses_by_midi.get(67, "") == "PianoLead", "Manual QWERTY chord routes active voices to PianoBass, PianoWarm, and PianoLead")
	toggle.button_pressed = false
	var rerouted_plain: bool = true
	for v_data: Variant in live_voices.values():
		var vd: Dictionary = v_data
		if not bool(vd.get("released", false)):
			var v_player: AudioStreamPlayer = vd.get("player")
			if v_player == null or str(v_player.bus) != "GrandPiano" or not is_equal_approx(float(vd.get("weight", 0.0)), 1.0):
				rerouted_plain = false
	check(rerouted_plain, "Disabling UI voicing toggle immediately reroutes held manual voices to GrandPiano with unit weight")
	toggle.button_pressed = true
	for key_code: int in manual_keys:
		var up_ev: InputEventKey = InputEventKey.new()
		up_ev.keycode = key_code
		up_ev.physical_keycode = key_code
		up_ev.pressed = false
		app.call("_input", up_ev)
	app_audio.call("stop_all")
	await process_frame
	var legato_first: InputEventKey = InputEventKey.new()
	legato_first.keycode = KEY_O
	legato_first.physical_keycode = KEY_O
	legato_first.pressed = true
	app.call("_input", legato_first)
	var legato_t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - legato_t0 < 120:
		await create_timer(0.05).timeout
	var legato_second: InputEventKey = InputEventKey.new()
	legato_second.keycode = KEY_U
	legato_second.physical_keycode = KEY_U
	legato_second.pressed = true
	app.call("_input", legato_second)
	var seq_roles: Dictionary = {}
	for v_data: Variant in (app_audio.get("voices") as Dictionary).values():
		var vd: Dictionary = v_data
		if not bool(vd.get("released", false)):
			seq_roles[int(vd.get("midi", -1))] = str(vd.get("role", ""))
	check(seq_roles.get(67, "") == "lead" and seq_roles.get(64, "") == "lead", "Sequential legato notes outside the 90 ms chord window stay independent leads")
	for key_code: int in [KEY_O, KEY_U]:
		var rel_ev: InputEventKey = InputEventKey.new()
		rel_ev.keycode = key_code
		rel_ev.physical_keycode = key_code
		rel_ev.pressed = false
		app.call("_input", rel_ev)
	app_audio.call("stop_all")
	var library: Object = app.get("library")
	var songs: Array = library.get("songs")
	var song_index: int = -1
	for i: int in range(songs.size()):
		if str(songs[i].get("id", "")) == "yt-howls-tiktok":
			song_index = i
			break
	check(song_index >= 0, "Public Howl's Moving Castle (TikTok Cover) exists in app library")
	if song_index >= 0:
		app.call("_load_song", song_index)
		var app_steps: Array = app.get("steps")
		var app_voicing: Array = app.get("step_voicing")
		check(not app_steps.is_empty() and app_voicing.size() == app_steps.size() and app_voicing[0].has("voiced_velocities") and app_voicing[0].has("voice_roles") and not app_steps[0].has("voiced_velocities"), "Loading public song populates parallel step_voicing without mutating raw steps")
		var baseline_voicing: Array = (app.get("step_voicing") as Array).duplicate(true)
		app.call("set_transposition", -24)
		var transposed_voicing: Array = app.get("step_voicing")
		check(transposed_voicing != baseline_voicing, "Changing user transposition recomputes step_voicing metadata")
		app.call("set_transposition", 0)
		app.call("set_bot_enabled", true)
		check(bool(app.get("bot_enabled")), "Bot starts on loaded sheet step 0")
		await create_timer(0.35).timeout
		check(int(app.get("_bot_current_step")) >= 1, "Bot advances from step 0 to step 1")
		app.call("set_bot_enabled", false)
		check(not bool(app.get("bot_enabled")), "Bot stops cleanly after integration playback")
		app.call("_change_instrument", "church_organ")
		app.call("set_bot_enabled", true)
		var organ_uniform: bool = not (app_audio.get("voices") as Dictionary).is_empty()
		for v_data: Variant in (app_audio.get("voices") as Dictionary).values():
			var vd: Dictionary = v_data
			if int(vd.get("velocity", -1)) != 108 or not str(vd.get("role", "")).is_empty():
				organ_uniform = false
		check(organ_uniform, "Non-piano instrument keeps uniform unvoiced sheet velocities during Bot playback")
		app.call("set_bot_enabled", false)
		app_audio.call("stop_all")
		for key_code: int in manual_keys:
			var org_down: InputEventKey = InputEventKey.new()
			org_down.keycode = key_code
			org_down.physical_keycode = key_code
			org_down.pressed = true
			app.call("_input", org_down)
		var organ_live_uniform: bool = not (app_audio.get("voices") as Dictionary).is_empty()
		for v_data: Variant in (app_audio.get("voices") as Dictionary).values():
			var vd: Dictionary = v_data
			if int(vd.get("velocity", -1)) != 108 or not str(vd.get("role", "")).is_empty():
				organ_live_uniform = false
		check(organ_live_uniform, "Non-piano instrument keeps uniform unvoiced velocities on manual QWERTY chords")
		for key_code: int in manual_keys:
			var org_up: InputEventKey = InputEventKey.new()
			org_up.keycode = key_code
			org_up.physical_keycode = key_code
			org_up.pressed = false
			app.call("_input", org_up)
		app_audio.call("stop_all")
		app.call("_change_instrument", "grand_piano")
		app.set("step_index", 2)
		app.call("set_concert_voicing_enabled", true)
		app.call("set_bot_enabled", true)
		app.call("set_concert_voicing_enabled", false)
		var restored_sheet_unvoiced: bool = not (app_audio.get("voices") as Dictionary).is_empty()
		for v_data: Variant in (app_audio.get("voices") as Dictionary).values():
			var vd: Dictionary = v_data
			if not bool(vd.get("released", false)):
				if int(vd.get("velocity", -1)) != 108 or not str(vd.get("role", "")).is_empty():
					restored_sheet_unvoiced = false
		check(restored_sheet_unvoiced, "Disabling concert voicing mid-step on VP sheet restores full default velocity 108")
		app.call("set_bot_enabled", false)
		app_audio.call("stop_all")
		app.set("step_index", 2)
		app.call("set_concert_voicing_enabled", false)
		app.call("set_bot_enabled", true)
		app.call("set_concert_voicing_enabled", true)
		var sheet_roles_after_enable: Dictionary = {}
		for v_data: Variant in (app_audio.get("voices") as Dictionary).values():
			var vd: Dictionary = v_data
			if not bool(vd.get("released", false)):
				sheet_roles_after_enable[str(vd.get("role", ""))] = true
		check(sheet_roles_after_enable.has("inner") and sheet_roles_after_enable.has("lead"), "Enabling concert voicing mid-step restores precomputed inner and lead sheet roles")
		app.call("set_bot_enabled", false)
		app_audio.call("stop_all")
	toggle.button_pressed = false
	check(not bool(app.get("concert_voicing_enabled")) and not bool(app_audio.get("concert_voicing_enabled")), "UI toggle disables voicing in app and audio")
	var settings_path: String = "user://test_concert_voicing_settings.cfg"
	app.call("save_user_settings", settings_path)
	if not FileAccess.file_exists(settings_path):
		# Some sandboxed headless runners cannot write Godot's per-user data directory.
		# Keep exercising the same ConfigFile persistence path with a repo-local temporary file.
		settings_path = "res://test_concert_voicing_settings.cfg"
		app.call("save_user_settings", settings_path)
	check(FileAccess.file_exists(settings_path), "Temporary concert voicing settings file is written")
	app.call("set_concert_voicing_enabled", true)
	var loaded: bool = bool(app.call("load_user_settings", settings_path))
	menu = app.get("menu")
	toggle = menu.get("concert_voicing_toggle")
	app_audio = app.get("audio")
	check(loaded and not bool(app.get("concert_voicing_enabled")) and not bool(app_audio.get("concert_voicing_enabled")) and not toggle.button_pressed, "Settings reload restores persisted disabled concert voicing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	app_audio.call("stop_all")
	app.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	await process_frame

func _test_step_voicing() -> void:
	var steps: Array[Dictionary] = [
		{"notes": [60, 64, 67], "transposition": 12, "velocities": {60: 91, 67: 119}},
		{"notes": [60, 64, 67], "transposition": null},
		{"notes": [60, 64, 67], "transposition": 12},
	]
	for i: int in range(7):
		steps.append({"notes": [84, 88, 91], "transposition": 0})
	Concert.voice_steps(steps)
	var first: Dictionary = steps[0]
	var first_velocities: Dictionary = first["voiced_velocities"]
	var first_roles: Dictionary = first["voice_roles"]
	check(first_velocities.has(60) and first_velocities.has(64) and first_velocities.has(67), "Step velocities use raw note keys under transposition")
	check(not first_velocities.has(72) and not first_roles.has(72), "Transposed pitches are not used as metadata keys")
	check(first_velocities[60] == 91 and first_velocities[67] == 119, "Explicit velocities override generated values by raw note")
	var comparison_steps: Array[Dictionary] = []
	for step: Dictionary in steps:
		var copy: Dictionary = step.duplicate(true)
		copy.erase("velocities")
		comparison_steps.append(copy)
	Concert.voice_steps(comparison_steps)
	check(first_roles == comparison_steps[0]["voice_roles"], "Explicit velocity changes preserve generated voice roles")
	check(steps[1]["voiced_velocities"].has(67) and steps[1]["voice_roles"].has(67), "Null transposition is treated as zero")
	var accompaniment: Array[Dictionary] = []
	for i: int in range(7):
		accompaniment.append({"notes": [84, 88, 91]})
	accompaniment.append({"notes": [60, 64, 67]})
	accompaniment.append({"notes": [60, 64, 67]})
	for i: int in range(7):
		accompaniment.append({"notes": [84, 88, 91]})
	Concert.voice_steps(accompaniment)
	var repeated_before: Dictionary = accompaniment[7]["voiced_velocities"]
	var repeated_after: Dictionary = accompaniment[8]["voiced_velocities"]
	check(int(repeated_after[67]) < int(repeated_before[67]), "Repeated accompaniment receives contextual attenuation")
	var phrase_mid: Array[Dictionary] = [{"notes": [64]}, {"notes": [64]}, {"notes": [64]}, {"notes": [64]}, {"notes": [58]}]
	var voiced_base: Array[Dictionary] = Concert.build_step_voicing(phrase_mid, 0)
	var voiced_down: Array[Dictionary] = Concert.build_step_voicing(phrase_mid, -12)
	check(voiced_base[4]["voice_roles"].get(58, "") == Concert.ROLE_LEAD and voiced_down[4]["voice_roles"].get(58, "") == Concert.ROLE_BASS, "Downward extra transposition reclassifies note crossing bass threshold")
	var overflow_chord: Array[Dictionary] = [{"notes": [60, 102], "transposition": 0}]
	var voiced_overflow: Array[Dictionary] = Concert.build_step_voicing(overflow_chord, 12)
	check(voiced_overflow[0]["voice_roles"].get(60, "") == Concert.ROLE_LEAD and not voiced_overflow[0]["voice_roles"].has(102), "Out-of-range transposed notes do not steal lead role from highest playable note")
	var repeated_solo_melody: Array[Dictionary] = [
		{"notes": [60, 64, 67]},
		{"notes": [60, 64, 67]},
		{"notes": [84]},
		{"notes": [84]},
		{"notes": [84]},
		{"notes": [59, 62, 65]},
		{"notes": [60, 64, 67]},
	]
	var voiced_repeated: Array[Dictionary] = Concert.build_step_voicing(repeated_solo_melody)
	check(voiced_repeated[0]["voice_roles"].get(67, "") == Concert.ROLE_INNER and voiced_repeated[1]["voice_roles"].get(67, "") == Concert.ROLE_INNER and voiced_repeated[2]["voice_roles"].get(84, "") == Concert.ROLE_LEAD and voiced_repeated[5]["voice_roles"].get(65, "") == Concert.ROLE_INNER and voiced_repeated[6]["voice_roles"].get(67, "") == Concert.ROLE_INNER, "Repeated high solo melody preserves inner role on adjacent accompaniment chords")

func _test_live_voicing() -> void:
	var empty: Dictionary = Concert.voice_live_chord([])
	check((empty["velocities"] as Dictionary).is_empty() and (empty["roles"] as Dictionary).is_empty(), "Empty live chord returns empty maps")
	var singleton: Dictionary = Concert.voice_live_chord([48], 110)
	check(singleton["velocities"][48] == 110 and singleton["roles"][48] == Concert.ROLE_BASS, "Singleton live bass keeps base velocity and bass role")
	var live: Dictionary = Concert.voice_live_chord([67, 48, 64, 67], 108)
	var velocities: Dictionary = live["velocities"]
	var roles: Dictionary = live["roles"]
	check(velocities.size() == 3 and roles.size() == 3, "Live chord deduplicates repeated pitches")
	check(roles[48] == Concert.ROLE_BASS and roles[64] == Concert.ROLE_INNER and roles[67] == Concert.ROLE_LEAD, "Live chord assigns bass, inner, and lead roles")

func _test_left_hand_melody_inversion() -> void:
	var inversion_steps: Array[Dictionary] = [
		{"notes": [50, 55, 62, 65, 67]},
		{"notes": [43, 53]},
		{"notes": [55, 62, 65, 67]},
		{"notes": [55, 56, 62, 65, 67]},
		{"notes": [48, 54]},
		{"notes": [60, 63, 67]},
		{"notes": [60, 63, 67]},
		{"notes": [43, 55]},
	]
	var voiced: Array[Dictionary] = Concert.build_step_voicing(inversion_steps)
	var left_leads: Array[Vector2i] = [Vector2i(0, 55), Vector2i(1, 53), Vector2i(2, 55), Vector2i(3, 56), Vector2i(4, 54), Vector2i(7, 55)]
	for entry: Vector2i in left_leads:
		var velocities: Dictionary = voiced[entry.x]["voiced_velocities"]
		var roles: Dictionary = voiced[entry.x]["voice_roles"]
		check(roles.get(entry.y, "") == Concert.ROLE_LEAD and int(velocities.get(entry.y, 0)) >= 107, "Inverted texture promotes left-hand melody note %d" % entry.y)
	var support_basses: Array[Vector2i] = [Vector2i(0, 50), Vector2i(1, 43), Vector2i(4, 48), Vector2i(7, 43)]
	for entry: Vector2i in support_basses:
		var velocities: Dictionary = voiced[entry.x]["voiced_velocities"]
		var roles: Dictionary = voiced[entry.x]["voice_roles"]
		check(roles.get(entry.y, "") == Concert.ROLE_BASS and int(velocities.get(entry.y, 0)) >= 90 and int(velocities.get(entry.y, 0)) <= 98, "Deep support note %d remains subordinate bass" % entry.y)
	for step_index: int in [0, 2, 3, 5, 6]:
		var velocities: Dictionary = voiced[step_index]["voiced_velocities"]
		var roles: Dictionary = voiced[step_index]["voice_roles"]
		for pitch: int in inversion_steps[step_index]["notes"]:
			if pitch >= 60:
				check(roles.get(pitch, "") == Concert.ROLE_INNER and int(velocities.get(pitch, 127)) <= 85, "Upper accompaniment note %d stays warm and subdued" % pitch)
	check(int(voiced[6]["voiced_velocities"].get(67, 127)) < int(voiced[5]["voiced_velocities"].get(67, 0)), "Repeated right-hand accompaniment attenuates in inversion mode")
	check(int(voiced[0]["voiced_velocities"].get(55, 0)) - int(voiced[0]["voiced_velocities"].get(67, 127)) >= 22, "Left-hand melody leads upper accompaniment by at least 22 velocity points")

	var final_duet: Array[Dictionary] = [
		{"notes": [55]}, {"notes": [64, 67]}, {"notes": [64, 67]}, {"notes": [60]},
		{"notes": [64, 67]}, {"notes": [64, 67]}, {"notes": [55]},
	]
	var final_voiced: Array[Dictionary] = Concert.build_step_voicing(final_duet)
	for step_index: int in [0, 3, 6]:
		var melody_pitch: int = int(final_duet[step_index]["notes"][0])
		check(final_voiced[step_index]["voice_roles"].get(melody_pitch, "") == Concert.ROLE_LEAD and int(final_voiced[step_index]["voiced_velocities"].get(melody_pitch, 0)) >= 107, "Final Duet left-hand melody remains lead")
	for step_index: int in [1, 2, 4, 5]:
		for pitch: int in [64, 67]:
			check(final_voiced[step_index]["voice_roles"].get(pitch, "") == Concert.ROLE_INNER and int(final_voiced[step_index]["voiced_velocities"].get(pitch, 127)) <= 85, "Final Duet right-hand ostinato remains inner")

	var moving_octaves: Array[Dictionary] = [
		{"notes": [60, 67, 72, 76, 84, 88]}, {"notes": [48, 60]}, {"notes": [52, 64]}, {"notes": [55, 67]}, {"notes": [59, 71]},
	]
	var octave_voiced: Array[Dictionary] = Concert.build_step_voicing(moving_octaves)
	for step_index: int in range(1, 5):
		var octave_top: int = int(moving_octaves[step_index]["notes"][1])
		check(octave_voiced[step_index]["voice_roles"].get(octave_top, "") == Concert.ROLE_LEAD, "Moving octave top %d remains melodic after high chord" % octave_top)

	if engine == null:
		return
	engine.stop_all()
	engine.concert_voicing_enabled = true
	for pitch: int in inversion_steps[0]["notes"]:
		var role: String = str(voiced[0]["voice_roles"].get(pitch, ""))
		var velocity: int = int(voiced[0]["voiced_velocities"].get(pitch, 0))
		engine.note_on(900 + pitch, pitch, velocity, role)
	var voices: Dictionary = engine.voices
	check((voices[955]["player"] as AudioStreamPlayer).bus == "PianoLead", "Left-hand melody routes to PianoLead")
	check((voices[962]["player"] as AudioStreamPlayer).bus == "PianoWarm" and (voices[965]["player"] as AudioStreamPlayer).bus == "PianoWarm" and (voices[967]["player"] as AudioStreamPlayer).bus == "PianoWarm", "Right-hand accompaniment routes to PianoWarm")
	check((voices[950]["player"] as AudioStreamPlayer).bus == "PianoBass", "Left-hand support routes to PianoBass")
	var lead_drive: float = float(voices[955]["gain"]) * float(voices[955]["weight"])
	var right_drive: float = float(voices[967]["gain"]) * float(voices[967]["weight"])
	check(linear_to_db(lead_drive / right_drive) >= 3.5, "Left-hand melody drive exceeds right-hand accompaniment by at least 3.5 dB")
	check(is_equal_approx(engine._calculate_release_time(53, true, "lead"), engine.SUSTAIN_RELEASE_TREBLE), "Low lead uses treble sustain release")
	engine.stop_all()
	await process_frame

func _test_audio_engine() -> void:
	engine = AudioEngine.new()
	root.add_child(engine)
	await process_frame
	engine.stop_all()
	engine.concert_voicing_enabled = true
	engine.note_on(101, 72, 108, "lead")
	var lead: Dictionary = engine.voices[101]
	var lead_bloom: float = 1.0 + 0.04 * clampf(float(72 - 60) / 30.0, 0.0, 1.0)
	var expected_lead_weight: float = clampf(lead_bloom * pow(108.0 / 108.0, 0.20), 0.94, 1.06)
	var expected_gain: float = pow(108.0 / 127.0, 1.15) * engine.SAMPLE_GAIN * 1.0
	check(is_equal_approx(float(lead["gain"]), expected_gain), "Voice gain stores exact velocity curve separately from role weight")
	check(is_equal_approx(float(lead["weight"]), expected_lead_weight), "Lead role weight is stored separately")
	check(is_equal_approx((lead["player"] as AudioStreamPlayer).volume_linear, expected_gain * expected_lead_weight * float(lead["norm"]) * engine.master_volume), "Player level multiplies gain, role weight, normalization, and master volume")
	engine.note_on(102, 48, 90, "bass")
	check((engine.voices[102]["player"] as AudioStreamPlayer).bus == "PianoBass", "Explicit bass routes to bass bus")
	engine.note_on(103, 64, 90, "inner")
	check((engine.voices[103]["player"] as AudioStreamPlayer).bus == "PianoWarm", "Explicit inner routes to warm bus")
	engine.concert_voicing_enabled = false
	check((engine.voices[102]["player"] as AudioStreamPlayer).bus == "GrandPiano" and is_equal_approx(float(engine.voices[102]["weight"]), 1.0) and str(engine.voices[102]["role"]).is_empty(), "Disabling concert voicing immediately reroutes and unweights already-held voices")
	engine.note_on(104, 60, 108, "lead")
	check(str(engine.voices[104]["role"]).is_empty() and (engine.voices[104]["player"] as AudioStreamPlayer).bus == "GrandPiano", "Disabled concert voicing uses plain piano route")
	engine.concert_voicing_enabled = true
	check((engine.voices[102]["player"] as AudioStreamPlayer).bus == "PianoBass" and (engine.voices[103]["player"] as AudioStreamPlayer).bus == "PianoWarm", "Re-enabling concert voicing restores role buses on held piano voices")
	engine.current_instrument = "church_organ"
	engine.note_on(105, 60, 108, "lead")
	check(str(engine.voices[105]["role"]).is_empty() and (engine.voices[105]["player"] as AudioStreamPlayer).bus == "GrandPiano", "Non-piano instrument bypasses role voicing")
	engine.current_instrument = "grand_piano"
	check(is_equal_approx(engine._calculate_release_time(45, true, "bass"), engine.SUSTAIN_RELEASE_BASS), "Bass pitch uses bass sustain release")
	check(is_equal_approx(engine._calculate_release_time(60, true, "bass"), engine.SUSTAIN_RELEASE_TREBLE), "Bass role on MIDI 60 follows the pitch-based treble release")
	check(is_equal_approx(engine._calculate_release_time(60, true, "inner"), engine.INNER_SUSTAIN_RELEASE), "Inner role uses capped sustain tail")
	check(is_equal_approx(engine._calculate_release_time(60, true, "lead"), engine.SUSTAIN_RELEASE_TREBLE), "Lead role keeps treble sustain release")

func _test_role_buses() -> void:
	var piano_index: int = AudioServer.get_bus_index("GrandPiano")
	check(piano_index >= 0, "GrandPiano bus exists after engine setup")
	var bus_count_before: int = AudioServer.bus_count
	engine._setup_bus()
	engine._setup_bus()
	check(AudioServer.bus_count == bus_count_before, "Existing bus setup is idempotent")
	var warm_index: int = AudioServer.get_bus_index("PianoWarm")
	if warm_index >= 0:
		AudioServer.remove_bus(warm_index)
	engine._setup_bus()
	check(AudioServer.get_bus_index("PianoWarm") >= 0, "Role setup recreates a missing bus when GrandPiano exists")
	check(AudioServer.get_bus_index("PianoLead") >= 0 and AudioServer.get_bus_index("PianoBass") >= 0, "All role buses are available")

func _test_tail_limits() -> void:
	engine.stop_all()
	engine.concert_voicing_enabled = true
	engine.current_instrument = "grand_piano"
	var tokens: Array[int] = [90, 10, 80, 20, 70, 30, 60, 40, 50]
	for i: int in range(tokens.size()):
		engine.note_on(tokens[i], 60 + i, 90, "inner")
	for token: int in tokens:
		engine.note_off(token)
	engine.note_on(200, 75, 90, "inner")
	check(bool(engine.voices[90]["stolen"]), "Inner tail cap steals oldest voice order despite nonmonotonic tokens")
	check(not bool(engine.voices[10]["stolen"]), "Inner tail cap does not steal the numerically smallest token")
	engine.stop_all()


func _test_bass_damping() -> void:
	engine.stop_all()
	engine.note_on(301, 36, 108, "bass")
	engine.note_off(301)
	engine.note_on(302, 48, 108, "bass")
	check(not bool(engine.voices[301]["stolen"]), "Explicit bass preserves a released octave of the same pitch class")
	engine.note_on(303, 38, 108, "bass")
	check(bool(engine.voices[301]["stolen"]), "Explicit bass damps a released different pitch class")
	check(not bool(engine.voices[302]["stolen"]), "Harmonic damping preserves held bass notes")
	engine.stop_all()
	engine.note_on(304, 36, 108, "bass")
	engine.note_off(304)
	engine.note_on(305, 38, 108)
	check(not bool(engine.voices[304]["stolen"]), "Inferred bass does not trigger explicit harmonic damping")
	engine.stop_all()


func _test_campanella_melody_and_sample_consistency() -> void:
	var bell_fixture: String = "D Z S Z a Z p Z O Z D Z S Z a Z"
	var camp_steps: Array[Dictionary] = SheetParser.parse(bell_fixture, true)
	Concert.voice_steps(camp_steps)
	var melody_kept_lead: bool = true
	for idx: int in [0, 2, 4, 6, 8, 10, 12, 14]:
		var st: Dictionary = camp_steps[idx]
		var top_note: int = int((st["notes"] as Array).max())
		var roles: Dictionary = st["voice_roles"]
		var vels: Dictionary = st["voiced_velocities"]
		if roles.get(top_note, "") != Concert.ROLE_LEAD or int(vels.get(top_note, 0)) < 104:
			melody_kept_lead = false
	check(melody_kept_lead, "Alternating melody notes beneath Z bell pedal keep lead role >= 104")
	var z_step: Dictionary = camp_steps[1]
	check(z_step["voice_roles"].get(87, "") == Concert.ROLE_LEAD and int(z_step["voiced_velocities"].get(87, 127)) <= 104, "Repeated bell pedal Z stays lead with leggiero velocity <= 104")

	var octaves_fixture: String = "[SL] Z [ak] Z [Pj] Z [OH] Z [IG] Z [uf] Z L [wEYD]"
	var god_steps: Array[Dictionary] = SheetParser.parse(octaves_fixture, true)
	Concert.voice_steps(god_steps)
	var run_kept_lead: bool = true
	for idx: int in [0, 2, 4, 6, 8, 10, 12, 13]:
		var st: Dictionary = god_steps[idx]
		var top_note: int = int((st["notes"] as Array).max())
		var roles: Dictionary = st["voice_roles"]
		var vels: Dictionary = st["voiced_velocities"]
		if roles.get(top_note, "") != Concert.ROLE_LEAD or int(vels.get(top_note, 0)) < 104:
			run_kept_lead = false
	check(run_kept_lead, "Descending octaves, pickup L, and tonic [wEYD] preserve lead >= 104")
	var sl_roles: Dictionary = god_steps[0]["voice_roles"]
	check(sl_roles.get(73, "") != Concert.ROLE_BASS, "High right-hand octave [SL] keeps C#5 thumb out of bass role")
	var cap_engine: Node = AudioEngine.new()
	root.add_child(cap_engine)
	await process_frame
	cap_engine.set_sustain(true)
	cap_engine.set_volume(160)
	var master_idx: int = AudioServer.get_bus_index("Master")
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 3.0
	var cap_idx: int = AudioServer.get_bus_effect_count(master_idx)
	AudioServer.add_bus_effect(master_idx, cap)
	var rms_dbs: Array[float] = []
	for probe_i: int in range(3):
		var midi_list: Array[int] = [71, 75, 87]
		var midi: int = midi_list[probe_i]
		cap_engine.stop_all()
		await create_timer(0.15).timeout
		cap.clear_buffer()
		cap_engine.note_on(600 + probe_i, midi, 108, "lead")
		cap_engine.note_off(600 + probe_i)
		await create_timer(0.45).timeout
		var frames: PackedVector2Array = cap.get_buffer(cap.get_frames_available())
		var energy: float = 0.0
		for frame: Vector2 in frames:
			energy += frame.length_squared()
		var rms: float = sqrt(energy / maxf(1.0, float(frames.size() * 2)))
		check(rms >= db_to_linear(-24.0), "Captured lead MIDI %d stays clearly audible above -24 dBFS" % midi)
		rms_dbs.append(linear_to_db(maxf(0.00001, rms)))
	var max_db: float = maxf(rms_dbs[0], maxf(rms_dbs[1], rms_dbs[2]))
	var min_db: float = minf(rms_dbs[0], minf(rms_dbs[1], rms_dbs[2]))
	check(max_db - min_db <= 4.0, "Lead notes across C5/Ds5/Ds6 sample banks stay within 4.0 dB RMS spread")
	cap_engine.stop_all()
	await create_timer(0.15).timeout
	AudioServer.remove_bus_effect(master_idx, cap_idx)
	cap_engine.queue_free()
	await process_frame
