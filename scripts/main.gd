extends Node2D

enum {TITLE, CHAR, MPCHAR, SHOP, MAP_PICK, FIGHT, ROUND_END, MATCH_END}

const W := 960.0
const H := 540.0
const COLOURS := [
	Color("#ff4d4d"), Color("#ff9a3c"), Color("#ffd93d"), Color("#5ed16b"),
	Color("#34d1c4"), Color("#3f8cff"), Color("#ff6bcb"), Color("#f4f6f8"),
]
const SKIN_NAMES := ["PLAIN", "CAP", "CAPE", "SCARF", "BANDANA", "PLATES"]
const SKIN_WINS := [0, 0, 1, 2, 3, 4]
const WEAPON_NAMES := ["SWORD", "BAT", "HAMMER", "SPEAR", "FLAIL"]
const SLOT_NAMES := ["HEAD", "GLOVES", "BODY"]
const SLOT_ITEMS := [
	["NONE", "CAP", "BANDANA", "HORNS", "CROWN"],
	["BARE", "WRAPS", "KNUCKLES", "SPIKED"],
	["NONE", "CAPE", "SCARF", "PLATES"],
]
const STICK_C := Vector2(96, 486)
const STICK_R := 50.0
const HIT_C := Vector2(852, 474)
const HIT_R := 42.0
const SUP_C := Vector2(742, 388)
const SUP_R := 34.0
const METER_MAX := 100.0
const RAGDOLL_ON := true
const CRATE_COST := 100
const WIN_COINS := 60
const SAVE_PATH := "user://slapstick.cfg"

var player: CharacterBody2D
var enemy: CharacterBody2D
var sfx: Node
var cam: Camera2D
var world: Node2D
var font: SystemFont
var stage: Node2D

var state := 0
var round_no := 1
var p_score := 0
var e_score := 0
var wins := 0
var hitstop := 0.0
var shake := 0.0
var round_timer := 0.0
var t := 0.0
var winner := ""
var flashes: Array = []
var drop_free := true
var drop_kind := 1
var drop_pos := Vector2(480, 214)
var drop_timer := 8.0
var touch_mode := false
var device := "desktop"
var touch_ui := false
var touches := {}
var _prev_jump := false
var _prev_atk := 0
var _prev_jump2 := false
var _prev_atk2 := 0
var _prev_key := 0
var sel_col := 0
var sel_skin := 0
var sel_weapon := 0
var sel_map := 0
var focus_row := 0
var focus_idx := 0
var pad_hold := {}
var pickups: Array = []
var pickup_timer := 6.0
const PICKUP_LIFE := 14.0
const PICKUP_MAX := 2
const PICK_HEALTH := 0
const PICK_WEAPON := 1
const PICK_SHIELD := 2
const PICK_COLS: Array = [Color("#34c96a"), Color("#ffb02e"), Color("#59d8ff")]

# the menus belong to the same world as the fight: ember cave, warm rock and
# gold light, not a blue sky and green hills next to a maroon cave
var MENU: Dictionary = {
	"sky": [Color("#140a10"), Color("#3a1713")],
	"hill": [Color("#2a1210"), Color("#1c0b0a"), Color("#120607")],
	"slab": Color("#a8422b"), "top": Color("#f6b96f"), "under": Color("#6d2a1a"),
	"ceil": Color("#0d0507"), "name": "EMBER CAVE", "tag": ""}
const PICK_HEAL_AMOUNT := 35.0
const PICK_DMG_MULT := 1.75
const PICK_DMG_TIME := 8.0
const PICK_SHIELD_TIME := 8.0
var bounce_cd := {}
var portal_cd := {}
var spike_cd := {}
var mode := 0
var coins := 0
var owned_w := [0]
var owned_items := [[0, 1], [0, 1], [0, 1]]
var eq := [[0, 0, 0], [0, 0, 0]]
var sel_col_p := [0, 4]
var sel_w := [0, 0]
var tab := [0, 0]
var row := [0, 0]
var col := [0, 0]
var title_sel := 0
var map_sel := 0
var crate_msg := ""
var crate_t := 0.0
var stick_vec := [Vector2.ZERO, Vector2.ZERO]
var stick_on := [false, false]
var _stick_up := [false, false]
var stick_anchor := [Vector2.ZERO, Vector2.ZERO]
var stick_id := -1
var btn_hit := [false, false]
var btn_super := [false, false]
var hit_charge := [0.0, 0.0]
var hit_cd := [0.0, 0.0]
var _prev_hit := [false, false]
var _prev_sup := [false, false]
var touch_bind := {}
var jump_charge := [0.0, 0.0]
var jump_latch := [false, false]
var meter := 0.0
# set when SUPER is tapped before the meter is full, so the button answers
var sup_deny := 0.0

func _ready() -> void:
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	cam = Camera2D.new()
	cam.position = Vector2(W * 0.5, H * 0.5)
	add_child(cam)
	cam.ignore_rotation = false
	cam.make_current()
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	stage = $Stage
	remove_child(stage)
	world.add_child(stage)
	stage.z_index = -1
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Inter", "Helvetica Neue", "Segoe UI", "Arial", "sans-serif"])
	font.font_weight = 800
	_load()
	if OS.has_feature("web"):
		var d: Variant = JavaScriptBridge.eval("(window.__slapDevice||'desktop')", true)
		if d != null:
			device = str(d)
	# the on-screen controls are drawn on the web whatever the device says: a
	# player who cannot see a control has no game, and a JS heuristic guessing
	# "desktop" on a phone would leave him with nothing to press. The mouse
	# drives the same stick and buttons, so showing them costs nothing here.
	touch_ui = device != "desktop" or OS.has_feature("web")
	ov_layer = CanvasLayer.new()
	ov_layer.layer = 20
	add_child(ov_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.11, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_layer.add_child(dim)
	ov_phone = Control.new()
	ov_phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_phone.size = Vector2(300, 540)
	ov_phone.pivot_offset = Vector2(150, 270)
	ov_layer.add_child(ov_phone)
	var body := ColorRect.new()
	body.color = Color("#2a120d")
	body.size = Vector2(300, 540)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_phone.add_child(body)
	var face := ColorRect.new()
	face.color = Color("#f4f6f8")
	face.position = Vector2(12, 12)
	face.size = Vector2(276, 516)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_phone.add_child(face)
	var glass := ColorRect.new()
	glass.color = Color("#5b2419")
	glass.position = Vector2(26, 40)
	glass.size = Vector2(248, 436)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_phone.add_child(glass)
	var dot := ColorRect.new()
	dot.color = Color("#2a120d")
	dot.position = Vector2(138, 496)
	dot.size = Vector2(24, 12)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_phone.add_child(dot)
	ov_l1 = Label.new()
	ov_l1.text = "TURN YOUR PHONE SIDEWAYS"
	ov_l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_l1.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ov_l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_l1.add_theme_font_override("font", font)
	ov_l1.add_theme_font_size_override("font_size", 56)
	ov_l1.add_theme_color_override("font_color", Color.WHITE)
	ov_layer.add_child(ov_l1)
	ov_l2 = Label.new()
	ov_l2.text = "the fight needs the wide view"
	ov_l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ov_l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov_l2.add_theme_font_override("font", font)
	ov_l2.add_theme_font_size_override("font_size", 38)
	ov_l2.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	ov_layer.add_child(ov_l2)
	_spawn()

var portrait := false
var ov_layer: CanvasLayer
var ov_phone: Control
var ov_l1: Label
var ov_l2: Label

func _fit_view() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	portrait = vs.y > vs.x
	if not cam:
		return
	cam.rotation = 0.0 if UPRIGHT_PORTRAIT_FIGHT else (PI * 0.5 if portrait else 0.0)

func _play_rect() -> Rect2:
	if portrait:
		return Rect2(0, 0, W, H)
	var vr: Rect2 = get_viewport().get_visible_rect()
	if vr.size.x < 1.0 or vr.size.y < 1.0:
		return Rect2(0, 0, W, H)
	return vr

func ctl_count() -> int:
	return 2 if mode == 1 else 1

func ctl_stick(i: int) -> Vector2:
	var r: Rect2 = _play_rect()
	if mode == 1:
		var half: float = r.size.x * 0.5
		var x: float = r.position.x + half * 0.22 if i == 0 else r.end.x - half * 0.22
		return Vector2(x, r.end.y - 54.0)
	return Vector2(r.position.x + 96.0, r.end.y - 54.0)

# the buttons live at the far right edge of the screen, stacked, where the right
# thumb already is. They used to be clamped to the 960 design width, so on a wide
# phone screen they landed in the middle of the screen instead of the edge.
func ctl_hit(i: int) -> Vector2:
	var r: Rect2 = _play_rect()
	if mode == 1:
		var half: float = r.size.x * 0.5
		var x: float = r.position.x + half * 0.72 if i == 0 else r.end.x - half * 0.72
		return Vector2(x, r.end.y - 74.0)
	return Vector2(r.end.x - 78.0, r.end.y - 80.0)

func ctl_sup(i: int) -> Vector2:
	var r: Rect2 = _play_rect()
	if mode == 1:
		var half: float = r.size.x * 0.5
		var x: float = r.position.x + half * 0.72 if i == 0 else r.end.x - half * 0.72
		return Vector2(x, r.end.y - 200.0)
	return Vector2(r.end.x - 78.0, r.end.y - 200.0)

# the stick owns a fixed box at the bottom left, not the whole screen: a press
# anywhere in it grabs the stick at that point, and a press outside it can only
# ever be a button or a tap
func _stick_zone(i: int = 0) -> Rect2:
	var r: Rect2 = _play_rect()
	var half: float = r.size.x * 0.5
	# the movement zone covers the whole left half of the screen: a press that
	# landed a little right of the old 300 px line did nothing at all, which reads
	# as a dead control. It still stops well short of the right-hand buttons, and
	# the buttons are tested before the zone, so SUPER and HIT always take their
	# own touches.
	var w: float = minf(620.0, half)
	var h: float = minf(340.0, r.size.y * 0.72)
	if mode == 1:
		var x0: float = r.position.x if i == 0 else r.end.x - w
		return Rect2(x0, r.end.y - h, w, h)
	return Rect2(r.position.x, r.end.y - h, w, h)

func _menu_active() -> bool:
	return state == TITLE or state == CHAR or state == MPCHAR or state == SHOP or state == MAP_PICK

func _menu_space() -> Vector2:
	# on a phone held upright the start screens lay themselves out in a tall
	# 540x960 space instead of a 960x540 one, so the type and buttons come out
	# at thumb size and the screen is actually used
	if portrait and (state == TITLE or state == CHAR):
		var vp: Vector2 = get_viewport().get_visible_rect().size
		if vp.x < 1.0 or vp.y < 1.0:
			return Vector2(PW, PH)
		# match the phone's own aspect so the menu fills the screen edge to edge
		return Vector2(PW, clampf(PW * vp.y / vp.x, PH, PH * 1.8))
	return Vector2(W, H)

func _ps() -> float:
	return _menu_space().y / PH

func _menu_fit() -> void:
	# menus always draw upright, letterboxed into whatever screen the player has.
	# a phone in portrait must never rotate the start screen or split it in two.
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if vs.x < 1.0 or vs.y < 1.0:
		vs = Vector2(W, H)
	var sp: Vector2 = _menu_space()
	var z: float = minf(vs.x / sp.x, vs.y / sp.y)
	if z <= 0.01:
		z = 1.0
	cam.rotation = 0.0
	cam.zoom = Vector2(z, z)
	cam.position = sp * 0.5

func _menu_letterbox() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var z: float = maxf(cam.zoom.x, 0.001)
	var vis: Vector2 = vs / z
	draw_rect(Rect2(cam.position - vis * 0.5, vis), Color("#140a10"))

func _ui(p: Vector2) -> Vector2:
	if _menu_active() and cam:
		var vs: Vector2 = get_viewport().get_visible_rect().size
		var z: float = maxf(cam.zoom.x, 0.001)
		return (p - vs * 0.5) / z + cam.position
	return p

func _hud_xf() -> Transform2D:
	# One transform for the whole touch HUD. It maps HUD design units (the
	# screen, origin top left) into canvas coordinates, so the same numbers can
	# be drawn and hit-tested. The camera's own transform then maps canvas to
	# screen, which puts a design point back exactly on its own pixel:
	#   screen = (canvas - cam_center) * zoom + viewport/2 = design point
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if cam == null:
		return Transform2D.IDENTITY
	var z: float = maxf(cam.zoom.x, 0.01)
	var xf := Transform2D.IDENTITY.scaled(Vector2(1.0 / z, 1.0 / z))
	xf.origin = cam.get_screen_center_position() - vs * 0.5 / z
	return xf

func _screen_p(p: Vector2) -> Vector2:
	# touches arrive already in viewport units (Godot converts the window
	# through the stretch mode before we see them), and the HUD is drawn so a
	# design point lands on its own pixel. So the touch space and the drawn
	# space are the same one: use the point as it comes. Inverting the camera
	# transform here as well shifted every target by the camera offset, which
	# is what let a press at the middle of the screen land inside the stick
	# box at the bottom left, and what left the buttons untappable.
	return p

func _w2s(p: Vector2) -> Vector2:
	return world.position + p

const UPRIGHT_PORTRAIT_FIGHT := false

func _base_view() -> Vector2:
	var vs: Vector2 = get_viewport_rect().size
	if vs.x < 1.0:
		vs = Vector2(W, H)
	if UPRIGHT_PORTRAIT_FIGHT:
		return vs
	return Vector2(vs.y, vs.x) if portrait else vs

func _clamp_cam(c: Vector2, a: Rect2, vis: Vector2) -> Vector2:
	var o: Vector2 = c
	if a.size.x <= vis.x:
		o.x = a.position.x + a.size.x * 0.5
	else:
		o.x = clampf(c.x, a.position.x + vis.x * 0.5, a.end.x - vis.x * 0.5)
	if a.size.y <= vis.y:
		o.y = a.position.y + a.size.y * 0.5
	else:
		o.y = clampf(c.y, a.position.y + vis.y * 0.5, a.end.y - vis.y * 0.5)
	return o

func _frame_world() -> void:
	if not stage or not world:
		return
	world.position = Vector2.ZERO
	if not cam:
		return
	if _menu_active():
		# the fight world is a child of this node, so it draws over the menu;
		# hide it while a menu is up
		if world:
			world.visible = false
		_menu_fit()
		return
	if world:
		world.visible = true
	cam.rotation = 0.0 if UPRIGHT_PORTRAIT_FIGHT else (PI * 0.5 if portrait else 0.0)
	var a: Rect2 = stage.arena()
	var base: Vector2 = _base_view()
	var fit: float = base.y / a.size.y
	var fighting: bool = state == FIGHT or state == ROUND_END or state == MATCH_END
	var c: Vector2 = a.position + a.size * 0.5
	var z: float = fit
	if fighting:
		if mode == 1 and player and enemy:
			var pa: Vector2 = player.global_position
			var ea: Vector2 = enemy.global_position
			c = (pa + ea) * 0.5
			var need: Vector2 = Vector2(absf(ea.x - pa.x) + 330.0, absf(ea.y - pa.y) + 250.0)
			z = minf(base.x / need.x, base.y / need.y)
			z = clampf(z, maxf(fit * 0.58, maxf(base.x / a.size.x * 0.6, base.y / a.size.y * 0.58)), maxf(fit * 1.2, 1.2))
		elif player:
			c = player.global_position + Vector2(player.facing * 60.0, -30.0)
			z = maxf(fit, maxf(base.y / 620.0, base.x / a.size.x))
		else:
			z = fit
	else:
		z = fit
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 0.12)
	cam.position = cam.position.lerp(_clamp_cam(c, a, base / z), 0.26)

