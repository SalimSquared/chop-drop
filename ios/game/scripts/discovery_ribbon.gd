class_name ChopDiscoveryRibbon
extends Control

const NO_POINTER : = -999
var catalog : ChopCatalog
var configuration : Dictionary
var states : Dictionary = { }
var preview_states : Dictionary = { }
var portraits : Dictionary = { }
var unknown_markers : Dictionary = { }
var slot_positions : Dictionary = { }
var alpha_bounds : Dictionary = { }
var viewport : Control
var content : Control
var heading : Label
var counter : Label
var swipe_hint: Label
var silhouette : ShaderMaterial
var scroll_offset : = 0.0
var content_width : = 0.0
var gesture_owner : = NO_POINTER
var pointers : Dictionary = { }
var press_at : = Vector2 . ZERO
var press_offset : = 0.0
var dragging : = false
var interaction_enabled : = true
var layout_available : = true
var latest_id : = ""
var glow_time : = 0.0
var reduced_motion : = false

func configure ( source : ChopCatalog , _curve : Dictionary , _floor_y : float ) -> void :
 catalog = source
 configuration = JSON . parse_string ( FileAccess . get_file_as_string ( "res://data/collection_ui.json" ) )
 mouse_filter = Control . MOUSE_FILTER_STOP
 focus_mode = Control . FOCUS_ALL
 silhouette = ShaderMaterial . new ( )
 silhouette . shader = load ( "res://shaders/portrait_silhouette.gdshader" )
 silhouette . set_shader_parameter ( "silhouette_tone" , Color ( "061b39" ) )
 heading = Label . new ( ) ; heading . text = "Food collection" ; add_child ( heading )
 counter = Label . new ( ) ; counter . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT ; add_child ( counter )
 for label in [ heading , counter ] :
  label . add_theme_font_size_override ( "font_size" , 28 )
  label . add_theme_color_override ( "font_color" , Color ( "06113d" ) )
  label . mouse_filter = Control . MOUSE_FILTER_IGNORE
 viewport = Control . new ( ) ; viewport . clip_contents = true ; viewport . mouse_filter = Control . MOUSE_FILTER_IGNORE ; add_child ( viewport )
 content = Control . new ( ) ; content . mouse_filter = Control . MOUSE_FILTER_IGNORE ; viewport . add_child ( content )
 for food in catalog . foods :
  var id : String = food . id
  states [ id ] = "undiscovered"
  var original : Texture2D = catalog . texture ( int ( food . tier ) )
  var image : Image = original . get_image ( )
  if image . is_compressed ( ) : image . decompress ( )
  var bounds : = image . get_used_rect ( )
  alpha_bounds [ id ] = bounds
  var crop : = AtlasTexture . new ( ) ; crop . atlas = original ; crop . region = Rect2 ( bounds ) ; crop . filter_clip = true
  var portrait : = TextureRect . new ( ) ; portrait . texture = crop
  portrait . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
  portrait . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
  portrait . mouse_filter = Control . MOUSE_FILTER_IGNORE
  content . add_child ( portrait ) ; portraits [ id ] = portrait
  var marker : = Label . new ( ) ; marker . text = "?"
  marker . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER ; marker . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  marker . add_theme_font_size_override ( "font_size" , 62 ) ; marker . add_theme_color_override ( "font_color" , Color ( "ffd36a" ) )
  marker . mouse_filter = Control . MOUSE_FILTER_IGNORE
  content . add_child ( marker ) ; unknown_markers [ id ] = marker
 swipe_hint = Label.new()
 swipe_hint.text = "Swipe to explore  ›"
 swipe_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 swipe_hint.add_theme_font_size_override("font_size", 20)
 swipe_hint.add_theme_color_override("font_color", Color("193457"))
 swipe_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(swipe_hint)
 resized . connect ( _layout_contents )
 _refresh ( )

func place ( safe : Rect2 , floor_y : float ) -> void :
 var width : = minf ( float ( configuration . max_width ) , safe . size . x - 2 * float ( configuration . side_margin ) )
 var top : = floor_y + float ( configuration . floor_gap )
 var room : = safe . end . y - float ( configuration . bottom_margin ) - top
 layout_available = width > 0 and room >= float ( configuration . minimum_height )
 if not layout_available : return
 size = Vector2(width, minf(320.0, room))
 position = Vector2 ( safe . get_center ( ) . x - width * 0.5 , top )
 _layout_contents ( )

