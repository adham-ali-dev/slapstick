extends Node2D

const W := 960.0
const H := 540.0
const GROUND := Rect2(40, 430, 880, 60)
const INK := Color("#16222b")

var MAPS: Array = []

const THEMES := [
	{"key": "field", "name": "MEADOW FIELD", "tag": "grass, bushes and spring boards",
		"g": "g_mid", "p": "h_mid", "w": "cliff_l", "bg": "bg", "sky": Color("#2f7fd0"),
		"portal": Color("#b06bff"), "lift": Color("#9af2ff")},
	{"key": "factory", "name": "RUST FACTORY", "tag": "steel floors and acid pits",
		"g": "fac_g", "p": "fac_p", "w": "fac_w", "bg": "", "sky": Color("#1b2433"),
		"portal": Color("#57e0ff"), "lift": Color("#8ff0ff")},
	{"key": "cave", "name": "DEEP CAVE", "tag": "damp rock and glowing stone",
		"g": "cav_g.svg", "p": "cav_g.svg", "w": "cav_g.svg", "bg": "cav_bg.svg", "sky": Color("#151b2e"),
		"portal": Color("#7dffb0"), "lift": Color("#b6ffe0")},
	{"key": "graveyard", "name": "OLD GRAVEYARD", "tag": "tombstones and cold ground",
		"g": "grav_g", "p": "grav_p", "w": "grav_w", "bg": "grav_bg", "sky": Color("#2b2f45"),
		"portal": Color("#c9a3ff"), "lift": Color("#d8e6ff")},
	{"key": "desert", "name": "DUNE FLATS", "tag": "hot sand and broken stone",
		"g": "des_g", "p": "des_p", "w": "des_w", "bg": "des_bg", "sky": Color("#e8a45c"),
		"portal": Color("#ffd166"), "lift": Color("#ffe9b0")},
	{"key": "snow", "name": "FROST RIDGE", "tag": "snow banks and thin ice",
		"g": "snow_g", "p": "snow_p", "w": "snow_w", "bg": "snow_bg", "sky": Color("#9fc6e8"),
		"portal": Color("#9ad8ff"), "lift": Color("#e6f6ff")},
]

func _build_maps() -> void:
	MAPS.clear()
	for ti in THEMES.size():
		var th: Dictionary = THEMES[ti]
		var k: int = ti % 3
		var heights := [352.0, 268.0, 178.0]
		var plats: Array = []
		var xs := [120.0, 470.0, 840.0, 1180.0, 1500.0]
		for pi in xs.size():
			var lvl: int = (pi + k) % 3
			plats.append(Rect2(xs[pi] + float(k) * 14.0, heights[lvl], 200.0, 30.0))
		# the lift gets its own clear column: no platform between 640 and 780
		plats.append(Rect2(640.0, 300.0, 90.0, 26.0))
		plats.append(Rect2(1560.0, 300.0, 150.0, 26.0))
		var lift_rect := Rect2(880.0, 150.0, 76.0, 280.0)
		var props: Array = [
			{"kind": "bounce", "rect": Rect2(300.0, 424.0, 160.0, 14.0)},
			{"kind": "spikes", "rect": Rect2(1030.0 + float(k) * 40.0, 418.0, 150.0, 14.0)},
			{"kind": "lift", "rect": lift_rect},
			{"kind": "portal", "rect": Rect2(200.0, 352.0, 46.0, 74.0), "link": 1},
			{"kind": "portal", "rect": Rect2(1650.0, 226.0, 46.0, 74.0), "link": 0},
		]
		MAPS.append({
			"name": th["name"], "tag": th["tag"], "art": true, "theme": th,
			"sky": [th["sky"], th["sky"].lightened(0.30)],
			"hill": [Color("#9fd3b6"), Color("#3f9a68"), Color("#226b47")],
			"slab": Color("#1f6f8b"), "top": Color("#9af2ff"), "under": Color("#0d3a4a"),
			"arena": Rect2(0, 0, 1920, 540),
			"ground": Rect2(40, 430, 1840, 60),
			"plats": plats, "props": props,
		})
	_build_cave()

# the cave ledges draw rock that reaches past the logical rectangle; the
# collision is extended out to those edges so what he sees is what he stands on
func _rock_extent(r: Rect2, seed: int) -> Vector2:
	var cw: float = 30.0
	var mn: float = r.position.x - 6.0
	var mx: float = r.end.x + 6.0
	var n: int = int(ceil((r.size.x + 40.0) / cw))
	for row in 2:
		for i in n:
			var dw: float = cw + 4.0 + float((i * 3 + row + seed) % 3) * 5.0
			var dx: float = r.position.x - 14.0 + float(i) * (cw - 2.0) + (0.0 if row == 0 else 11.0)
			mn = minf(mn, dx)
			mx = maxf(mx, dx + dw)
	return Vector2(mn, mx)

func _build_cave() -> void:
	var th: Dictionary = THEMES[2]
	# built at the fighter's scale, not the old 122 px one: every ledge sits 220 px
	# above the floor, which is more than his 178 px capsule, so he can walk under
	# all of them, and less than his jump, so he can stand on any of them. gaps are
	# 200 px, inside his 280 px jump range, and the arena is wider and taller than
	# the screen so nothing runs off the edge of the frame.
	var plats: Array = [
		Rect2(200.0, 300.0, 210.0, 30.0),
		Rect2(610.0, 300.0, 210.0, 30.0),
		Rect2(1020.0, 300.0, 210.0, 30.0),
		Rect2(1430.0, 300.0, 210.0, 30.0),
		Rect2(1840.0, 300.0, 210.0, 30.0),
		Rect2(2250.0, 300.0, 210.0, 30.0),
	]
	var crystals: Array = []
	for i2 in plats.size():
		var p2: Rect2 = plats[i2]
		crystals.append(Vector2(p2.position.x + 52.0, p2.position.y + 26.0))
		if i2 % 2 == 1:
			crystals.append(Vector2(p2.position.x + 146.0, p2.position.y + 34.0))

	var props: Array = [
		{"kind": "bounce", "rect": Rect2(470.0, 506.0, 90.0, 14.0)},
		{"kind": "bounce", "rect": Rect2(1600.0, 506.0, 90.0, 14.0)},
		{"kind": "spikes", "rect": Rect2(1250.0, 506.0, 120.0, 14.0)},
		{"kind": "conveyor", "rect": Rect2(1060.0, 300.0, 160.0, 16.0), "dir": -1.0},
		{"kind": "portal", "rect": Rect2(240.0, 226.0, 46.0, 74.0), "link": 1},
		{"kind": "portal", "rect": Rect2(2380.0, 446.0, 46.0, 74.0), "link": 0},
	]
	var coll: Array = []
	for i3 in plats.size():
		var p3: Rect2 = plats[i3]
		var ex: Vector2 = _rock_extent(p3, i3 + 1)
		coll.append(Rect2(ex.x, p3.position.y, ex.y - ex.x, p3.size.y))
	MAPS[2] = {
		"name": "DEEP CAVE", "tag": "a cave arena, lit by crystals", "art": true, "theme": th,
		"sky": [Color("#0a0f1e"), Color("#141c33")],
		"hill": [Color("#9fd3b6"), Color("#3f9a68"), Color("#226b47")],
		"slab": Color("#4e565d"), "top": Color("#d9e0e2"), "under": Color("#20262b"),
		"haz": Color("#a9dcef"), "cavetiles": true,
		"arena": Rect2(0, 0, 2560, 620),
		"ground": Rect2(70, 520, 2420, 100),
		"plats": plats, "coll": coll, "crystals": crystals, "props": props,
	}
	_build_sky()


