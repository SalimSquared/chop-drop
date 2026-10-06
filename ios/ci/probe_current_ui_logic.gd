extends SceneTree
# Targeted headless checks only. This does not establish visual or iOS fidelity.
var checks: Array = []
var game

func check(value: bool, label: String, details: Variant = null) -> void:
 checks.append({"passed": value, "label": label, "details": details})

func _initialize() -> void:
 if not "--test-mode" in OS.get_cmdline_user_args() or not "--economy-test" in OS.get_cmdline_user_args():
  quit(2)
  return
 call_deferred("run_checks")

func run_checks() -> void:
 root.size = Vector2i(720,1280)
 game = load("res://scenes/game.tscn").instantiate()
 root.add_child(game)
 for i in 4: await process_frame
 check(game.testing and game.economy_flow.enabled, "Isolated current-game economy enabled")
 check(game.ribbon.heading.text == "Food collection", "Latest horizontal collection exists")
 check(game.ribbon.portraits.size() == game.catalog.foods.size(), "Every catalog food has a recovered portrait", game.ribbon.portraits.size())
 var portraits_valid := true
 for id in game.ribbon.portraits:
  var texture: Texture2D = game.ribbon.portraits[id].texture
  portraits_valid = portraits_valid and texture != null and texture.get_width() > 0 and texture.get_height() > 0
 check(portraits_valid, "All imported portrait resources load")
 check(game.ribbon.layout_available and game.ribbon.size.x > 0 and game.ribbon.size.y >= 132, "Collection fits the canonical portrait layout", str(Rect2(game.ribbon.position, game.ribbon.size)))
 game.ribbon.set_scroll(100000)
 check(is_equal_approx(game.ribbon.scroll_offset, game.ribbon.max_scroll()), "Collection scroll clamps at right boundary")
 game.ribbon.set_scroll(-100000)
 check(is_zero_approx(game.ribbon.scroll_offset), "Collection scroll clamps at left boundary")
 game.economy_flow.show_options()
 await process_frame
 var labels: Array = []
 var bounds_ok := true
 for button in game.economy_flow.extra_buttons:
  labels.append(button.text)
  bounds_ok = bounds_ok and game.ui_safe_rect.encloses(button.get_global_rect())
 check(game.modal.visible and game.modal_title.text == "Settings", "Latest Settings modal opens")
 check(labels.has("How to play") and labels.has("Privacy policy") and labels.has("New run"), "Settings has current secondary actions", labels)
 check(bounds_ok, "Settings action rectangles stay within canonical safe area")
 check(not game.ribbon.interaction_enabled, "Collection interaction is blocked by modal")
 game.economy_flow.close()
 check(not game.modal.visible and game.pause_reasons.is_empty(), "Settings closes and resumes game")
 check(not game.rewarded_ads.enabled() and not game.rewarded_ads.can_offer(), "No advertising adapter or offer is active in this cloud runtime")
 var guide = game.drop_guide
 check(guide.IDLE_SECONDS == 10.0 and guide.MAX_IDLE_DEMOS == 2, "Current guide delay and repetition limits retained")
 guide.replay()
 check(guide.replaying, "How-to-play guide replay can be armed")
 check(guide.choreography(0.0).phase == "Touch" and guide.choreography(2.0).phase == "Slide" and guide.choreography(3.3).phase == "Let go", "Current guide choreography phases retained")
 guide.drop_succeeded()
 check(guide.completed and not guide.replaying and not guide.visible, "Successful drop dismisses guide without test-profile writes")
 var failed := 0
 for row in checks:
  if not row.passed: failed += 1
 print("CURRENT_UI_LOGIC_PROBE ", JSON.stringify({"engine":Engine.get_version_info().string,"checks":checks,"failed":failed,"scope":"headless logic and resource checks only; no rendered visual or iOS validation"}))
 paused = false
 stop_audio(game)
 for i in 12: await process_frame
 game.queue_free()
 game = null
 for i in 3: await process_frame
 quit(0 if failed == 0 else 1)

func stop_audio(node: Node) -> void:
 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: node.stop()
 for child in node.get_children(): stop_audio(child)