func _layout_contents ( ) -> void :
 if not viewport or size . x <= 0 : return
 heading . position = Vector2 ( 24 , 5 ) ; heading . size = Vector2 ( size . x - 174 , 36 )
 counter . position = Vector2 ( size . x - 150 , 5 ) ; counter . size = Vector2 ( 126 , 36 )
 viewport . position = Vector2 ( float ( configuration . viewport_side_margin ) , float ( configuration . header_height ) )
 viewport.size = Vector2(size.x - 2 * float(configuration.viewport_side_margin), size.y - float(configuration.header_height) - 44.0)
 swipe_hint.position = Vector2(24, size.y - 36)
 swipe_hint.size = Vector2(size.x - 48, 28)
 var icon_size : = minf ( float ( configuration . icon_size ) , viewport . size . y )
 var pitch : = float ( configuration . cell_pitch )
 content_width = pitch * catalog . foods . size ( )
 content . size = Vector2 ( content_width , viewport . size . y )
 for i in catalog . foods . size ( ) :
  var id : String = catalog . foods [ i ] . id
  var at : = Vector2 ( i * pitch + ( pitch - icon_size ) * 0.5 , ( viewport . size . y - icon_size ) * 0.5 )
  portraits [ id ] . position = at ; portraits [ id ] . size = Vector2 . ONE * icon_size
  unknown_markers [ id ] . position = at ; unknown_markers [ id ] . size = Vector2 . ONE * icon_size
  unknown_markers [ id ] . add_theme_font_size_override ( "font_size" , int ( icon_size * 0.45 ) )
  slot_positions [ id ] = Vector2 ( i * pitch + pitch * 0.5 , viewport . size . y * 0.5 )
 set_scroll ( scroll_offset )

 cancel_gesture ( )
 queue_redraw ( )

func max_scroll ( ) -> float :
 return maxf ( 0.0 , content_width - viewport . size . x ) if viewport else 0.0

func set_scroll ( value : float ) -> void :
 if not is_finite ( value ) : return
 scroll_offset = clampf ( value , 0.0 , max_scroll ( ) )
 if content : content . position = Vector2 ( - scroll_offset , 0 )
 queue_redraw ( )

func set_discovered ( ids : Array ) -> void :
 var changed : = false
 for id in states :
  var value : String = "discovered" if ids . has ( id ) else "undiscovered"
  if states [ id ] != value : states [ id ] = value ; changed = true
 if changed : _refresh ( )

func set_preview ( value : Dictionary ) -> void :

 preview_states . clear ( )
 for id in value :
  if states . has ( id ) and value [ id ] in [ "undiscovered" , "discovered" , "new" ] : preview_states [ id ] = value [ id ]
 _refresh ( )

func note_merge ( id : String ) -> void :

 if states . has ( id ) : latest_id = id ; glow_time = 0.0

func _refresh ( ) -> void :
 var found : = 0
 for food in catalog . foods :
  var id : String = food . id
  var known : bool = preview_states . get ( id , states [ id ] ) != "undiscovered"
  portraits [ id ] . material = null if known else silhouette
  unknown_markers [ id ] . visible = not known
  portraits [ id ] . accessibility_name = food . display_name if known else "Undiscovered food"
  if known : found += 1
 counter . text = "%s / %s" % [ found , catalog . foods . size ( ) ]
 accessibility_name = "Food collection. %s of %s discovered. Swipe left or right to explore." % [ found , catalog . foods . size ( ) ]
 queue_redraw ( )

func cancel_gesture ( ) -> void :

 gesture_owner = NO_POINTER ; dragging = false

func set_interaction_enabled ( value : bool ) -> void :
 interaction_enabled = value
 if not value : cancel_gesture ( )

