class_name ChopMotionShake
extends Node
const Inertia = preload ( "res://scripts/motion_inertia.gd" )
const Pad = preload ( "res://scripts/flick_pad.gd" )
var game : ChopGame
var configuration : Dictionary
var filter : = Inertia . new ( )
var state : Dictionary = { "version" : 1 , "active" : false , "remaining" : 0.0 , "budget" : 0.0 , "mode" : "touch" , "operation" : "" }
var native : Object
var sensor_started : = false
var last_sample : = Vector2 . ZERO
var sample_age : = 999.0
var timestamp : = ""
var needs_resume : = false
var prepared : = false
var starting : = false
var must_persist : = false
var ui_mode : = ""
var mode_choice : = "touch"
var status : Label
var stop_button : Button
var pad : ChopFlickPad
var controls : Array = [ ]
var touch_position : = Vector2 . ZERO
var touch_previous : = Vector2 . ZERO
var touch_velocity : = Vector2 . ZERO
var touch_owner : = false
var last_acceleration : = Vector2 . ZERO
var synthetic_packet : Dictionary = { }
func configure ( owner_game : ChopGame ) -> void :
 game = owner_game
 configuration = JSON . parse_string ( FileAccess . get_file_as_string ( "res://data/motion_input.json" ) )
 filter . configure ( configuration )
 if Engine . has_singleton ( "ChopMotionNative" ) : native = Engine . get_singleton ( "ChopMotionNative" )
 elif OS.get_name() == "iOS": native = preload("res://scripts/ios_motion.gd").new()
 status = game . _label ( "" , Rect2 ( 145 , 237 , 430 , 40 ) , 22 , Color ( "06113d" ) )
 status . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 stop_button = game . _button ( "Stop" , Rect2 ( 574 , 1200 , 106 , 96 ) , stop , true )
 pad = Pad . new ( ) ; pad . position = Vector2 ( 100 , 1200 ) ; pad . size = Vector2 ( 420 , 70 ) ; game . ui . add_child ( pad )
 pad . preview . connect ( func ( v : Vector2 ) : touch_position = v ; touch_owner = true )
 pad . released . connect ( func ( _v : Vector2 ) : touch_owner = false ; touch_position = Vector2 . ZERO )
 pad . canceled . connect ( func ( ) : touch_owner = false ; touch_position = Vector2 . ZERO ; touch_previous = Vector2 . ZERO ; touch_velocity = Vector2 . ZERO )
 controls = [ stop_button , pad ]
 update_view ( )
func reset ( ) -> void :
 stop_sensor ( ) ; filter . reset ( ) ; needs_resume = false ; prepared = false ; ui_mode = ""
 state = { "version" : 1 , "active" : false , "remaining" : 0.0 , "budget" : 0.0 , "mode" : "touch" , "operation" : "" }
 reset_touch ( ) ; update_view ( )
func snapshot ( ) -> Dictionary : return state . duplicate ( true )
func restore ( value : Dictionary ) -> void :
 stop_sensor ( ) ; state = value . duplicate ( true ) ; filter . reset ( ) ; reset_touch ( )
 needs_resume = bool ( state . active ) ; prepared = false ; ui_mode = ""
 update_view ( )
func capabilities ( ) -> Dictionary :
 if game . testing and not synthetic_packet . is_empty ( ) : return { "accelerometer" : true }
 if not native : return { }
 var value : Variant = JSON . parse_string ( native . capabilities ( ) )
 return value if value is Dictionary else { }
func start_sensor ( ) -> void :
 if native and not sensor_started : native . start ( ) ; sensor_started = true
func stop_sensor ( ) -> void :
 if native and sensor_started : native . stop ( )
 sensor_started = false ; timestamp = "" ; last_sample = Vector2 . ZERO ; sample_age = 999
