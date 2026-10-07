extends Node
# Dedicated simulator test variant only; absent from the shipping pack.
# Coordinates full-device screenshots with the hosted runner. A guide Slide pose
# is held only so a slow screenshot cannot miss the short animation.
var game
var checks: Array = []
var completed := false
var clearance: Dictionary = {}

func _ready() -> void:
 process_mode = Node.PROCESS_MODE_ALWAYS
 call_deferred("run_capture")

func state(value: String) -> void:
 var file := FileAccess.open("user://ios-capture-state.txt", FileAccess.WRITE)
 if file: file.store_string(value); file.close()
 print("IOS_CAPTURE_STATE ", value)

func expect(value: bool, label: String) -> bool:
 checks.append({"passed":value, "label":label})
 if not value: state("error:" + label)
 return value

func frames(count: int = 3) -> void:
 for i in count: await get_tree().process_frame

func wait_for_capture(stage: String) -> bool:
 state(stage + "-ready")
 for i in 6000:
  if FileAccess.file_exists("user://ios-capture-command.txt") and FileAccess.get_file_as_string("user://ios-capture-command.txt").strip_edges() == stage:
   return true
  await get_tree().process_frame
 state("error:capture-command-timeout:" + stage)
 return false

func action_named(text: String):
 for button in game.economy_flow.extra_buttons:
  if button.text == text: return button
 return null

func run_capture() -> void:
 state("waiting-for-game")
 for i in 600:
  game = get_tree().current_scene
  if game != null and game.has_method("make_snapshot") and game.drop_guide != null: break
  await get_tree().process_frame
 if game == null or not game.has_method("make_snapshot"): state("error:game-unavailable"); return
 await frames(6)
 game.set_physics_process(false)
 clearance = power_clearance()
 if not expect(clearance.passed, "Power artwork labels and counts clear the bowl with 44pt minimum touch targets"): return
 if not expect(not game.modal.visible, "Fresh run opens without a modal"): return
 if not await wait_for_capture("initial"): return
 game.options_button.pressed.emit()
 await frames(4)
 if not expect(game.modal.visible and game.modal_title.text == "Settings", "Settings opens through actual button handler"): return
 if not expect(not game.ribbon.interaction_enabled, "Settings blocks collection gestures"): return
 if not await wait_for_capture("settings"): return
 action_named("New run").pressed.emit()
 await frames(4)
 if not expect(game.modal_title.text == "New run?", "New run asks before discarding a tray"): return
 if not await wait_for_capture("new-run-confirm"): return
 game.cancel_button.pressed.emit()
 await frames(4)
 if not expect(game.modal_title.text == "Settings", "Keep playing returns to Settings"): return
 game.confirm_button.pressed.emit()
 await frames(4)
 if not expect(not game.modal.visible and game.pause_reasons.is_empty(), "Done closes Settings and resumes"): return
 # Repeat the same real menu flow to reveal lingering modal or input state.
 game.options_button.pressed.emit()
 await frames(3)
 action_named("How to play").pressed.emit()
 await frames(3)
 if not expect(not game.modal.visible and game.drop_guide.replaying, "How to play closes Settings and arms the current guide"): return
 game.drop_guide._process(game.drop_guide.HELP_DELAY + 2.0)
 game.drop_guide.set_process(false)
 if not expect(game.drop_guide.visible, "Guide Slide pose is visible in dedicated capture variant"): return
 await frames(2)
 if not await wait_for_capture("guide"): return
 game.drop_guide.interrupt()
 if not expect(not game.drop_guide.visible, "Guide interruption dismisses its presentation"): return
 game.ribbon.set_scroll(0)
 await frames(2)
 if not await wait_for_capture("collection-left"): return
 # Route a real drag event through the existing collection handler.
 var point: Vector2 = game.ribbon.get_global_transform_with_canvas() * (game.ribbon.size * 0.5)
 var touch := InputEventScreenTouch.new(); touch.index = 7; touch.position = point; touch.pressed = true
 game.ribbon.route_input(touch)
 var drag := InputEventScreenDrag.new(); drag.index = 7; drag.position = point - Vector2(5000, 0)
 game.ribbon.route_input(drag)
 touch.pressed = false; touch.position = drag.position; game.ribbon.route_input(touch)
 if not expect(is_equal_approx(game.ribbon.scroll_offset, game.ribbon.max_scroll()) and game.ribbon.pointers.is_empty(), "Collection swipe reaches the end and releases its pointer"): return
 await frames(2)
 if not await wait_for_capture("collection-right"): return
 game.ribbon.set_scroll(0)
 # Exercise the actual game's lifecycle handlers with simulated notifications;
 # this does not claim physical-device OS interruption coverage.
 game._notification(NOTIFICATION_APPLICATION_PAUSED)
 await frames(2)
 if not expect(game.pause_reasons.has("background") and game.input.owner == game.input.NO_POINTER, "Background handler pauses and cancels gameplay input"): return
 game._notification(NOTIFICATION_APPLICATION_RESUMED)
 await frames(3)
 if not expect(game.modal.visible and game.modal_title.text == "Ready when you are", "Foreground handler shows the pause/resume card"): return
 if not await wait_for_capture("pause-resume"): return
 game.confirm_button.pressed.emit()
 await frames(3)
 if not expect(not game.modal.visible and game.pause_reasons.is_empty(), "Resume clears only the interrupted pause flow"): return
 # Render the real loss menu with an empty tray fixture; no fake earned rewards.
 game.game_over = true
 game.economy_flow.show_loss()
 await frames(3)
 if not expect(game.modal.visible and game.modal_title.text == "Nice run!", "Real loss menu renders the no-continue case"): return
 if not await wait_for_capture("loss"): return
 game.confirm_button.pressed.emit()
 await frames(4)
 if not expect(not game.game_over and not game.modal.visible, "Loss New run returns to a playable tray"): return
 completed = true
 var output := {"checks":checks, "scope":"Controlled UI fixture; renderer and simulator identity evidenced separately; guide pose held, lifecycle notifications simulated; no physical-device QA", "safe_rect":str(game.ui_safe_rect), "ribbon_rect":str(Rect2(game.ribbon.position, game.ribbon.size)), "viewport":str(game.get_viewport_rect()), "power_clearance":clearance}
 var file := FileAccess.open("user://ios-capture-results.json", FileAccess.WRITE)
 if file: file.store_string(JSON.stringify(output)); file.close()
 print("IOS_CAPTURE_RESULTS ", JSON.stringify(output))
 state("complete:visual-and-interrupted-flows")

