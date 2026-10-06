class_name ChopEconomyFlow
extends Node

const Ledger = preload ( "res://scripts/economy.gd" )
const Store = preload ( "res://scripts/save_store.gd" )
const Provider = preload ( "res://scripts/commercial_provider.gd" )
var provider : = Provider . new ( )
const Delivery = preload ( "res://scripts/receipt_delivery.gd" )
var delivery : = Delivery . new ( )
var game
var ledger : = Ledger . new ( )
var enabled : = false
var controls : Array = [ ]
var balance_label : Label
var popup_balance : Panel
var popup_balance_value : Label
var wallet_button : Button
var extra_buttons : Array [ Button ] = [ ]
var active : = ""
var selected_power : = ""
var card_art : Array [ Node ] = [ ]
var loss_ids : Array = [ ]
var serial : = 0
var profile : = "user://approved-ui-responsive-v1"
var migration_profile : = "user://approved-ui-motion-v1"
var migration_operation : = "migration:responsive-ui:1"
var blocked : = false
var reward_kind : = ""
var reward_run : = ""
var restart_from_options : = false

func configure ( owner_game ) -> void :
 game = owner_game
 if game . selected_power_ui :
  profile = "user://qa-selected-powers-v1"
 delivery . configure ( self )
 var config : Dictionary = JSON . parse_string ( FileAccess . get_file_as_string ( "res://data/economy.json" ) )
 var ids : Array = [ ]
 for row in game . catalog . foods : ids . append ( row . id )
 config . food_ids = ids
 ledger . configure ( config )
 provider . configure ( config , true )
 enabled = game . catalog . prototype_powers and bool ( config . enabled ) and ( not game . testing or "--economy-test" in OS . get_cmdline_user_args ( ) )
 if not enabled : return
 if game . testing : profile = "user://qa-economy-flow"
 var wallet_back : = Panel . new ( )
 wallet_back . position = Vector2 ( 363 , 74 ) ; wallet_back . size = Vector2 ( 126 , 27 )
 wallet_back . visible = false
 wallet_back . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var wallet_style : = StyleBoxFlat . new ( )
 wallet_style . bg_color = Color ( "254465" ) ; wallet_style . border_color = Color ( "ba9555" )
 wallet_style . set_border_width_all ( 1 ) ; wallet_style . set_corner_radius_all ( 12 )
 wallet_back . add_theme_stylebox_override ( "panel" , wallet_style ) ; game . ui . add_child ( wallet_back )
 balance_label = game . _label ( "" , Rect2 ( 390 , 74 , 97 , 27 ) , 22 , Color ( "f6d285" ) )
 balance_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 balance_label . hide ( )
 game . best_label . position . y = 40 ; game . best_label . size . y = 35
 game . best_label . set_meta ( "number_bounds" , Vector2 ( 126 , 35 ) )
 var shell : = TextureRect . new ( ) ; shell . texture = load ( "res://assets/ui/cowrie.svg" )
 shell . expand_mode = TextureRect . EXPAND_IGNORE_SIZE ; shell . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
 shell . position = Vector2 ( 366 , 78 ) ; shell . size = Vector2 ( 23 , 23 )
 shell . mouse_filter = Control . MOUSE_FILTER_IGNORE ; shell . hide ( ) ; game . ui . add_child ( shell )
 wallet_button = ChopTouchButton . new ( )
 wallet_button . position = Vector2 ( 363 , 0 ) ; wallet_button . size = Vector2 ( 126 , 100 )
 wallet_button . flat = true ; wallet_button . tooltip_text = "Cowries · open local test shop"
 wallet_button . pressed . connect ( func ( ) : game . _ui_action ( show_shop ) )
 game . ui . add_child ( wallet_button ) ; wallet_button . hide ( ) ; controls . append ( wallet_button )
 for child in game . ui . get_children ( ) :
  if child is Label and child . text == "DISCOVERY PREVIEW · NO REWARDS" : child . text = "DISCOVER FOODS · OFFLINE TEST WALLET"

func load_profile ( ) -> Dictionary :
 game . store . configure ( game . catalog . data , game . tuning , profile )
 if game . testing : return { }
 var saved : Dictionary = game . store . load_snapshot ( )
 if not saved . is_empty ( ) :
  if saved . has ( "economy" ) : return saved
  var migrated : = saved . duplicate ( true )
  migrated . economy = ledger . fresh ( int ( saved . generation ) , saved . discovered )
  if game . store . commit_operation ( saved , migrated , "migration:economy:target:1" ) : return migrated
  blocked = true ; return { }
 if game . store . last_error != "No saved run." : return saved
 if game . selected_power_ui : return { }


 var source : String = migration_profile
 for candidate in [ migration_profile , "user://approved-ui-motion-v1" , "user://cowrie-economy-v1" , game . catalog . review_save_directory . trim_suffix ( "/" ) ] :
  if FileAccess . file_exists ( candidate + "/checkpoint.json" ) or FileAccess . file_exists ( candidate + "/checkpoint.bak" ) or FileAccess . file_exists ( candidate + "/operation.json" ) :
   source = candidate ; break
 var target : = profile + "/migration_source"
 DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( target ) )
 var found : = false
 for name in [ "checkpoint.json" , "checkpoint.bak" , "operation.json" ] :
  if FileAccess . file_exists ( source + "/" + name ) :
   found = true
   var error : = DirAccess . copy_absolute ( ProjectSettings . globalize_path ( source + "/" + name ) , ProjectSettings . globalize_path ( target + "/" + name ) )
   if error != OK :
    blocked = true ; game . store . last_error = "Legacy migration copy failed; original preserved" ; return { }
 if not found : return { }
 var legacy : = Store . new ( ) ; legacy . configure ( game . catalog . data , game . tuning , target )
 var before : Dictionary = legacy . load_snapshot ( )
 if before . is_empty ( ) :
  blocked = true ; game . store . last_error = "Legacy profile preserved: " + legacy . last_error ; return { }
 var after : = before . duplicate ( true )
 after . economy = before . economy . duplicate ( true ) if before . has ( "economy" ) else ledger . fresh ( int ( before . generation ) , before . discovered )
 if not game . store . commit_operation ( before , after , migration_operation ) :
  blocked = true ; return { }
 return after

func bootstrap ( ) -> void :
 if not enabled : return
 if ledger . state . is_empty ( ) :
  ledger . state = ledger . fresh ( game . generation )


  for key in game . wallet : game . wallet [ key ] = 0
  for key in game . power_set . state . wallet : game . power_set . state . wallet [ key ] = 0
  if game . selected_power_ui :
   game . pile_powers . state . wallet = { "scoop_pour" : 3 , "pair_up" : 3 }
   game . power_set . state . wallet . flick = 3 ; game . wallet . shake = 3
   game . toast ( "" )
  if not blocked and ( game . testing or game . store . last_error in [ "" , "No saved run." ] ) : game . checkpoint ( )
 game . _update_power_buttons ( ) ; refresh ( )
 delivery . deliver ( )
 if not ledger . state . pending . is_empty ( ) : recover_provider ( )

