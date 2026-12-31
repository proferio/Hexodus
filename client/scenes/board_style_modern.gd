class_name BoardStyleModern
extends RefCounted

const OUT := Color(0.16, 0.12, 0.09, 0.90)
const BAKE_W := 192
const BAKE_H := 144
const BAKE_C := Vector2(96.0, 70.0) # 2x of (48, 35) offset inside tile_rect

static var _baked_tiles: Dictionary = {}
static var _diorama_tex: Dictionary = {}
static var _diorama_loaded: bool = false

static func get_diorama_texture(key: String) -> Texture2D:
	if not _diorama_loaded:
		_diorama_loaded = true
		var dir_path := "res://assets/diorama"
		if DirAccess.dir_exists_absolute(dir_path):
			var da := DirAccess.open(dir_path)
			if da != null:
				da.list_dir_begin()
				var fname := da.get_next()
				while fname != "":
					if not da.current_is_dir() and fname.ends_with(".png"):
						var k := fname.get_basename()
						var res_p := dir_path + "/" + fname
						if ResourceLoader.exists(res_p):
							_diorama_tex[k] = load(res_p)
						else:
							var img := Image.load_from_file(ProjectSettings.globalize_path(res_p))
							if img != null and not img.is_empty():
								img.generate_mipmaps()
								_diorama_tex[k] = ImageTexture.create_from_image(img)
					fname = da.get_next()
				da.list_dir_end()
	return _diorama_tex.get(key, null)

static func _diamond(c: Vector2, sx: float = 1.0, sy: float = 1.0) -> PackedVector2Array:
	return PackedVector2Array([
		c + Vector2(0.0, -24.0 * sy),
		c + Vector2(48.0 * sx, 0.0),
		c + Vector2(0.0, 24.0 * sy),
		c + Vector2(-48.0 * sx, 0.0),
	])

static func _poly_outlined(bv, pts: PackedVector2Array, fill: Color, stroke: Color = OUT, width: float = 1.4) -> void:
	bv.draw_colored_polygon(pts, fill)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	bv.draw_polyline(closed, stroke, width, true)

static func _tone(base: Color, is_dimmed: bool, is_flashing: bool, is_hidden: bool = false) -> Color:
	var c := base
	if is_flashing:
		c = Color(1.0, 0.42, 0.42, c.a)
	elif is_dimmed:
		var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		c = Color(
			lerpf(c.r, lum, 0.72) * 0.54,
			lerpf(c.g, lum, 0.72) * 0.54,
			lerpf(c.b, lum, 0.72) * 0.58,
			c.a
		)
	if is_hidden:
		c.a *= 0.55
	return c

static func ensure_baked_tiles() -> void:
	if not _baked_tiles.is_empty():
		return
	for alt: int in range(2):
		_baked_tiles["fog_%d" % alt] = _bake_fog_tile(alt)
		_baked_tiles["grass_%d" % alt] = _bake_land_tile(GameTypes.Terrain.GRASS, alt)
		_baked_tiles["forest_%d" % alt] = _bake_land_tile(GameTypes.Terrain.FOREST, alt)
		_baked_tiles["mountain_%d" % alt] = _bake_land_tile(GameTypes.Terrain.MOUNTAIN, alt)
		_baked_tiles["water_shallow_%d" % alt] = _bake_water_tile(true, alt)
		_baked_tiles["water_deep_%d" % alt] = _bake_water_tile(false, alt)

static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= BAKE_W or y < 0 or y >= BAKE_H or col.a <= 0.004:
		return
	if col.a >= 0.996:
		img.set_pixel(x, y, col)
		return
	var dst := img.get_pixel(x, y)
	var a := col.a
	var out_a := a + dst.a * (1.0 - a)
	if out_a <= 0.001:
		return
	img.set_pixel(x, y, Color(
		(col.r * a + dst.r * dst.a * (1.0 - a)) / out_a,
		(col.g * a + dst.g * dst.a * (1.0 - a)) / out_a,
		(col.b * a + dst.b * dst.a * (1.0 - a)) / out_a,
		out_a
	))

static func _img_fill_tri(img: Image, p0: Vector2, p1: Vector2, p2: Vector2, col: Color) -> void:
	var min_x := maxi(0, int(floor(minf(p0.x, minf(p1.x, p2.x)))))
	var max_x := mini(BAKE_W - 1, int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))))
	var min_y := maxi(0, int(floor(minf(p0.y, minf(p1.y, p2.y)))))
	var max_y := mini(BAKE_H - 1, int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))))
	var denom := (p1.y - p2.y) * (p0.x - p2.x) + (p2.x - p1.x) * (p0.y - p2.y)
	if absf(denom) < 0.0001:
		return
	var inv_d := 1.0 / denom
	for py: int in range(min_y, max_y + 1):
		var fy := float(py) + 0.5
		for px: int in range(min_x, max_x + 1):
			var fx := float(px) + 0.5
			var w0 := ((p1.y - p2.y) * (fx - p2.x) + (p2.x - p1.x) * (fy - p2.y)) * inv_d
			var w1 := ((p2.y - p0.y) * (fx - p2.x) + (p0.x - p2.x) * (fy - p2.y)) * inv_d
			var w2 := 1.0 - w0 - w1
			if w0 >= -0.01 and w1 >= -0.01 and w2 >= -0.01:
				_blend_px(img, px, py, col)

static func _img_fill_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	for i: int in range(1, pts.size() - 1):
		_img_fill_tri(img, pts[0], pts[i], pts[i + 1], col)

static func _img_draw_line(img: Image, a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var r := width * 0.5
	var min_x := maxi(0, int(floor(minf(a.x, b.x) - r - 1.5)))
	var max_x := mini(BAKE_W - 1, int(ceil(maxf(a.x, b.x) + r + 1.5)))
	var min_y := maxi(0, int(floor(minf(a.y, b.y) - r - 1.5)))
	var max_y := mini(BAKE_H - 1, int(ceil(maxf(a.y, b.y) + r + 1.5)))
	var ab := b - a
	var len_sq := ab.length_squared()
	for py: int in range(min_y, max_y + 1):
		for px: int in range(min_x, max_x + 1):
			var p := Vector2(float(px) + 0.5, float(py) + 0.5)
			var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0) if len_sq > 0.0001 else 0.0
			var d := p.distance_to(a + ab * t)
			var cov := clampf(r + 0.7 - d, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))

static func _img_fill_circle(img: Image, c: Vector2, r: float, col: Color) -> void:
	var min_x := maxi(0, int(floor(c.x - r - 1.5)))
	var max_x := mini(BAKE_W - 1, int(ceil(c.x + r + 1.5)))
	var min_y := maxi(0, int(floor(c.y - r - 1.5)))
	var max_y := mini(BAKE_H - 1, int(ceil(c.y + r + 1.5)))
	for py: int in range(min_y, max_y + 1):
		for px: int in range(min_x, max_x + 1):
			var d := Vector2(float(px) + 0.5, float(py) + 0.5).distance_to(c)
			var cov := clampf(r + 0.7 - d, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * cov))

static func _bake_diamond(c: Vector2, sx: float = 1.0, sy: float = 1.0) -> PackedVector2Array:
	return PackedVector2Array([
		c + Vector2(0.0, -48.0 * sy),
		c + Vector2(96.0 * sx, 0.0),
		c + Vector2(0.0, 48.0 * sy),
		c + Vector2(-96.0 * sx, 0.0),
	])

