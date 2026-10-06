extends Control

const HAND = preload ( "res://assets/ui/guide_hand.svg" )
const IDLE_SECONDS : = 10.0
const HELP_DELAY : = 1.2
const DEMO_SECONDS : = 5.4
const REPEAT_DELAY : = 30.0
const MAX_IDLE_DEMOS : = 2
const STILL_SPEED : = 12.0
const STILL_ANGULAR_SPEED : = 0.2
var game
var completed : = false
var replaying : = false
var preference_path : = ""
var preference_writable : = true
var pending_write : = false
var save_error : = ""
var pointers : Dictionary = { }
var elapsed : = 0.0
var blocked_last_frame : = true
var cue_time : = 0.0
var presenting : = false
var demos_shown : = 0
var wait_seconds : = IDLE_SECONDS
var ink : = Color ( "a36b2a" )
var gold : = Color ( "efb83e" )

func configure ( owner_game , saved : Dictionary , path_override : String = "" ) -> void :
 game = owner_game
 name = "IdleDropGuide"
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 focus_mode = Control . FOCUS_NONE
 accessibility_name = "Touch anywhere inside the tray. Slide to position if you like, then lift to drop."
 position = Vector2 . ZERO ; size = Vector2 ( 720 , 1280 )
 visible = false
 preference_path = path_override if not path_override . is_empty ( ) else "" if game . testing else game . economy_flow . profile + "/drop-guide-v1.json"
 if not preference_path . is_empty ( ) and FileAccess . file_exists ( preference_path ) :
  var value : Variant = JSON . parse_string ( FileAccess . get_file_as_string ( preference_path ) )
  if value is Dictionary and value . get ( "version" ) == 1 and typeof ( value . get ( "completed" ) ) == TYPE_BOOL :
   completed = value . completed
  else :

   preference_writable = false ; completed = true
   save_error = "Unrecognized guide preference preserved"
 if not completed and experienced ( saved ) :
  completed = true ; pending_write = true ; persist_if_needed ( )
 game . ordinary_drop_committed . connect ( drop_succeeded )

func experienced ( saved : Dictionary ) -> bool :
 return int ( saved . get ( "stats" , { } ) . get ( "drops" , 0 ) ) > 0 or int ( saved . get ( "score" , 0 ) ) > 0 or not saved . get ( "foods" , [ ] ) . is_empty ( ) or not saved . get ( "discovered" , [ ] ) . is_empty ( ) or not saved . get ( "economy" , { } ) . get ( "claimed_foods" , [ ] ) . is_empty ( )

func persist_if_needed ( ) -> void :
 if not pending_write or not preference_writable or preference_path . is_empty ( ) : return
 var directory : = ProjectSettings . globalize_path ( preference_path . get_base_dir ( ) )
 if DirAccess . make_dir_recursive_absolute ( directory ) != OK :
  save_error = "Guide preference directory unavailable" ; return
 var file : = FileAccess . open ( preference_path + ".tmp" , FileAccess . WRITE )
 if file == null : save_error = "Guide preference write unavailable" ; return
 file . store_string ( JSON . stringify ( { "version" : 1 , "completed" : true } ) ) ; file . flush ( )
 var error : = file . get_error ( ) ; file . close ( )
 if error != OK or DirAccess . rename_absolute ( ProjectSettings . globalize_path ( preference_path + ".tmp" ) , ProjectSettings . globalize_path ( preference_path ) ) != OK :
  save_error = "Guide preference could not be committed" ; return
 pending_write = false ; save_error = ""

func drop_succeeded ( ) -> void :

 if not completed : completed = true ; pending_write = true
 replaying = false ; interrupt ( )
 persist_if_needed ( )

func replay ( ) -> void :
 interrupt ( )
 replaying = true

func interrupt ( ) -> void :
 replaying = false
 visible = false ; elapsed = 0.0 ; blocked_last_frame = true ; pointers . clear ( )
 presenting = false ; cue_time = 0.0 ; demos_shown = 0 ; wait_seconds = IDLE_SECONDS

func observe_input ( event : InputEvent ) -> void :
 var pointer : int = -999
 if event is InputEventScreenTouch :
  pointer = event . index
  if event . pressed and not event . canceled : pointers [ pointer ] = true
  else : pointers . erase ( pointer )
 elif event is InputEventMouseButton and event . button_index == MOUSE_BUTTON_LEFT :
  pointer = -1
  if event . pressed : pointers [ pointer ] = true
  else : pointers . erase ( pointer )
 if pointer != -999 :
  visible = false ; elapsed = 0.0 ; blocked_last_frame = true
  presenting = false ; cue_time = 0.0 ; demos_shown = 0 ; wait_seconds = IDLE_SECONDS ; replaying = false

