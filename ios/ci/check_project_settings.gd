extends SceneTree
func _initialize() -> void:
 print("IOS_PROJECT_SETTINGS ", JSON.stringify({"name":ProjectSettings.get_setting("application/config/name"),"user_dir_name":ProjectSettings.get_setting("application/config/custom_user_dir_name"),"plugins":ProjectSettings.get_setting("editor_plugins/enabled",[])}))
 if ProjectSettings.get_setting("application/config/name") != "Chop Drop" or ProjectSettings.get_setting("application/config/custom_user_dir_name") != "ChopDrop" or not ProjectSettings.get_setting("editor_plugins/enabled",[]).is_empty(): quit(2); return
 quit(0)