func power_clearance() -> Dictionary:
 var pixel_width := float(DisplayServer.screen_get_size().x)
 var screen_scale := maxf(1.0, DisplayServer.screen_get_scale())
 var point_width := pixel_width / screen_scale
 var points_per_unit: float = point_width / game.get_viewport_rect().size.x
 var bowl_top := float(game.layout.rear_visual_top_y)
 var controls: Array = []
 var passed := true
 for kind in game.power_buttons:
  var button = game.power_buttons[kind]
  var local: Rect2 = button.presentation_bounds()
  var visible := Rect2(game.hud.position + button.position + local.position, local.size)
  var hit := Rect2(game.hud.position + button.position, button.size)
  var gap := bowl_top - visible.end.y
  var taps: Vector2 = button.size * points_per_unit
  var good: bool = button.flat_power_rail and gap >= 15.9 and bowl_top - hit.end.y >= 15.9 and taps.x >= 44.0 and taps.y >= 44.0 and game.ui_safe_rect.encloses(visible)
  passed = passed and good
  controls.append({"power":kind,"passed":good,"style":"standalone-flat-rail-b","visible_bounds":str(visible),"gap_logical":gap,"tap_size_points":str(taps),"art_diameter":button.power_diameter()})
 return {"passed":passed,"screen_pixels_width":pixel_width,"screen_scale":screen_scale,"point_width":point_width,"bowl_top":bowl_top,"controls":controls}
