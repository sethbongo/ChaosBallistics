extends TestCase
## Save/load: progress survives "closing the app" (reloading from disk).


func test_save_and_reload() -> void:
	SaveManager.reset_progress()
	SaveManager.complete_level(1, 3)
	SaveManager.complete_level(2, 2)
	SaveManager.add_coins(321)
	SaveManager.selected_character = "loki"
	SaveManager.set_setting("music_volume", 0.3)
	SaveManager.set_setting("player_name", "Tester")
	SaveManager.buy_cosmetic("trail", "fire")
	SaveManager.add_stat("headshots", 4)
	SaveManager.save_game()
	# Simulate closing and reopening the app: wipe memory, then load from disk.
	SaveManager.unlocked_levels = 1
	SaveManager.completed_levels = {}
	SaveManager.coins = 0
	SaveManager.selected_character = "rascal"
	SaveManager.settings = {}
	SaveManager.owned_trails = []
	SaveManager.stats = {}
	ok(SaveManager.load_game(), "save file loads")
	eq(SaveManager.unlocked_levels, 3, "unlocked level restored (level 3 still unlocked)")
	eq(SaveManager.get_stars(1), 3, "stars restored")
	eq(SaveManager.get_stars(2), 2, "stars restored for level 2")
	eq(SaveManager.coins, 321 - 150, "coins restored")
	eq(SaveManager.selected_character, "loki", "selected character restored")
	near(float(SaveManager.get_setting("music_volume")), 0.3, 0.001, "settings restored")
	eq(SaveManager.get_setting("player_name"), "Tester", "player name restored")
	ok(SaveManager.owned_trails.has("fire"), "cosmetics restored")
	eq(SaveManager.get_stat("headshots"), 4, "stats restored")
	ok(SaveManager.unlocked_characters.has("pip"), "unlocked characters restored")


func test_save_file_exists() -> void:
	SaveManager.save_game()
	ok(FileAccess.file_exists(SaveManager.save_path), "save file written to user:// storage")


func test_missing_file_gives_defaults() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.save_path))
	ok(not SaveManager.load_game(), "missing save reported")
	eq(SaveManager.unlocked_levels, 1, "defaults: only level 1")
	eq(SaveManager.coins, 0, "defaults: no coins")
	ok(FileAccess.file_exists(SaveManager.save_path), "a fresh save file is created")


func test_corrupted_file_does_not_crash() -> void:
	var f := FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	f.store_string("this is ][ not a config file {{{")
	f.close()
	SaveManager.load_game()
	ok(SaveManager.unlocked_levels >= 1, "corrupted save falls back safely")
