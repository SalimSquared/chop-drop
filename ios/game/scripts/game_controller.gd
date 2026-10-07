class_name ChopGame
extends Node2D


signal merge_committed ( record : Dictionary )
signal ordinary_drop_committed

const Catalog = preload ( "res://scripts/catalog.gd" )
const Food = preload ( "res://scripts/food.gd" )
const Visual = preload ( "res://scripts/food_visual.gd" )
const InputCoordinator = preload ( "res://scripts/input_coordinator.gd" )
const Resolver = preload ( "res://scripts/merge_resolver.gd" )
const Audio = preload ( "res://scripts/audio_director.gd" )
const SaveStore = preload ( "res://scripts/save_store.gd" )
const IconButton = preload ( "res://scripts/icon_button.gd" )
const VisualSkinScript = preload ( "res://scripts/visual_skin.gd" )
const PowerSet = preload ( "res://scripts/power_set.gd" )
const Ribbon = preload ( "res://scripts/discovery_ribbon.gd" )
const EconomyFlow = preload ( "res://scripts/economy_flow.gd" )
const ModalLayout = preload ( "res://scripts/modal_layout.gd" )
var economy_flow
var motion_shake : ChopMotionShake
var modal_shade : ColorRect
var modal_footer : Label
var hud : Control
var score_caption : Label
var ui_safe_rect : = Rect2 ( 0 , 0 , 720 , 1280 )
var header_top : = 0.0
var header_first_height : = 96.0

var pile_powers : ChopPilePowers
var rewarded_ads
var test_ads : ChopTestAds
var selected_power_ui : = not "--legacy-power-set-ui" in OS . get_cmdline_user_args ( )
var power_set : ChopPowerSet
var catalog : ChopCatalog
var tuning : Dictionary
var layout : Dictionary
var board_layout_version : = 0
var board_top_offset : = 0.0
var tray_body : StaticBody2D
var responsive_layout : Dictionary
var world : Node2D
var foods : Dictionary = { }
var input : = InputCoordinator . new ( )
var resolver : = Resolver . new ( )
var rng : = RandomNumberGenerator . new ( )
var store : = SaveStore . new ( )
var audio : ChopAudioDirector
var pause_reasons : Dictionary = { }
var generation : = 0
var next_id : = 1
var score : = 0
var assisted : = false
var bests : = { "assisted" : 0 , "unassisted" : 0 }
var wallet : = { "clear_small" : 0 , "remove_one" : 0 , "upgrade" : 0 , "shake" : 0 }
var committed_ops : Array = [ ]
var discovered : Array = [ ]
var stats : = { "drops" : 0 , "highest_tier" : 1 , "feasts" : 0 , "elapsed" : 0.0 , "powers" : { "clear_small" : 0 , "remove_one" : 0 , "upgrade" : 0 , "shake" : 0 } }
var settings : = { "muted" : false , "reduced_motion" : false }
var bag : Array = [ ]
var bag_cursor : = 0
var ready_tier : = 1
var next_tier : = 1
var drop_lock : = 0.0
var danger : = 0.0
var game_over : = false
var shake : = { "active" : false , "pulse" : 0 , "elapsed" : 0.0 , "grace" : 0.0 }
var power : = ""
var power_targets : Array = [ ]
var power_target : = -1
var power_operation : = ""
var dirty : = false
var save_delay : = 0.0
var debug_colliders : = false
var gallery_open : = false
var testing : = false
var toast_time : = 0.0
var effects : Array [ Dictionary ] = [ ]
var score_label : Label
var best_label : Label
var next_label : Label
var hint_label : Label
var toast_label : Label
var ready_visual : ChopFoodVisual
var next_visual : ChopFoodVisual
var next_panel : Panel
var next_title : Label
var brand : TextureRect
var best_caption : Label
var modal : Control
var modal_title : Label
var modal_body : Label
var confirm_button : Button
var cancel_button : Button
var options_button : Button
var restart_button : Button
var sound_button : Button
var power_buttons : Dictionary = { }
var ui : Control
var upgrade_preview : ChopFoodVisual
var last_save_error : = ""
var skin : ChopVisualSkin
var foreground : ChopVisualSkin
var ribbon : ChopDiscoveryRibbon
var feedback : Node2D
var visual_layout : Dictionary
var ui_pointers : Dictionary = { }
var ui_released_pointer : = -999
var guide_phase : = 0.0
var drop_guide : Control
var ios_feedback: Node

func _ready ( ) -> void :
 process_mode = Node . PROCESS_MODE_ALWAYS
 testing = "--test-mode" in OS . get_cmdline_user_args ( )
 catalog = Catalog . new ( )
 tuning = catalog . balance
 layout = tuning . layout . duplicate ( true )
 responsive_layout = JSON . parse_string ( FileAccess . get_file_as_string ( "res://data/responsive_layout.json" ) )
 visual_layout = JSON . parse_string ( FileAccess . get_file_as_string ( "res://data/visual_layout.json" ) )
 get_tree ( ) . auto_accept_quit = false
 PhysicsServer2D . set_active ( true )
 ProjectSettings . set_setting ( "physics/2d/default_gravity" , float ( tuning . physics . gravity_units_per_s2 ) )
 skin = VisualSkinScript . new ( )
 skin . configure ( layout )
 add_child ( skin )
 world = Node2D . new ( )
 world . name = "World"
 world . process_mode = Node . PROCESS_MODE_PAUSABLE
 add_child ( world )
 _build_tray ( )
 audio = Audio . new ( )
 audio . process_mode = Node . PROCESS_MODE_PAUSABLE
 add_child ( audio )
 feedback = Node2D . new ( )
 feedback . draw . connect ( _draw_feedback )
 add_child ( feedback )
 foreground = VisualSkinScript . new ( )
 foreground . configure ( layout , true )
 add_child ( foreground )
 _build_ui ( )
 if catalog . prototype_powers :
  power_set = PowerSet . new ( )
  add_child ( power_set )
  power_set . configure ( self )
  pile_powers = preload ( "res://scripts/pile_powers.gd" ) . new ( ) ; add_child ( pile_powers ) ; pile_powers . configure ( self )
 store . configure ( catalog . data , tuning , catalog . review_save_directory )
 economy_flow = EconomyFlow . new ( )
 add_child ( economy_flow )
 economy_flow . configure ( self )
 test_ads = preload ( "res://scripts/test_ads.gd" ) . new ( ) ; add_child ( test_ads ) ; test_ads . configure ( self )
 rewarded_ads = preload ( "res://scripts/rewarded_ads.gd" ) . new ( ) ; add_child ( rewarded_ads ) ; rewarded_ads . configure ( self )
 if catalog . prototype_powers :
  motion_shake = preload ( "res://scripts/motion_shake.gd" ) . new ( ) ; add_child ( motion_shake ) ; motion_shake . configure ( self )
 rng . randomize ( )
 var saved : Dictionary = economy_flow . load_profile ( ) if economy_flow . enabled else ( { } if testing else store . load_snapshot ( ) )
 if not saved . is_empty ( ) :
  restore_snapshot ( saved )
  set_pause_reason ( "resume" , true )
  if game_over :
   if economy_flow . enabled : economy_flow . show_loss ( )
   else : _show_modal ( "Tray full!" , "%s points. Your finished tray is saved." % score , "Play again" , "Keep tray" )
  else :
   _show_modal ( "Welcome back" , "Your tray is saved." , "Resume" , "Fresh run" )
 elif not store . last_error . is_empty ( ) and store . last_error != "No saved run." :
  last_save_error = store . last_error
  if economy_flow . enabled : economy_flow . blocked = true
  new_run ( false )
  toast ( "Saved run preserved: " + last_save_error )
 else :
  new_run ( false )
 economy_flow . bootstrap ( )
 if test_ads : test_ads . recover ( )
 if rewarded_ads : rewarded_ads . recover ( )
 if motion_shake and motion_shake . state . active : motion_shake . show_resume ( )
 get_viewport ( ) . size_changed . connect ( _fit_canvas )
 _fit_canvas ( )
 drop_guide = preload ( "res://scripts/drop_guide.gd" ) . new ( )
 ui . add_child ( drop_guide )
 drop_guide . configure ( self , saved )
 if OS.get_name() == "iOS":
  ios_feedback = preload("res://scripts/ios_feedback.gd").new()
  add_child(ios_feedback)
  ios_feedback.configure(self)

func _fit_canvas ( ) -> void :



 var display_offset : = ( get_viewport_rect ( ) . size - Vector2 ( float ( layout . width ) , float ( layout . height ) ) ) / 2.0
 if OS . has_feature ( "mobile" ) :
  var safe : = DisplayServer . get_display_safe_area ( )
  var screen : = DisplayServer . screen_get_size ( )
  var transform : = get_viewport ( ) . get_screen_transform ( )
  var safe_top : = float ( safe . position . y ) / maxf ( 0.01 , transform . get_scale ( ) . y )
  var safe_bottom : = float ( screen . y - safe . end . y ) / maxf ( 0.01 , transform . get_scale ( ) . y )
  display_offset . y = clampf ( display_offset . y , safe_top , maxf ( safe_top , get_viewport_rect ( ) . size . y - layout . height - safe_bottom ) )
 position = Vector2 . ZERO
 get_viewport ( ) . canvas_transform = Transform2D ( 0.0 , display_offset )
 var safe_rect : = Rect2 ( Vector2 . ZERO , get_viewport_rect ( ) . size )
 if OS . has_feature ( "mobile" ) :
  var screen_safe : = DisplayServer . get_display_safe_area ( )
  var screen_to_canvas : = get_viewport ( ) . get_screen_transform ( ) . affine_inverse ( )
  safe_rect = Rect2 ( screen_to_canvas * Vector2 ( screen_safe . position ) , Vector2 ( screen_safe . size ) * screen_to_canvas . get_scale ( ) )
 ui_safe_rect = Rect2 ( safe_rect . position - display_offset , safe_rect . size )
 _layout_hud ( )
 if modal_shade :
  modal_shade . position = - display_offset
  modal_shade . size = get_viewport_rect ( ) . size
 if modal and modal . visible :
  ModalLayout . fit ( self )
 if power_set : power_set . update_view ( )
 if pile_powers : pile_powers . update_view ( )
 if motion_shake : motion_shake . update_view ( )
 _layout_collection ( )
 if skin : skin . queue_redraw ( )

