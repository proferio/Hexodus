class_name IsoArtUnits
extends RefCounted

const SIZE := 64
const DEFAULT_TRIBE_COLOR := Color(0.20, 0.55, 0.95)

const C_OUT := Color("#1b1e28")
const C_SHADOW := Color(0.08, 0.10, 0.16, 0.36)
const C_WATER_SHADOW := Color(0.05, 0.14, 0.26, 0.34)
const C_WAKE := Color(0.86, 0.96, 1.0, 0.65)

# Warm chibi skin palette
const C_SKIN_HI := Color("#ffe0c4")
const C_SKIN_MID := Color("#f6cba0")
const C_SKIN_SHAD := Color("#d89f72")
const C_CHEEK := Color(0.94, 0.56, 0.48, 0.45)

# Bright steel palette
const C_STEEL_HI := Color("#f5f8fc")
const C_STEEL_MID := Color("#e6ecf5")
const C_STEEL_ARMOR := Color("#d4deec")
const C_STEEL_SHAD := Color("#9aa8bd")
const C_STEEL_DARK := Color("#5f6c82")

# Warm wood & leather palette
const C_WOOD_HI := Color("#cfa072")
const C_WOOD_MID := Color("#b87e52")
const C_WOOD_SHAD := Color("#8c5a36")
const C_WOOD_DARK := Color("#59361e")
const C_LEATHER_MID := Color("#6e4328")
const C_LEATHER_DARK := Color("#422616")

# Pony & warhorse palettes
const C_PONY_HI := Color("#b87e52")
const C_PONY_MID := Color("#9c643b")
const C_PONY_SHAD := Color("#764827")
const C_MANE := Color("#59361e")
const C_MANE_DARK := Color("#3a2110")

const C_HORSE_HI := Color("#ffffff")
const C_HORSE_MID := Color("#e8eef6")
const C_HORSE_SHAD := Color("#b6c3d6")

# Gold, stone & magic palettes
const C_GOLD_HI := Color("#fff3ad")
const C_GOLD_MID := Color("#f0be38")
const C_GOLD_SHAD := Color("#b57d18")

const C_STONE_HI := Color("#cbd3e0")
const C_STONE_MID := Color("#919cad")
const C_STONE_SHAD := Color("#5e6878")

const C_CREAM_HI := Color("#fffdf5")
const C_CREAM_MID := Color("#efe6d2")
const C_CREAM_SHAD := Color("#c7bca4")

const UNIT_KEYS: Array[String] = [
	"warrior",
	"rider",
	"archer",
	"defender",
	"swordsman",
	"knight",
	"catapult",
	"mind_bender",
	"giant",
	"boat",
	"scout_ship",
	"bomber_ship",
]

static var _cache: Dictionary = {}


static func build_all() -> Dictionary:
	var out: Dictionary = {}
	for key: String in UNIT_KEYS:
		out[key] = get_tinted(key, DEFAULT_TRIBE_COLOR, false)
	return out


static func get_tinted(key: String, tribe_color: Color, dimmed: bool = false) -> ImageTexture:
	var resolved_key := key if key in UNIT_KEYS else "warrior"
	var norm_col := Color(tribe_color.r, tribe_color.g, tribe_color.b, 1.0)
	var cache_key := "%s|%08x|%d" % [resolved_key, norm_col.to_rgba32(), 1 if dimmed else 0]
	if _cache.has(cache_key):
		return _cache[cache_key] as ImageTexture

	var tex := _build_unit_texture(resolved_key, norm_col, dimmed)
	_cache[cache_key] = tex
	return tex


static func _make_tribe_palette(base: Color) -> Dictionary:
	return {
		"bright": base.lerp(Color(1.0, 0.99, 0.93), 0.50),
		"hi": base.lerp(Color(1.0, 0.98, 0.90), 0.30),
		"mid": base,
		"shade": base.lerp(Color(0.08, 0.10, 0.22), 0.30),
		"dark": base.lerp(Color(0.06, 0.08, 0.18), 0.52),
	}


static func _build_unit_texture(key: String, tribe_color: Color, dimmed: bool) -> ImageTexture:
	var pal := _make_tribe_palette(tribe_color)
	match key:
		"warrior":
			return _build_warrior(pal, dimmed)
		"rider":
			return _build_rider(pal, dimmed)
		"archer":
			return _build_archer(pal, dimmed)
		"defender":
			return _build_defender(pal, dimmed)
		"swordsman":
			return _build_swordsman(pal, dimmed)
		"knight":
			return _build_knight(pal, dimmed)
		"catapult":
			return _build_catapult(pal, dimmed)
		"mind_bender":
			return _build_mind_bender(pal, dimmed)
		"giant":
			return _build_giant(pal, dimmed)
		"boat":
			return _build_boat(pal, dimmed)
		"scout_ship":
			return _build_scout_ship(pal, dimmed)
		"bomber_ship":
			return _build_bomber_ship(pal, dimmed)
		_:
			return _build_warrior(pal, dimmed)


# ---------------------------------------------------------------------------
# Subpixel Anti-Aliased Rasterization & Silhouette Outline Helpers
# ---------------------------------------------------------------------------

static func _new_img() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= SIZE or y < 0 or y >= SIZE or col.a <= 0.001:
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))
		return
	var dst := img.get_pixel(x, y)
	var out_a := col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.0005:
		return
	var inv_a := 1.0 / out_a
	var r := (col.r * col.a + dst.r * dst.a * (1.0 - col.a)) * inv_a
	var g := (col.g * col.a + dst.g * dst.a * (1.0 - col.a)) * inv_a
	var b := (col.b * col.a + dst.b * dst.a * (1.0 - col.a)) * inv_a
	img.set_pixel(x, y, Color(r, g, b, out_a))


static func _dist_to_seg_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.00001:
		return p.distance_squared_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_squared_to(a + ab * t)


static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(SIZE - 1, x + w - 1)
	var y1 := mini(SIZE - 1, y + h - 1)
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			_blend_px(img, px, py, col)


static func _fill_circle(img: Image, cx: float, cy: float, r: float, col: Color, aa: float = 0.65) -> void:
	if r <= 0.0 or col.a <= 0.001:
		return
	var x0 := maxi(0, floori(cx - r - aa - 1.0))
	var x1 := mini(SIZE - 1, ceili(cx + r + aa + 1.0))
	var y0 := maxi(0, floori(cy - r - aa - 1.0))
	var y1 := mini(SIZE - 1, ceili(cy + r + aa + 1.0))
	var center := Vector2(cx, cy)
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var d := Vector2(float(px) + 0.5, float(py) + 0.5).distance_to(center)
			var cov := clampf((r - d) / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color, aa: float = 0.65) -> void:
	if rx <= 0.0 or ry <= 0.0 or col.a <= 0.001:
		return
	var x0 := maxi(0, floori(cx - rx - aa - 1.0))
	var x1 := mini(SIZE - 1, ceili(cx + rx + aa + 1.0))
	var y0 := maxi(0, floori(cy - ry - aa - 1.0))
	var y1 := mini(SIZE - 1, ceili(cy + ry + aa + 1.0))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var nx := (float(px) + 0.5 - cx) / rx
			var ny := (float(py) + 0.5 - cy) / ry
			var norm := sqrt(nx * nx + ny * ny)
			var sd := -minf(rx, ry)
			if norm > 0.0001:
				var gx := nx / rx
				var gy := ny / ry
				var grad := sqrt(gx * gx + gy * gy) / norm
				sd = (norm - 1.0) / maxf(grad, 0.0001)
			var cov := clampf(-sd / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _fill_soft_shadow(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.0 or ry <= 0.0 or col.a <= 0.001:
		return
	var x0 := maxi(0, floori(cx - rx - 1.0))
	var x1 := mini(SIZE - 1, ceili(cx + rx + 1.0))
	var y0 := maxi(0, floori(cy - ry - 1.0))
	var y1 := mini(SIZE - 1, ceili(cy + ry + 1.0))
	for py in range(y0, y1 + 1):
		var ny := (float(py) + 0.5 - cy) / ry
		for px in range(x0, x1 + 1):
			var nx := (float(px) + 0.5 - cx) / rx
			var r2 := nx * nx + ny * ny
			if r2 < 1.0:
				var falloff := pow(1.0 - r2, 1.15)
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * falloff))


static func _fill_poly(img: Image, pts: PackedVector2Array, col: Color, aa: float = 0.60) -> void:
	var n := pts.size()
	if n < 3 or col.a <= 0.001:
		return
	var min_x := float(SIZE)
	var min_y := float(SIZE)
	var max_x := 0.0
	var max_y := 0.0
	for pt in pts:
		min_x = minf(min_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_x = maxf(max_x, pt.x)
		max_y = maxf(max_y, pt.y)

	var x0 := maxi(0, floori(min_x - aa - 1.0))
	var y0 := maxi(0, floori(min_y - aa - 1.0))
	var x1 := mini(SIZE - 1, ceili(max_x + aa + 1.0))
	var y1 := mini(SIZE - 1, ceili(max_y + aa + 1.0))
	var aa_sq := aa * aa

	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(float(px) + 0.5, float(py) + 0.5)
			var inside := Geometry2D.is_point_in_polygon(p, pts)
			var min_d_sq := 1e12
			for i in range(n):
				var d_sq := _dist_to_seg_sq(p, pts[i], pts[(i + 1) % n])
				if d_sq < min_d_sq:
					min_d_sq = d_sq
			if min_d_sq < aa_sq:
				var d := sqrt(min_d_sq)
				var sd := d if inside else -d
				var cov := clampf(sd / aa + 0.5, 0.0, 1.0)
				if cov > 0.0:
					_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))
			elif inside:
				_blend_px(img, px, py, col)


