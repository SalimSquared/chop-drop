extends SceneTree
# Pure layout checks for small/large iPhone safe-area geometry, not rendered proof.
var failures := 0
var rows: Array = []
func _initialize() -> void: call_deferred("run_tests")
func run_tests() -> void:
 var fixtures := [
  {"name":"iPhone SE-sized portrait", "viewport":Vector2i(720,1281), "safe":Rect2(0,38,720,1243), "offset":95.5, "points_width":375.0},
  {"name":"iPhone 17 Pro actual safe area", "viewport":Vector2i(720,1565), "safe":Rect2(0,-31.48168,720,1393.101), "offset":0.0, "points_width":402.0},
  {"name":"Large iPhone Pro Max portrait", "viewport":Vector2i(720,1565), "safe":Rect2(0,-46,720,1394), "offset":0.0, "points_width":440.0}
 ]
 for fixture in fixtures:
  var viewport := SubViewport.new(); viewport.size = fixture.viewport; root.add_child(viewport)
  var game = load("res://scenes/game.tscn").instantiate(); viewport.add_child(game)
  for i in 4: await process_frame
  game._apply_board_layout(1, fixture.offset)
  game.ui_safe_rect = fixture.safe
  game._layout_hud()
  var bowl_top := float(game.layout.rear_visual_top_y)
  var controls: Array = []
  for kind in game.power_buttons:
   var button = game.power_buttons[kind]
   var local: Rect2 = button.presentation_bounds()
   var visible := Rect2(game.hud.position + button.position + local.position, local.size)
   var hit := Rect2(game.hud.position + button.position, button.size)
   var gap := bowl_top - visible.end.y
   var tap_points: Vector2 = button.size * float(fixture.points_width) / 720.0
   var good: bool = gap >= 16.0 - 0.01 and bowl_top - hit.end.y >= 16.0 - 0.01 and tap_points.x >= 44 and tap_points.y >= 44 and fixture.safe.encloses(visible)
   if not good: failures += 1
   controls.append({"power":kind,"passed":good,"visible_bounds":str(visible),"gap_logical":gap,"tap_size_points":str(tap_points),"art_diameter":button.power_diameter()})
  rows.append({"device":fixture.name,"bowl_top":bowl_top,"controls":controls})
  stop_audio(game)
  for i in 8: await process_frame
  viewport.queue_free()
  for i in 3: await process_frame
 print("POWER_CLEARANCE_RESULT ",JSON.stringify({"failures":failures,"required_gap_logical":16,"minimum_tap_points":44,"fixtures":rows,"scope":"headless geometry only; actual small/large iPhone captures required"}))
 quit(0 if failures == 0 else 1)
func stop_audio(node: Node) -> void:
 if node is AudioStreamPlayer: node.stop()
 for child in node.get_children(): stop_audio(child)