func packet ( ) -> Dictionary :
 if game . testing and not synthetic_packet . is_empty ( ) : return synthetic_packet
 if not native : return { }
 var value : Variant = JSON . parse_string ( native . sample ( ) )
 return value if value is Dictionary else { }
func healthy ( ) -> bool :
 var p : = packet ( )
 return bool ( p . get ( "listening" , false ) ) and bool ( p . get ( "calibrated" , false ) ) and float ( p . get ( "age_s" , 999 ) ) <= float ( configuration . stale_s )
func prepare ( ) -> bool :
 if state . active or game . foods . is_empty ( ) or game . game_over or not game . pause_reasons . is_empty ( ) or game . power_set . busy ( ) or ( game . pile_powers and game . pile_powers . busy ( ) ) or int ( game . wallet . shake ) <= 0 : return false
 game . input . cancel ( ) ; game . set_pause_reason ( "motion_ready" , true ) ; prepared = true
 var caps : = capabilities ( ) ; mode_choice = "sensor" if caps . get ( "accelerometer" , false ) or caps . get ( "linear_acceleration" , false ) else "touch"
 if mode_choice == "sensor" : start_sensor ( )
 show_card ( false )
 return true
func show_card ( resuming : bool ) -> void :
 ui_mode = "resume" if resuming else "ready"
 game . economy_flow . close ( )
 game . set_pause_reason ( "motion_ready" , true )
 game . _show_modal ( "Shake" , "Shake gently\n3 seconds" if not resuming else "%ss left\nResume gently" % snappedf ( float ( state . remaining ) , 0.1 ) , "Resume phone" if resuming else "Start phone · 1 use" , "Cancel" if not resuming else "End" )
 game . modal . set_meta ( "action_owner" , "motion" )
 var art : = TextureRect . new ( ) ; art . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 art . texture = load ( "res://assets/ui/swipe_hint.svg" if mode_choice == "touch" else "res://assets/ui/shake_hand_phone.png" )
 art . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED ; art . mouse_filter = Control . MOUSE_FILTER_IGNORE
 game . modal . add_child ( art ) ; game . economy_flow . card_art . append ( art )
 game . economy_flow . extra ( "Start touch · 1 use" if not resuming else "Resume touch" , Rect2 ( ) , func ( ) : start ( "touch" , resuming ) )
 game . economy_flow . extra_buttons . back ( ) . set_meta ( "menu_role" , "secondary" )
 game . confirm_button . disabled = mode_choice == "touch" or not healthy ( )
 if mode_choice == "touch" : game . modal_body . text = "Swipe the touch pad\n3 seconds · 1 use" if not resuming else "%ss left · No extra use\nSwipe the touch pad" % snappedf ( float ( state . remaining ) , 0.1 )
 game . economy_flow . _present ( [ { "node" : art , "height" : 150.0 if mode_choice == "touch" else 190.0 } , { "node" : game . modal_body } ] , [ game . confirm_button , game . economy_flow . extra_buttons . back ( ) , game . cancel_button ] )

func show_resume ( ) -> void :
 if not state . active : return
 needs_resume = true ; stop_sensor ( ) ; filter . reset ( ) ; reset_touch ( )
 mode_choice = state . mode
 if mode_choice == "sensor" : start_sensor ( )
 show_card ( true )