func route_input ( event : InputEvent ) -> bool :
 var pointer : = NO_POINTER
 var down : = false
 var up : = false
 var motion : = false
 var at : = Vector2 . ZERO
 if event is InputEventScreenTouch :
  pointer = event . index ; down = event . pressed ; up = not event . pressed ; at = event . position
 elif event is InputEventScreenDrag :
  pointer = event . index ; motion = true ; at = event . position
 elif event is InputEventMouseButton :
  at = event . position
  if event . button_index == MOUSE_BUTTON_LEFT :
   pointer = -1 ; down = event . pressed ; up = not event . pressed
  elif event . pressed and _accept_start ( at ) and event . button_index in [ MOUSE_BUTTON_WHEEL_LEFT , MOUSE_BUTTON_WHEEL_RIGHT , MOUSE_BUTTON_WHEEL_UP , MOUSE_BUTTON_WHEEL_DOWN ] :
   var direction : float = -1 if event . button_index in [ MOUSE_BUTTON_WHEEL_LEFT , MOUSE_BUTTON_WHEEL_UP ] else 1
   if pointers . is_empty ( ) : set_scroll ( scroll_offset + direction * float ( configuration . wheel_step ) * event . factor )
   return true
 elif event is InputEventMouseMotion :
  pointer = -1 ; motion = true ; at = event . position
 elif event is InputEventPanGesture and _accept_start ( event . position ) :
  if pointers . is_empty ( ) : set_scroll ( scroll_offset + event . delta . x * float ( configuration . wheel_step ) )
  return true
 elif event is InputEventKey and has_focus ( ) and interaction_enabled and is_visible_in_tree ( ) and event . pressed :
  match event . keycode :
   KEY_LEFT : set_scroll ( scroll_offset - float ( configuration . cell_pitch ) ) ; return true
   KEY_RIGHT : set_scroll ( scroll_offset + float ( configuration . cell_pitch ) ) ; return true
   KEY_HOME : set_scroll ( 0 ) ; return true
   KEY_END : set_scroll ( max_scroll ( ) ) ; return true
 if pointer == NO_POINTER : return false
 if down :

  pointers . erase ( pointer )
  if gesture_owner == pointer : cancel_gesture ( )
  if not _accept_start ( at ) and pointers . is_empty ( ) : return false
  var first : = pointers . is_empty ( )
  pointers [ pointer ] = true
  if first and _accept_start ( at ) :
   gesture_owner = pointer ; press_at = get_global_transform_with_canvas ( ) . affine_inverse ( ) * at
   press_offset = scroll_offset ; dragging = false
   grab_focus ( )
  return true
 if not pointers . has ( pointer ) : return false
 if up :
  pointers . erase ( pointer )
  if gesture_owner == pointer : cancel_gesture ( )
  return true
 if motion and gesture_owner == pointer and interaction_enabled and is_visible_in_tree ( ) :
  var local : = get_global_transform_with_canvas ( ) . affine_inverse ( ) * at
  var displacement : = local - press_at
  if not dragging and absf ( displacement . x ) >= float ( configuration . min_drag_distance ) and absf ( displacement . x ) > absf ( displacement . y ) : dragging = true
  if dragging : set_scroll ( press_offset - displacement . x )
 return true

func _accept_start ( screen_point : Vector2 ) -> bool :
 return interaction_enabled and is_visible_in_tree ( ) and Rect2 ( Vector2 . ZERO , size ) . has_point ( get_global_transform_with_canvas ( ) . affine_inverse ( ) * screen_point )

func _draw ( ) -> void :
 var card : = StyleBoxFlat . new ( )
 card . bg_color = Color ( "fdf8ea" ) ; card . border_color = Color ( "faa131" )
 card . set_border_width_all ( 4 ) ; card . set_corner_radius_all ( 28 )
 card . shadow_color = Color ( 0.02 , 0.01 , 0.0 , 0.25 ) ; card . shadow_size = 5 ; card . shadow_offset = Vector2 ( 0 , 3 )
 draw_style_box ( card , Rect2 ( Vector2 . ZERO , size ) )
 for inset in [ 5 , 9 ] :
  var rim : = StyleBoxFlat . new ( ) ; rim . bg_color = Color . TRANSPARENT
  rim . border_color = Color ( "ffe299" ) if inset == 5 else Color ( "fff8e5" )
  rim . set_border_width_all ( 2 ) ; rim . set_corner_radius_all ( 28 - inset )
  draw_style_box ( rim , Rect2 ( Vector2 . ONE * inset , size - Vector2 . ONE * inset * 2 ) )