func can_present ( ) -> bool :
 if not game . pause_reasons . is_empty ( ) or game . modal . visible or game . game_over : return false
 if not game . power . is_empty ( ) or ( game . power_set and game . power_set . busy ( ) ) or ( game . pile_powers and game . pile_powers . busy ( ) ) or ( game . motion_shake and game . motion_shake . state . active ) : return false
 if not pointers . is_empty ( ) or not game . ui_pointers . is_empty ( ) or not game . ribbon . pointers . is_empty ( ) or game . input . owner != game . input . NO_POINTER : return false
 if game . drop_lock > 0.0 or not game . input . queued . is_empty ( ) or game . economy_flow . blocked : return false

 for food : ChopFood in game . foods . values ( ) :
  if food . active and ( food . reserved or food . age < float ( game . tuning . merge . newborn_cooldown_s ) or not food . eligible or food . linear_velocity . length ( ) > STILL_SPEED or absf ( food . angular_velocity ) > STILL_ANGULAR_SPEED ) : return false
 return game . ribbon . visible and game . ribbon . layout_available and game . danger <= 0.0 and game . ready_visual . visible and game . spawn_clear ( game . ready_visual . position , game . ready_tier )

func _process ( delta : float ) -> void :
 if game == null : return
 if not can_present ( ) :
  visible = false ; elapsed = 0.0 ; blocked_last_frame = true ; presenting = false ; cue_time = 0.0 ; replaying = false

  wait_seconds = IDLE_SECONDS
  return
 if blocked_last_frame : elapsed = 0.0 ; blocked_last_frame = false
 var duration : = 6.0 if game . settings . reduced_motion else DEMO_SECONDS
 if presenting :
  cue_time += delta
 else :
  if not replaying and demos_shown >= MAX_IDLE_DEMOS : return
  elapsed += delta
  var delay : = HELP_DELAY if replaying else wait_seconds
  if elapsed < delay : return
  cue_time = elapsed - delay ; elapsed = 0.0 ; presenting = true
  if not replaying : demos_shown += 1
 if cue_time >= duration :
  visible = false ; presenting = false ; elapsed = 0.0 ; wait_seconds = REPEAT_DELAY
  if replaying :
   replaying = false ; demos_shown = 0 ; wait_seconds = IDLE_SECONDS
  return
 visible = true ; modulate . a = presentation_alpha ( ) ; queue_redraw ( )

func presentation_alpha ( ) -> float :
 return 1.0 if game . settings . reduced_motion else smoothstep ( 0.0 , 0.2 , cue_time ) * ( 1.0 - smoothstep ( 5.0 , DEMO_SECONDS , cue_time ) )

func panel_rect ( ) -> Rect2 :


 return Rect2 ( game . ribbon . position , game . ribbon . size )

func origin ( ) -> Vector2 :
 return panel_rect ( ) . position

func choreography ( time : float ) -> Dictionary :
 var movement : = smoothstep ( 1.1 , 2.65 , time )
 var release : = smoothstep ( 3.0 , 3.22 , time )
 var fall : = clampf ( ( time - 3.45 ) / 0.9 , 0.0 , 1.0 )
 var x : = lerpf ( 214.0 , 444.0 , movement )
 return { "finger" : Vector2 ( x , 103 ) , "food" : Vector2 ( x , 62 + fall * fall * 78 ) , "finger_alpha" : 1.0 - release , "contact" : time < 3.0 , "fall" : fall , "phase" : "Touch" if time < 1.1 else "Slide" if time < 3.0 else "Let go" if time < 4.35 else "Your turn" }

func _arrow ( a : Vector2 , b : Vector2 , alpha : float , back : bool = false ) -> void :
 var color : = Color ( gold , alpha )
 draw_line ( a , b , Color ( ink , alpha * 0.7 ) , 5 , true )
 draw_line ( a , b , color , 2.5 , true )
 var direction : = ( b - a ) . normalized ( )
 var side : = Vector2 ( - direction . y , direction . x )
 for end in ( [ b , a ] if back else [ b ] ) :
  var axis : = direction if end == b else - direction
  draw_polyline ( PackedVector2Array ( [ end - axis * 9 + side * 7 , end , end - axis * 9 - side * 7 ] ) , color , 3 , true )

func _hand ( tip : Vector2 , alpha : float ) -> void :
 draw_texture_rect ( HAND , Rect2 ( tip - Vector2 ( 20 , 5.4 ) , Vector2 ( 55 , 76 ) ) , false , Color ( 1 , 1 , 1 , alpha ) )

func _food ( at : Vector2 , alpha : float = 1.0 ) -> void :

 var id : String = game . catalog . item ( game . ready_tier ) . id
 var texture : Texture2D = game . ribbon . portraits [ id ] . texture
 var fit : Vector2 = texture . get_size ( ) * minf ( 46.0 / texture . get_width ( ) , 46.0 / texture . get_height ( ) )
 draw_texture_rect ( texture , Rect2 ( at - fit * 0.5 , fit ) , false , Color ( 1 , 1 , 1 , alpha ) )