func refresh ( ) -> void :
 if not enabled or ledger . state . is_empty ( ) : return
 game . _fit_number ( balance_label , int ( ledger . state . balance ) , 22 )

 wallet_button . accessibility_name = "%s cowries. Open test shop" % ledger . state . balance
 game . ribbon . set_discovered ( ledger . state . claimed_foods )

func begin_new_run ( ) -> void :
 if not enabled or ledger . state . is_empty ( ) : return
 ledger . new_run ( ledger . state , game . generation )
 if not ledger . state . pending . is_empty ( ) : ledger . state . pending . status = "recovery_required"
 active = "" ; hide_extras ( ) ; refresh ( )

func restore ( data : Dictionary ) -> void :
 if enabled and data . has ( "economy" ) :
  ledger . state = data . economy . duplicate ( true ) ; refresh ( )

func _id ( prefix : String ) -> String :
 serial += 1
 return "%s:%s:%s:%s" % [ prefix , ledger . state . run . id , Time . get_ticks_usec ( ) , serial ]

func _commit ( before : Dictionary , after : Dictionary , id : String ) -> int :
 if blocked : game . toast ( "Wallet unavailable; preserved saves need review" ) ; return 0
 if not game . store . validate_snapshot ( before ) or not game . store . validate_snapshot ( after ) :
  game . toast ( "Transaction rejected: " + game . store . last_error ) ; return 0
 if not after . committed_ops . has ( id ) : after . committed_ops . append ( id )
 if game . testing or game . store . commit_operation ( before , after , id ) :
  ledger . state = after . economy . duplicate ( true )
  game . committed_ops = after . committed_ops . duplicate ( )
  refresh ( ) ; return 1
 var recovered : Dictionary = game . store . load_snapshot ( )
 if not recovered . is_empty ( ) and recovered . committed_ops . has ( id ) :
  game . restore_snapshot ( recovered ) ; refresh ( ) ; return 2
 game . toast ( "Transaction not applied: " + game . store . last_error )
 return 0

func prepare_merges ( pairs : Array [ Dictionary ] ) -> int :
 if not enabled or pairs . is_empty ( ) : return 1
 var before : Dictionary = game . make_snapshot ( )
 var after : = before . duplicate ( true )
 var removed : Array = [ ] ; var identities : Array = [ ]
 for pair in pairs :
  var a = game . foods . get ( pair . a ) ; var b = game . foods . get ( pair . b )
  if not a or not b or not a . active or not b . active : continue
  var tier : int = a . tier
  var p : Vector2 = ( a . position + b . position ) * 0.5
  var v : Vector2 = ( ( a . linear_velocity * a . mass + b . linear_velocity * b . mass ) / ( a . mass + b . mass ) * float ( game . tuning . merge . inherited_velocity_factor ) ) . limit_length ( float ( game . tuning . merge . max_inherited_velocity ) )
  removed . append ( a . uid ) ; removed . append ( b . uid )
  var result : Dictionary = append_merge_result ( after , a . snapshot ( game . catalog ) , b . snapshot ( game . catalog ) , p , v , true )
  if not result . get ( "ok" , false ) : return 0
  identities . append ( result . event )
 if identities . is_empty ( ) : return 1
 var keep : Array = [ ]
 for record in after . foods :
  if not removed . has ( int ( record . uid ) ) : keep . append ( record )
 after . foods = keep
 var category : String = "assisted" if after . assisted else "unassisted"
 after . bests [ category ] = maxi ( int ( after . bests [ category ] ) , int ( after . score ) )
 var id : String = "merge-batch:" + str ( identities ) . sha256_text ( ) . substr ( 0 , 32 )
 var balance_before : int = int ( ledger . state . balance )
 var result : = _commit ( before , after , id )
 if result == 1 and int ( ledger . state . balance ) > balance_before :
  game . toast ( "+%s cowries · first foods and merges" % ( int ( ledger . state . balance ) - balance_before ) )
 return result

func append_merge_result ( after : Dictionary , a : Dictionary , b : Dictionary , p : Vector2 , v : Vector2 , place_on_board : bool ) -> Dictionary :

 var tier : = int ( a . tier )
 if a . uid == b . uid or tier != int ( b . tier ) or tier < 1 or tier > game . catalog . foods . size ( ) : return { }
 var event : String = "merge:%s:%s:%s" % [ after . economy . run . id if enabled else str ( game . generation ) , mini ( a . uid , b . uid ) , maxi ( a . uid , b . uid ) ]
 var successor : = mini ( tier + 1 , game . catalog . foods . size ( ) )
 if enabled :
  ledger . note_merge ( after . economy , event , game . catalog . item ( successor ) . id , successor )
  if not ledger . last_error . is_empty ( ) : return { }
 var record : Dictionary = { }
 if tier < game . catalog . foods . size ( ) :
  p . x = game . clamped_x ( p . x , tier + 1 )
  p . y = clampf ( p . y , float ( game . layout . tray_wall_top_y ) + game . catalog . radius ( tier + 1 ) , float ( game . layout . tray_floor_y ) - game . catalog . radius ( tier + 1 ) )
  var food_id : String = game . catalog . item ( tier + 1 ) . id
  record = { "uid" : int ( after . next_id ) , "tier" : tier + 1 , "food_id" : food_id , "position" : [ p . x , p . y ] , "velocity" : [ v . x , v . y ] , "rotation" : 0.0 , "angular_velocity" : 0.0 , "age" : 0.0 , "eligible" : true , "fresh" : false }
  if place_on_board : after . foods . append ( record )
  after . next_id = int ( after . next_id ) + 1 ; after . stats . highest_tier = maxi ( int ( after . stats . highest_tier ) , tier + 1 )
  if not after . discovered . has ( food_id ) : after . discovered . append ( food_id )
 else : after . stats . feasts = int ( after . stats . feasts ) + 1
 after . score = int ( after . score ) + game . catalog . score_for_pair ( tier )
 var category : String = "assisted" if after . assisted else "unassisted"
 after . bests [ category ] = maxi ( int ( after . bests [ category ] ) , int ( after . score ) )
 return { "ok" : true , "food" : record , "event" : event }

func note_acquisition ( after : Dictionary , tier : int ) -> bool :
 if not enabled : return true
 ledger . note_food ( after . economy , game . catalog . item ( tier ) . id , tier )
 return ledger . last_error . is_empty ( )

