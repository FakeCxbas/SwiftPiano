# SwiftPiano
# Copyright (c) 2026 Sebastián Zambrano
# Distributed under the terms of the MIT License.

extends RefCounted
const PUBLIC_PATH = "res://assets/library/youtube_songs.json"
const PRIVATE_PATHS = [
	"res://assets/private_library/private_songs.json",
	"user://private_library/private_songs.json",
]
var songs: Array = []
var public_count: int = 0
var private_count: int = 0

func _load_catalog(path: String, mark_private: bool = false) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var content: String = FileAccess.get_file_as_string(path)
	if content.is_empty():
		return []
	var data: Variant = JSON.parse_string(content)
	if not (data is Dictionary) or not (data.get("songs") is Array):
		return []
	var loaded: Array = []
	for item: Variant in data.get("songs", []):
		if item is Dictionary:
			var entry: Dictionary = (item as Dictionary).duplicate(true)
			if mark_private:
				entry["private"] = true
			loaded.append(entry)
	return loaded

func _init(include_private: bool = true) -> void:
	var seen_ids: Dictionary = {}
	var public_entries: Array = _load_catalog(PUBLIC_PATH, false)
	for entry: Dictionary in public_entries:
		var sid: String = str(entry.get("id", ""))
		if not sid.is_empty():
			seen_ids[sid] = true
		songs.append(entry)
	public_count = songs.size()
	if include_private:
		for priv_path: String in PRIVATE_PATHS:
			for entry: Dictionary in _load_catalog(priv_path, true):
				var sid: String = str(entry.get("id", ""))
				if not sid.is_empty() and seen_ids.has(sid):
					continue
				if not sid.is_empty():
					seen_ids[sid] = true
				songs.append(entry)
				private_count += 1

static func source_description(song: Dictionary) -> String:
	if song.has("source") and not str(song.get("source", "")).is_empty():
		return str(song.get("source"))
	return "YouTube @DragonCxbas"

func search(query: String) -> Array[int]:
	var result: Array[int] = []
	var normalized = query.strip_edges().to_lower()
	for i in range(songs.size()):
		if normalized.is_empty() or normalized in str(songs[i].title).to_lower():
			result.append(i)
	return result