static func _draw_line(img: Image, p0: Vector2, p1: Vector2, col: Color, width: float = 1.5, aa: float = 0.60) -> void:
	if col.a <= 0.001:
		return
	var half_w := maxf(0.35, width * 0.5)
	var pad := half_w + aa + 1.0
	var x0 := maxi(0, floori(minf(p0.x, p1.x) - pad))
	var y0 := maxi(0, floori(minf(p0.y, p1.y) - pad))
	var x1 := mini(SIZE - 1, ceili(maxf(p0.x, p1.x) + pad))
	var y1 := mini(SIZE - 1, ceili(maxf(p0.y, p1.y) + pad))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(float(px) + 0.5, float(py) + 0.5)
			var d := sqrt(_dist_to_seg_sq(p, p0, p1))
			var cov := clampf((half_w - d) / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _draw_curve(img: Image, pts: PackedVector2Array, col: Color, width: float = 1.5, aa: float = 0.60) -> void:
	if pts.size() < 2 or col.a <= 0.001:
		return
	var min_x := float(SIZE)
	var min_y := float(SIZE)
	var max_x := 0.0
	var max_y := 0.0
	for pt in pts:
		min_x = minf(min_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_x = maxf(max_x, pt.x)
		max_y = maxf(max_y, pt.y)
	var half_w := maxf(0.35, width * 0.5)
	var pad := half_w + aa + 1.0
	var x0 := maxi(0, floori(min_x - pad))
	var y0 := maxi(0, floori(min_y - pad))
	var x1 := mini(SIZE - 1, ceili(max_x + pad))
	var y1 := mini(SIZE - 1, ceili(max_y + pad))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(float(px) + 0.5, float(py) + 0.5)
			var min_d_sq := 1e12
			for i in range(pts.size() - 1):
				var d_sq := _dist_to_seg_sq(p, pts[i], pts[i + 1])
				if d_sq < min_d_sq:
					min_d_sq = d_sq
			var d := sqrt(min_d_sq)
			var cov := clampf((half_w - d) / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _draw_chibi_eyes(img: Image, lx: float, rx: float, y: float, h: float = 2.6, glint: bool = false) -> void:
	_draw_line(img, Vector2(lx, y - h * 0.35), Vector2(lx, y + h * 0.35), C_OUT, 1.85)
	_draw_line(img, Vector2(rx, y - h * 0.35), Vector2(rx, y + h * 0.35), C_OUT, 1.85)
	if glint:
		_blend_px(img, int(floor(lx)), int(floor(y - 0.6)), Color(1.0, 0.98, 0.94, 0.85))
		_blend_px(img, int(floor(rx)), int(floor(y - 0.6)), Color(1.0, 0.98, 0.94, 0.85))


static func _draw_chibi_boots(img: Image, lx: float, rx: float, y_top: float, y_bot: float) -> void:
	_fill_poly(img, PackedVector2Array([
		Vector2(lx - 2.0, y_top), Vector2(lx + 2.5, y_top),
		Vector2(lx + 3.0, y_bot), Vector2(lx - 2.6, y_bot),
	]), C_LEATHER_MID)
	_fill_poly(img, PackedVector2Array([
		Vector2(rx - 2.2, y_top), Vector2(rx + 2.3, y_top),
		Vector2(rx + 2.8, y_bot), Vector2(rx - 2.3, y_bot),
	]), C_LEATHER_DARK)
	_draw_line(img, Vector2(lx - 2.2, y_bot - 0.8), Vector2(lx + 3.2, y_bot - 0.8), C_LEATHER_DARK, 1.6)
	_draw_line(img, Vector2(rx - 2.0, y_bot - 0.8), Vector2(rx + 3.0, y_bot - 0.8), C_OUT, 1.6)


static func _apply_silhouette_outline(fg: Image, outline_col: Color) -> Image:
	var out := _new_img()
	var alphas := PackedFloat32Array()
	alphas.resize(SIZE * SIZE)
	for y in range(SIZE):
		for x in range(SIZE):
			alphas[y * SIZE + x] = fg.get_pixel(x, y).a

	for y in range(SIZE):
		for x in range(SIZE):
			var fa := alphas[y * SIZE + x]
			var px := fg.get_pixel(x, y)
			if fa >= 0.999:
				out.set_pixel(x, y, px)
				continue

			var max_cov := 0.0
			for oy in range(-1, 2):
				var ny := y + oy
				if ny < 0 or ny >= SIZE:
					continue
				for ox in range(-1, 2):
					var nx := x + ox
					if nx < 0 or nx >= SIZE:
						continue
					var na := alphas[ny * SIZE + nx]
					if na <= 0.08:
						continue
					var d := sqrt(float(ox * ox + oy * oy))
					var edge_dist := maxf(0.0, d - 0.55 * na)
					var cov := clampf((1.16 - edge_dist) / 0.46, 0.0, 1.0)
					if cov > max_cov:
						max_cov = cov

			if max_cov > 0.001:
				out.set_pixel(x, y, Color(outline_col.r, outline_col.g, outline_col.b, max_cov))
			if fa > 0.001:
				_blend_px(out, x, y, px)
	return out


static func _dim_foreground(fg: Image) -> void:
	for y in range(SIZE):
		for x in range(SIZE):
			var c := fg.get_pixel(x, y)
			if c.a <= 0.001:
				continue
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var desat := Color(lum, lum, lum, c.a).lerp(c, 0.72)
			var dim := Color(
				desat.r * 0.66,
				desat.g * 0.67,
				desat.b * 0.72,
				c.a
			)
			fg.set_pixel(x, y, dim)


static func _make_sprite(
	shadow_rx: float,
	shadow_ry: float,
	shadow_y: float,
	dimmed: bool,
	draw_fn: Callable,
	is_naval: bool = false,
	post_glow_fn: Callable = Callable(),
	wake_pts: PackedVector2Array = PackedVector2Array()
) -> ImageTexture:
	var base := _new_img()
	var shad_col := C_WATER_SHADOW if is_naval else C_SHADOW
	_fill_soft_shadow(base, 32.0, shadow_y, shadow_rx, shadow_ry, shad_col)
	if wake_pts.size() >= 2:
		_draw_curve(base, wake_pts, C_WAKE, 1.5)

	var fg := _new_img()
	draw_fn.call(fg)
	var outlined := _apply_silhouette_outline(fg, C_OUT)
	if post_glow_fn.is_valid():
		post_glow_fn.call(outlined)
	if dimmed:
		_dim_foreground(outlined)

	for y in range(SIZE):
		for x in range(SIZE):
			var px := outlined.get_pixel(x, y)
			if px.a > 0.001:
				_blend_px(base, x, y, px)

	return ImageTexture.create_from_image(base)


# ---------------------------------------------------------------------------
# Land Unit Sprites (64x64)
# ---------------------------------------------------------------------------

static func _build_warrior(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var t_dark: Color = pal["dark"]
	return _make_sprite(13.5, 4.8, 54.0, dimmed, func(img: Image) -> void:
		# Boots
		_draw_chibi_boots(img, 27.5, 36.0, 46.0, 52.5)

		# Compact tribe tunic
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 31.0), Vector2(39.0, 31.0),
			Vector2(40.5, 46.5), Vector2(23.5, 46.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.5, 31.0), Vector2(39.0, 31.0),
			Vector2(40.5, 46.5), Vector2(33.0, 46.5),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 31.5), Vector2(31.5, 31.5),
			Vector2(31.5, 40.5), Vector2(24.0, 40.5),
		]), t_hi)
		# Leather belt & gold buckle
		_draw_line(img, Vector2(24.0, 41.5), Vector2(40.0, 41.5), C_LEATHER_DARK, 2.4)
		_fill_rect(img, 30, 40, 4, 3, C_GOLD_MID)
		_fill_rect(img, 31, 41, 2, 1, C_GOLD_HI)

		# Sword arm & raised steel sword (right)
		_draw_line(img, Vector2(38.0, 34.0), Vector2(43.5, 32.5), t_shad, 3.8)
		_fill_circle(img, 44.0, 32.0, 2.5, C_SKIN_MID)
		# Steel blade angled up-right
		_fill_poly(img, PackedVector2Array([
			Vector2(44.5, 29.5), Vector2(54.0, 12.5),
			Vector2(56.2, 11.2), Vector2(56.0, 14.5), Vector2(47.2, 31.5),
		]), C_STEEL_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(45.8, 30.5), Vector2(56.2, 11.2),
			Vector2(56.0, 14.5), Vector2(47.2, 31.5),
		]), C_STEEL_SHAD)
		_draw_line(img, Vector2(46.0, 29.5), Vector2(54.2, 14.5), C_STEEL_MID, 1.0)
		# Crossguard & pommel
		_draw_line(img, Vector2(42.2, 28.0), Vector2(48.8, 33.0), C_GOLD_MID, 2.4)
		_draw_line(img, Vector2(42.2, 28.0), Vector2(45.5, 30.5), C_GOLD_HI, 1.4)
		_draw_line(img, Vector2(44.5, 31.5), Vector2(42.2, 35.0), C_LEATHER_MID, 2.2)
		_fill_circle(img, 41.8, 35.4, 1.6, C_GOLD_MID)

		# Large chibi head (~14.5px wide) with warm peach face
		_fill_ellipse(img, 31.5, 23.0, 7.6, 7.0, C_SKIN_MID)
		_fill_ellipse(img, 29.8, 22.8, 4.4, 4.8, C_SKIN_HI)
		_fill_ellipse(img, 35.5, 25.0, 3.2, 3.8, C_SKIN_SHAD)
		_fill_ellipse(img, 29.0, 25.5, 1.5, 0.9, C_CHEEK)
		_fill_ellipse(img, 37.0, 25.2, 1.3, 0.8, C_CHEEK)
		_draw_chibi_eyes(img, 30.8, 35.6, 23.5, 2.6)

		# Tribe dome helmet with steel rim & crest
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 22.0), Vector2(24.0, 15.5), Vector2(27.5, 11.8),
			Vector2(35.5, 11.8), Vector2(39.0, 15.5), Vector2(39.5, 21.5),
			Vector2(35.0, 19.5), Vector2(28.0, 19.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 15.5), Vector2(27.5, 11.8), Vector2(32.0, 11.8),
			Vector2(32.0, 19.5), Vector2(23.5, 21.5),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(33.5, 12.0), Vector2(39.0, 15.5), Vector2(39.5, 21.5),
			Vector2(34.5, 19.5),
		]), t_shad)
		# Cheek guards
		_fill_poly(img, PackedVector2Array([
			Vector2(23.6, 20.0), Vector2(26.2, 20.0), Vector2(26.0, 26.5), Vector2(23.8, 25.5),
		]), t_dark)
		# Steel brow rim
		_draw_curve(img, PackedVector2Array([
			Vector2(23.8, 20.5), Vector2(31.5, 18.8), Vector2(39.2, 20.5),
		]), C_STEEL_MID, 2.0)
		_draw_line(img, Vector2(24.2, 20.0), Vector2(31.5, 18.4), C_STEEL_HI, 1.0)
		# Top helmet plume tuft
		_fill_poly(img, PackedVector2Array([
			Vector2(29.0, 12.2), Vector2(30.5, 8.2), Vector2(35.0, 9.0), Vector2(33.8, 12.6),
		]), t_hi)

		# Front-left steel-rimmed + tribe round shield
		_fill_circle(img, 20.5, 38.0, 8.2, C_STEEL_MID)
		_fill_ellipse(img, 18.0, 35.5, 5.0, 5.0, C_STEEL_HI)
		_fill_ellipse(img, 22.8, 40.2, 4.8, 4.8, C_STEEL_SHAD)
		_fill_circle(img, 20.5, 38.0, 6.0, t_mid)
		_fill_ellipse(img, 22.0, 39.2, 3.8, 4.2, t_shad)
		_fill_ellipse(img, 18.8, 36.2, 3.0, 3.0, t_hi)
		_fill_circle(img, 20.5, 38.0, 2.4, C_STEEL_SHAD)
		_fill_circle(img, 20.2, 37.7, 1.7, C_STEEL_HI)
	)