func commit_drop ( tier : int , point : Vector2 ) -> bool :
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 game . power_set . append_drop ( after , tier , point )
 if not note_acquisition ( after , tier ) : return false
 var id : String = "drop:%s:%s" % [ ledger . state . run . id , game . next_id ]
 var result : = _commit ( before , after , id )
 if result == 0 : return false
 if result == 1 : game . power_set . apply_live_commit ( after )
 game . audio . cue ( "drop" ) ; game . dirty = true ; refresh ( ) ; return true

func stock ( kind : String ) -> int :
 return game . pile_powers . stock ( kind ) if kind in [ "scoop_pour" , "pair_up" ] else int ( game . power_set . state . wallet . get ( kind , 0 ) ) if kind != "shake" else int ( game . wallet . shake )

func offer_power ( kind : String ) -> bool :
 if not enabled or not kind in Ledger . POWER_IDS or stock ( kind ) > 0 : return false
 if game . game_over or not game . pause_reasons . is_empty ( ) or game . power_set . busy ( ) or game . pile_powers . busy ( ) or game . shake . active : return true
 _fund_panel ( kind )
 return true

func buy_power ( kind : String ) -> bool :
 if not kind in Ledger . POWER_IDS or kind in [ "scoop_pour" , "pair_up" ] : return false
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 var id : = _id ( "power-buy" )
 if not ledger . spend ( after . economy , id , ledger . power_cost ( kind ) , kind + " charge" ) :
  game . toast ( ledger . last_error ) ; return false
 if kind in [ "scoop_pour" , "pair_up" ] : after . pile_powers . wallet [ kind ] = int ( after . pile_powers . wallet [ kind ] ) + 1
 elif kind == "shake" : after . wallet . shake = int ( after . wallet . shake ) + 1
 else : after . power_set . wallet [ kind ] = int ( after . power_set . wallet [ kind ] ) + 1
 var result : = _commit ( before , after , id )
 if result == 0 : return false
 if result == 1 :
  game . wallet = after . wallet . duplicate ( true ) ; game . power_set . state . wallet = after . power_set . wallet . duplicate ( true )
  game . pile_powers . state . wallet = after . pile_powers . wallet . duplicate ( true )
 game . _update_power_buttons ( ) ; close ( ) ; game . toast ( "%s charge ready · tap its power" % kind . replace ( "_" , " " ) ) ; return true

func continue_plan ( ) -> Array :
 var ranked : Array = [ ]
 var threshold : float = float ( game . layout . overflow_line_y ) + float ( ledger . configuration . continue_safe_margin )
 for food in game . foods . values ( ) :


  if food . active and food . position . y - food . radius < threshold :
   ranked . append ( { "uid" : food . uid , "top" : food . position . y - food . support_distance ( Vector2 . UP . rotated ( - food . rotation ) ) , "tier" : food . tier } )
 ranked . sort_custom ( func ( a , b ) : return a . top < b . top if a . top != b . top else a . uid < b . uid )
 if ranked . is_empty ( ) or ranked . size ( ) > int ( ledger . configuration . continue_max_removals ) : return [ ]
 var ids : Array = [ ]
 for row in ranked : ids . append ( row . uid )

 var r : float = game . catalog . radius ( game . ready_tier )
 var corridor : = false
 for x in range ( int ( game . layout . tray_left + r ) , int ( game . layout . tray_right - r ) + 1 , 12 ) :
  var clear : = true
  for food in game . foods . values ( ) :
   if food . active and not ids . has ( food . uid ) and food . position . distance_squared_to ( Vector2 ( x , float ( game . layout . ready_center_y ) ) ) < pow ( food . radius + r + 1.0 , 2 ) : clear = false ; break
  if clear : corridor = true ; break
 return ids if corridor else [ ]

func show_loss ( ) -> void :
 if not enabled : return
 loss_ids = continue_plan ( )
 var cost : = ledger . continue_cost ( ledger . state )
 var can_continue : = cost >= 0 and not loss_ids . is_empty ( )
 _show ( "loss" , "Continue?" if can_continue else "Nice run!" , "" , "Continue · %s" % cost if can_continue else "New run · Free" , "New run · Free" )
 var sections : Array = [ ]
 if can_continue :
  var ordinal : int = int ( ledger . state . run . continues )
  var next_note : String = "Next continue: %s" % int ( ledger . configuration . continue_costs [ ordinal + 1 ] ) if ordinal + 1 < ledger . configuration . continue_costs . size ( ) else "Last continue"
  game . modal_body . text = "Keep your score · %s of 3\n%s" % [ ordinal + 1 , next_note ]
  var art : = _loss_art ( )
  sections = [ { "node" : art , "height" : 270.0 , "art" : true } , { "node" : game . modal_body } ]
 else :
  game . modal_body . text = "Score · %s\n%s" % [ game . score , "3 continues used" if cost < 0 else "Fresh tray, fresh start" ]
  var trophy : = TextureRect . new ( ) ; trophy . texture = load ( "res://assets/ui/run_trophy.svg" )
  trophy . expand_mode = TextureRect . EXPAND_IGNORE_SIZE ; trophy . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
  trophy . mouse_filter = Control . MOUSE_FILTER_IGNORE ; game . modal . add_child ( trophy ) ; card_art . append ( trophy )
  sections = [ { "node" : trophy , "height" : 190.0 } , { "node" : game . modal_body } ]
  game . cancel_button . hide ( )
 game . confirm_button . disabled = can_continue and int ( ledger . state . balance ) < cost
 var actions : Array = [ game . confirm_button ]
 if can_continue and OS . is_debug_build ( ) and not ( game . rewarded_ads != null and game . rewarded_ads . enabled ( ) ) and ledger . reward_available ( ledger . state , "continue" ) :
  extra ( "Demo ad · 1 continue" , _row ( 2 ) , func ( ) : start_reward ( "continue" ) )
  actions . append ( extra_buttons . back ( ) )
 if can_continue : actions . append ( game . cancel_button )
 _balance ( ) ; _present ( sections , actions )
 if can_continue : _currency_button ( game . confirm_button )

