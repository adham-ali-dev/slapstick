extends Node2D

# Active ragdoll body.
# The pose solver below is invisible: it only produces target joint positions.
# Everything drawn comes from the physics points, which are pulled toward those
# targets with a strength value that hits knock down.

const INK := Color("#121820")
const PACK_EXT := {"arm": 55.1, "leg": 64.5, "body": 49.1, "head": 44.1}
const PACK_HEAD_R := 25.0
const PACK_HEAD_CENTRE := 19.1
const HEIGHT_PX := 170.0
# their walk is authored front-on, so from our side camera the limbs sit inside
# the torso. Set this true to play their clip again; false plays the side-view
# walk authored on their own skeleton further down.
const USE_PACK_WALK := false

const N := 11
const OUTLINE_STEPS := 12
const KEYS := ["head", "neck", "pelvis", "knee_l", "foot_l", "knee_r", "foot_r", "el_l", "hand_l", "el_r", "hand_r"]
# every length below is measured off the pack's own rest pose at load time
var BONES := []
var LIMITS := []
var head_r := 13.0
var pack_k := 0.5148
var _floor_y := 0.0
var _rest_hips := Vector2.ZERO
var _rest := {}
var _atlas: Texture2D
var _flat: ImageTexture
var _anim_clock := 0.0
var _sq := 0.0
var _prev_floor := true
var anim_name := "walk"
var anim_t := 0.0
var _attack_prev := -1.0
var _hold_pose := false
# a clip forced on from outside (capture harness): the game never sets this
var anim_lock := ""
var show_feet := false
const PULL := [0.56, 0.62, 0.72, 0.52, 0.68, 0.52, 0.68, 0.44, 0.40, 0.44, 0.40]
const SPR := [0.0, 0.0, 0.0, 900.0, 720.0, 900.0, 720.0, 570.0, 420.0, 570.0, 420.0]
const DAMP := 0.78
const GRAV := 1500.0
const SUBSTEPS := 2
const STR_REC := 0.35
const RAG_AT := 0.16
const SPEED_CAP := 1150.0

var accent := Color("#ff4d4d")
# dark rim around the whole fighter, in screen pixels, so he reads against a
# bright background and keeps the same weight at any camera zoom
var outline_px := 1.5
var outline_col := Color("#121820")
var items := [0, 0, 0]
var facing := 1
var weapon := 0
var flash := 0.0
var ko := false
var health := 100.0
var show_health := true
var paused := false
var preview_mode := false
var sc := 1.0

# driven by fighter every frame
var vel := Vector2.ZERO
var on_floor := true
var attack_t := -1.0
var attack_kind := 0
var crouch := 0.0
var show_skins := false
var ppos := Vector2.ZERO
var prev_ppos := Vector2.ZERO
var delta_t := 0.016

# pose springs and gait
var pelvis_h := 58.0
var land_t := 0.0
var stagger := 0.0
var bounds := Rect2(0, 0, 960, 540)
var pelvis_v := 0.0
var lean := 0.0
var lean_v := 0.0
var head_a := 0.0
var head_v := 0.0
var gait := 0.0
var foot := [Vector2.ZERO, Vector2.ZERO]
var foot_ok := false
var hand := [Vector2.ZERO, Vector2.ZERO]
var hand_v := [Vector2.ZERO, Vector2.ZERO]
var was_floor := true
var prev_vel := Vector2.ZERO
var last := {}

# ragdoll
var pts: Array = []
var ppts: Array = []
var strength := 1.0
var rag := false
var bounce_left := 0
var rag_t := 0.0
var getup := false
var flail := 0.0
var lag: Array = []
var idle_t := 0.0
var lag_k := 9.0
var surfaces: Array = []

func _spring(cur: float, v: float, target: float, stiff: float, damp: float) -> Array:
	v += (target - cur) * stiff * delta_t
	v *= exp(-damp * delta_t)
	return [cur + v * delta_t, v]