# the flat look: every block is two solid colours with rounded ends, the floor
# square ended, one straight accent line under each cap. no tile texture and no
# pattern anywhere, and the background is a single flat colour.
func _draw_pack(m: Dictionary, a: Rect2, g: Rect2) -> void:
	var pk: Dictionary = m["pack"]
	draw_rect(Rect2(a.position.x - 800.0, a.position.y - 700.0, a.size.x + 1600.0, a.size.y + 1400.0), Color(pk["base"]))
	var caph: float = float(pk.get("caph", 11.0))
	_solid_slab(g, caph, pk, false)
	for pl in m["plats"]:
		_solid_slab(pl, minf(caph, pl.size.y * 0.5), pk, true)

func _solid_slab(r: Rect2, caph: float, pk: Dictionary, rounded: bool) -> void:
	var rad: int = int(minf(9.0, r.size.y * 0.45)) if rounded else 0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(pk["cap"])
	sb.corner_radius_top_left = rad
	sb.corner_radius_top_right = rad
	sb.corner_radius_bottom_left = rad
	sb.corner_radius_bottom_right = rad
	draw_style_box(sb, r)
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(pk["body"])
	sb2.corner_radius_bottom_left = rad
	sb2.corner_radius_bottom_right = rad
	draw_style_box(sb2, Rect2(r.position.x, r.position.y + caph, r.size.x, maxf(r.size.y - caph, 1.0)))
	if pk.has("accent"):
		var sb3 := StyleBoxFlat.new()
		sb3.bg_color = Color(pk["accent"])
		draw_style_box(sb3, Rect2(r.position.x + 3.0, r.position.y + caph - 2.0, maxf(r.size.x - 6.0, 1.0), 3.0))

# the wide arena: Kenney's sample panel as a 1280 module plus a mirrored copy of
# itself across 2560, so it reads as one continuous deck instead of a repeated
# level. his blocks and his palette; the repetition is ours.
func _build_sky() -> void:
	var plats: Array = [
		Rect2(0.0, 434.0, 120.0, 34.0),
		Rect2(120.0, 312.0, 396.0, 40.0),
		Rect2(784.0, 300.0, 259.0, 40.0),
		Rect2(1080.0, 448.0, 120.0, 34.0),
		Rect2(2440.0, 434.0, 120.0, 34.0),
		Rect2(2044.0, 312.0, 396.0, 40.0),
		Rect2(1517.0, 300.0, 259.0, 40.0),
		Rect2(1360.0, 448.0, 120.0, 34.0)
	]
	var props: Array = [
		{"kind": "bounce", "rect": Rect2(540.0, 506.0, 90.0, 14.0)},
		{"kind": "spikes", "rect": Rect2(1090.0, 434.0, 100.0, 14.0)},
		{"kind": "conveyor", "rect": Rect2(150.0, 296.0, 160.0, 16.0), "dir": -1.0},
		{"kind": "portal", "rect": Rect2(40.0, 360.0, 46.0, 74.0), "link": 1},
		{"kind": "portal", "rect": Rect2(860.0, 226.0, 46.0, 74.0), "link": 0},
		{"kind": "bounce", "rect": Rect2(1930.0, 506.0, 90.0, 14.0)},
		{"kind": "spikes", "rect": Rect2(1370.0, 434.0, 100.0, 14.0)},
		{"kind": "conveyor", "rect": Rect2(2250.0, 296.0, 160.0, 16.0), "dir": 1.0},
		{"kind": "portal", "rect": Rect2(2474.0, 360.0, 46.0, 74.0), "link": 1},
		{"kind": "portal", "rect": Rect2(1654.0, 226.0, 46.0, 74.0), "link": 0},
	]
	var crystals: Array = [Vector2(230.0, 282.0), Vector2(900.0, 270.0), Vector2(700.0, 490.0), Vector2(2330.0, 282.0), Vector2(1660.0, 270.0), Vector2(1860.0, 490.0)]
	MAPS.append({
		"name": "SKY DECK", "tag": "a wide deck under a bright sky", "art": true,
		"opening": true,
		"sky": [Color("#a9c9dd"), Color("#a9c9dd")],
		"hill": [Color("#9fd3b6"), Color("#3f9a68"), Color("#226b47")],
		"slab": Color("#2c545f"), "top": Color("#bbdc2f"), "under": Color("#67bd39"),
		"haz": Color("#a9c9dd"),
		"arena": Rect2(0.0, 0.0, 2560.0, 700.0),
		"ground": Rect2(0.0, 520.0, 2560.0, 90.0),
		"plats": plats, "crystals": crystals, "props": props,
		"pack": {"base": "#a9c9dd", "cap": "#2c545f", "body": "#67bd39", "accent": "#bbdc2f",
			"haz": "#bbdc2f", "caph": 11.0, "solid": true},
	})

var map_index := 0
var _moving_body: StaticBody2D = null
var _moving_cfg: Dictionary = {}
var t := 0.0
var _sky: GradientTexture2D
# flat-shape map look (the map art direction): "ice", "ember" or "dusk"
var LOOK := "ember"
var _look_sky: GradientTexture2D = null
var _look_sky_key := ""
var _tex := {}
var art_style := false
var pad_hit := {}

func press_pad(r: Rect2) -> void:
	pad_hit[r.position.x] = 0.0

func _ready() -> void:
	_build_maps()
	build(0)

func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var path: String = "res://art/%s" % n
		if not n.contains("."):
			path = "res://art/%s.png" % n
		_tex[n] = load(path)
	return _tex[n]

func build(idx: int) -> void:
	map_index = idx
	art_style = MAPS[map_index].get("art", false)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var m: Dictionary = MAPS[map_index]
	var g := Gradient.new()
	g.set_color(0, m["sky"][0])
	g.set_color(1, m["sky"][1])
	_sky = GradientTexture2D.new()
	_sky.gradient = g
	_sky.width = 8
	_sky.height = 256
	_sky.fill_from = Vector2(0, 0)
	_sky.fill_to = Vector2(0, 1)
	_add_solid(ground_rect())
	for p in m.get("coll", m["plats"]):
		_add_solid(p)
	_moving_body = null
	_moving_cfg = {}
	for pr in m["props"]:
		if pr["kind"] == "moving":
			_moving_body = _add_solid(pr["rect"])
			_moving_cfg = pr
	queue_redraw()

func arena() -> Rect2:
	return MAPS[map_index].get("arena", Rect2(0, 0, W, H))

func ground_rect() -> Rect2:
	return MAPS[map_index].get("ground", GROUND)

func sky_tex() -> GradientTexture2D:
	return _sky

func _add_solid(r: Rect2) -> StaticBody2D:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = r.size
	cs.shape = sh
	cs.position = r.position + r.size * 0.5
	b.add_child(cs)
	add_child(b)
	return b

func _physics_process(delta: float) -> void:
	t += delta
	for k in pad_hit.keys():
		pad_hit[k] = float(pad_hit[k]) + delta
		if float(pad_hit[k]) > 1.2:
			pad_hit.erase(k)
	if _moving_body and not _moving_cfg.is_empty():
		_moving_body.position.y = sin(t * _moving_cfg["speed"]) * _moving_cfg["amp"]
	queue_redraw()

func props_now() -> Array:
	var out: Array = []
	for pr in MAPS[map_index]["props"]:
		var r: Rect2 = pr["rect"]
		if pr["kind"] == "moving":
			r.position.y += sin(t * pr["speed"]) * pr["amp"]
		out.append({"kind": pr["kind"], "rect": r, "dir": pr.get("dir", 1.0), "link": pr.get("link", 0)})
	return out

func solids() -> Array:
	var out: Array = [ground_rect()]
	var m: Dictionary = MAPS[map_index]
	for p in m.get("coll", m["plats"]):
		out.append(p)
	for pr in props_now():
		if pr["kind"] == "moving":
			out.append(pr["rect"])
	return out

func map_name() -> String:
	return MAPS[map_index]["name"]

