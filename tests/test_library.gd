# SwiftPiano
# Copyright (c) 2026 Sebastián Zambrano
# Distributed under the terms of the MIT License.

extends SceneTree

const MusicLibrary = preload("res://scripts/music_library.gd")
const SheetParser = preload("res://scripts/sheet_parser.gd")

func _init() -> void:
	var public_lib = MusicLibrary.new(false)
	print("Checking public YouTube library songs: %d total" % public_lib.songs.size())
	assert(public_lib.songs.size() == 22, "Public YouTube library must contain exactly 22 songs")
	assert(public_lib.private_count == 0, "Public library mode must load zero private songs")
	for song in public_lib.songs:
		assert(not bool(song.get("private", false)), "Public song must not be marked private")
		assert(bool(song.get("has_sheet", false)), "Every public YouTube song must have a sheet")
		var title = str(song.get("title", ""))
		var sheet = str(song.get("sheet", ""))
		assert(not sheet.strip_edges().is_empty(), "Public song '%s' has empty sheet!" % title)
		var steps = SheetParser.parse(sheet, true)
		assert(steps.size() > 0, "Public song '%s' sheet produced 0 steps!" % title)

	var lib = MusicLibrary.new(true)
	var songs_with_sheet = 0
	for song in lib.songs:
		if song is Dictionary and song.get("has_sheet", false):
			songs_with_sheet += 1
			var title = str(song.get("title", ""))
			var sheet = str(song.get("sheet", ""))
			assert(not sheet.strip_edges().is_empty(), "Song '%s' has has_sheet=true but empty sheet!" % title)
			var steps = SheetParser.parse(sheet, true)
			assert(steps.size() > 0, "Song '%s' sheet produced 0 steps!" % title)

	print("PASSED: %d public YouTube songs (%d total with local private catalog) verified successfully." % [public_lib.songs.size(), songs_with_sheet])
	quit(0)