static func _finalize_tile(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _bake_fog_tile(alt_idx: int) -> ImageTexture:
	# Warm painted parchment-mist clouds (cozy tabletop feel instead of harsh dark grey)
	var img := Image.create(BAKE_W, BAKE_H, false, Image.FORMAT_RGBA8)
	var alt := 0.03 if alt_idx == 0 else 0.0
	var top_col := Color(0.20 + alt, 0.24 + alt, 0.31 + alt)
	var pts := _bake_diamond(BAKE_C, 1.0, 1.0)
	_img_fill_poly(img, pts, top_col)
	# Warm sunlit cloud bevels
	_img_draw_line(img, pts[3], pts[0], Color(0.54, 0.60, 0.72, 0.28), 2.0)
	_img_draw_line(img, pts[0], pts[1], Color(0.54, 0.60, 0.72, 0.22), 2.0)
	_img_draw_line(img, pts[1], pts[2], Color(0.10, 0.12, 0.18, 0.40), 2.0)
	_img_draw_line(img, pts[2], pts[3], Color(0.10, 0.12, 0.18, 0.40), 2.0)
	var cc := BAKE_C + (Vector2(-5.0, -2.0) if alt_idx == 0 else Vector2(5.0, 2.0))
	var shadow_col := Color(0.13, 0.16, 0.22, 0.48)
	var puff_col := Color(0.32, 0.37, 0.47, 0.58)
	var hi_col := Color(0.52, 0.56, 0.64, 0.32)
	_img_fill_circle(img, cc + Vector2(-10.0, 6.0), 12.0, shadow_col)
	_img_fill_circle(img, cc + Vector2(6.0, 4.0), 15.0, shadow_col)
	_img_fill_circle(img, cc + Vector2(-12.0, 1.0), 12.0, puff_col)
	_img_fill_circle(img, cc + Vector2(4.0, -5.0), 15.0, puff_col)
	_img_fill_circle(img, cc + Vector2(18.0, 2.0), 11.0, puff_col)
	_img_fill_circle(img, cc + Vector2(1.0, -9.0), 9.0, hi_col)
	return _finalize_tile(img)

static func _bake_water_tile(has_land: bool, alt_idx: int) -> ImageTexture:
	# Luminous turquoise shallows & rich cerulean-sapphire ocean with painted sunlit ripples
	var img := Image.create(BAKE_W, BAKE_H, false, Image.FORMAT_RGBA8)
	var alt := 0.028 if alt_idx == 0 else 0.0
	var base_w := Color(0.22 + alt, 0.67 + alt, 0.78 + alt * 0.6) if has_land else Color(0.14 + alt * 0.6, 0.47 + alt, 0.68 + alt)
	var pts := _bake_diamond(BAKE_C, 1.0, 1.0)
	_img_fill_poly(img, pts, base_w)
	# Soft painterly sunlit sheen on north-west half
	_img_fill_tri(img, pts[0], BAKE_C, pts[3], Color(0.68, 0.94, 0.98, 0.12 if has_land else 0.08))
	_img_fill_tri(img, pts[1], pts[2], BAKE_C, Color(0.05, 0.18, 0.32, 0.12))
	# Gentle sunlit wave ripples
	var rip_col := Color(0.86, 0.98, 1.0, 0.32 if has_land else 0.20)
	var off_y := -6.0 if alt_idx == 0 else 4.0
	_img_draw_line(img, BAKE_C + Vector2(-24.0, off_y), BAKE_C + Vector2(-6.0, off_y - 2.0), rip_col, 2.2)
	_img_draw_line(img, BAKE_C + Vector2(8.0, -off_y + 2.0), BAKE_C + Vector2(26.0, -off_y), rip_col, 2.0)
	return _finalize_tile(img)

static func _bake_land_tile(terrain: int, alt_idx: int) -> ImageTexture:
	# Warm Painted Fantasy Diorama (Dorfromantik / stylized Civ VI palette)
	var img := Image.create(BAKE_W, BAKE_H, false, Image.FORMAT_RGBA8)
	var alt := 0.032 if alt_idx == 0 else 0.0
	var top_col: Color
	var side_left: Color
	var side_right: Color
	if terrain == GameTypes.Terrain.GRASS:
		top_col = Color(0.45 + alt, 0.72 + alt * 0.8, 0.34 + alt * 0.4)
		side_left = Color(0.48, 0.35, 0.24)
		side_right = Color(0.35, 0.25, 0.17)
	elif terrain == GameTypes.Terrain.FOREST:
		top_col = Color(0.36 + alt, 0.62 + alt * 0.7, 0.30 + alt * 0.4)
		side_left = Color(0.42, 0.31, 0.21)
		side_right = Color(0.30, 0.22, 0.15)
	else:
		top_col = Color(0.56 + alt, 0.54 + alt * 0.8, 0.48 + alt * 0.6)
		side_left = Color(0.42, 0.38, 0.34)
		side_right = Color(0.30, 0.27, 0.25)
	var top := _bake_diamond(BAKE_C, 1.0, 1.0)
	var depth := 12.0
	# Warm earthy tabletop cliff edges
	_img_fill_poly(img, PackedVector2Array([top[3], top[2], top[2] + Vector2(0.0, depth), top[3] + Vector2(0.0, depth)]), side_left)
	_img_fill_poly(img, PackedVector2Array([top[2], top[1], top[1] + Vector2(0.0, depth), top[2] + Vector2(0.0, depth)]), side_right)
	_img_fill_poly(img, top, top_col)
	# Warm golden-hour directional shading (sun from top-left)
	_img_fill_tri(img, top[0], BAKE_C, top[3], Color(1.0, 0.96, 0.72, 0.12))
	_img_fill_tri(img, top[1], top[2], BAKE_C, Color(0.14, 0.20, 0.10, 0.10))
	# Crisp soft rim light on sunlit edges
	_img_draw_line(img, top[3], top[0], Color(1.0, 0.98, 0.82, 0.28), 2.0)
	_img_draw_line(img, top[0], top[1], Color(1.0, 0.98, 0.82, 0.18), 1.8)
	_img_draw_line(img, top[1], top[2], Color(0.18, 0.14, 0.10, 0.22), 1.6)
	_img_draw_line(img, top[2], top[3], Color(0.18, 0.14, 0.10, 0.22), 1.6)

	if terrain == GameTypes.Terrain.GRASS:
		# Soft painterly meadow dabs & tiny golden wildflowers
		_img_fill_circle(img, BAKE_C + Vector2(-20.0, -4.0), 16.0, Color(0.56, 0.80, 0.36, 0.22))
		_img_fill_circle(img, BAKE_C + Vector2(18.0, 6.0), 14.0, Color(0.36, 0.62, 0.28, 0.18))
		var tuft := top_col.darkened(0.22)
		for g_off: Vector2 in [Vector2(-26.0, -6.0), Vector2(22.0, 8.0), Vector2(-4.0, 14.0)]:
			var gp := BAKE_C + g_off
			_img_draw_line(img, gp, gp + Vector2(-3.5, -7.0), tuft, 2.2)
			_img_draw_line(img, gp, gp + Vector2(3.5, -6.0), tuft, 2.2)
		if alt_idx == 0:
			_img_fill_circle(img, BAKE_C + Vector2(-18.0, 8.0), 2.4, Color(1.0, 0.90, 0.42, 0.85))
			_img_fill_circle(img, BAKE_C + Vector2(14.0, -10.0), 2.1, Color(1.0, 0.96, 0.88, 0.80))
		else:
			_img_fill_circle(img, BAKE_C + Vector2(20.0, -4.0), 2.3, Color(1.0, 0.86, 0.40, 0.80))
	elif terrain == GameTypes.Terrain.FOREST:
		# Lush sunlit painted pine & oak clusters with warm ground shadows
		var trees: Array[Vector2] = [Vector2(-25.0, -6.0), Vector2(24.0, -5.0), Vector2(-6.0, 6.0), Vector2(12.0, 12.0)]
		for idx: int in range(trees.size()):
			var tp := BAKE_C + trees[idx]
			var sc := 1.85 if idx >= 2 else 1.55
			# Soft warm ground shadow
			_img_fill_circle(img, tp + Vector2(4.0, 3.0), 11.0 * sc * 0.65, Color(0.14, 0.24, 0.12, 0.34))
			_img_draw_line(img, tp, tp + Vector2(0.0, -5.5 * sc), Color(0.42, 0.26, 0.16), 3.2 * sc)
			if idx % 2 == 0:
				# Layered sunlit conifer
				for tier: int in range(2):
					var y0 := -4.5 * sc - float(tier) * 6.0 * sc
					var w := (10.5 - float(tier) * 2.6) * sc
					var h := 11.5 * sc
					var apex := tp + Vector2(0.0, y0 - h)
					var mid_b := tp + Vector2(0.0, y0)
					var left_pt := tp + Vector2(-w, y0)
					var right_pt := tp + Vector2(w, y0)
					_img_fill_tri(img, apex, mid_b, left_pt, Color(0.28, 0.64, 0.30))
					_img_fill_tri(img, apex, right_pt, mid_b, Color(0.17, 0.44, 0.22))
					_img_draw_line(img, left_pt, apex, Color(0.12, 0.26, 0.12, 0.72), 1.8)
					_img_draw_line(img, apex, right_pt, Color(0.10, 0.22, 0.10, 0.72), 1.8)
			else:
				# Fluffy painted deciduous oak crown (Dorfromantik charm!)
				var cr := tp + Vector2(0.0, -13.0 * sc)
				_img_fill_circle(img, cr + Vector2(4.0, 3.0), 9.0 * sc, Color(0.18, 0.46, 0.22))
				_img_fill_circle(img, cr + Vector2(-4.0, 2.0), 9.2 * sc, Color(0.28, 0.64, 0.28))
				_img_fill_circle(img, cr + Vector2(-1.0, -3.5), 8.2 * sc, Color(0.42, 0.74, 0.32))
				_img_fill_circle(img, cr + Vector2(-4.5, -5.5), 4.2 * sc, Color(0.68, 0.86, 0.42, 0.55))
	elif terrain == GameTypes.Terrain.MOUNTAIN:
		# Sculpted sunlit alpine peaks with warm sandstone/granite faces & cream snow caps
		for pk: Array in [[Vector2(-20.0, 4.0), 1.42], [Vector2(8.0, 11.0), 1.98]]:
			var base: Vector2 = BAKE_C + pk[0]
			var sc: float = pk[1]
			var apex := base + Vector2(0.0, -25.0 * sc)
			var left_pt := base + Vector2(-19.0 * sc, 2.5 * sc)
			var right_pt := base + Vector2(19.0 * sc, 2.5 * sc)
			var ridge := base + Vector2(2.0 * sc, 3.5 * sc)
			_img_fill_tri(img, apex, ridge, left_pt, Color(0.72, 0.68, 0.62))
			_img_fill_tri(img, apex, right_pt, ridge, Color(0.42, 0.44, 0.52))
			var s_l := apex.lerp(left_pt, 0.38)
			var s_m := apex.lerp(ridge, 0.40)
			var s_r := apex.lerp(right_pt, 0.38)
			_img_fill_tri(img, apex, s_m, s_l, Color(0.99, 0.97, 0.92))
			_img_fill_tri(img, apex, s_r, s_m, Color(0.80, 0.86, 0.94))
			_img_draw_line(img, left_pt, apex, Color(0.24, 0.22, 0.20, 0.72), 2.0)
			_img_draw_line(img, apex, right_pt, Color(0.22, 0.24, 0.30, 0.72), 2.0)
	return _finalize_tile(img)

static func draw_fog(bv, c: Vector2, pos: Vector2i, season_tint: Color) -> void:
	ensure_baked_tiles()
	var tex: Texture2D = _baked_tiles.get("fog_%d" % ((pos.x + pos.y) & 1), null)
	if tex != null:
		bv.draw_texture_rect(tex, Rect2(c - Vector2(48.0, 35.0), Vector2(96.0, 72.0)), false, season_tint)

static func draw_terrain(bv, tile: TileModel, pos: Vector2i, _c: Vector2, tc: Vector2, season_tint: Color, has_land_nb: bool) -> void:
	ensure_baked_tiles()
	var alt := (pos.x + pos.y) & 1
	var t_key: String
	if tile.terrain == GameTypes.Terrain.WATER:
		t_key = ("water_shallow_%d" if has_land_nb else "water_deep_%d") % alt
	elif tile.terrain == GameTypes.Terrain.FOREST:
		t_key = ("grass_%d" if tile.building != GameTypes.BuildingType.NONE else "forest_%d") % alt
	elif tile.terrain == GameTypes.Terrain.MOUNTAIN:
		t_key = "mountain_%d" % alt
	else:
		t_key = "grass_%d" % alt
	var tex: Texture2D = _baked_tiles.get(t_key, null)
	if tex != null:
		bv.draw_texture_rect(tex, Rect2(tc - Vector2(48.0, 35.0), Vector2(96.0, 72.0)), false, season_tint)
	if tile.terrain == GameTypes.Terrain.WATER and has_land_nb:
		var card_dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
		var edge_pts := _diamond(tc, 0.96, 0.96)
		for ei: int in range(4):
			var nb_p := pos + card_dirs[ei]
			if bv.state.in_bounds(nb_p) and bv.state.get_tile(nb_p).terrain != GameTypes.Terrain.WATER:
				bv.draw_line(edge_pts[ei], edge_pts[(ei + 1) % 4], Color(0.86, 0.96, 1.0, 0.70), 2.6, true)

static func draw_resource(bv, res_type: int, tc: Vector2) -> void:
	match res_type:
		GameTypes.ResourceType.FRUIT:
			bv.draw_colored_polygon(PackedVector2Array([tc + Vector2(-8, -3), tc + Vector2(0, -10), tc + Vector2(8, -3), tc + Vector2(0, 4)]), Color(0.22, 0.62, 0.28))
			for bp: Vector2 in [Vector2(-4.0, -2.0), Vector2(4.0, -1.0), Vector2(0.0, -6.0)]:
				bv.draw_circle(tc + bp, 3.8, Color(0.92, 0.22, 0.32))
				bv.draw_arc(tc + bp, 3.8, 0.0, TAU, 12, OUT, 1.0, true)
		GameTypes.ResourceType.ANIMAL:
			var dc := Color(0.64, 0.41, 0.22)
			var body := PackedVector2Array([tc + Vector2(-8, 2), tc + Vector2(5, 2), tc + Vector2(7, -5), tc + Vector2(-6, -4)])
			_poly_outlined(bv, body, dc, OUT, 1.2)
			bv.draw_line(tc + Vector2(-5, 2), tc + Vector2(-5, 8), dc, 2.2, true)
			bv.draw_line(tc + Vector2(4, 2), tc + Vector2(4, 8), dc, 2.2, true)
			bv.draw_circle(tc + Vector2(7.5, -8.0), 3.4, dc)
			bv.draw_line(tc + Vector2(7.0, -10.5), tc + Vector2(4.5, -16.0), Color(0.88, 0.76, 0.56), 1.4, true)
			bv.draw_line(tc + Vector2(8.0, -10.5), tc + Vector2(11.5, -15.5), Color(0.88, 0.76, 0.56), 1.4, true)
		GameTypes.ResourceType.ORE:
			var rock := PackedVector2Array([tc + Vector2(-11, 5), tc + Vector2(-7, -6), tc + Vector2(0, -10), tc + Vector2(8, -6), tc + Vector2(12, 5)])
			_poly_outlined(bv, rock, Color(0.38, 0.42, 0.48), OUT, 1.3)
			for gp: Vector2 in [Vector2(-3.5, -2.5), Vector2(3.5, -1.0), Vector2(0.0, 2.0)]:
				bv.draw_circle(tc + gp, 2.5, Color(1.0, 0.80, 0.24))
				bv.draw_arc(tc + gp, 2.5, 0.0, TAU, 10, OUT, 0.9, true)
		GameTypes.ResourceType.FISH:
			var fbob := sin(bv._anim_time * 2.2 + tc.x * 0.05) * 1.4
			var fp := tc + Vector2(0.0, 1.0 + fbob)
			bv.draw_arc(fp + Vector2(0.0, 5.5), 10.5, PI * 1.12, PI * 1.88, 12, Color(0.88, 0.97, 1.0, 0.75), 1.4, true)
			# Bright coral-gold curved fish body + V-tail so it reads immediately on blue water
			bv.draw_colored_polygon(PackedVector2Array([fp + Vector2(-6, 0), fp + Vector2(-13, -5), fp + Vector2(-10.5, 0), fp + Vector2(-13, 5)]), Color(0.95, 0.52, 0.24))
			bv.draw_polyline(PackedVector2Array([fp + Vector2(-6, 0), fp + Vector2(-13, -5), fp + Vector2(-10.5, 0), fp + Vector2(-13, 5), fp + Vector2(-6, 0)]), OUT, 1.1, true)
			var f_body := PackedVector2Array([
				fp + Vector2(-7.0, 0.0), fp + Vector2(-3.0, -4.8), fp + Vector2(3.5, -5.0),
				fp + Vector2(9.5, -1.5), fp + Vector2(11.0, 0.0), fp + Vector2(9.5, 1.5),
				fp + Vector2(3.5, 5.0), fp + Vector2(-3.0, 4.8),
			])
			_poly_outlined(bv, f_body, Color(0.98, 0.64, 0.28), OUT, 1.2)
			bv.draw_colored_polygon(PackedVector2Array([fp + Vector2(-1, -4.5), fp + Vector2(1.5, -8.5), fp + Vector2(4.0, -4.5)]), Color(0.95, 0.44, 0.20))
			bv.draw_circle(fp + Vector2(6.5, -1.0), 1.3, OUT)
		GameTypes.ResourceType.CROPS:
			# Fan of golden wheat stalks + plump wheat-ear heads (zero square box)
			bv.draw_line(tc + Vector2(-12.0, 6.0), tc + Vector2(12.0, 6.0), Color(0.42, 0.30, 0.14, 0.75), 3.0, true)
			for i: int in range(-2, 3):
				var bx := tc + Vector2(float(i) * 4.5, 5.5)
				var tip := tc + Vector2(float(i) * 7.2, -10.0 + absf(float(i)) * 1.6)
				bv.draw_line(bx, tip, Color(0.84, 0.66, 0.18), 2.0, true)
				var ear_dir := (tip - bx).normalized()
				var ear_perp := Vector2(-ear_dir.y, ear_dir.x) * 2.3
				var ear := PackedVector2Array([
					tip - ear_dir * 4.5,
					tip - ear_dir * 2.0 + ear_perp,
					tip + ear_dir * 3.0,
					tip - ear_dir * 2.0 - ear_perp,
				])
				_poly_outlined(bv, ear, Color(0.99, 0.84, 0.26), Color(0.55, 0.38, 0.08), 1.1)
		GameTypes.ResourceType.WHALE:
			var wbob := sin(bv._anim_time * 1.8 + tc.x * 0.04) * 1.5
			var wp := tc + Vector2(0.0, 3.0 + wbob)
			bv.draw_colored_polygon(PackedVector2Array([wp + Vector2(-11, 1), wp + Vector2(-17, -4), wp + Vector2(-14, 1), wp + Vector2(-16, 5)]), Color(0.18, 0.28, 0.42))
			var w_body := PackedVector2Array([
				wp + Vector2(-12, 2), wp + Vector2(-7, -5), wp + Vector2(1, -7.5),
				wp + Vector2(9, -5.5), wp + Vector2(14, 0), wp + Vector2(10, 3.5), wp + Vector2(-6, 3.5),
			])
			_poly_outlined(bv, w_body, Color(0.24, 0.38, 0.56), OUT, 1.3)
			bv.draw_line(wp + Vector2(2.0, -7.0), wp + Vector2(-1.5, -15.0), Color(0.88, 0.97, 1.0, 0.90), 1.8, true)
			bv.draw_line(wp + Vector2(2.0, -7.0), wp + Vector2(5.5, -14.5), Color(0.88, 0.97, 1.0, 0.90), 1.8, true)

static func _draw_diorama_sprite(bv, tex: Texture2D, anchor: Vector2, target_h: float, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	if ts.y <= 0.0:
		return
	var sc := target_h / ts.y
	var draw_size := ts * sc
	var pos := Vector2(anchor.x - draw_size.x * 0.5, anchor.y - draw_size.y)
	bv.draw_texture_rect(tex, Rect2(pos, draw_size), false, tint)

static func draw_building(bv, tile: TileModel, tc: Vector2, owner_col: Color) -> void:
	var bkey := ""
	match tile.building:
		GameTypes.BuildingType.LUMBER_HUT: bkey = "bldg_lumber_hut"
		GameTypes.BuildingType.FARM: bkey = "bldg_farm"
		GameTypes.BuildingType.MINE: bkey = "bldg_mine"
		GameTypes.BuildingType.PORT: bkey = "bldg_port"
		GameTypes.BuildingType.SAWMILL: bkey = "bldg_sawmill"
		GameTypes.BuildingType.WINDMILL: bkey = "bldg_windmill"
		GameTypes.BuildingType.FORGE: bkey = "bldg_forge"
		GameTypes.BuildingType.MARKET: bkey = "bldg_market"
		GameTypes.BuildingType.TEMPLE: bkey = "bldg_temple"
	if bkey != "":
		var btex := get_diorama_texture(bkey)
		if btex != null:
			var th := 66.0 if tile.building in [GameTypes.BuildingType.WINDMILL, GameTypes.BuildingType.TEMPLE, GameTypes.BuildingType.FORGE] else 60.0
			_draw_diorama_sprite(bv, btex, tc + Vector2(0.0, 21.0), th)
			if tile.building == GameTypes.BuildingType.TEMPLE:
				bv._draw_text_shadow(tc + Vector2(-8.0, 14.0), "T%d" % tile.temple_level, 10, Color.GOLD)
			return
	match tile.building:
		GameTypes.BuildingType.LUMBER_HUT:
			_draw_house(bv, tc + Vector2(-3.0, 4.0), 16.0, 11.0, Color(0.68, 0.46, 0.26), Color(0.45, 0.28, 0.14))
			# Stacked cut timber logs beside cabin
			for lp: Vector2 in [Vector2(9.0, 4.0), Vector2(13.5, 4.0), Vector2(11.2, 0.5)]:
				bv.draw_circle(tc + lp, 2.8, Color(0.55, 0.35, 0.18))
				bv.draw_circle(tc + lp, 1.6, Color(0.84, 0.68, 0.42))
				bv.draw_arc(tc + lp, 2.8, 0.0, TAU, 10, OUT, 1.0, true)
		GameTypes.BuildingType.FARM:
			# Warm barn + wheat patch
			_draw_house(bv, tc + Vector2(-6.0, 3.0), 14.0, 10.0, Color(0.76, 0.28, 0.24), Color(0.46, 0.16, 0.14))
			for i: int in range(4):
				var bx := tc + Vector2(3.0 + float(i) * 3.5, 6.0)
				bv.draw_line(bx, bx + Vector2(2.0, -10.0), Color(0.96, 0.80, 0.22), 2.2, true)
		GameTypes.BuildingType.MINE:
			var hill := PackedVector2Array([tc + Vector2(-15, 5), tc + Vector2(-10, -11), tc + Vector2(0, -15), tc + Vector2(11, -10), tc + Vector2(15, 5)])
			_poly_outlined(bv, hill, Color(0.46, 0.50, 0.56), OUT, 1.3)
			var arch := PackedVector2Array([tc + Vector2(-5.5, 5), tc + Vector2(-5.5, -3), tc + Vector2(0, -7), tc + Vector2(5.5, -3), tc + Vector2(5.5, 5)])
			_poly_outlined(bv, arch, Color(0.10, 0.12, 0.17), Color(0.58, 0.38, 0.20), 1.8)
			bv.draw_circle(tc + Vector2(10.0, 2.5), 2.8, Color(1.0, 0.82, 0.24))
		GameTypes.BuildingType.PORT:
			bv.draw_line(tc + Vector2(-14.0, 6.0), tc + Vector2(13.0, -5.0), Color(0.56, 0.38, 0.20), 6.0, true)
			bv.draw_line(tc + Vector2(-5.0, -5.0), tc + Vector2(6.0, 7.0), Color(0.56, 0.38, 0.20), 5.0, true)
			var hull := PackedVector2Array([tc + Vector2(-2, -1), tc + Vector2(14, -1), tc + Vector2(10, 4), tc + Vector2(1, 4)])
			_poly_outlined(bv, hull, Color(0.42, 0.28, 0.16), OUT, 1.1)
			bv.draw_line(tc + Vector2(6.0, -1.0), tc + Vector2(6.0, -19.0), Color(0.36, 0.24, 0.14), 2.0, true)
			_poly_outlined(bv, PackedVector2Array([tc + Vector2(6, -18), tc + Vector2(16, -7), tc + Vector2(6, -4)]), owner_col.lightened(0.28), OUT, 1.1)
		GameTypes.BuildingType.SAWMILL:
			_draw_house(bv, tc + Vector2(-3.0, 4.0), 16.0, 11.0, Color(0.74, 0.56, 0.34), owner_col)
			var saw_c := tc + Vector2(9.5, -2.0)
			bv.draw_circle(saw_c, 6.0, Color(0.80, 0.84, 0.90))
			bv.draw_arc(saw_c, 6.0, 0.0, TAU, 14, OUT, 1.4, true)
			bv.draw_circle(saw_c, 1.8, Color(0.38, 0.24, 0.12))
		GameTypes.BuildingType.WINDMILL:
			_draw_tower(bv, tc + Vector2(0.0, 6.0), 11.0, 21.0, Color(0.90, 0.90, 0.92), owner_col, false)
			var hub := tc + Vector2(0.0, -14.0)
			for ang: float in [0.4, 0.4 + PI * 0.5, 0.4 + PI, 0.4 + PI * 1.5]:
				var tip := hub + Vector2(cos(ang), sin(ang)) * 13.0
				bv.draw_line(hub, tip, Color(0.98, 0.94, 0.82), 3.0, true)
				bv.draw_line(hub.lerp(tip, 0.35), tip, Color(0.55, 0.38, 0.20), 1.4, true)
			bv.draw_circle(hub, 2.4, OUT)
		GameTypes.BuildingType.FORGE:
			_draw_house(bv, tc + Vector2(-2.0, 4.0), 17.0, 11.0, Color(0.42, 0.45, 0.52), Color(0.26, 0.28, 0.34), false)
			bv.draw_rect(Rect2(tc + Vector2(4.0, -19.0), Vector2(4.5, 11.0)), Color(0.34, 0.36, 0.42), true)
			bv.draw_circle(tc + Vector2(7.0, -22.5), 2.8, Color(0.75, 0.78, 0.82, 0.65))
			bv.draw_circle(tc + Vector2(-2.0, 2.5), 3.6, Color(1.0, 0.50, 0.14))
			_poly_outlined(bv, PackedVector2Array([tc + Vector2(6, 6), tc + Vector2(13, 6), tc + Vector2(14, 2), tc + Vector2(5, 2)]), Color(0.22, 0.24, 0.28), OUT, 1.0)
		GameTypes.BuildingType.MARKET:
			# Open market canopy tent + coins
			for px: float in [-11.0, 11.0]:
				bv.draw_line(tc + Vector2(px, 5.0), tc + Vector2(px, -7.0), Color(0.48, 0.30, 0.16), 2.2, true)
			_poly_outlined(bv, PackedVector2Array([tc + Vector2(-14, -7), tc + Vector2(14, -7), tc + Vector2(10, -16), tc + Vector2(-10, -16)]), Color(0.96, 0.78, 0.22), OUT, 1.2)
			bv.draw_colored_polygon(PackedVector2Array([tc + Vector2(-5, -7), tc + Vector2(5, -7), tc + Vector2(3.5, -16), tc + Vector2(-3.5, -16)]), owner_col)
			for cx: float in [-5.0, 0.0, 5.0]:
				bv.draw_circle(tc + Vector2(cx, 4.0), 2.8, Color(1.0, 0.84, 0.24))
				bv.draw_arc(tc + Vector2(cx, 4.0), 2.8, 0.0, TAU, 10, OUT, 0.9, true)
		GameTypes.BuildingType.TEMPLE:
			_poly_outlined(bv, _diamond(tc + Vector2(0.0, 6.0), 0.54, 0.54), Color(0.86, 0.84, 0.76))
			for cx: float in [-9.0, -3.0, 3.0, 9.0]:
				bv.draw_line(tc + Vector2(cx, 4.0), tc + Vector2(cx, -10.0), Color(0.94, 0.93, 0.88), 2.8, true)
			_poly_outlined(bv, PackedVector2Array([tc + Vector2(-13, -10), tc + Vector2(13, -10), tc + Vector2(0, -19)]), Color(0.98, 0.84, 0.28))
			bv._draw_text_shadow(tc + Vector2(-8.0, 12.0), "T%d" % tile.temple_level, 10, Color.GOLD)
		GameTypes.BuildingType.MONUMENT:
			_poly_outlined(bv, _diamond(tc + Vector2(0.0, 6.0), 0.50, 0.50), Color(0.76, 0.78, 0.84))
			var obelisk := PackedVector2Array([tc + Vector2(-4.5, 5), tc + Vector2(-2.5, -22), tc + Vector2(0, -28), tc + Vector2(2.5, -22), tc + Vector2(4.5, 5)])
			_poly_outlined(bv, obelisk, Color(0.96, 0.88, 0.56))

static func draw_ruins(bv, tc: Vector2, _on_water: bool) -> void:
	var stone := Color(0.78, 0.72, 0.58)
	_poly_outlined(bv, _diamond(tc + Vector2(0.0, 5.0), 0.46, 0.46), stone.darkened(0.18), OUT, 1.1)
	bv.draw_rect(Rect2(tc + Vector2(-9.0, -11.0), Vector2(4.5, 15.0)), stone, true)
	bv.draw_rect(Rect2(tc + Vector2(4.5, -8.0), Vector2(4.5, 12.0)), stone, true)
	_poly_outlined(bv, PackedVector2Array([tc + Vector2(-11, -11), tc + Vector2(9, -11), tc + Vector2(7, -16), tc + Vector2(-9, -16)]), Color(0.95, 0.82, 0.34), OUT, 1.1)
	bv.draw_circle(tc + Vector2(0.0, 2.0), 2.5, Color(1.0, 0.86, 0.25))

static func draw_city(bv, tile: TileModel, tc: Vector2, owner_col: Color) -> void:
	var lvl := clampi(tile.city_level, 1, 5)
	var ckey := "city_1" if lvl <= 1 else ("city_2" if lvl == 2 else "city_castle")
	var ctex := get_diorama_texture(ckey)
	if ctex != null:
		if tile.has_wall:
			var wall := _diamond(tc + Vector2(0.0, 4.0), 0.88, 0.88)
			wall.append(wall[0])
			bv.draw_polyline(wall, Color(0.95, 0.92, 0.82), 4.0, true)
			bv.draw_polyline(wall, owner_col.darkened(0.25), 1.6, true)
		var th := 72.0 if lvl <= 1 else (78.0 if lvl == 2 else 86.0)
		_draw_diorama_sprite(bv, ctex, tc + Vector2(0.0, 25.0), th)
		# Subtle tribe banner crest at city base
		bv.draw_circle(tc + Vector2(-28.0, 2.0), 5.0, owner_col)
		bv.draw_arc(tc + Vector2(-28.0, 2.0), 5.0, 0.0, TAU, 12, OUT, 1.3, true)
		if tile.is_capital:
			var cr := tc + Vector2(0.0, -th + 22.0)
			var crown := PackedVector2Array([cr + Vector2(-7.0, 3), cr + Vector2(-7.0, -3), cr + Vector2(-2.3, 0), cr + Vector2(0, -6.0), cr + Vector2(2.3, 0), cr + Vector2(7.0, -3), cr + Vector2(7.0, 3)])
			_poly_outlined(bv, crown, Color(1.0, 0.86, 0.24), OUT, 1.2)
		return
	_poly_outlined(bv, _diamond(tc + Vector2(0.0, 4.0), 0.74, 0.74), Color(0.76, 0.78, 0.82, 0.72), owner_col.darkened(0.25), 1.5)
	var wall_col := Color(0.94, 0.93, 0.88)
	if tile.has_wall:
		var wall := _diamond(tc + Vector2(0.0, 4.0), 0.84, 0.84)
		wall.append(wall[0])
		bv.draw_polyline(wall, Color(0.86, 0.88, 0.92), 4.0, true)
		bv.draw_polyline(wall, Color(0.32, 0.36, 0.44), 1.4, true)
		for wp: Vector2 in [wall[0], wall[1], wall[2], wall[3]]:
			bv.draw_rect(Rect2(wp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.84, 0.86, 0.90), true)

	var top_y := tc.y - 20.0
	if lvl == 1:
		_draw_house(bv, tc + Vector2(-12.0, 4.0), 11.0, 8.0, wall_col, owner_col)
		_draw_house(bv, tc + Vector2(4.0, 5.0), 16.0, 12.0, wall_col, owner_col)
		top_y = tc.y - 16.0
	elif lvl == 2:
		_draw_house(bv, tc + Vector2(-12.0, 4.0), 12.0, 9.0, wall_col, owner_col)
		_draw_tower(bv, tc + Vector2(13.0, 4.0), 9.0, 18.0, wall_col, owner_col, false)
		_draw_house(bv, tc + Vector2(0.0, 6.0), 17.0, 13.0, wall_col, owner_col)
		top_y = tc.y - 21.0
	elif lvl == 3:
		_draw_tower(bv, tc + Vector2(-14.0, 3.0), 9.5, 18.0, wall_col, owner_col, true)
		_draw_tower(bv, tc + Vector2(14.0, 3.0), 9.5, 18.0, wall_col, owner_col, true)
		_draw_tower(bv, tc + Vector2(0.0, 6.0), 14.0, 22.0, wall_col, owner_col, false)
		top_y = tc.y - 26.0
	else:
		_draw_tower(bv, tc + Vector2(0.0, 0.0), 13.0, 27.0, wall_col, owner_col, false)
		_draw_tower(bv, tc + Vector2(-15.0, 4.0), 10.0, 19.0, wall_col, owner_col, true)
		_draw_tower(bv, tc + Vector2(15.0, 4.0), 10.0, 19.0, wall_col, owner_col, true)
		_draw_house(bv, tc + Vector2(0.0, 8.0), 16.0, 11.0, wall_col, owner_col)
		top_y = tc.y - 31.0

	if tile.is_capital:
		var cr := Vector2(tc.x, top_y)
		var crown := PackedVector2Array([cr + Vector2(-6.5, 3), cr + Vector2(-6.5, -3), cr + Vector2(-2.2, 0), cr + Vector2(0, -5.5), cr + Vector2(2.2, 0), cr + Vector2(6.5, -3), cr + Vector2(6.5, 3)])
		_poly_outlined(bv, crown, Color(1.0, 0.84, 0.22), OUT, 1.1)

static func _draw_house(bv, base: Vector2, w: float, h: float, wall_col: Color, roof_col: Color, has_door: bool = true) -> void:
	var hw := w * 0.5
	var front := PackedVector2Array([base + Vector2(-hw, 0.0), base + Vector2(hw, 0.0), base + Vector2(hw, -h), base + Vector2(-hw, -h)])
	_poly_outlined(bv, front, wall_col, OUT, 1.2)
	# Warm shaded gable roof
	var roof_h := maxf(7.0, w * 0.52)
	var roof := PackedVector2Array([base + Vector2(-hw - 2.5, -h), base + Vector2(hw + 2.5, -h), base + Vector2(0.0, -h - roof_h)])
	_poly_outlined(bv, roof, roof_col, OUT, 1.2)
	if has_door:
		var dw := maxf(3.6, w * 0.24)
		var dh := maxf(5.0, h * 0.45)
		bv.draw_rect(Rect2(base + Vector2(-dw * 0.5, -dh), Vector2(dw, dh)), Color(0.22, 0.16, 0.12), true)
	if w >= 14.0:
		bv.draw_rect(Rect2(base + Vector2(hw * 0.35, -h * 0.72), Vector2(2.8, 3.0)), Color(1.0, 0.86, 0.42), true)

static func _draw_tower(bv, base: Vector2, w: float, h: float, wall_col: Color, roof_col: Color, crenellated: bool) -> void:
	var hw := w * 0.5
	var shaft := PackedVector2Array([base + Vector2(-hw, 0.0), base + Vector2(hw, 0.0), base + Vector2(hw * 0.88, -h), base + Vector2(-hw * 0.88, -h)])
	_poly_outlined(bv, shaft, wall_col, OUT, 1.2)
	bv.draw_rect(Rect2(base + Vector2(-1.2, -h * 0.65), Vector2(2.4, 4.5)), Color(0.18, 0.22, 0.28), true)
	if crenellated:
		var bw := w * 0.94
		for mx: float in [-bw * 0.42, -1.5, bw * 0.42 - 3.0]:
			_poly_outlined(bv, PackedVector2Array([base + Vector2(mx, -h), base + Vector2(mx + 3.0, -h), base + Vector2(mx + 3.0, -h - 3.5), base + Vector2(mx, -h - 3.5)]), wall_col, OUT, 1.0)
	else:
		var spire := PackedVector2Array([base + Vector2(-hw - 1.5, -h), base + Vector2(hw + 1.5, -h), base + Vector2(0.0, -h - 10.0)])
		_poly_outlined(bv, spire, roof_col, OUT, 1.2)
		bv.draw_line(base + Vector2(0.0, -h - 10.0), base + Vector2(0.0, -h - 15.0), OUT, 1.4, true)
		_poly_outlined(bv, PackedVector2Array([base + Vector2(0, -h - 15), base + Vector2(6, -h - 13), base + Vector2(0, -h - 11)]), roof_col.lightened(0.20), OUT, 0.9)

static func draw_unit(bv, unit: UnitModel, unit_key: String, uc: Vector2, p_color: Color, is_dimmed: bool, is_flashing: bool) -> void:
	var hid := unit.is_hidden
	var col := _tone(p_color, is_dimmed, is_flashing, hid)
	var utex := get_diorama_texture("unit_" + unit_key)
	if utex != null:
		# Tabletop miniature tribe pedestal ring + soft ground shadow
		var ped_y := 6.0
		var ped_rx := 15.0 if unit_key in ["giant", "knight", "catapult", "airship"] else 12.5
		var ped_ry := ped_rx * 0.48
		var ped_pts := PackedVector2Array()
		var sh_pts := PackedVector2Array()
		for i: int in range(16):
			var a := float(i) * TAU / 16.0
			ped_pts.append(uc + Vector2(cos(a) * ped_rx, ped_y + sin(a) * ped_ry))
			sh_pts.append(uc + Vector2(cos(a) * (ped_rx + 2.5), ped_y + 2.2 + sin(a) * (ped_ry + 1.2)))
		bv.draw_colored_polygon(sh_pts, Color(0.04, 0.05, 0.08, 0.42))
		_poly_outlined(bv, ped_pts, col, Color(1.0, 0.96, 0.86, 0.85) if not is_dimmed else OUT, 1.6)
		var target_h := 54.0 if unit_key == "giant" else (48.0 if unit_key in ["knight", "rider", "airship", "catapult"] else 44.0)
		var sprite_tint := _tone(Color.WHITE, is_dimmed, is_flashing, hid)
		var y_anchor := uc + Vector2(0.0, 2.0 if unit_key == "airship" else 8.0)
		_draw_diorama_sprite(bv, utex, y_anchor, target_h, sprite_tint)
		return
	var rim := col.lightened(0.22)
	var shd := col.darkened(0.28)
	var skin := _tone(Color(0.95, 0.82, 0.68), is_dimmed, is_flashing, hid)
	var steel := _tone(Color(0.90, 0.94, 1.0), is_dimmed, is_flashing, hid)
	var wood := _tone(Color(0.64, 0.42, 0.22), is_dimmed, is_flashing, hid)
	var gold := _tone(Color(0.98, 0.84, 0.28), is_dimmed, is_flashing, hid)

	match unit_key:
		"boat", "scout_ship", "submarine", "bomber_ship":
			_draw_naval(bv, unit_key, unit.unit_type, uc, col, shd, is_dimmed, is_flashing, hid)
		"airship":
			var env := PackedVector2Array([uc + Vector2(-18, -18), uc + Vector2(-12, -28), uc + Vector2(12, -28), uc + Vector2(18, -18), uc + Vector2(12, -9), uc + Vector2(-12, -9)])
			_poly_outlined(bv, env, col, OUT, 1.4)
			bv.draw_line(uc + Vector2(-14.0, -18.5), uc + Vector2(14.0, -18.5), rim, 2.2, true)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-7, -7), uc + Vector2(7, -7), uc + Vector2(5, -2), uc + Vector2(-5, -2)]), wood, OUT, 1.2)
		"catapult":
			var wheel_col := _tone(Color(0.42, 0.28, 0.14), is_dimmed, is_flashing, hid)
			var arm_col := _tone(Color(0.74, 0.50, 0.26), is_dimmed, is_flashing, hid)
			var stone_col := _tone(Color(0.62, 0.66, 0.72), is_dimmed, is_flashing, hid)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-12, 2), uc + Vector2(10, 2), uc + Vector2(8, -5), uc + Vector2(-10, -5)]), wood, OUT, 1.3)
			bv.draw_circle(uc + Vector2(-8.0, 4.0), 4.0, wheel_col)
			bv.draw_circle(uc + Vector2(7.0, 4.0), 4.0, wheel_col)
			bv.draw_line(uc + Vector2(-2.0, -2.0), uc + Vector2(12.0, -20.0), arm_col, 3.4, true)
			bv.draw_circle(uc + Vector2(12.0, -21.0), 5.0, stone_col)
			bv.draw_arc(uc + Vector2(12.0, -21.0), 5.0, 0.0, TAU, 12, OUT, 1.2, true)
			bv.draw_line(uc + Vector2(-8.0, -5.0), uc + Vector2(-8.0, -21.0), wood, 2.0, true)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-8, -21), uc + Vector2(1, -17), uc + Vector2(-8, -13)]), col, OUT, 1.1)
		"rider", "knight":
			var is_kn := unit_key == "knight"
			var horse := _tone(Color(0.58, 0.36, 0.20) if not is_kn else Color(0.84, 0.87, 0.92), is_dimmed, is_flashing, hid)
			var mane := _tone(Color(0.24, 0.14, 0.08), is_dimmed, is_flashing, hid) if not is_kn else col
			# Galloping 4-legged horse silhouette + tail + arched neck & head
			bv.draw_line(uc + Vector2(-12.0, -4.0), uc + Vector2(-18.0, 2.0), mane, 2.6, true)
			for leg_seg: Array in [
				[Vector2(-9.0, -1.0), Vector2(-13.0, 6.0)],
				[Vector2(-5.0, -1.0), Vector2(-7.0, 6.0)],
				[Vector2(6.0, -1.0), Vector2(8.0, 6.0)],
				[Vector2(9.0, -1.0), Vector2(14.0, 4.0)],
			]:
				bv.draw_line(uc + leg_seg[0], uc + leg_seg[1], horse.darkened(0.20), 2.4, true)
			var h_body := PackedVector2Array([
				uc + Vector2(-12, -1), uc + Vector2(10, -1), uc + Vector2(12, -7),
				uc + Vector2(15, -14), uc + Vector2(18, -11), uc + Vector2(14, -17),
				uc + Vector2(10, -18), uc + Vector2(6, -10), uc + Vector2(-11, -8),
			])
			_poly_outlined(bv, h_body, horse, OUT, 1.3)
			if is_kn:
				bv.draw_colored_polygon(PackedVector2Array([uc + Vector2(-7, -7), uc + Vector2(5, -7), uc + Vector2(4, -2), uc + Vector2(-6, -2)]), col)
			# Mounted rider perched high in the saddle
			_draw_pawn(bv, uc + Vector2(-1.5, -8.0), col, skin, 0.78)
			if is_kn:
				# Heavy jousting lance & tall helmet plume
				bv.draw_line(uc + Vector2(2.0, -14.0), uc + Vector2(20.0, -24.0), steel, 2.6, true)
				_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5, -26), uc + Vector2(2, -26), uc + Vector2(-1.5, -33)]), rim, OUT, 1.1)
			else:
				# Cavalry spear + tribe pennant flag
				bv.draw_line(uc + Vector2(-2.0, -11.0), uc + Vector2(17.0, -28.0), _tone(Color(0.84, 0.72, 0.50), is_dimmed, is_flashing, hid), 2.2, true)
				_poly_outlined(bv, PackedVector2Array([uc + Vector2(17, -28), uc + Vector2(11, -24), uc + Vector2(15, -20)]), rim, OUT, 1.0)
		_:
			var sc := 1.28 if unit_key == "giant" else 1.0
			_draw_pawn(bv, uc, col, skin, sc)
			match unit_key:
				"warrior":
					# Round buckler shield on left + upright steel sword with guard on right
					bv.draw_circle(uc + Vector2(-7.5, -8.5), 5.0, wood)
					bv.draw_circle(uc + Vector2(-7.5, -8.5), 2.0, col)
					bv.draw_arc(uc + Vector2(-7.5, -8.5), 5.0, 0.0, TAU, 12, steel, 1.5, true)
					bv.draw_line(uc + Vector2(7.0, -10.0), uc + Vector2(14.0, -22.0), steel, 2.6, true)
					bv.draw_line(uc + Vector2(5.5, -12.5), uc + Vector2(10.0, -9.5), gold, 2.2, true)
				"archer":
					# Back quiver with white-fletched arrows + cap feather plume
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(-10, -14), uc + Vector2(-6.5, -14), uc + Vector2(-5.5, -5), uc + Vector2(-8.5, -5)]), wood, OUT, 1.1)
					for qx: float in [-11.0, -9.0, -7.0]:
						bv.draw_line(uc + Vector2(qx + 1.5, -14.0), uc + Vector2(qx, -19.5), steel, 1.4, true)
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(-1, -26), uc + Vector2(-8, -31), uc + Vector2(-4, -23)]), gold, OUT, 1.0)
					# Large wooden longbow + bowstring + nocked arrow
					var bow_c := uc + Vector2(6.5, -12.0)
					var bow_top := bow_c + Vector2(cos(-PI * 0.44), sin(-PI * 0.44)) * 10.5
					var bow_bot := bow_c + Vector2(cos(PI * 0.44), sin(PI * 0.44)) * 10.5
					bv.draw_line(bow_top, bow_bot, steel, 1.1, true)
					bv.draw_arc(bow_c, 10.5, -PI * 0.44, PI * 0.44, 12, wood.lightened(0.15), 2.8, true)
					bv.draw_line(uc + Vector2(4.0, -12.0), uc + Vector2(20.0, -12.0), _tone(Color(0.86, 0.72, 0.46), is_dimmed, is_flashing, hid), 1.8, true)
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(18, -14.5), uc + Vector2(22.5, -12), uc + Vector2(18, -9.5)]), steel, OUT, 1.0)
				"defender":
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(-11, -18), uc + Vector2(-2, -18), uc + Vector2(-2, -5), uc + Vector2(-6.5, -1), uc + Vector2(-11, -5)]), shd, steel, 1.4)
				"swordsman":
					bv.draw_line(uc + Vector2(7.0, -9.0), uc + Vector2(15.0, -24.0), steel, 2.8, true)
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(-9, -15), uc + Vector2(-3, -15), uc + Vector2(-6, -6)]), shd, OUT, 1.2)
				"mind_bender":
					bv.draw_line(uc + Vector2(8.0, -2.0), uc + Vector2(8.0, -25.0), wood, 2.0, true)
					bv.draw_circle(uc + Vector2(8.0, -26.0), 4.0, _tone(Color(0.45, 0.96, 1.0), is_dimmed, is_flashing, hid))
				"cloak":
					_poly_outlined(bv, PackedVector2Array([uc + Vector2(-9, -16), uc + Vector2(0, -28), uc + Vector2(9, -16)]), shd, OUT, 1.2)
				"dagger":
					bv.draw_line(uc + Vector2(6.0, -11.0), uc + Vector2(12.0, -16.0), steel, 2.0, true)
					bv.draw_line(uc + Vector2(-6.0, -11.0), uc + Vector2(-12.0, -16.0), steel, 2.0, true)
				"giant":
					bv.draw_circle(uc + Vector2(0.0, -34.0), 3.0, gold)