func _layout_collection ( ) -> void :
 if not ribbon : return
 ribbon . place ( ui_safe_rect , float ( layout . tray_floor_y ) )
 _update_collection_presentation ( )
 if ribbon . layout_available :
  hint_label . position . y = ribbon . position . y + ribbon . size . y + 6
  toast_label . position . y = ribbon . position . y - 38

func _update_collection_presentation ( ) -> void :
 if not ribbon : return

 var occupied : bool = not power . is_empty ( ) or ( power_set and power_set . busy ( ) ) or ( pile_powers and pile_powers . busy ( ) ) or ( motion_shake and motion_shake . state . active )
 ribbon . visible = ribbon . layout_available and not occupied
 ribbon . set_interaction_enabled ( ribbon . visible and not modal . visible and pause_reasons . is_empty ( ) )

func footer_y ( ) -> float :
 return minf ( ui_safe_rect . end . y - 112.0 , float ( layout . tray_floor_y ) + 172.0 )

func _layout_hud ( ) -> void :
 if not hud : return


 # Approved concept B: a flat divided rail with standalone illustrations.
 # Keep its complete artwork, two-line names and counts clear of the gold bowl.
 header_top = ui_safe_rect.position.y
 header_first_height = 104.0
 brand.size.y = 95.0
 var bowl_top := float(layout.get("rear_visual_top_y", 224))
 var available := bowl_top - header_top - header_first_height - 16.0
 var power_height := minf(176.0, maxf(124.0, available))
 var row_shift : = maxf ( 0.0 , header_first_height - 112.0 ) * 0.35
 hud . position = Vector2 ( 0 , header_top )
 brand . position . y = 6 + row_shift
 score_caption . position . y = 3 + row_shift
 score_label . position . y = 29 + row_shift
 best_caption . position . y = 3 + row_shift
 best_label . position . y = 29 + row_shift
 best_label . size . y = 67 ; best_label . set_meta ( "number_bounds" , Vector2 ( 126 , 67 ) )
 next_panel . position . y = 3 + row_shift
 next_title . position . y = 6 + row_shift
 next_visual . position . y = 64 + row_shift
 options_button . position . y = row_shift
 for key in power_buttons :
  power_buttons [ key ] . position . y = header_first_height
  var column: int = ["flick","scoop_pour","pair_up","shake"].find(key)
  if column >= 0 and power_buttons[key].flat_power_rail:
   power_buttons[key].position.x = 16.0 + column*172.0
   power_buttons[key].size.x = 172.0
  power_buttons [ key ] . size . y = power_height
  power_buttons [ key ] . queue_redraw ( )
 hint_label . position . y = minf ( ui_safe_rect . end . y - 48 , float ( layout . tray_floor_y ) + 190 )
 hint_label . size . y = 32
 hint_label . add_theme_font_size_override ( "font_size" , 24 )
 toast_label . position . y = minf ( ui_safe_rect . end . y - 84 , float ( layout . tray_floor_y ) + 156 )
 _update_score ( )

func _ui_action ( callback : Callable ) -> void :
 input . cancel ( )
 audio . cue ( "ui" )
 if ios_feedback: ios_feedback.pulse("ui")
 callback . call ( )

func _icon_button ( kind : String , description : String , rect : Rect2 , callback : Callable , compact : bool = false ) -> ChopIconButton :
 var button : = IconButton . new ( )
 button . position = rect . position
 button . size = rect . size
 button . configure ( kind , description , compact )
 button . pressed . connect ( func ( ) : _ui_action ( callback ) )
 ui . add_child ( button )
 return button

func _apply_board_layout ( version : int , offset : float ) -> void :


 assert ( foods . is_empty ( ) )
 assert ( version in [ 0 , 1 ] and offset >= 0 and offset <= float ( responsive_layout . max_top_offset ) )
 if version == board_layout_version and is_equal_approx ( offset , board_top_offset ) : return
 board_layout_version = version ; board_top_offset = offset
 layout = tuning . layout . duplicate ( true )
 for key in [ "tray_wall_top_y" , "visible_mouth_y" , "overflow_line_y" , "ready_center_y" ] :
  layout [ key ] = float ( layout [ key ] ) + offset
 layout . rear_visual_top_y = float ( responsive_layout . legacy_rear_top_y ) + offset
 layout . ui_top_offset = offset
 if is_instance_valid ( tray_body ) : _build_tray ( )
 for layer in [ skin , foreground ] :
  if not is_instance_valid ( layer ) : continue
  for child in layer . get_children ( ) : child . free ( )
  layer . front_clip = null ; layer . left_surface = null ; layer . right_surface = null ; layer . hull_overlay = null
  layer . configure ( layout , layer . is_front )
 if hud : _fit_canvas ( )

func _fresh_board_offset ( ) -> float :
 var spare : = maxf ( 0.0 , ( get_viewport_rect ( ) . size . y - float ( tuning . layout . height ) ) * 0.5 )
 return clampf ( float ( responsive_layout . max_top_offset ) - spare , 0 , float ( responsive_layout . max_top_offset ) )

func _build_tray ( ) -> void :
 if is_instance_valid ( tray_body ) : tray_body . free ( )
 var tray : = StaticBody2D . new ( )
 tray_body = tray
 tray . collision_layer = 2
 tray . collision_mask = 1
 world . add_child ( tray )
 var top : = float ( layout . tray_wall_top_y )
 var floor_y : = float ( layout . tray_floor_y )
 for data in [ [ Vector2 ( float ( layout . tray_left ) - 12 , ( top + floor_y ) / 2 ) , Vector2 ( 24 , floor_y - top + 24 ) ] , [ Vector2 ( float ( layout . tray_right ) + 12 , ( top + floor_y ) / 2 ) , Vector2 ( 24 , floor_y - top + 24 ) ] , [ Vector2 ( 360 , floor_y + 12 ) , Vector2 ( 672 , 24 ) ] ] :
  var collider : = CollisionShape2D . new ( )
  var shape : = RectangleShape2D . new ( )
  shape . size = data [ 1 ]
  collider . shape = shape
  collider . position = data [ 0 ]
  tray . add_child ( collider )

func _label ( text : String , rect : Rect2 , size : int , color : Color = Color ( "573320" ) ) -> Label :
 var label : = Label . new ( )
 label . text = text
 label . position = rect . position
 label . size = rect . size
 label . add_theme_font_size_override ( "font_size" , size )
 label . add_theme_color_override ( "font_color" , color )
 label . mouse_filter = Control . MOUSE_FILTER_IGNORE
 ui . add_child ( label )
 return label

func _button ( text : String , rect : Rect2 , callback : Callable , small : bool = false ) -> Button :
 var button : = ChopTouchButton . new ( )
 button . text = text
 button . position = rect . position
 button . size = rect . size
 button . add_theme_font_size_override ( "font_size" , 20 if small else 24 )
 button . add_theme_color_override ( "font_color" , Color ( "fff1cf" ) )
 button . add_theme_color_override ( "font_hover_color" , Color . WHITE )
 for state in [ "normal" , "hover" , "pressed" , "disabled" ] :
  var style : = StyleBoxFlat . new ( )
  style . bg_color = Color ( "fec34b" ) if state != "disabled" else Color ( "decca3" )
  style . border_color = Color ( "bf7325" ) if state != "disabled" else Color ( "b4a17c" )
  style . set_border_width_all ( 2 )
  style . shadow_color = Color ( 0.08 , 0.04 , 0.01 , 0.25 )
  style . shadow_size = 3
  style . shadow_offset = Vector2 ( 0 , 3 )
  if state == "hover" : style . bg_color = Color ( "f1c56b" )
  if state == "pressed" : style . bg_color = Color ( "bd8533" )
  style . set_corner_radius_all ( 16 )
  style . content_margin_left = 10
  style . content_margin_right = 10
  button . add_theme_stylebox_override ( state , style )
 for state_name in [ "normal" , "hover" , "pressed" ] :
  var texture_style : = StyleBoxTexture . new ( )
  texture_style . texture = load ( "res://assets/ui/gold_button.svg" )
  texture_style . texture_margin_left = 28 ; texture_style . texture_margin_right = 28
  texture_style . texture_margin_top = 28 ; texture_style . texture_margin_bottom = 28
  texture_style . content_margin_left = 10 ; texture_style . content_margin_right = 10
  texture_style . content_margin_top = 8 ; texture_style . content_margin_bottom = 8
  texture_style . modulate_color = Color ( 0.93 , 0.85 , 0.65 ) if state_name == "pressed" else Color . WHITE
  button . add_theme_stylebox_override ( state_name , texture_style )
 button . add_theme_color_override ( "font_color" , Color ( "06113d" ) )
 button . add_theme_color_override ( "font_disabled_color" , Color ( "796e5a" ) )
 button . add_theme_font_size_override ( "font_size" , 26 if small else 28 )
 var base_styles : Dictionary = { }
 for state_name in [ "normal" , "hover" , "pressed" , "disabled" ] : base_styles [ state_name ] = button . get_theme_stylebox ( state_name ) . duplicate ( )
 button . set_meta ( "base_styles" , base_styles )
 button . pressed . connect ( func ( ) : _ui_action ( callback ) )
 ui . add_child ( button )
 return button

func _reset_button_style ( button : Button ) -> void :
 for state_name in button . get_meta ( "base_styles" , { } ) : button . add_theme_stylebox_override ( state_name , button . get_meta ( "base_styles" ) [ state_name ] . duplicate ( ) )
 button . icon = null
 button . add_theme_constant_override ( "icon_max_width" , 0 )
 button . add_theme_constant_override ( "h_separation" , 0 )
 button . add_theme_font_size_override ( "font_size" , 28 )

