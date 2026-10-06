extends RefCounted
# iOS-only adapter for the existing motion packet contract. No native plugin,
# network, permission request, or saved raw motion data. Built-in Input readings
# have no sensor timestamp; freshness here bounds game-frame polling, not hardware.
const STANDARD_GRAVITY := 9.80665
var platform_supported := OS.get_name() == "iOS"
var listening := false
var read_vectors: Callable
var now_usec: Callable
var frame_number: Callable
var previous_usec := 0
var last_frame := -1
var calibration_start := 0
var calibration_count := 0
var calibrated := false
var gravity_estimate := Vector3.ZERO
var bias := Vector3.ZERO
var packet_value: Dictionary = {}

func _init(reader: Callable = Callable(), clock: Callable = Callable(), frames: Callable = Callable()) -> void:
 read_vectors = reader
 now_usec = clock if clock.is_valid() else func(): return Time.get_ticks_usec()
 frame_number = frames if frames.is_valid() else func(): return Engine.get_process_frames()

func _builtin_vectors() -> Dictionary:
 return {"accelerometer": Input.get_accelerometer(), "gravity": Input.get_gravity()}

func _valid_vector(value: Variant) -> bool:
 return value is Vector3 and value.is_finite() and maxf(absf(value.x), maxf(absf(value.y), absf(value.z))) <= 100.0

func capabilities() -> String:
 var values: Dictionary = read_vectors.call() if read_vectors.is_valid() else _builtin_vectors()
 var raw: Variant = values.get("accelerometer", Vector3.ZERO)
 var available: bool = platform_supported and _valid_vector(raw) and raw.length() > 0.1
 return JSON.stringify({"version": 1, "accelerometer": available, "linear_acceleration": false, "source": "Godot Input iOS"})

func start() -> void:
 stop()
 listening = platform_supported

func stop() -> void:
 listening = false
 previous_usec = 0
 last_frame = -1
 _reset_calibration()
 packet_value = _packet(Vector3.ZERO, false, 0)

func _reset_calibration() -> void:
 calibration_start = 0
 calibration_count = 0
 calibrated = false
 gravity_estimate = Vector3.ZERO
 bias = Vector3.ZERO

func _packet(value: Vector3, ready: bool, timestamp: int) -> Dictionary:
 return {"version": 1, "listening": listening, "calibrated": ready, "timestamp": str(timestamp), "age_s": 999.0 if timestamp == 0 else 0.0, "x": value.x, "y": -value.y, "z": value.z, "kind": "godot_input_ios"}

func sample() -> String:
 var now: int = now_usec.call()
 var frame: int = frame_number.call()
 if not listening:
  return JSON.stringify(_packet(Vector3.ZERO, false, 0))
 if frame == last_frame and not packet_value.is_empty():
  var same := packet_value.duplicate()
  var timestamp := int(same.timestamp)
  same.age_s = 999.0 if timestamp == 0 else maxf(0.0, float(now - timestamp) / 1000000.0)
  return JSON.stringify(same)
 last_frame = frame
 var values: Dictionary = read_vectors.call() if read_vectors.is_valid() else _builtin_vectors()
 var raw_value: Variant = values.get("accelerometer", Vector3.ZERO)
 var gravity_value: Variant = values.get("gravity", Vector3.ZERO)
 if not _valid_vector(raw_value) or raw_value.length() < 0.1 or now <= previous_usec:
  _reset_calibration()
  packet_value = _packet(Vector3.ZERO, false, 0)
  return JSON.stringify(packet_value)
 var dt := 0.02 if previous_usec == 0 else float(now - previous_usec) / 1000000.0
 if dt > 0.2:
  _reset_calibration()
 previous_usec = now
 var raw: Vector3 = raw_value
 if _valid_vector(gravity_value) and absf(gravity_value.length() - STANDARD_GRAVITY) <= 0.75:
  gravity_estimate = gravity_value
 else:
  if calibration_count == 0 and not calibrated: gravity_estimate = raw
  gravity_estimate = gravity_estimate.lerp(raw, 1.0 - exp(-dt / 0.35))
 var residual := raw - gravity_estimate
 if not calibrated:
  if residual.length() > 0.20 or absf(raw.length() - STANDARD_GRAVITY) > 0.35:
   _reset_calibration()
   packet_value = _packet(Vector3.ZERO, false, now)
   return JSON.stringify(packet_value)
  if calibration_count == 0: calibration_start = now
  calibration_count += 1
  bias += (residual - bias) / float(calibration_count)
  calibrated = calibration_count >= 15 and now - calibration_start >= 250000
  packet_value = _packet(Vector3.ZERO, false, now)
 else:
  packet_value = _packet(residual - bias, true, now)
 return JSON.stringify(packet_value)