func _tf(pts: Array, sx: float, gy: float, off: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for pt in pts:
		out.append(Vector2(pt.x * sx + off.x, pt.y + gy + off.y))
	return out

func _draw_art(m: Dictionary, a: Rect2, g: Rect2) -> void:
	if m.has("pack"):
		_draw_pack(m, a, g)
		return
	if m.get("cavetiles", false):
		_draw_flat(m, a, g, _pal(LOOK))
		return
	var th: Dictionary = m.get("theme", {})
	var t_g: String = th.get("g", "g_mid")
	var t_p: String = th.get("p", "h_mid")
	var t_w: String = th.get("w", "cliff_l")
	var t_bg: String = th.get("bg", "bg")
	if t_bg == "":
		draw_rect(Rect2(a.position.x - 400.0, a.position.y - 400.0, a.size.x + 800.0, a.size.y + 800.0), th.get("sky", Color("#2f7fd0")))
	else:
		_draw_bg(t_bg, th, a)
	_draw_ground_walls(m, a, g, t_g, t_w, t_p)

func _draw_cave(m: Dictionary, a: Rect2, g: Rect2) -> void:
	var area := Rect2(a.position.x - 200.0, a.position.y - 200.0, a.size.x + 400.0, a.size.y + 400.0)
	draw_rect(area, Color("#0a1424"))
	var bgt: Texture2D = tex("cave_pwl.png")
	var bsz: Vector2 = bgt.get_size()
	var bgy: float = a.position.y - (bsz.y - a.size.y) * 0.5
	draw_texture_rect(bgt, Rect2(a.position.x, bgy, bsz.x, bsz.y), false)
	var wp: Texture2D = tex("cav_wall.svg")
	var ww: float = 260.0
	var wh: float = ww * float(wp.get_height()) / maxf(float(wp.get_width()), 1.0)
	var y: float = g.position.y + 40.0
	while y > a.position.y - 120.0:
		draw_texture_rect(wp, Rect2(a.position.x - 100.0, y - wh, ww, wh), false)
		draw_texture_rect(wp, Rect2(a.end.x - ww + 100.0, y - wh, ww, wh), false)
		y -= wh * 0.84
	# rock ledges built from the Kenney stone pieces: pale uneven top, dark body,
	# chunky rock underside. collision is untouched - this is drawing only.
	_cave_ledge(g, 0)
	for i3 in m["plats"].size():
		_cave_ledge(m["plats"][i3], i3 + 1)

func _draw_bg(t_bg: String, th: Dictionary, a: Rect2) -> void:
	var bgt: Texture2D = tex(t_bg)
	var tw2: float = float(bgt.get_width())
	var th2: float = float(bgt.get_height())
	var band: float = tw2 * (a.size.y / a.size.x)
	if band > th2:
		band = th2
	var sy: float = (th2 - band) * 0.55
	var src := Rect2(0.0, sy, tw2, band)
	draw_rect(Rect2(a.position.x - 400.0, a.position.y - 400.0, a.size.x + 800.0, a.size.y + 800.0), th.get("sky", Color("#2f7fd0")))
	draw_texture_rect_region(bgt, Rect2(a.position.x, a.position.y, a.size.x, a.size.y), src)

func _draw_ground_walls(m: Dictionary, a: Rect2, g: Rect2, t_g: String, t_w: String, t_p: String) -> void:
	var tw: float = 120.0
	var cols: int = int(ceil(g.size.x / tw)) + 2
	for i in cols:
		var x: float = g.position.x - tw + i * tw
		draw_texture_rect(tex(t_g), Rect2(x, g.position.y, tw + 1.0, a.end.y - g.position.y + 8.0), false)
	if m.has("haz"):
		_cave_wall(a, g)
	else:
		var wy: float = g.position.y
		while wy > a.position.y - 130.0:
			draw_texture_rect(tex(t_w), Rect2(a.position.x - 6.0, wy - 130.0, 130.0, 132.0), false)
			draw_texture_rect(tex(t_w), Rect2(a.end.x - 124.0, wy - 130.0, 130.0, 132.0), false)
			wy -= 130.0
		draw_rect(Rect2(a.position.x - 6.0, a.position.y - 40.0, 130.0, g.position.y - a.position.y + 40.0), Color(0, 0, 0, 0.18))
		draw_rect(Rect2(a.end.x - 124.0, a.position.y - 40.0, 130.0, g.position.y - a.position.y + 40.0), Color(0, 0, 0, 0.18))
	if not m.has("haz"):
		for p in m["plats"]:
			_plat_art(p, t_p)

func _cave_wall(a: Rect2, g: Rect2) -> void:
	var w: float = 136.0
	var top: float = a.position.y - 80.0
	var hh: float = g.position.y - top + 80.0
	for side in 2:
		var x0: float = a.position.x - 6.0 if side == 0 else a.end.x - w + 6.0
		draw_rect(Rect2(x0, top, w, hh), Color("#141d28"))
		var row: int = 0
		var y: float = top
		while y < top + hh:
			var bw: float = 52.0 + float((row * 29) % 46)
			var bx: float = x0 if side == 0 else x0 + w - bw
			draw_rect(Rect2(bx, y, bw, 62.0), Color("#1d2b38"))
			draw_rect(Rect2(bx + 6.0, y + 8.0, bw - 14.0, 22.0), Color("#263a4a"))
			y += 64.0
			row += 1
		var rim_x: float = a.position.x - 6.0 if side == 0 else a.end.x - 2.0
		draw_rect(Rect2(rim_x, top, 8.0, hh), Color("#3d6377"))
		draw_rect(Rect2(rim_x, top, 3.0, hh), Color("#6f9fb0"))

func _crystal_colour(y: float, a: Rect2) -> Color:
	var f: float = clampf((y - a.position.y) / maxf(a.size.y, 1.0), 0.0, 1.0)
	var low := Color("#57e0ff")
	var mid := Color("#b06bff")
	var top := Color("#ffd166")
	if f < 0.5:
		return low.lerp(mid, f * 2.0)
	return mid.lerp(top, (f - 0.5) * 2.0)

func _draw_crystals(m: Dictionary, a: Rect2) -> void:
	draw_rect(Rect2(a.position.x - 500.0, a.position.y - 500.0, a.size.x + 1000.0, a.size.y + 1000.0), Color(0.02, 0.03, 0.07, 0.52))
	for c in m["crystals"]:
		var col: Color = _crystal_colour(c.y, a)
		var pulse: float = 0.5 + 0.5 * sin(t * 1.6 + c.y * 0.01)
		for ring in 4:
			var rr: float = 44.0 + float(ring) * 26.0 + pulse * 5.0
			draw_circle(c, rr, Color(col.r, col.g, col.b, 0.13 - float(ring) * 0.026))
		draw_circle(c, 22.0 + pulse * 3.0, Color(col.r, col.g, col.b, 0.34))
		_shard(c, 46.0, col, 0.0)
		_shard(c + Vector2(-26.0, 12.0), 28.0, col.darkened(0.18), -0.22)
		_shard(c + Vector2(26.0, 14.0), 24.0, col.darkened(0.26), 0.20)

func _shard(base: Vector2, h: float, col: Color, tilt: float) -> void:
	var tip: Vector2 = base + Vector2(sin(tilt) * h * 0.42, -h)
	var l: Vector2 = base + Vector2(-h * 0.26 + sin(tilt) * h * 0.10, 0.0)
	var r: Vector2 = base + Vector2(h * 0.26 + sin(tilt) * h * 0.10, 0.0)
	var mid: Vector2 = base + Vector2(0.0, -h * 0.34)
	draw_colored_polygon(PackedVector2Array([l, tip, r]), col)
	draw_colored_polygon(PackedVector2Array([l, tip, mid]), col.lightened(0.42))
	draw_polyline(PackedVector2Array([l, tip, r, l]), Color(1, 1, 1, 0.75), 2.0)
	draw_circle(tip, 3.0, Color(1, 1, 1, 0.9))

func _plat_art(p: Rect2, t_p: String) -> void:
	var h: float = p.size.y + 10.0
	var cols: int = maxi(1, int(round(p.size.x / (h * 1.6))))
	var tw: float = p.size.x / float(cols)
	for i in cols:
		draw_texture_rect(tex(t_p), Rect2(p.position.x + i * tw, p.position.y - 3.0, tw + 1.0, h), false)

func _draw() -> void:
	var m: Dictionary = MAPS[map_index]
	var a: Rect2 = arena()
	var g: Rect2 = ground_rect()
	if art_style:
		_draw_art(m, a, g)
		for pr in props_now():
			_prop_look(pr, _pal(LOOK))
		return
	var sx: float = a.size.x / W
	var gy: float = g.position.y - GROUND.position.y
	# sky: gradient over the arena, flat continuation outside it
	draw_rect(Rect2(a.position.x - 4000.0, a.position.y - 4000.0, a.size.x + 8000.0, 4000.0), m["sky"][0])
	draw_rect(Rect2(a.position.x - 4000.0, a.position.y + a.size.y, a.size.x + 8000.0, 4000.0), m["sky"][1])
	draw_texture_rect(_sky, Rect2(a.position.x - 4000.0, a.position.y, 4000.0, a.size.y), false)
	draw_texture_rect(_sky, Rect2(a.position.x + a.size.x, a.position.y, 4000.0, a.size.y), false)
	draw_texture_rect(_sky, a, false)
	if m.get("walls", false):
		_slab(Rect2(a.position.x - 46.0, a.position.y - 60.0, 46.0, a.size.y + 60.0), m["slab"], m["top"], m["under"])
		_slab(Rect2(a.position.x + a.size.x, a.position.y - 60.0, 46.0, a.size.y + 60.0), m["slab"], m["top"], m["under"])
	var tiles: int = maxi(1, int(round(a.size.x / W)))
	var tw: float = a.size.x / float(tiles)
	var tsx: float = tw / W
	var ridge := [
		[Vector2(-20, 430), Vector2(90, 300), Vector2(210, 372), Vector2(340, 280),
			Vector2(470, 366), Vector2(610, 288), Vector2(740, 370), Vector2(860, 300),
			Vector2(980, 360), Vector2(980, 430)],
		[Vector2(-20, 430), Vector2(60, 356), Vector2(180, 400), Vector2(300, 340),
			Vector2(430, 404), Vector2(560, 348), Vector2(700, 402), Vector2(830, 352),
			Vector2(980, 398), Vector2(980, 430)],
		[Vector2(-20, 430), Vector2(80, 400), Vector2(200, 424), Vector2(330, 392),
			Vector2(460, 428), Vector2(600, 396), Vector2(730, 426), Vector2(860, 398),
			Vector2(980, 422), Vector2(980, 430)]
	]
	for k in tiles:
		var off := Vector2(a.position.x + float(k) * tw, 0.0)
		for li in 3:
			draw_colored_polygon(_tf(ridge[li], tsx, gy, off), m["hill"][li])
	_slab(g, m["slab"], m["top"], m["under"])
	for p in m["plats"]:
		_slab(p, m["slab"], m["top"], m["under"])
	for pr in props_now():
		_prop(pr)

func _slab(r: Rect2, col: Color, top: Color, under: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(14, 12), r.size), Color(0.05, 0.09, 0.14, 0.16))
	draw_rect(Rect2(r.position - Vector2(4, 4), r.size + Vector2(8, 8)), INK)
	draw_rect(r, col)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 12), Vector2(r.size.x, 12)), under)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 9)), top)
	draw_rect(Rect2(r.position + Vector2(0, 9), Vector2(r.size.x, 3)), top.darkened(0.35))

