extends SceneTree
# Pure layout checks for small/large iPhone safe-area geometry, not rendered proof.
var failures := 0
var rows: Array = []
func _initialize() -> void: call_deferred("run_tests")
func run_tests() -> void:
 var fixtures := [
  {"name":"iPhone SE actual safe area", "viewport":Vector2i(720,1280), "safe":Rect2(0,0,720,1280), "offset":96.0, "points_width":375.0},
  {"name":"iPhone 17 Pro actual safe area", "viewport":Vector2i(720,1565), "safe":Rect2(0,-31.48168,720,1393.101), "offset":0.0, "points_width":402.0},
  {"name":"iPhone 17 Pro Max actual safe area", "viewport":Vector2i(720,1564), "safe":Rect2(0,-40.56903,720,1406.946), "offset":0.0, "points_width":440.0}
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
   var caption: Dictionary = button.label_layout()
   var font: Font = button.get_theme_font("font")
   var caption_fits := true
   for line in caption.lines:
    var width := font.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.font_size).x
    var line_bounds := Rect2(line.origin-Vector2(0,font.get_ascent(caption.font_size)),Vector2(width,font.get_height(caption.font_size)))
    caption_fits = caption_fits and caption.plate.grow(0.1).encloses(line_bounds)
   var label_points: float = caption.font_size * float(fixture.points_width) / 720.0
   var arrow_badge_gap := 0.0
   if kind == "pair_up":
    # Compare the original alpha-painted arrow edge with the actual badge rect.
    var tex: Texture2D = button.rail_glyph.texture
    var paint := tex.get_image().get_used_rect()
    var arrow_right: float = button.size.x*0.5 + (float(paint.end.x)/tex.get_width()-0.5)*button.power_diameter()
    arrow_badge_gap = button.badge_layout().rect.position.x - arrow_right
   var good: bool = button.flat_power_rail and gap >= 16.0 - 0.01 and bowl_top - hit.end.y >= 16.0 - 0.01 and tap_points.x >= 44 and tap_points.y >= 44 and fixture.safe.encloses(visible)
   good = good and caption_fits and label_points >= 11.0
   if kind == "pair_up": good = good and arrow_badge_gap >= 6.0
   if not good: failures += 1
   controls.append({"power":kind,"passed":good,"style":"standalone-flat-rail-b","visible_bounds":str(visible),"gap_logical":gap,"arrow_badge_gap_logical":arrow_badge_gap if kind == "pair_up" else null,"caption_fits":caption_fits,"label_points":label_points,"tap_size_points":str(tap_points),"art_diameter":button.power_diameter()})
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
