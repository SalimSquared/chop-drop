class_name ChopIconButton
extends ChopTouchButton


const POWER_ART_SCALE := 96.0 / 170.0

var miniature_foods : Array [ ChopFoodVisual ] = [ ]
var power_kind : = ""
var glyph : Texture2D
var shell : Texture2D
var inactive_shell : Texture2D
var nameplate : StyleBoxFlat
var compact : = false
var reference_shell : = false
var flat_power_rail := false
var rail_glyph: TextureRect
var free_practice : = false :
 set ( value ) :
  if free_practice == value : return
  free_practice = value
  queue_redraw ( )
var stock : = -1 :
 set ( value ) :
  stock = value
  queue_redraw ( )
var reduced_motion : = false
var interaction_blocked : = false :
 set ( value ) :
  if interaction_blocked == value : return
  interaction_blocked = value
  queue_redraw ( )
var power_selected : = false :
 set ( value ) :
  if power_selected == value : return
  power_selected = value
  queue_redraw ( )

func configure ( kind : String , description : String , secondary : bool = false ) -> void :
 compact = secondary
 tooltip_text = description
 accessibility_name = description
 glyph = load ( "res://assets/ui/%s.svg" % kind )
 shell = load ( "res://assets/ui/%s.svg" % ( "utility_shell" if secondary else "power_shell" ) )
 if not secondary : inactive_shell = load ( "res://assets/ui/power_shell_empty.svg" )
 nameplate = StyleBoxFlat . new ( )
 nameplate . bg_color = Color ( "fff1d1" )
 nameplate . border_color = Color ( "e9bc6a" )
 nameplate . set_border_width_all ( 1 )
 nameplate . set_corner_radius_all ( 8 )
 for state in [ "normal" , "hover" , "pressed" , "disabled" , "focus" ] :
  add_theme_stylebox_override ( state , StyleBoxEmpty . new ( ) )
 mouse_filter = Control . MOUSE_FILTER_STOP
 focus_mode = Control . FOCUS_ALL
 button_down . connect ( queue_redraw )
 button_up . connect ( queue_redraw )
 mouse_entered . connect ( queue_redraw )
 mouse_exited . connect ( queue_redraw )

func configure_foods ( catalog : ChopCatalog , kind : String ) -> void :
 power_kind = kind
 if kind == "flick" and reference_shell : glyph = load ( "res://assets/ui/flick_badge.png" )
 if kind == "shake" : glyph = load ( "res://assets/ui/shake_new.svg" )
 var tiers : = [ 3 ] if kind == "flick" else [ 3 , 3 ] if kind == "batch" else [ 1 , 3 ] if kind == "two_course" else [ 3 , 3 ] if kind == "pair_up" else [ 3 ] if kind == "scoop_pour" else [ 1 , 3 ]
 for tier in ( [ ] if kind == "shake" and reference_shell else tiers ) :
  var food : = ChopFoodVisual . new ( )
  food . setup ( catalog , tier , 24.0 if reference_shell else 14.0 if kind != "shake" else 12.0 )
  add_child ( food )
  miniature_foods . append ( food )
 if flat_power_rail:
  rail_glyph = TextureRect.new()
  rail_glyph.texture = glyph
  rail_glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  rail_glyph.stretch_mode = TextureRect.STRETCH_SCALE
  rail_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
  # The original arrow shapes need a gold UI highlight on the navy rail.
  # This material never changes the source assets, spoon, or food textures.
  if kind in ["pair_up", "scoop_pour", "shake"]:
   var shader := Shader.new()
   shader.code = "shader_type canvas_item; uniform bool upper_arrow_only = false; uniform bool motion_waves_only = false; varying vec4 ui_tint; void vertex(){ ui_tint = COLOR; } void fragment(){ vec4 art = texture(TEXTURE, UV); if (art.a > 0.0 && art.r < 0.12 && art.g < 0.27 && art.b < 0.45 && (!upper_arrow_only || UV.y < 0.48) && (!motion_waves_only || UV.x < 0.24 || UV.x > 0.77)) { art.rgb = vec3(1.0, 0.79, 0.29); } COLOR = art * ui_tint; }"
   var material := ShaderMaterial.new()
   material.shader = shader
   material.set_shader_parameter("upper_arrow_only", kind == "scoop_pour")
   # Original Shake waves occupy x=2..23 and 78..99; the phone is x=28..73.
   material.set_shader_parameter("motion_waves_only", kind == "shake")
   rail_glyph.material = material
  add_child(rail_glyph)
  move_child(rail_glyph, 0)