static func _build_rider(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	return _make_sprite(18.0, 5.2, 54.0, dimmed, func(img: Image) -> void:
		# Pony far legs (shaded warm brown)
		_draw_line(img, Vector2(22.0, 41.0), Vector2(18.5, 51.0), C_PONY_SHAD, 3.2)
		_draw_line(img, Vector2(36.5, 40.5), Vector2(41.5, 49.0), C_PONY_SHAD, 3.0)
		_fill_circle(img, 18.2, 51.2, 1.5, C_MANE_DARK)
		_fill_circle(img, 41.8, 49.4, 1.5, C_MANE_DARK)

		# Fluffy dark brown tail
		_fill_poly(img, PackedVector2Array([
			Vector2(18.0, 34.5), Vector2(10.5, 38.5), Vector2(11.5, 44.5), Vector2(18.5, 39.0),
		]), C_MANE)
		_draw_line(img, Vector2(16.5, 36.0), Vector2(12.0, 41.0), C_WOOD_SHAD, 1.4)

		# Pony body & chest
		_fill_ellipse(img, 29.5, 37.5, 11.8, 6.2, C_PONY_MID)
		_fill_ellipse(img, 28.0, 35.0, 8.2, 3.2, C_PONY_HI)
		_fill_ellipse(img, 30.0, 40.5, 9.5, 2.8, C_PONY_SHAD)

		# Pony arched neck & dark mane
		_fill_poly(img, PackedVector2Array([
			Vector2(36.0, 36.0), Vector2(42.5, 23.0),
			Vector2(47.5, 25.0), Vector2(41.8, 39.5),
		]), C_PONY_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(42.0, 22.0), Vector2(37.5, 26.5),
			Vector2(34.5, 33.0), Vector2(37.2, 33.5), Vector2(43.2, 24.0),
		]), C_MANE)

		# Pony head facing right
		_fill_poly(img, PackedVector2Array([
			Vector2(42.0, 21.0), Vector2(47.5, 20.0), Vector2(55.5, 25.0),
			Vector2(54.0, 29.0), Vector2(44.0, 28.0),
		]), C_PONY_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(45.5, 24.5), Vector2(55.5, 25.0),
			Vector2(54.0, 29.0), Vector2(44.0, 28.0),
		]), C_PONY_MID)
		# Pony ear, eye, nostril, bridle
		_fill_poly(img, PackedVector2Array([
			Vector2(43.0, 21.5), Vector2(44.5, 16.5), Vector2(47.0, 21.0),
		]), C_PONY_MID)
		_fill_circle(img, 49.2, 23.4, 1.15, C_OUT)
		_fill_circle(img, 53.5, 26.5, 0.85, C_MANE_DARK)
		_draw_line(img, Vector2(51.5, 23.5), Vector2(50.5, 28.5), C_LEATHER_DARK, 1.2)
		_draw_line(img, Vector2(50.5, 26.8), Vector2(37.0, 31.0), C_LEATHER_MID, 1.1)

		# Pony near legs
		_draw_line(img, Vector2(23.5, 41.0), Vector2(22.8, 51.8), C_PONY_MID, 3.3)
		_draw_line(img, Vector2(39.0, 40.0), Vector2(42.5, 51.2), C_PONY_HI, 3.3)
		_fill_circle(img, 22.8, 52.0, 1.6, C_MANE_DARK)
		_fill_circle(img, 42.6, 51.5, 1.6, C_MANE_DARK)

		# Saddle blanket (tribe) & leather saddle + rider leg
		_fill_poly(img, PackedVector2Array([
			Vector2(23.0, 32.5), Vector2(35.0, 32.5),
			Vector2(34.0, 38.0), Vector2(22.5, 38.0),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 31.0), Vector2(33.5, 31.0),
			Vector2(32.5, 35.5), Vector2(24.5, 35.5),
		]), C_LEATHER_MID)
		_draw_line(img, Vector2(28.5, 34.5), Vector2(27.5, 42.5), C_LEATHER_DARK, 2.8)

		# Rider tribe tunic
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 24.0), Vector2(34.5, 24.0),
			Vector2(35.0, 34.0), Vector2(25.0, 34.0),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 24.0), Vector2(30.0, 24.0),
			Vector2(30.0, 34.0), Vector2(25.0, 34.0),
		]), t_hi)
		_draw_line(img, Vector2(25.5, 25.0), Vector2(33.5, 32.5), C_LEATHER_MID, 1.6)

		# Large chibi rider head (~13px wide) + warm peach face + tribe cap
		_fill_circle(img, 29.5, 18.5, 6.4, C_SKIN_MID)
		_fill_ellipse(img, 27.8, 18.5, 3.6, 4.4, C_SKIN_HI)
		_fill_ellipse(img, 33.0, 20.0, 2.4, 3.0, C_SKIN_SHAD)
		_draw_chibi_eyes(img, 29.8, 33.4, 19.2, 2.2)

		# Cute tribe cap with brim
		_fill_poly(img, PackedVector2Array([
			Vector2(22.6, 17.5), Vector2(24.5, 11.5),
			Vector2(33.5, 11.2), Vector2(36.2, 17.0),
			Vector2(31.5, 15.5), Vector2(26.0, 15.8),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(22.6, 17.5), Vector2(24.5, 11.5),
			Vector2(29.8, 11.3), Vector2(29.5, 15.6),
		]), t_hi)
		_draw_curve(img, PackedVector2Array([
			Vector2(22.6, 17.2), Vector2(29.5, 15.4), Vector2(36.0, 16.8),
		]), t_shad, 2.0)

		# Long wooden spear angled cleanly above pony's head + bright steel spearhead
		_draw_line(img, Vector2(20.5, 34.5), Vector2(54.0, 11.0), C_WOOD_SHAD, 2.4)
		_draw_line(img, Vector2(20.5, 34.5), Vector2(54.0, 11.0), C_WOOD_HI, 1.0)
		# Gripping hand & sleeve
		_draw_line(img, Vector2(29.0, 27.0), Vector2(33.2, 26.8), t_mid, 3.2)
		_fill_circle(img, 33.8, 26.8, 2.1, C_SKIN_MID)
		# Steel spearhead
		_fill_poly(img, PackedVector2Array([
			Vector2(52.0, 10.0), Vector2(59.5, 7.2),
			Vector2(55.2, 13.6), Vector2(53.0, 11.8),
		]), C_STEEL_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(53.0, 11.8), Vector2(59.5, 7.2), Vector2(55.2, 13.6),
		]), C_STEEL_SHAD)
	)