func _cave_index() -> int:
	# the map marked opening is the one the game starts on; the cave and the rest
	# stay, reachable from the picker
	for i in stage.MAPS.size():
		if stage.MAPS[i].get("opening", false):
			return i
	for i in stage.MAPS.size():
		if str(stage.MAPS[i].get("name", "")).find("CAVE") >= 0:
			return i
	return 0

func _start_random() -> void:
	sel_map = _cave_index()
	map_sel = sel_map
	stage.build(sel_map)
	start_match()

func _spawn() -> void:
	var F := preload("res://scripts/fighter.gd")
	player = F.new()
	player.position = Vector2(320, 428)
	world.add_child(player)
	enemy = F.new()
	enemy.position = Vector2(640, 428)
	enemy.is_ai = true
	add_child(enemy)
	player.opponent = enemy
	enemy.opponent = player
	_apply_look()

func _apply_look() -> void:
	player.accent = COLOURS[sel_col_p[0]]
	player.weapon_kind = sel_w[0]
	player.held_weapon = true
	player.items = eq[0].duplicate()
	enemy.accent = COLOURS[sel_col_p[1]]
	enemy.weapon_kind = sel_w[1]
	enemy.held_weapon = true
	enemy.items = eq[1].duplicate()
	player.body.accent = player.accent
	enemy.body.accent = enemy.accent

func start_match() -> void:
	stage.build(sel_map)
	p_score = 0
	e_score = 0
	round_no = 1
	state = FIGHT
	_reset_round()

func _reset_round() -> void:
	pickups.clear()
	pickup_timer = randf_range(4.0, 7.0)
	player.shield = false
	player.shield_t = 0.0
	player.dmg_mult = 1.0
	player.dmg_t = 0.0
	enemy.shield = false
	enemy.shield_t = 0.0
	enemy.dmg_mult = 1.0
	enemy.dmg_t = 0.0
	_apply_look()
	var ar: Rect2 = stage.arena()
	var gt: float = stage.ground_rect().position.y - 46.0
	var cx: float = ar.position.x + ar.size.x * 0.5
	# opposite ends of the arena, not a step apart: he used to open every round
	# already inside the enemy's reach
	var spread: float = minf(ar.size.x * 0.16, 300.0)
	player.position = Vector2(cx - spread, gt)
	enemy.position = Vector2(cx + spread, gt)
	# inset from the arena so the body cannot be drawn half past the edge:
	# the camera stops at the arena, so a fighter standing on that line was
	# clipped by the viewport
	var inner: Rect2 = Rect2(ar.position.x + 40.0, ar.position.y, ar.size.x - 80.0, ar.size.y)
	player.bounds = inner
	enemy.bounds = inner
	player.ground_y = gt
	enemy.ground_y = gt
	player.velocity = Vector2.ZERO
	enemy.velocity = Vector2.ZERO
	# a short beat where neither can swing, so the round opens readable instead
	# of with a hit landing before the player has moved a thumb
	player.hold_fire = 1.1
	enemy.hold_fire = 1.1
	player.health = 100.0
	enemy.health = 100.0
	player.ko = false
	enemy.ko = false
	player.hurt_t = 0.0
	enemy.hurt_t = 0.0
	player.is_ai = false
	enemy.is_ai = mode == 0
	player.body.reset_state()
	enemy.body.reset_state()
	drop_free = false
	drop_timer = 6.0
	round_timer = 0.0