func set_glyph ( kind : String ) -> void :
 glyph = load ( "res://assets/ui/%s.svg" % kind )
 queue_redraw ( )

func _draw ( ) -> void :
 if flat_power_rail:
  _draw_flat_power()
  return
 var down : = is_pressed ( ) or touch_down
 var artwork_scale : = POWER_ART_SCALE if reference_shell and not power_kind . is_empty ( ) else 1.0


 var center := (Vector2(size.x * 0.5, power_diameter() * 0.5 + 2.0) if reference_shell else size * 0.5) + Vector2 ( 0 , 2 if down and not reduced_motion else 0 )
 var diameter := power_diameter() if reference_shell else 72.0 if compact else 92.0
 if reference_shell: artwork_scale = diameter / 170.0

 var unavailable : = disabled or ( stock == 0 and not free_practice and not power_selected ) or interaction_blocked
 var tint : = Color ( 0.93 , 0.85 , 0.66 ) if down and not unavailable else Color . WHITE
 draw_texture_rect ( inactive_shell if unavailable and inactive_shell and not reference_shell else shell , Rect2 ( center - Vector2 . ONE * diameter * 0.5 , Vector2 . ONE * diameter ) , false , tint )
 var icon_size := 96.0 if reference_shell else 38.0 if compact else 55.0 if not power_kind.is_empty() else 51.0
 icon_size *= artwork_scale



 var icon_center : = center - Vector2 ( 0 , 11 ) * artwork_scale if not power_kind . is_empty ( ) and power_kind != "shake" else center
 if power_kind == "shake" : icon_center += Vector2 ( - 0.0081 , 0.0161 ) * icon_size
 if power_kind == "shake" or tooltip_text == "Settings" : icon_center += Vector2 ( 0 , -5.0 / 128.0 * diameter )
 draw_texture_rect ( glyph , Rect2 ( icon_center - Vector2 . ONE * icon_size * 0.5 , Vector2 . ONE * icon_size ) , false , Color ( 1 , 1 , 1 , 0.62 ) if unavailable else tint )
 for i in miniature_foods . size ( ) :
  var offset : = Vector2 ( 25 , 20 ) if reference_shell and power_kind == "flick" else Vector2 ( 18 , 17 ) if power_kind == "flick" else Vector2 ( ( -22 if i == 0 else 22 ) if reference_shell else ( -16 if i == 0 else 16 ) , 22 if reference_shell else 15 if power_kind != "shake" else 0 )
  if power_kind == "scoop_pour" : offset = Vector2 ( 23 , 5 )
  miniature_foods [ i ] . position = icon_center + offset * artwork_scale
  miniature_foods [ i ] . scale = Vector2 . ONE * artwork_scale
  miniature_foods [ i ] . modulate = Color ( 1 , 1 , 1 , 0.62 ) if unavailable else tint
 if not power_kind . is_empty ( ) :
  var label : = label_layout ( )
  if power_kind == "two_course" and not reference_shell :
   nameplate . bg_color = Color ( "ece4cc" ) if unavailable else Color ( "fff1d1" )
   draw_style_box ( nameplate , Rect2 ( center + Vector2 ( - label . plate_width * 0.5 , 19 ) , Vector2 ( label . plate_width , 18 ) ) )
  if reference_shell:
   var pill := StyleBoxFlat.new()
   pill.bg_color = Color("082553")
   pill.set_corner_radius_all(10)
   var plate: Rect2 = label.plate
   draw_style_box(pill, plate)
   for line in label.lines:
    draw_string(get_theme_font("font"), line.origin, line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size, Color("fff4d8"))
  else:
   draw_string(get_theme_font("font"), label.origin + Vector2(0, 2 if down and not reduced_motion else 0), label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size, Color("17335b"))


 if power_selected and not unavailable :
  draw_arc ( center , diameter * 0.5 + 2 , 0 , TAU , 48 , Color ( "fff1ce" ) , 2.25 , true )
 elif has_focus ( ) :
  draw_arc ( center , diameter * 0.5 + 3 , 0 , TAU , 48 , Color ( "fff1ce" ) , 1.5 , true )
 if stock >= 0 :
  var metric : = badge_layout ( )
  var badge : Vector2 = metric . center
  if metric . text == "Free" :
   var pill : = StyleBoxFlat . new ( )
   pill . bg_color = Color ( "fff1d1" )
   pill . border_color = Color ( "e9bc6a" )
   pill . set_border_width_all ( 1 )
   pill . set_corner_radius_all ( 17 )
   draw_style_box ( pill , metric . rect )
  else :
   draw_circle ( badge + Vector2 ( 0 , 1.5 ) , 13 if reference_shell else 17 , Color ( "885b32" ) )
   draw_circle ( badge , 13 if reference_shell else 17 , Color ( "dce2e8" ) if unavailable else Color ( "fff1d1" ) )
   draw_arc ( badge , 13 if reference_shell else 17 , 0 , TAU , 40 , Color ( "e9bc6a" ) , 1 , true )
  var font : = get_theme_font ( "font" )
  var value : String = metric . text
  var font_size : = int ( metric . font_size )
  draw_string ( font , badge + Vector2 ( - font . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x * 0.5 , font_size * 0.33 ) , value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size , Color ( "17335b" ) )

