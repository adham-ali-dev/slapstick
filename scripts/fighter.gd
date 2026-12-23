extends CharacterBody2D

const SPEED := 330.0
const ACCEL := 3400.0
const AIR_ACCEL := 1250.0
const FRICTION := 4600.0
const TURN := 1.9
const GRAVITY := 2600.0
const JUMP_V := -1120.0
const FASTFALL_V := 1500.0
const STAND_H := 178.0
const W_CFG := [
	{"cd": 0.34, "wind": 0.10, "lo": 0.10, "hi": 0.21, "reach": 176.4, "dmg": 9.0, "tot": 0.40,
		"s_wind": 0.14, "s_lo": 0.14, "s_hi": 0.30, "s_reach": 221.2, "s_dmg": 21.0, "s_tot": 0.54, "s_cd": 0.55},
	{"cd": 0.46, "wind": 0.15, "lo": 0.15, "hi": 0.29, "reach": 187.6, "dmg": 11.0, "tot": 0.52,
		"s_wind": 0.20, "s_lo": 0.20, "s_hi": 0.40, "s_reach": 235.2, "s_dmg": 23.0, "s_tot": 0.64, "s_cd": 0.70},
	{"cd": 0.62, "wind": 0.24, "lo": 0.24, "hi": 0.36, "reach": 170.8, "dmg": 18.0, "tot": 0.70,
		"s_wind": 0.30, "s_lo": 0.30, "s_hi": 0.48, "s_reach": 210.0, "s_dmg": 26.0, "s_tot": 0.84, "s_cd": 0.90},
	{"cd": 0.40, "wind": 0.11, "lo": 0.11, "hi": 0.24, "reach": 218.4, "dmg": 10.0, "tot": 0.46,
		"s_wind": 0.16, "s_lo": 0.16, "s_hi": 0.32, "s_reach": 274.4, "s_dmg": 22.0, "s_tot": 0.58, "s_cd": 0.70},
	{"cd": 0.50, "wind": 0.16, "lo": 0.16, "hi": 0.42, "reach": 196.0, "dmg": 12.0, "tot": 0.58,
		"s_wind": 0.22, "s_lo": 0.18, "s_hi": 0.48, "s_reach": 240.8, "s_dmg": 24.0, "s_tot": 0.72, "s_cd": 0.80},
]

const TORSO := 34.0
const NECK := 6.0
const HEADR := 15.0
const THIGH := 30.0
const SHIN := 28.0
const UARM := 26.0
const FARM := 26.0

var bounds := Rect2(0, 0, 960, 540)
var ground_y := 428.0

const IDLE := {"pelvis": 58.0, "chest": 0.05, "head": 0.02, "tl": 0.10, "kl": 0.24, "tr": 0.16, "kr": 0.20, "ul": -0.15, "el": 0.35, "ur": 0.12, "er": 0.30}
const JUMPP := {"pelvis": 56.0, "chest": 0.10, "head": 0.04, "tl": 0.55, "kl": 1.05, "tr": -0.25, "kr": 0.55, "ul": 0.90, "el": 0.55, "ur": 0.70, "er": 0.60}
const FALLP := {"pelvis": 58.0, "chest": -0.08, "head": -0.05, "tl": 0.34, "kl": 0.55, "tr": -0.26, "kr": 0.32, "ul": 1.15, "el": 0.40, "ur": 0.95, "er": 0.50}
const LANDP := {"pelvis": 44.0, "chest": 0.42, "head": 0.10, "tl": 0.85, "kl": 1.45, "tr": -0.45, "kr": 0.95, "ul": 0.70, "el": 0.65, "ur": 0.50, "er": 0.75}
const HURTP := {"pelvis": 52.0, "chest": -0.32, "head": -0.24, "tl": -0.25, "kl": 0.55, "tr": 0.42, "kr": 0.65, "ul": -1.05, "el": 0.90, "ur": -0.80, "er": 1.10}
const KOP := {"pelvis": 34.0, "chest": -0.30, "head": -0.30, "tl": 1.05, "kl": 1.90, "tr": 0.85, "kr": 1.70, "ul": -1.30, "el": 0.30, "ur": -1.15, "er": 0.40}

@export var accent := Color("#ffb454")
@export var is_ai := false
@export var facing := 1