static func _build_archer(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var t_dark: Color = pal["dark"]
	return _make_sprite(12.5, 4.6, 54.0, dimmed, func(img: Image) -> void:
		# Quiver & arrow fletchings behind back
		_fill_poly(img, PackedVector2Array([
			Vector2(19.5, 25.0), Vector2(24.5, 24.0),
			Vector2(26.5, 36.5), Vector2(21.5, 37.5),
		]), C_LEATHER_MID)
		_draw_line(img, Vector2(21.0, 24.5), Vector2(18.0, 19.0), C_WOOD_HI, 1.4)
		_draw_line(img, Vector2(23.2, 24.2), Vector2(21.2, 18.5), C_WOOD_HI, 1.4)
		_fill_poly(img, PackedVector2Array([
			Vector2(16.8, 19.2), Vector2(18.5, 17.5), Vector2(19.8, 20.5),
		]), C_CREAM_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(20.0, 18.5), Vector2(21.8, 17.0), Vector2(22.8, 20.0),
		]), C_GOLD_MID)

		# Boots
		_draw_chibi_boots(img, 26.5, 34.5, 46.0, 52.5)

		# Flared forest cloak & tunic
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 29.5), Vector2(36.5, 29.5),
			Vector2(39.5, 46.5), Vector2(21.5, 46.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(30.5, 29.5), Vector2(36.5, 29.5),
			Vector2(39.5, 46.5), Vector2(31.5, 46.5),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 29.5), Vector2(29.5, 29.5),
			Vector2(28.5, 46.0), Vector2(22.0, 46.0),
		]), t_hi)
		_draw_line(img, Vector2(23.0, 40.5), Vector2(38.0, 40.5), C_LEATHER_DARK, 2.2)
		_fill_rect(img, 29, 39, 4, 3, C_GOLD_MID)

		# Jaunty golden-cream feather on hood
		_fill_poly(img, PackedVector2Array([
			Vector2(25.0, 14.5), Vector2(16.5, 7.0),
			Vector2(19.0, 13.0), Vector2(23.5, 16.5),
		]), C_GOLD_HI)
		_draw_line(img, Vector2(18.0, 9.0), Vector2(24.0, 15.0), C_GOLD_MID, 1.0)

		# Pointed hood (~14.5px wide) framing warm peach face
		_fill_poly(img, PackedVector2Array([
			Vector2(19.5, 14.5), Vector2(29.5, 11.2), Vector2(37.5, 15.5),
			Vector2(38.5, 28.0), Vector2(23.0, 28.0), Vector2(22.2, 19.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(19.5, 14.5), Vector2(29.5, 11.2), Vector2(29.0, 28.0),
			Vector2(23.0, 28.0), Vector2(22.2, 19.5),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 12.5), Vector2(37.5, 15.5),
			Vector2(38.5, 28.0), Vector2(33.0, 28.0),
		]), t_shad)
		# Dark recessed edge inside hood
		_fill_ellipse(img, 31.8, 22.2, 6.2, 5.8, t_dark)
		# Warm peach chibi face inside hood
		_fill_ellipse(img, 32.2, 22.5, 5.5, 5.2, C_SKIN_MID)
		_fill_ellipse(img, 30.8, 22.0, 3.4, 3.8, C_SKIN_HI)
		_fill_ellipse(img, 32.0, 25.0, 1.2, 0.7, C_CHEEK)
		_draw_chibi_eyes(img, 31.6, 35.6, 22.8, 2.3)

		# Bowstring & drawn arrow (taut dark string stays crisp against sky & tunic)
		_draw_line(img, Vector2(39.0, 17.5), Vector2(34.5, 31.0), Color("#3b2e28"), 1.0)
		_draw_line(img, Vector2(34.5, 31.0), Vector2(39.0, 44.5), Color("#3b2e28"), 1.0)

		# Smooth curved warm-wood bow (#8c5a36 / #b87e52)
		var bow_pts := PackedVector2Array([
			Vector2(39.2, 16.5), Vector2(44.5, 20.5),
			Vector2(47.2, 26.0), Vector2(48.0, 31.0),
			Vector2(47.2, 36.0), Vector2(44.5, 41.5), Vector2(39.2, 45.5),
		])
		_draw_curve(img, bow_pts, C_WOOD_SHAD, 2.8)
		_draw_curve(img, PackedVector2Array([
			Vector2(39.2, 16.5), Vector2(44.2, 20.5),
			Vector2(46.8, 26.0), Vector2(47.5, 31.0),
		]), C_WOOD_HI, 1.4)

		# Extended arm gripping bow + arrow + drawing hand
		_draw_line(img, Vector2(32.0, 32.5), Vector2(46.0, 31.5), t_shad, 3.0)
		_fill_circle(img, 46.8, 31.2, 2.0, C_SKIN_MID)
		_draw_line(img, Vector2(34.5, 31.0), Vector2(54.0, 30.2), C_WOOD_MID, 1.5)
		_fill_circle(img, 35.2, 31.2, 2.0, C_SKIN_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(52.5, 28.0), Vector2(58.5, 30.2), Vector2(52.5, 32.4),
		]), C_STEEL_HI)
	)


static func _build_defender(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var t_dark: Color = pal["dark"]
	return _make_sprite(14.5, 5.0, 54.0, dimmed, func(img: Image) -> void:
		# Sturdy boots peeking beneath shield
		_draw_chibi_boots(img, 24.0, 36.5, 48.0, 53.0)

		# Heavy tunic torso behind shield
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 27.0), Vector2(41.0, 27.0),
			Vector2(41.0, 44.0), Vector2(24.0, 44.0),
		]), t_shad)

		# Large chibi head (~14.5px wide) with peach face & tribe helmet
		_fill_ellipse(img, 32.5, 20.5, 7.2, 6.6, C_SKIN_MID)
		_fill_ellipse(img, 30.8, 20.5, 4.0, 4.4, C_SKIN_HI)
		_draw_chibi_eyes(img, 29.5, 35.8, 21.0, 2.2)

		# Stalwart tribe helmet with steel nasal bar & brow rim
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 19.5), Vector2(25.5, 12.8), Vector2(32.5, 10.0),
			Vector2(39.5, 12.8), Vector2(40.5, 19.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 19.5), Vector2(25.5, 12.8), Vector2(32.5, 10.0),
			Vector2(32.5, 19.5),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(33.5, 10.5), Vector2(39.5, 12.8), Vector2(40.5, 19.5),
			Vector2(33.5, 19.5),
		]), t_shad)
		# Steel rim & slender nasal bar
		_draw_curve(img, PackedVector2Array([
			Vector2(24.5, 19.0), Vector2(32.5, 17.8), Vector2(40.5, 19.0),
		]), C_STEEL_MID, 2.2)
		_draw_line(img, Vector2(32.6, 17.6), Vector2(32.6, 22.6), C_STEEL_SHAD, 1.8)
		_draw_line(img, Vector2(32.4, 17.6), Vector2(32.4, 21.8), C_STEEL_HI, 0.9)

		# Right steel shoulder pauldron & spear grip
		_fill_circle(img, 42.0, 29.5, 4.8, C_STEEL_SHAD)
		_fill_circle(img, 41.2, 28.5, 3.6, C_STEEL_MID)
		_fill_circle(img, 46.2, 32.5, 2.3, C_SKIN_MID)

		# Upright heavy spear (right)
		_draw_line(img, Vector2(47.0, 52.5), Vector2(47.5, 15.0), C_WOOD_SHAD, 2.6)
		_draw_line(img, Vector2(46.7, 52.5), Vector2(47.2, 15.0), C_WOOD_HI, 1.0)
		_fill_poly(img, PackedVector2Array([
			Vector2(47.5, 6.0), Vector2(51.0, 13.5),
			Vector2(47.5, 17.2), Vector2(44.0, 13.5),
		]), C_STEEL_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(47.5, 6.0), Vector2(51.0, 13.5), Vector2(47.5, 17.2),
		]), C_STEEL_SHAD)
		_draw_line(img, Vector2(45.6, 17.2), Vector2(49.4, 17.2), C_GOLD_MID, 1.8)

		# Tall isometric tower shield (front-left) — Steel frame + Tribe face
		_fill_poly(img, PackedVector2Array([
			Vector2(16.5, 24.5), Vector2(27.5, 21.5), Vector2(38.5, 24.5),
			Vector2(38.0, 48.0), Vector2(27.5, 51.5), Vector2(17.0, 48.0),
		]), C_STEEL_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(27.5, 21.5), Vector2(38.5, 24.5),
			Vector2(38.0, 48.0), Vector2(27.5, 51.5),
		]), C_STEEL_SHAD)
		_fill_poly(img, PackedVector2Array([
			Vector2(16.5, 24.5), Vector2(27.5, 21.5),
			Vector2(27.5, 23.8), Vector2(18.5, 26.2),
		]), C_STEEL_HI)
		# Tribe color inner shield panels
		_fill_poly(img, PackedVector2Array([
			Vector2(19.0, 26.2), Vector2(27.5, 24.0), Vector2(36.0, 26.2),
			Vector2(35.6, 46.2), Vector2(27.5, 49.2), Vector2(19.4, 46.2),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(27.5, 24.0), Vector2(36.0, 26.2),
			Vector2(35.6, 46.2), Vector2(27.5, 49.2),
		]), t_shad)
		# Steel cross crest & central shield boss
		_fill_rect(img, 26, 24, 3, 25, C_STEEL_HI)
		_fill_rect(img, 27, 24, 2, 25, C_STEEL_MID)
		_draw_line(img, Vector2(19.5, 35.5), Vector2(35.5, 35.5), C_STEEL_MID, 2.6)
		_fill_circle(img, 27.5, 35.5, 3.2, C_STEEL_DARK)
		_fill_circle(img, 27.2, 35.2, 2.3, C_STEEL_HI)
		# Subtle dark inner bevel
		_draw_line(img, Vector2(27.5, 24.2), Vector2(27.5, 49.0), t_dark, 0.6)
	)