func _ik(a: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d: Vector2 = target - a
	var dist: float = clampf(d.length(), 2.0, l1 + l2 - 0.5)
	var ang: float = d.angle()
	var cosA: float = (l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist)
	var a1: float = acos(clampf(cosA, -1.0, 1.0))
	return a + Vector2(cos(ang + bend * a1), sin(ang + bend * a1)) * l1

func _process(delta: float) -> void:
	delta_t = minf(delta, 0.05)
	_tick()
	queue_redraw()

func reset_state() -> void:
	strength = 1.0
	rag = false
	rag_t = 0.0
	getup = false
	ko = false
	pts = []
	ppts = []

func tip() -> Vector2:
	if pts.size() != N:
		return global_position
	var h: Vector2 = pts[10]
	var e: Vector2 = pts[9]
	var d: Vector2 = (h - e).normalized()
	if d == Vector2.ZERO:
		d = Vector2(facing, 0)
	var l: float = [46.0, 44.0, 54.0, 72.0, 42.0][weapon]
	return h + d * l

func pelvis_x() -> float:
	if pts.size() != N:
		return global_position.x
	return pts[2].x

func pelvis_world() -> Vector2:
	if pts.size() != N:
		return global_position
	return pts[2]

# ---------------------------------------------------------------- pose targets

func _pose(dt: float) -> void:
	prev_ppos = ppos
	_anim_clock += dt
	_update_anim(dt)
	var J: Dictionary = _pack_joints(anim_name, anim_t)
	if J.is_empty():
		return
	_flair(J)
	var hips: Vector2 = J["hips"]
	var neck: Vector2 = ((J["sh0"] as Vector2) + (J["sh1"] as Vector2)) * 0.5
	var k: float = pack_k
	var fx: float = float(facing)
	last = {
		"head": _loc(J["head"], hips, k, fx),
		"neck": _loc(neck, hips, k, fx),
		"pelvis": _loc(hips, hips, k, fx),
		"knee_l": _loc(J["kn0"], hips, k, fx), "foot_l": _loc(J["an0"], hips, k, fx),
		"knee_r": _loc(J["kn1"], hips, k, fx), "foot_r": _loc(J["an1"], hips, k, fx),
		"el_l": _loc(J["el0"], hips, k, fx), "hand_l": _loc(J["hd0"], hips, k, fx),
		"el_r": _loc(J["el1"], hips, k, fx), "hand_r": _loc(J["hd1"], hips, k, fx),
	}
	# squash and stretch: he squashes flat on the landing and stretches on the
	# way up, then springs back. Kept small on purpose, a stickman that wobbles
	# like jelly reads as a bug rather than as weight.
	if on_floor and not _prev_floor and vel.y > 320.0:
		_sq = clampf(vel.y / 2100.0, 0.10, 0.26)
	elif not on_floor and _prev_floor and vel.y < -300.0:
		_sq = -0.11
	_prev_floor = on_floor
	_sq = lerpf(_sq, 0.0, minf(1.0, dt * 8.5))
	if absf(_sq) > 0.002:
		var cx: float = float(last["pelvis"].x)
		var sy: float = 1.0 - _sq
		var sx: float = 1.0 + _sq * 0.55
		for kk in last.keys():
			var v: Vector2 = last[kk]
			last[kk] = Vector2(cx + (v.x - cx) * sx, v.y * sy)

# the layer that makes the pack's clips read as a body rather than as a sprite:
# breathing and weight when he stands, a lean and a bounce when he runs, and a
# lunge through the punch so the swing has follow through. All of it is applied
# to the pack's own joints, so the art is never distorted.
func _flair(J: Dictionary) -> void:
	var spd: float = absf(vel.x)
	var breath: float = sin(_anim_clock * 2.0)
	var rock: float = sin(_anim_clock * 0.92 + 1.3)
	if _hold_pose and not ko:
		# standing: breathe, and let the weight drift from foot to foot
		J["hips"] = (J["hips"] as Vector2) + Vector2(rock * 3.6, breath * 4.4)
		J["head"] = (J["head"] as Vector2) + Vector2(rock * 5.0, breath * 4.2)
		J["sh0"] = (J["sh0"] as Vector2) + Vector2(rock * 3.2, breath * 3.6)
		J["sh1"] = (J["sh1"] as Vector2) + Vector2(rock * 3.2, breath * 3.6)
		J["hd0"] = (J["hd0"] as Vector2) + Vector2(rock * 6.5, breath * 6.0)
		J["hd1"] = (J["hd1"] as Vector2) + Vector2(rock * 6.5, breath * 6.0)
		J["el0"] = (J["el0"] as Vector2) + Vector2(rock * 4.8, breath * 4.6)
		J["el1"] = (J["el1"] as Vector2) + Vector2(rock * 4.8, breath * 4.6)
	elif anim_name != "punch" and spd > 30.0:
		# running: he leans into it and the head leads, and the whole body rises
		# and falls on the step
		var lean: float = clampf(spd / 330.0, 0.0, 1.0)
		var bob: float = sin(_anim_clock * 11.0) * lean * 1.6
		J["hips"] = (J["hips"] as Vector2) + Vector2(lean * 2.4, bob)
		J["head"] = (J["head"] as Vector2) + Vector2(lean * 5.2, bob * 0.7)
		J["sh0"] = (J["sh0"] as Vector2) + Vector2(lean * 4.2, bob * 0.8)
		J["sh1"] = (J["sh1"] as Vector2) + Vector2(lean * 4.2, bob * 0.8)
	if anim_name == "punch":
		# the swing lunges through and eases back, so the arm keeps going after
		# the hit instead of stopping dead on the frame
		var ph: float = clampf(anim_t / 0.40, 0.0, 1.0)
		var lunge: float = sin(ph * PI)
		var over: float = maxf(0.0, sin(clampf((ph - 0.42) / 0.30, 0.0, 1.0) * PI)) * 0.55
		var push: float = lunge + over
		J["hips"] = (J["hips"] as Vector2) + Vector2(push * 3.4, 0.0)
		J["sh0"] = (J["sh0"] as Vector2) + Vector2(push * 5.0, 0.0)
		J["sh1"] = (J["sh1"] as Vector2) + Vector2(push * 5.0, 0.0)
		J["head"] = (J["head"] as Vector2) + Vector2(push * 5.6, 0.0)
		J["hd1"] = (J["hd1"] as Vector2) + Vector2(push * 6.5, 0.0)

func _loc(p: Vector2, hips: Vector2, k: float, fx: float) -> Vector2:
	return Vector2((p.x - hips.x) * k * fx, (p.y - _floor_y) * k)

# which clip is playing, and how fast. The pack has walk, punch, crouch and
# waving, so those four cover the whole game.
func _update_anim(dt: float) -> void:
	if anim_lock != "":
		anim_name = anim_lock
		return
	var want: String = "walk"
	var rate := 1.0
	_hold_pose = false
	var spd: float = absf(vel.x)
	if attack_t >= 0.0 and StickAnim.has("punch"):
		want = "punch"
		rate = maxf(1.0, float(StickAnim.length("punch")) / 60.0 / 0.40)
	elif crouch > 0.35 and StickAnim.has("crouch"):
		want = "crouch"
		rate = 0.8
	elif spd > 24.0 or not on_floor:
		want = "walk" if USE_PACK_WALK else "sidewalk"
		rate = clampf(spd / 90.0, 0.7, 2.6)
	else:
		# idle: one frame of their walk with the weight settled on both feet,
		# held still so the springs are what moves him
		want = "walk"
		_hold_pose = true
	if want != anim_name or (want == "punch" and _attack_prev < 0.0):
		anim_t = 0.0
	anim_name = want
	_attack_prev = attack_t
	if _hold_pose:
		anim_t = 0.0
	elif not paused:
		anim_t += dt * rate

# ---------------------------------------------------------------- ragdoll sim

func _tick() -> void:
	var dt: float = delta_t
	_pose(dt)
	# how loose the limbs are this frame: the torso stays on the pose, the arms
	# and legs hang off it and carry their own momentum
	var spd: float = absf(vel.x)
	# how far the limbs trail behind the pose: low rate = loose and whippy
	if rag or ko:
		lag_k = 0.0
	elif attack_t >= 0.0:
		lag_k = 14.0
	elif crouch > 0.5:
		lag_k = 11.0
	elif not on_floor:
		lag_k = 9.0
	elif spd > 120.0:
		lag_k = 11.0
	elif spd > 20.0:
		lag_k = 10.0
	else:
		lag_k = 8.0
	var tgt: Array = []
	for k in KEYS:
		tgt.append(to_global(last[k]))
	if preview_mode:
		pts = []
		ppts = []
		for t in tgt:
			pts.append(t)
			ppts.append(t)
		return
	if pts.size() != N:
		pts = []
		ppts = []
		for t in tgt:
			pts.append(t)
			ppts.append(t)
		return
	if paused:
		return

	flail = maxf(0.0, flail - dt)
	if not ko:
		if getup:
			strength = minf(1.0, strength + (0.75 + 0.75 * absf(sin(rag_t * 9.0))) * dt)
			if strength >= 0.97:
				getup = false
		else:
			strength = minf(1.0, strength + STR_REC * dt)
	if rag:
		rag_t += dt
		if not ko and rag_t > 0.52 and _settled():
			rag = false
			getup = true
			strength = 0.18
			for i in [3, 5, 7, 9]:
				ppts[i] -= Vector2(randf_range(-2.4, 2.4), randf_range(-3.4, -0.6))
	if not rag and not ko and strength < RAG_AT:
		rag = true
		rag_t = 0.0

	for s in SUBSTEPS:
		_sim(dt / float(SUBSTEPS), tgt)


# their animation, rebuilt on our skeleton: each segment's direction comes from
# their frame, every length stays ours, so the solver keeps its proportions
# every joint of their pose, in the pack's own units, straight out of their
# matrices: nothing is rebuilt on our skeleton, so nothing is distorted
func _pack_joints(anim: String, t: float) -> Dictionary:
	if anim == "sidewalk":
		return _sidewalk_joints(t)
	var ps: Array = StickAnim.pose(anim, t)
	if ps.is_empty():
		return {}
	var arms := []
	var legs := []
	var feet := []
	var bodies := []
	var head: Dictionary = {}
	for p in ps:
		var part: String = p["part"]
		var m: Array = p["m"]
		var o := Vector2(m[4], m[5])
		var yax := Vector2(m[2], m[3])
		if yax.length() < 0.001:
			continue
		var up: Vector2 = -yax.normalized()
		var e: float = float(PACK_EXT.get(part, 0.0))
		var rec := {"o": o, "up": up, "far": o + up * e}
		if part == "arm":
			arms.append(rec)
		elif part == "leg":
			legs.append(rec)
		elif part == "foot":
			feet.append(rec)
		elif part == "body":
			bodies.append(rec)
		elif part == "head":
			head = rec
	if arms.size() < 4 or legs.size() < 4 or bodies.size() < 2 or head.is_empty():
		return {}
	arms.sort_custom(func(x, y): return x["o"].y < y["o"].y)
	legs.sort_custom(func(x, y): return x["o"].y < y["o"].y)
	bodies.sort_custom(func(x, y): return x["o"].y < y["o"].y)
	var chest: Vector2 = bodies[0]["o"]
	var hips: Vector2 = bodies[1]["o"]
	var out := {"chest": chest, "hips": hips,
		"head": (head["o"] as Vector2) + (head["up"] as Vector2) * PACK_HEAD_CENTRE}
	# arms: the two pivots highest up are the shoulders, the other two the
	# elbows; each forearm is the one whose pivot sits nearest its upper arm's end
	var used := []
	for i in 2:
		var up_i: Dictionary = arms[i]
		var best := -1
		var bd := 1e9
		for j in range(2, 4):
			if used.has(j):
				continue
			var dd: float = ((arms[j]["o"] as Vector2) - (up_i["far"] as Vector2)).length()
			if dd < bd:
				bd = dd
				best = j
		if best < 0:
			return {}
		used.append(best)
		var fore: Dictionary = arms[best]
		out["sh" + str(i)] = up_i["o"]
		out["el" + str(i)] = fore["o"]
		out["hd" + str(i)] = (fore["o"] as Vector2) + (fore["up"] as Vector2) * float(PACK_EXT["arm"])
	# legs: same pairing, thigh then shin; the ankle is the foot sprite's pivot
	used = []
	var fuse := []
	for i in 2:
		var th: Dictionary = legs[i]
		var best := -1
		var bd := 1e9
		for j in range(2, 4):
			if used.has(j):
				continue
			var dd: float = ((legs[j]["o"] as Vector2) - (th["far"] as Vector2)).length()
			if dd < bd:
				bd = dd
				best = j
		if best < 0:
			return {}
		used.append(best)
		var sh: Dictionary = legs[best]
		var ank: Vector2 = (sh["o"] as Vector2) + (sh["up"] as Vector2) * float(PACK_EXT["leg"])
		var bf := -1
		var bfd := 1e9
		for fi in feet.size():
			if fuse.has(fi):
				continue
			var dd2: float = ((feet[fi]["o"] as Vector2) - (sh["far"] as Vector2)).length()
			if dd2 < bfd:
				bfd = dd2
				bf = fi
		if bf >= 0 and bfd < 30.0:
			fuse.append(bf)
			ank = feet[bf]["o"]
		out["hp" + str(i)] = th["o"]
		out["kn" + str(i)] = sh["o"]
		out["an" + str(i)] = ank
	return out

# ---------------------------------------------------------------- side-view walk
# Their walk is drawn front-on: the hands stay inside the torso and the feet
# cross, so from our side camera it reads as one red mass. This authors the
# motion only. The skeleton, the bone lengths, the ground line and every sprite
# still come from the pack, so the solver drives their body exactly as before.
const SW_CYCLE := 0.80      # seconds for one full cycle, two steps
const SW_DROP := 9.0        # how far the hips drop between passing and contact
const SW_LIFT := 34.0       # how high the swinging foot picks up
const SW_STRIDE_MAX := 50.0
const SW_STANCE := 0.56     # share of the cycle a foot is planted
const SW_ARM_SWING := 0.62  # radians the arm swings off vertical
const SW_ARM_BIAS := 0.24   # keeps one arm off the torso while the other passes it
const SW_ELBOW := 0.30      # constant bend so the forearm never lies on the body

func _sidewalk_joints(t: float) -> Dictionary:
	if _rest.is_empty():
		return {}
	var J: Dictionary = _rest
	var hip0: Vector2 = J["hips"]
	var L1: float = ((J["hp0"] as Vector2) - (J["kn0"] as Vector2)).length()
	var L2: float = ((J["kn0"] as Vector2) - (J["an0"] as Vector2)).length()
	var A1: float = ((J["sh0"] as Vector2) - (J["el0"] as Vector2)).length()
	var A2: float = ((J["el0"] as Vector2) - (J["hd0"] as Vector2)).length()
	var tor: float = (((J["sh0"] as Vector2) + (J["sh1"] as Vector2)) * 0.5 - hip0).length()
	var hc: float = ((J["head"] as Vector2) - ((J["sh0"] as Vector2) + (J["sh1"] as Vector2)) * 0.5).length()
	var H: float = _floor_y - hip0.y          # his own standing height, hip to ground
	var reach: float = L1 + L2
	var Hmin: float = minf(H, reach * 0.96) - SW_DROP
	var half: float = sqrt(maxf(0.0, reach * reach - Hmin * Hmin)) * 0.68
	var S: float = clampf(half * 2.0, 18.0, SW_STRIDE_MAX)
	var ph: float = fmod(maxf(t, 0.0) / SW_CYCLE, 1.0)
	# hips ride high at the passing pose and drop at each contact
	var drop: float = SW_DROP * (0.5 + 0.5 * cos(4.0 * PI * ph))
	var hips: Vector2 = Vector2(hip0.x, _floor_y - (Hmin + (H - Hmin) * (1.0 - drop / SW_DROP)))
	var lean: float = 1.6
	var neck: Vector2 = hips + Vector2(lean, -tor)
	var head: Vector2 = neck + Vector2(lean * 0.5, -hc)
	var out := {
		"hips": hips, "chest": hips + Vector2(lean * 0.5, -tor * 0.5),
		"head": head,
		"sh0": neck + Vector2(1.6, 0.0), "sh1": neck + Vector2(-1.6, 0.0),
	}
	for i in 2:
		# leg i: phase offset half a cycle; planted foot slides back, then it swings
		var p: float = fmod(ph + float(i) * 0.5, 1.0)
		var fx: float = 0.0
		var fy: float = _floor_y
		if p < SW_STANCE:
			var u: float = p / SW_STANCE
			fx = lerpf(S * 0.5, -S * 0.5, u)
		else:
			var u2: float = (p - SW_STANCE) / (1.0 - SW_STANCE)
			var e: float = u2 * u2 * (3.0 - 2.0 * u2)
			fx = lerpf(-S * 0.5, S * 0.5, e) - S * 0.45 * sin(PI * u2)
			fy = _floor_y - SW_LIFT * sin(PI * u2)
		var foot: Vector2 = Vector2(hips.x + fx, fy)
		var knee: Vector2 = _ik2(hips, foot, L1, L2, -1.0)
		out["hp" + str(i)] = hips
		out["kn" + str(i)] = knee
		out["an" + str(i)] = foot
		# arm i swings against the leg on the same side, with a bias so the two
		# arms never sit on the torso at the same moment
		var arm_ph: float = ph + float(i) * 0.5 + (0.0 if i == 0 else 0.16)
		var sw: float = SW_ARM_SWING * sin(2.0 * PI * arm_ph)
		var bias: float = SW_ARM_BIAS if i == 0 else -SW_ARM_BIAS
		var ang: float = sw - bias
		var sh: Vector2 = neck + (Vector2(1.6, 0.0) if i == 0 else Vector2(-1.6, 0.0))
		var el: Vector2 = sh + Vector2(sin(ang), cos(ang)) * A1
		# the two elbows bend opposite ways, so the forearms never stack on each
		# other when both upper arms pass the body
		var fa: float = ang - SW_ELBOW * (1.0 if i == 0 else -1.0)
		var hd: Vector2 = el + Vector2(sin(fa), cos(fa)) * A2
		out["sh" + str(i)] = sh
		out["el" + str(i)] = el
		out["hd" + str(i)] = hd
	if not on_floor:
		# airborne: one knee up in front, the other leg trailing, arms out for
		# balance. without this the apex held the walk pose with both legs
		# together and he read as a featureless bar.
		var rise: float = clampf(-vel.y / 900.0, -1.0, 1.0)
		var f0: Vector2 = hips + Vector2(S * 0.62, H * 0.44 - 10.0 - rise * 8.0)
		var f1: Vector2 = hips + Vector2(-S * 0.55, H * 0.88 + rise * 6.0)
		out["an0"] = f0
		out["kn0"] = _ik2(hips, f0, L1, L2, -1.0)
		out["an1"] = f1
		out["kn1"] = _ik2(hips, f1, L1, L2, -1.0)
		var shA: Vector2 = neck + Vector2(1.6, 0.0)
		var shB: Vector2 = neck + Vector2(-1.6, 0.0)
		var elA: Vector2 = shA + Vector2(0.85, 0.52).normalized() * A1
		var elB: Vector2 = shB + Vector2(-0.80, 0.60).normalized() * A1
		out["el0"] = elA
		out["hd0"] = elA + Vector2(0.55, 0.84).normalized() * A2
		out["el1"] = elB
		out["hd1"] = elB + Vector2(-0.90, 0.44).normalized() * A2
	return out

# two-bone ik: where the middle joint has to sit for the end to reach its target
func _ik2(root: Vector2, end: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d: Vector2 = end - root
	var dl: float = maxf(d.length(), 0.001)
	var dir: Vector2 = d / dl
	var dist: float = clampf(dl, 0.001, l1 + l2 - 0.05)
	var a: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h: float = sqrt(maxf(0.0, l1 * l1 - a * a))
	var mid: Vector2 = root + dir * a
	var perp: Vector2 = Vector2(-dir.y, dir.x) * bend
	return mid + perp * h

func _settled() -> bool:
	var s := 0.0
	var sub: float = maxf(delta_t / float(SUBSTEPS), 0.001)
	for i in [0, 1, 2]:
		s += (pts[i] - ppts[i]).length() / sub
	return s / 3.0 < 460.0

func _sim(dt: float, tgt: Array) -> void:
	var g := Vector2(0, GRAV * dt * dt)
	var cap: float = SPEED_CAP * dt
	for i in N:
		var v: Vector2 = (pts[i] - ppts[i]) * 0.995
		v = v.limit_length(cap)
		ppts[i] = pts[i]
		var gm: float = 1.0
		if not rag and (i == 4 or i == 6):
			gm = 1.2
		if rag:
			if i == 0:
				gm = 1.85
			elif i == 1:
				gm = 1.30
			elif i == 2:
				gm = 0.85
		pts[i] = pts[i] + v + g * gm
	for it in 3:
		_bones()
		_limits()
		_collide_all()
	if rag or flail > 0.0:
		var touched := false
		for i in N:
			var vy: float = pts[i].y - ppts[i].y
			if vy > 0.12 and _on_top(pts[i]):
				ppts[i].y = pts[i].y + vy * 0.55
				ppts[i].x = pts[i].x - (pts[i].x - ppts[i].x) * 0.6
				touched = true
		if touched:
			var hx: float = (pts[2].x - ppts[2].x) / dt
			if absf(hx) > 120.0:
				var spin: float = signf(hx) * 0.55 * dt
				for i in N:
					var r: Vector2 = pts[i] - pts[2]
					ppts[i] += Vector2(-r.y, r.x) * spin
	# the target the limbs chase trails the pose, so they swing behind it
	if lag.size() != N:
		lag = tgt.duplicate()
	elif lag_k > 0.01:
		var lk: float = clampf(1.0 - exp(-lag_k * dt * float(SUBSTEPS)), 0.0, 1.0)
		var leg_k: float = 2.6 if absf(vel.x) > 120.0 and on_floor else 1.0
		# the striking arm answers faster than the rest, or a punch never lands
		var arm_k: float = 2.4 if attack_t >= 0.0 else (1.8 if absf(vel.x) > 20.0 else 1.2)
		for i in N:
			var m: float = 2.4 if i <= 2 else (leg_k if (i >= 3 and i <= 6) else arm_k)
			var r: float = lk * m
			lag[i] = (lag[i] as Vector2).lerp(tgt[i], clampf(r, 0.0, 1.0))
	else:
		for i in N:
			lag[i] = tgt[i]
	# the hand of god: one strength value scales how hard he holds his pose
	var drive: float = 0.0 if rag else strength
	if flail > 0.0:
		drive *= 0.10
	# the core holds its pose, the limbs hang and swing off it
	for i in [0, 1, 2]:
		var kc: float = clampf(drive, 0.0, 1.0)
		if kc > 0.001:
			pts[i] = pts[i].lerp(tgt[i], kc)
	for i in N:
		if i <= 2:
			continue
		var k: float = SPR[i] * drive
		if k <= 0.001:
			continue
		var err: Vector2 = (lag[i] as Vector2) - pts[i]
		var v: Vector2 = (pts[i] - ppts[i]) / dt
		var acc: Vector2 = err * k - v * (2.0 * sqrt(k) * DAMP)
		v = (v + acc * dt).limit_length(2600.0)
		ppts[i] = pts[i] - v * dt
	# a spring can throw a point further than the constraint pass resolved it, so
	# put every point back outside the level before the frame is drawn
	_collide_all()

func _bones() -> void:
	for b in BONES:
		var i1: int = b[0]
		var i2: int = b[1]
		var l: float = b[2]
		var d: Vector2 = pts[i2] - pts[i1]
		var dist: float = maxf(d.length(), 0.001)
		var corr: Vector2 = d * (0.5 * (dist - l) / dist)
		pts[i1] += corr
		pts[i2] -= corr

func _limits() -> void:
	var k := 0
	for b in LIMITS:
		var i1: int = b[0]
		var i2: int = b[1]
		# limb joints keep their reach while he is driving, but fold freely limp
		var l: float = b[2] if k >= 4 or not rag else b[2] * 0.68
		k += 1
		var d: Vector2 = pts[i2] - pts[i1]
		var dist: float = maxf(d.length(), 0.001)
		if dist < l:
			var corr: Vector2 = d * (0.5 * (dist - l) / dist)
			pts[i1] += corr
			pts[i2] -= corr

func _on_top(p: Vector2) -> bool:
	for r in surfaces:
		var rect: Rect2 = r
		if p.x >= rect.position.x and p.x <= rect.position.x + rect.size.x and absf(p.y - rect.position.y) < 1.5:
			return true
	return false

func _collide_all() -> void:
	for i in N:
		pts[i] = _collide(pts[i], ppts[i])

func _collide(p: Vector2, prev: Vector2) -> Vector2:
	p.x = clampf(p.x, bounds.position.x + 16.0, bounds.end.x - 16.0)
	if p.y < bounds.position.y + 14.0:
		p.y = bounds.position.y + 14.0
		if prev.y < p.y:
			prev.y = p.y
	for r in surfaces:
		var rect: Rect2 = r
		if p.x < rect.position.x or p.x > rect.position.x + rect.size.x:
			continue
		if p.y < rect.position.y or p.y > rect.position.y + rect.size.y:
			continue
		var from_above: bool = prev.y <= rect.position.y + 4.0
		var from_below: bool = prev.y >= rect.position.y + rect.size.y - 4.0
		if from_above or not from_below:
			var vy: float = p.y - prev.y
			p.y = rect.position.y
			if vy > 90.0 and bounce_left > 0 and (rag or flail > 0.0):
				bounce_left -= 1
				prev.y = p.y + vy * 0.42
				prev.x = p.x + (p.x - prev.x) * 0.25
		else:
			p.y = rect.position.y + rect.size.y
	if p.y > bounds.end.y - 6.0:
		p.y = bounds.end.y - 6.0
	return p

# ---------------------------------------------------------------- hits

func hit_impulse(dir: Vector2, power: float, at: Vector2, dmg: float, heavy: bool) -> void:
	if pts.size() != N:
		return
	var d: Vector2 = dir.normalized()
	var sub: float = maxf(delta_t / float(SUBSTEPS), 0.001)
	for i in N:
		var r: Vector2 = pts[i] - at
		var tau: float = r.x * d.y - r.y * d.x
		var omega: float = tau * power * 0.00030
		var tv: Vector2 = Vector2(-r.y, r.x) * omega
		var w: float = 1.0 if i == 2 else (0.9 if i == 1 else 0.8)
		var lin: Vector2 = (d * (150.0 + dmg * 13.0) * w).limit_length(620.0)
		if lin.y < -430.0:
			lin.y = -430.0
		ppts[i] -= (lin + tv) * sub
	strength = maxf(0.0, strength - dmg * 0.030)
	flail = 0.0
	bounce_left = 0 if ko else (2 if heavy else 1)
	if heavy and not ko:
		rag = true
		rag_t = 0.0
		getup = false
		strength = 0.0
	if not heavy and not ko:
		flail = 0.34 + dmg * 0.010
	if ko:
		strength = 0.0
		rag = true
		getup = false

# ---------------------------------------------------------------- drawing
# Art: "Stickman - Action Pack (free)" by stableimage (art/STICKMAN_PACK_LICENCE.txt).
# The pack's own parts, its own skeleton and its own animation are the character.
# Nothing of the old drawn figure is left: the solver moves their joints, and the
# sprites hang off those joints at the pack's own scale, so a limb that lags or
# overshoots swings the art with it.

const TILE := {
	"head": Rect2(0.0, 0.0, 50.0, 50.0),
	"body": Rect2(16.0, 50.0, 16.0, 57.0),
	"arm": Rect2(0.0, 50.0, 16.0, 63.0),
	"leg": Rect2(50.0, 0.0, 16.0, 72.0),
}
# where the joint sits inside each tile: the pivot is at the bottom of the art,
# so a sprite runs from its joint toward the far joint
const PIVOT := {
	"head": Vector2(25.0, 44.1),
	"body": Vector2(7.75, 49.1),
	"arm": Vector2(7.75, 55.1),
	"leg": Vector2(7.75, 64.5),
}

func _ready() -> void:
	_atlas = load("res://art/stickman_atlas.png")
	if _atlas == null:
		return
	var img: Image = _atlas.get_image()
	if img == null:
		return
	img = img.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	# one flat colour: keep the alpha mask, throw the pack's own blue away
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, img.get_pixel(x, y).a))
	_flat = ImageTexture.create_from_image(img)
	_measure_pack()