func continue_run ( rewarded : bool = false , earned_receipt : Dictionary = { } ) -> bool :
 var ids : = continue_plan ( ) ; var cost : = ledger . continue_cost ( ledger . state )
 if not game . game_over or ids . is_empty ( ) or ids != loss_ids or cost < 0 : game . toast ( "Tray changed; no charge used" ) ; return false
 if rewarded :
  if game . pause_reasons . has ( "background" ) or not ledger . reward_available ( ledger . state , "continue" ) or earned_receipt . is_empty ( ) : return false
  var event : Dictionary = delivery . find ( ledger . state , str ( earned_receipt . get ( "id" , "" ) ) )
  if event . is_empty ( ) or event . phase != "earned" or not provider . same_value ( event . receipt , earned_receipt ) or not delivery . continue_matches ( event ) : return false
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 var id : String = "continue:%s:%s" % [ ledger . state . run . id , int ( ledger . state . run . continues ) + 1 ]
 if rewarded :
  if not ledger . transact ( after . economy , "earned:" + str ( earned_receipt . receipt_id ) , 0 , "TEST earned continue" ) : return false
  after . economy . run . ad_offers = int ( after . economy . run . ad_offers ) + 1
  after . economy . run . ad_continues = int ( after . economy . run . ad_continues ) + 1
  after . economy . pending = { }
  delivery . find ( after . economy , earned_receipt . id ) . phase = "delivered"
 else :
  if not ledger . spend ( after . economy , id , cost , "Continue" ) :
   game . toast ( ledger . last_error ) ; return false
 after . economy . run . continues = int ( after . economy . run . continues ) + 1
 var keep : Array = [ ]
 for record in after . foods :
  if not ids . has ( int ( record . uid ) ) : keep . append ( record )
 after . foods = keep ; after . game_over = false ; after . danger = 0.0
 after . assisted = true
 after . bests . assisted = maxi ( int ( after . bests . assisted ) , int ( after . score ) )
 var result : = _commit ( before , after , id )
 if result == 0 : return false
 if result == 1 :
  for uid in ids :
   if game . foods . has ( uid ) :
    var food = game . foods [ uid ]
    if not game . settings . reduced_motion :
     var ghost : = ChopFoodVisual . new ( ) ; ghost . setup ( game . catalog , food . tier )
     ghost . position = food . position ; ghost . rotation = food . rotation ; game . add_child ( ghost )
     var tween : Tween = game . create_tween ( ) . set_pause_mode ( Tween . TWEEN_PAUSE_PROCESS )
     tween . set_parallel ( true )
     tween . tween_property ( ghost , "scale" , Vector2 . ONE * 0.72 , 0.16 ) . set_trans ( Tween . TRANS_QUAD ) . set_ease ( Tween . EASE_IN )
     tween . tween_property ( ghost , "modulate:a" , 0.0 , 0.16 )
     tween . chain ( ) . tween_callback ( ghost . queue_free )
    game . _consume ( food )
  game . game_over = false ; game . danger = 0.0 ; game . assisted = true ; game . _update_score ( )
 game . set_pause_reason ( "resume" , true )
 game . set_pause_reason ( "game_over" , false )
 close ( )
 game . _show_modal ( "Room to continue" , "%s %s cleared · %s points kept.\nResume when ready." % [ ids . size ( ) , "food" if ids . size ( ) == 1 else "foods" , game . score ] , "Resume" , "Fresh run" )
 game . audio . cue ( "power" ) ; return true

func show_shop ( ) -> void :
 if not enabled or ledger . state . is_empty ( ) or game . power_set . busy ( ) or not game . power . is_empty ( ) : return
 _show ( "shop" , "Get cowries" , "OFFLINE TEST\nDemo credits · No payment" , "Back" , "Back" )
 _card ( 740 )
 game . confirm_button . hide ( ) ; game . cancel_button . position = game . modal . position + Vector2 ( 35 , 628 ) ; game . cancel_button . size = Vector2 ( 530 , 96 )
 var index : = 0
 for product in ledger . configuration . products :
  var product_id : String = product
  var amount : int = int ( ledger . configuration . products [ product ] )
  extra ( "Demo +%s" % amount , _row ( index + 1 ) , func ( ) : demo_purchase ( product_id ) )
  var purchase_button : Button = extra_buttons [ -1 ]
  purchase_button . icon = load ( "res://assets/ui/cowrie_ui.png" )
  purchase_button . add_theme_constant_override ( "icon_max_width" , 54 )
  purchase_button . icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
  purchase_button . expand_icon = true
  var text_width : float = purchase_button . get_theme_font ( "font" ) . get_string_size ( purchase_button . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , purchase_button . get_theme_font_size ( "font_size" ) ) . x
  purchase_button . add_theme_constant_override ( "h_separation" , 12 )
  for name in [ "normal" , "hover" , "pressed" ] :
   var style : StyleBox = purchase_button . get_theme_stylebox ( name ) . duplicate ( )
   style . content_margin_left = ( purchase_button . size . x - text_width - 76 ) * 0.5
   style . content_margin_right = style . content_margin_left
   purchase_button . add_theme_stylebox_override ( name , style )
  index += 1
 _balance ( ) ; _present ( [ ] , extra_buttons + [ game . cancel_button ] )

func show_charge_shop ( ) -> void :
 _show ( "charge_shop" , "Power charges" , "Balance %s cowries\n\nChoose a power to review its use and price.\nCharges wait until you use them.\nYour tray stays paused." % ledger . state . balance , "Close" , "Back to shop" )
 var index : = 0
 for kind in ( [ "flick" , "scoop_pour" , "pair_up" , "shake" ] if game . selected_power_ui else [ "flick" , "batch" , "two_course" , "shake" ] ) :
  var key : String = kind
  extra ( "%s · %s owned" % [ "Batch practice" if key == "batch" else key . replace ( "_" , " " ) . capitalize ( ) , stock ( key ) ] , Rect2 ( 65 + ( index % 2 ) * 310 , 817 + ( index / 2 ) * 108 , 280 , 96 ) , func ( ) : _fund_panel ( key ) )
  index += 1
 _present ( [ ] , extra_buttons + [ game . confirm_button , game . cancel_button ] )

func show_pile_ready ( kind : String ) -> bool :
 if not kind in [ "scoop_pour" , "pair_up" ] or stock ( kind ) <= 0 : return false
 selected_power = kind
 _show ( "pile_ready" , "Scoop & Pour" if kind == "scoop_pour" else "Pair Up" , "Tap up to 3 foods.\nThen choose a spot." if kind == "scoop_pour" else "Pick a matching pair." , "Pick foods" if kind == "scoop_pour" else "Choose" , "Cancel" )
 var art : = _power_art ( kind )
 _present ( [ { "node" : art , "height" : 190.0 , "art" : true } , { "node" : game . modal_body } ] )
 return true

