extends SceneTree
func _init():
    var result = "START\n"
    var script = load("res://scripts/core/CombatRulesV2.gd")
    if script == null:
        result += "LOAD_NULL\n"
    else:
        result += "LOAD_OK\n"
    var file = FileAccess.open("user://codex_check.txt", FileAccess.WRITE)
    if file != null:
        file.store_string(result)
        file.close()
    quit()