static func _build_swordsman(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	return _make_sprite(14.5, 5.0, 54.0, dimmed, func(img: Image) -> void:
		# Heavy steel greaves & boots
		_fill_rect(img, 24, 43, 6, 9, C_STEEL_ARMOR)
		_fill_rect(img, 34, 43, 6, 9, C_STEEL_SHAD)
		_fill_rect(img, 23, 49, 7, 4, C_STEEL_DARK)
		_fill_rect(img, 34, 49, 7, 4, C_STEEL_DARK)
		_draw_line(img, Vector2(24.0, 49.5), Vector2(29.0, 49.5), C_STEEL_MID, 1.0)

		# Heavy steel torso with tribe-colored chestplate/tabard
		_fill_poly(img, PackedVector2Array([
			Vector2(21.0, 27.5), Vector2(42.0, 27.5),
			Vector2(39.5, 44.5), Vector2(23.5, 44.5),
		]), C_STEEL_ARMOR)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 27.5), Vector2(42.0, 27.5),
			Vector2(39.5, 44.5), Vector2(32.0, 44.5),
		]), C_STEEL_SHAD)
		# Tribe chestplate center
		_fill_poly(img, PackedVector2Array([
			Vector2(25.0, 28.5), Vector2(38.0, 28.5),
			Vector2(36.8, 43.5), Vector2(26.2, 43.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 28.5), Vector2(38.0, 28.5),
			Vector2(36.8, 43.5), Vector2(32.0, 43.5),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(25.5, 29.0), Vector2(31.5, 29.0),
			Vector2(31.5, 38.0), Vector2(26.0, 38.0),
		]), t_hi)
		# Belt & gold buckle
		_draw_line(img, Vector2(24.0, 40.0), Vector2(39.0, 40.0), C_LEATHER_DARK, 2.4)
		_fill_rect(img, 30, 39, 4, 3, C_GOLD_MID)

		# Heavy steel pauldrons
		_fill_circle(img, 20.5, 30.0, 5.2, C_STEEL_MID)
		_fill_circle(img, 21.0, 31.0, 3.8, C_STEEL_ARMOR)
		_fill_circle(img, 42.5, 30.0, 5.2, C_STEEL_ARMOR)
		_fill_circle(img, 43.0, 31.0, 3.8, C_STEEL_SHAD)

		# Off-hand small heater shield (left)
		_fill_poly(img, PackedVector2Array([
			Vector2(14.0, 33.0), Vector2(23.0, 33.0), Vector2(23.0, 40.5),
			Vector2(18.5, 45.5), Vector2(14.0, 40.5),
		]), C_STEEL_ARMOR)
		_fill_poly(img, PackedVector2Array([
			Vector2(15.6, 34.5), Vector2(21.4, 34.5), Vector2(21.4, 39.8),
			Vector2(18.5, 43.4), Vector2(15.6, 39.8),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(18.5, 34.5), Vector2(21.4, 34.5),
			Vector2(21.4, 39.8), Vector2(18.5, 43.4),
		]), t_shad)

		# Sweeping tribe plume
		_fill_poly(img, PackedVector2Array([
			Vector2(31.0, 12.5), Vector2(24.0, 5.5), Vector2(14.5, 8.5),
			Vector2(16.5, 14.5), Vector2(24.5, 12.5), Vector2(28.5, 14.5),
		]), t_mid)
		_draw_curve(img, PackedVector2Array([
			Vector2(28.0, 11.5), Vector2(23.0, 7.5), Vector2(16.0, 10.0),
		]), t_hi, 2.2)

		# Rounded steel barbute knight helmet with peach face opening + cute eyes
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 21.0), Vector2(24.5, 15.0), Vector2(28.2, 11.5),
			Vector2(34.8, 11.5), Vector2(38.5, 15.0), Vector2(39.0, 21.0),
			Vector2(37.5, 27.5), Vector2(25.5, 27.5),
		]), C_STEEL_ARMOR)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.0, 21.0), Vector2(24.5, 15.0), Vector2(28.2, 11.5),
			Vector2(31.5, 11.5), Vector2(31.5, 27.5), Vector2(25.5, 27.5),
		]), C_STEEL_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.5, 11.8), Vector2(34.8, 11.5), Vector2(38.5, 15.0),
			Vector2(39.0, 21.0), Vector2(37.5, 27.5), Vector2(32.5, 27.5),
		]), C_STEEL_SHAD)
		# Visor cutout showing peach skin & expressive eyes
		_fill_poly(img, PackedVector2Array([
			Vector2(26.8, 19.2), Vector2(37.2, 19.2),
			Vector2(36.5, 24.8), Vector2(27.5, 24.8),
		]), C_SKIN_MID)
		_fill_rect(img, 27, 19, 5, 5, C_SKIN_HI)
		_draw_chibi_eyes(img, 30.2, 34.8, 21.8, 2.1)
		# Gold brow band
		_draw_line(img, Vector2(25.2, 18.6), Vector2(37.8, 18.6), C_GOLD_MID, 1.8)

		# Large gleaming broadsword angled up-right
		_draw_line(img, Vector2(40.0, 36.5), Vector2(44.5, 33.5), C_STEEL_SHAD, 3.2)
		_fill_poly(img, PackedVector2Array([
			Vector2(42.5, 31.8), Vector2(54.2, 9.5), Vector2(57.4, 9.8),
			Vector2(56.8, 13.8), Vector2(46.2, 34.8),
		]), C_STEEL_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(44.4, 33.2), Vector2(57.4, 9.8),
			Vector2(56.8, 13.8), Vector2(46.2, 34.8),
		]), C_STEEL_SHAD)
		_draw_line(img, Vector2(44.2, 32.5), Vector2(55.5, 11.8), C_STEEL_MID, 1.0)
		_draw_line(img, Vector2(40.8, 29.8), Vector2(48.5, 36.2), C_GOLD_MID, 2.8)
		_draw_line(img, Vector2(41.2, 30.0), Vector2(45.0, 33.2), C_GOLD_HI, 1.4)
		_fill_circle(img, 40.5, 36.8, 1.8, C_GOLD_MID)
	)


static func _build_knight(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	return _make_sprite(19.0, 5.5, 54.0, dimmed, func(img: Image) -> void:
		# Warhorse far legs
		_draw_line(img, Vector2(21.5, 41.0), Vector2(17.5, 51.0), C_HORSE_SHAD, 3.4)
		_draw_line(img, Vector2(36.5, 40.5), Vector2(41.5, 49.5), C_HORSE_SHAD, 3.4)
		_fill_circle(img, 17.2, 51.2, 1.6, C_STEEL_DARK)
		_fill_circle(img, 41.8, 49.8, 1.6, C_STEEL_DARK)

		# White/silver flowing tail
		_fill_poly(img, PackedVector2Array([
			Vector2(18.0, 34.5), Vector2(10.5, 38.5),
			Vector2(12.0, 44.5), Vector2(18.5, 38.5),
		]), C_HORSE_MID)
		_draw_line(img, Vector2(16.5, 36.0), Vector2(12.2, 41.5), C_HORSE_SHAD, 1.4)

		# White/silver warhorse body
		_fill_ellipse(img, 30.0, 36.8, 12.6, 6.4, C_HORSE_MID)
		_fill_ellipse(img, 29.0, 34.5, 9.0, 3.2, C_HORSE_HI)

		# Tribe caparison / barding draped over horse
		_fill_poly(img, PackedVector2Array([
			Vector2(17.5, 34.0), Vector2(41.5, 34.0), Vector2(43.2, 44.5),
			Vector2(36.0, 42.2), Vector2(29.5, 45.2), Vector2(23.5, 42.2), Vector2(16.5, 44.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(31.0, 34.0), Vector2(41.5, 34.0), Vector2(43.2, 44.5),
			Vector2(36.0, 42.2), Vector2(31.0, 44.5),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(17.5, 34.0), Vector2(29.0, 34.0),
			Vector2(29.0, 42.0), Vector2(17.0, 42.0),
		]), t_hi)
		# Gold border along caparison bottom
		_draw_curve(img, PackedVector2Array([
			Vector2(16.8, 44.2), Vector2(23.5, 42.0), Vector2(29.5, 45.0),
			Vector2(36.0, 42.0), Vector2(42.8, 44.2),
		]), C_GOLD_MID, 1.4)

		# White horse neck & steel chamfron armored head
		_fill_poly(img, PackedVector2Array([
			Vector2(36.5, 35.5), Vector2(43.5, 22.0),
			Vector2(48.5, 24.5), Vector2(42.5, 39.0),
		]), C_HORSE_MID)
		# Silver neck plates
		_draw_line(img, Vector2(38.0, 33.5), Vector2(43.0, 36.5), C_STEEL_SHAD, 1.4)
		_draw_line(img, Vector2(40.5, 28.5), Vector2(45.5, 31.5), C_STEEL_SHAD, 1.4)
		# Horse head + steel chamfron
		_fill_poly(img, PackedVector2Array([
			Vector2(43.0, 20.0), Vector2(49.0, 19.5), Vector2(56.0, 25.0),
			Vector2(54.2, 29.2), Vector2(44.2, 27.5),
		]), C_HORSE_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(44.5, 20.0), Vector2(49.2, 20.0), Vector2(55.5, 24.8),
			Vector2(51.0, 26.5), Vector2(45.5, 23.5),
		]), C_STEEL_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(44.0, 20.5), Vector2(45.8, 15.8), Vector2(48.0, 20.0),
		]), C_HORSE_MID)
		_fill_circle(img, 49.5, 23.2, 1.1, C_OUT)
		# Tribe brow crest on warhorse
		_fill_circle(img, 46.5, 19.5, 2.0, t_mid)

		# Warhorse near legs
		_draw_line(img, Vector2(24.0, 41.5), Vector2(23.0, 51.8), C_HORSE_MID, 3.5)
		_draw_line(img, Vector2(39.0, 40.5), Vector2(43.8, 51.2), C_HORSE_HI, 3.5)
		_fill_circle(img, 23.0, 52.0, 1.7, C_STEEL_DARK)
		_fill_circle(img, 44.0, 51.5, 1.7, C_STEEL_DARK)

		# Knight torso in tribe surcoat & steel pauldron
		_fill_poly(img, PackedVector2Array([
			Vector2(25.0, 22.5), Vector2(35.0, 22.5),
			Vector2(35.0, 34.5), Vector2(25.0, 34.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(30.5, 22.5), Vector2(35.0, 22.5),
			Vector2(35.0, 34.5), Vector2(30.5, 34.5),
		]), t_shad)
		_fill_circle(img, 27.2, 26.2, 4.2, C_STEEL_HI)
		_fill_circle(img, 27.6, 26.8, 3.0, C_STEEL_MID)

		# Sweeping tribe plume & steel knight helm
		_fill_poly(img, PackedVector2Array([
			Vector2(29.0, 12.2), Vector2(21.0, 6.5),
			Vector2(15.5, 11.5), Vector2(24.0, 14.5),
		]), t_mid)
		_draw_curve(img, PackedVector2Array([
			Vector2(26.8, 11.0), Vector2(21.2, 8.2), Vector2(17.0, 11.2),
		]), t_hi, 2.0)

		_fill_circle(img, 30.2, 17.5, 6.2, C_STEEL_HI)
		_fill_ellipse(img, 32.8, 18.2, 3.4, 5.2, C_STEEL_SHAD)
		# Tiny warm peach glimpse & eye in visor slot
		_fill_rect(img, 29, 16, 6, 3, C_SKIN_MID)
		_fill_rect(img, 32, 16, 2, 2, C_OUT)
		_draw_line(img, Vector2(28.5, 15.6), Vector2(35.5, 15.6), C_GOLD_MID, 1.3)

		# Long jousting lance angled cleanly above horse's head + vamplate + pennant
		_draw_line(img, Vector2(21.0, 32.5), Vector2(36.0, 23.0), C_WOOD_SHAD, 2.6)
		_fill_poly(img, PackedVector2Array([
			Vector2(35.0, 22.5), Vector2(57.5, 6.2),
			Vector2(58.5, 7.6), Vector2(37.2, 24.8),
		]), C_STEEL_HI)
		_draw_line(img, Vector2(36.2, 23.8), Vector2(58.0, 7.0), C_STEEL_SHAD, 1.1)
		# Small tribe pennant fluttering under lance
		_fill_poly(img, PackedVector2Array([
			Vector2(47.0, 14.5), Vector2(41.5, 18.2), Vector2(45.2, 18.5), Vector2(49.0, 13.5),
		]), t_mid)
		# Steel/gold conical vamplate handguard
		_fill_poly(img, PackedVector2Array([
			Vector2(33.2, 19.2), Vector2(39.2, 21.8), Vector2(35.0, 27.8),
		]), C_STEEL_MID)
		_draw_line(img, Vector2(33.5, 19.6), Vector2(35.0, 27.4), C_GOLD_MID, 1.4)
	)