func _fund_panel ( kind : String ) -> void :
 selected_power = kind
 if kind in [ "scoop_pour" , "pair_up" ] :
  _show ( "power" , "Scoop & Pour" if kind == "scoop_pour" else "Pair Up" , "No uses left" , "Not available" , "Cancel" )
  var art : = _power_art ( kind )
  game . confirm_button . hide ( )
  if _reward_offer ( ) :
   extra ( "Watch ad · 1 use" if game . rewarded_ads . can_offer ( ) else "Test ad · 1 use" , Rect2 ( game . modal . position + Vector2 ( 35 , 472 ) , Vector2 ( 530 , 96 ) ) , func ( ) : start_reward ( "power" ) )
   game . modal_title . text = "Get 1 %s" % ( "Scoop & Pour" if kind == "scoop_pour" else "Pair Up" )
   game . modal_body . text = "No uses left.\nOptional ad · finish to earn 1 use."
   _present ( [ { "node" : art , "height" : 190.0 , "art" : true } , { "node" : game . modal_body } ] , [ extra_buttons . back ( ) , game . cancel_button ] , "Leaving early may give no reward." )
  else : _present ( [ { "node" : art , "height" : 190.0 , "art" : true } , { "node" : game . modal_body } ] , [ game . cancel_button ] )
  return
 var name : String = { "flick" : "Flick" , "batch" : "Batch" , "two_course" : "Two-course" , "shake" : "Shake" , "scoop_pour" : "Scoop & Pour" , "pair_up" : "Pair Up" } [ kind ]
 var purpose : String = { "flick" : "Tap a food, then swipe" , "batch" : "Land two drops, then merge" , "two_course" : "Aim both foods, then drop" , "shake" : "Shake gently · or use touch" , "scoop_pour" : "Pick up to 3 · choose a lane" , "pair_up" : "Pick two matching foods" } [ kind ]
 var cost : = ledger . power_cost ( kind )
 _show ( "power" , name , purpose + "\n%s ready" % stock ( kind ) , "Get free practice" if cost == 0 else "Buy 1 · %s" % cost , "Cancel" )
 game . confirm_button . disabled = int ( ledger . state . balance ) < cost
 _card ( 880 )
 game . modal_body . position . y = 260 ; game . modal_body . size . y = 150
 if kind in [ "scoop_pour" , "pair_up" ] : game . modal_body . position . y = 330
 if kind == "flick" : game . modal_body . position . y = 330 ; game . modal_body . size . y = 108
 game . confirm_button . position = _row ( 1 ) . position
 if cost > 0 : _currency_button ( game . confirm_button )
 _power_art ( kind )
 if int ( ledger . state . balance ) < cost : game . modal_body . text += "\nNeed %s more" % ( cost - int ( ledger . state . balance ) )
 if cost > 0 and _reward_offer ( ) and ledger . reward_available ( ledger . state , "power" ) : extra ( "Watch ad · 1 use" if game . rewarded_ads . can_offer ( ) else "Demo ad · 1 use" , _row ( 2 ) , func ( ) : start_reward ( "power" ) )
 if cost > 0 and OS . is_debug_build ( ) : extra ( "Get cowries" , _row ( 3 ) , show_shop )
 _balance ( )
 var actions : Array = [ game . confirm_button ] + extra_buttons + [ game . cancel_button ]
 _present ( [ { "node" : card_art . back ( ) , "height" : 280.0 if kind == "flick" else 190.0 , "art" : true } , { "node" : game . modal_body } ] , actions )

func _reward_offer ( ) -> bool :
 return ( game . rewarded_ads != null and game . rewarded_ads . can_offer ( ) ) or ( OS . is_debug_build ( ) and not ( game . rewarded_ads != null and game . rewarded_ads . enabled ( ) ) )

func show_options ( ) -> void :
 if game . power_set . busy ( ) or game . pile_powers . busy ( ) or game . shake . active or not game . power . is_empty ( ) : return
 _show ( "options" , "Settings" , "" , "Done" , "" )
 game . modal_body . hide ( ) ; game . cancel_button . hide ( )
 _settings_toggle ( "Music" , not game . settings . muted and not game . settings . get ( "music_muted" , false ) , 0 , func ( ) : game . toggle_audio_channel ( "music_muted" ) ; show_options ( ) )
 _settings_toggle ( "Sound effects" , not game . settings . muted and not game . settings . get ( "sfx_muted" , false ) , 0 , func ( ) : game . toggle_audio_channel ( "sfx_muted" ) ; show_options ( ) )
 _settings_toggle ( "Reduce motion" , game . settings . reduced_motion , 0 , func ( ) :
  game . settings . reduced_motion = not game . settings . reduced_motion
  game . checkpoint ( ) ; game . _process ( 0 ) ; show_options ( ) )
 extra ( "How to play" , Rect2 ( ) , func ( ) :
  close ( )
  if game . drop_guide : game . drop_guide . replay ( ) )
 extra_buttons . back ( ) . set_meta ( "menu_role" , "secondary" )
 extra ( "Privacy policy" , Rect2 ( ) , open_privacy_policy )
 extra_buttons . back ( ) . set_meta ( "menu_role" , "secondary" )
 var ad_settings : bool = game . rewarded_ads != null and ( game . rewarded_ads . privacy_required ( ) or ( game . rewarded_ads . enabled ( ) and not game . rewarded_ads . age_chosen ) )
 if ad_settings :
  extra ( "Privacy choices" if game . rewarded_ads . privacy_required ( ) else "Age preference" , Rect2 ( ) , func ( ) :
   if game . rewarded_ads . privacy_required ( ) : game . rewarded_ads . show_privacy ( )
   else : game . rewarded_ads . show_age_choice ( ) )
  extra_buttons . back ( ) . set_meta ( "menu_role" , "secondary" )
 var actions : Array = extra_buttons . duplicate ( ) ; actions . append ( game . confirm_button )
 extra ( "New run" , Rect2 ( ) , show_new_run_confirmation )
 extra_buttons . back ( ) . set_meta ( "menu_role" , "secondary" ) ; actions . append ( extra_buttons . back ( ) )
 _present ( [ ] , actions , "New run starts this tray over." )

func open_privacy_policy ( ) -> Error :
 var url : String = game . rewarded_ads . configuration . get ( "privacy_policy_url" , "" ) if game . rewarded_ads else ""
 if not url . begins_with ( "https://" ) :
  game . toast ( "Privacy policy unavailable" )
  return ERR_UNCONFIGURED

 if game . testing : return OK
 var error : = OS . shell_open ( url )
 if error != OK : game . toast ( "Could not open privacy policy" )
 return error

func _settings_rule ( y : float ) -> void :
 var rule : = ColorRect . new ( ) ; game . modal . add_child ( rule ) ; card_art . append ( rule )
 rule . position = Vector2 ( 28 , y ) ; rule . size = Vector2 ( 544 , 2 ) ; rule . color = Color ( "e6d8bd" )
 rule . mouse_filter = Control . MOUSE_FILTER_IGNORE

func _settings_toggle ( label : String , value : bool , y : float , action : Callable ) -> void :
 var button : Button = preload ( "res://scripts/settings_toggle.gd" ) . new ( )
 button . position = game . modal . position + Vector2 ( 24 , y ) ; button . size = Vector2 ( 552 , 96 )
 button . set_meta ( "menu_role" , "setting" )
 button . configure ( label , value ) ; button . pressed . connect ( func ( ) : game . _ui_action ( action ) )
 game . ui . add_child ( button ) ; button . z_index = 30 ; extra_buttons . append ( button ) ; controls . append ( button )