# read the rig off their own rest pose: bone lengths, ground line, scale
func _measure_pack() -> void:
	var J: Dictionary = _pack_joints("walk", 0.0)
	if J.is_empty():
		return
	_rest = J
	_rest_hips = J["hips"]
	_floor_y = ((J["an0"] as Vector2).y + (J["an1"] as Vector2).y) * 0.5
	var top: float = (J["head"] as Vector2).y - PACK_HEAD_R
	pack_k = HEIGHT_PX / maxf(1.0, _floor_y - top)
	head_r = PACK_HEAD_R * pack_k
	var k: float = pack_k
	var neck: Vector2 = ((J["sh0"] as Vector2) + (J["sh1"] as Vector2)) * 0.5
	BONES = [
		[0, 1, ((J["head"] as Vector2) - neck).length() * k],
		[1, 2, (neck - (J["hips"] as Vector2)).length() * k],
		[2, 3, ((J["hp0"] as Vector2) - (J["kn0"] as Vector2)).length() * k],
		[3, 4, ((J["kn0"] as Vector2) - (J["an0"] as Vector2)).length() * k],
		[2, 5, ((J["hp1"] as Vector2) - (J["kn1"] as Vector2)).length() * k],
		[5, 6, ((J["kn1"] as Vector2) - (J["an1"] as Vector2)).length() * k],
		[1, 7, (neck - (J["el0"] as Vector2)).length() * k],
		[7, 8, ((J["el0"] as Vector2) - (J["hd0"] as Vector2)).length() * k],
		[1, 9, (neck - (J["el1"] as Vector2)).length() * k],
		[9, 10, ((J["el1"] as Vector2) - (J["hd1"] as Vector2)).length() * k],
	]
	# joint limits keep the same fractions of the limb they guard, so they fold
	# at the same places on a longer or shorter skeleton
	var leg: float = BONES[2][2] + BONES[3][2]
	var arm: float = BONES[6][2] + BONES[7][2]
	var tor: float = BONES[0][2] + BONES[1][2]
	LIMITS = [[2, 4, leg * 0.60], [2, 6, leg * 0.60], [1, 8, arm * 0.62],
		[1, 10, arm * 0.62], [0, 2, tor * 0.72], [8, 10, 13.0]]