func _physics_process(delta: float) -> void:
	t += delta
	queue_redraw()
	_update_overlay()
	var idle: bool = state != FIGHT
	_fit_view()
	if portrait and state == FIGHT:
		idle = true
	_frame_world()
	if player and stage:
		var sol: Array = stage.solids()
		player.body.surfaces = sol
		enemy.body.surfaces = sol
	if player:
		player.frozen = idle or hitstop > 0.0
		enemy.frozen = idle or hitstop > 0.0
		var show: bool = state == FIGHT or state == ROUND_END or state == MATCH_END
		player.visible = show
		enemy.visible = show
		var menu: bool = state == CHAR or state == MPCHAR
		player.preview = menu
		enemy.preview = menu
		if menu:
			player.frozen = true
			enemy.frozen = true
			player.visible = true
			if state == CHAR:
				player.scale = Vector2(1.8, 1.8)
				player.position = Vector2(236, 426)
				player.facing = 1
				enemy.visible = false
			else:
				player.scale = Vector2(1.0, 1.0)
				player.position = Vector2(140, 200)
				player.facing = 1
				enemy.visible = true
				enemy.scale = Vector2(1.0, 1.0)
				enemy.position = Vector2(W - 140, 200)
				enemy.facing = -1
		else:
			player.scale = Vector2.ONE
			enemy.scale = Vector2.ONE
	if hitstop > 0.0:
		hitstop -= delta
		if hitstop <= 0.0 and state == FIGHT:
			player.frozen = false
			enemy.frozen = false
	shake = maxf(0.0, shake - delta * 40.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	for f in flashes:
		f["t"] += delta
	flashes = flashes.filter(func(x): return x["t"] < 0.3)

	if state == TITLE or state == CHAR or state == MPCHAR or state == SHOP or state == MAP_PICK or state == MATCH_END:
		return
	if state == ROUND_END:
		round_timer -= delta
		if round_timer <= 0.0:
			if p_score >= 2 or e_score >= 2:
				winner = "YOU WIN" if p_score >= 2 else "YOU LOSE"
				if p_score >= 2:
					wins += 1
					if mode == 0:
						coins += WIN_COINS
					_save()
				state = MATCH_END
			else:
				round_no += 1
				_reset_round()
				state = FIGHT
		return

	_pickups_tick(delta)
	_read_input()
	_props(delta)
	_drop_logic(delta)
	if player.ko or enemy.ko:
		state = ROUND_END
		round_timer = 1.7
		if enemy.ko:
			p_score += 1
		if player.ko:
			e_score += 1
		sfx.play("ko")

func _pressed(key: int) -> bool:
	var bit: int = 1 << (key % 20)
	var now: bool = Input.is_key_pressed(key)
	var was: bool = (_prev_key & bit) != 0
	if now:
		_prev_key |= bit
	else:
		_prev_key &= ~bit
	return now and not was

func _read_input() -> void:
	var dt: float = get_physics_process_delta_time()
	var mx := 0.0
	if Input.is_key_pressed(KEY_A) or (mode == 0 and Input.is_key_pressed(KEY_LEFT)):
		mx -= 1.0
	if Input.is_key_pressed(KEY_D) or (mode == 0 and Input.is_key_pressed(KEY_RIGHT)):
		mx += 1.0
	var jump: bool = Input.is_key_pressed(KEY_W) or (mode == 0 and Input.is_key_pressed(KEY_UP))
	if jump and not _prev_jump:
		player.want_jump = true
		sfx.play("jump")
	_prev_jump = jump
	if Input.is_key_pressed(KEY_S) or (mode == 0 and Input.is_key_pressed(KEY_DOWN)):
		player.want_fastfall = true
		# on the floor the same key is a crouch, so the keyboard can crouch-walk
		if player.is_on_floor():
			player.crouch_amt = 1.0
	var atk := 0
	if Input.is_key_pressed(KEY_J):
		atk = 1
	elif Input.is_key_pressed(KEY_K):
		atk = 2
	if atk != 0 and atk != _prev_atk:
		player.attack_request = atk
		sfx.play("swing" if atk == 1 and player.weapon_kind > 0 else "punch")
	_prev_atk = atk
	if mode == 1:
		var mx2 := 0.0
		if Input.is_key_pressed(KEY_LEFT):
			mx2 -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			mx2 += 1.0
		var jump2: bool = Input.is_key_pressed(KEY_UP)
		if jump2 and not _prev_jump2:
			enemy.want_jump = true
			sfx.play("jump")
		_prev_jump2 = jump2
		if Input.is_key_pressed(KEY_DOWN):
			enemy.want_fastfall = true
		var atk2 := 0
		if Input.is_key_pressed(KEY_N):
			atk2 = 1
		elif Input.is_key_pressed(KEY_M):
			atk2 = 2
		if atk2 != 0 and atk2 != _prev_atk2:
			enemy.attack_request = atk2
			sfx.play("swing" if atk2 == 1 and enemy.weapon_kind > 0 else "punch")
		_prev_atk2 = atk2
		if stick_on[1] and absf(stick_vec[1].x) > 0.02:
			mx2 += stick_vec[1].x
		var up2: bool = stick_on[1] and -stick_vec[1].y > 0.60
		if up2 and not _stick_up[1]:
			enemy.want_jump = true
			sfx.play("jump")
			_stick_up[1] = true
		elif not up2 and (not stick_on[1] or -stick_vec[1].y < 0.28):
			_stick_up[1] = false
		enemy.crouch_amt = 1.0 if (stick_on[1] and stick_vec[1].y > 0.55) else 0.0
		hit_cd[1] = maxf(0.0, hit_cd[1] - dt)
		if btn_hit[1]:
			hit_charge[1] = minf(1.0, hit_charge[1] + dt * 2.4)
		elif _prev_hit[1] and hit_cd[1] <= 0.0:
			enemy.attack_request = 2 if hit_charge[1] >= 0.72 else 1
			enemy.attack_is_super = false
			hit_cd[1] = 0.12
			sfx.play("heavy" if hit_charge[1] >= 0.72 else "swing")
			hit_charge[1] = 0.0
		if btn_super[1] and not _prev_sup[1] and enemy.ai_meter >= METER_MAX:
			enemy.ai_meter = 0.0
			enemy.attack_request = 2
			enemy.attack_is_super = true
			sfx.play("heavy")
		_prev_hit[1] = btn_hit[1]
		_prev_sup[1] = btn_super[1]
		enemy.move_input = clampf(mx2, -1.0, 1.0)
	if stick_on[0] and absf(stick_vec[0].x) > 0.02:
		mx += stick_vec[0].x
	# one push up = one jump: the stick has to come back below 0.28 before it can
	# fire again, so holding up does not machine-gun jumps
	var up1: bool = stick_on[0] and -stick_vec[0].y > 0.60
	if up1 and not _stick_up[0]:
		player.want_jump = true
		sfx.play("jump")
		_stick_up[0] = true
	elif not up1 and (not stick_on[0] or -stick_vec[0].y < 0.28):
		_stick_up[0] = false
	var c1: float = 1.0 if (stick_on[0] and stick_vec[0].y > 0.55) else 0.0
	player.crouch_amt = c1
	hit_cd[0] = maxf(0.0, hit_cd[0] - dt)
	if btn_hit[0]:
		hit_charge[0] = minf(1.0, hit_charge[0] + dt * 2.4)
	elif _prev_hit[0] and hit_cd[0] <= 0.0:
		var heavy: bool = hit_charge[0] >= 0.72
		player.attack_request = 2 if heavy else 1
		player.attack_is_super = false
		hit_cd[0] = 0.12
		sfx.play("heavy" if heavy else "swing")
		hit_charge[0] = 0.0
	if not btn_hit[0] and not _prev_hit[0]:
		hit_charge[0] = 0.0
	if sup_deny > 0.0:
		sup_deny = maxf(0.0, sup_deny - dt)
	if btn_super[0] and not _prev_sup[0]:
		if meter >= METER_MAX:
			meter = 0.0
			player.attack_request = 2
			player.attack_is_super = true
			sfx.play("heavy")
		else:
			sup_deny = 0.28
	_prev_hit[0] = btn_hit[0]
	_prev_sup[0] = btn_super[0]
	player.move_input = clampf(mx, -1.0, 1.0)

func _props(delta: float) -> void:
	for id in pad_hold.keys():
		pad_hold[id]["t"] = float(pad_hold[id]["t"]) - delta
		if float(pad_hold[id]["t"]) <= 0.0:
			var pf = instance_from_id(id)
			if pf and is_instance_valid(pf):
				pf.velocity.y = float(pad_hold[id]["v"])
			pad_hold.erase(id)
	for k in bounce_cd.keys():
		bounce_cd[k] = maxf(0.0, bounce_cd[k] - delta)
	for k in spike_cd.keys():
		spike_cd[k] = maxf(0.0, spike_cd[k] - delta)
	for k in portal_cd.keys():
		portal_cd[k] = maxf(0.0, portal_cd[k] - delta)
	var props: Array = stage.props_now()
	for f in [player, enemy]:
		if f.ko:
			continue
		var feet: float = f.global_position.y
		var id: int = f.get_instance_id()
		for pr in props:
			var r: Rect2 = pr["rect"]
			var k: String = pr["kind"]
			var over_x: bool = f.global_position.x > r.position.x - 18 and f.global_position.x < r.position.x + r.size.x + 18
			var near_top: bool = feet > r.position.y - 26 and feet < r.position.y + 30
			if k == "bounce" and over_x and near_top and f.velocity.y > 40.0 and bounce_cd.get(id, 0.0) <= 0.0:
				bounce_cd[id] = 0.60
				pad_hold[id] = {"t": 0.09, "v": -(880.0 + minf(absf(f.velocity.y) * 0.6, 620.0))}
				f.velocity.y = 0.0
				stage.press_pad(r)
				sfx.play("bounce")
			elif k == "spikes" and over_x and near_top and spike_cd.get(id, 0.0) <= 0.0:
				spike_cd[id] = 0.8
				var dir: int = 1 if f.global_position.x < r.position.x + r.size.x * 0.5 else -1
				f.take_hit(dir, 12.0, f.global_position + Vector2(0, -40), false)
			elif k == "conveyor" and over_x and near_top and f.is_on_floor():
				f.velocity.x += pr["dir"] * 900.0 * delta
			elif k == "drop" and over_x and near_top and f.velocity.y > 30.0 and bounce_cd.get(id, 0.0) <= 0.0:
				bounce_cd[id] = 0.35
				f.velocity.y = 520.0
				f.velocity.x = pr.get("dir", 1.0) * 430.0
				sfx.play("bounce")
			elif k == "lift":
				var in_col: bool = f.global_position.x > r.position.x - 6 and f.global_position.x < r.end.x + 6 \
					and feet > r.position.y - 30 and feet < r.end.y + 10
				if in_col:
					f.velocity.y = minf(f.velocity.y, -250.0)
			elif k == "portal":
				if portal_cd.get(id, 0.0) <= 0.0:
					var hit_box := Rect2(r.position.x - 26, r.position.y - 60, r.size.x + 52, r.size.y + 60)
					if hit_box.has_point(f.global_position + Vector2(0, -36)):
						for pr2 in props:
							if pr2["kind"] == "portal" and pr2["rect"] != r:
								var dest: Rect2 = pr2["rect"]
								f.global_position = Vector2(dest.position.x + dest.size.x * 0.5, dest.end.y + 6)
								f.velocity = Vector2(0, -160)
								portal_cd[id] = 0.9
								sfx.play("bounce")
								break
			elif k == "launch" and over_x and near_top and f.velocity.y >= -10.0 and bounce_cd.get(id, 0.0) <= 0.0:
				bounce_cd[id] = 0.4
				var away: int = 1 if f.global_position.x < r.position.x + r.size.x * 0.5 else -1
				f.velocity.x = away * 980.0
				f.velocity.y = -430.0
				sfx.play("bounce")

func _drop_logic(delta: float) -> void:
	if not drop_free:
		drop_timer -= delta
		if drop_timer <= 0.0:
			drop_free = true
			drop_kind = 1 + randi() % 4
			var ar: Rect2 = stage.arena()
			drop_pos = Vector2(ar.position.x + ar.size.x * 0.22 + randi() % int(ar.size.x * 0.56), ar.position.y + ar.size.y * 0.34)
	else:
		for f in [player, enemy]:
			if not f.ko and f.global_position.distance_to(drop_pos + Vector2(0, -40)) < 62.0:
				f.weapon_kind = drop_kind
				f.held_weapon = true
				drop_free = false
				drop_timer = 9.0
				break

func _pickup_spot() -> Vector2:
	var cands: Array = []
	var m: Dictionary = stage.MAPS[sel_map]
	var gr: Rect2 = stage.ground_rect()
	var gx: float = gr.position.x + 90.0
	while gx < gr.end.x - 90.0:
		cands.append(Vector2(gx, gr.position.y))
		gx += 84.0
	for pl in m["plats"]:
		cands.append(Vector2(pl.position.x + pl.size.x * 0.5, pl.position.y))
	cands.shuffle()
	# prefer spots near the action so a pickup is contested, not a free walk across the map
	var mid: Vector2 = (player.global_position + enemy.global_position) * 0.5
	var near: Array = []
	var far: Array = []
	for c in cands:
		if absf(c.x - mid.x) < 620.0:
			near.append(c)
		else:
			far.append(c)
	cands = near + far
	for c in cands:
		var ok := true
		for pr in stage.props_now():
			var r: Rect2 = pr["rect"]
			if absf(r.position.x + r.size.x * 0.5 - c.x) < 95.0 and absf(r.position.y - c.y) < 46.0:
				ok = false
				break
		for pk in pickups:
			if pk["pos"].distance_to(c) < 140.0:
				ok = false
				break
		if ok:
			return c
	return Vector2.INF

func _pickups_tick(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk["t"] = float(pk["t"]) + delta
		if float(pk["t"]) > PICKUP_LIFE:
			pickups.remove_at(i)
	if state != FIGHT:
		return
	pickup_timer -= delta
	if pickup_timer <= 0.0 and pickups.size() < PICKUP_MAX:
		var spot: Vector2 = _pickup_spot()
		if spot != Vector2.INF:
			pickups.append({"kind": randi() % 3, "pos": spot, "t": 0.0})
		pickup_timer = randf_range(8.0, 12.0)
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var pos: Vector2 = pk["pos"]
		for f in [player, enemy]:
			if f.ko:
				continue
			if absf(f.global_position.x - pos.x) < 26.0 and absf(f.global_position.y - pos.y) < 48.0:
				_grant(f, int(pk["kind"]), pos)
				pickups.remove_at(i)
				break
	# the AI goes for a pickup when one is close and worth the walk
	enemy.pickup_target = Vector2.INF
	var best: float = 560.0
	for pk in pickups:
		var d: float = absf(pk["pos"].x - enemy.global_position.x) + absf(pk["pos"].y - enemy.global_position.y) * 0.6
		var want: bool = true
		if int(pk["kind"]) == PICK_HEALTH and enemy.health > 78.0:
			want = false
		if want and d < best:
			best = d
			enemy.pickup_target = pk["pos"]
	if enemy.pickup_target != Vector2.INF:
		enemy.pickup_target = Vector2(enemy.pickup_target.x, enemy.pickup_target.y)

func _grant(f, kind: int, pos: Vector2) -> void:
	match kind:
		PICK_HEALTH:
			f.health = minf(100.0, f.health + PICK_HEAL_AMOUNT)
		PICK_WEAPON:
			f.dmg_mult = PICK_DMG_MULT
			f.dmg_t = PICK_DMG_TIME
		PICK_SHIELD:
			f.shield = true
			f.shield_t = PICK_SHIELD_TIME
	flashes.append({"pos": pos + Vector2(0, -30), "t": 0.0, "heavy": false})
	sfx.play("bounce")

func on_shield_break(f, at: Vector2) -> void:
	flashes.append({"pos": at, "t": 0.0, "heavy": false})
	shake = maxf(shake, 2.0)
	sfx.play("hit")

func _draw_pickups() -> void:
	for f in [player, enemy]:
		if f == null:
			continue
		var c: Vector2 = _w2s(f.global_position + Vector2(0, -46))
		# the shield bubble: it belongs to whoever holds it, and it pulses so it
		# reads as an effect on him rather than a ring of UI stuck to him. It
		# fades over its last second so it never looks permanent.
		if f.shield:
			var left: float = clampf(f.shield_t / PICK_SHIELD_TIME, 0.0, 1.0)
			var a: float = 0.80 if left > 0.25 else lerpf(0.10, 0.80, left / 0.25)
			var pulse: float = 1.0 + 0.05 * sin(float(Time.get_ticks_msec()) / 110.0)
			draw_circle(c, 46.0 * pulse, Color(0.35, 0.85, 1.0, 0.10 * a))
			draw_arc(c, 46.0 * pulse, 0.0, TAU, 44, Color(0.55, 0.92, 1.0, a), 2.5, true)
			draw_arc(c, 50.0 * pulse, PI * 0.15, PI * 0.85, 24, Color(0.85, 0.97, 1.0, 0.35 * a), 3.0, true)
		if f.dmg_mult > 1.0:
			draw_arc(c, 41.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(f.dmg_t / PICK_DMG_TIME, 0.0, 1.0), 36, Color(1.0, 0.72, 0.2, 0.55), 2.0, true)
	for pk in pickups:
		var pos: Vector2 = pk["pos"]
		var tt: float = float(pk["t"])
		var k: int = int(pk["kind"])
		var col: Color = PICK_COLS[k]
		var a: float = 1.0
		if tt < 0.22:
			a = tt / 0.22
		elif tt > PICKUP_LIFE - 3.0:
			a = 0.35 + 0.65 * (0.5 + 0.5 * sin(tt * 20.0))
		var bob: float = sin(tt * 3.4) * 3.0
		var p: Vector2 = pos + Vector2(0, -27 + bob)
		draw_circle(Vector2(pos.x, pos.y - 2), 17.0, Color(col.r, col.g, col.b, 0.16 * a))
		draw_circle(p, 16.0, Color(0.05, 0.08, 0.12, 0.9 * a))
		draw_circle(p, 13.0, Color(0.96, 0.98, 1.0, a))
		draw_circle(p, 11.0, Color(col.r, col.g, col.b, a))
		if k == PICK_HEALTH:
			draw_rect(Rect2(p + Vector2(-7.0, -2.5), Vector2(14.0, 5.0)), Color(1, 1, 1, a))
			draw_rect(Rect2(p + Vector2(-2.5, -7.0), Vector2(5.0, 14.0)), Color(1, 1, 1, a))
		elif k == PICK_WEAPON:
			draw_line(p + Vector2(-6.0, 7.0), p + Vector2(5.0, -6.0), Color(1, 1, 1, a), 3.2, true)
			draw_line(p + Vector2(-7.5, 1.5), p + Vector2(-1.5, 7.5), Color(1, 1, 1, a), 3.2, true)
			draw_circle(p + Vector2(6.0, -7.0), 1.8, Color(1, 1, 1, a))
		else:
			var sh := PackedVector2Array([p + Vector2(-7.0, -7.5), p + Vector2(7.0, -7.5), p + Vector2(7.0, 1.0), p + Vector2(0.0, 8.0), p + Vector2(-7.0, 1.0), p + Vector2(-7.0, -7.5)])
			draw_colored_polygon(sh, Color(1, 1, 1, a))
			draw_polyline(sh, Color(0.10, 0.24, 0.34, a), 1.4, true)

func on_hit(victim, dmg: float, heavy: bool, at: Vector2) -> void:
	hitstop = (6.0 if heavy else 4.0) / 60.0
	player.frozen = true
	enemy.frozen = true
	shake = 3.0 if heavy else 2.2
	if victim.body.rag:
		victim.stun = maxf(victim.stun, 0.4)
	if victim == enemy:
		meter = minf(METER_MAX, meter + dmg * 1.6)
	elif victim == player:
		meter = minf(METER_MAX, meter + dmg * 1.1)
		enemy.ai_meter = minf(METER_MAX, enemy.ai_meter + dmg * 1.5)
	flashes.append({"pos": at, "t": 0.0, "heavy": heavy})
	sfx.play("heavy" if heavy else "hit")
	if victim == enemy:
		player.velocity.x -= player.facing * 70.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			_menu_key(event.keycode)
	elif event is InputEventScreenTouch:
		touch_mode = true
		var tp: Vector2 = _ui(event.position)
		if event.pressed:
			_press_at(tp, event.index)
		else:
			_release_at(tp, event.index)
	elif event is InputEventScreenDrag:
		_stick_to(_ui(event.position), event.index)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = _ui(event.position)
			if event.pressed:
				_press_at(mp, -1)
			else:
				_release_at(mp, -1)
	elif event is InputEventMouseMotion:
		_stick_to(_ui(event.position), -1)

func _press_at(p: Vector2, idx: int = -1) -> void:
	if state == FIGHT and touch_ui:
		var sp: Vector2 = _screen_p(p)
		for i in ctl_count():
			if sp.distance_to(ctl_hit(i)) < HIT_R + 16.0:
				btn_hit[i] = true
				touch_bind[idx] = [i, "hit"]
				return
			if sp.distance_to(ctl_sup(i)) < SUP_R + 16.0:
				btn_super[i] = true
				touch_bind[idx] = [i, "sup"]
				return
		# the stick may be grabbed anywhere on its side of the screen, but its
		# zone stops short of the buttons: a press on HIT or SUPER is always a
		# button press, never a movement
		var grab: int = -1
		for zi in ctl_count():
			if _stick_zone(zi).has_point(sp) and not stick_on[zi]:
				grab = zi
		if grab >= 0:
			stick_on[grab] = true
			stick_anchor[grab] = sp
			stick_vec[grab] = Vector2.ZERO
			touch_bind[idx] = [grab, "stick"]
			return
	_tap(p)

# one finger going up only ever releases what that finger was holding. It used
# to release everything, so lifting the thumb that had just tapped something
# dropped the stick the other thumb was still holding, which read as "I cannot
# move while jumping".
func _release_at(p: Vector2, idx: int = -1) -> void:
	var b: Array = touch_bind.get(idx, [])
	if b.size() == 2:
		var i: int = b[0]
		if b[1] == "stick":
			stick_on[i] = false
			stick_vec[i] = Vector2.ZERO
		elif b[1] == "hit":
			btn_hit[i] = false
		else:
			btn_super[i] = false
		touch_bind.erase(idx)
	elif idx == -1:
		# the mouse has one pointer, so its release really does end everything
		for i in ctl_count():
			stick_on[i] = false
			stick_vec[i] = Vector2.ZERO
			btn_hit[i] = false
			btn_super[i] = false
		touch_bind.clear()
	touches.erase(idx)

func _stick_to(p: Vector2, idx: int = -1) -> void:
	var b: Array = touch_bind.get(idx, [])
	if b.size() != 2 or b[1] != "stick":
		return
	var i: int = b[0]
	var d: Vector2 = _screen_p(p) - stick_anchor[i]
	var ln: float = d.length()
	var dead: float = 7.0
	if ln <= dead:
		stick_vec[i] = Vector2.ZERO
	else:
		var mag: float = clampf((ln - dead) / (STICK_R - dead), 0.0, 1.0)
		stick_vec[i] = d.normalized() * mag

func _p_key(who: int, k: int) -> String:
	if who == 0:
		match k:
			KEY_A: return "left"
			KEY_D: return "right"
			KEY_W: return "up"
			KEY_S: return "down"
			KEY_J: return "ok"
			KEY_Q: return "tab_l"
			KEY_E: return "tab_r"
	else:
		match k:
			KEY_LEFT: return "left"
			KEY_RIGHT: return "right"
			KEY_UP: return "up"
			KEY_DOWN: return "down"
			KEY_M: return "ok"
			KEY_COMMA: return "tab_l"
			KEY_PERIOD: return "tab_r"
	return ""

func _menu_key(k: int) -> void:
	if state == TITLE:
		if k == KEY_W or k == KEY_UP or k == KEY_A or k == KEY_LEFT:
			title_sel = 0
		elif k == KEY_S or k == KEY_DOWN or k == KEY_D or k == KEY_RIGHT:
			title_sel = 1
		elif k == KEY_ENTER or k == KEY_SPACE or k == KEY_J or k == KEY_K:
			mode = title_sel
			state = CHAR if mode == 0 else MPCHAR
			_apply_look()
		return
	if state == CHAR or state == MPCHAR:
		if k == KEY_ENTER or k == KEY_SPACE:
			_start_random()
			return
		var who := -1
		if state == CHAR:
			who = 0
		elif _p_key(0, k) != "":
			who = 0
		elif _p_key(1, k) != "":
			who = 1
		if who >= 0:
			_act(who, _p_key(who, k))
		return
	if state == SHOP:
		if k == KEY_ENTER or k == KEY_SPACE:
			_start_random()
		elif k == KEY_C or k == KEY_1:
			_open_crate(false)
		elif k == KEY_A or k == KEY_2:
			_open_crate(true)
		elif k == KEY_ESCAPE:
			state = CHAR
		return
	if state == MAP_PICK:
		if k == KEY_LEFT or k == KEY_A:
			map_sel = (map_sel + stage.MAPS.size() - 1) % stage.MAPS.size()
		elif k == KEY_RIGHT or k == KEY_D:
			map_sel = (map_sel + 1) % stage.MAPS.size()
		elif k == KEY_ENTER or k == KEY_SPACE:
			sel_map = map_sel
			start_match()
		elif k == KEY_ESCAPE:
			state = CHAR if mode == 0 else MPCHAR
		return
	if state == MATCH_END:
		if k == KEY_ENTER or k == KEY_SPACE:
			_start_random()

func _act(who: int, a: String) -> void:
	if a == "":
		return
	if a == "tab_l":
		tab[who] = (tab[who] + 2) % 3
		return
	if a == "tab_r":
		tab[who] = (tab[who] + 1) % 3
		return
	if a == "ok":
		_equip(who)
		return
	var t: int = tab[who]
	if t == 0:
		var n: int = WEAPON_NAMES.size()
		if a == "up":
			row[who] = (row[who] + n - 1) % n
		elif a == "down":
			row[who] = (row[who] + 1) % n
	elif t == 1:
		if a == "up":
			row[who] = (row[who] + 2) % 3
			col[who] = mini(col[who], SLOT_ITEMS[row[who]].size() - 1)
		elif a == "down":
			row[who] = (row[who] + 1) % 3
			col[who] = mini(col[who], SLOT_ITEMS[row[who]].size() - 1)
		elif a == "left" or a == "right":
			var n2: int = SLOT_ITEMS[row[who]].size()
			col[who] = (col[who] + (1 if a == "right" else n2 - 1)) % n2
	else:
		if a == "left" or a == "right":
			col[who] = (col[who] + (1 if a == "right" else COLOURS.size() - 1)) % COLOURS.size()
			sel_col_p[who] = col[who]
			_apply_look()

func _equip(who: int) -> void:
	var t: int = tab[who]
	if t == 0:
		if row[who] in owned_w:
			sel_w[who] = row[who]
	elif t == 1:
		if col[who] in owned_items[row[who]]:
			eq[who][row[who]] = col[who]
	else:
		sel_col_p[who] = col[who]
	_apply_look()

var last_tap_t := -10.0
var last_tap_p := Vector2.ZERO

func _tap(p: Vector2) -> void:
	# a phone sends a touch and then an emulated mouse click for the same tap;
	# without this the button underneath fires twice
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - last_tap_t < 0.30 and p.distance_to(last_tap_p) < 48.0:
		return
	last_tap_t = now
	last_tap_p = p
	if state == TITLE and _menu_space().y > H:
		for i in 2:
			if Rect2(40, (566 + i * 134) * _ps(), 460, 104 * _ps()).has_point(p):
				title_sel = i
				mode = i
				state = CHAR if mode == 0 else MPCHAR
				_apply_look()
				return
		return
	if state == CHAR and _menu_space().y > H:
		var b: Array = _blk(PICK_SRC, _pick_dst())
		if _tap_char((p - b[1]) / b[0]):
			return
		return
	if state == TITLE:
		for i in 2:
			if Rect2(W * 0.5 - 170, 288 + i * 78, 340, 62).has_point(p):
				title_sel = i
				mode = i
				state = CHAR if mode == 0 else MPCHAR
				_apply_look()
				return
		return
	if state == CHAR or state == MPCHAR:
		if _tap_char(p):
			return
		return
	if state == SHOP:
		if Rect2(W * 0.5 - 330, 380, 300, 64).has_point(p):
			_open_crate(false)
		elif Rect2(W * 0.5 + 30, 380, 300, 64).has_point(p):
			_open_crate(true)
		elif Rect2(W - 190, 460, 160, 54).has_point(p):
			_start_random()
		elif Rect2(30, 460, 140, 54).has_point(p):
			state = CHAR
		return
	if state == MAP_PICK:
		for i in 3:
			if Rect2(18 + i * 234, 150, 214, 200).has_point(p):
				map_sel = i
				sel_map = i
				return
		if Rect2(W * 0.5 - 130, 400, 260, 62).has_point(p):
			sel_map = map_sel
			start_match()
			return
		if Rect2(30, 460, 140, 54).has_point(p):
			state = CHAR if mode == 0 else MPCHAR
		return
	if state == MATCH_END:
		_start_random()
		return
	if state == FIGHT:
		var b := _button_at(p)
		if b >= 0:
			touches[0] = b

func _button_at(p: Vector2) -> int:
	var btns: Array = _buttons()
	for i in btns.size():
		if p.distance_to(btns[i]) < 52.0:
			return i
	return -1

func _buttons() -> Array:
	return [
		Vector2(90, H - 80), Vector2(190, H - 80), Vector2(150, H - 172),
		Vector2(150, H - 80),
		Vector2(W - 150, H - 92), Vector2(W - 68, H - 146),
	]

func _draw() -> void:
	for f in flashes:
		var k: float = f["t"] / 0.3
		var r: float = 24.0 + k * 66.0
		var a: float = (1.0 - k) * (0.9 if f["heavy"] else 0.65)
		draw_circle(_w2s(f["pos"]), r * 0.6, Color(1.0, 0.82, 0.35, a * 0.55))
		draw_circle(_w2s(f["pos"]), r * 0.34, Color(1.0, 1.0, 0.92, a * 0.9))
		draw_line(_w2s(f["pos"]) - Vector2(r, 0), _w2s(f["pos"]) + Vector2(r, 0), Color(1, 1, 1, a), 5.0, true)

	if drop_free and state == FIGHT:
		draw_circle(_w2s(drop_pos) + Vector2(0, -26), 20.0, Color(0.09, 0.14, 0.19, 0.18))
		draw_line(_w2s(drop_pos) + Vector2(-20, 6), _w2s(drop_pos) + Vector2(20, -6), Color("#2a120d"), 12.0, true)
		draw_line(_w2s(drop_pos) + Vector2(-20, 6), _w2s(drop_pos) + Vector2(20, -6), Color("#c08a52"), 7.0, true)

	if _menu_active():
		_menu_letterbox()
	if state == TITLE:
		if _menu_space().y > H:
			_title_p()
		else:
			_title()
		return
	if state == CHAR:
		if _menu_space().y > H:
			_char_p()
		else:
			_char_screen()
		return
	if state == MPCHAR:
		_mp_screen()
		return
	if state == SHOP:
		_shop()
		return
	if state == MAP_PICK:
		_map_pick()
		return

	if state == FIGHT or state == ROUND_END or state == MATCH_END:
		_draw_pickups()
	# everything from here on is screen furniture: undo the follow camera so the
	# HUD and the touch buttons sit where the thumb is, not where the camera is
	var inv: Transform2D = _hud_xf()
	draw_set_transform_matrix(inv)
	_hud()
	if state == ROUND_END:
		draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.03, 0.30))
		draw_string(font, Vector2(2, 282), "K.O.", HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color(0.05, 0.02, 0.03, 0.55))
		draw_string(font, Vector2(0, 280), "K.O.", HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color("#f7e4c8"))
	elif state == MATCH_END:
		draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.02, 0.03, 0.55))
		draw_string(font, Vector2(2, 252), winner, HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color(0.05, 0.02, 0.03, 0.55))
		draw_string(font, Vector2(0, 250), winner, HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color("#f7e4c8"))
		draw_string(font, Vector2(0, 316), "COINS  " + str(coins), HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color("#f6b96f"))
		draw_string(font, Vector2(0, 352), "PRESS ENTER  /  TAP TO CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, W, 20, Color(0.97, 0.90, 0.78, 0.85))
	if state == FIGHT and touch_ui:
		for i in ctl_count():
			var pc: Color = COLOURS[sel_col_p[i]]
			var sp: Vector2 = stick_anchor[i] if stick_on[i] else ctl_stick(i)
			var sa: float = 1.0 if stick_on[i] else 0.7
			draw_circle(sp, STICK_R + 7.0, Color(0.086, 0.133, 0.169, sa))
			draw_circle(sp, STICK_R, Color(0.957, 0.965, 0.973, sa))
			draw_circle(sp, STICK_R - 7.0, Color(0.886, 0.914, 0.937, sa))
			draw_arc(sp, STICK_R - 12.0, 0, TAU, 48, Color(0.09, 0.14, 0.19, 0.35 * sa), 3.0, true)
			for k in 4:
				var a: float = TAU * float(k) / 4.0
				draw_line(sp + Vector2(cos(a), sin(a)) * (STICK_R - 22.0), sp + Vector2(cos(a), sin(a)) * (STICK_R - 13.0), Color(0.09, 0.14, 0.19, 0.45 * sa), 3.0, true)
			var knob: Vector2 = sp + stick_vec[i] * (STICK_R - 14.0)
			draw_circle(knob, 26.0, Color("#2a120d"))
			draw_circle(knob, 22.0, pc)
			draw_circle(knob, 8.0, Color(1, 1, 1, 0.45))
			var hc: Vector2 = ctl_hit(i)
			var hf: Color = pc.darkened(0.14) if btn_hit[i] else pc
			draw_circle(hc, HIT_R + 7.0, Color("#2a120d"))
			draw_circle(hc, HIT_R, hf)
			draw_circle(hc, HIT_R - 8.0, hf.lightened(0.18))
			draw_string(font, hc + Vector2(-HIT_R, 10), "HIT", HORIZONTAL_ALIGNMENT_CENTER, HIT_R * 2.0, 24, Color("#2a120d"))
			if hit_charge[i] > 0.02:
				draw_arc(hc, HIT_R + 13.0, -PI * 0.5, -PI * 0.5 + TAU * hit_charge[i], 40, Color("#ffd93d"), 7.0, true)
				if hit_charge[i] >= 0.72:
					draw_arc(hc, HIT_R + 20.0, 0, TAU, 40, Color("#ffd93d"), 4.0, true)
			# SUPER needs a full meter. It used to look ready at all times and do
			# nothing when tapped, which read as a broken button: now it is dim
			# until the meter is full, the charge is a bar he can read at arm's
			# length, and a tap while it is not ready flashes the button back.
			var met: float = meter if i == 0 else enemy.ai_meter
			var uc: Vector2 = ctl_sup(i)
			var full: bool = met >= METER_MAX
			var ready: float = clampf(met / METER_MAX, 0.0, 1.0)
			var fill: Color = pc if full else pc.darkened(0.55).lerp(Color("#5a6b78"), 0.35)
			draw_arc(uc, SUP_R + 13.0, 0, TAU, 48, Color("#2a120d"), 11.0, true)
			if full:
				draw_arc(uc, SUP_R + 16.0, 0, TAU, 48, Color(1.0, 0.85, 0.23, 0.55), 5.0, true)
			draw_circle(uc, SUP_R + 7.0, Color("#2a120d"))
			draw_circle(uc, SUP_R, fill)
			draw_circle(uc, SUP_R - 8.0, fill.lightened(0.18) if full else fill.darkened(0.12))
			var lc: Color = Color("#2a120d") if full else Color(0.93, 0.95, 0.97, 0.55)
			draw_string(font, uc + Vector2(-SUP_R, 5), "SUPER", HORIZONTAL_ALIGNMENT_CENTER, SUP_R * 2.0, 12, lc)
			# the charge, as a bar under the button: 84 px wide, 10 tall
			var bw: float = 84.0
			var by: float = uc.y + SUP_R + 18.0
			draw_rect(Rect2(uc.x - bw * 0.5 - 2.0, by - 2.0, bw + 4.0, 14.0), Color(0.086, 0.133, 0.169, 0.85))
			draw_rect(Rect2(uc.x - bw * 0.5, by, bw, 10.0), Color(0.16, 0.21, 0.26, 0.9))
			draw_rect(Rect2(uc.x - bw * 0.5, by, bw * ready, 10.0), Color("#ffd93d") if full else Color("#7fb6d0"))
			if sup_deny > 0.0:
				draw_arc(uc, SUP_R + 13.0, 0, TAU, 48, Color(1.0, 0.36, 0.36, clampf(sup_deny * 3.0, 0.0, 0.85)), 7.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
func _update_overlay() -> void:
	# the fight is a landscape game; on a phone held upright say so plainly
	# instead of showing a sideways arena
	# from the moment it loads: if he opens it upright he is told at once,
	# instead of tapping through two screens and then being stopped
	var show_ov: bool = portrait
	ov_layer.visible = show_ov
	if not show_ov:
		return
	var vs: Vector2 = get_viewport_rect().size
	var mid: float = vs.y * 0.5
	ov_phone.position = Vector2(vs.x * 0.5 - 150.0, mid - 430.0)
	ov_phone.rotation = sin(t * 2.2) * 0.35
	ov_l1.position = Vector2(0.0, mid + 150.0)
	ov_l1.size = Vector2(vs.x, 80.0)
	ov_l2.position = Vector2(0.0, mid + 226.0)
	ov_l2.size = Vector2(vs.x, 56.0)
# jagged rock hanging from the top edge, so a menu reads as a room in the same
# cave as the fight instead of a separate sky
func _cave_ceil(col: Color, y0: float) -> void:
	var x: float = -30.0
	var i: int = 0
	while x < W + 60.0:
		var w: float = 46.0 + float((i * 37) % 62)
		var h: float = 24.0 + float((i * 53) % 74)
		draw_colored_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x + w, y0), Vector2(x + w * 0.5, y0 + h)]), col)
		x += w * 0.72
		i += 1