func show_new_run_confirmation ( ) -> void :
 restart_from_options = active == "options"
 _show ( "new_run_confirm" , "New run?" , "Start this run over?\nYour cowries stay." , "New run" , "Keep playing" )
 game . modal_body . show ( )

func _prepare_provider ( kind : String , product : String = "" , power : String = "" , placement : String = "" , native_test : bool = false , native_reward : bool = false ) -> bool :
 if not provider . available ( ) : game . toast ( "Live provider unavailable" ) ; return false
 if delivery . events ( ledger . state ) . size ( ) >= 10000 : game . toast ( "Saved provider request limit reached; review needed" ) ; return false
 if not ledger . state . pending . is_empty ( ) : game . toast ( "Resolve the existing TEST request first" ) ; recover_provider ( ) ; return false
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 var id : String = ( "admob-" if native_reward else ( "test-native-" if native_test else "test-" ) ) + _id ( kind ) . sha256_text ( ) . substr ( 0 , 40 )
 var request : Dictionary = provider . intent ( kind , id , ledger . state . run . id , product , power , placement )
 if request . is_empty ( ) : return false
 after . economy . pending = request
 delivery . register ( after . economy , request )
 return _commit ( before , after , "prepare:" + id ) != 0

func demo_purchase ( product : String ) -> bool :
 if not _prepare_provider ( "purchase" , product ) : return false
 _show ( "purchase" , "Demo credits" , "Add %s demo cowries\nNo payment" % int ( ledger . configuration . products [ product ] ) , "Add demo credits" , "Cancel" )
 return true

func finish_purchase ( outcome : String = "purchased" ) -> bool :
 if active != "purchase" or ledger . state . pending . is_empty ( ) or ledger . state . pending . kind != "purchase" : return false
 var request : Dictionary = ledger . state . pending . duplicate ( true )
 var receipt : Dictionary = provider . resolve ( request , outcome )
 if receipt . status != "purchased" : return _unearned ( outcome )
 if not delivery . receive ( receipt ) : return false
 if game . pause_reasons . has ( "background" ) : return true
 retry_consumption ( ) ; show_shop ( ) ; return true

func retry_consumption ( simulate_failure : bool = false ) -> bool :
 if ledger . state . consume_outbox . is_empty ( ) : return true
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 var keep : Array = [ ]
 for row in after . economy . consume_outbox :
  if not provider . consume ( row , simulate_failure ) : keep . append ( row )
 if keep . size ( ) == after . economy . consume_outbox . size ( ) : return false
 after . economy . consume_outbox = keep
 return _commit ( before , after , _id ( "consume" ) ) != 0

func start_reward ( kind : String ) -> void :
 if game . rewarded_ads and game . rewarded_ads . enabled ( ) :
  if game . rewarded_ads . can_offer ( ) : game . rewarded_ads . begin ( kind )
  return
 if not OS . is_debug_build ( ) : return
 if game . test_ads and game . test_ads . available ( ) : game . test_ads . begin ( kind ) ; return
 if not ledger . reward_available ( ledger . state , kind ) : return
 if not _prepare_provider ( "reward" , "" , selected_power if kind == "power" else "" , kind ) : return
 reward_kind = kind ; reward_run = ledger . state . run . id
 _show ( "reward" , "Demo ad" , "Offline test\nFinish to earn 1 %s" % ( "continue" if kind == "continue" else "use" ) , "Finish demo" , "Cancel" )

func finish_reward ( outcome : String = "earned" ) -> bool :
 if active != "reward" or ledger . state . pending . is_empty ( ) or ledger . state . pending . kind != "reward" : return false
 if game . pause_reasons . has ( "background" ) : return false
 var request : Dictionary = ledger . state . pending . duplicate ( true )
 if request . run_id != ledger . state . run . id : game . toast ( "Old run reward needs reconciliation" ) ; return false
 var receipt : Dictionary = provider . resolve ( request , outcome )
 if receipt . status != "earned" : return _unearned ( outcome )
 return delivery . receive ( receipt )

func receive_receipt ( receipt : Dictionary ) -> bool :


 return delivery . receive ( receipt )

func _unearned ( outcome : String ) -> bool :
 var before : Dictionary = game . make_snapshot ( ) ; var after : = before . duplicate ( true )
 if outcome == "pending" : after . economy . pending . status = "pending"
 else :
  if not after . economy . pending . is_empty ( ) : delivery . close_request ( after . economy , after . economy . pending . id )
  after . economy . pending = { }
 if _commit ( before , after , _id ( "unearned" ) ) == 0 : return false
 close ( ) ; game . toast ( "%s · nothing granted" % outcome . capitalize ( ) ) ; game . _restore_interruption_modal ( ) ; return false

func recover_provider ( ) -> void :
 var request : Dictionary = ledger . state . pending
 if request . is_empty ( ) : return
 if request . id . begins_with ( "admob-" ) :
  if game . rewarded_ads . recover ( ) : return
  _show ( "rewarded_interrupted" , "Ad interrupted" , "No earned reward recorded." , "Close" , "" ) ; return
 if request . id . begins_with ( "test-native-" ) :
  _show ( "native_interrupted" , "Test ad interrupted" , "No reward recorded" , "Close" , "" ) ; return
 if request . status == "recovery_required" or ( request . kind == "reward" and request . run_id != ledger . state . run . id ) :
  _show ( "reconciliation" , "Saved TEST request" , """This request belongs to an earlier run.
No reward was applied to this tray.
Keep it for review or cancel this local TEST intent.""" , "Keep request" , "Cancel TEST request" )
 elif request . kind == "purchase" :
  _show ( "purchase" , "Pending TEST purchase" , """The original request is saved.
Finish the same TEST receipt or cancel.
No real payment has occurred.""" , "Finish TEST purchase" , "Cancel TEST request" )
 else :
  selected_power = request . power_id ; loss_ids = continue_plan ( )
  _show ( "reward" , "Incomplete TEST ad" , """No earned reward was recorded.
Finish this saved TEST offer or close it.
Your existing tray is preserved.""" , "Finish · earn reward" , "Close · no reward" )

func interrupt ( ) -> void :


 if active in [ "reward" , "purchase" ] : close ( )

func _show ( kind : String , title : String , body : String , yes : String , no : String ) -> void :
 hide_extras ( ) ; active = kind
 game . confirm_button . icon = null
 game . confirm_button . add_theme_constant_override ( "icon_max_width" , 0 )
 if popup_balance : popup_balance . hide ( )
 game . input . cancel ( ) ; game . set_pause_reason ( "economy" , true )
 game . _show_modal ( title , body , yes , no )
 game . modal_body . show ( )
 _present ( )