func _surface ( ) -> void :

 var style : = StyleBoxFlat . new ( )
 style . bg_color = Color ( "fff1d6" ) ; style . border_color = Color ( "dfc28c" )
 style . set_border_width_all ( 1 ) ; style . set_corner_radius_all ( 16 )
 draw_style_box ( style , Rect2 ( 146 , 36 , 394 , 140 ) )
 draw_line ( Vector2 ( 165 , 163 ) , Vector2 ( 521 , 163 ) , Color ( "dbb46d" ) , 2 , true )

func _caption ( value : String , at : Vector2 , font_size : int , color : Color ) -> void :
 draw_string ( game . ui . theme . default_font , at , value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size , color )

func _draw ( ) -> void :
 if game == null or not can_present ( ) : return
 var rect : = panel_rect ( )
 var scale_factor : = minf ( rect . size . x / 688.0 , rect . size . y / 200.0 )
 draw_set_transform ( rect . position + Vector2 ( ( rect . size . x - 688 * scale_factor ) * 0.5 , 0 ) , 0 , Vector2 . ONE * scale_factor )
 var panel : = StyleBoxFlat . new ( )
 panel . bg_color = Color ( "fdf8ea" ) ; panel . border_color = Color ( "eeb44c" )
 panel . set_border_width_all ( 3 ) ; panel . set_corner_radius_all ( 24 )
 # The guide replaces the entire responsive collection presentation.
 # Preserve the original demo geometry while covering the taller card beneath it.
 var panel_height := rect.size.y / scale_factor
 draw_style_box(panel, Rect2(0, 0, 688, panel_height))
 _caption("Try it in the tray", Vector2(20, 28), 23, Color("06113d"))
 _caption("DEMO", Vector2(590, 27), 16, Color("987846"))
 var body_offset := maxf(0.0, (panel_height - 200.0) * 0.5)
 draw_set_transform(rect.position + Vector2((rect.size.x - 688 * scale_factor) * 0.5, body_offset * scale_factor), 0, Vector2.ONE * scale_factor)
 if game . settings . reduced_motion :

  _caption ( "Slide" , Vector2 ( 132 , 57 ) , 18 , Color ( "17335b" ) )
  _food ( Vector2 ( 120 , 91 ) , 0.2 ) ; _food ( Vector2 ( 267 , 91 ) )
  _arrow ( Vector2 ( 157 , 91 ) , Vector2 ( 228 , 91 ) , 0.95 )
  _hand ( Vector2 ( 267 , 118 ) , 0.85 )
  draw_line ( Vector2 ( 72 , 178 ) , Vector2 ( 323 , 178 ) , Color ( "dbb46d" ) , 2 , true )
  _caption ( "Let go" , Vector2 ( 453 , 57 ) , 18 , Color ( "17335b" ) )
  _food ( Vector2 ( 478 , 86 ) , 0.2 ) ; _food ( Vector2 ( 478 , 155 ) )
  _arrow ( Vector2 ( 524 , 88 ) , Vector2 ( 524 , 142 ) , 0.95 )
  draw_line ( Vector2 ( 385 , 178 ) , Vector2 ( 607 , 178 ) , Color ( "dbb46d" ) , 2 , true )
  draw_set_transform ( Vector2 . ZERO )
  return
 _surface ( )
 var pose : = choreography ( cue_time )
 _caption ( pose . phase , Vector2 ( 20 , 111 ) , 21 , Color ( "17335b" ) )
 if cue_time >= 1.1 and cue_time < 3.0 :
  _arrow ( Vector2 ( 251 , 103 ) , Vector2 ( 407 , 103 ) , 0.85 )
 if pose . contact : draw_arc ( pose . finger , 10 , 0 , TAU , 32 , Color ( gold , 0.85 ) , 2 , true )
 elif cue_time < 3.45 :
  for x in [ -10 , 0 , 10 ] : draw_line ( pose . finger + Vector2 ( x , -7 ) , pose . finger + Vector2 ( x , -16 ) , Color ( gold , 0.9 ) , 2 , true )
 if cue_time >= 3.45 and pose . fall < 1 :
  for y in range ( 87 , int ( pose . food . y ) - 20 , 13 ) : draw_circle ( Vector2 ( pose . food . x , y ) , 1.5 , Color ( "b68a4a" ) )
 _food ( pose . food )
 if pose . finger_alpha > 0 : _hand ( pose . finger , float ( pose . finger_alpha ) * 0.9 )
 var step : = 0 if cue_time < 1.1 else 1 if cue_time < 3.0 else 2
 for i in 3 : draw_circle ( Vector2 ( 326 + i * 18 , 190 ) , 3.0 , Color ( "d39c3f" ) if i == step else Color ( "e6dcc8" ) )
 draw_set_transform ( Vector2 . ZERO )