func _build_ui ( ) -> void :
 ui = Control . new ( )
 ui . z_index = 10
 ui . theme = Theme . new ( )
 var lettering : = FontVariation . new ( ) ; lettering . base_font = load ( "res://assets/fonts/Nunito.ttf" ) ; lettering . variation_opentype = { 2003265652 : 850.0 }
 ui . theme . default_font = lettering
 ui . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( ui )
 brand = TextureRect . new ( )
 brand . name = "Wordmark"
 brand . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 brand . texture = load ( "res://assets/ui/ingame_wordmark.png" )
 brand . position = Vector2 ( 12 , 6 )
 brand . size = Vector2 ( 196 , 101 )
 brand . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
 brand . mouse_filter = Control . MOUSE_FILTER_IGNORE
 ui . add_child ( brand )
 score_caption = _label ( "SCORE" , Rect2 ( 222 , 3 , 127 , 26 ) , 18 , Color ( "fff0d1" ) )
 score_caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 score_label = _label ( "0" , Rect2 ( 218 , 29 , 135 , 67 ) , 48 , Color ( "fff0d1" ) )
 score_label . name = "ScoreValue"
 score_label . set_meta ( "number_bounds" , Vector2 ( 135 , 67 ) )
 score_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 score_label . clip_text = true
 best_caption = _label ( "BEST" , Rect2 ( 367 , 13 , 118 , 26 ) , 18 , Color ( "fff0d1" ) )
 best_caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 best_label = _label ( "0" , Rect2 ( 363 , 43 , 126 , 43 ) , 28 , Color ( "fff0d1" ) )
 best_label . name = "BestValue"
 best_label . set_meta ( "number_bounds" , Vector2 ( 126 , 43 ) )
 best_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 best_label . clip_text = true
 next_panel = Panel . new ( )
 next_panel . name = "NextFrame"
 next_panel . position = Vector2 ( 497 , 3 )
 next_panel . size = Vector2 ( 109 , 95 )
 next_panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var next_style : = StyleBoxFlat . new ( )
 next_style . bg_color = Color ( "fff0d4" )
 next_style . set_corner_radius_all ( 21 )
 next_style . shadow_color = Color ( 0.02 , 0.06 , 0.14 , 0.3 )
 next_style . shadow_size = 3
 next_panel . add_theme_stylebox_override ( "panel" , next_style )
 ui . add_child ( next_panel )
 next_title = _label ( "NEXT" , Rect2 ( 508 , 6 , 87 , 26 ) , 18 , Color ( "193457" ) )
 next_title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


 next_label = _label ( "" , Rect2 ( 497 , 80 , 109 , 16 ) , 11 , Color ( "193457" ) )
 next_label . visible = false
 next_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 next_visual = Visual . new ( )
 next_visual . z_index = 0
 next_visual . position = Vector2 ( 551.5 , 64 )
 add_child ( next_visual )
 hud = Control . new ( ) ; hud . name = "ResponsiveHUD" ; hud . mouse_filter = Control . MOUSE_FILTER_IGNORE
 ui . add_child ( hud )
 for node in [ brand , score_caption , score_label , best_caption , best_label , next_panel , next_title , next_label , next_visual ] : node . reparent ( hud )
 ready_visual = Visual . new ( )
 ready_visual . physics_interpolation_mode = Node . PHYSICS_INTERPOLATION_MODE_OFF
 add_child ( ready_visual )
 upgrade_preview = Visual . new ( )
 upgrade_preview . modulate . a = 0.45
 upgrade_preview . visible = false
 add_child ( upgrade_preview )
 hint_label = _label ( "" , Rect2 ( 80 , 1238 , 560 , 24 ) , 16 , Color ( "eee0bf" ) )
 hint_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var keys : = ( [ "flick" , "scoop_pour" , "pair_up" , "shake" ] if selected_power_ui else [ "flick" , "batch" , "two_course" , "shake" ] ) if catalog . prototype_powers else [ "clear_small" , "remove_one" , "upgrade" , "shake" ]
 var names : = ( [ "Flick" , "Scoop & Pour" , "Pair Up" , "Shake" ] if selected_power_ui else [ "Flick" , "Batch" , "Two-course" , "Shake" ] ) if catalog . prototype_powers else [ "Clear Small" , "Remove One" , "Upgrade" , "Shake" ]
 for i in keys . size ( ) :
  var key : String = keys [ i ]
  var origin : Array = visual_layout . power_origins [ i ]
  var hit_size : Array = visual_layout . get ( "power_hit_size" , [ 100 , 100 ] ) if catalog . prototype_powers else [ 100 , 100 ]
  power_buttons [ key ] = _icon_button ( key , names [ i ] , Rect2 ( Vector2 ( origin [ 0 ] , origin [ 1 ] ) , Vector2 ( hit_size [ 0 ] , hit_size [ 1 ] ) ) , func ( ) : request_power ( key ) )
  power_buttons [ key ] . reference_shell = catalog . prototype_powers and bool ( visual_layout . get ( "approved_shell" , false ) )
  power_buttons [ key ] . flat_power_rail = catalog.prototype_powers and key in ["flick","scoop_pour","pair_up","shake"]
  if catalog . prototype_powers : power_buttons [ key ] . configure_foods ( catalog , key )
 var restart_at : Array = visual_layout . restart_origin
 var sound_at : Array = visual_layout . sound_origin
 var options_at : Array = visual_layout . options_rect
 restart_button = _icon_button ( "restart" , "Restart" , Rect2 ( restart_at [ 0 ] , restart_at [ 1 ] , 100 , 100 ) , func ( ) : new_run ( ) , true )
 sound_button = _icon_button ( "sound" , "Sound" , Rect2 ( sound_at [ 0 ] , sound_at [ 1 ] , 100 , 100 ) , _toggle_sound , true )
 options_button = _icon_button ( "options" , "Settings" , Rect2 ( options_at [ 0 ] , options_at [ 1 ] , options_at [ 2 ] , options_at [ 3 ] ) , _show_options )
 for button in power_buttons . values ( ) + [ options_button ] : button . reparent ( hud )
 if catalog . prototype_powers and bool ( visual_layout . get ( "approved_shell" , false ) ) :
  restart_button . hide ( )
  sound_button . hide ( )
 ribbon = Ribbon . new ( )
 ribbon . configure ( catalog , visual_layout . ribbon_curve , float ( layout . tray_floor_y ) )
 ui . add_child ( ribbon )
 var review_caption : = _label ( "DISCOVERY PREVIEW · NO REWARDS" , Rect2 ( 137 , 1264 , 450 , 14 ) , 10 , Color ( "b8c4cc" ) )
 review_caption . hide ( )
 toast_label = _label ( "" , Rect2 ( 90 , 1207 , 540 , 24 ) , 14 , Color ( "fff4d8" ) )
 toast_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 modal_shade = ColorRect . new ( )
 modal_shade . color = Color ( 0.0 , 0.035 , 0.12 , 0.43 )
 modal_shade . size = Vector2 ( 720 , 1280 )
 modal_shade . mouse_filter = Control . MOUSE_FILTER_STOP
 ui . add_child ( modal_shade ) ; modal_shade . hide ( )
 modal = Control . new ( )
 modal . position = Vector2 ( 45 , 373 )
 modal . size = Vector2 ( 630 , 430 )
 modal . mouse_filter = Control . MOUSE_FILTER_STOP
 ui . add_child ( modal )
 var panel : = preload ( "res://scripts/popup_card.gd" ) . new ( )
 panel . size = modal . size
 var style : = StyleBoxFlat . new ( )
 style . bg_color = Color ( "fdf8ea" )
 style . border_color = Color ( "faa131" )
 style . set_border_width_all ( 4 )
 style . set_corner_radius_all ( 28 )
 style . shadow_color = Color ( 0.18 , 0.09 , 0.04 , 0.3 )
 style . shadow_size = 16
 panel . add_theme_stylebox_override ( "panel" , style )
 modal . add_child ( panel )
 modal_title = Label . new ( )
 modal_title . position = Vector2 ( 30 , 25 )
 modal_title . size = Vector2 ( 570 , 55 )
 modal_title . add_theme_font_size_override ( "font_size" , 34 )
 modal_title . add_theme_color_override ( "font_color" , Color ( "06113d" ) )
 modal_title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 modal . add_child ( modal_title )
 modal_body = Label . new ( )
 modal_body . position = Vector2 ( 35 , 95 )
 modal_body . size = Vector2 ( 530 , 222 )
 modal_body . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 modal_body . add_theme_font_size_override ( "font_size" , 23 )
 modal_body . add_theme_color_override ( "font_color" , Color ( "06113d" ) )
 modal_body . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 modal . add_child ( modal_body )
 modal_footer = Label . new ( )
 modal_footer . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 modal_footer . add_theme_color_override ( "font_color" , Color ( "59647c" ) )
 modal_footer . mouse_filter = Control . MOUSE_FILTER_IGNORE
 modal . add_child ( modal_footer ) ; modal_footer . hide ( )
 confirm_button = _button ( "Confirm" , Rect2 ( 80 , 710 , 264 , 62 ) , _confirm_modal )
 cancel_button = _button ( "Cancel" , Rect2 ( 376 , 710 , 264 , 62 ) , _cancel_modal )
 modal . visible = false
 if modal_shade : modal_shade . hide ( )
 if hint_label : hint_label . show ( )
 confirm_button . visible = false
 cancel_button . visible = false

