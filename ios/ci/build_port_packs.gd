extends SceneTree
# Original release resources remain immutable. Only explicitly compiled fork
# scripts and generated iOS settings replace corresponding manifest entries.
func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 6: quit(2); return
 var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
 if not ProjectSettings.load_resource_pack(args[0]): quit(3); return
 var temporary: String = args[4].path_join("payloads")
 var source_paths: Array = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
 var output_rows: Array = []
 for row in baseline.files:
  var data := FileAccess.get_file_as_bytes("res://" + row.path)
  if data.size() != int(row.size) or digest(data) != row.sha256: push_error("Baseline mismatch " + row.path); quit(4); return
  var destination: String = temporary.path_join(row.path)
  DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
  var file := FileAccess.open(destination, FileAccess.WRITE)
  file.store_buffer(data); file.close()
  output_rows.append({"path":row.path,"source":destination,"sha256":row.sha256,"size":row.size,"original_identical":true})
 # Reload the compiler pack once after extracting original resources.
 if not ProjectSettings.load_resource_pack(args[3]): quit(5); return
 for path in source_paths:
  if path == "project.binary": continue
  var data := FileAccess.get_file_as_bytes("res://" + path)
  if data.is_empty(): push_error("Missing fork script " + path); quit(6); return
  var destination: String = temporary.path_join(path)
  DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
  var file := FileAccess.open(destination, FileAccess.WRITE); file.store_buffer(data); file.close()
  replace_row(output_rows, {"path":path,"source":destination,"sha256":digest(data),"size":data.size(),"fork_script":true})
  var remap: String = path.trim_suffix("c") + ".remap"
  if not row_exists(output_rows, remap):
   var remap_data: PackedByteArray = ('[remap]\n\npath="res://' + path + '"\n').to_utf8_buffer()
   var remap_path: String = temporary.path_join(remap)
   var remap_file := FileAccess.open(remap_path, FileAccess.WRITE); remap_file.store_buffer(remap_data); remap_file.close()
   output_rows.append({"path":remap,"source":remap_path,"sha256":digest(remap_data),"size":remap_data.size(),"new_remap":true})
 for variant in ["shipping", "capture"]:
  var rows: Array = output_rows.duplicate(true)
  if variant == "shipping":
   rows = rows.filter(func(row): return not row.path.begins_with("qa/"))
  var settings: String = args[5].path_join(variant + ".project.binary")
  var data := FileAccess.get_file_as_bytes(settings)
  replace_row(rows,{"path":"project.binary","source":settings,"sha256":digest(data),"size":data.size(),"ios_settings":true})
  var packer := PCKPacker.new()
  var pack_path: String = args[4].path_join("chop-drop-ios-" + variant + ".pck")
  if packer.pck_start(pack_path) != OK: quit(7); return
  for row in rows:
   if packer.add_file("res://" + row.path, row.source) != OK: quit(8); return
  if packer.flush() != OK: quit(9); return
  packer = null
  if not ProjectSettings.load_resource_pack(pack_path): quit(10); return
  for row in rows:
   var packed := FileAccess.get_file_as_bytes("res://" + row.path)
   if packed.size() != int(row.size) or digest(packed) != row.sha256: push_error("Port packed mismatch " + row.path); quit(11); return
   row.erase("source")
  var manifest := FileAccess.open(args[4].path_join("IOS_" + variant.to_upper() + "_PACK_MANIFEST.json"), FileAccess.WRITE)
  manifest.store_string(JSON.stringify({"files":rows,"scope":"Explicit modified iOS fork; original AAB resources unchanged except listed fork scripts/settings; capture QA excluded from shipping pack"}, "  ")); manifest.close()
  print("IOS_PORT_PACK_VERIFIED ", variant, " ", rows.size(), " payloads; fork resource manifest, not original-source equivalence")
 quit(0)

func digest(data: PackedByteArray) -> String:
 var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(data)
 return h.finish().hex_encode()
func row_exists(rows: Array, path: String) -> bool:
 for row in rows:
  if row.path == path: return true
 return false
func replace_row(rows: Array, value: Dictionary) -> void:
 for i in rows.size():
  if rows[i].path == value.path:
   value.original_identical = rows[i].sha256 == value.sha256
   rows[i] = value; return
 rows.append(value)