static func _build_catapult(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	return _make_sprite(19.0, 5.5, 54.0, dimmed, func(img: Image) -> void:
		# Far wooden wheel
		_fill_circle(img, 42.0, 44.5, 6.2, C_STEEL_DARK)
		_fill_circle(img, 42.0, 44.5, 4.5, C_WOOD_DARK)
		_fill_circle(img, 42.0, 44.5, 1.6, C_STEEL_SHAD)

		# Isometric warm-wood chassis
		_fill_poly(img, PackedVector2Array([
			Vector2(14.5, 43.0), Vector2(46.5, 37.0),
			Vector2(49.0, 41.5), Vector2(17.0, 47.5),
		]), C_WOOD_DARK)
		_fill_poly(img, PackedVector2Array([
			Vector2(14.5, 40.5), Vector2(46.5, 34.5),
			Vector2(48.5, 38.0), Vector2(16.5, 44.0),
		]), C_WOOD_MID)
		_draw_line(img, Vector2(16.0, 40.5), Vector2(46.5, 35.0), C_WOOD_HI, 1.3)

		# Upright wooden A-frame struts & iron brackets
		_draw_line(img, Vector2(25.5, 42.0), Vector2(33.0, 23.5), C_WOOD_MID, 3.6)
		_draw_line(img, Vector2(25.2, 42.0), Vector2(32.7, 23.5), C_WOOD_HI, 1.2)
		_draw_line(img, Vector2(39.5, 39.0), Vector2(33.0, 23.5), C_WOOD_SHAD, 3.6)
		_draw_line(img, Vector2(29.0, 31.0), Vector2(37.0, 29.8), C_WOOD_MID, 2.5)
		_fill_circle(img, 33.0, 24.5, 1.8, C_STEEL_SHAD)

		# Tribe banner flying from the A-frame peak
		_draw_line(img, Vector2(33.0, 23.5), Vector2(33.0, 10.5), C_WOOD_SHAD, 1.6)
		_fill_circle(img, 33.0, 10.2, 1.4, C_GOLD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(33.5, 11.2), Vector2(47.0, 13.0),
			Vector2(43.5, 15.8), Vector2(46.5, 18.8), Vector2(33.5, 18.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(33.5, 11.2), Vector2(42.0, 12.4),
			Vector2(40.0, 15.2), Vector2(33.5, 15.0),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(33.5, 15.2), Vector2(43.5, 15.8),
			Vector2(46.5, 18.8), Vector2(33.5, 18.5),
		]), t_shad)

		# Tension rope coil & throwing arm
		_fill_circle(img, 33.0, 36.0, 3.0, C_CREAM_SHAD)
		_draw_line(img, Vector2(33.0, 36.0), Vector2(16.5, 18.5), C_WOOD_MID, 3.6)
		_draw_line(img, Vector2(32.5, 35.5), Vector2(16.0, 18.0), C_WOOD_HI, 1.4)
		# Iron-banded wooden spoon cup
		_fill_poly(img, PackedVector2Array([
			Vector2(10.5, 18.5), Vector2(21.5, 14.5),
			Vector2(20.5, 22.0), Vector2(12.5, 22.5),
		]), C_WOOD_SHAD)
		_draw_line(img, Vector2(11.5, 21.5), Vector2(20.0, 21.0), C_STEEL_SHAD, 1.5)

		# Faceted grey stone boulder
		_fill_poly(img, PackedVector2Array([
			Vector2(10.5, 14.5), Vector2(12.2, 9.5), Vector2(17.5, 8.2),
			Vector2(22.2, 11.5), Vector2(21.8, 17.5), Vector2(16.8, 20.2), Vector2(11.5, 18.5),
		]), C_STONE_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(10.8, 14.2), Vector2(12.2, 9.5), Vector2(17.5, 8.2),
			Vector2(20.2, 10.2), Vector2(16.0, 14.5),
		]), C_STONE_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(16.0, 14.5), Vector2(22.2, 12.2),
			Vector2(21.8, 17.5), Vector2(16.8, 20.2), Vector2(13.2, 18.8),
		]), C_STONE_SHAD)

		# Prominent near wheels (iron rims + warm wood spokes)
		for wx: float in [21.0, 37.5]:
			var wy := 46.8 if wx < 30.0 else 47.4
			_fill_circle(img, wx, wy, 6.8, C_STEEL_DARK)
			_fill_circle(img, wx, wy, 5.4, C_WOOD_SHAD)
			_fill_circle(img, wx, wy, 4.2, C_WOOD_MID)
			_draw_line(img, Vector2(wx - 4.0, wy), Vector2(wx + 4.0, wy), C_WOOD_HI, 1.4)
			_draw_line(img, Vector2(wx, wy - 4.0), Vector2(wx, wy + 4.0), C_WOOD_HI, 1.4)
			_fill_circle(img, wx, wy, 1.8, C_STEEL_MID)
	)


static func _build_mind_bender(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var t_dark: Color = pal["dark"]
	var orb_pos := Vector2(44.5, 19.0)
	var post_glow := func(img: Image) -> void:
		_fill_circle(img, orb_pos.x, orb_pos.y, 7.2, Color(0.22, 0.90, 1.0, 0.24))
		_fill_circle(img, orb_pos.x, orb_pos.y, 4.8, Color(0.92, 0.35, 1.0, 0.28))
		_fill_circle(img, orb_pos.x, orb_pos.y, 3.0, Color(0.45, 0.96, 1.0, 0.95))
		_fill_circle(img, orb_pos.x - 0.8, orb_pos.y - 0.8, 1.6, Color(0.94, 1.0, 1.0, 1.0))
		# Crisp little magic sparkles
		_fill_rect(img, 43, 10, 2, 2, Color(0.75, 0.98, 1.0, 0.92))
		_fill_rect(img, 52, 18, 2, 2, Color(0.95, 0.65, 1.0, 0.92))
		_fill_rect(img, 36, 15, 2, 2, Color(0.75, 0.98, 1.0, 0.88))

	return _make_sprite(13.5, 4.8, 54.0, dimmed, func(img: Image) -> void:
		# Flowing mystic robe
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 26.5), Vector2(36.0, 26.5),
			Vector2(42.0, 51.0), Vector2(18.5, 51.0),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(30.5, 26.5), Vector2(36.0, 26.5),
			Vector2(42.0, 51.0), Vector2(31.5, 51.0),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 26.5), Vector2(29.0, 26.5),
			Vector2(25.5, 50.5), Vector2(18.5, 51.0),
		]), t_hi)
		# Ornate gold trim hem & central stole
		_draw_line(img, Vector2(19.0, 49.5), Vector2(41.5, 49.5), C_GOLD_MID, 2.2)
		_fill_poly(img, PackedVector2Array([
			Vector2(28.5, 27.5), Vector2(32.5, 27.5),
			Vector2(33.5, 50.5), Vector2(27.0, 50.5),
		]), C_GOLD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(28.8, 28.0), Vector2(31.2, 28.0),
			Vector2(31.8, 49.5), Vector2(27.6, 49.5),
		]), C_GOLD_HI)

		# Draped left sleeve + outstretched casting arm
		_fill_poly(img, PackedVector2Array([
			Vector2(24.5, 28.0), Vector2(18.0, 38.5),
			Vector2(23.2, 39.5), Vector2(27.0, 32.0),
		]), t_mid)
		_draw_line(img, Vector2(18.5, 38.5), Vector2(23.0, 39.2), C_GOLD_MID, 1.5)
		_draw_line(img, Vector2(34.0, 30.5), Vector2(43.2, 32.5), t_shad, 3.6)
		_fill_circle(img, 43.8, 32.5, 2.0, C_SKIN_MID)

		# Large pointed mystic hood (~15px wide) with gold rim
		_fill_poly(img, PackedVector2Array([
			Vector2(17.5, 13.5), Vector2(27.0, 8.2), Vector2(36.0, 11.8),
			Vector2(39.5, 20.5), Vector2(36.5, 28.0), Vector2(22.5, 28.0), Vector2(21.5, 18.5),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(17.5, 13.5), Vector2(27.0, 8.2),
			Vector2(30.0, 27.5), Vector2(22.5, 28.0), Vector2(21.5, 18.5),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(30.5, 10.5), Vector2(36.0, 11.8),
			Vector2(39.5, 20.5), Vector2(36.5, 28.0), Vector2(30.5, 28.0),
		]), t_shad)
		# Gold hood trim
		_draw_curve(img, PackedVector2Array([
			Vector2(26.5, 15.5), Vector2(31.5, 14.5), Vector2(36.8, 17.8),
			Vector2(36.2, 26.2), Vector2(27.0, 26.8), Vector2(26.5, 15.5),
		]), C_GOLD_MID, 1.5)
		# Deep shadowed hood interior with glowing cyan eyes
		_fill_ellipse(img, 31.8, 21.2, 4.6, 5.0, t_dark.darkened(0.45))
		_fill_rect(img, 29, 20, 2, 2, Color("#66f8ff"))
		_fill_rect(img, 33, 20, 2, 2, Color("#66f8ff"))

		# Tall wooden + gold mystic staff
		_draw_line(img, Vector2(44.5, 52.0), Vector2(44.5, 24.5), C_WOOD_SHAD, 2.6)
		_draw_line(img, Vector2(44.2, 52.0), Vector2(44.2, 24.5), C_WOOD_HI, 1.0)
		_draw_curve(img, PackedVector2Array([
			Vector2(41.2, 22.0), Vector2(44.5, 25.0), Vector2(47.8, 22.0),
		]), C_GOLD_MID, 2.0)
		# Orb base core (solid for outline)
		_fill_circle(img, orb_pos.x, orb_pos.y, 4.5, Color("#d44cff"))
		_fill_circle(img, orb_pos.x, orb_pos.y, 3.2, Color("#35f0ff"))
	, false, post_glow)