func _draw_feedback ( ) -> void :
 if not catalog : return
 if power_buttons.has("flick") and power_buttons.flick.flat_power_rail:
  var rail_top := header_top + header_first_height
  var rail_bottom: float = rail_top + power_buttons.flick.size.y
  feedback.draw_rect(Rect2(16,rail_top,688,rail_bottom-rail_top),Color("032150"))
  feedback.draw_line(Vector2(32,rail_top),Vector2(688,rail_top),Color(0.15,0.55,0.78,0.68),1.25,true)
  for divider_x in [188,360,532]:
   feedback.draw_line(Vector2(divider_x,rail_top+24),Vector2(divider_x,rail_bottom-10),Color(0.15,0.55,0.78,0.46),1.25,true)
 for x in [ 211 , 356 ] :
  var top : = header_top + maxf ( 0.0 , header_first_height - 112.0 ) * 0.35
  feedback . draw_line ( Vector2 ( x , top + 15 ) , Vector2 ( x , top + 86 ) , Color ( 0.98 , 0.91 , 0.77 , 0.46 ) , 1.25 , true )
 var line_color : = Color ( "c5a674" ) if danger <= 0.0 else Color ( "d96543" )
 for x in range ( 63 , 660 , 24 ) :
  feedback . draw_line ( Vector2 ( x , layout . overflow_line_y ) , Vector2 ( x + 12 , layout . overflow_line_y ) , line_color , 2 )
 if danger > 0.0 :
  feedback . draw_rect ( Rect2 ( 48 , layout . overflow_line_y - 5 , 624 * clampf ( danger / float ( tuning . overflow . continuous_violation_s ) , 0 , 1 ) , 3 ) , line_color )
 for point in guide_points ( ) :
  feedback . draw_circle ( point , 2.5 , Color ( 0.61 , 0.45 , 0.23 , 0.4 ) )
 for effect in effects :
  var phase : = clampf ( float ( effect . age ) / float ( effect . get ( "duration" , 0.24 ) ) , 0 , 1 )
  var alpha : = pow ( 1.0 - phase , 1.3 )
  var reach : = float ( effect . radius ) * ( 1.28 + phase * 0.48 )

  var flash : = maxf ( 0.0 , 1.0 - phase / 0.38 )
  feedback . draw_arc ( effect . position , reach , 0 , TAU , 64 , Color ( 1 , 0.98 , 0.87 , flash * 0.9 ) , 10.0 , true )
  if flash > 0.0 :
   for i in 6 :
    var direction : = Vector2 . from_angle ( float ( i ) * TAU / 6.0 + 0.32 )
    feedback . draw_line ( effect . position + direction * ( reach + 5 ) , effect . position + direction * ( reach + 13 ) , Color ( 1 , 0.85 , 0.38 , flash ) , 3.0 , true )
  feedback . draw_arc ( effect . position , reach , 0 , TAU , 48 , Color ( 0.63 , 0.37 , 0.14 , alpha * 0.85 ) , 4.0 , true )
  feedback . draw_arc ( effect . position , reach , 0 , TAU , 48 , Color ( 1 , 0.86 , 0.5 , alpha ) , 2.0 , true )
  if effect . has ( "connection_a" ) and float ( effect . age ) < 0.07 :

   var face_clearance : = float ( effect . radius ) * 0.68
   for endpoint : Vector2 in [ effect . connection_a , effect . connection_b ] :
    var offset : Vector2 = endpoint - effect . position
    if offset . length ( ) > face_clearance + 1 :
     feedback . draw_line ( endpoint , effect . position + offset . normalized ( ) * face_clearance , Color ( 1 , 0.85 , 0.47 , ( 1 - float ( effect . age ) / 0.07 ) * 0.75 ) , 2 , true )

  if phase < 0.88 :
   for i in 6 :
    var angle : = float ( i ) * TAU / 6.0 + 0.32
    var point : Vector2 = effect . position + Vector2 . from_angle ( angle ) * reach
    point . y += 18.0 * phase * phase
    var size : = ( 3.6 if i % 2 == 0 else 2.7 ) * ( 1.0 - phase * 0.6 )
    feedback . draw_circle ( point , size + 1.0 , Color ( 0.61 , 0.29 , 0.09 , alpha * 0.9 ) )
    feedback . draw_circle ( point - Vector2 ( 0.7 , 0.8 ) , size , Color ( 1 , 0.81 , 0.38 , alpha ) )

func _input ( event : InputEvent ) -> void :
 if not ui : return
 if drop_guide : drop_guide . observe_input ( event )
 if ribbon :
  _update_collection_presentation ( )
  if ribbon . route_input ( event ) :
   input . cancel ( )
   get_viewport ( ) . set_input_as_handled ( )
   return
 var pointer : = -999
 var down : = false
 var up : = false
 if event is InputEventScreenTouch :
  pointer = event . index
  down = event . pressed
  up = not event . pressed
 elif event is InputEventMouseButton and event . button_index == MOUSE_BUTTON_LEFT :
  pointer = -1
  down = event . pressed
  up = not event . pressed
 if pointer == -999 : return
 ui_released_pointer = -999
 if down :
  var controls : Array = power_buttons . values ( ) + [ options_button , restart_button , sound_button , confirm_button , cancel_button , modal_shade ]
  if power_set : controls += power_set . controls
  if pile_powers : controls += pile_powers . controls
  if motion_shake : controls += motion_shake . controls
  if economy_flow and economy_flow . enabled : controls += economy_flow . controls
  for control in controls :
   if control and control . visible and Rect2 ( Vector2 . ZERO , control . size ) . has_point ( control . get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position ) :
    ui_pointers [ pointer ] = true
    input . cancel ( )
    break
 elif up and ui_pointers . has ( pointer ) :
  ui_pointers . erase ( pointer )
  ui_released_pointer = pointer
  input . cancel ( )

func _tray_style ( color : Color , corner : int ) -> StyleBoxFlat :
 var style : = StyleBoxFlat . new ( )
 style . bg_color = color
 style . set_corner_radius_all ( corner )
 return style

func _guide_end ( p : Vector2 ) -> float :
 var r : = catalog . radius ( ready_tier )
 var end : = float ( layout . tray_floor_y ) - r
 for food : ChopFood in foods . values ( ) :
  var dx : = absf ( food . position . x - p . x )
  var radii : = food . radius + r
  if dx < radii and food . position . y > p . y :
   end = minf ( end , food . position . y - sqrt ( radii * radii - dx * dx ) )
 return end

func guide_points ( ) -> PackedVector2Array :
 var points : = PackedVector2Array ( )
 if motion_shake and motion_shake . state . active : return points
 if pile_powers and pile_powers . busy ( ) : return points
 if not catalog or not pause_reasons . is_empty ( ) or game_over or not power . is_empty ( ) or ( power_set and power_set . hides_queue ( ) ) : return points
 var p : = Vector2 ( clamped_x ( input . desired_x , ready_tier ) , float ( layout . ready_center_y ) )
 var end : = _guide_end ( p )
 var y : = p . y + catalog . radius ( ready_tier ) + 12.0 + ( 0.0 if settings . reduced_motion else guide_phase )
 while y < end :
  points . append ( Vector2 ( p . x , y ) )
  y += 22.0
 return points

func _unhandled_input ( event : InputEvent ) -> void :
 if event is InputEventKey and event . pressed and not event . echo :
  if event . keycode == KEY_ESCAPE : _toggle_pause ( )
  elif event . keycode == KEY_F3 :
   debug_colliders = not debug_colliders
  elif event . keycode == KEY_R and event . ctrl_pressed : new_run ( )
  return
 if not ( event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag ) : return
 var pointer : int = event . index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
 if ui_pointers . has ( pointer ) or pointer == ui_released_pointer : return
 var p : Vector2 = get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position
 if motion_shake and motion_shake . state . active : return
 if pile_powers and pile_powers . busy ( ) :
  pile_powers . handle_aim ( event , p ) ; return
 if power_set and power_set . hides_queue ( ) :
  power_set . handle_aim ( event , p )
  return
 if not power . is_empty ( ) :
  if ( event is InputEventMouseButton and event . pressed and event . button_index == MOUSE_BUTTON_LEFT ) or ( event is InputEventScreenTouch and event . pressed ) :
   if Rect2 ( 48 , 285 , 624 , 733 ) . has_point ( p ) : select_power_target ( p )
  return
 input . handle ( event , p , pause_reasons . is_empty ( ) and not game_over , Rect2 ( 48 , 181 , 624 , 855 ) , ready_tier )

func _process ( delta : float ) -> void :
 if not catalog : return
 if pause_reasons . is_empty ( ) and not game_over and power . is_empty ( ) and not settings . reduced_motion :
  guide_phase = fmod ( guide_phase + delta * 12.0 , 22.0 )
 ready_visual . position = Vector2 ( clamped_x ( input . desired_x , ready_tier ) , float ( layout . ready_center_y ) )
 ready_visual . visible = not game_over and power . is_empty ( ) and not ( power_set and power_set . hides_queue ( ) ) and not ( pile_powers and pile_powers . busy ( ) )
 ready_visual . update_waiting ( delta , ready_visual . visible and pause_reasons . is_empty ( ) and not settings . reduced_motion )
 var clear : = spawn_clear ( ready_visual . position , ready_tier )
 ready_visual . modulate = Color . WHITE if clear and drop_lock <= 0.0 else Color ( 1 , 0.45 , 0.3 , 0.7 )
 if clear and drop_lock > 0 : ready_visual . modulate = Color ( 1 , 1 , 1 , 0.7 )
 foreground . debug_hull = debug_colliders
 foreground . wobble = sin ( float ( shake . elapsed ) * 55.0 ) * float ( tuning . powers . shake . visual_wobble_units ) if shake . active and not ( motion_shake and motion_shake . state . active ) and not settings . reduced_motion else 0.0
 if motion_shake : motion_shake . update_view ( )
 feedback . queue_redraw ( )
 ribbon . reduced_motion = settings . reduced_motion
 for button in power_buttons . values ( ) + [ sound_button , restart_button , options_button ] :
  button . reduced_motion = settings . reduced_motion
 for key in power_buttons :
  power_buttons [ key ] . power_selected = power == key or ( power_set and power_set . mode == key ) or ( pile_powers and pile_powers . mode == key ) or ( key == "shake" and motion_shake and motion_shake . state . active )


  var another_action : bool = not power . is_empty ( ) or ( power_set and power_set . busy ( ) ) or ( pile_powers and pile_powers . busy ( ) ) or shake . active
  power_buttons [ key ] . interaction_blocked = another_action and not power_buttons [ key ] . power_selected and not ( key == "shake" and shake . active )
 for food : ChopFood in foods . values ( ) :
  food . debug_hull = debug_colliders
  food . reduced_motion = settings . reduced_motion
  food . visual . update_life ( delta , pause_reasons . is_empty ( ) and not settings . reduced_motion , food . age > 0.5 and food . linear_velocity . length ( ) < 3.0 and absf ( food . angular_velocity ) < 0.05 )
  food . highlighted = ( economy_flow and economy_flow . enabled and economy_flow . active == "loss" and economy_flow . loss_ids . has ( food . uid ) ) or ( power_set and power_set . is_highlighted ( food ) ) or ( pile_powers and pile_powers . is_highlighted ( food ) ) or ( power_targets . has ( food . uid ) and ( power == "clear_small" or food . uid == power_target ) ) or ( food . eligible and food . position . y - food . radius < float ( layout . overflow_line_y ) and danger > 0.0 )
  food . queue_redraw ( )
 toast_time = maxf ( 0.0 , toast_time - delta )
 if toast_time <= 0.0 : toast_label . text = ""
 if settings . reduced_motion and not effects . is_empty ( ) : effects . clear ( )
 for i in range ( effects . size ( ) - 1 , -1 , -1 ) :
  effects [ i ] . age += delta
  if effects [ i ] . age >= float ( effects [ i ] . get ( "duration" , 0.24 ) ) : effects . remove_at ( i )
 if not pause_reasons . is_empty ( ) :
  hint_label . text = "Choose a food, then confirm" if power == "remove_one" or power == "upgrade" else "Confirm or cancel" if not power . is_empty ( ) else "Tray paused"
 elif danger > 0.0 :
  hint_label . text = "Tray filling up! Merge or use a power."
 elif not clear :
  hint_label . text = "Mouth blocked · aim at a clear spot"
 else :
  hint_label . text = ""
 if power_set : power_set . update_view ( )
 if pile_powers : pile_powers . update_view ( )
 if modal . visible or ( motion_shake and motion_shake . state . active ) : hint_label . hide ( )
 _update_collection_presentation ( )
 if ribbon . visible and hint_label . position . y + hint_label . size . y > ui_safe_rect . end . y - 4 : hint_label . hide ( )

 queue_redraw ( )

