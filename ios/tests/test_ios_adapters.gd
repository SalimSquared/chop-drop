extends SceneTree
const Motion = preload("res://scripts/ios_motion.gd")
const Feedback = preload("res://scripts/ios_feedback.gd")
var checks := 0
var failures := 0
class SensorFixture extends RefCounted:
 var raw := Vector3(0, 9.80665, 0)
 var gravity := Vector3(0, 9.80665, 0)
 var ticks := 1000000
 var frame := 1
 func vectors() -> Dictionary: return {"accelerometer": raw, "gravity": gravity}
 func clock() -> int: return ticks
 func frames() -> int: return frame
 func advance() -> void: ticks += 20000; frame += 1
class FeedbackFixture extends RefCounted:
 signal ordinary_drop_committed
 signal merge_committed(record: Dictionary)
 var testing := false
 var pause_reasons: Dictionary = {}
 var ticks := 1000000
 var pulses: Array = []
 func clock() -> int: return ticks
 func vibrate(duration: int, amplitude: float) -> void: pulses.append([duration, amplitude])

func expect(value: bool, label: String) -> void:
 checks += 1
 if value: print("PASS ", label)
 else: failures += 1; push_error("FAIL " + label)

func reading(adapter) -> Dictionary: return JSON.parse_string(adapter.sample())
func warm(adapter, fixture: SensorFixture) -> Dictionary:
 var value: Dictionary = {}
 for i in 18:
  value = reading(adapter)
  fixture.advance()
 return value

func _initialize() -> void:
 if not "--test-mode" in OS.get_cmdline_user_args(): quit(2); return
 call_deferred("run_tests")

func run_tests() -> void:
 var fixture := SensorFixture.new()
 var adapter = Motion.new(fixture.vectors, fixture.clock, fixture.frames)
 adapter.platform_supported = false
 expect(not JSON.parse_string(adapter.capabilities()).accelerometer, "Non-iOS adapter does not advertise sensor access")
 adapter.platform_supported = true
 expect(JSON.parse_string(adapter.capabilities()).accelerometer, "Valid built-in sensor data can be advertised")
 expect(not reading(adapter).listening, "Stopped sensor cannot supply motion")
 adapter.start()
 expect(not reading(adapter).calibrated, "Starting requires quiet calibration before phone use")
 var packet := warm(adapter, fixture)
 expect(packet.calibrated, "Quiet calibration requires at least 15 frames and 250ms")
 expect(is_zero_approx(packet.x) and is_zero_approx(packet.y), "Resting gravity does not move the pile")
 fixture.raw.x = 2.0
 packet = reading(adapter)
 expect(is_equal_approx(packet.x, 2.0), "Phone horizontal movement preserves m/s2 units")
 fixture.advance()
 fixture.raw = fixture.gravity + Vector3(0, 1, 0)
 packet = reading(adapter)
 expect(is_equal_approx(packet.y, -1.0), "Device Y-up maps to the existing game Y-down contract")
 fixture.ticks += 220000
 packet = reading(adapter)
 expect(packet.age_s > 0.12, "Same-frame cached readings age beyond the existing stale limit")
 fixture.frame += 1
 packet = reading(adapter)
 expect(not packet.calibrated, "A polling interruption requires fresh calibration")
 adapter.stop()
 expect(not reading(adapter).listening and not reading(adapter).calibrated, "Stop clears readiness and stops adapter sampling")
 fixture = SensorFixture.new()
 fixture.raw.x = 2.0
 adapter = Motion.new(fixture.vectors, fixture.clock, fixture.frames)
 adapter.platform_supported = true
 adapter.start()
 packet = warm(adapter, fixture)
 expect(not packet.calibrated, "Movement during calibration is never learned as a persistent offset")
 fixture.raw = Vector3.ZERO
 fixture.advance()
 expect(not JSON.parse_string(adapter.capabilities()).accelerometer, "Missing simulator/sensor data leaves touch fallback available")
 expect(reading(adapter).age_s == 999.0, "Missing data supplies no usable motion")
 fixture.raw = Vector3(INF, 0, 0)
 fixture.advance()
 expect(not reading(adapter).calibrated, "Non-finite sensor readings invalidate readiness")
 fixture.raw = Vector3(101, 0, 0)
 fixture.advance()
 expect(not reading(adapter).calibrated, "Out-of-envelope sensor readings invalidate readiness")
 fixture = SensorFixture.new()
 fixture.gravity = Vector3.ZERO
 adapter = Motion.new(fixture.vectors, fixture.clock, fixture.frames)
 adapter.platform_supported = true
 adapter.start()
 packet = warm(adapter, fixture)
 expect(packet.calibrated and is_zero_approx(packet.x), "Accelerometer-only gravity fallback calibrates without drift")
 fixture.raw.x = 2.0
 packet = reading(adapter)
 expect(packet.x > 1.0 and packet.x < 2.0, "Gravity fallback retains bounded transient motion")
 var haptic_fixture := FeedbackFixture.new()
 var feedback = Feedback.new()
 feedback.enabled = true
 feedback.clock = haptic_fixture.clock
 feedback.vibrator = haptic_fixture.vibrate
 feedback.configure(haptic_fixture)
 expect(feedback.pulse("ui"), "UI haptic is routed through the built-in API adapter")
 expect(haptic_fixture.pulses.size() == 1 and haptic_fixture.pulses[0][0] == 15, "UI feedback is a short restrained pulse")
 expect(not feedback.pulse("merge"), "Same-frame haptic bursts are debounced")
 haptic_fixture.ticks += 100000
 haptic_fixture.ordinary_drop_committed.emit()
 expect(haptic_fixture.pulses.size() == 2 and haptic_fixture.pulses[1][0] == 20, "Only committed ordinary drops trigger drop feedback")
 haptic_fixture.ticks += 100000
 haptic_fixture.merge_committed.emit({})
 expect(haptic_fixture.pulses.size() == 3 and haptic_fixture.pulses[2][0] == 30, "Committed merges trigger bounded feedback")
 haptic_fixture.pause_reasons.background = true
 haptic_fixture.ticks += 100000
 expect(not feedback.pulse("ui"), "Background suspension prevents haptic feedback")
 expect(not feedback.pulse("unknown"), "Unknown haptic kinds are ignored")
 var isolated := FeedbackFixture.new()
 isolated.testing = true
 var isolated_feedback = Feedback.new()
 isolated_feedback.enabled = true
 isolated_feedback.configure(isolated)
 expect(not isolated_feedback.enabled, "Test-mode games cannot vibrate real hardware")
 feedback.free()
 isolated_feedback.free()
 print("IOS_ADAPTER_CONTRACT_RESULT ", JSON.stringify({"checks":checks,"failures":failures,"scope":"synthetic contracts only; physical iPhone shake and haptics require device QA"}))
 quit(0 if failures == 0 else 1)