func _menu_bg() -> void:
	var mm: Dictionary = MENU
	draw_rect(Rect2(0, 0, W, H), mm["sky"][1])
	for i in 18:
		draw_rect(Rect2(0, i * 30, W, 30), mm["sky"][0].lerp(mm["sky"][1], float(i) / 17.0))
	_cave_ceil(mm["ceil"], 0.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 540), Vector2(120, 470), Vector2(260, 506), Vector2(400, 466), Vector2(545, 504), Vector2(690, 468), Vector2(835, 506), Vector2(980, 474), Vector2(980, 540)]), mm["hill"][0])
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 540), Vector2(90, 512), Vector2(235, 528), Vector2(375, 508), Vector2(525, 530), Vector2(665, 510), Vector2(805, 530), Vector2(980, 514), Vector2(980, 540)]), mm["hill"][1])

func _panel(r: Rect2, fill: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0.05, 0.09, 0.14, 0.18))
	draw_rect(r, Color("#2a120d"))
	draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6)), fill)

func _btn(r: Rect2, label: String, on: bool, sz: int) -> void:
	_panel(r, COLOURS[sel_col_p[0]] if on else Color("#f7e4c8"))
	draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + sz * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, sz, Color("#2a120d"))

func _title() -> void:
	var tm: Dictionary = MENU
	var sky_lo: Color = tm["sky"][1]
	var sky_hi: Color = tm["sky"][0]
	draw_rect(Rect2(0, 0, W, H), sky_lo)
	for i in 22:
		draw_rect(Rect2(0, i * 24, W, 24), sky_hi.lerp(sky_lo, float(i) / 21.0))
	_cave_ceil(tm["ceil"], 0.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 500), Vector2(110, 402), Vector2(250, 448), Vector2(395, 396), Vector2(540, 444), Vector2(690, 400), Vector2(830, 448), Vector2(980, 408), Vector2(980, 500)]), tm["hill"][0])
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 500), Vector2(90, 448), Vector2(235, 470), Vector2(375, 444), Vector2(525, 472), Vector2(665, 446), Vector2(805, 472), Vector2(980, 450), Vector2(980, 500)]), tm["hill"][1])
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 500), Vector2(80, 474), Vector2(220, 490), Vector2(360, 470), Vector2(510, 492), Vector2(650, 472), Vector2(800, 492), Vector2(980, 476), Vector2(980, 500)]), tm["hill"][2])
	var gs := Rect2(-10, 500, W + 20, 60)
	draw_rect(Rect2(gs.position + Vector2(0, 10), gs.size), Color(0.05, 0.09, 0.14, 0.16))
	draw_rect(Rect2(gs.position - Vector2(4, 4), gs.size + Vector2(8, 8)), Color("#2a120d"))
	draw_rect(gs, tm["slab"])
	draw_rect(Rect2(gs.position + Vector2(0, gs.size.y - 14), Vector2(gs.size.x, 14)), tm["under"])
	draw_rect(Rect2(gs.position, Vector2(gs.size.x, 10)), tm["top"])
	draw_rect(Rect2(gs.position + Vector2(0, 10), Vector2(gs.size.x, 3)), tm["top"].darkened(0.35))
	draw_set_transform(Vector2(W * 0.5 - 40, 168), -0.05, Vector2.ONE)
	draw_string(font, Vector2(-300 + 10, 10), "SLAPSTICK", HORIZONTAL_ALIGNMENT_CENTER, 600, 92, Color("#2a120d"))
	draw_string(font, Vector2(-300, 0), "SLAPSTICK", HORIZONTAL_ALIGNMENT_CENTER, 600, 92, COLOURS[sel_col_p[0]])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_btn(Rect2(W * 0.5 - 170, 276, 340, 64), "SINGLE PLAYER", title_sel == 0, 25)
	_btn(Rect2(W * 0.5 - 170, 356, 340, 64), "TWO PLAYERS", title_sel == 1, 25)
	draw_rect(Rect2(0, 438, W, 34), Color(0.97, 0.90, 0.78, 0.88))
	draw_string(font, Vector2(0, 460), "TAP TO START" if touch_ui else "W / S to choose      ENTER to start", HORIZONTAL_ALIGNMENT_CENTER, W, 18, Color(0.32, 0.17, 0.12, 0.85))
	_icon(Vector2(W - 140, 500), COLOURS[sel_col_p[0]], eq[0], 1.6)

