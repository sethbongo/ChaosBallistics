extends TestCase
## Chaos Coin rewards and finisher classification.


func test_win_vs_loss() -> void:
	eq(int(Rewards.match_coins({"won": true})["total"]), Rewards.WIN, "plain win")
	eq(int(Rewards.match_coins({"won": false})["total"]), Rewards.LOSS, "loss still gives a little")


func test_headshots_and_specials() -> void:
	var r := Rewards.match_coins({"won": true, "headshots": 3, "special_hits": 2})
	eq(int(r["total"]), Rewards.WIN + 3 * Rewards.HEADSHOT + 2 * Rewards.SPECIAL_HIT, "headshot and special bonuses add up")


func test_finisher_bonus() -> void:
	var r := Rewards.match_coins({"won": true, "finish": Rewards.FINISH_FATALITY})
	eq(int(r["total"]), Rewards.WIN + Rewards.FATALITY, "fatality bonus")
	var lost := Rewards.match_coins({"won": false, "finish": Rewards.FINISH_FATALITY})
	eq(int(lost["total"]), Rewards.LOSS, "no finisher bonus when you lost")


func test_level_rewards() -> void:
	var first := Rewards.match_coins({"won": true, "level_reward": 100, "first_clear": true})
	var replay := Rewards.match_coins({"won": true, "level_reward": 100, "first_clear": false})
	eq(int(first["total"]), Rewards.WIN + 100, "first clear pays the full level reward")
	eq(int(replay["total"]), Rewards.WIN + 25, "replays pay a quarter")


func test_object_coins() -> void:
	eq(int(Rewards.match_coins({"won": false, "object_coins": 30})["total"]), Rewards.LOSS + 30, "slot machine coins")


func test_finish_types() -> void:
	eq(Rewards.finish_type({"hit_slots": [1], "direct_zone": "head"}, 1), Rewards.FINISH_FATALITY, "headshot finisher = FATALITY")
	eq(Rewards.finish_type({"hit_slots": [1], "direct_zone": "body"}, 1), Rewards.FINISH_BRUTALITY, "direct hit = BRUTALITY")
	eq(Rewards.finish_type({"hit_slots": [1], "direct_zone": "", "bounced": true}, 1), Rewards.FINISH_STYLE, "bounce splash = STYLE SHOT")
	eq(Rewards.finish_type({"hit_slots": [], "direct_zone": ""}, 1), "", "a miss is no finisher")


func test_coins_saved() -> void:
	SaveManager.reset_progress()
	SaveManager.add_coins(75)
	ok(SaveManager.spend_coins(50), "spending works")
	ok(not SaveManager.spend_coins(50), "cannot overspend")
	eq(SaveManager.coins, 25, "balance correct")


func test_challenge_claim() -> void:
	SaveManager.reset_progress()
	SaveManager.add_stat("wins", 1)
	eq(SaveManager.claim_challenge("first_win"), 50, "first win challenge pays 50")
	eq(SaveManager.claim_challenge("first_win"), 0, "cannot claim twice")