func _present ( sections : Array = [ ] , actions : Array = [ ] , footer : String = "" ) -> void :
 if sections . is_empty ( ) : sections = [ { "node" : game . modal_body } ]
 if actions . is_empty ( ) : actions = [ game . confirm_button , game . cancel_button ]
 if popup_balance and popup_balance . visible :
  sections = sections . duplicate ( ) ; sections . push_front ( { "node" : popup_balance , "height" : 48.0 , "width" : 170.0 } )
 game . ModalLayout . present ( game , sections , actions , footer )

func extra ( text : String , rect : Rect2 , action : Callable ) -> void :

 game . modal . size . y = maxf ( game . modal . size . y , rect . end . y + 18.0 - game . modal . position . y )
 game . modal . get_child ( 0 ) . size = game . modal . size
 var button : Button = game . _button ( text , rect , action , true )
 button . z_index = 30 ; extra_buttons . append ( button ) ; controls . append ( button )
 if text . begins_with ( "Demo ad" ) or text == "Get cowries" : _outline ( button )

func hide_extras ( ) -> void :
 for item in card_art : item . hide ( ) ; item . queue_free ( )
 card_art . clear ( )
 for button in extra_buttons :
  controls . erase ( button ) ; button . hide ( ) ; button . queue_free ( )
 extra_buttons . clear ( )

func close ( ) -> void :
 active = "" ; hide_extras ( ) ;
 if popup_balance : popup_balance . hide ( )
 game . _hide_modal ( ) ; game . set_pause_reason ( "economy" , false )

func confirm ( ) -> bool :
 if active . is_empty ( ) : return false
 match active :
  "ad_age" : game . rewarded_ads . choose_age ( "unknown" )
  "native_rewarded_ad" : game . rewarded_ads . show ( )
  "rewarded_interrupted" :
   if game . rewarded_ads . recover ( ) : close ( ) ; game . _restore_interruption_modal ( )
   elif not ledger . state . pending . is_empty ( ) and game . rewarded_ads . proof ( ledger . state . pending . id ) : game . toast ( "Reward kept for retry" )
   else : _unearned ( "closed" )
  "native_test_ad" : game . test_ads . show ( )
  "native_interrupted" :
   game . test_ads . recover ( )
   if ledger . state . pending . is_empty ( ) : close ( ) ; game . _restore_interruption_modal ( )
   elif game . test_ads . available ( ) and game . test_ads . bridge . testOutcome ( ledger . state . pending . id ) == "earned" : game . toast ( "Reward kept for retry" )
   else : _unearned ( "closed" )
  "new_run_confirm" , "scoop_new_run" : close ( ) ; game . new_run ( )
  "pile_ready" :
   var kind : = selected_power ; close ( ) ; game . pile_powers . arm ( kind )
  "power" : buy_power ( selected_power )
  "loss" :
   if ledger . continue_cost ( ledger . state ) < 0 or loss_ids . is_empty ( ) : close ( ) ; game . new_run ( )
   else : continue_run ( )
  "reward" : finish_reward ( )
  "purchase" : finish_purchase ( )
  _ : close ( ) ; game . _restore_interruption_modal ( )
 return true

func cancel ( ) -> bool :
 if active . is_empty ( ) : return false
 var old : = active
 if old == "charge_shop" : show_shop ( ) ; return true
 if old == "new_run_confirm" :
  if restart_from_options : show_options ( )
  else : close ( ) ; game . _restore_interruption_modal ( )
  return true
 if old == "ad_age" : game . rewarded_ads . choose_age ( "unknown" ) ; return true
 if old in [ "native_rewarded_ad" , "rewarded_interrupted" ] :
  if not ledger . state . pending . is_empty ( ) and game . rewarded_ads . proof ( ledger . state . pending . id ) : game . toast ( "Reward kept for retry" ) ; return true
  game . rewarded_ads . cancel ( ) ; _unearned ( "cancelled" ) ; return true
 if old in [ "native_test_ad" , "native_interrupted" ] :
  game . test_ads . cancel ( ) ; _unearned ( "cancelled" ) ; return true
 if old in [ "reward" , "purchase" , "reconciliation" ] :
  _unearned ( "cancelled" ) ; return true
 close ( )
 if old == "loss" : game . new_run ( )
 elif old == "reward" and game . game_over : show_loss ( )
 else : game . _restore_interruption_modal ( )
 return true

func _card ( height : float ) -> void :
 game . modal . position = game . ui_safe_rect . get_center ( ) - Vector2 ( 600 , height ) * 0.5
 game . modal . size = Vector2 ( 600 , height ) ; game . modal . get_child ( 0 ) . size = game . modal . size
 game . modal_title . position = Vector2 ( 30 , -16 ) ; game . modal_title . size = Vector2 ( 540 , 64 )
 game . modal_title . add_theme_font_size_override ( "font_size" , 36 )
 game . modal_body . position = Vector2 ( 35 , 110 ) ; game . modal_body . size = Vector2 ( 530 , 150 )
 game . confirm_button . position = _row ( 1 ) . position ; game . confirm_button . size = _row ( 1 ) . size
 game . cancel_button . position = game . modal . position + Vector2 ( 35 , height - 112 ) ; game . cancel_button . size = Vector2 ( 530 , 96 )

func _row ( index : int ) -> Rect2 :
 return Rect2 ( game . modal . position + Vector2 ( 35 , ( 448 if active == "power" and game . modal . size . y == 880 else 470 if active == "loss" and game . modal . size . y == 880 else 242 ) + ( index - 1 ) * 106 ) , Vector2 ( 530 , 96 ) )

