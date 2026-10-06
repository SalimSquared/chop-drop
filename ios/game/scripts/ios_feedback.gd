extends Node
# Uses Godot's built-in haptic API, which respects device vibration settings.
var game
var enabled := OS.get_name() == "iOS"
var last_pulse_usec := -1000000
var clock: Callable = func(): return Time.get_ticks_usec()
var vibrator: Callable = func(duration: int, amplitude: float): Input.vibrate_handheld(duration, amplitude)

func configure(owner_game) -> void:
 game = owner_game
 enabled = enabled and not game.testing
 game.ordinary_drop_committed.connect(func(): pulse("drop"))
 game.merge_committed.connect(func(_record: Dictionary): pulse("merge"))

func pulse(kind: String) -> bool:
 if not enabled or game == null or game.pause_reasons.has("background"):
  return false
 var now: int = clock.call()
 if now - last_pulse_usec < 100000: return false
 var values: Dictionary = {"ui": [15, 0.18], "drop": [20, 0.25], "merge": [30, 0.35]}
 if not values.has(kind): return false
 last_pulse_usec = now
 vibrator.call(int(values[kind][0]), float(values[kind][1]))
 return true