func _char_screen() -> void:
	_menu_bg()
	draw_string(font, Vector2(40, 54), "SINGLE PLAYER", HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color("#f7e4c8"))
	draw_string(font, Vector2(40, 80), "YOUR STICKMAN", HORIZONTAL_ALIGNMENT_LEFT, 400, 15, Color(0.97, 0.90, 0.78, 0.72))
	_char_card()
	_char_picker()

func _char_card() -> void:
	_panel(Rect2(36, 96, 400, 336), Color("#f7e4c8"))
	# preview card: its own little arena so it reads as a look at the fighter,
	# not as a second half of the game
	draw_rect(Rect2(50, 116, 372, 296), Color("#5b2419"))
	draw_rect(Rect2(50, 116, 372, 60), Color("#7a3320"))
	draw_rect(Rect2(50, 330, 372, 82), Color("#6b4033"))
	draw_rect(Rect2(50, 330, 372, 7), Color("#f6b96f"))
	_icon(Vector2(236, 326), COLOURS[sel_col_p[0]], eq[0], 1.35)
	draw_rect(Rect2(50, 116, 372, 296), Color(0.42, 0.22, 0.16, 0.40), false, 3.0)
	draw_string(font, Vector2(56, 136), "PREVIEW", HORIZONTAL_ALIGNMENT_LEFT, 360, 13, Color(0.32, 0.17, 0.12, 0.72))
	draw_string(font, Vector2(36, 452), "THIS IS YOU IN THE FIGHT", HORIZONTAL_ALIGNMENT_CENTER, 400, 15, Color(0.97, 0.90, 0.78, 0.80))