func _physics_process ( delta : float ) -> void :
 if not catalog or not pause_reasons . is_empty ( ) or game_over : return


 drop_lock = maxf ( 0 , drop_lock - delta )
 stats . elapsed += delta
 if power_set : power_set . tick ( delta )
 if pile_powers : pile_powers . tick ( delta )
 for command in input . take ( ) :
  accept_drop ( command )
 for food : ChopFood in foods . values ( ) :
  food . age += delta
  if food . fresh and not food . eligible :
   food . eligible = food . touched or food . age >= float ( tuning . overflow . fresh_drop_exemption_max_s ) or food . position . y - food . radius >= float ( layout . overflow_line_y )
 if power_set and power_set . holds_merges ( ) :
  resolver . reset ( )
 else :
  commit_merges ( resolver . reserve ( foods , float ( tuning . merge . newborn_cooldown_s ) ) )
 if not pause_reasons . is_empty ( ) : return
 _tick_shake ( delta )
 _tick_danger ( delta )
 if dirty :
  save_delay += delta
  if save_delay >= 0.2 : checkpoint ( )

func clamped_x ( x : float , tier : int ) -> float :
 var radius : = catalog . radius ( tier )
 return clampf ( x , float ( layout . tray_left ) + radius , float ( layout . tray_right ) - radius )

func spawn_clear ( p : Vector2 , tier : int ) -> bool :
 for food : ChopFood in foods . values ( ) :
  if food . active and food . position . distance_squared_to ( p ) < pow ( food . radius + catalog . radius ( tier ) + 1.0 , 2 ) : return false
 return true

func accept_drop ( command : Dictionary ) -> bool :
 if pile_powers and pile_powers . busy ( ) : return false
 if motion_shake and motion_shake . state . active : return false
 if power_set :
  if power_set . mode == "batch" : return power_set . accept_batch_drop ( command )
  if power_set . blocks_drops ( ) : return false
 if game_over or not pause_reasons . is_empty ( ) or drop_lock > 0.0 or int ( command . ready ) != ready_tier : return false
 var p : = Vector2 ( clamped_x ( float ( command . x ) , ready_tier ) , float ( layout . ready_center_y ) )
 if not spawn_clear ( p , ready_tier ) : return false
 if economy_flow and economy_flow . enabled and not economy_flow . ledger . state . claimed_foods . has ( catalog . item ( ready_tier ) . id ) :
  var accepted : bool = economy_flow . commit_drop ( ready_tier , p )
  if accepted : ordinary_drop_committed . emit ( )
  return accepted
 spawn_food ( ready_tier , p , true )
 stats . drops += 1
 ready_tier = next_tier
 next_tier = _draw_bag ( )
 drop_lock = float ( tuning . input . minimum_drop_lock_s )
 _update_previews ( )
 audio . cue ( "drop" )
 dirty = true
 ordinary_drop_committed . emit ( )
 return true

func spawn_food ( tier : int , p : Vector2 , dropped : bool = false , velocity : Vector2 = Vector2 . ZERO , stable_id : int = -1 ) -> ChopFood :
 var food : = Food . new ( )
 var id : = next_id if stable_id < 0 else stable_id
 next_id = maxi ( next_id , id + 1 )
 food . setup ( catalog , id , tier , dropped )
 food . visual . set_life_seed ( id )
 food . position = p
 world . add_child ( food )
 food . linear_velocity = velocity
 food . reset_physics_interpolation ( )
 food . impact . connect ( func ( _f : ChopFood , speed : float ) : audio . cue ( "impact" , clampf ( speed / 400.0 , 0.9 , 1.1 ) ) )
 foods [ id ] = food
 if not discovered . has ( catalog . item ( tier ) . id ) : discovered . append ( catalog . item ( tier ) . id )
 if ribbon and not ( economy_flow and economy_flow . enabled ) : ribbon . set_discovered ( discovered )
 stats . highest_tier = maxi ( int ( stats . highest_tier ) , tier )
 return food

func _consume ( food : ChopFood ) -> void :
 food . active = false
 foods . erase ( food . uid )
 world . remove_child ( food )
 food . queue_free ( )

func commit_merges ( pairs : Array [ Dictionary ] ) -> void :
 if economy_flow and economy_flow . enabled :
  var result : int = economy_flow . prepare_merges ( pairs )
  if result != 1 :
   for pair in pairs :
    for uid in [ pair . a , pair . b ] :
     if foods . has ( uid ) : foods [ uid ] . reserved = false
   if result == 0 :
    set_pause_reason ( "resume" , true )
    _show_modal ( "Save needs attention" , "Merge and cowries were not applied. Your saved tray is preserved." , "Retry" , "Fresh run" )
   return
 for pair in pairs :
  var a : ChopFood = foods . get ( pair . a )
  var b : ChopFood = foods . get ( pair . b )
  if not a or not b or not a . active or not b . active : continue
  var tier : = a . tier
  var p : = ( a . position + b . position ) * 0.5
  var v : = ( ( a . linear_velocity * a . mass + b . linear_velocity * b . mass ) / ( a . mass + b . mass ) * float ( tuning . merge . inherited_velocity_factor ) ) . limit_length ( float ( tuning . merge . max_inherited_velocity ) )
  var r : = a . radius
  var connection_a : = a . position
  var connection_b : = b . position
  _consume ( a )
  _consume ( b )
  if tier < catalog . foods . size ( ) :
   p . x = clamped_x ( p . x , tier + 1 )
   p . y = clampf ( p . y , float ( layout . tray_wall_top_y ) + catalog . radius ( tier + 1 ) , float ( layout . tray_floor_y ) - catalog . radius ( tier + 1 ) )
   var successor : = spawn_food ( tier + 1 , p , false , v )
   ribbon . note_merge ( catalog . item ( tier + 1 ) . id )
   if not settings . reduced_motion : successor . visual . pop ( float ( tuning . merge . visual_duration_s ) )
  else :
   stats . feasts += 1
   toast ( "Feast served!" )
   audio . cue ( "feast" )
  score += catalog . score_for_pair ( tier )
  note_committed_merge ( int ( pair . a ) , int ( pair . b ) , tier , p )
  if effects . size ( ) < 12 and not settings . reduced_motion : effects . append ( { "position" : p , "radius" : catalog . radius ( tier + 1 ) if tier < catalog . foods . size ( ) else r , "age" : 0.0 , "duration" : 0.32 , "connection_a" : connection_a , "connection_b" : connection_b } )
  dirty = true
 if not pairs . is_empty ( ) : _update_score ( )

func note_committed_merge ( a : int , b : int , tier : int , point : Vector2 ) -> void :
 resolver . committed . append ( { "generation" : generation , "a" : a , "b" : b , "tick" : resolver . tick , "tier" : tier } )
 merge_committed . emit ( resolver . committed . back ( ) . duplicate ( ) )
 if resolver . committed . size ( ) > 128 : resolver . committed . pop_front ( )
 audio . committed_merge ( "%s:%s:%s" % [ generation , mini ( a , b ) , maxi ( a , b ) ] )

func _tick_danger ( delta : float ) -> void :
 if shake . active or float ( shake . grace ) > 0.0 : return
 if pile_powers and pile_powers . active ( ) and ( pile_powers . state . operation . phase != "release" or float ( pile_powers . state . operation . elapsed ) < 1.0 ) : return
 var violating : = false
 for food : ChopFood in foods . values ( ) :
  if food . eligible and food . position . y - food . radius < float ( layout . overflow_line_y ) : violating = true
 danger = danger + delta if violating else 0.0
 if danger >= float ( tuning . overflow . continuous_violation_s ) :
  game_over = true
  set_pause_reason ( "game_over" , true )
  _update_score ( )
  checkpoint ( )
  if economy_flow and economy_flow . enabled :
   economy_flow . show_loss ( )
   return
  _show_modal ( "Tray full!" , "%s points · %s drops\nHighest food: %s\n%s\nA fresh run is always free." % [ score , stats . drops , catalog . item ( int ( stats . highest_tier ) ) . display_name , "Assisted run" if assisted else "Unassisted run" ] , "Play again" , "Keep tray" )