func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 24.0, Color(0.04, 0.07, 0.11, 0.18))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _flat == null or pts.size() != N:
		return
	var lp: Array = []
	for i in N:
		lp.append(to_local(pts[i]))
	var col: Color = Color("#ffffff") if flash > 0.0 else accent
	# the rim is a ring of copies of the same silhouette stamped before the fill,
	# so it follows the body exactly and the fill covers every interior seam
	if outline_px > 0.0:
		var z: float = get_global_transform_with_canvas().get_scale().x
		var ol: float = outline_px / maxf(0.05, z)
		for i in OUTLINE_STEPS:
			var oa: float = TAU * float(i) / float(OUTLINE_STEPS)
			_parts(lp, outline_col, Vector2(cos(oa), sin(oa)) * ol)
	_parts(lp, col, Vector2.ZERO)
	if show_health:
		_health(lp[0])

# the whole fighter in one colour, moved by off: called once per rim stamp and
# once for the real fill
func _parts(lp: Array, col: Color, off: Vector2) -> void:
	# torso: their two body tiles stacked up the hips-to-shoulder bone
	var pel: Vector2 = lp[2] + off
	var nk: Vector2 = lp[1] + off
	var mid: Vector2 = pel.lerp(nk, 0.49)
	_part_span("body", pel, mid, col)
	_part_span("body", mid, nk, col)
	# legs
	_part_span("leg", pel, lp[3] + off, col)
	_part_span("leg", lp[3] + off, lp[4] + off, col)
	_part_span("leg", pel, lp[5] + off, col)
	_part_span("leg", lp[5] + off, lp[6] + off, col)
	# arms, off the shoulder point at the top of the torso
	_part_span("arm", nk, lp[7] + off, col)
	_part_span("arm", lp[7] + off, lp[8] + off, col)
	_part_span("arm", nk, lp[9] + off, col)
	_part_span("arm", lp[9] + off, lp[10] + off, col)
	# head: a plain circle, centred on the head point
	var hd: Vector2 = lp[0] + off
	var hv: Vector2 = hd - nk
	var ang: float = 0.0 if hv.length() < 0.5 else atan2(hv.x, -hv.y)
	var r: Rect2 = TILE["head"]
	draw_set_transform(hd, ang, Vector2(pack_k, pack_k))
	draw_texture_rect_region(_flat, Rect2(-r.size * 0.5, r.size), r, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# one pack sprite: pivot on joint a, running toward joint b, at the pack's own
# scale. The solver only turns the art, it never stretches it.
# a limb sprite is drawn from its joint along its bone, scaled so the art spans
# exactly that bone. before this the art kept a fixed size while the bone could
# be a little longer, so the silhouette stopped matching the skeleton: the figure
# read as stretched while walking and the flop pulled limbs past their own length
func _part_span(tile: String, a: Vector2, b: Vector2, col: Color) -> void:
	var d: Vector2 = b - a
	var ln: float = d.length()
	if ln < 0.4:
		return
	var r: Rect2 = TILE[tile]
	var pv: Vector2 = PIVOT[tile]
	var art: float = float(PACK_EXT.get(tile, 0.0)) * pack_k
	var sl: float = 1.0 if art < 1.0 else clampf(ln / art, 0.55, 1.6)
	draw_set_transform(a, atan2(d.x, -d.y), Vector2(pack_k, pack_k * sl))
	draw_texture_rect_region(_flat, Rect2(-pv.x, -pv.y, r.size.x, r.size.y), r, col)

func _part(tile: String, a: Vector2, b: Vector2, col: Color) -> void:
	var d: Vector2 = b - a
	if d.length() < 0.4:
		return
	var r: Rect2 = TILE[tile]
	var pv: Vector2 = PIVOT[tile]
	draw_set_transform(a, atan2(d.x, -d.y), Vector2(pack_k, pack_k))
	draw_texture_rect_region(_flat, Rect2(-pv.x, -pv.y, r.size.x, r.size.y), r, col)

func _health(head: Vector2) -> void:
	var w := 54.0
	var h := 7.0
	var pos := head + Vector2(-w * 0.5, -head_r - 15.0)
	# short connector so the bar reads as part of him
	var mid: Vector2 = pos + Vector2(w * 0.5, h)
	draw_line(head + Vector2(0.0, -head_r * 0.7), mid + Vector2(0.0, 2.0), INK, 3.0, true)
	draw_rect(Rect2(mid.x - 4.0, mid.y - 1.0, 8.0, 4.0), INK)
	draw_rect(Rect2(pos - Vector2(3, 3), Vector2(w + 6, h + 6)), INK)
	draw_rect(Rect2(pos - Vector2(1, 1), Vector2(w + 2, h + 2)), Color("#ffffff"))
	draw_rect(Rect2(pos, Vector2(w, h)), Color("#223038"))
	draw_rect(Rect2(pos, Vector2(w * clampf(health / 100.0, 0.0, 1.0), h)), accent)