func _cave_ledge(r: Rect2, seed: int) -> void:
	var face_m: Texture2D = tex("cave_face_m.png")
	var face_l: Texture2D = tex("cave_face_l.png")
	var face_r: Texture2D = tex("cave_face_r.png")
	var dark_l: Texture2D = tex("cave_dark_l.png")
	var dark_m: Texture2D = tex("cave_dark_m.png")
	var dark_r: Texture2D = tex("cave_dark_r.png")
	var darks: Array = [dark_m, dark_l, dark_r, dark_m, dark_l]
	var floor_mode: bool = r.size.x > 600.0
	draw_rect(Rect2(r.position.x + 10.0, r.position.y + r.size.y + 2.0, r.size.x, 22.0), Color(0.02, 0.04, 0.06, 0.24))
	if floor_mode:
		# ground mass with no bottom edge, so it reads as ground and not a beam
		draw_rect(Rect2(r.position.x - 6.0, r.position.y + 10.0, r.size.x + 12.0, 160.0), Color("#333b42"))
		draw_rect(Rect2(r.position.x - 6.0, r.position.y + 30.0, r.size.x + 12.0, 160.0), Color("#2b3238"))
	# rock body: staggered courses of the pack's rounded dark blocks
	var cw: float = 30.0
	var rows: int = 2 if not floor_mode else 2
	for row in rows:
		var n: int = int(ceil((r.size.x + 40.0) / cw))
		for i in n:
			var d: Texture2D = darks[(i + row * 2 + seed) % darks.size()]
			var dw: float = cw + 4.0 + float((i * 3 + row + seed) % 3) * 5.0
			var dh: float = dw * (0.26 + 0.10 * float((i + row * 2) % 3))
			var dx: float = r.position.x - 14.0 + float(i) * (cw - 2.0) + (0.0 if row == 0 else 11.0)
			var dy: float = r.position.y + 3.0 + float(row) * 11.0 + float((i * 5 + row * 3) % 7)
			draw_texture_rect(d, Rect2(dx, dy, dw, dh), false)
	# pale surface: a thin lit cap, ends capped by the pack corners
	var tw: float = 62.0
	var cap_h: float = 8.0
	var x2: float = r.position.x - 6.0
	var k: int = seed
	while x2 < r.end.x + 4.0:
		var w2: float = minf(tw, r.end.x + 6.0 - x2)
		var jy: float = float((k * 37) % 3) - 1.0
		var f: Texture2D = face_m
		if x2 <= r.position.x + 2.0:
			f = face_l
		elif x2 + tw >= r.end.x - 2.0:
			f = face_r
		var v: float = 0.90 + 0.05 * float((k * 3) % 3)
		draw_texture_rect_region(f, Rect2(x2, r.position.y + jy, w2, cap_h), Rect2(0.0, 0.0, minf(w2 / tw * 128.0, 128.0), 16.0), Color(v, v, v), false)
		x2 += tw
		k += 1