var move_input := 0.0
var _air_dir := 0.0
var want_jump := false
var crouch_amt := 0.0
var _land_t := 0.0
var _was_floor := true
var want_fastfall := false
var attack_request := 0
# no swing lands while this is up: the beat at the start of a round
var hold_fire := 0.0
# the AI telegraph before it swings, so a hit is never a surprise
var _ai_wind := 0.0
var health := 100.0
var dmg_mult := 1.0
var dmg_t := 0.0
var shield := false
var shield_t := 0.0
var pickup_target := Vector2.INF
var opponent: Node = null
var frozen := false
var held_weapon := false
var weapon_kind := 0
var items := [0, 0, 0]
var preview := false
var stun := 0.0
var flash_t := 0.0
var hurt_t := 0.0
var ko := false
var attack_t := -1.0
var attack_kind := 0
var attack_is_super := false
var super_move := false
var attack_cd := 0.0
var hit_done := false
var _coyote := 0.0
var _jump_buf := 0.0
var _probe: CapsuleShape2D = null
var _squash := 0.0
var _squash_v := 0.0
var _ai_t := 0.0
var _ai_mode := 0
var _ai_hold := 0.0
var ai_meter := 0.0
var contact_cd := 0.0
var flail_off := 0.0

var pose := {}
var body: Node2D
var col: CollisionShape2D
var cap: CapsuleShape2D
var sparks: GPUParticles2D
var pm: ParticleProcessMaterial
var slash: Node2D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	cap = CapsuleShape2D.new()
	cap.radius = 24.0
	cap.height = STAND_H
	col = CollisionShape2D.new()
	col.shape = cap
	col.position = Vector2(0, -STAND_H * 0.5)
	add_child(col)
	pose = IDLE.duplicate()
	body = Node2D.new()
	body.name = "Body"
	body.set_script(preload("res://scripts/body.gd"))
	body.accent = accent
	add_child(body)
	sparks = GPUParticles2D.new()
	sparks.amount = 22
	sparks.lifetime = 0.42
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.emitting = false
	pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(1, -0.35, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = 140.0
	pm.initial_velocity_max = 380.0
	pm.gravity = Vector3(0, 900, 0)
	pm.scale_min = 1.5
	pm.scale_max = 3.5
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.80, 1))
	g.set_color(1, Color(1, 0.45, 0.10, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	sparks.process_material = pm
	add_child(sparks)

# which way the drawn body faces. combat always faces the opponent, but travel
# does not: he used to be drawn facing the enemy while running away from him, so
# pressing back left him stepping the old way and read as a turn that never
# arrived. now the body turns the instant he moves, and snaps back to the
# opponent the moment a swing starts.
func _draw_facing() -> int:
	if body.attack_t >= 0.0 or body.rag or body.flail > 0.02 or body.ko:
		return facing
	# the thumb is the first thing that knows: he turns on the tick the stick
	# moves, not on the tick the speed finally changes sign
	if absf(move_input) > 0.15:
		return 1 if move_input > 0.0 else -1
	if absf(velocity.x) > 30.0:
		return 1 if velocity.x > 0.0 else -1
	return facing

func _sync_body() -> void:
	body.accent = accent
	body.facing = _draw_facing()
	body.flash = flash_t
	body.weapon = weapon_kind
	body.items = items
	body.ko = ko
	body.health = health
	body.vel = velocity
	body.on_floor = true if preview else is_on_floor()
	body.attack_t = attack_t
	body.ppos = global_position
	body.crouch = crouch_amt
	body.paused = frozen
	body.preview_mode = preview
	body.queue_redraw()

func _physics_process(delta: float) -> void:
	if preview:
		velocity = Vector2.ZERO
		body.show_health = false
		_sync_body()
		return
	if frozen:
		body.show_health = true
		_sync_body()
		return
	if opponent:
		facing = 1 if opponent.global_position.x > global_position.x else -1
	if body.rag or body.flail > 0.02:
		# the drawn body is the ragdoll now: the collision capsule follows it
		move_input = 0.0
		want_jump = false
		var chase: float = clampf((body.pelvis_x() - global_position.x) * 7.0, -820.0, 820.0)
		velocity.x = move_toward(velocity.x, chase, 5200.0 * delta)
		stun = maxf(stun, 0.06)
	if is_ai:
		_ai(delta)

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 1700.0)
		_coyote -= delta
	else:
		_coyote = 0.12

	if stun > 0.0:
		stun -= delta
		move_input = 0.0
	# in the air a thumb pushing the stick up to jump leaves no sideways push,
	# so keep steering the way he was last going: the jump is not a full stop
	if not is_on_floor():
		if absf(move_input) > 0.15:
			_air_dir = signf(move_input)
		elif _air_dir != 0.0:
			move_input = _air_dir * 0.85
	elif absf(move_input) < 0.15:
		_air_dir = 0.0
	if _land_t > 0.0:
		move_input *= 0.7
	if crouch_amt > 0.5:
		# crouch-walking is a real move, not a shuffle: he keeps most of his speed
		move_input *= 0.72
	var target: float = move_input * SPEED
	var a: float = ACCEL if is_on_floor() else AIR_ACCEL
	if is_on_floor():
		if absf(move_input) < 0.05:
			a = FRICTION
		elif velocity.x * move_input < 0.0:
			a = ACCEL * TURN
	velocity.x = move_toward(velocity.x, target, a * delta)
	# jump: fires the moment it is asked for, remembers a press made just before
	# landing (buffer) and still allows a jump just after walking off a ledge
	# (coyote). same height every time.
	if want_jump:
		_jump_buf = 0.14
	want_jump = false
	if _jump_buf > 0.0:
		_jump_buf -= delta
		if is_on_floor() or _coyote > 0.0:
			velocity.y = JUMP_V
			_squash = -0.18
			_coyote = 0.0
			_jump_buf = 0.0
	if want_fastfall and not is_on_floor():
		velocity.y = maxf(velocity.y, FASTFALL_V)
	want_fastfall = false

	move_and_slide()
	# arena bounds: nobody leaves the world
	global_position.x = clampf(global_position.x, bounds.position.x + 18.0, bounds.end.x - 18.0)
	if global_position.y < bounds.position.y + 24.0:
		global_position.y = bounds.position.y + 24.0
		if velocity.y < 0.0:
			velocity.y = 0.0
	if global_position.y > bounds.end.y - 16.0:
		global_position.y = ground_y - 2.0
		velocity.y = 0.0
	body.bounds = bounds

	if opponent:
		var d: float = opponent.global_position.x - global_position.x
		var ad: float = absf(d)
		var gap: float = 40.0 if (body.rag or body.flail > 0.02) else 96.0
		if attack_t >= 0.0 and attack_t < 0.34:
			gap = 84.0
		if ad < gap and ad > 0.01:
			var sgn: float = signf(d)
			var over: float = gap - ad
			# soft shove: walking into him used to lock the pair into a dead stop
			# (the position was snapped back and the velocity zeroed, so a thumb
			# held into him did nothing). Now the fighter who is walking in keeps
			# part of his push and drives the other back, so they slide together
			# instead of one standing inside the other.
			var opp_cb: CharacterBody2D = opponent as CharacterBody2D
			var his_in: float = 0.0
			if opp_cb != null:
				his_in = -opp_cb.velocity.x * sgn
			var net: float = velocity.x * sgn - his_in
			var pushed: bool = false
			if net > 20.0 and opp_cb != null:
				var away := Vector2(sgn * over * 0.85, 0.0)
				if not opp_cb.test_move(opp_cb.global_transform, away):
					opp_cb.global_position += away
					pushed = true
			var mine: float = 0.15 if pushed else 1.0
			# nudge apart, but never through a wall: the old code assigned the
			# position outright and could shove a fighter inside a platform
			var motion := Vector2(-sgn * over * mine, 0.0)
			if not test_move(global_transform, motion):
				global_position += motion
			if velocity.x * sgn > 0.0:
				if pushed:
					# keep most of the push: he drives the other fighter back
					velocity.x *= 0.9
				elif net <= 20.0:
					# he is the one being driven back, or nobody is pushing
					velocity.x = 0.0

	if not _was_floor and is_on_floor():
		_land_t = 0.16
		_squash = 0.30
		_squash_v = -2.0
	_was_floor = is_on_floor()
	if _land_t > 0.0:
		_land_t -= delta
	if _land_t > 0.0:
		_squash = 0.30
	_squash = lerpf(_squash, 0.0, delta * 9.0)
	if flash_t > 0.0:
		flash_t -= delta
	if hurt_t > 0.0:
		hurt_t -= delta
	if attack_cd > 0.0:
		attack_cd -= delta

	if hold_fire > 0.0:
		hold_fire -= delta
		attack_request = 0
	if attack_request > 0 and attack_t < 0.0 and attack_cd <= 0.0 and not ko and hold_fire <= 0.0:
		_start_attack(attack_request)
		if attack_is_super:
			attack_is_super = false
			attack_t = 0.0
	attack_request = 0
	if attack_t >= 0.0:
		attack_t += delta
		_attack_hit()
		var tot: float = W_CFG[weapon_kind]["s_tot"] if super_move else W_CFG[weapon_kind]["tot"]
		if attack_kind == 2 and not super_move:
			tot = 0.42
		if attack_t > tot:
			attack_t = -1.0

	if dmg_t > 0.0:
		dmg_t -= delta
		if dmg_t <= 0.0:
			dmg_mult = 1.0
	if shield_t > 0.0:
		shield_t -= delta
		if shield_t <= 0.0:
			shield = false
	contact_cd = maxf(0.0, contact_cd - delta)
	if contact_cd <= 0.0 and attack_t < 0.0 and opponent and not ko:
		var tip: Vector2 = body.tip()
		var op = opponent.body
		if op and op.pts.size() == 11:
			var dmin: float = 1.0e9
			for i in [0, 1, 2]:
				dmin = minf(dmin, tip.distance_to(op.pts[i]))
			if dmin < 30.0 and absf(opponent.global_position.x - global_position.x) < 210.0:
				contact_cd = 0.5
				opponent.take_hit(facing, 3.0, tip, false)

	_unstick()
	_animate(delta)
	body.show_health = true
	_sync_body()

func _start_attack(kind: int) -> void:
	super_move = attack_is_super
	attack_kind = kind
	attack_t = 0.0
	hit_done = false
	var cfg: Dictionary = W_CFG[weapon_kind]
	if kind == 2:
		attack_cd = cfg["s_cd"] if super_move else 0.34
	else:
		attack_cd = cfg["cd"]
	flail_off = randf_range(-0.45, 0.45)
	if opponent:
		velocity.x += facing * (60.0 if kind != 3 else 40.0)

func _attack_hit() -> void:
	var active := false
	var reach := 0.0
	var dmg := 0.0
	var cfg: Dictionary = W_CFG[weapon_kind]
	if attack_kind == 1:
		if attack_t > cfg["lo"] and attack_t < cfg["hi"]:
			active = true
			reach = cfg["reach"]
			dmg = cfg["dmg"]
	elif attack_kind == 2 and super_move:
		if attack_t > cfg["s_lo"] and attack_t < cfg["s_hi"]:
			active = true
			reach = cfg["s_reach"]
			dmg = cfg["s_dmg"]
	elif attack_kind == 2 and attack_t > 0.12 and attack_t < 0.24:
		active = true
		reach = 108.0
		dmg = 11.0
	if not active or hit_done or opponent == null:
		return
	var dx: float = (opponent.global_position.x - global_position.x) * facing
	var high_swing: bool = weapon_kind <= 2
	var duck: float = opponent.crouch_amt * (44.0 if high_swing else 0.0)
	var dy: float = absf(opponent.global_position.y - global_position.y) + duck
	if dx > 6.0 and dx < reach and dy < 70.0:
		hit_done = true
		opponent.take_hit(facing, dmg * dmg_mult, global_position + Vector2(facing * reach * 0.7, -70.0), dmg >= 18.0)
		if super_move:
			opponent.velocity.y = -560.0

func take_hit(dir: int, dmg: float, at: Vector2, heavy: bool) -> void:
	if ko:
		return
	if shield:
		shield = false
		shield_t = 0.0
		flash_t = 0.12
		hurt_t = 0.10
		velocity.x = dir * 60.0
		body.hit_impulse(Vector2(dir, -0.4), 210.0, at, 4.0, false)
		sparks.position = to_local(at)
		pm.direction = Vector3(-dir, -0.45, 0)
		sparks.restart()
		sparks.emitting = true
		var gg := get_parent()
		if gg and gg.has_method("on_shield_break"):
			gg.on_shield_break(self, at)
		return
	health = maxf(0.0, health - dmg)
	hurt_t = 0.36
	flash_t = 0.14
	velocity.x = dir * (110.0 + dmg * 9.0)
	velocity.y = -300.0 if heavy else -230.0
	body.hit_impulse(Vector2(dir, -0.55), 360.0 + dmg * 50.0, at, dmg, heavy)
	stun = maxf(stun, 0.22 if not heavy else 0.55)
	if not heavy:
		body.stagger = clampf(dmg / 13.0, 0.4, 1.0)
	sparks.position = to_local(at)
	pm.direction = Vector3(-dir, -0.45, 0)
	sparks.restart()
	sparks.emitting = true
	if health <= 0.0:
		ko = true
		attack_t = -1.0
	var g := get_parent()
	if g and g.has_method("on_hit"):
		g.on_hit(self, dmg, heavy, at)

func _animate(delta: float) -> void:
	var tgt: Dictionary = IDLE
	if ko:
		tgt = KOP
	elif hurt_t > 0.0:
		tgt = HURTP
	elif not is_on_floor():
		tgt = JUMPP if velocity.y < -40.0 else FALLP
	elif _land_t > 0.0:
		tgt = LANDP
	elif absf(velocity.x) > 40.0:
		tgt = _run_pose()
	else:
		tgt = IDLE
	var t := tgt.duplicate()
	if attack_t >= 0.0:
		_attack_pose(t)
	var rate: float = 26.0 if attack_t >= 0.0 else 15.0
	for k in pose.keys():
		if t.has(k):
			pose[k] = lerpf(pose[k], t[k], minf(1.0, delta * rate))

func _run_pose() -> Dictionary:
	var ph: float = fmod(absf(velocity.x) * 0.006, 1.0)
	var s: float = sin(ph * TAU)
	var c: float = cos(ph * TAU)
	return {
		"pelvis": 56.0 + absf(s) * 2.0, "chest": 0.22, "head": 0.02,
		"tl": 0.10 + s * 0.55, "kl": 0.30 + maxf(0.0, -s) * 0.85,
		"tr": 0.10 - s * 0.55, "kr": 0.30 + maxf(0.0, s) * 0.85,
		"ul": -0.35 - s * 0.45, "el": 0.55, "ur": -0.35 + s * 0.45, "er": 0.55,
	}

func _attack_pose(t: Dictionary) -> void:
	var at: float = attack_t
	var cfg: Dictionary = W_CFG[weapon_kind]
	if attack_kind == 2 and not super_move:
		if at < 0.12:
			t["tr"] = 0.55
			t["kr"] = 1.30
			t["chest"] = -0.10
		elif at < 0.24:
			t["tr"] = 1.35
			t["kr"] = 0.12
			t["chest"] = -0.24
			t["tl"] = -0.18
		else:
			t["tr"] = 0.75
			t["kr"] = 0.60
		return
	var sup: bool = super_move or attack_kind == 2
	var wind: float = cfg["s_wind"] if sup else cfg["wind"]
	var tot: float = cfg["s_tot"] if sup else cfg["tot"]
	var mid: float = wind + (tot - wind) * 0.42
	var push: float = 1.0 if not sup else 1.18
	if at < wind:
		match weapon_kind:
			0:
				t["ur"] = -1.05
				t["er"] = 1.35
				t["ul"] = 0.22
				t["el"] = 0.70
				t["chest"] = -0.04
			1:
				t["ur"] = -1.75
				t["er"] = 1.55
				t["ul"] = -0.30
				t["el"] = 0.80
				t["chest"] = -0.20
			2:
				t["ur"] = -2.15
				t["er"] = 1.85
				t["ul"] = -1.90
				t["el"] = 1.70
				t["chest"] = -0.28
			3:
				t["ur"] = -0.35
				t["er"] = 1.75
				t["ul"] = -0.25
				t["el"] = 1.60
				t["chest"] = -0.14
			4:
				t["ur"] = -2.35 + flail_off
				t["er"] = 1.25
				t["ul"] = -0.60
				t["el"] = 0.90
				t["chest"] = -0.16
	elif at < mid:
		match weapon_kind:
			0:
				t["ur"] = 1.42 * push
				t["er"] = 0.08
				t["ul"] = -0.20
				t["el"] = 0.90
				t["chest"] = 0.22 * push
			1:
				t["ur"] = 1.55 * push
				t["er"] = 0.75
				t["ul"] = 0.40
				t["el"] = 1.00
				t["chest"] = 0.38 * push
			2:
				t["ur"] = 0.95 * push
				t["er"] = 0.10
				t["ul"] = 0.85
				t["el"] = 0.25
				t["chest"] = 0.42 * push
			3:
				t["ur"] = 1.38 * push
				t["er"] = 0.02
				t["ul"] = 1.20
				t["el"] = 0.10
				t["chest"] = 0.26 * push
			4:
				var fr: float = clampf((at - wind) / maxf(mid - wind, 0.01), 0.0, 1.0)
				t["ur"] = -2.35 + fr * 4.40 + flail_off
				t["er"] = 0.90 - fr * 0.50
				t["ul"] = -0.60 + fr * 0.90
				t["el"] = 0.90
				t["chest"] = 0.30 * sin(fr * PI)
	else:
		t["ur"] = 0.62
		t["er"] = 0.45
		t["chest"] = 0.10
		t["ul"] = 0.10
		t["el"] = 0.60

func _ai(delta: float) -> void:
	_ai_t -= delta
	if opponent == null:
		return
	if pickup_target != Vector2.INF:
		var pdx: float = pickup_target.x - global_position.x
		if absf(pdx) > 16.0:
			move_input = signf(pdx)
			if pickup_target.y < global_position.y - 44.0 and is_on_floor() and absf(pdx) < 110.0:
				want_jump = true
			return
	var dx: float = opponent.global_position.x - global_position.x
	var dist: float = absf(dx)
	var dir: float = signf(dx)
	var cfg: Dictionary = W_CFG[weapon_kind]
	var reach: float = cfg["reach"]
	if _ai_hold > 0.0:
		_ai_hold -= delta
	if _ai_t <= 0.0:
		_ai_t = 0.09
		move_input = 0.0
		var threat: float = W_CFG[opponent.weapon_kind]["reach"] + 20.0
		if opponent.attack_t >= 0.0 and dist < threat:
			_ai_mode = 2
			_ai_hold = 0.32
		elif dist > reach * 0.92:
			_ai_mode = 0
		elif dist < reach * 0.45:
			_ai_mode = 2
		elif attack_cd <= 0.0:
			_ai_mode = 1
		else:
			_ai_mode = 3
		if randf() < 0.10 and is_on_floor():
			want_jump = true
	if _ai_mode == 0:
		move_input = dir
	elif _ai_mode == 2:
		move_input = -dir
	elif _ai_mode == 3:
		move_input = dir * 0.15 if randf() < 0.35 else -dir * 0.45
	elif _ai_mode == 1:
		move_input = 0.0
		if attack_cd <= 0.0:
			if _ai_wind > 0.0:
				# the wind-up: he plants, pulls back a step, then swings. without
				# this the damage just appeared with no readable attack
				_ai_wind -= delta
				move_input = -dir * 0.45
				if _ai_wind <= 0.0:
					if ai_meter >= 100.0 and dist < reach * 1.25:
						attack_request = 2
						attack_is_super = true
						ai_meter = 0.0
					else:
						attack_request = 1
					_ai_mode = 3
					_ai_hold = 0.30
			elif ai_meter >= 100.0 and dist < reach * 1.25:
				_ai_wind = 0.26
				move_input = -dir * 0.45
			elif dist < reach * 0.95:
				_ai_wind = 0.24
				move_input = -dir * 0.45
			else:
				move_input = dir
	if dist > 480.0:
		move_input = dir
	if _ai_hold > 0.0 and _ai_mode == 3:
		move_input = 0.0


# ---------------------------------------------------------------- collision guard
# a fighter must never live inside a platform: land on top, be blocked by sides
# and undersides, and if it ever ends up overlapping the world anyway, walk it
# out to the nearest free spot on the next frame instead of leaving it trapped.
func _overlaps(space: PhysicsDirectSpaceState2D, xf: Transform2D) -> bool:
	# a hair smaller than the real capsule so resting contact with the floor or
	# a wall is not mistaken for being stuck inside it
	if _probe == null:
		_probe = CapsuleShape2D.new()
		_probe.radius = cap.radius - 1.5
		_probe.height = cap.height - 3.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = _probe
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform = xf
	return not space.intersect_shape(q, 1).is_empty()

func _unstick() -> void:
	var space := get_world_2d().direct_space_state
	var base := global_transform * Transform2D(0.0, col.position)
	if not _overlaps(space, base):
		return
	var dirs: Array = [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]
	for step in range(1, 56):
		var dist: float = float(step) * 3.0
		for dir in dirs:
			if not _overlaps(space, base.translated(dir * dist)):
				global_position += dir * dist
				velocity = Vector2.ZERO
				return