static func _build_giant(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	return _make_sprite(21.0, 6.2, 54.5, dimmed, func(img: Image) -> void:
		# Massive legs & sturdy wrapped boots (y = 8..56)
		_fill_rect(img, 20, 42, 9, 10, C_SKIN_MID)
		_fill_rect(img, 35, 42, 9, 10, C_SKIN_SHAD)
		_fill_rect(img, 19, 49, 10, 6, C_LEATHER_MID)
		_fill_rect(img, 35, 49, 10, 6, C_LEATHER_DARK)
		_draw_line(img, Vector2(19.5, 49.5), Vector2(28.5, 49.5), C_WOOD_HI, 1.4)

		# Broad powerful torso (stone-tan / warm skin with leather chest harness)
		_fill_poly(img, PackedVector2Array([
			Vector2(15.0, 20.0), Vector2(48.0, 20.0),
			Vector2(44.5, 43.0), Vector2(18.5, 43.0),
		]), C_SKIN_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 20.0), Vector2(48.0, 20.0),
			Vector2(44.5, 43.0), Vector2(32.0, 43.0),
		]), C_SKIN_SHAD)
		_fill_ellipse(img, 25.0, 27.5, 6.2, 4.5, C_SKIN_HI)
		# Crossed leather strap
		_draw_line(img, Vector2(20.0, 21.5), Vector2(42.0, 38.0), C_LEATHER_MID, 2.8)

		# Tribe belt & skirt plates + golden buckle
		_fill_poly(img, PackedVector2Array([
			Vector2(18.5, 37.5), Vector2(44.5, 37.5),
			Vector2(43.5, 45.0), Vector2(19.5, 45.0),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 37.5), Vector2(44.5, 37.5),
			Vector2(43.5, 45.0), Vector2(32.0, 45.0),
		]), t_shad)
		_fill_rect(img, 28, 37, 8, 5, C_GOLD_MID)
		_fill_rect(img, 29, 38, 4, 3, C_GOLD_HI)

		# Massive left arm & clenched fist
		_fill_poly(img, PackedVector2Array([
			Vector2(15.0, 21.0), Vector2(8.0, 26.0),
			Vector2(7.5, 41.0), Vector2(15.0, 42.5), Vector2(18.0, 28.0),
		]), C_SKIN_HI)
		_fill_circle(img, 11.2, 41.5, 4.2, C_SKIN_MID)

		# Right arm holding colossal club
		_fill_poly(img, PackedVector2Array([
			Vector2(46.5, 21.0), Vector2(53.5, 26.5),
			Vector2(51.5, 40.5), Vector2(45.0, 38.5), Vector2(45.0, 26.0),
		]), C_SKIN_SHAD)

		# Tribe shoulder pauldrons with gold trim
		_fill_ellipse(img, 16.5, 23.0, 6.2, 4.4, t_hi)
		_fill_ellipse(img, 46.5, 23.0, 6.0, 4.4, t_shad)
		_draw_curve(img, PackedVector2Array([
			Vector2(11.0, 24.5), Vector2(16.5, 26.2), Vector2(21.5, 24.2),
		]), C_GOLD_MID, 1.5)
		_draw_curve(img, PackedVector2Array([
			Vector2(41.5, 24.2), Vector2(46.5, 26.2), Vector2(52.0, 24.5),
		]), C_GOLD_MID, 1.5)

		# Huge knobby wooden club
		_fill_poly(img, PackedVector2Array([
			Vector2(46.5, 43.0), Vector2(49.0, 25.0), Vector2(46.5, 13.0),
			Vector2(52.5, 9.0), Vector2(58.5, 13.5), Vector2(55.0, 26.0), Vector2(50.5, 43.5),
		]), C_WOOD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(52.5, 9.5), Vector2(58.5, 13.5),
			Vector2(55.0, 26.0), Vector2(50.5, 43.5),
		]), C_WOOD_SHAD)
		_fill_circle(img, 50.0, 14.5, 2.8, C_WOOD_HI)
		_fill_circle(img, 54.5, 18.0, 2.0, C_WOOD_HI)
		_draw_line(img, Vector2(48.2, 29.0), Vector2(53.8, 29.0), C_STEEL_SHAD, 2.0)

		# Expressive colossus face + thick rounded beard
		_fill_ellipse(img, 31.5, 17.5, 8.2, 5.8, C_SKIN_MID)
		_fill_ellipse(img, 29.0, 16.8, 4.6, 4.2, C_SKIN_HI)
		# Bushy warm brown beard
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 19.0), Vector2(39.5, 19.0),
			Vector2(37.5, 25.2), Vector2(31.5, 27.0), Vector2(25.5, 25.2),
		]), C_MANE)
		_fill_poly(img, PackedVector2Array([
			Vector2(23.8, 19.0), Vector2(31.5, 19.0),
			Vector2(31.5, 26.8), Vector2(25.5, 25.2),
		]), C_WOOD_SHAD)
		_draw_chibi_eyes(img, 28.0, 35.0, 16.0, 2.2)
		_draw_line(img, Vector2(26.2, 13.8), Vector2(29.8, 14.5), C_MANE_DARK, 1.6)
		_draw_line(img, Vector2(33.2, 14.5), Vector2(36.8, 13.8), C_MANE_DARK, 1.6)

		# Royal 3-spiked golden crown (top at y = 7..8)
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 13.0), Vector2(24.0, 8.0), Vector2(28.0, 10.6),
			Vector2(31.5, 7.2), Vector2(35.0, 10.6), Vector2(39.0, 8.0),
			Vector2(39.5, 13.0),
		]), C_GOLD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(23.5, 13.0), Vector2(24.0, 8.0), Vector2(28.0, 10.6),
			Vector2(31.5, 7.2), Vector2(31.5, 13.0),
		]), C_GOLD_HI)
		_draw_line(img, Vector2(23.8, 12.4), Vector2(39.2, 12.4), C_GOLD_SHAD, 1.4)
		_fill_circle(img, 31.5, 11.0, 1.3, t_mid)
	)


# ---------------------------------------------------------------------------
# Naval Ship Sprites (64x64)
# ---------------------------------------------------------------------------

static func _build_boat(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var wake := PackedVector2Array([
		Vector2(17.5, 48.0), Vector2(34.0, 53.2), Vector2(48.5, 49.6),
	])
	return _make_sprite(18.5, 5.2, 53.5, dimmed, func(img: Image) -> void:
		# Cute wooden raft/skiff hull (#8c5a36 / #b87e52)
		_fill_poly(img, PackedVector2Array([
			Vector2(14.0, 39.0), Vector2(31.0, 33.5),
			Vector2(51.0, 41.5), Vector2(34.0, 48.0),
		]), C_WOOD_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(17.0, 39.0), Vector2(31.0, 35.5),
			Vector2(48.0, 41.5), Vector2(34.0, 46.2),
		]), C_WOOD_MID)
		# Hull side planks
		_fill_poly(img, PackedVector2Array([
			Vector2(14.0, 39.0), Vector2(34.0, 48.0), Vector2(51.0, 41.5),
			Vector2(47.0, 48.5), Vector2(34.0, 51.5), Vector2(18.0, 46.5),
		]), C_WOOD_SHAD)
		_fill_poly(img, PackedVector2Array([
			Vector2(34.0, 48.0), Vector2(51.0, 41.5),
			Vector2(47.0, 48.5), Vector2(34.0, 51.5),
		]), C_WOOD_DARK)
		_draw_line(img, Vector2(18.0, 43.0), Vector2(34.0, 49.2), C_WOOD_DARK, 1.0)

		# Wooden mast & boom
		_draw_line(img, Vector2(31.0, 40.5), Vector2(31.0, 11.0), C_WOOD_SHAD, 2.4)
		_draw_line(img, Vector2(30.6, 40.5), Vector2(30.6, 11.0), C_WOOD_HI, 1.0)
		_draw_line(img, Vector2(31.0, 35.0), Vector2(47.0, 33.0), C_WOOD_DARK, 1.8)

		# Billowing tribe triangular sail with cream stripe
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 12.0), Vector2(44.5, 22.5),
			Vector2(47.5, 33.0), Vector2(32.0, 34.8),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(32.0, 12.0), Vector2(39.0, 18.0),
			Vector2(39.0, 34.0), Vector2(32.0, 34.8),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(39.0, 18.0), Vector2(44.5, 22.5),
			Vector2(47.5, 33.0), Vector2(39.0, 34.0),
		]), t_shad)
		_draw_line(img, Vector2(32.5, 28.0), Vector2(46.0, 27.0), C_CREAM_HI, 1.8)
		# Tiny top pennant
		_fill_poly(img, PackedVector2Array([
			Vector2(31.2, 10.5), Vector2(37.5, 12.0), Vector2(31.2, 13.5),
		]), t_hi)
	, true, Callable(), wake)