func set_pause_reason ( reason : String , paused : bool ) -> void :
 if paused and drop_guide : drop_guide . interrupt ( )
 if paused : pause_reasons [ reason ] = true
 else : pause_reasons . erase ( reason )
 input . cancel ( )
 if paused and ribbon : ribbon . cancel_gesture ( )
 get_tree ( ) . paused = not pause_reasons . is_empty ( )
 if audio : audio . set_interrupted ( not pause_reasons . is_empty ( ) )

func _toggle_pause ( ) -> void :
 if game_over or not power . is_empty ( ) : return
 if motion_shake :
  if motion_shake . prepared :
   motion_shake . abandon_ready ( ) ; _restore_interruption_modal ( ) ; return
  if motion_shake . ui_mode == "resume" : return
  if motion_shake . state . active and ( pause_reasons . has ( "user" ) or pause_reasons . has ( "resume" ) or motion_shake . needs_resume ) :
   motion_shake . show_resume ( ) ; return
 if pause_reasons . has ( "user" ) or pause_reasons . has ( "resume" ) :
  set_pause_reason ( "user" , false )
  set_pause_reason ( "resume" , false )
  _hide_modal ( )
 else :
  set_pause_reason ( "user" , true )
  checkpoint ( )
  _show_modal ( "Take a breather" , "The tray will wait for you." , "Resume" , "Restart" )

func _notification ( what : int ) -> void :
 if not catalog : return
 if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED :
  if ribbon : ribbon . cancel_gesture ( ) ; ribbon . pointers . clear ( )
  if power_set : power_set . interrupt ( )
  if pile_powers : pile_powers . interrupt ( )
  if motion_shake : motion_shake . interrupt ( )
  set_pause_reason ( "background" , true )
  if economy_flow and economy_flow . enabled : economy_flow . interrupt ( )
  checkpoint ( )
 elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED :
  if pause_reasons . has ( "background" ) :
   set_pause_reason ( "resume" , true )
   set_pause_reason ( "background" , false )
   if economy_flow and economy_flow . enabled : economy_flow . delivery . deliver ( )
   if economy_flow and economy_flow . enabled and not economy_flow . ledger . state . pending . is_empty ( ) : economy_flow . recover_provider ( )
   elif game_over and economy_flow and economy_flow . enabled : economy_flow . show_loss ( )
   elif motion_shake and motion_shake . state . active : motion_shake . show_resume ( )
   elif power . is_empty ( ) and not game_over : _show_modal ( "Ready when you are" , "Resume your tray." , "Resume" , "Restart" )
 elif what == NOTIFICATION_WM_CLOSE_REQUEST :
  checkpoint ( )
  get_tree ( ) . quit ( )

func _draw_bag ( ) -> int :
 if bag_cursor >= bag . size ( ) :
  bag . clear ( )
  for key in tuning . spawn . bag_counts :
   for count in int ( tuning . spawn . bag_counts [ key ] ) : bag . append ( int ( key ) )
  for i in range ( bag . size ( ) - 1 , 0 , -1 ) :
   var j : = rng . randi_range ( 0 , i )
   var value = bag [ i ]
   bag [ i ] = bag [ j ]
   bag [ j ] = value
  bag_cursor = 0
 var tier : = int ( bag [ bag_cursor ] )
 bag_cursor += 1
 return tier

func new_run ( persist : bool = true ) -> void :
 if drop_guide : drop_guide . interrupt ( )
 if motion_shake : motion_shake . reset ( )
 pause_reasons . erase ( "motion_ready" )
 pause_reasons . erase ( "motion_save" )
 if power_set : power_set . reset ( )
 if pile_powers : pile_powers . reset ( )
 pause_reasons . erase ( "pile_save" )
 effects . clear ( )
 cancel_power ( )
 for food : ChopFood in foods . values ( ) : _consume ( food )
 if catalog . prototype_powers : _apply_board_layout ( 1 , _fresh_board_offset ( ) )
 generation += 1
 if economy_flow and economy_flow . enabled : economy_flow . begin_new_run ( )
 next_id = 1
 score = 0
 assisted = false
 game_over = false
 danger = 0.0
 drop_lock = 0.0
 shake = { "active" : false , "pulse" : 0 , "elapsed" : 0.0 , "grace" : 0.0 }
 stats = { "drops" : 0 , "highest_tier" : 1 , "feasts" : 0 , "elapsed" : 0.0 , "powers" : { "clear_small" : 0 , "remove_one" : 0 , "upgrade" : 0 , "shake" : 0 } }
 bag . clear ( )
 bag_cursor = 0
 ready_tier = _draw_bag ( )
 next_tier = _draw_bag ( )
 resolver . reset ( )
 input . cancel ( )
 var backgrounded : = pause_reasons . has ( "background" )
 pause_reasons . clear ( )
 if backgrounded : pause_reasons [ "background" ] = true
 get_tree ( ) . paused = not pause_reasons . is_empty ( )
 if audio : audio . set_interrupted ( not pause_reasons . is_empty ( ) )
 _hide_modal ( )
 _update_previews ( )
 _update_score ( )
 if OS . is_debug_build ( ) and generation == 1 and committed_ops . is_empty ( ) and not ( economy_flow and economy_flow . enabled ) :
  for key in wallet : wallet [ key ] = int ( tuning . commercial_prototype . debug_inventory_each ) if not power_set or key == "shake" else 0
 _update_power_buttons ( )
 if persist : checkpoint ( )

func _update_previews ( ) -> void :
 ready_visual . setup ( catalog , ready_tier )
 next_visual . setup ( catalog , next_tier , float ( visual_layout . get ( "next_portrait_radius" , 30 ) ) )
 next_label . text = catalog . item ( next_tier ) . display_name
 next_panel . tooltip_text = "Next: " + next_label . text
 next_panel . accessibility_name = next_panel . tooltip_text

func _update_score ( ) -> void :
 var category : = "assisted" if assisted else "unassisted"
 bests [ category ] = maxi ( int ( bests [ category ] ) , score )
 _fit_number ( score_label , score , 48 )
 _fit_number ( best_label , int ( bests [ category ] ) , 42 )

func _fit_number ( label : Label , value : int , preferred_size : int ) -> void :


 label . text = str ( value )
 var font : = label . get_theme_font ( "font" )
 var bounds : Vector2 = label . get_meta ( "number_bounds" , label . size )
 var size : = preferred_size
 while size > 8 and ( font . get_string_size ( label . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , size ) . x > bounds . x - 4 or font . get_height ( size ) > bounds . y ) :
  size -= 1
 label . add_theme_font_size_override ( "font_size" , size )
 label . size = bounds

func _update_power_buttons ( ) -> void :
 var names : = { "flick" : "Flick" , "batch" : "Batch" , "two_course" : "Two-course" , "scoop_pour" : "Scoop & Pour" , "pair_up" : "Pair Up" , "clear_small" : "Clear Small" , "remove_one" : "Remove One" , "upgrade" : "Upgrade" , "shake" : "Shake" }
 for key in power_buttons :
  power_buttons [ key ] . stock = pile_powers . stock ( key ) if pile_powers and key in [ "scoop_pour" , "pair_up" ] else int ( power_set . state . wallet [ key ] ) if power_set and power_set . state . wallet . has ( key ) else int ( wallet [ key ] )
  power_buttons [ key ] . free_practice = key == "batch" and economy_flow and economy_flow . enabled and economy_flow . ledger . power_cost ( key ) == 0
  power_buttons [ key ] . tooltip_text = "%s · %s charges%s" % [ names [ key ] , power_buttons [ key ] . stock , " (local test stock)" if OS . is_debug_build ( ) else "" ]
  if power_buttons [ key ] . free_practice :
   power_buttons [ key ] . tooltip_text = "Batch · free practice · review before use"
  power_buttons [ key ] . accessibility_name = power_buttons [ key ] . tooltip_text
 if sound_button : sound_button . set_glyph ( "sound_off" if settings . muted else "sound" )

func toast ( text : String ) -> void :
 toast_label . text = text
 toast_time = 3.5

func _show_modal ( title : String , body : String , yes : String , no : String ) -> void :
 modal . set_meta ( "action_owner" , "general" )
 modal . size = Vector2 ( 600 , 540 )
 modal . position = ui_safe_rect . get_center ( ) - modal . size * 0.5
 modal . get_child ( 0 ) . size = modal . size
 modal . get_child ( 0 ) . title_cap = true
 modal_title . position = Vector2 ( 30 , -16 ) ; modal_title . size = Vector2 ( 540 , 64 )
 confirm_button . position = modal . position + Vector2 ( 35 , 420 ) ; confirm_button . size = Vector2 ( 250 , 96 )
 cancel_button . position = modal . position + Vector2 ( 315 , 420 ) ; cancel_button . size = Vector2 ( 250 , 96 )
 _reset_button_style ( confirm_button ) ; _reset_button_style ( cancel_button )
 confirm_button . cancel_press ( )
 cancel_button . cancel_press ( )
 modal_title . text = title
 modal_title . add_theme_font_size_override ( "font_size" , 36 )
 modal_body . show ( )
 modal_body . text = body
 modal_body . add_theme_font_size_override ( "font_size" , 23 )
 modal_body . position = Vector2 ( 35 , 95 )
 modal_body . size = Vector2 ( 530 , 222 )
 confirm_button . text = yes
 cancel_button . text = no
 modal . visible = true
 modal_shade . show ( ) ; hint_label . hide ( )
 confirm_button . visible = not yes . is_empty ( )
 cancel_button . visible = not no . is_empty ( )
 confirm_button . disabled = false
 cancel_button . disabled = false
 confirm_button . set_meta ( "menu_role" , "primary" )
 cancel_button . set_meta ( "menu_role" , "secondary" )
 ModalLayout . present ( self , [ { "node" : modal_body } ] , [ confirm_button , cancel_button ] )

func _hide_modal ( ) -> void :
 modal . set_meta ( "action_owner" , "general" )
 confirm_button . cancel_press ( )
 cancel_button . cancel_press ( )
 modal . visible = false
 if modal_shade : modal_shade . hide ( )
 if hint_label : hint_label . show ( )
 confirm_button . visible = false
 cancel_button . visible = false
 gallery_open = false