func _prop(pr: Dictionary) -> void:
	var r: Rect2 = pr["rect"]
	var k: String = pr["kind"]
	var cave: bool = MAPS[map_index].get("cavetiles", false)
	if cave and k == "spikes":
		var rb: Texture2D = tex("cav_rockbase.svg")
		var rw: float = r.size.x + 22.0
		var rh: float = rw * float(rb.get_height()) / maxf(float(rb.get_width()), 1.0)
		draw_texture_rect(rb, Rect2(r.position.x - 11.0, r.end.y + 5.0 - rh * 0.42, rw, rh), false)
		var reps: int = maxi(3, int(round(r.size.x / 21.0)))
		var w: float = r.size.x / float(reps)
		var hz: Color = Color("#ff6f2e")
		var by: float = r.end.y + 3.0
		for i5 in reps:
			var bx: float = r.position.x + float(i5) * w + w * 0.5
			var hh: float = 34.0 + 8.0 * float((i5 * 5) % 4)
			var half: float = w * 0.48
			var lean: float = 2.5 if i5 % 2 == 0 else -2.5
			var tip := Vector2(bx + lean, by - hh)
			var bl := Vector2(bx - half, by)
			var br := Vector2(bx + half, by)
			var mid := Vector2(bx, by - hh * 0.12)
			draw_colored_polygon(PackedVector2Array([bl, tip, br]), hz)
			draw_colored_polygon(PackedVector2Array([bl, tip, mid]), hz.lightened(0.28))
			draw_colored_polygon(PackedVector2Array([tip, mid, br]), hz.darkened(0.34))
			draw_polyline(PackedVector2Array([bl, tip, br]), Color(0.05, 0.06, 0.09, 0.95), 2.5)
			draw_line(Vector2(bx - half * 0.42, by - hh * 0.42), Vector2(bx - half * 0.12, by - hh * 0.14), Color(1.0, 0.93, 0.84, 0.55), 1.6, true)
		return
	if cave and k == "conveyor":
		var cdir: float = float(pr.get("dir", 1.0))
		var cx0: float = r.position.x
		var cx1: float = r.end.x
		var cy0: float = r.position.y
		var ch: float = r.size.y
		# housing sunk into the platform, dark lip at the surface
		draw_rect(Rect2(cx0 - 7.0, cy0 - 3.0, r.size.x + 14.0, ch + 7.0), Color("#0f161e"))
		draw_rect(Rect2(cx0, cy0, r.size.x, ch), Color("#2f3d4a"))
		draw_rect(Rect2(cx0, cy0, r.size.x, 2.5), Color("#95a9ba"))
		# tread plates sliding with the belt
		var step: float = 17.0
		var off: float = fmod(t * 58.0 * cdir, step)
		var i0: int = int(floor(-off / step)) - 1
		for i5 in range(i0, i0 + int(r.size.x / step) + 3):
			var px: float = cx0 + float(i5) * step - off
			if px < cx0 - 0.5 or px + 12.0 > cx1 + 0.5:
				continue
			draw_rect(Rect2(px, cy0 + 3.5, 12.0, ch - 5.0), Color("#465868"))
			draw_rect(Rect2(px, cy0 + 3.5, 12.0, 2.0), Color("#6d8296"))
			draw_line(Vector2(px + (0.0 if cdir > 0.0 else 2.5), cy0 + 3.5), Vector2(px + (2.5 if cdir > 0.0 else 0.0), cy0 + 3.5), Color("#a6b8c7"), 2.0)
		# one small arrow cut into the tread, low contrast
		var amx: float = cx0 + r.size.x * 0.5
		var amy: float = cy0 + ch * 0.62
		draw_colored_polygon(PackedVector2Array([
			Vector2(amx - 7.0 * cdir, amy - 5.0), Vector2(amx + 1.0 * cdir, amy),
			Vector2(amx - 7.0 * cdir, amy + 5.0)]), Color("#7d92a6"))
		# end rollers so it reads as a machine
		for ex in [cx0 - 4.0, cx1 + 4.0]:
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.66, Color("#0f161e"))
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.44, Color("#54687a"))
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.16, Color("#95a9ba"))
		return
	if cave and k == "dspikes":
		var reps4: int = 3
		var w4: float = r.size.x / float(reps4)
		for i4 in reps4:
			draw_texture_rect(tex("spike_r"), Rect2(r.position.x + i4 * w4, r.end.y - w4 * 0.80, w4, w4 * 0.80), false, Color(0.42, 0.47, 0.56))
		return
	if cave and k == "lift":
		var cx0: float = r.position.x + r.size.x * 0.5
		var sht: Texture2D = tex("cav_shaft.svg")
		var shw: float = float(sht.get_width()) * 1.15
		var shh: float = float(sht.get_height()) * 1.15
		var sy5: float = r.end.y - shh
		while sy5 > r.position.y - shh * 0.5:
			draw_texture_rect(sht, Rect2(r.position.x + r.size.x * 0.5 - shw * 0.5, sy5, shw, shh), false, Color(0.92, 0.99, 1.0, 0.60))
			sy5 -= shh * 0.86
		var smokes := ["smoke_a", "smoke_b", "smoke_c"]
		for i4 in 7:
			var f4: float = fmod(t * 0.22 + float(i4) * 0.142, 1.0)
			var sy4: float = r.end.y - f4 * r.size.y
			var sa: float = 0.20 + 0.30 * sin(f4 * PI)
			var ssz: float = 150.0 + 60.0 * sin(f4 * PI)
			draw_texture_rect(tex(smokes[i4 % 3]), Rect2(cx0 - ssz * 0.5, sy4 - ssz * 0.5, ssz, ssz), false, Color(0.85, 0.95, 1.0, sa))
		var pw4: float = r.size.x + 34.0
		var ph4: float = pw4
		draw_texture_rect(tex("wire_plat"), Rect2(cx0 - pw4 * 0.5, r.end.y - ph4 * 0.62, pw4, ph4), false)
		var wh4: float = 54.0
		draw_texture_rect(tex("wire_hook"), Rect2(cx0 - wh4 * 0.5, r.position.y - 6.0, wh4, wh4), false)
		return
	if cave and k == "portal":
		var pc2: Vector2 = r.position + r.size * 0.5
		var link2: int = int(pr.get("link", 0))
		var pcol: Color = Color("#7dffb0") if link2 == 0 else Color("#c9a3ff")
		var bob: float = sin(t * 2.2 + float(link2) * 1.7) * 4.0
		var ring_sz: float = 104.0
		draw_texture_rect(tex("ring"), Rect2(pc2.x - ring_sz * 0.5, pc2.y - ring_sz * 0.5 + bob, ring_sz, ring_sz), false, pcol)
		var sw_sz: float = 76.0
		var sw_t: String = "swirl_a" if link2 == 0 else "swirl_b"
		draw_set_transform(Vector2(pc2.x, pc2.y + bob), t * (0.9 if link2 == 0 else -0.9), Vector2(1.0, 1.0))
		draw_texture_rect(tex(sw_t), Rect2(-sw_sz * 0.5, -sw_sz * 0.5, sw_sz, sw_sz), false, Color(pcol.r, pcol.g, pcol.b, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if art_style and k == "bounce":
		var e: float = pad_hit.get(r.position.x, 99.0)
		var pname: String = "spring_blue"
		var sqz: float = 1.0
		if e < 0.09:
			sqz = 0.55 + 0.45 * (e / 0.09)
		elif e < 0.26:
			pname = "sprung_blue"
		var pt2: Texture2D = tex(pname)
		var pw: float = r.size.x
		var padh: float = pw * 0.30
		var coil_rest: float = 26.0
		var coil_h: float = coil_rest * sqz
		var base_y: float = r.end.y + 6.0
		# contact shadow so the pad sits on the ground
		draw_set_transform(Vector2(r.position.x + pw * 0.5, base_y), 0.0, Vector2(1.0, 0.30))
		draw_circle(Vector2.ZERO, pw * 0.56, Color(0.02, 0.05, 0.09, 0.55))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# chunky coil: three stacked segments that squash with the pad
		for ci in 3:
			var seg_h: float = coil_h / 3.0
			var sy: float = base_y - float(ci + 1) * seg_h
			var inset: float = pw * (0.16 + 0.03 * float(ci))
			draw_rect(Rect2(r.position.x + inset, sy, pw - inset * 2.0, seg_h * 0.92), Color("#33404f"))
			draw_rect(Rect2(r.position.x + inset, sy, pw - inset * 2.0, seg_h * 0.30), Color("#6d7f92"))
		# pad surface from the pack sprite (top band only)
		var pad_top: float = base_y - coil_h - padh
		draw_texture_rect_region(pt2, Rect2(r.position.x, pad_top, pw, padh), Rect2(0.0, 0.0, float(pt2.get_width()), float(pt2.get_height()) * 0.42))
	elif art_style and k == "spikes" and MAPS[map_index].has("haz"):
		var reps: int = maxi(2, int(round(r.size.x / 23.0)))
		var w: float = r.size.x / float(reps)
		var hz: Color = Color("#ff6f2e")
		var by: float = r.end.y + 5.0
		# dark rock base the spikes are set into
		draw_rect(Rect2(r.position.x - 5.0, by - 5.0, r.size.x + 10.0, 9.0), Color("#1b2028"))
		draw_rect(Rect2(r.position.x - 5.0, by - 5.0, r.size.x + 10.0, 3.0), Color("#333a45"))
		for i in reps:
			var bx: float = r.position.x + i * w + w * 0.5
			var hh: float = 38.0 + (7.0 if i % 2 == 0 else 0.0)
			var half: float = w * 0.47
			var lean: float = 2.5 if i % 2 == 0 else -2.5
			var tip := Vector2(bx + lean, by - hh)
			var bl := Vector2(bx - half, by)
			var br := Vector2(bx + half, by)
			draw_colored_polygon(PackedVector2Array([bl, tip, br]), hz)
			draw_colored_polygon(PackedVector2Array([bl, tip, Vector2(bx, by)]), hz.lightened(0.26))
			draw_colored_polygon(PackedVector2Array([tip, Vector2(bx, by), br]), hz.darkened(0.32))
			draw_polyline(PackedVector2Array([bl, tip, br]), Color(0.05, 0.06, 0.09, 0.95), 2.5)
			draw_line(Vector2(bx - half * 0.35, by - hh * 0.45), Vector2(bx - half * 0.1, by - hh * 0.12), Color(1.0, 0.92, 0.82, 0.55), 1.6, true)
	elif art_style and k == "spikes":
		var sh: float = 46.0
		var reps: int = maxi(1, int(round(r.size.x / sh)))
		var w: float = r.size.x / float(reps)
		for i in reps:
			draw_texture_rect(tex("spike"), Rect2(r.position.x + i * w, r.end.y + 4.0 - sh, w + 1.0, sh), false)
	elif art_style and k == "portal":
		var pc: Vector2 = r.position + r.size * 0.5
		var gl: float = 0.5 + 0.5 * sin(t * 3.4 + float(pr.get("link", 0)) * 2.0)
		var col: Color = MAPS[map_index].get("theme", {}).get("portal", Color("#b06bff"))
		var rad: float = 30.0 + gl * 2.5
		draw_circle(pc + Vector2(0, -6), rad + 9.0, Color(col.r, col.g, col.b, 0.20))
		draw_circle(pc + Vector2(0, -6), rad, col)
		draw_circle(pc + Vector2(0, -6), rad - 9.0, Color(1, 1, 1, 0.55))
		draw_circle(pc + Vector2(0, -6), rad - 17.0, Color(col.r, col.g, col.b, 0.85))
	elif k == "bounce":
		var squash: float = 0.5 + 0.5 * sin(t * 4.0)
		draw_rect(Rect2(r.position - Vector2(4, 2), r.size + Vector2(8, 8)), INK)
		draw_rect(r, Color("#5ed16b"))
		draw_rect(Rect2(r.position + Vector2(0, 4), Vector2(r.size.x, 4)), Color("#3aa84e"))
		for i in 5:
			var x: float = r.position.x + 18 + i * 38
			draw_line(Vector2(x, r.position.y + 2), Vector2(x, r.position.y - 14 - squash * 6), INK, 6.0, true)
			draw_line(Vector2(x, r.position.y + 2), Vector2(x, r.position.y - 14 - squash * 6), Color("#ffd93d"), 3.0, true)
	elif k == "spikes":
		draw_rect(Rect2(r.position - Vector2(4, 0), Vector2(r.size.x + 8, 10)), INK)
		var n: int = int(r.size.x / 26.0)
		for i in n:
			var x0: float = r.position.x + i * 26.0 + 4
			var tri := PackedVector2Array([Vector2(x0, r.position.y + 6), Vector2(x0 + 12, r.position.y - 20), Vector2(x0 + 24, r.position.y + 6)])
			draw_colored_polygon(tri, INK)
			var tri2 := PackedVector2Array([Vector2(x0 + 4, r.position.y + 4), Vector2(x0 + 12, r.position.y - 14), Vector2(x0 + 20, r.position.y + 4)])
			draw_colored_polygon(tri2, Color("#ff4d4d"))
	elif art_style and k == "conveyor":
		var cx0: float = r.position.x
		var cx1: float = r.end.x
		var cy0: float = r.position.y
		var ch: float = r.size.y
		var cdir: float = float(pr.get("dir", 1.0))
		# housing sunk into the platform: dark lip at the surface, steel body below
		draw_rect(Rect2(cx0 - 6.0, cy0 - 3.0, r.size.x + 12.0, ch + 7.0), Color("#121a23"))
		draw_rect(Rect2(cx0, cy0, r.size.x, ch), Color("#2f3d4a"))
		draw_rect(Rect2(cx0, cy0, r.size.x, 2.5), Color("#93a7b8"))
		# tread plates sliding in the belt direction
		var step: float = 17.0
		var off: float = fmod(t * 58.0 * cdir, step)
		var i0: int = int(floor(-off / step)) - 1
		for i in range(i0, i0 + int(r.size.x / step) + 3):
			var px: float = cx0 + float(i) * step - off
			if px < cx0 - 0.5 or px + 12.0 > cx1 + 0.5:
				continue
			draw_rect(Rect2(px, cy0 + 3.5, 12.0, ch - 5.0), Color("#465868"))
			draw_rect(Rect2(px, cy0 + 3.5, 12.0, 2.0), Color("#6b8095"))
			draw_line(Vector2(px, cy0 + 3.5), Vector2(px + 2.5 * cdir, cy0 + 3.5), Color("#9db0c0"), 2.0)
		# one small arrow cut into the middle of the tread, low contrast
		var amx: float = cx0 + r.size.x * 0.5
		var amy: float = cy0 + ch * 0.62
		draw_colored_polygon(PackedVector2Array([
			Vector2(amx - 7.0 * cdir, amy - 5.0), Vector2(amx + 1.0 * cdir, amy),
			Vector2(amx - 7.0 * cdir, amy + 5.0)]), Color("#7d92a6"))
		# end rollers
		for ex in [cx0 - 3.0, cx1 + 3.0]:
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.66, Color("#121a23"))
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.44, Color("#54687a"))
			draw_circle(Vector2(ex, cy0 + ch * 0.5), ch * 0.16, Color("#93a7b8"))
	elif k == "conveyor":
		draw_rect(Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 6)), INK)
		draw_rect(r, Color("#3f8cff"))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color("#bfe0ff"))
		var off: float = fmod(t * 60.0 * pr["dir"], 40.0)
		for i in int(r.size.x / 40.0) + 2:
			var x: float = r.position.x + i * 40.0 - off
			if x > r.position.x and x < r.position.x + r.size.x:
				draw_line(Vector2(x, r.position.y + 8), Vector2(x + 14, r.position.y + 8), Color("#ffffff"), 3.0, true)
	elif k == "launch":
		draw_rect(Rect2(r.position - Vector2(4, 2), r.size + Vector2(8, 8)), INK)
		draw_rect(r, Color("#ff9a3c"))
		var pulse: float = 0.5 + 0.5 * sin(t * 5.0)
		draw_rect(Rect2(r.position + Vector2(6, 3), Vector2(r.size.x - 12, 5)), Color(1, 1, 1, 0.5 + pulse * 0.5))
		for i in 3:
			var x2: float = r.position.x + r.size.x * 0.5 + (i - 1) * 22
			var h: float = 12 + pulse * 8 + i * 3
			draw_line(Vector2(x2, r.position.y - 4), Vector2(x2 + 16, r.position.y - 4 - h), INK, 5.0, true)
			draw_line(Vector2(x2, r.position.y - 4), Vector2(x2 + 16, r.position.y - 4 - h), Color("#ffd93d"), 2.0, true)
	elif k == "lift":
		var glow: float = 0.5 + 0.5 * sin(t * 2.6)
		draw_rect(r, Color(0.55, 0.93, 1.0, 0.10 + glow * 0.08))
		draw_rect(Rect2(r.position, Vector2(3, r.size.y)), Color(0.6, 0.95, 1.0, 0.55))
		draw_rect(Rect2(r.position.x + r.size.x - 3, r.position.y, 3, r.size.y), Color(0.6, 0.95, 1.0, 0.55))
		var rise: float = fmod(t * 90.0, 46.0)
		for i in 6:
			var y: float = r.end.y - i * 46.0 + rise
			if y > r.position.y and y < r.end.y:
				var cx: float = r.position.x + r.size.x * 0.5
				draw_line(Vector2(cx - 13, y + 12), Vector2(cx, y), INK, 6.0, true)
				draw_line(Vector2(cx + 13, y + 12), Vector2(cx, y), INK, 6.0, true)
				draw_line(Vector2(cx - 13, y + 12), Vector2(cx, y), Color("#9af2ff"), 3.0, true)
				draw_line(Vector2(cx + 13, y + 12), Vector2(cx, y), Color("#9af2ff"), 3.0, true)
		draw_rect(Rect2(r.position.x - 8, r.end.y - 8, r.size.x + 16, 8), INK)
		draw_rect(Rect2(r.position.x - 6, r.end.y - 8, r.size.x + 12, 5), Color("#5ed16b"))
	elif k == "portal":
		var c: Vector2 = r.position + r.size * 0.5
		var pulse2: float = 0.5 + 0.5 * sin(t * 3.4 + float(pr.get("link", 0)) * 2.0)
		draw_set_transform(c, 0.0, Vector2(1.0, 1.0))
		draw_circle(Vector2.ZERO, r.size.y * 0.52, Color("#16222b"))
		draw_circle(Vector2.ZERO, r.size.y * 0.44, Color("#b06bff"))
		draw_circle(Vector2.ZERO, r.size.y * 0.30 + pulse2 * 3.0, Color("#e6d2ff"))
		draw_circle(Vector2.ZERO, r.size.y * 0.16, Color("#ffffff"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif k == "moving":
		draw_rect(Rect2(r.position - Vector2(3, 3), r.size + Vector2(6, 6)), INK)
		draw_rect(r, Color("#5d8f9c"))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color("#ffffff"))
		draw_circle(r.position + Vector2(r.size.x * 0.5, 2), 3.0, Color("#ffd93d"))

# ===== Slapstick: flat-shape map look ("Stick Fight" direction) =====
# Drop-in drawing code for scripts/stage.gd. Two palettes: "ice" (default) and "ember".
#
# Hook points in stage.gd:
#   1. In _draw_art(): where the cave branch runs, call  _draw_flat(m, a, g, _pal(LOOK))
#      instead of _draw_cave(m, a, g).  LOOK = "ice" or "ember".
#   2. In _draw(): the props loop should call  _prop_look(pr, _pal(LOOK))
#      instead of _prop(pr).
#   3. Needs a "var t := 0.0" that ticks with delta (already exists in stage.gd) and a
#      Camera2D in the viewport for the parallax offset (the game has one).
#
# No new art files. Every shape is drawn from rects, polygons and gradients at runtime,
# so nothing is imported, nothing is licensed, and it scales with the camera zoom.

func _look_sky_tex(p: Dictionary) -> GradientTexture2D:
	var key: String = str(p["sky_a"]) + str(p["sky_b"])
	if _look_sky == null or _look_sky_key != key:
		var gr := Gradient.new()
		gr.set_color(0, p["sky_a"])
		gr.set_color(1, p["sky_b"])
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.width = 8
		gt.height = 256
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		_look_sky = gt
		_look_sky_key = key
	return _look_sky

func _pal(kind: String) -> Dictionary:
	if kind == "ember":
		return {
			"sky_a": Color("#140a10"), "sky_b": Color("#5b2419"), 
			"far": Color("#3a1713"), "mid": Color("#280e0d"), "ceil": Color("#190808"), 
			"slab": Color("#a8422b"), "cap": Color("#f6b96f"), "under": Color("#6d2a1a"), 
			"glow": Color("#ffa94d"), "dust": Color("#ffd8a8"), "haz": Color("#ffe08a")}
	if kind == "dusk":
		return {
			"sky_a": Color("#080d20"), "sky_b": Color("#1f2c52"), 
			"far": Color("#1b2747"), "mid": Color("#131b34"), "ceil": Color("#0a0f1e"), 
			"slab": Color("#43538f"), "cap": Color("#d3e2ff"), "under": Color("#26325c"), 
			"glow": Color("#8fc9ff"), "dust": Color("#d6e6ff"), "haz": Color("#ff8a63")}
	return {
		"sky_a": Color("#061019"), "sky_b": Color("#123b4a"), 
		"far": Color("#123141"), "mid": Color("#0b2130"), "ceil": Color("#050e17"), 
		"slab": Color("#2f7181"), "cap": Color("#cdeff3"), "under": Color("#164149"), 
		"glow": Color("#7ff0dc"), "dust": Color("#c6f2ff"), "haz": Color("#ff7a4d")}

func _rr(r: Rect2, col: Color, rad: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = rad
	sb.corner_radius_top_right = rad
	sb.corner_radius_bottom_left = rad
	sb.corner_radius_bottom_right = rad
	sb.anti_aliasing = true
	draw_style_box(sb, r)

func _band(x0: float, x1: float, y: float, amp: float, col: Color, sd: float) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(x0, y + 900.0))
	var x: float = x0
	var i: int = 0
	while x <= x1 + 40.0:
		var v: float = sin(float(i) * 0.63 + sd) * 0.55 + sin(float(i) * 0.27 + sd * 2.3) * 0.45
		pts.append(Vector2(x, y - amp * (0.5 + 0.5 * v)))
		x += 40.0
		i += 1
	pts.append(Vector2(x1 + 40.0, y + 900.0))
	draw_colored_polygon(pts, col)

func _ceil_band(x0: float, x1: float, y: float, amp: float, col: Color, sd: float) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(x0, y - 900.0))
	var x: float = x0
	var i: int = 0
	while x <= x1 + 40.0:
		var v: float = sin(float(i) * 0.71 + sd) * 0.55 + sin(float(i) * 0.31 + sd * 1.9) * 0.45
		pts.append(Vector2(x, y + amp * (0.5 + 0.5 * v)))
		x += 40.0
		i += 1
	pts.append(Vector2(x1 + 40.0, y - 900.0))
	draw_colored_polygon(pts, col)