func _char_picker() -> void:
	# a hard divider between the preview and the picker, so the split is obviously on purpose
	draw_rect(Rect2(439, 96, 6, 408), Color(0.42, 0.22, 0.16, 0.26))
	draw_rect(Rect2(443, 96, 2, 408), Color(0.42, 0.22, 0.16, 0.40))
	for i in 3:
		_btn(Rect2(452 + i * 158, 96, 150, 44), ["WEAPONS", "OUTFITS", "COLOUR"][i], tab[0] == i, 16)
	if tab[0] == 0:
		_list_weapons(Rect2(452, 152, 466, 288), 0)
	elif tab[0] == 1:
		_list_outfits(Rect2(452, 152, 466, 288), 0)
	else:
		_list_colours(Rect2(452, 152, 466, 288), 0)
	_btn(Rect2(452, 452, 210, 52), "SHOP  " + str(coins) + "c", false, 17)
	_btn(Rect2(700, 452, 218, 52), "NEXT: FIGHT", true, 17)
	if _menu_space().y <= H:
		draw_rect(Rect2(0, 510, W, 30), Color(0.97, 0.90, 0.78, 0.90))
		draw_string(font, Vector2(0, 526), "TAP A COLOUR TO PICK" if touch_ui else "Q / E  switch menu        W A S D  move        J  pick", HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(0.32, 0.17, 0.12, 0.78))

const PW := 540.0
const PH := 960.0
const CARD_SRC := Rect2(36, 96, 400, 370)
const PICK_SRC := Rect2(435, 90, 490, 450)

func _card_dst() -> Rect2:
	return Rect2(20, 106 * _ps(), 500, 424 * _ps())

func _pick_dst() -> Rect2:
	return Rect2(20, 542 * _ps(), 500, 402 * _ps())

# maps a block of the 960x540 layout into a rectangle of the portrait space
func _blk(src: Rect2, dst: Rect2) -> Array:
	var s: float = minf(dst.size.x / src.size.x, dst.size.y / src.size.y)
	var off: Vector2 = dst.position + (dst.size - src.size * s) * 0.5 - src.position * s
	return [s, off]

func _menu_bg_p() -> void:
	var mm: Dictionary = MENU
	var h: float = _menu_space().y
	draw_rect(Rect2(0, 0, PW, h), mm["sky"][1])
	for i in 24:
		draw_rect(Rect2(0, i * h / 24.0, PW, h / 24.0 + 1.0), mm["sky"][0].lerp(mm["sky"][1], float(i) / 23.0))
	_cave_ceil(mm["ceil"], 0.0)