static func _build_scout_ship(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var wake := PackedVector2Array([
		Vector2(15.5, 46.2), Vector2(34.0, 53.2), Vector2(49.5, 49.6),
	])
	return _make_sprite(20.5, 5.5, 53.5, dimmed, func(img: Image) -> void:
		# Sleek wooden bowsprit & caravel hull
		_draw_line(img, Vector2(51.0, 41.0), Vector2(58.5, 36.8), C_WOOD_HI, 2.2)
		_fill_poly(img, PackedVector2Array([
			Vector2(12.0, 35.5), Vector2(30.0, 30.0),
			Vector2(53.0, 41.0), Vector2(35.0, 48.0),
		]), C_WOOD_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(15.0, 35.5), Vector2(30.0, 32.0),
			Vector2(50.0, 41.0), Vector2(35.0, 46.2),
		]), C_WOOD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(12.0, 35.5), Vector2(35.0, 48.0), Vector2(53.0, 41.0),
			Vector2(48.5, 48.5), Vector2(34.0, 51.5), Vector2(16.0, 44.5),
		]), C_WOOD_SHAD)
		_fill_poly(img, PackedVector2Array([
			Vector2(35.0, 48.0), Vector2(53.0, 41.0),
			Vector2(48.5, 48.5), Vector2(34.0, 51.5),
		]), C_WOOD_DARK)
		_draw_line(img, Vector2(15.0, 40.5), Vector2(34.5, 48.5), C_GOLD_MID, 1.2)

		# Raised stern castle
		_fill_poly(img, PackedVector2Array([
			Vector2(12.0, 29.0), Vector2(22.0, 27.0),
			Vector2(25.0, 34.0), Vector2(15.0, 37.0),
		]), C_WOOD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(12.0, 29.0), Vector2(15.0, 37.0),
			Vector2(25.0, 34.0), Vector2(24.0, 41.0), Vector2(14.0, 39.0),
		]), C_WOOD_SHAD)

		# Rear mizzen mast & billowing tribe sail
		_draw_line(img, Vector2(22.5, 35.0), Vector2(22.5, 14.0), C_WOOD_SHAD, 2.2)
		_fill_poly(img, PackedVector2Array([
			Vector2(15.5, 17.0), Vector2(28.0, 16.0),
			Vector2(29.0, 29.0), Vector2(16.5, 30.0),
		]), t_shad)
		_fill_poly(img, PackedVector2Array([
			Vector2(15.5, 17.0), Vector2(23.5, 16.5),
			Vector2(24.5, 29.5), Vector2(16.5, 30.0),
		]), t_hi)
		_draw_line(img, Vector2(16.5, 23.5), Vector2(28.5, 22.8), C_CREAM_HI, 1.5)

		# Tall main mast & main billowing tribe sail
		_draw_line(img, Vector2(37.0, 39.5), Vector2(37.0, 9.0), C_WOOD_SHAD, 2.4)
		_fill_poly(img, PackedVector2Array([
			Vector2(28.0, 13.0), Vector2(46.0, 12.0),
			Vector2(48.0, 30.0), Vector2(30.0, 32.0),
		]), t_mid)
		_fill_poly(img, PackedVector2Array([
			Vector2(28.0, 13.0), Vector2(38.0, 12.5),
			Vector2(39.5, 31.0), Vector2(30.0, 32.0),
		]), t_hi)
		_fill_poly(img, PackedVector2Array([
			Vector2(38.0, 12.5), Vector2(46.0, 12.0),
			Vector2(48.0, 30.0), Vector2(39.5, 31.0),
		]), t_shad)
		_draw_line(img, Vector2(29.0, 22.5), Vector2(47.0, 21.5), C_CREAM_HI, 2.0)

		# Top pennant
		_fill_poly(img, PackedVector2Array([
			Vector2(37.0, 7.5), Vector2(46.5, 9.8), Vector2(37.0, 11.8),
		]), t_hi)
	, true, Callable(), wake)


static func _build_bomber_ship(pal: Dictionary, dimmed: bool) -> ImageTexture:
	var t_hi: Color = pal["hi"]
	var t_mid: Color = pal["mid"]
	var t_shad: Color = pal["shade"]
	var wake := PackedVector2Array([
		Vector2(13.5, 47.6), Vector2(35.0, 54.6), Vector2(51.0, 49.8),
	])
	return _make_sprite(22.0, 5.8, 53.5, dimmed, func(img: Image) -> void:
		# Heavy galleon hull & golden prow/bowsprit
		_draw_line(img, Vector2(51.5, 39.0), Vector2(58.8, 34.8), C_GOLD_MID, 2.4)
		_fill_poly(img, PackedVector2Array([
			Vector2(11.0, 36.0), Vector2(30.0, 30.0),
			Vector2(54.0, 40.0), Vector2(36.0, 48.0),
		]), C_WOOD_HI)
		_fill_poly(img, PackedVector2Array([
			Vector2(14.0, 36.0), Vector2(30.0, 32.0),
			Vector2(51.0, 40.0), Vector2(36.0, 46.2),
		]), C_WOOD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(11.0, 36.0), Vector2(36.0, 48.0), Vector2(54.0, 40.0),
			Vector2(50.0, 48.5), Vector2(35.0, 53.0), Vector2(14.0, 46.0),
		]), C_WOOD_SHAD)
		_fill_poly(img, PackedVector2Array([
			Vector2(36.0, 48.0), Vector2(54.0, 40.0),
			Vector2(50.0, 48.5), Vector2(35.0, 53.0),
		]), C_WOOD_DARK)
		_draw_line(img, Vector2(14.0, 41.0), Vector2(35.5, 49.5), C_GOLD_MID, 1.4)

		# High stern castle with gold lantern trim
		_fill_poly(img, PackedVector2Array([
			Vector2(10.0, 27.0), Vector2(22.0, 24.0),
			Vector2(25.0, 34.0), Vector2(12.0, 37.0),
		]), C_WOOD_MID)
		_fill_poly(img, PackedVector2Array([
			Vector2(10.0, 27.0), Vector2(12.0, 37.0),
			Vector2(25.0, 34.0), Vector2(24.0, 43.0), Vector2(12.0, 41.0),
		]), C_WOOD_SHAD)
		_fill_rect(img, 10, 25, 3, 4, C_GOLD_HI)

		# Brass-and-iron starboard cannons along upper gun-deck
		for pos: Vector2i in [Vector2i(21, 42), Vector2i(29, 44), Vector2i(39, 45)]:
			_fill_rect(img, pos.x, pos.y, 3, 2, C_WOOD_DARK)
			_draw_line(img, Vector2(pos.x + 1.0, pos.y + 1.0), Vector2(pos.x + 4.4, pos.y + 2.2), C_STEEL_DARK, 2.0)
			_fill_circle(img, float(pos.x) + 4.5, float(pos.y) + 2.3, 1.0, C_GOLD_MID)

		# Aft tall mast + crow's nest + battle pennant
		_draw_line(img, Vector2(25.0, 34.0), Vector2(25.0, 6.0), C_WOOD_SHAD, 2.6)
		_fill_poly(img, PackedVector2Array([
			Vector2(21.5, 8.5), Vector2(28.5, 8.5),
			Vector2(27.8, 11.5), Vector2(22.2, 11.5),
		]), C_WOOD_MID)
		_draw_line(img, Vector2(21.5, 8.8), Vector2(28.5, 8.8), C_GOLD_MID, 1.0)
		_fill_poly(img, PackedVector2Array([
			Vector2(25.2, 4.5), Vector2(36.0, 6.8), Vector2(25.2, 9.0),
		]), t_hi)

		# Aft striped sails (tribe + cream vertical stripes)
		_draw_striped_sail(img, Vector2(17.0, 12.0), Vector2(33.0, 11.0), Vector2(34.0, 21.0), Vector2(18.0, 22.0), t_hi, t_mid, t_shad)
		_draw_striped_sail(img, Vector2(16.0, 23.0), Vector2(34.0, 22.0), Vector2(35.0, 31.5), Vector2(17.0, 32.5), t_hi, t_mid, t_shad)

		# Fore tall mast + striped sails
		_draw_line(img, Vector2(41.0, 38.0), Vector2(41.0, 10.0), C_WOOD_SHAD, 2.4)
		_draw_striped_sail(img, Vector2(34.0, 13.5), Vector2(47.0, 12.5), Vector2(48.0, 21.5), Vector2(35.0, 22.5), t_hi, t_mid, t_shad)
		_draw_striped_sail(img, Vector2(33.0, 23.5), Vector2(49.0, 22.5), Vector2(50.0, 34.5), Vector2(34.0, 35.5), t_hi, t_mid, t_shad)
	, true, Callable(), wake)


static func _draw_striped_sail(
	img: Image,
	tl: Vector2,
	tr: Vector2,
	br: Vector2,
	bl: Vector2,
	t_hi: Color,
	t_mid: Color,
	t_shad: Color
) -> void:
	_fill_poly(img, PackedVector2Array([tl, tr, br, bl]), t_mid)
	# Cream middle stripe
	var m_tl := tl.lerp(tr, 0.34)
	var m_tr := tl.lerp(tr, 0.66)
	var m_bl := bl.lerp(br, 0.34)
	var m_br := bl.lerp(br, 0.66)
	_fill_poly(img, PackedVector2Array([m_tl, m_tr, m_br, m_bl]), C_CREAM_HI)
	# Left highlight band
	_fill_poly(img, PackedVector2Array([tl, m_tl, m_bl, bl]), t_hi)
	# Right shaded band
	_fill_poly(img, PackedVector2Array([m_tr, tr, br, m_br]), t_shad)
	_fill_poly(img, PackedVector2Array([tl.lerp(tr, 0.52), m_tr, m_br, bl.lerp(br, 0.52)]), C_CREAM_MID)
	# Wooden spar across top
	_draw_line(img, tl, tr, C_WOOD_DARK, 1.4)
