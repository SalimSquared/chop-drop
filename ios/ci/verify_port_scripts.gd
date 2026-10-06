extends SceneTree
func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 2: quit(2); return
 var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
 if Engine.get_version_info().string != "4.7.2-stable (official)" or not ProjectSettings.load_resource_pack(args[0]): quit(3); return
 for path in expected:
  if FileAccess.get_sha256("res://" + path) != expected[path]: push_error("Fork source compiler difference " + path); quit(4); return
 print("CI_IOS_FORK_RECOMPILE_VERIFIED ", expected.size(), " expected edited/new script outputs")
 quit(0)