func _balance ( ) -> void :
 if not popup_balance :
  popup_balance = Panel . new ( ) ; game . modal . add_child ( popup_balance )
  var pill : = StyleBoxFlat . new ( )
  pill . bg_color = Color ( "fdf8ea" ) ; pill . border_color = Color ( "f5c979" )
  pill . set_border_width_all ( 2 ) ; pill . set_corner_radius_all ( 24 )
  popup_balance . add_theme_stylebox_override ( "panel" , pill )
  popup_balance . mouse_filter = Control . MOUSE_FILTER_IGNORE
  var shell_icon : = TextureRect . new ( )
  shell_icon . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
  shell_icon . texture = load ( "res://assets/ui/cowrie_ui.png" )
  shell_icon . position = Vector2 ( 8 , 4 ) ; shell_icon . size = Vector2 ( 40 , 40 )
  shell_icon . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
  shell_icon . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
  shell_icon . mouse_filter = Control . MOUSE_FILTER_IGNORE ; popup_balance . add_child ( shell_icon )
  popup_balance_value = Label . new ( ) ; popup_balance . add_child ( popup_balance_value )
  popup_balance_value . position = Vector2 ( 50 , 2 ) ; popup_balance_value . size = Vector2 ( 104 , 44 )
  popup_balance_value . add_theme_color_override ( "font_color" , Color ( "06113d" ) )
  popup_balance_value . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  popup_balance_value . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  popup_balance_value . mouse_filter = Control . MOUSE_FILTER_IGNORE
 popup_balance . position = Vector2 ( 395 , 62 ) ; popup_balance . size = Vector2 ( 170 , 48 )
 popup_balance_value . text = str ( int ( ledger . state . balance ) )
 var font_size : = 24
 while font_size > 12 and popup_balance_value . get_theme_font ( "font" ) . get_string_size ( popup_balance_value . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x > 104 : font_size -= 1
 popup_balance_value . add_theme_font_size_override ( "font_size" , font_size )
 popup_balance . accessibility_name = "Cowries: %s" % ledger . state . balance
 popup_balance . show ( )

func _outline ( button : Button ) -> void :
 button . set_meta ( "menu_role" , "secondary" )
 game . ModalLayout . button_style ( button , "secondary" )

func _power_art ( kind : String ) -> Control :
 var group : = Control . new ( ) ; group . size = Vector2 ( 530 , 280 if kind == "flick" else 190 )
 group . mouse_filter = Control . MOUSE_FILTER_IGNORE ; game . modal . add_child ( group ) ; card_art . append ( group )
 var icon : = TextureRect . new ( )
 icon . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 icon . texture = load ( "res://assets/ui/%s.svg" % ( "shake_new" if kind == "shake" else kind ) )
 icon . position = Vector2 ( 215 , 100 ) ; icon . size = Vector2 ( 170 , 150 )
 if kind == "flick" :
  icon . texture = load ( "res://assets/ui/flick_hero.png" )
  icon . position = Vector2 ( 90 , 65 ) ; icon . size = Vector2 ( 320 , 263.45 )
 icon . expand_mode = TextureRect . EXPAND_IGNORE_SIZE ; icon . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
 icon . mouse_filter = Control . MOUSE_FILTER_IGNORE ; group . add_child ( icon )
 if kind == "shake" :
  icon . position -= Vector2 ( 35 , 65 ) ; return group
 var tiers : Array = [ 3 ] if kind in [ "flick" , "scoop_pour" ] else [ 3 , 3 ] if kind in [ "batch" , "pair_up" ] else [ 1 , 3 ]
 for index in tiers . size ( ) :
  var food : = ChopFoodVisual . new ( ) ; food . setup ( game . catalog , tiers [ index ] , 60.69 if kind == "flick" else 28 if kind in [ "scoop_pour" , "pair_up" ] else 40 )
  food . position = Vector2 ( 330 , 265 ) if kind == "flick" else Vector2 ( 342 , 177 ) if kind == "scoop_pour" else Vector2 ( 267 + index * 67 , 190 ) if kind == "pair_up" else Vector2 ( 260 + index * 85 , 190 )
  group . add_child ( food )
 for item in group . get_children ( ) : item . position -= Vector2 ( 35 , 65 )
 return group

func _loss_art ( ) -> Control :
 var group : = Control . new ( ) ; group . size = Vector2 ( 530 , 270 )
 group . mouse_filter = Control . MOUSE_FILTER_IGNORE ; game . modal . add_child ( group ) ; card_art . append ( group )

 var caption : = Label . new ( ) ; caption . text = "Score" ; caption . position = Vector2 ( 35 , 80 ) ; caption . size = Vector2 ( 530 , 34 )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER ; caption . add_theme_font_size_override ( "font_size" , 22 )
 caption . add_theme_color_override ( "font_color" , Color ( "06113d" ) ) ; caption . mouse_filter = Control . MOUSE_FILTER_IGNORE
 group . add_child ( caption )
 var value : = Label . new ( ) ; value . text = str ( game . score ) ; value . position = Vector2 ( 35 , 108 ) ; value . size = Vector2 ( 530 , 80 )
 value . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER ; value . add_theme_font_size_override ( "font_size" , 50 )
 value . add_theme_color_override ( "font_color" , Color ( "06113d" ) ) ; value . mouse_filter = Control . MOUSE_FILTER_IGNORE
 group . add_child ( value )
 var panel : = Panel . new ( ) ; panel . position = Vector2 ( 35 , 204 ) ; panel . size = Vector2 ( 530 , 140 ) ; panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var style : = StyleBoxFlat . new ( ) ; style . bg_color = Color ( "b98c55" ) ; style . border_color = Color ( "cbaa79" )
 style . set_border_width_all ( 2 ) ; style . set_corner_radius_all ( 20 ) ; panel . add_theme_stylebox_override ( "panel" , style )
 group . add_child ( panel )
 var halo : = Node2D . new ( ) ; halo . position = Vector2 ( 300 , 274 )
 halo . draw . connect ( func ( ) :
  for index in loss_ids . size ( ) :
   var c : = Vector2 ( ( index - ( loss_ids . size ( ) - 1 ) * 0.5 ) * 150 , 0 )
   for reach in [ 73.0 , 69.0 , 65.0 ] : halo . draw_circle ( c , reach , Color ( 1 , 0.79 , 0.22 , 0.12 ) )
   halo . draw_arc ( c , 63 , 0 , TAU , 48 , Color ( "fff2ae" ) , 4 , true )
   for ray in 7 :
    var direction : = Vector2 . from_angle ( PI + ray * PI / 6 )
    halo . draw_line ( c + direction * 76 , c + direction * 87 , Color ( "fec34b" ) , 6 , true ) )
 group . add_child ( halo )
 for index in loss_ids . size ( ) :
  if not game . foods . has ( loss_ids [ index ] ) : continue
  var food : = ChopFoodVisual . new ( ) ; food . setup ( game . catalog , game . foods [ loss_ids [ index ] ] . tier , 60 )
  food . position = Vector2 ( 300 + ( index - ( loss_ids . size ( ) - 1 ) * 0.5 ) * 150 , 274 )
  group . add_child ( food )

 for item in group . get_children ( ) : item . position -= Vector2 ( 35 , 80 )
 return group

func _currency_button ( button : Button ) -> void :
 button . icon = load ( "res://assets/ui/cowrie_ui.png" )
 button . expand_icon = true
 button . icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
 button . add_theme_constant_override ( "icon_max_width" , 48 )
 button . add_theme_constant_override ( "h_separation" , 12 )
 button . alignment = HORIZONTAL_ALIGNMENT_CENTER
 var text_width : = button . get_theme_font ( "font" ) . get_string_size ( button . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , button . get_theme_font_size ( "font_size" ) ) . x
 for name in [ "normal" , "hover" , "pressed" , "disabled" ] :
  var style : StyleBox = button . get_theme_stylebox ( name ) . duplicate ( )
  style . content_margin_left = maxf ( 10 , ( button . size . x - text_width - 60 ) * 0.5 )
  style . content_margin_right = style . content_margin_left
  button . add_theme_stylebox_override ( name , style )
