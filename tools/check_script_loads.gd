extends SceneTree
func _init():
	var file = FileAccess.open("D:/HexMapGenerator/tools/codex_ping.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("ping")
		file.close()
	quit()