func start ( mode : String , resuming : bool = false ) -> bool :
 if game . modal . get_meta ( "action_owner" , "" ) != "motion" : return false
 if game . pause_reasons . has ( "background" ) or game . game_over or game . foods . is_empty ( ) : return false
 if mode == "sensor" and not healthy ( ) : return false
 if game . pause_reasons . has ( "motion_save" ) :
  if not game . checkpoint ( ) : return false
  game . set_pause_reason ( "motion_save" , false )
 if resuming :
  if not state . active or float ( state . remaining ) <= 0 : return false
  state . mode = mode
 else :
  if not prepared or state . active or int ( game . wallet . shake ) <= 0 : return false
  var before : = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
  var id : = "motion:%s:%s" % [ game . generation , Time . get_ticks_usec ( ) ]
  after . wallet . shake = int ( after . wallet . shake ) - 1
  after . stats . powers . shake = int ( after . stats . powers . shake ) + 1 ; after . assisted = true
  after . motion_shake = { "version" : 1 , "active" : true , "remaining" : float ( configuration . duration_s ) , "budget" : float ( configuration . cumulative_delta_v_budget ) , "mode" : mode , "operation" : id }
  after . shake = { "active" : true , "pulse" : 0 , "elapsed" : 0.0 , "grace" : 0.0 }
  starting = true
  var outcome : int = game . economy_flow . _commit ( before , after , id ) if game . economy_flow . enabled else ( 1 if game . testing or game . store . commit_operation ( before , after , id ) else 0 )
  if outcome == 0 : starting = false ; return false
  if outcome == 1 :
   game . wallet = after . wallet . duplicate ( true ) ; game . stats = after . stats . duplicate ( true ) ; game . assisted = true
   game . shake = after . shake . duplicate ( true ) ; state = after . motion_shake . duplicate ( true )
   game . _update_power_buttons ( )
  starting = false
 prepared = false ; needs_resume = false ; ui_mode = "" ; filter . reset ( ) ; reset_touch ( )
 game . economy_flow . hide_extras ( ) ; game . _hide_modal ( )
 for reason in [ "motion_ready" , "resume" , "user" ] : game . set_pause_reason ( reason , false )
 if mode == "sensor" : start_sensor ( )
 else : stop_sensor ( )
 game . toast_time = 0 ; game . toast_label . text = ""
 game . audio . cue ( "power" ) ; game . dirty = true ; must_persist = true ; game . checkpoint ( ) ; update_view ( ) ; return true
func confirm ( ) -> bool :
 if ui_mode . is_empty ( ) or game . modal . get_meta ( "action_owner" , "" ) != "motion" : return false
 start ( mode_choice , ui_mode == "resume" ) ; return true
func cancel ( ) -> bool :
 if ui_mode . is_empty ( ) or game . modal . get_meta ( "action_owner" , "" ) != "motion" : return false
 if ui_mode == "resume" : stop ( )
 else : abandon_ready ( )
 return true
func abandon_ready ( ) -> void :
 if state . active : return
 prepared = false ; ui_mode = "" ; stop_sensor ( ) ; game . economy_flow . hide_extras ( ) ; game . _hide_modal ( ) ; game . set_pause_reason ( "motion_ready" , false )
func reset_touch ( ) -> void :
 touch_position = Vector2 . ZERO ; touch_previous = Vector2 . ZERO ; touch_velocity = Vector2 . ZERO ; touch_owner = false
 if pad : pad . cancel ( )
func stop ( ) -> void :
 state . active = false ; state . remaining = 0.0 ; needs_resume = false ; prepared = false ; ui_mode = ""
 stop_sensor ( ) ; filter . reset ( ) ; reset_touch ( )
 game . shake . active = false ; game . shake . grace = float ( game . tuning . powers . shake . post_action_danger_grace_s )
 game . economy_flow . hide_extras ( ) ; game . _hide_modal ( ) ; game . set_pause_reason ( "motion_ready" , false )
 game . dirty = true ; must_persist = true
 var saved : bool = game . checkpoint ( )
 update_view ( )
 if saved : game . _restore_interruption_modal ( )
func interrupt ( ) -> void :
 stop_sensor ( ) ; filter . reset ( ) ; reset_touch ( )
 if state . active : needs_resume = true
 if prepared : prepared = false ; ui_mode = "" ; game . economy_flow . hide_extras ( ) ; game . set_pause_reason ( "motion_ready" , false )