func badge_layout ( ) -> Dictionary :
 if flat_power_rail:
  var center := Vector2(size.x * 0.5 + power_diameter() * 0.66, 25.0)
  var value := "Free" if free_practice else str(stock)
  var half_width := 25.0 if value == "Free" else 14.0
  var font_size := 18
  while font_size > 10 and get_theme_font("font").get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > half_width*2-5:
   font_size -= 1
  return {"center":center, "rect":Rect2(center-Vector2(half_width,14),Vector2(half_width*2,29.5)), "font_size":font_size, "text":value}


 var center := Vector2(size.x * 0.5 + power_diameter() * 0.41, 13.0) if reference_shell else size * 0.5 + Vector2(31, -31)
 var font_size := 17 if reference_shell else 19
 var value : = "Free" if free_practice else str ( stock )
 var text_width : = 44 if value == "Free" else 28
 while font_size > 8 and get_theme_font ( "font" ) . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x > text_width :
  font_size -= 1
 var half_width := 25 if value == "Free" else 13 if reference_shell else 17
 return { "center" : center , "rect" : Rect2(center - Vector2(half_width, 13 if reference_shell else 17), Vector2(half_width * 2, 28 if reference_shell else 35.5)) , "font_size" : font_size , "text" : value }

func label_layout ( ) -> Dictionary :
 var value : String = { "flick" : "Flick" , "batch" : "Batch" , "two_course" : "Two-course" , "scoop_pour" : "Scoop & Pour" , "pair_up" : "Pair Up" , "shake" : "Shake" } . get ( power_kind , "" )
 if flat_power_rail:
  var font_size := 22
  var names: Array = ["Scoop &", "Pour"] if power_kind == "scoop_pour" else [value]
  var lines: Array = []
  var top := size.y - 56.0
  var caption_center_offset := 11.5 if names.size() == 1 else 0.0
  for i in names.size():
   var width := get_theme_font("font").get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
   lines.append({"text":names[i], "origin":Vector2((size.x-width)*0.5, top+23.0+i*23.0+caption_center_offset)})
  return {"text":value,"font_size":font_size,"lines":lines,"plate":Rect2(4,top,size.x-8,54),"plate_width":size.x-8}
 if reference_shell:
  var font_size := 20
  var width := get_theme_font("font").get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
  while width > size.x - 18 and font_size > 17:
   font_size -= 1
   width = get_theme_font("font").get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
  var plate_width := width + 12
  var plate_y := power_diameter() + 5.0
  var plate := Rect2(size.x * 0.5 - plate_width * 0.5, plate_y, plate_width, 26)
  var origin := Vector2(size.x * 0.5 - width * 0.5, plate_y + 20.0)
  return {"text":value, "font_size":font_size, "lines":[{"text":value,"origin":origin}], "plate":plate, "origin":origin, "width":width, "plate_width":plate_width}
 var font_size : = 11 if power_kind == "two_course" else 13
 var width : = get_theme_font ( "font" ) . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x
 while reference_shell and width > size . x - 4 and font_size > 16 :
  font_size -= 1 ; width = get_theme_font ( "font" ) . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x
 var center : = Vector2 ( size . x * 0.5 , 84 if size . y > 128 else 46 ) if reference_shell else size * 0.5
 var baseline : = 98.0 if reference_shell and size . y > 128 else 82.0 if reference_shell else 32.0 if power_kind == "two_course" else 33.0
 return { "text" : value , "font_size" : font_size , "origin" : Vector2 ( center . x - width * 0.5 , center . y + baseline ) , "width" : width , "plate_width" : maxf ( 68 , width + 12 ) }