func _title_p() -> void:
	_menu_bg_p()
	var col: Color = COLOURS[sel_col_p[0]]
	var ps: float = _ps()
	draw_set_transform(Vector2(PW * 0.5, 232 * ps), -0.05, Vector2.ONE)
	draw_string(font, Vector2(-250 + 8, 12), "SLAPSTICK", HORIZONTAL_ALIGNMENT_CENTER, 500, 76, Color("#2a120d"))
	draw_string(font, Vector2(-250, 0), "SLAPSTICK", HORIZONTAL_ALIGNMENT_CENTER, 500, 76, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_icon(Vector2(PW * 0.5, 520 * ps), col, eq[0], 1.55)
	_btn(Rect2(40, 566 * ps, 460, 104 * ps), "SINGLE PLAYER", title_sel == 0, 34)
	_btn(Rect2(40, 700 * ps, 460, 104 * ps), "TWO PLAYERS", title_sel == 1, 34)

func _char_p() -> void:
	_menu_bg_p()
	draw_string(font, Vector2(24, 62), "SINGLE PLAYER", HORIZONTAL_ALIGNMENT_LEFT, 480, 34, Color("#f7e4c8"))
	draw_string(font, Vector2(24, 96), "YOUR STICKMAN", HORIZONTAL_ALIGNMENT_LEFT, 480, 19, Color(0.97, 0.90, 0.78, 0.72))
	var a: Array = _blk(CARD_SRC, _card_dst())
	draw_set_transform(a[1], 0.0, Vector2(a[0], a[0]))
	_char_card()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var b: Array = _blk(PICK_SRC, _pick_dst())
	draw_set_transform(b[1], 0.0, Vector2(b[0], b[0]))
	_char_picker()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _mp_screen() -> void:
	_menu_bg()
	draw_string(font, Vector2(0, 40), "TWO PLAYERS", HORIZONTAL_ALIGNMENT_CENTER, W, 24, Color("#f7e4c8"))
	for who in 2:
		var ox: float = 20.0 + who * 470.0
		_panel(Rect2(ox, 56, 450, 402), Color("#f7e4c8"))
		draw_string(font, Vector2(ox, 80), "PLAYER " + str(who + 1), HORIZONTAL_ALIGNMENT_CENTER, 450, 17, Color("#2a120d"))
		for i in 3:
			_btn(Rect2(ox + 8 + i * 146, 214, 140, 34), ["WEAPONS", "OUTFITS", "COLOUR"][i], tab[who] == i, 13)
		if tab[who] == 0:
			_list_weapons(Rect2(ox + 8, 256, 434, 192), who)
		elif tab[who] == 1:
			_list_outfits(Rect2(ox + 8, 256, 434, 192), who)
		else:
			_list_colours(Rect2(ox + 8, 256, 434, 192), who)
	draw_rect(Rect2(0, 462, W, 78), Color(0.97, 0.90, 0.78, 0.90))
	draw_string(font, Vector2(0, 478), "P1   W A S D move    Q / E menu    J pick    fight: J punch, K heavy", HORIZONTAL_ALIGNMENT_CENTER, W, 15, Color("#2a120d"))
	draw_string(font, Vector2(0, 500), "P2   arrows move    , / . menu    M pick    fight: N punch, M heavy", HORIZONTAL_ALIGNMENT_CENTER, W, 15, Color("#2a120d"))
	draw_string(font, Vector2(0, 524), "ENTER starts once both are set", HORIZONTAL_ALIGNMENT_CENTER, W, 15, Color(0.32, 0.17, 0.12, 0.78))

func _list_weapons(r: Rect2, who: int) -> void:
	_panel(r, Color("#f7e4c8"))
	var k: float = clampf(r.size.y / 288.0, 0.62, 1.0)
	var rh: float = 54.0 * k
	var ch: float = 46.0 * k
	var big: bool = k > 0.8
	for i in WEAPON_NAMES.size():
		var rr := Rect2(r.position.x + 10, r.position.y + 8 + i * rh, r.size.x - 20, ch)
		var owned: bool = i in owned_w
		var on: bool = row[who] == i
		if on:
			draw_rect(Rect2(rr.position - Vector2(3, 3), rr.size + Vector2(6, 6)), Color("#2a120d"))
		draw_rect(rr, Color("#fff3e0") if owned else Color("#6b4033"))
		if sel_w[who] == i:
			draw_rect(rr, COLOURS[sel_col_p[who]], false, 4.0)
		var tx: float = rr.position.x + 18
		if big:
			_weapon_icon(rr.position + Vector2(44, rr.size.y * 0.5), i)
			tx = rr.position.x + 88
		draw_string(font, Vector2(tx, rr.position.y + rr.size.y * 0.5 + 7 * k), WEAPON_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, 180, int(19 * maxf(k, 0.8)), Color("#2a120d") if owned else Color("#f7e4c8"))
		var note: String = "EQUIPPED" if sel_w[who] == i else ("OWNED" if owned else "IN THE CRATE")
		draw_string(font, Vector2(rr.position.x + rr.size.x - 180, rr.position.y + rr.size.y * 0.5 + 5 * k), note, HORIZONTAL_ALIGNMENT_RIGHT, 168, int(13 * maxf(k, 0.85)), Color("#2a120d") if owned else Color("#f7e4c8"))

func _list_outfits(r: Rect2, who: int) -> void:
	_panel(r, Color("#f7e4c8"))
	var k: float = clampf(r.size.y / 288.0, 0.62, 1.0)
	var rh: float = 94.0 * k
	var ch: float = 54.0 * k
	var cw: float = 82.0 * k
	var step: float = 88.0 * k
	for s in SLOT_NAMES.size():
		var ry: float = r.position.y + 8 + s * rh
		if row[who] == s:
			draw_rect(Rect2(r.position.x + 8, ry - 2, r.size.x - 16, rh - 4), Color(0.09, 0.14, 0.19, 0.09))
		draw_string(font, Vector2(r.position.x + 18, ry + 18 * k), SLOT_NAMES[s], HORIZONTAL_ALIGNMENT_LEFT, 120, int(14 * maxf(k, 0.85)), Color(0.32, 0.17, 0.12, 0.85))
		for j2 in SLOT_ITEMS[s].size():
			var cr := Rect2(r.position.x + 16 + j2 * step, ry + 24 * k, cw, ch)
			var owned: bool = j2 in owned_items[s]
			var equipped: bool = eq[who][s] == j2
			draw_rect(cr, Color("#ffffff") if owned else Color("#6b4033"))
			if equipped:
				draw_rect(Rect2(cr.position - Vector2(4, 4), cr.size + Vector2(8, 8)), Color("#2a120d"), false, 3.0)
			if row[who] == s and col[who] == j2:
				draw_rect(Rect2(cr.position - Vector2(7, 7), cr.size + Vector2(14, 14)), COLOURS[sel_col_p[who]], false, 3.0)
			draw_string(font, Vector2(cr.position.x, cr.position.y + ch * 0.5 + 4), SLOT_ITEMS[s][j2], HORIZONTAL_ALIGNMENT_CENTER, cw, int(11 * maxf(k, 0.9)), Color("#2a120d") if owned else Color("#f7e4c8"))

func _list_colours(r: Rect2, who: int) -> void:
	_panel(r, Color("#f7e4c8"))
	var k: float = clampf(r.size.y / 288.0, 0.62, 1.0)
	for i in COLOURS.size():
		var cxp: float = r.position.x + 66 * k + float(i % 4) * 110 * k
		var cyp: float = r.position.y + 62 * k + float(i / 4) * 116 * k
		var cpt := Vector2(cxp, cyp)
		draw_circle(cpt, 32.0 * k, Color("#2a120d"))
		draw_circle(cpt, 27.0 * k, COLOURS[i])
		if sel_col_p[who] == i:
			draw_arc(cpt, 38.0 * k, 0, TAU, 32, Color("#2a120d"), 4.0, true)

func _map_pick() -> void:
	_menu_bg()
	draw_string(font, Vector2(0, 60), "PICK A MAP", HORIZONTAL_ALIGNMENT_CENTER, W, 26, Color("#2a120d"))
	for i in stage.MAPS.size():
		var rr := Rect2(30 + i * 232, 150, 208, 186)
		_panel(rr, Color("#f7e4c8"))
		if map_sel == i:
			draw_rect(Rect2(rr.position - Vector2(7, 7), rr.size + Vector2(14, 14)), COLOURS[sel_col_p[0]], false, 5.0)
		var mm: Dictionary = stage.MAPS[i]
		draw_rect(Rect2(rr.position.x + 14, rr.position.y + 66, 186, 54), Color("#2a120d"))
		draw_rect(Rect2(rr.position.x + 17, rr.position.y + 69, 180, 48), mm["slab"])
		draw_rect(Rect2(rr.position.x + 17, rr.position.y + 69, 180, 9), mm["top"])
		draw_rect(Rect2(rr.position.x + 17, rr.position.y + 98, 180, 19), mm["hill"][1])
		draw_string(font, Vector2(rr.position.x, rr.position.y + 42), mm["name"], HORIZONTAL_ALIGNMENT_CENTER, 214, 15, Color("#2a120d"))
		draw_string(font, Vector2(rr.position.x + 6, rr.position.y + 152), mm["tag"], HORIZONTAL_ALIGNMENT_CENTER, 202, 11, Color(0.32, 0.17, 0.12, 0.80))
	draw_rect(Rect2(0, 484, W, 56), Color(1, 1, 1, 0.6))
	_btn(Rect2(W * 0.5 - 130, 396, 260, 60), "FIGHT", true, 24)
	draw_string(font, Vector2(0, 500), "TAP A MAP TO FIGHT" if touch_ui else "A / D  choose map      ENTER  fight      ESC  back", HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color(0.32, 0.17, 0.12, 0.78))

func _shop() -> void:
	_menu_bg()
	draw_string(font, Vector2(40, 56), "THE CRATE", HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color("#2a120d"))
	draw_string(font, Vector2(W - 320, 56), "COINS  " + str(coins), HORIZONTAL_ALIGNMENT_RIGHT, 280, 24, Color("#2a120d"))
	var cp := Vector2(250, 300)
	draw_rect(Rect2(cp + Vector2(10, 130), Vector2(220, 22)), Color(0.05, 0.09, 0.14, 0.18))
	draw_rect(Rect2(cp - Vector2(110, 60), Vector2(220, 190)), Color("#2a120d"))
	draw_rect(Rect2(cp - Vector2(104, 54), Vector2(208, 178)), Color("#c08a52"))
	draw_rect(Rect2(cp - Vector2(104, 54), Vector2(208, 16)), Color("#e0a86a"))
	draw_rect(Rect2(cp - Vector2(104, 20), Vector2(208, 10)), Color("#8a5a2a"))
	draw_rect(Rect2(cp - Vector2(14, 54), Vector2(28, 178)), Color("#8a5a2a"))
	draw_rect(Rect2(cp - Vector2(88, -18), Vector2(176, 8)), Color("#8a5a2a"))
	draw_rect(Rect2(cp + Vector2(70, 40), Vector2(30, 24)), Color("#ffd93d"))
	draw_rect(Rect2(cp + Vector2(76, 46), Vector2(18, 12)), Color("#2a120d"))
	_btn(Rect2(470, 210, 430, 64), "OPEN CRATE   " + str(CRATE_COST) + " COINS", true, 19)
	_btn(Rect2(470, 290, 430, 64), "WATCH AD  (placeholder)", false, 19)
	draw_string(font, Vector2(470, 388), "No ad network is connected yet. The button calls the rewarded-ad", HORIZONTAL_ALIGNMENT_LEFT, 460, 13, Color("#2a120d"))
	draw_string(font, Vector2(470, 406), "hook; for now it grants the crate so the flow is complete.", HORIZONTAL_ALIGNMENT_LEFT, 460, 13, Color("#2a120d"))
	if crate_msg != "":
		draw_string(font, Vector2(470, 446), crate_msg, HORIZONTAL_ALIGNMENT_LEFT, 460, 15, Color("#2a120d"))
	_btn(Rect2(W - 190, 470, 160, 50), "NEXT: FIGHT", true, 16)
	draw_string(font, Vector2(40, 500), "C  open crate      A  watch ad      ENTER  next", HORIZONTAL_ALIGNMENT_LEFT, 430, 14, Color(0.32, 0.17, 0.12, 0.80))

func _open_crate(via_ad: bool) -> void:
	if via_ad:
		_show_rewarded_ad()
		return
	if coins < CRATE_COST:
		crate_msg = "Not enough coins. Win a fight to earn " + str(WIN_COINS) + "."
		return
	coins -= CRATE_COST
	_grant_crate()

func _show_rewarded_ad() -> void:
	var granted := true
	if granted:
		crate_msg = "Ad slot is a placeholder: free crate for now."
		_grant_crate()

func _grant_crate() -> void:
	var pool: Array = []
	for i in WEAPON_NAMES.size():
		if not (i in owned_w):
			pool.append(["w", i])
	for s in SLOT_NAMES.size():
		for j in SLOT_ITEMS[s].size():
			if not (j in owned_items[s]):
				pool.append(["s", s, j])
	if pool.is_empty():
		crate_msg = "Everything is already unlocked."
		return
	var pick: Array = pool[randi() % pool.size()]
	if pick[0] == "w":
		owned_w.append(pick[1])
		crate_msg = "You got the " + WEAPON_NAMES[pick[1]] + "!"
	else:
		owned_items[pick[1]].append(pick[2])
		crate_msg = "You got " + SLOT_NAMES[pick[1]] + ": " + SLOT_ITEMS[pick[1]][pick[2]] + "!"
	_save()

func _tap_char(p: Vector2) -> bool:
	if state == CHAR:
		for i in 3:
			if Rect2(452 + i * 158, 96, 150, 44).has_point(p):
				tab[0] = i
				return true
		if _tap_list(p, 0):
			return true
		if Rect2(452, 452, 210, 52).has_point(p):
			state = SHOP
			return true
		if Rect2(700, 452, 218, 52).has_point(p):
			_start_random()
			return true
		return false
	for who in 2:
		var ox: float = 20.0 + who * 470.0
		for i in 3:
			if Rect2(ox + 8 + i * 146, 214, 140, 34).has_point(p):
				tab[who] = i
				return true
		if _tap_list(p, who):
			return true
	return false

func _tap_list(p: Vector2, who: int) -> bool:
	var r: Rect2
	if state == CHAR:
		r = Rect2(452, 152, 466, 288)
	else:
		var ox: float = 20.0 + who * 470.0
		r = Rect2(ox + 8, 256, 434, 192)
	if not r.has_point(p):
		return false
	var k: float = clampf(r.size.y / 288.0, 0.62, 1.0)
	if tab[who] == 0:
		for i in WEAPON_NAMES.size():
			if Rect2(r.position.x + 10, r.position.y + 8 + i * 54.0 * k, r.size.x - 20, 46.0 * k).has_point(p):
				row[who] = i
				_equip(who)
				return true
	elif tab[who] == 1:
		for s in SLOT_NAMES.size():
			for j2 in SLOT_ITEMS[s].size():
				var cr := Rect2(r.position.x + 16 + j2 * 88.0 * k, r.position.y + 8 + s * 94.0 * k + 24.0 * k, 82.0 * k, 54.0 * k)
				if cr.has_point(p):
					row[who] = s
					col[who] = j2
					_equip(who)
					return true
	else:
		for i in COLOURS.size():
			var cpt := Vector2(r.position.x + 66 * k + float(i % 4) * 110 * k, r.position.y + 62 * k + float(i / 4) * 116 * k)
			if p.distance_to(cpt) < 36.0 * k:
				col[who] = i
				sel_col_p[who] = i
				_apply_look()
				return true
	return false

func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("p", "coins", coins)
	c.set_value("p", "wins", wins)
	c.set_value("p", "owned_w", owned_w)
	c.set_value("p", "owned_items", owned_items)
	c.set_value("p", "eq", eq)
	c.set_value("p", "cols", sel_col_p)
	c.set_value("p", "weapons", sel_w)
	c.save(SAVE_PATH)

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK:
		return
	coins = int(c.get_value("p", "coins", 0))
	wins = int(c.get_value("p", "wins", 0))
	owned_w = c.get_value("p", "owned_w", owned_w)
	owned_items = c.get_value("p", "owned_items", owned_items)
	eq = c.get_value("p", "eq", eq)
	sel_col_p = c.get_value("p", "cols", sel_col_p)
	sel_w = c.get_value("p", "weapons", sel_w)

func _icon(p: Vector2, col: Color, items: Array, s: float) -> void:
	# drawn with the fighter's own numbers (head 13, torso 34, arm 24+24,
	# leg 30+30, limb 7, outline 3.4) so the preview matches the fight
	var k: float = s
	var ink := Color("#2a120d")
	var pelvis := p + Vector2(0, -62) * k
	var neck := pelvis + Vector2(0, -34) * k
	var head := neck + Vector2(0, -15) * k
	var knee_l := p + Vector2(-18, -29) * k
	var knee_r := p + Vector2(17, -29) * k
	var foot_l := p + Vector2(-21, 0) * k
	var foot_r := p + Vector2(20, 0) * k
	var el_l := neck + Vector2(-16, 18) * k
	var el_r := neck + Vector2(16, 17) * k
	var hand_l := el_l + Vector2(-3, 23) * k
	var hand_r := el_r + Vector2(4, 22) * k
	var limb: float = 7.0 * k
	var out: float = limb + 3.4 * k
	var segs: Array = [
		[pelvis + Vector2(-7, 0) * k, knee_l], [knee_l, foot_l],
		[pelvis + Vector2(7, 0) * k, knee_r], [knee_r, foot_r],
		[pelvis, neck],
		[neck, el_l], [el_l, hand_l],
		[neck, el_r], [el_r, hand_r],
	]
	for sg in segs:
		draw_line(sg[0], sg[1], ink, out, true)
	for sg in segs:
		draw_line(sg[0], sg[1], col, limb, true)
	# foot caps, so the figure reads as standing on the floor rather than cut off
	for ft in [foot_l, foot_r]:
		draw_circle(ft, 4.6 * k + 2.0, ink)
	for ft in [foot_l, foot_r]:
		draw_circle(ft, 4.6 * k, col)
	draw_circle(head, 13.0 * 0.88 * k + 3.4 * 0.5 * k, ink)
	draw_circle(head, 13.0 * 0.88 * k, col)
	var hd: int = items[0]
	if hd == 1:
		draw_rect(Rect2(head + Vector2(-14, -24) * k, Vector2(28, 8) * k), ink)
		draw_rect(Rect2(head + Vector2(-23, -18) * k, Vector2(46, 5) * k), ink)
	elif hd == 2:
		draw_rect(Rect2(head + Vector2(-13, -5) * k, Vector2(26, 8) * k), ink)
		draw_line(head + Vector2(-13, -1) * k, head + Vector2(-24, 12) * k, ink, 5.0 * k, true)
	elif hd == 3:
		draw_colored_polygon(PackedVector2Array([head + Vector2(-11, -7) * k, head + Vector2(-17, -25) * k, head + Vector2(-2, -12) * k]), ink)
		draw_colored_polygon(PackedVector2Array([head + Vector2(11, -7) * k, head + Vector2(17, -25) * k, head + Vector2(2, -12) * k]), ink)
	elif hd == 4:
		draw_rect(Rect2(head + Vector2(-13, -22) * k, Vector2(26, 6) * k), ink)
		for c in 3:
			draw_colored_polygon(PackedVector2Array([head + Vector2(-13 + c * 9, -22) * k, head + Vector2(-9 + c * 9, -31) * k, head + Vector2(-5 + c * 9, -22) * k]), Color("#ffd93d"))
	if items[1] == 1:
		draw_circle(hand_r, 7.0 * k, ink)
		draw_circle(hand_l, 7.0 * k, ink)
	elif items[1] == 2:
		draw_rect(Rect2(hand_r + Vector2(-6, -6) * k, Vector2(12, 12) * k), ink)
		draw_rect(Rect2(hand_l + Vector2(-6, -6) * k, Vector2(12, 12) * k), ink)
	if items[2] == 1:
		var cape := PackedVector2Array([neck + Vector2(6, -2) * k, neck + Vector2(-4, 4) * k, neck + Vector2(-24, 30) * k, neck + Vector2(-8, 26) * k])
		draw_colored_polygon(cape, ink)
		var cape2 := PackedVector2Array([neck + Vector2(3, 0) * k, neck + Vector2(-3, 4) * k, neck + Vector2(-19, 25) * k, neck + Vector2(-9, 22) * k])
		draw_colored_polygon(cape2, Color("#ff5d5d"))
	elif items[2] == 2:
		draw_rect(Rect2(neck + Vector2(-13, -3) * k, Vector2(26, 9) * k), ink)
		draw_line(neck + Vector2(-11, 6) * k, neck + Vector2(-22, 22) * k, ink, 6.0 * k, true)
	elif items[2] == 3:
		draw_circle(head + Vector2(-13, 2) * k, 4.0 * k, Color("#ffd93d"))
		draw_circle(head + Vector2(13, 2) * k, 4.0 * k, Color("#ffd93d"))

func _weapon_icon(p: Vector2, kind: int) -> void:
	if kind == 0:
		draw_circle(p, 13.0, Color("#2a120d"))
		draw_circle(p, 9.0, Color("#ffd9a0"))
	elif kind == 1:
		draw_line(p + Vector2(-26, 12), p + Vector2(24, -12), Color("#2a120d"), 14.0, true)
		draw_line(p + Vector2(-26, 12), p + Vector2(24, -12), Color("#c08a52"), 9.0, true)
	elif kind == 2:
		draw_line(p + Vector2(-26, 14), p + Vector2(-6, 4), Color("#2a120d"), 10.0, true)
		draw_line(p + Vector2(-26, 14), p + Vector2(-6, 4), Color("#8a6a4a"), 6.0, true)
		var blade := PackedVector2Array([p + Vector2(-6, 4), p + Vector2(28, -14), p + Vector2(-2, -2)])
		draw_colored_polygon(blade, Color("#2a120d"))
		var blade2 := PackedVector2Array([p + Vector2(-3, 2), p + Vector2(23, -11), p + Vector2(-1, -2)])
		draw_colored_polygon(blade2, Color("#dfe9f2"))
	elif kind == 3:
		draw_line(p + Vector2(-28, 16), p + Vector2(10, -2), Color("#2a120d"), 11.0, true)
		draw_line(p + Vector2(-28, 16), p + Vector2(10, -2), Color("#8a6a4a"), 7.0, true)
		draw_rect(Rect2(p + Vector2(4, -18), Vector2(26, 26)), Color("#2a120d"))
		draw_rect(Rect2(p + Vector2(8, -14), Vector2(18, 18)), Color("#9aa7b3"))
	elif kind == 4:
		draw_line(p + Vector2(-30, 16), p + Vector2(20, -10), Color("#2a120d"), 9.0, true)
		draw_line(p + Vector2(-30, 16), p + Vector2(20, -10), Color("#8a6a4a"), 5.0, true)
		var head := PackedVector2Array([p + Vector2(30, -15), p + Vector2(16, -16), p + Vector2(20, -2)])
		draw_colored_polygon(head, Color("#2a120d"))

func _hud() -> void:
	for i in 2:
		var c1: Color = player.accent if p_score > i else Color(0.09, 0.14, 0.19, 0.18)
		var c2: Color = enemy.accent if e_score > i else Color(0.09, 0.14, 0.19, 0.18)
		draw_circle(Vector2(64 + i * 22, 70), 6.0, c1)
		draw_circle(Vector2(W - 64 - i * 22, 70), 6.0, c2)
	# the round label was near-black on near-black and read as a ghost of the
	# round-end text; a solid chip makes it obviously furniture
	var lbl: String = "ROUND " + str(round_no)
	var lw: float = 96.0
	draw_rect(Rect2(W * 0.5 - lw * 0.5, 56.0, lw, 30.0), Color(0.086, 0.133, 0.169, 0.88))
	draw_string(font, Vector2(W * 0.5 - lw * 0.5, 78.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, lw, 17, Color("#eef3f7"))

func _bar(r: Rect2, hp: float, col: Color, flip: bool) -> void:
	draw_rect(Rect2(r.position - Vector2(5, 5), r.size + Vector2(10, 10)), Color("#2a120d"))
	draw_rect(Rect2(r.position - Vector2(2, 2), r.size + Vector2(4, 4)), Color("#ffffff"))
	draw_rect(r, Color("#223038"))
	var w: float = r.size.x * clampf(hp / 100.0, 0.0, 1.0)
	if flip:
		draw_rect(Rect2(r.position.x + r.size.x - w, r.position.y, w, r.size.y), col)
	else:
		draw_rect(Rect2(r.position.x, r.position.y, w, r.size.y), col)
	var mx: float = r.position.x + r.size.x + 18.0 if flip else r.position.x - 18.0
	draw_circle(Vector2(mx, r.position.y + r.size.y * 0.5), 11.0, Color("#2a120d"))
	draw_circle(Vector2(mx, r.position.y + r.size.y * 0.5), 8.0, col)


