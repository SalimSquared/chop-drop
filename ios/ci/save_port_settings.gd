extends SceneTree
func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 2: quit(2); return
 if ProjectSettings.save_custom(args[0]) != OK: quit(3); return
 ProjectSettings.set_setting("autoload/IOSCapture", "*res://qa/capture_ios_ui.gd")
 if ProjectSettings.save_custom(args[1]) != OK: quit(4); return
 print("IOS_SHIPPING_AND_CAPTURE_SETTINGS_SAVED")
 quit(0)