func power_diameter() -> float:
 if flat_power_rail: return minf(100.0, maxf(64.0, size.y - 60.0))
 return minf(96.0, maxf(68.0, size.y - 31.0))

func presentation_bounds() -> Rect2:
 # Mirrors the complete visible power control: artwork, nameplate and count.
 if flat_power_rail:
  var art := power_diameter()
  var bounds := Rect2(size.x*0.5-art*0.5-3.0,8,art+6,art+10)
  bounds = bounds.merge(label_layout().plate)
  if stock >= 0: bounds = bounds.merge(badge_layout().rect)
  # Selection and keyboard focus are subtle rail accents, not medallions.
  return bounds.merge(Rect2(8,4,size.x-16,size.y-6))
 if not reference_shell: return Rect2(Vector2.ZERO, size)
 var diameter := power_diameter()
 var bounds := Rect2(size.x * 0.5 - diameter * 0.5, 2, diameter, diameter + 2)
 bounds = bounds.merge(label_layout().plate)
 if stock >= 0: bounds = bounds.merge(badge_layout().rect)
 return bounds

func _draw_flat_power() -> void:
 var down := is_pressed() or touch_down
 var unavailable := disabled or (stock == 0 and not free_practice and not power_selected) or interaction_blocked
 var art := power_diameter()
 var scale := art / 96.0
 var center := Vector2(size.x*0.5, 14.0+art*0.5)
 if down and not reduced_motion: center.y += 1.0
 if down or power_selected or has_focus():
  var highlight := StyleBoxFlat.new()
  highlight.bg_color = Color(0.08,0.24,0.40,0.38 if not unavailable else 0.12)
  highlight.set_corner_radius_all(8)
  if has_focus():
   highlight.border_color = Color("f5c56b")
   highlight.set_border_width_all(1)
  draw_style_box(highlight,Rect2(8,4,size.x-16,size.y-8))
 var icon_center := center - Vector2(0,11)*scale if power_kind != "shake" else center
 if power_kind == "shake": icon_center += Vector2(-0.0081,0.0161)*art
 var tint := Color(1,1,1,0.48 if unavailable else 1.0)
 if rail_glyph:
  rail_glyph.position = icon_center - Vector2.ONE*art*0.5
  rail_glyph.size = Vector2.ONE*art
  rail_glyph.modulate = tint
 for i in miniature_foods.size():
  var offset := Vector2(25,20) if power_kind == "flick" else Vector2(23,5) if power_kind == "scoop_pour" else Vector2(-22 if i == 0 else 22,22)
  miniature_foods[i].position = icon_center + offset*scale
  miniature_foods[i].scale = Vector2.ONE*scale
  miniature_foods[i].modulate = tint
 var label := label_layout()
 for line in label.lines:
  draw_string(get_theme_font("font"),line.origin,line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size,Color("fff8eb") if not unavailable else Color("aab7ca"))
 if power_selected and not unavailable:
  draw_line(Vector2(size.x*0.5-23,size.y-3),Vector2(size.x*0.5+23,size.y-3),Color("ffc94b"),2.0,true)
 if stock >= 0:
  var badge := badge_layout()
  draw_circle(badge.center+Vector2(0,1.5),14,Color(0.01,0.04,0.12,0.65))
  draw_circle(badge.center,14,Color("fff1d1") if not unavailable else Color("d2d8dd"))
  draw_arc(badge.center,14,0,TAU,40,Color("e8bd70"),1.0,true)
  var font := get_theme_font("font")
  var width := font.get_string_size(badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,badge.font_size).x
  draw_string(font,badge.center+Vector2(-width*0.5,6),badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,badge.font_size,Color("0d2b52"))
