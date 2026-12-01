class_name CoinCounter
extends Label
## Label that always shows the current Chaos Coin total.


func _ready() -> void:
	text = str(SaveManager.coins)
	SaveManager.coins_changed.connect(_on_coins)


func _exit_tree() -> void:
	if SaveManager.coins_changed.is_connected(_on_coins):
		SaveManager.coins_changed.disconnect(_on_coins)


func _on_coins(total: int) -> void:
	text = str(total)
	pivot_offset = size * 0.5
	scale = Vector2(1.3, 1.3)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2)