func _confirm_modal ( ) -> void :
 if pile_powers and pile_powers . retry_save ( ) : return
 if pause_reasons . has ( "motion_save" ) and not ( motion_shake and motion_shake . state . active ) :
  if checkpoint ( ) : set_pause_reason ( "motion_save" , false ) ; _restore_interruption_modal ( )
  return
 if motion_shake and motion_shake . confirm ( ) : return
 if motion_shake and motion_shake . state . active and ( pause_reasons . has ( "resume" ) or pause_reasons . has ( "user" ) or motion_shake . needs_resume ) :
  motion_shake . show_resume ( ) ; return
 if economy_flow and economy_flow . enabled and economy_flow . confirm ( ) : return
 if not power . is_empty ( ) : confirm_power ( )
 elif gallery_open or pause_reasons . has ( "options" ) :
  set_pause_reason ( "gallery" , false )
  set_pause_reason ( "options" , false )
  _restore_interruption_modal ( )
 elif game_over : new_run ( )
 else :
  set_pause_reason ( "resume" , false )
  set_pause_reason ( "user" , false )
  _restore_interruption_modal ( )

func _cancel_modal ( ) -> void :
 if pause_reasons . has ( "motion_save" ) and not ( motion_shake and motion_shake . state . active ) : return
 if motion_shake and motion_shake . cancel ( ) : return
 if economy_flow and economy_flow . enabled and economy_flow . cancel ( ) : return
 if not power . is_empty ( ) : cancel_power ( )
 elif gallery_open or pause_reasons . has ( "options" ) :
  settings . reduced_motion = not settings . reduced_motion if pause_reasons . has ( "options" ) else settings . reduced_motion
  set_pause_reason ( "gallery" , false )
  set_pause_reason ( "options" , false )
  _restore_interruption_modal ( )
  checkpoint ( )
 elif game_over : _hide_modal ( )
 elif economy_flow and economy_flow . enabled : economy_flow . show_new_run_confirmation ( )
 else : new_run ( )

func _restore_interruption_modal ( ) -> void :
 if pile_powers and pile_powers . save_blocked :
  _show_modal ( "Save paused" , "Try saving again" , "Try again" , "" ) ; cancel_button . hide ( ) ; return
 if motion_shake and motion_shake . prepared : motion_shake . abandon_ready ( )
 _hide_modal ( )
 if pause_reasons . has ( "motion_save" ) :
  _show_modal ( "Save paused" , "Retry saving to continue" , "Retry" , "" )
  cancel_button . hide ( )
 elif game_over :
  if economy_flow and economy_flow . enabled : economy_flow . show_loss ( )
  else : _show_modal ( "Tray full" , "Try a fresh tray." , "Restart" , "Close" )
 elif pause_reasons . has ( "resume" ) or pause_reasons . has ( "user" ) :
  _show_modal ( "Ready when you are" , "Resume your tray." , "Resume" , "Restart" )
 elif not pause_reasons . is_empty ( ) and not pause_reasons . has ( "background" ) :
  _show_modal ( "Tray waiting" , "Resolve the interruption to continue." , "Check again" , "Restart" )

func _toggle_sound ( ) -> void :
 settings . muted = not settings . muted
 audio . muted = settings . muted
 if not settings . muted and float ( settings . get ( "volume" , 0.8 ) ) <= 0.0 :
  settings . volume = 0.8 ; audio . master_volume = 0.8
 sound_button . set_glyph ( "sound_off" if settings . muted else "sound" )
 toast ( "Sound off" if settings . muted else "Sound on · soft pop sounds" )
 checkpoint ( )

func toggle_audio_channel ( channel : String ) -> void :
 if not channel in [ "music_muted" , "sfx_muted" ] : return

 if settings . muted :
  settings . music_muted = true ; settings . sfx_muted = true ; settings . muted = false
 settings [ channel ] = not bool ( settings . get ( channel , false ) )
 audio . muted = settings . muted ; audio . music_muted = bool ( settings . get ( "music_muted" , false ) ) ; audio . sfx_muted = bool ( settings . get ( "sfx_muted" , false ) )
 checkpoint ( )

func _show_options ( ) -> void :
 if economy_flow and economy_flow . enabled :
  economy_flow . show_options ( ) ; return
 set_pause_reason ( "options" , true )
 _show_modal ( "Options" , "Reduced motion: %s\n\nSound and Restart are above the mortar.\n\nVisual slice · test power stock\nDiscovery ribbon is a preview; no rewards." % ( "on" if settings . reduced_motion else "off" ) , "Close" , "Toggle motion" )

func _show_gallery ( ) -> void :
 set_pause_reason ( "gallery" , true )
 gallery_open = true
 var names : = ""
 for food in catalog . foods :
  names += "%s. %s\n" % [ food . tier , food . display_name ]
 _show_modal ( "The food ladder" , names , "Close" , "Close" )
 modal_body . add_theme_font_size_override ( "font_size" , 18 )
 modal_body . size . y = 284
 modal_body . position . y = 79

func request_power ( kind : String ) -> bool :
 if pile_powers and pile_powers . busy ( ) : return false
 if economy_flow and economy_flow . enabled and economy_flow . offer_power ( kind ) : return false
 if kind == "scoop_pour" and pile_powers : return pile_powers . arm ( kind )
 if kind in [ "scoop_pour" , "pair_up" ] and pile_powers : return economy_flow . show_pile_ready ( kind )
 if kind == "shake" and motion_shake : return motion_shake . prepare ( )
 if power_set :
  if kind in [ "flick" , "batch" , "two_course" ] : return power_set . arm ( kind )
  if power_set . busy ( ) or shake . active : return false
 if not pause_reasons . is_empty ( ) or game_over or not power . is_empty ( ) or not wallet . has ( kind ) : return false
 if int ( wallet [ kind ] ) <= 0 :
  toast ( "No charges available" )
  return false
 power_targets . clear ( )
 for food : ChopFood in foods . values ( ) :
  if kind == "clear_small" and not tuning . powers . clear_small . tiers . has ( food . tier ) : continue
  if kind == "upgrade" and food . tier >= catalog . foods . size ( ) : continue
  power_targets . append ( food . uid )
 if power_targets . is_empty ( ) :
  toast ( "No eligible foods · no charge used" )
  return false
 power = kind
 power_target = -1
 power_operation = "%s:%s:%s" % [ generation , Time . get_ticks_usec ( ) , kind ]
 set_pause_reason ( "power" , true )
 var body : = "Tap a food in the tray, then confirm. Cancellation is free."
 if kind == "clear_small" : body = "Remove %s highlighted small foods. No points for removal." % power_targets . size ( )
 elif kind == "shake" : body = "Mixes the physical pile with six pulses. A match is not guaranteed."
 elif kind == "upgrade" : body += " Makes this food bigger; it may crowd the tray."
 _show_modal ( kind . replace ( "_" , " " ) . capitalize ( ) , body , "Use 1 charge" , "Cancel" )

 if kind in [ "remove_one" , "upgrade" , "clear_small" , "shake" ] :
  modal_shade . hide ( )
  modal . position = Vector2 ( 45 , 1050 )
  modal . size = Vector2 ( 630 , 196 )
  modal . get_child ( 0 ) . size = modal . size
  modal_title . position = Vector2 ( 20 , 8 )
  modal_title . add_theme_font_size_override ( "font_size" , 23 )
  modal_body . position = Vector2 ( 20 , 44 )
  modal_body . size = Vector2 ( 590 , 84 )
  modal_body . add_theme_font_size_override ( "font_size" , 18 )
  confirm_button . position = Vector2 ( 65 , 1180 )
  cancel_button . position = Vector2 ( 390 , 1180 )
  confirm_button . size = Vector2 ( 250 , 57 )
  cancel_button . size = Vector2 ( 250 , 57 )
  confirm_button . disabled = kind == "remove_one" or kind == "upgrade"
 return true

func select_power_target ( p : Vector2 ) -> void :
 if power != "remove_one" and power != "upgrade" : return
 var closest : = INF
 power_target = -1
 for id in power_targets :
  var food : ChopFood = foods . get ( id )
  if not food : continue
  var distance : = food . position . distance_to ( p )
  if distance <= food . radius + 22 and distance < closest :
   closest = distance
   power_target = id
 confirm_button . disabled = power_target < 0
 upgrade_preview . visible = false
 if power_target >= 0 :
  var food : ChopFood = foods [ power_target ]
  modal_body . text = "Selected: %s. %s" % [ catalog . item ( food . tier ) . display_name , "Makes this food bigger." if power == "upgrade" else "Removes only this food." ]
  if power == "upgrade" :
   upgrade_preview . setup ( catalog , food . tier + 1 )
   upgrade_preview . position = _upgrade_position ( food )
   upgrade_preview . debug_hull = true
   upgrade_preview . visible = true

func _upgrade_position ( food : ChopFood ) -> Vector2 :
 var radius : = catalog . radius ( food . tier + 1 )
 return Vector2 ( clamped_x ( food . position . x , food . tier + 1 ) , clampf ( food . position . y , float ( layout . tray_wall_top_y ) + radius , float ( layout . tray_floor_y ) - radius ) )