static func _draw_pawn(bv, uc: Vector2, col: Color, skin: Color, sc: float) -> void:
	var body := PackedVector2Array([
		uc + Vector2(-7.5 * sc, 2.0),
		uc + Vector2(7.5 * sc, 2.0),
		uc + Vector2(6.5 * sc, -12.0 * sc),
		uc + Vector2(4.0 * sc, -15.5 * sc),
		uc + Vector2(-4.0 * sc, -15.5 * sc),
		uc + Vector2(-6.5 * sc, -12.0 * sc),
	])
	_poly_outlined(bv, body, col, OUT, 1.3)
	var head_c := uc + Vector2(0.0, -20.0 * sc)
	bv.draw_circle(head_c, 5.2 * sc, skin)
	bv.draw_arc(head_c, 5.2 * sc, 0.0, TAU, 14, OUT, 1.2, true)
	# Crisp tribe cap / crest
	_poly_outlined(bv, PackedVector2Array([
		head_c + Vector2(-5.4 * sc, -1.0 * sc),
		head_c + Vector2(5.4 * sc, -1.0 * sc),
		head_c + Vector2(0.0, -6.8 * sc),
	]), col.lightened(0.15), OUT, 1.1)

static func _draw_naval(bv, unit_key: String, unit_type: int, uc: Vector2, col: Color, shd: Color, is_dimmed: bool, is_flashing: bool, hid: bool) -> void:
	var wake := _tone(Color(0.72, 0.92, 1.0, 0.55), is_dimmed, is_flashing, hid)
	var wood_hi := _tone(Color(0.72, 0.50, 0.28), is_dimmed, is_flashing, hid)
	var wood_mid := _tone(Color(0.54, 0.36, 0.19), is_dimmed, is_flashing, hid)
	var wood_dark := _tone(Color(0.36, 0.23, 0.12), is_dimmed, is_flashing, hid)
	var rope := _tone(Color(0.88, 0.78, 0.56), is_dimmed, is_flashing, hid)
	var skin := _tone(Color(0.95, 0.82, 0.68), is_dimmed, is_flashing, hid)
	var cream := _tone(Color(0.96, 0.94, 0.88), is_dimmed, is_flashing, hid)
	var iron := _tone(Color(0.22, 0.25, 0.30), is_dimmed, is_flashing, hid)
	var steel := _tone(Color(0.72, 0.80, 0.90), is_dimmed, is_flashing, hid)
	var cyan := _tone(Color(0.45, 0.94, 1.0), is_dimmed, is_flashing, hid)
	var gold := _tone(Color(0.98, 0.84, 0.28), is_dimmed, is_flashing, hid)
	var fire := _tone(Color(1.0, 0.58, 0.14), is_dimmed, is_flashing, hid)

	if unit_key == "boat":
		# Compact flat wooden log raft with paddle and seated crewman (no mast/sail)
		bv.draw_line(uc + Vector2(-13.0, 5.2), uc + Vector2(12.0, 5.2), wake, 1.8, true)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-12, -2), uc + Vector2(12, -2), uc + Vector2(11, 4), uc + Vector2(-11, 4)]), wood_mid, OUT, 1.3)
		bv.draw_line(uc + Vector2(-11.0, 0.0), uc + Vector2(11.0, 0.0), wood_hi, 1.6, true)
		bv.draw_line(uc + Vector2(-11.0, 2.2), uc + Vector2(11.0, 2.2), wood_dark, 1.4, true)
		bv.draw_line(uc + Vector2(-6.0, -2.5), uc + Vector2(-6.0, 4.2), rope, 1.8, true)
		bv.draw_line(uc + Vector2(6.0, -2.5), uc + Vector2(6.0, 4.2), rope, 1.8, true)
		# Wooden paddle dipping into water on right
		bv.draw_line(uc + Vector2(3.5, -2.5), uc + Vector2(13.0, 5.8), wood_dark, 2.0, true)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(11.5, 4.2), uc + Vector2(15.2, 5.5), uc + Vector2(14.5, 7.6), uc + Vector2(10.8, 6.4)]), wood_hi, OUT, 1.0)
		# Seated paddler (styled for Mind Bender / Cloak passengers on Raft)
		if unit_type == GameTypes.UnitType.MIND_BENDER:
			var robe_col := _tone(Color(0.42, 0.24, 0.66), is_dimmed, is_flashing, hid)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5.5, -2), uc + Vector2(1.5, -2), uc + Vector2(0.5, -9), uc + Vector2(-4.5, -9)]), robe_col, OUT, 1.2)
			bv.draw_circle(uc + Vector2(-2.0, -12.5), 3.4, skin)
			bv.draw_arc(uc + Vector2(-2.0, -12.5), 3.4, 0.0, TAU, 12, OUT, 1.1, true)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5.6, -13.4), uc + Vector2(1.6, -13.4), uc + Vector2(-2.0, -18.5)]), robe_col.lightened(0.18), OUT, 1.0)
			bv.draw_line(uc + Vector2(3.5, -2.0), uc + Vector2(3.5, -21.0), wood_dark, 2.0, true)
			bv.draw_circle(uc + Vector2(3.5, -22.0), 3.4, cyan)
			bv.draw_arc(uc + Vector2(3.5, -22.0), 3.4, 0.0, TAU, 12, OUT, 1.1, true)
		elif unit_type == GameTypes.UnitType.CLOAK:
			var cloak_col := _tone(Color(0.16, 0.18, 0.24), is_dimmed, is_flashing, hid)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5.5, -2), uc + Vector2(1.5, -2), uc + Vector2(0.5, -9), uc + Vector2(-4.5, -9)]), cloak_col, OUT, 1.2)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-6.5, -10.0), uc + Vector2(2.5, -10.0), uc + Vector2(-2.0, -18.5)]), cloak_col.darkened(0.15), OUT, 1.2)
			bv.draw_circle(uc + Vector2(-3.1, -12.4), 0.9, gold)
			bv.draw_circle(uc + Vector2(-0.9, -12.4), 0.9, gold)
		else:
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5.5, -2), uc + Vector2(1.5, -2), uc + Vector2(0.5, -9), uc + Vector2(-4.5, -9)]), col, OUT, 1.2)
			bv.draw_circle(uc + Vector2(-2.0, -12.5), 3.4, skin)
			bv.draw_arc(uc + Vector2(-2.0, -12.5), 3.4, 0.0, TAU, 12, OUT, 1.1, true)
			_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5.4, -13.4), uc + Vector2(1.4, -13.4), uc + Vector2(-2.0, -17.0)]), col.lightened(0.15), OUT, 1.0)
		return

	if unit_key == "submarine":
		# Dark iron cigar hull + armored conning tower + bent periscope (no sails)
		bv.draw_line(uc + Vector2(-17.0, 5.5), uc + Vector2(17.0, 5.5), wake, 2.0, true)
		_poly_outlined(bv, PackedVector2Array([
			uc + Vector2(-16, 0), uc + Vector2(-12, -5), uc + Vector2(12, -5),
			uc + Vector2(17, 0), uc + Vector2(13, 5), uc + Vector2(-13, 5),
		]), iron, OUT, 1.4)
		bv.draw_line(uc + Vector2(-11.0, -2.2), uc + Vector2(12.0, -2.2), col, 2.2, true)
		bv.draw_circle(uc + Vector2(-6.5, 1.2), 1.8, cyan)
		bv.draw_circle(uc + Vector2(7.5, 1.2), 1.8, cyan)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-5, -4), uc + Vector2(5, -4), uc + Vector2(4, -14), uc + Vector2(-4, -14)]), shd, OUT, 1.3)
		bv.draw_line(uc + Vector2(0.0, -14.0), uc + Vector2(0.0, -21.0), steel, 2.2, true)
		bv.draw_line(uc + Vector2(0.0, -21.0), uc + Vector2(6.0, -21.0), steel, 2.2, true)
		bv.draw_circle(uc + Vector2(6.5, -21.0), 1.8, cyan)
		return

	if unit_key == "scout_ship":
		# Sleek pointed sloop with bowsprit + dual triangular jib & mainsail
		bv.draw_line(uc + Vector2(-15.0, 5.6), uc + Vector2(17.0, 5.6), wake, 2.0, true)
		bv.draw_line(uc + Vector2(14.0, -3.5), uc + Vector2(20.0, -6.5), wood_hi, 2.0, true)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-15, -3), uc + Vector2(17, -3), uc + Vector2(11, 5), uc + Vector2(-11, 5)]), wood_mid, OUT, 1.3)
		bv.draw_line(uc + Vector2(-12.0, -0.5), uc + Vector2(13.0, -0.5), col, 2.0, true)
		bv.draw_line(uc + Vector2(-1.0, -3.0), uc + Vector2(-1.0, -26.0), wood_dark, 2.2, true)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-1, -24), uc + Vector2(15, -6), uc + Vector2(-1, -7)]), cream, OUT, 1.1)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-1, -25), uc + Vector2(-13, -7), uc + Vector2(-1, -7)]), col, OUT, 1.2)
		_poly_outlined(bv, PackedVector2Array([uc + Vector2(-1, -26), uc + Vector2(6, -24), uc + Vector2(-1, -22)]), col.lightened(0.20), OUT, 0.9)
		return

	# Bomber Ship ("bomber_ship"): towering twin-mast cannon galleon with bow mortar & striped battle sails
	bv.draw_line(uc + Vector2(-20.0, 6.6), uc + Vector2(21.0, 6.6), wake, 2.4, true)
	# Wide warship hull + iron waterline armor + gold gunwale trim
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(-20, -6), uc + Vector2(20, -6),
		uc + Vector2(15, 6), uc + Vector2(-15, 6),
	]), shd, OUT, 1.5)
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(-17, 1), uc + Vector2(17, 1),
		uc + Vector2(15, 6), uc + Vector2(-15, 6),
	]), iron, OUT, 1.1)
	bv.draw_line(uc + Vector2(-19.0, -5.5), uc + Vector2(19.0, -5.5), gold, 2.2, true)
	# High armored stern castle (left)
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(-20, -6), uc + Vector2(-10, -6),
		uc + Vector2(-10, -15), uc + Vector2(-20, -15),
	]), wood_mid, OUT, 1.3)
	bv.draw_line(uc + Vector2(-20.5, -15.0), uc + Vector2(-9.5, -15.0), gold, 2.0, true)
	bv.draw_circle(uc + Vector2(-20.0, -12.0), 2.3, fire)
	# Broadside cannon barrels + heavy angled forward bow cannon
	for bx: float in [-6.0, 4.0]:
		bv.draw_rect(Rect2(uc + Vector2(bx - 1.5, -3.0), Vector2(4.0, 3.2)), iron, true)
		bv.draw_circle(uc + Vector2(bx + 2.5, -1.4), 1.4, gold)
	bv.draw_line(uc + Vector2(10.0, -6.0), uc + Vector2(21.0, -14.0), iron, 4.2, true)
	bv.draw_line(uc + Vector2(10.0, -6.0), uc + Vector2(20.0, -13.2), steel, 1.4, true)
	bv.draw_circle(uc + Vector2(21.2, -14.2), 2.4, fire)
	bv.draw_circle(uc + Vector2(21.2, -14.2), 1.2, gold)
	# Fore mast & wide square striped battle sail
	bv.draw_line(uc + Vector2(7.0, -6.0), uc + Vector2(7.0, -25.0), wood_dark, 2.2, true)
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(0, -23), uc + Vector2(15, -23),
		uc + Vector2(14, -9), uc + Vector2(0, -9),
	]), col, OUT, 1.2)
	bv.draw_line(uc + Vector2(0.8, -16.0), uc + Vector2(14.2, -16.0), cream, 2.8, true)
	# Main aft mast & towering striped battle sail + bomb emblem + battle pennant
	bv.draw_line(uc + Vector2(-5.0, -6.0), uc + Vector2(-5.0, -33.0), wood_dark, 2.6, true)
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(-14, -30), uc + Vector2(4, -30),
		uc + Vector2(5, -10), uc + Vector2(-15, -10),
	]), col, OUT, 1.3)
	bv.draw_line(uc + Vector2(-14.0, -24.5), uc + Vector2(4.0, -24.5), cream, 3.0, true)
	bv.draw_line(uc + Vector2(-14.5, -15.5), uc + Vector2(4.5, -15.5), cream, 3.0, true)
	bv.draw_circle(uc + Vector2(-5.0, -20.0), 3.6, iron)
	bv.draw_circle(uc + Vector2(-3.2, -23.2), 1.8, fire)
	_poly_outlined(bv, PackedVector2Array([
		uc + Vector2(-5, -33), uc + Vector2(5, -31), uc + Vector2(-5, -29),
	]), gold, OUT, 1.0)