func _dust(a: Rect2, col: Color, n: int, sc: float) -> void:
	for i in n:
		var rx: float = a.position.x + fposmod(float(i) * 197.3 + float(i * i) * 11.7, a.size.x)
		var ry: float = a.position.y - 220.0 + fposmod(float(i) * 83.1 + float(i * i) * 7.3, a.size.y + 440.0)
		var s: float = (0.9 + float(i % 3) * 0.9) * sc
		var al: float = 0.09 + 0.07 * float(i % 5)
		draw_circle(Vector2(rx, ry), s, Color(col, al))

func _flat_slab(r: Rect2, p: Dictionary, floor_mode: bool) -> void:
	var rad: int = 9
	var vis: Rect2 = Rect2(r.position, Vector2(r.size.x, r.size.y + (320.0 if floor_mode else 16.0)))
	_rr(Rect2(vis.position + Vector2(0, 18), vis.size), Color(0, 0, 0, 0.22), rad)
	_rr(Rect2(vis.position + Vector2(0, 9), vis.size), Color(0, 0, 0, 0.14), rad)
	_rr(vis, p["slab"], rad)
	if floor_mode:
		draw_rect(Rect2(vis.position + Vector2(0, 46.0), Vector2(vis.size.x, vis.size.y)), p["under"])
	else:
		_rr(Rect2(vis.position + Vector2(0, vis.size.y - 13.0), Vector2(vis.size.x, 13.0)), p["under"], 5)
		draw_rect(Rect2(vis.position + Vector2(3.0, 12.0), Vector2(vis.size.x - 6.0, 2.0)), Color(1, 1, 1, 0.06))
	_rr(Rect2(vis.position + Vector2(-4.0, -3.0), Vector2(vis.size.x + 8.0, 12.0)), p["cap"], 6)