func confirm_power ( ) -> bool :
 if power . is_empty ( ) or not pause_reasons . has ( "power" ) or int ( wallet . get ( power , 0 ) ) <= 0 : return false
 var ids : Array = [ ]
 if power == "clear_small" :
  for food : ChopFood in foods . values ( ) :
   if tuning . powers . clear_small . tiers . has ( food . tier ) : ids . append ( food . uid )
 elif power == "shake" : ids = foods . keys ( )
 elif foods . has ( power_target ) and power_targets . has ( power_target ) : ids = [ power_target ]
 if ids . is_empty ( ) : return false
 if power == "upgrade" :
  var food : ChopFood = foods [ power_target ]
  if food . tier >= catalog . foods . size ( ) : return false
  var adjustment : = _upgrade_position ( food ) . distance_to ( food . position )
  if adjustment > catalog . radius ( food . tier + 1 ) - food . radius + 3.0 : return false
 var before : = make_snapshot ( )
 var after : = before . duplicate ( true )
 after . wallet [ power ] = int ( after . wallet [ power ] ) - 1
 after . assisted = true
 after . stats . powers [ power ] = int ( after . stats . powers [ power ] ) + 1
 if power == "clear_small" or power == "remove_one" :
  var keep : Array = [ ]
  for food in after . foods :
   if not ids . has ( int ( food . uid ) ) : keep . append ( food )
  after . foods = keep
 elif power == "upgrade" :
  for food in after . foods :
   if int ( food . uid ) == power_target :
    var p : = _upgrade_position ( foods [ power_target ] )
    food . tier = int ( food . tier ) + 1
    food . food_id = catalog . item ( int ( food . tier ) ) . id
    food . position = [ p . x , p . y ]
    food . velocity = [ 0.0 , 0.0 ]
    food . age = 0.0
    food . fresh = false
    food . eligible = true
    after . stats . highest_tier = maxi ( int ( after . stats . highest_tier ) , int ( food . tier ) )
    if not after . discovered . has ( food . food_id ) : after . discovered . append ( food . food_id )
 elif power == "shake" :
  after . shake = { "active" : true , "pulse" : 0 , "elapsed" : 0.0 , "grace" : 0.0 }
 if not after . committed_ops . has ( power_operation ) : after . committed_ops . append ( power_operation )
 if not testing and not store . commit_operation ( before , after , power_operation ) :
  var recovered : = store . load_snapshot ( )
  if not recovered . is_empty ( ) and recovered . committed_ops . has ( power_operation ) :
   restore_snapshot ( recovered )
   cancel_power ( )
   toast ( "Recovered completed power" )
   return true
  toast ( "Power paused for save recovery: " + store . last_error )
  return false
 var applied : = power
 restore_snapshot ( after )
 cancel_power ( )
 audio . cue ( "power" )
 toast ( "%s used" % applied . replace ( "_" , " " ) )
 return true

func cancel_power ( ) -> void :
 power = ""
 power_targets . clear ( )
 power_target = -1
 power_operation = ""
 if upgrade_preview : upgrade_preview . visible = false
 set_pause_reason ( "power" , false )
 if modal :
  modal . position = Vector2 ( 45 , 373 )
  modal . size = Vector2 ( 630 , 430 )
  modal . get_child ( 0 ) . size = modal . size
  modal_title . position = Vector2 ( 30 , 25 )
  modal_title . add_theme_font_size_override ( "font_size" , 34 )
  modal_body . position = Vector2 ( 35 , 95 )
  modal_body . size = Vector2 ( 530 , 222 )
  modal_body . add_theme_font_size_override ( "font_size" , 23 )
  confirm_button . position = Vector2 ( 80 , 710 )
  cancel_button . position = Vector2 ( 376 , 710 )
  confirm_button . size = Vector2 ( 264 , 62 )
  cancel_button . size = Vector2 ( 264 , 62 )
  _hide_modal ( )

func _tick_shake ( delta : float ) -> void :
 if motion_shake and motion_shake . state . active :
  motion_shake . tick ( delta ) ; return
 if shake . active :
  shake . elapsed += delta
  var configuration : Dictionary = tuning . powers . shake
  while int ( shake . pulse ) < int ( configuration . pulse_count ) and float ( shake . elapsed ) >= int ( shake . pulse ) * float ( configuration . pulse_interval_s ) :
   var pulse : = int ( shake . pulse )
   var delta_v : = Vector2 ( float ( configuration . horizontal_delta_v ) * ( 1.0 if pulse % 2 == 0 else -1.0 ) , float ( configuration . initial_vertical_delta_v ) if pulse == 0 else 0.0 )
   for food : ChopFood in foods . values ( ) :
    food . sleeping = false
    food . velocity_cap = float ( configuration . speed_cap )
    food . queue_velocity_delta ( delta_v )
   shake . pulse = pulse + 1
   dirty = true
  if float ( shake . elapsed ) >= float ( configuration . action_duration_s ) :
   shake . active = false
   dirty = true
   shake . grace = float ( configuration . post_action_danger_grace_s )
   for food : ChopFood in foods . values ( ) : food . velocity_cap = float ( tuning . physics . max_linear_speed )
 else :
  shake . grace = maxf ( 0.0 , float ( shake . grace ) - delta )

func make_snapshot ( ) -> Dictionary :
 var board : Array = [ ]
 for food : ChopFood in foods . values ( ) : board . append ( food . snapshot ( catalog ) )
 var snapshot : = { "schema_version" : 1 , "catalog_version" : catalog . data . catalog_version , "tuning_version" : tuning . tuning_version , "generation" : generation , "next_id" : next_id , "score" : score , "assisted" : assisted , "bests" : bests . duplicate ( true ) , "wallet" : wallet . duplicate ( true ) , "committed_ops" : committed_ops . duplicate ( ) , "ready_tier" : ready_tier , "next_tier" : next_tier , "bag" : bag . duplicate ( ) , "bag_cursor" : bag_cursor , "rng_state" : str ( rng . state ) , "danger" : danger , "drop_lock" : drop_lock , "discovered" : discovered . duplicate ( ) , "foods" : board , "shake" : shake . duplicate ( true ) , "game_over" : game_over , "settings" : settings . duplicate ( ) , "stats" : stats . duplicate ( true ) }
 snapshot . board_layout = { "version" : board_layout_version , "top_offset" : board_top_offset }
 if motion_shake : snapshot . motion_shake = motion_shake . snapshot ( )
 if power_set : snapshot . power_set = power_set . snapshot ( )
 if pile_powers : snapshot . pile_powers = pile_powers . snapshot ( )
 if economy_flow and economy_flow . enabled and not economy_flow . ledger . state . is_empty ( ) : snapshot . economy = economy_flow . ledger . state . duplicate ( true )
 return snapshot

func restore_snapshot ( snapshot : Dictionary ) -> void :
 for food : ChopFood in foods . values ( ) : _consume ( food )
 var saved_layout : Dictionary = snapshot . get ( "board_layout" , { "version" : 0 , "top_offset" : 0.0 } )
 _apply_board_layout ( int ( saved_layout . version ) , float ( saved_layout . top_offset ) )
 generation = int ( snapshot . generation )
 next_id = int ( snapshot . next_id )
 score = int ( snapshot . score )
 assisted = snapshot . assisted
 bests = snapshot . bests . duplicate ( true )
 wallet = snapshot . wallet . duplicate ( true )
 committed_ops = snapshot . committed_ops . duplicate ( )
 ready_tier = int ( snapshot . ready_tier )
 next_tier = int ( snapshot . next_tier )
 bag = snapshot . bag . duplicate ( )
 bag_cursor = int ( snapshot . bag_cursor )
 rng . state = int ( snapshot . rng_state )
 danger = float ( snapshot . danger )
 drop_lock = float ( snapshot . drop_lock )
 discovered = snapshot . discovered . duplicate ( )
 shake = snapshot . shake . duplicate ( true )
 if motion_shake : motion_shake . restore ( snapshot . get ( "motion_shake" , { "version" : 1 , "active" : false , "remaining" : 0.0 , "budget" : 0.0 , "mode" : "touch" , "operation" : "" } ) )
 game_over = snapshot . game_over
 if game_over : set_pause_reason ( "game_over" , true )
 settings = snapshot . settings . duplicate ( )
 stats = snapshot . stats . duplicate ( true )
 resolver . reset ( )
 for record in snapshot . foods :
  var food : = spawn_food ( int ( record . tier ) , Vector2 ( record . position [ 0 ] , record . position [ 1 ] ) , record . fresh , Vector2 ( record . velocity [ 0 ] , record . velocity [ 1 ] ) , int ( record . uid ) )
  food . age = float ( record . age )
  food . eligible = record . eligible
  food . rotation = float ( record . rotation )
  food . angular_velocity = float ( record . angular_velocity )
  food . velocity_cap = float ( tuning . powers . shake . speed_cap ) if shake . active and not ( motion_shake and motion_shake . state . active ) else float ( tuning . physics . max_linear_speed )
  food . reset_physics_interpolation ( )
 if power_set : power_set . restore ( snapshot . power_set )
 if pile_powers : pile_powers . restore ( snapshot . get ( "pile_powers" , preload ( "res://scripts/pile_power_state.gd" ) . fresh ( ) ) )
 if economy_flow : economy_flow . restore ( snapshot )
 if ribbon and not ( economy_flow and economy_flow . enabled ) : ribbon . set_discovered ( discovered )
 audio . muted = settings . muted
 audio . master_volume = float ( settings . get ( "volume" , 0.8 ) )
 audio . music_muted = bool ( settings . get ( "music_muted" , false ) )
 audio . sfx_muted = bool ( settings . get ( "sfx_muted" , false ) )
 _update_previews ( )
 _update_score ( )
 _update_power_buttons ( )
 if motion_shake and motion_shake . state . active and not motion_shake . starting :
  motion_shake . show_resume ( )

func checkpoint ( ) -> bool :
 save_delay = 0.0
 if testing : dirty = false ; return true
 var success : = store . save_snapshot ( make_snapshot ( ) )
 if not success and store . last_error != last_save_error :
  last_save_error = store . last_error
  toast ( "Save unavailable: " + last_save_error )
 dirty = not success
 if success and drop_guide : drop_guide . persist_if_needed ( )
 if motion_shake :
  if success : motion_shake . must_persist = false
  elif motion_shake . state . active or motion_shake . must_persist : motion_shake . save_failed ( )
 return success

func debug_snapshot ( ) -> Dictionary :
 return { "generation" : generation , "body_count" : foods . size ( ) , "score" : score , "danger" : danger , "ready" : ready_tier , "next" : next_tier , "wallet" : wallet . duplicate ( ) , "accepted_merges" : resolver . committed . duplicate ( true ) , "tick" : resolver . tick , "pause_reasons" : pause_reasons . keys ( ) , "stats" : stats . duplicate ( true ) }
