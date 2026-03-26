extends AcceptDialog
## EventDialog — shows travel events, warnings, and special location prompts.
## Reusable popup for all in-game notifications.

signal special_action_confirmed(action_type: String, data: Dictionary)

func _ready() -> void:
	title = "事件"
	ok_button_text = "确认"

# ---------------------------------------------------------------------------
# Show methods
# ---------------------------------------------------------------------------

## Show a travel event (monster or environmental effect).
func show_travel_event(event_dict: Dictionary, terrain: String) -> void:
	if event_dict == null or event_dict.is_empty():
		return
	title = "旅行事件！"
	var terrain_zh = GameData.terrain_zh(terrain)
	var text = "[%s地带]\n\n" % terrain_zh

	var event_name = event_dict.get("event", "未知事件")
	text += "遭遇：%s\n" % event_name

	if event_dict.has("hp"):
		text += "HP：%d  伤害：%d\n" % [event_dict["hp"], event_dict.get("dmg", 0)]
		var traits = event_dict.get("traits", [])
		if not traits.is_empty():
			text += "特性：%s\n" % "、".join(traits)
		text += "\n⚔ 战斗已开始（战斗逻辑在本版本中暂未实现）"
	elif event_dict.has("effect"):
		text += "\n效果：%s" % event_dict["effect"]

	dialog_text = text
	popup_centered(Vector2(360, 260))

## Show a resource warning (food deficit, torch out, etc.).
func show_warning(message: String) -> void:
	title = "⚠ 警告"
	dialog_text = message
	popup_centered(Vector2(320, 160))

## Show "nothing happened" travel result.
func show_safe_travel(terrain: String) -> void:
	title = "旅行顺利"
	dialog_text = "在%s地带旅行，一路平安无事。" % GameData.terrain_zh(terrain)
	popup_centered(Vector2(280, 140))

## Show special location trigger result (Thin Ice, Oasis, Reef, etc.).
## Returns whether the player survived (false = death).
func show_special_location(location: String, roll: int) -> bool:
	title = "特殊地点事件"
	var survived = true

	match location:
		"Thin Ice":
			if roll == 1:
				dialog_text = "薄冰！掷骰结果：%d\n\n你踩破了冰面，跌入冰冷的冻水中……\n\n☠ 角色死亡！" % roll
				survived = false
			else:
				dialog_text = "薄冰！掷骰结果：%d\n\n小心翼翼地通过了薄冰区域。" % roll
		"Oasis":
			if roll <= 4:
				dialog_text = "绿洲？掷骰结果：%d\n\n这只是海市蜃楼，什么也没有。" % roll
			else:
				dialog_text = "绿洲！掷骰结果：%d\n\n你找到了真正的绿洲，恢复全部HP！" % roll
		"Reef":
			if roll == 1:
				dialog_text = "暗礁！掷骰结果：%d\n\n船只搁浅，损失1份口粮。" % roll
			elif roll >= 3:
				dialog_text = "暗礁！掷骰结果：%d\n\n你发现了水下洞穴！（地牢探索暂未实现）" % roll
			else:
				dialog_text = "暗礁！掷骰结果：%d\n\n小心绕过了礁石。" % roll
		_:
			dialog_text = "%s\n掷骰结果：%d" % [location, roll]

	popup_centered(Vector2(360, 220))
	return survived

## Show portal result.
func show_portal_result(roll: int, effect: String) -> void:
	title = "传送门激活！"
	dialog_text = "掷骰 3d6，结果：%d\n\n%s" % [roll, effect]
	popup_centered(Vector2(380, 240))

## Show dungeon torch warning.
func show_dungeon_torch_warning(torches_left: int) -> void:
	title = "进入地牢"
	if torches_left <= 0:
		dialog_text = "你没有火把了！\n\n在黑暗中探索极度危险。\n（地牢探索逻辑暂未在本版本中实现）"
	else:
		dialog_text = "进入地牢，消耗1支火把。\n剩余火把：%d\n\n（地牢探索逻辑暂未在本版本中实现）" % torches_left
	popup_centered(Vector2(320, 200))

## Show a generic message.
func show_message(title_text: String, message: String) -> void:
	title = title_text
	dialog_text = message
	popup_centered(Vector2(360, 220))