func _flat_crystals(m: Dictionary, p: Dictionary) -> void:
	for c in m.get("crystals", []):
		var base: Vector2 = c
		var h: float = 44.0 + 12.0 * float(int(base.x) % 3)
		var pulse: float = 0.5 + 0.5 * sin(t * 1.7 + base.x * 0.02)
		for i in 4:
			draw_circle(Vector2(base.x, base.y - h * 0.45), (36.0 - float(i) * 7.5) * (0.92 + 0.08 * pulse), Color(p["glow"], 0.028))
		var w: float = 12.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(base.x, base.y - h), Vector2(base.x + w, base.y - h * 0.45), 
			Vector2(base.x, base.y), Vector2(base.x - w, base.y - h * 0.45)]), p["glow"])
		draw_colored_polygon(PackedVector2Array([
			Vector2(base.x, base.y - h), Vector2(base.x + w, base.y - h * 0.45), 
			Vector2(base.x, base.y - h * 0.42)]), Color(1, 1, 1, 0.5))

func _prop_look(pr: Dictionary, p: Dictionary) -> void:
	var r: Rect2 = pr["rect"]
	var k: String = pr["kind"]
	if k == "spikes":
		_rr(Rect2(r.position.x - 6.0, r.end.y - 2.0, r.size.x + 12.0, 12.0), p["under"], 4)
		var reps: int = maxi(3, int(round(r.size.x / 22.0)))
		var w: float = r.size.x / float(reps)
		var by: float = r.end.y + 2.0
		for i in reps:
			var bx: float = r.position.x + float(i) * w + w * 0.5
			var hh: float = 30.0 + 7.0 * float((i * 5) % 4)
			var half: float = w * 0.46
			var tip := Vector2(bx, by - hh)
			var bl := Vector2(bx - half, by)
			var br := Vector2(bx + half, by)
			draw_colored_polygon(PackedVector2Array([bl, tip, br]), p["haz"])
			draw_colored_polygon(PackedVector2Array([bl, tip, Vector2(bx, by)]), p["haz"].darkened(0.18))
		return
	if k == "bounce":
		var sq: float = 0.85 + 0.15 * absf(sin(t * 3.0))
		var hh2: float = r.size.y * sq
		_rr(Rect2(r.position.x, r.end.y - hh2, r.size.x, hh2), p["glow"].darkened(0.15), 5)
		_rr(Rect2(r.position.x, r.end.y - hh2, r.size.x, hh2 * 0.45), p["glow"].lightened(0.25), 4)
		draw_colored_polygon(PackedVector2Array([
			Vector2(r.position.x + r.size.x * 0.5, r.end.y - hh2 - 16.0), 
			Vector2(r.position.x + r.size.x * 0.5 + 11.0, r.end.y - hh2 - 3.0), 
			Vector2(r.position.x + r.size.x * 0.5 - 11.0, r.end.y - hh2 - 3.0)]), p["glow"].lightened(0.4))
		return
	if k == "conveyor":
		_rr(Rect2(r.position.x - 4.0, r.position.y - 3.0, r.size.x + 8.0, r.size.y + 8.0), p["under"], 5)
		_rr(r, p["slab"].lightened(0.1), 4)
		var dir: float = float(pr.get("dir", 1.0))
		var step: float = 20.0
		var off: float = fmod(t * 55.0 * dir, step)
		var i2: int = int(floor(-off / step)) - 1
		for j in range(i2, i2 + int(r.size.x / step) + 3):
			var px: float = r.position.x + float(j) * step - off
			if px < r.position.x or px + 10.0 > r.end.x:
				continue
			draw_colored_polygon(PackedVector2Array([
				Vector2(px, r.position.y + 3.0), Vector2(px + 8.0, r.position.y + r.size.y * 0.5), 
				Vector2(px, r.end.y - 3.0)]), p["cap"])
		return
	if k == "portal":
		var ctr := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5)
		var pulse2: float = 0.5 + 0.5 * sin(t * 2.2)
		for i3 in 6:
			draw_circle(ctr, (r.size.y * 0.62 - float(i3) * 4.0) * (0.95 + 0.05 * pulse2), Color(p["glow"], 0.05))
		draw_colored_polygon(PackedVector2Array([
			Vector2(ctr.x, ctr.y - r.size.y * 0.5), Vector2(ctr.x + r.size.x * 0.42, ctr.y), 
			Vector2(ctr.x, ctr.y + r.size.y * 0.5), Vector2(ctr.x - r.size.x * 0.42, ctr.y)]), p["glow"])
		return
	_prop(pr)

