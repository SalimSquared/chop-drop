extends SceneTree
func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 2:
  quit(2)
  return
 var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
 if Engine.get_version_info().string != "4.7.2-stable (official)" or not ProjectSettings.load_resource_pack(args[0]):
  quit(3)
  return
 var verified := 0
 for row in manifest.results:
  var path: String = "res://" + row.script.trim_suffix(".gd") + ".gdc"
  if FileAccess.get_sha256(path) != row.original_gdc_sha256:
   push_error("Source recompilation mismatch: " + row.script)
   quit(4)
   return
  verified += 1
 if verified != 32:
  quit(5)
  return
 print("CI_SOURCE_RECOMPILE_VERIFIED 32/32 exact release token files")
 quit(0)