func tick ( delta : float ) -> void :
 if not state . active or needs_resume or not game . pause_reasons . is_empty ( ) or game . game_over : return
 var step : = minf ( delta , float ( state . remaining ) )
 var input_value : = Vector2 . ZERO
 if state . mode == "sensor" :
  var p : = packet ( )
  if not bool ( p . get ( "calibrated" , false ) ) or float ( p . get ( "age_s" , 999 ) ) > float ( configuration . stale_s ) : show_resume ( ) ; return
  input_value = Vector2 ( float ( p . get ( "x" , 0 ) ) , float ( p . get ( "y" , 0 ) ) )
  sample_age = float ( p . get ( "age_s" , 999 ) )
 else :
  var velocity : Vector2 = ( touch_position - touch_previous ) / maxf ( step , 0.0001 ) if touch_owner else Vector2 . ZERO
  input_value = ( velocity - touch_velocity ) / maxf ( step , 0.0001 ) / float ( configuration . touch_units_per_metre )
  touch_previous = touch_position ; touch_velocity = velocity ; sample_age = 0.0
 var acceleration_value : = filter . acceleration ( input_value , sample_age , step )
 var cost : = acceleration_value . length ( ) * step
 if cost > float ( state . budget ) and cost > 0 : acceleration_value *= float ( state . budget ) / cost ; cost = float ( state . budget )
 state . budget = maxf ( 0 , float ( state . budget ) - cost )
 last_acceleration = acceleration_value
 for food : ChopFood in game . foods . values ( ) :
  var addition : = filter . bounded_delta ( food . linear_velocity , acceleration_value , step )
  if addition . length_squared ( ) > 0.0001 :
   food . sleeping = false ; food . apply_central_force ( addition / maxf ( delta , 0.0001 ) * food . mass )
 state . remaining = maxf ( 0 , float ( state . remaining ) - step )
 game . shake . elapsed = float ( configuration . duration_s ) - float ( state . remaining )
 game . dirty = true ; must_persist = true
 if float ( state . remaining ) <= 1e-06 : stop ( )
 update_view ( )
func update_view ( ) -> void :
 if not status : return
 if state . active and not game . pause_reasons . is_empty ( ) and ui_mode . is_empty ( ) and not needs_resume : interrupt ( )
 var open : = bool ( state . active ) and not needs_resume and game . pause_reasons . is_empty ( )
 status . visible = open ; stop_button . visible = open ; pad . visible = open and state . mode == "touch"
 status . position = Vector2 ( 440 , game . footer_y ( ) + 60 ) if state . mode == "touch" else Vector2 ( 42 , game . footer_y ( ) + 30 )
 status . size = Vector2 ( 104 , 32 ) if state . mode == "touch" else Vector2 ( 510 , 38 )
 stop_button . position = Vector2 ( 574 , game . footer_y ( ) ) ; stop_button . size = Vector2 ( 106 , 96 )
 pad . position = Vector2 ( 42 , game . footer_y ( ) ) ; pad . size = Vector2 ( 510 , 96 )
 status . text = ( "%ss" if state . mode == "touch" else "Shake gently · %ss" ) % snappedf ( float ( state . remaining ) , 0.1 )
 if not ui_mode . is_empty ( ) and mode_choice == "sensor" :
  var sensor_ready : bool = healthy ( )
  game . confirm_button . disabled = not sensor_ready
  game . modal_body . text = ( "Shake gently\n3 seconds · 1 use" if sensor_ready else "Hold still briefly\n3 seconds · 1 use" ) if ui_mode == "ready" else ( "%ss left · No extra use\nShake gently" if sensor_ready else "%ss left · No extra use\nHold still briefly" ) % snappedf ( float ( state . remaining ) , 0.1 )
 if game and game . ready_visual and open : game . ready_visual . hide ( )

func save_failed ( ) -> void :
 interrupt ( ) ; game . set_pause_reason ( "motion_save" , true )
 if state . active : show_resume ( )
 else :
  game . _show_modal ( "Save paused" , "Retry saving to continue" , "Retry" , "" )
  game . cancel_button . hide ( )
