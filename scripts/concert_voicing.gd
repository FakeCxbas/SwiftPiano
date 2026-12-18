class_name ConcertVoicing
extends RefCounted

const ROLE_LEAD: String = "lead"
const ROLE_BASS: String = "bass"
const ROLE_INNER: String = "inner"


static func build_step_voicing(steps: Array[Dictionary], extra_transposition: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var metadata: Array[Dictionary] = []
	for step: Dictionary in steps:
		var transpose_value: Variant = step.get("transposition", 0)
		var transposition: int = (0 if transpose_value == null else int(transpose_value)) + extra_transposition
		var candidates: Array[int] = []
		for raw_note: Variant in step.get("notes", []):
			candidates.append(int(raw_note))
		candidates.sort()
		var raw_sorted: Array[int] = []
		var effective: Array[int] = []
		for raw_note: int in candidates:
			var p: int = raw_note + transposition
			if p >= 21 and p <= 108:
				raw_sorted.append(raw_note)
				effective.append(p)
		metadata.append({
			"raw_sorted": raw_sorted,
			"pitches": effective,
			"top": effective[-1] if not effective.is_empty() else -1,
			"count": effective.size(),
		})

	for i: int in range(steps.size()):
		var raw_sorted: Array[int] = metadata[i]["raw_sorted"]
		var pitches: Array[int] = metadata[i]["pitches"]
		var k: int = pitches.size()
		var velocities: Dictionary = {}
		var roles: Dictionary = {}
		if k > 0:
			var top: int = pitches[k - 1]
			var window_tops: Array[int] = []
			var solo_top_counts: Dictionary = {}
			var bounces_by_pitch: Dictionary = {}
			var lower_distinct_by_pitch: Dictionary = {}
			var prev_valid_top: int = -1
			var prev_valid_count: int = 0
			for neighbor: int in range(maxi(0, i - 6), mini(steps.size(), i + 7)):
				var neighbor_pitches: Array[int] = metadata[neighbor]["pitches"]
				if neighbor_pitches.is_empty():
					continue
				var nt: int = int(metadata[neighbor]["top"])
				var nc: int = int(metadata[neighbor]["count"])
				window_tops.append(nt)
				if nc == 1:
					solo_top_counts[nt] = int(solo_top_counts.get(nt, 0)) + 1
				if prev_valid_top >= 0:
					if prev_valid_count == 1 and prev_valid_top >= 78 and nt <= prev_valid_top - 5:
						bounces_by_pitch[prev_valid_top] = int(bounces_by_pitch.get(prev_valid_top, 0)) + 1
						var low_set_a: Dictionary = lower_distinct_by_pitch.get(prev_valid_top, {})
						low_set_a[nt] = true
						lower_distinct_by_pitch[prev_valid_top] = low_set_a
					elif nc == 1 and nt >= 78 and prev_valid_top <= nt - 5:
						bounces_by_pitch[nt] = int(bounces_by_pitch.get(nt, 0)) + 1
						var low_set_b: Dictionary = lower_distinct_by_pitch.get(nt, {})
						low_set_b[prev_valid_top] = true
						lower_distinct_by_pitch[nt] = low_set_b
				prev_valid_top = nt
				prev_valid_count = nc
			var pedal_pitches: Dictionary = {}
			for cand_var: Variant in solo_top_counts.keys():
				var cand: int = int(cand_var)
				var low_set: Dictionary = lower_distinct_by_pitch.get(cand, {})
				if cand >= 78 and int(solo_top_counts.get(cand, 0)) >= 3 and int(bounces_by_pitch.get(cand, 0)) >= 3 and low_set.size() >= 2:
					pedal_pitches[cand] = true
			var filtered_tops: Array[int] = []
			for nt: int in window_tops:
				if pedal_pitches.has(nt) and nt > top + 4:
					continue
				filtered_tops.append(nt)
			if filtered_tops.is_empty():
				filtered_tops = window_tops.duplicate()
			filtered_tops.sort()
			var ceiling_index: int = mini(filtered_tops.size() - 1, int(floor(0.8 * float(filtered_tops.size() - 1))))
			var ceiling: int = filtered_tops[ceiling_index]
			var drop: int = ceiling - top
			var is_bell_pedal: bool = k == 1 and pedal_pitches.has(top)
			var upper_tops: Dictionary = {}
			var upper_dyads: Dictionary = {}
			var upper_dyad_positions: Dictionary = {}
			var closed_upper_count: int = 0
			var upper_solo: bool = false
			var rh_floor: int = 109
			var ostinato_tops: Dictionary = {}
			var ostinato_count: int = 0
			for neighbor: int in range(maxi(0, i - 6), mini(steps.size(), i + 7)):
				var neighbor_pitches: Array[int] = metadata[neighbor]["pitches"]
				if neighbor_pitches.is_empty():
					continue
				var nt: int = int(metadata[neighbor]["top"])
				var nc: int = int(metadata[neighbor]["count"])
				if nt >= ceiling - 3 and nc == 1 and not pedal_pitches.has(nt):
					upper_solo = true
				if nt >= ceiling - 4:
					upper_tops[nt] = true
					if nc >= 2 and nt - neighbor_pitches[nc - 2] <= 7:
						closed_upper_count += 1
						var dyad_key: String = "%d:%d" % [neighbor_pitches[nc - 2], nt]
						upper_dyads[dyad_key] = int(upper_dyads.get(dyad_key, 0)) + 1
						var positions: Array[int] = []
						if upper_dyad_positions.has(dyad_key):
							for saved_position: Variant in upper_dyad_positions[dyad_key]:
								positions.append(int(saved_position))
						positions.append(neighbor)
						upper_dyad_positions[dyad_key] = positions
						var cluster_floor: int = nt
						for note_index: int in range(nc - 2, -1, -1):
							var candidate: int = neighbor_pitches[note_index]
							if cluster_floor - candidate > 5 or nt - candidate > 9:
								break
							cluster_floor = candidate
						rh_floor = mini(rh_floor, cluster_floor)
					if nt >= 60 and nt < 78 and nc == 1 and not pedal_pitches.has(nt):
						ostinato_count += 1
						ostinato_tops[nt] = true
			var upper_top_values: Array[int] = []
			for upper_top: Variant in upper_tops.keys():
				upper_top_values.append(int(upper_top))
			upper_top_values.sort()
			var max_dyad_rep: int = 0
			var dyad_repeats_close: bool = false
			for dyad_key: Variant in upper_dyads.keys():
				max_dyad_rep = maxi(max_dyad_rep, int(upper_dyads[dyad_key]))
				var positions: Array[int] = []
				for saved_position: Variant in upper_dyad_positions[dyad_key]:
					positions.append(int(saved_position))
				for position_index: int in range(1, positions.size()):
					if positions[position_index] - positions[position_index - 1] <= 2:
						dyad_repeats_close = true
			var max_top_rep: int = 0
			for upper_top: Variant in upper_tops.keys():
				var top_rep: int = 0
				for neighbor: int in range(maxi(0, i - 6), mini(steps.size(), i + 7)):
					if int(metadata[neighbor]["top"]) == int(upper_top):
						top_rep += 1
				max_top_rep = maxi(max_top_rep, top_rep)
			var upper_is_static: bool = upper_top_values.size() <= 2 and not upper_top_values.is_empty() and upper_top_values[-1] - upper_top_values[0] <= 3
			var chord_ostinato: bool = not upper_solo and closed_upper_count >= 3 and upper_is_static and max_dyad_rep >= 2 and (max_dyad_rep >= 3 or (max_top_rep >= 4 and dyad_repeats_close))
			var ostinato_values: Array[int] = []
			for ostinato_top: Variant in ostinato_tops.keys():
				ostinato_values.append(int(ostinato_top))
			ostinato_values.sort()
			var solo_ostinato: bool = ostinato_count >= 4 and ostinato_values.size() <= 2 and not ostinato_values.is_empty() and ostinato_values[-1] - ostinato_values[0] <= 4
			if solo_ostinato and not chord_ostinato:
				rh_floor = ostinato_values[0]
			var lh_sequence: Array[int] = []
			if (chord_ostinato or solo_ostinato) and rh_floor <= 108:
				for neighbor: int in range(maxi(0, i - 6), mini(steps.size(), i + 7)):
					var neighbor_pitches: Array[int] = metadata[neighbor]["pitches"]
					var lh_top: int = -1
					for candidate: int in neighbor_pitches:
						if candidate <= rh_floor - 2:
							lh_top = candidate
					if lh_top >= 0:
						lh_sequence.append(lh_top)
			var lh_distinct: Dictionary = {}
			var cantabile_moves: int = 0
			var lh_all_tenor: bool = not lh_sequence.is_empty()
			var lh_in_left_register: bool = not lh_sequence.is_empty()
			for sequence_index: int in range(lh_sequence.size()):
				lh_distinct[lh_sequence[sequence_index]] = true
				lh_all_tenor = lh_all_tenor and lh_sequence[sequence_index] >= 48
				lh_in_left_register = lh_in_left_register and lh_sequence[sequence_index] <= 65
				if sequence_index > 0:
					var interval: int = absi(lh_sequence[sequence_index] - lh_sequence[sequence_index - 1])
					if interval >= 1 and interval <= 6:
						cantabile_moves += 1
			var active_lh_melody: bool = lh_in_left_register and lh_sequence.size() >= 3 and cantabile_moves >= 2 and (lh_distinct.size() >= 3 or (lh_distinct.size() >= 2 and lh_all_tenor))
			var lh_melody_mode: bool = (chord_ostinato or solo_ostinato) and active_lh_melody
			if lh_melody_mode:
				var lh_indices: Array[int] = []
				var rh_indices: Array[int] = []
				for pitch_index: int in range(k):
					if pitches[pitch_index] <= rh_floor - 2:
						lh_indices.append(pitch_index)
					else:
						rh_indices.append(pitch_index)
				if not lh_indices.is_empty():
					var lead_index: int = lh_indices[-1]
					var lead_velocity: int = clampi(109 + clampi(int(round(float(60 - pitches[lead_index]) * 0.15)), 0, 3), 107, 112)
					if i > 0:
						var previous_lh_top: int = -1
						for previous_pitch: int in metadata[i - 1]["pitches"]:
							if previous_pitch <= rh_floor - 2:
								previous_lh_top = previous_pitch
						if previous_lh_top == pitches[lead_index]:
							lead_velocity -= 2
					velocities[raw_sorted[lead_index]] = lead_velocity
					roles[raw_sorted[lead_index]] = ROLE_LEAD
					if lh_indices.size() >= 2:
						var bottom_index: int = lh_indices[0]
						if pitches[lead_index] - pitches[bottom_index] >= 5 and pitches[bottom_index] <= 55:
							velocities[raw_sorted[bottom_index]] = clampi(96 if pitches[bottom_index] < 48 else 93, 90, 98)
							roles[raw_sorted[bottom_index]] = ROLE_BASS
						else:
							velocities[raw_sorted[bottom_index]] = 83
							roles[raw_sorted[bottom_index]] = ROLE_INNER
						for left_index: int in range(1, lh_indices.size() - 1):
							var inner_index: int = lh_indices[left_index]
							velocities[raw_sorted[inner_index]] = 82
							roles[raw_sorted[inner_index]] = ROLE_INNER
				var right_repeat: bool = false
				if i > 0 and not rh_indices.is_empty():
					var current_right: Array[int] = []
					var previous_right: Array[int] = []
					for right_index: int in rh_indices:
						current_right.append(pitches[right_index])
					for previous_pitch: int in metadata[i - 1]["pitches"]:
						if previous_pitch > rh_floor - 2:
							previous_right.append(previous_pitch)
					right_repeat = current_right == previous_right
				var right_rep_atten: int = 3 if right_repeat else 0
				for right_position: int in range(rh_indices.size()):
					var right_index: int = rh_indices[right_position]
					var right_velocity: int = clampi((84 if right_position == rh_indices.size() - 1 else 80) - 2 * maxi(0, rh_indices.size() - 3) - right_rep_atten, 76 if right_position == rh_indices.size() - 1 else 73, 85 if right_position == rh_indices.size() - 1 else 82)
					velocities[raw_sorted[right_index]] = right_velocity
					roles[raw_sorted[right_index]] = ROLE_INNER
			elif k == 1:
				if pitches[0] < 55:
					velocities[raw_sorted[0]] = 98
					roles[raw_sorted[0]] = ROLE_BASS
				elif pitches[0] >= 60 or drop <= 7:
					if is_bell_pedal:
						var bell_rep: int = 3 if i > 0 and metadata[i - 1]["raw_sorted"] == raw_sorted else 0
						velocities[raw_sorted[0]] = 103 - bell_rep
					else:
						velocities[raw_sorted[0]] = clampi(106 + clampi(int(round(float(top - 66) * 0.22)), -2, 5), 104, 112)
					roles[raw_sorted[0]] = ROLE_LEAD
				else:
					velocities[raw_sorted[0]] = 92
					roles[raw_sorted[0]] = ROLE_INNER
			else:
				var is_moving_octave: bool = false
				if k == 2 and top - pitches[0] == 12:
					for neighbor_index: int in [i - 1, i + 1]:
						if neighbor_index >= 0 and neighbor_index < metadata.size():
							var neighbor_pitches: Array[int] = metadata[neighbor_index]["pitches"]
							if neighbor_pitches.size() == 2 and neighbor_pitches[1] - neighbor_pitches[0] == 12 and neighbor_pitches[1] != top:
								is_moving_octave = true
				var melody: bool = (
					drop <= 4
					or (top >= 60 and top - pitches[k - 2] >= 7 and drop <= 14)
					or (k == 2 and top - pitches[0] == 12 and (drop <= 9 or is_moving_octave))
					or (k >= 4 and top >= 60 and top - pitches[0] >= 12)
				)
				if melody:
					velocities[raw_sorted[k - 1]] = clampi(107 + clampi(int(round(float(top - 66) * 0.25)), -3, 6) + (2 if k >= 3 else 0), 104, 114)
					roles[raw_sorted[k - 1]] = ROLE_LEAD
					var bottom_is_bass: bool = pitches[0] < 55 or (pitches[0] <= 60 and top - pitches[0] >= 12)
					if bottom_is_bass:
						velocities[raw_sorted[0]] = clampi((102 if pitches[0] < 48 else 96) - maxi(0, k - 4), 90, 104)
						roles[raw_sorted[0]] = ROLE_BASS
					elif k == 2 and top - pitches[0] >= 12:
						velocities[raw_sorted[0]] = 94
						roles[raw_sorted[0]] = ROLE_INNER
					else:
						velocities[raw_sorted[0]] = 86
						roles[raw_sorted[0]] = ROLE_INNER
					for j: int in range(1, k - 1):
						velocities[raw_sorted[j]] = clampi(86 - 2 * maxi(0, k - 3), 78, 88)
						roles[raw_sorted[j]] = ROLE_INNER
				else:
					var rep_atten: int = 3 if i > 0 and metadata[i - 1]["raw_sorted"] == raw_sorted else 0
					velocities[raw_sorted[k - 1]] = clampi(88 - 2 * maxi(0, k - 3) - rep_atten, 80, 90)
					roles[raw_sorted[k - 1]] = ROLE_INNER
					if pitches[0] < 55:
						velocities[raw_sorted[0]] = clampi(95 - 2 * maxi(0, k - 3) - rep_atten, 86, 97)
						roles[raw_sorted[0]] = ROLE_BASS
					else:
						velocities[raw_sorted[0]] = clampi(84 - 2 * maxi(0, k - 3) - rep_atten, 76, 86)
						roles[raw_sorted[0]] = ROLE_INNER
					for j: int in range(1, k - 1):
						velocities[raw_sorted[j]] = clampi(82 - 2 * maxi(0, k - 3) - rep_atten, 74, 84)
						roles[raw_sorted[j]] = ROLE_INNER
			var explicit_velocities: Variant = steps[i].get("velocities", {})
			if explicit_velocities is Dictionary:
				for raw_note: int in raw_sorted:
					if explicit_velocities.has(raw_note):
						velocities[raw_note] = explicit_velocities[raw_note]
		result.append({
			"voiced_velocities": velocities,
			"voice_roles": roles,
		})
	return result


static func voice_steps(steps: Array[Dictionary], extra_transposition: int = 0) -> void:
	var computed: Array[Dictionary] = build_step_voicing(steps, extra_transposition)
	for i: int in range(mini(steps.size(), computed.size())):
		steps[i]["voiced_velocities"] = computed[i]["voiced_velocities"]
		steps[i]["voice_roles"] = computed[i]["voice_roles"]


static func voice_live_chord(pitches: Array[int], base_velocity: int = 108) -> Dictionary:
	var sorted_pitches: Array[int] = []
	for pitch: int in pitches:
		if not sorted_pitches.has(pitch):
			sorted_pitches.append(pitch)
	sorted_pitches.sort()
	var velocities: Dictionary = {}
	var roles: Dictionary = {}
	var k: int = sorted_pitches.size()
	if k == 1:
		velocities[sorted_pitches[0]] = clampi(base_velocity, 1, 127)
		roles[sorted_pitches[0]] = ROLE_BASS if sorted_pitches[0] < 50 else ROLE_LEAD
	elif k >= 2:
		var bottom: int = sorted_pitches[0]
		var top: int = sorted_pitches[k - 1]
		velocities[top] = clampi(base_velocity + 2, 1, 114)
		roles[top] = ROLE_LEAD
		var bottom_is_bass: bool = bottom < 55 or (bottom <= 60 and top - bottom >= 12)
		if bottom_is_bass:
			velocities[bottom] = clampi(base_velocity - 6, 72, 104)
			roles[bottom] = ROLE_BASS
		elif k == 2 and top - bottom >= 12:
			velocities[bottom] = clampi(base_velocity - 10, 76, 98)
			roles[bottom] = ROLE_INNER
		else:
			velocities[bottom] = clampi(base_velocity - 18, 72, 94)
			roles[bottom] = ROLE_INNER
		for j: int in range(1, k - 1):
			velocities[sorted_pitches[j]] = clampi(base_velocity - 22, 70, 90)
			roles[sorted_pitches[j]] = ROLE_INNER
	return {"velocities": velocities, "roles": roles}