func _stalactites(a: Rect2, y: float, col: Color, sd: float, n: int, off: float) -> void:
	for i in n:
		var x: float = a.position.x - 1500.0 + fposmod(float(i) * 157.3 + sd * 113.0, a.size.x + 3000.0) + off
		var w: float = 26.0 + fposmod(float(i) * 41.7, 46.0)
		var h: float = 40.0 + fposmod(float(i) * 67.9, 130.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - w * 0.5, y - 40.0), Vector2(x + w * 0.5, y - 40.0), 
			Vector2(x + w * 0.16, y + h * 0.5), Vector2(x, y + h)]), col)

func _draw_flat(m: Dictionary, a: Rect2, g: Rect2, p: Dictionary) -> void:
	var cam := get_viewport().get_camera_2d()
	var cx: float = a.position.x + a.size.x * 0.5
	if cam != null:
		cx = cam.global_position.x
	var mid_x: float = a.position.x + a.size.x * 0.5
	var big := Rect2(a.position - Vector2(900, 700), a.size + Vector2(1800, 1400))
	draw_texture_rect(_look_sky_tex(p), big, false)
	var o1: float = -(cx - mid_x) * 0.85
	var o2: float = -(cx - mid_x) * 0.6
	var o3: float = -(cx - mid_x) * 0.35
	for i in 12:
		draw_circle(Vector2(cx, g.position.y - 120.0), 560.0 - float(i) * 42.0, Color(p["glow"], 0.011))
	_band(a.position.x - 2400.0 + o1, a.end.x + 2400.0 + o1, g.position.y - 170.0, 170.0, p["far"], 1.7)
	_band(a.position.x - 2400.0 + o2, a.end.x + 2400.0 + o2, g.position.y - 60.0, 130.0, p["mid"], 4.1)
	draw_rect(Rect2(a.position.x - 900.0, g.position.y - 200.0, a.size.x + 1800.0, 210.0), Color(p["glow"], 0.02))
	_ceil_band(a.position.x - 2400.0 + o3, a.end.x + 2400.0 + o3, a.position.y + 10.0, 60.0, p["ceil"], 2.6)
	_stalactites(a, a.position.y + 70.0, p["ceil"], 3.3, 24, o3)
	_stalactites(a, a.position.y + 34.0, p["mid"], 7.7, 12, o2)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 110.0, a.position.y - 40.0), Vector2(cx + 110.0, a.position.y - 40.0), 
		Vector2(cx + 340.0, g.position.y), Vector2(cx - 340.0, g.position.y)]), Color(p["glow"], 0.022))
	_dust(a, p["dust"], 220, 1.05)
	_flat_slab(g, p, true)
	for pl in m["plats"]:
		_flat_slab(pl, p, false)
	_flat_crystals(m, p)
