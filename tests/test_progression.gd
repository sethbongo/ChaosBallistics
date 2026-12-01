extends TestCase
## Level unlocking: level n+1 stays locked until level n is cleared.


func test_fresh_start() -> void:
	SaveManager.reset_progress()
	ok(SaveManager.is_level_unlocked(1), "level 1 is unlocked at start")
	ok(not SaveManager.is_level_unlocked(2), "level 2 is locked at start")
	ok(not SaveManager.is_level_unlocked(0), "level 0 does not exist")
	ok(not SaveManager.is_level_completed(1), "nothing completed yet")


func test_clearing_unlocks_next() -> void:
	SaveManager.reset_progress()
	var r := SaveManager.complete_level(1, 2)
	ok(SaveManager.is_level_unlocked(2), "clearing level 1 unlocks level 2")
	ok(not SaveManager.is_level_unlocked(3), "level 3 still locked")
	eq(int(r["unlocked_level"]), 2, "result reports level 2 unlocked")
	ok(bool(r["first_clear"]), "first clear is reported")
	SaveManager.complete_level(2, 1)
	ok(SaveManager.is_level_unlocked(3), "clearing level 2 unlocks level 3")


func test_locked_level_cannot_be_completed() -> void:
	SaveManager.reset_progress()
	SaveManager.complete_level(5, 3)
	ok(not SaveManager.is_level_unlocked(6), "completing a locked level does nothing")
	ok(not SaveManager.is_level_completed(5), "locked level not marked completed")


func test_best_stars_kept() -> void:
	SaveManager.reset_progress()
	SaveManager.complete_level(1, 3)
	SaveManager.complete_level(1, 1)
	eq(SaveManager.get_stars(1), 3, "replaying with fewer stars keeps the best")
	eq(SaveManager.total_stars(), 3, "total stars counted")


func test_last_level_cap() -> void:
	SaveManager.reset_progress()
	var n := GameDB.level_count()
	for lvl in range(1, n + 1):
		SaveManager.complete_level(lvl, 1)
	eq(SaveManager.unlocked_levels, n, "cannot unlock past the last level")
	ok(SaveManager.get_stat("campaign_clears") == 1, "campaign clear recorded")


func test_character_unlocks_with_level() -> void:
	SaveManager.reset_progress()
	ok(not SaveManager.is_character_unlocked("pip"), "Pip locked at start")
	var r := SaveManager.complete_level(1, 1)
	ok(SaveManager.is_character_unlocked("pip"), "clearing level 1 unlocks Pip (the level 1 enemy)")
	eq(r["unlocked_character"], "pip", "result reports the new fighter")
	ok(SaveManager.is_character_unlocked("rascal"), "default fighters always available")


func test_buy_character_with_coins() -> void:
	SaveManager.reset_progress()
	ok(not SaveManager.buy_character("dr_taffy"), "cannot buy without coins")
	SaveManager.add_coins(500)
	ok(SaveManager.buy_character("dr_taffy"), "can buy with enough coins")
	eq(SaveManager.coins, 100, "coins were spent")
	ok(not SaveManager.buy_character("zeus"), "campaign-only fighters cannot be bought")
