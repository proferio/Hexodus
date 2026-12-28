class_name IsoArtTerrain
extends RefCounted

const IMG_W := 96
const IMG_H := 72
const DIAMOND_CENTER := Vector2(48.0, 35.0)
const DIAMOND_HALF_W := 46.0
const DIAMOND_HALF_H := 23.0
const BLOCK_DEPTH := 10.0


static func build_all() -> Dictionary:
	var g0 := _build_grass(0)
	var f0 := _build_forest(0)
	var m0 := _build_mountain(0)
	var w0 := _build_water(0)
	var fog0 := _build_fog(0)
	return {
		"grass": g0,
		"grass_0": g0,
		"grass_1": _build_grass(1),
		"grass_2": _build_grass(2),
		"forest": f0,
		"forest_0": f0,
		"forest_1": _build_forest(1),
		"forest_2": _build_forest(2),
		"mountain": m0,
		"mountain_0": m0,
		"mountain_1": _build_mountain(1),
		"mountain_2": _build_mountain(2),
		"water": w0,
		"water_0": w0,
		"water_1": _build_water(1),
		"water_2": _build_water(2),
		"fog": fog0,
		"fog_0": fog0,
		"fog_1": _build_fog(1),
	}


static func _new_image() -> Image:
	var img := Image.create(IMG_W, IMG_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


static func _blend_pixel(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= IMG_W or y < 0 or y >= IMG_H:
		return
	if col.a <= 0.0:
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, Color(col.r, col.g, col.b, 1.0))
		return
	var dst := img.get_pixel(x, y)
	var out_a := col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.0001:
		return
	var inv_a := 1.0 / out_a
	var out_r := (col.r * col.a + dst.r * dst.a * (1.0 - col.a)) * inv_a
	var out_g := (col.g * col.a + dst.g * dst.a * (1.0 - col.a)) * inv_a
	var out_b := (col.b * col.a + dst.b * dst.a * (1.0 - col.a)) * inv_a
	img.set_pixel(x, y, Color(out_r, out_g, out_b, out_a))


static func _dist_to_segment_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.00001:
		return p.distance_squared_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var proj := a + ab * t
	return p.distance_squared_to(proj)


static func _fill_poly(img: Image, pts: PackedVector2Array, col: Color, aa: float = 0.9) -> void:
	var n := pts.size()
	if n < 3 or col.a <= 0.0:
		return

	var min_x := float(IMG_W)
	var min_y := float(IMG_H)
	var max_x := 0.0
	var max_y := 0.0
	for pt in pts:
		min_x = minf(min_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_x = maxf(max_x, pt.x)
		max_y = maxf(max_y, pt.y)

	var x0 := maxi(0, floori(min_x - aa - 1.0))
	var y0 := maxi(0, floori(min_y - aa - 1.0))
	var x1 := mini(IMG_W - 1, ceili(max_x + aa + 1.0))
	var y1 := mini(IMG_H - 1, ceili(max_y + aa + 1.0))
	var aa_sq := aa * aa

	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(px + 0.5, py + 0.5)
			var inside := Geometry2D.is_point_in_polygon(p, pts)
			var min_d_sq := 1e12
			for i in range(n):
				var j := (i + 1) % n
				var d_sq := _dist_to_segment_sq(p, pts[i], pts[j])
				if d_sq < min_d_sq:
					min_d_sq = d_sq

			if min_d_sq < aa_sq:
				var d := sqrt(min_d_sq)
				var sd := d if inside else -d
				var cov := clampf(sd / aa + 0.5, 0.0, 1.0)
				if cov > 0.0:
					_blend_pixel(img, px, py, Color(col.r, col.g, col.b, col.a * cov))
			elif inside:
				_blend_pixel(img, px, py, col)


static func _fill_circle(img: Image, center: Vector2, radius: float, col: Color, aa: float = 1.0) -> void:
	if radius <= 0.0 or col.a <= 0.0:
		return
	var x0 := maxi(0, floori(center.x - radius - aa - 1.0))
	var y0 := maxi(0, floori(center.y - radius - aa - 1.0))
	var x1 := mini(IMG_W - 1, ceili(center.x + radius + aa + 1.0))
	var y1 := mini(IMG_H - 1, ceili(center.y + radius + aa + 1.0))

	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(px + 0.5, py + 0.5)
			var d := p.distance_to(center)
			var cov := clampf((radius - d) / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_pixel(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _fill_ellipse(img: Image, center: Vector2, rx: float, ry: float, col: Color, aa: float = 1.0) -> void:
	if rx <= 0.0 or ry <= 0.0 or col.a <= 0.0:
		return
	var x0 := maxi(0, floori(center.x - rx - aa - 1.0))
	var y0 := maxi(0, floori(center.y - ry - aa - 1.0))
	var x1 := mini(IMG_W - 1, ceili(center.x + rx + aa + 1.0))
	var y1 := mini(IMG_H - 1, ceili(center.y + ry + aa + 1.0))

	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(px + 0.5, py + 0.5)
			var nx := (p.x - center.x) / rx
			var ny := (p.y - center.y) / ry
			var norm := sqrt(nx * nx + ny * ny)
			var sd := -minf(rx, ry)
			if norm > 0.0001:
				var gx := nx / rx
				var gy := ny / ry
				var grad := sqrt(gx * gx + gy * gy) / norm
				sd = (norm - 1.0) / maxf(grad, 0.0001)
			var cov := clampf(-sd / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_pixel(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _draw_line_aa(img: Image, a: Vector2, b: Vector2, col: Color, width: float = 1.2, aa: float = 0.85) -> void:
	if col.a <= 0.0:
		return
	var half_w := width * 0.5
	var pad := half_w + aa + 1.0
	var x0 := maxi(0, floori(minf(a.x, b.x) - pad))
	var y0 := maxi(0, floori(minf(a.y, b.y) - pad))
	var x1 := mini(IMG_W - 1, ceili(maxf(a.x, b.x) + pad))
	var y1 := mini(IMG_H - 1, ceili(maxf(a.y, b.y) + pad))

	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var p := Vector2(px + 0.5, py + 0.5)
			var d := sqrt(_dist_to_segment_sq(p, a, b))
			var cov := clampf((half_w - d) / aa + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_pixel(img, px, py, Color(col.r, col.g, col.b, col.a * cov))


static func _draw_diamond(
	img: Image,
	center: Vector2,
	half_w: float,
	half_h: float,
	top_col: Color,
	left_col: Color,
	right_col: Color,
	depth: float,
	rim_col: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var top := center + Vector2(0.0, -half_h)
	var right := center + Vector2(half_w, 0.0)
	var bottom := center + Vector2(0.0, half_h)
	var left := center + Vector2(-half_w, 0.0)

	if depth > 0.0:
		# Tuck shared upper/center edges slightly under foreground faces to eliminate AA seams.
		var left_face := PackedVector2Array([
			left + Vector2(0.0, -1.0),
			bottom + Vector2(0.8, -1.0),
			bottom + Vector2(0.8, depth),
			left + Vector2(0.0, depth),
		])
		_fill_poly(img, left_face, left_col)

		var right_face := PackedVector2Array([
			bottom + Vector2(0.0, -1.0),
			right + Vector2(0.0, -1.0),
			right + Vector2(0.0, depth),
			bottom + Vector2(0.0, depth),
		])
		_fill_poly(img, right_face, right_col)

	var top_face := PackedVector2Array([top, right, bottom, left])
	_fill_poly(img, top_face, top_col)

	if rim_col.a > 0.0:
		_draw_line_aa(img, left + Vector2(1.0, 0.0), top + Vector2(0.0, 0.8), rim_col, 1.1)
		_draw_line_aa(img, top + Vector2(0.0, 0.8), right + Vector2(-1.0, 0.0), Color(rim_col.r, rim_col.g, rim_col.b, rim_col.a * 0.55), 1.0)


static func _draw_turf_overhang(img: Image, center: Vector2, half_w: float, half_h: float, left_col: Color, right_col: Color, thickness: float = 2.2) -> void:
	var right := center + Vector2(half_w, 0.0)
	var bottom := center + Vector2(0.0, half_h)
	var left := center + Vector2(-half_w, 0.0)

	var left_lip := PackedVector2Array([
		left,
		bottom + Vector2(0.6, 0.0),
		bottom + Vector2(0.6, thickness),
		left + Vector2(0.0, thickness),
	])
	_fill_poly(img, left_lip, left_col)

	var right_lip := PackedVector2Array([
		bottom,
		right,
		right + Vector2(0.0, thickness),
		bottom + Vector2(0.0, thickness),
	])
	_fill_poly(img, right_lip, right_col)


static func _draw_grass_tuft(img: Image, base: Vector2, scale: float) -> void:
	var shadow := Color(0.22, 0.56, 0.19, 0.55)
	_fill_ellipse(img, base + Vector2(0.0, 0.8 * scale), 3.0 * scale, 1.4 * scale, shadow)

	var blade_dark := Color(0.28, 0.68, 0.22)
	var blade_light := Color(0.66, 0.94, 0.40)
	_fill_poly(img, PackedVector2Array([
		base + Vector2(-2.2 * scale, 0.0),
		base + Vector2(-0.6 * scale, -4.0 * scale),
		base + Vector2(0.2 * scale, 0.2 * scale),
	]), blade_light)
	_fill_poly(img, PackedVector2Array([
		base + Vector2(0.0, 0.2 * scale),
		base + Vector2(1.4 * scale, -4.6 * scale),
		base + Vector2(2.3 * scale, 0.0),
	]), blade_dark)


static func _draw_flower(img: Image, pos: Vector2, petal_col: Color) -> void:
	_fill_circle(img, pos + Vector2(-1.1, 0.0), 1.0, petal_col, 0.7)
	_fill_circle(img, pos + Vector2(1.1, 0.0), 1.0, petal_col, 0.7)
	_fill_circle(img, pos + Vector2(0.0, -1.0), 1.0, petal_col, 0.7)
	_fill_circle(img, pos + Vector2(0.0, 0.0), 0.75, Color(1.0, 0.88, 0.30), 0.6)


static func _build_grass(variant: int = 0) -> ImageTexture:
	var img := _new_image()
	_draw_diamond(
		img,
		DIAMOND_CENTER,
		DIAMOND_HALF_W,
		DIAMOND_HALF_H,
		Color(0.41, 0.81, 0.31) if variant != 2 else Color(0.43, 0.83, 0.32),
		Color(0.57, 0.38, 0.23),
		Color(0.41, 0.26, 0.15),
		BLOCK_DEPTH,
		Color(0.68, 0.96, 0.45, 0.7)
	)
	_draw_turf_overhang(img, DIAMOND_CENTER, DIAMOND_HALF_W, DIAMOND_HALF_H, Color(0.31, 0.67, 0.23), Color(0.22, 0.52, 0.18), 2.1)

	# Subtle sunlit grass sheen and low-poly texture patches
	if variant == 1:
		_fill_ellipse(img, Vector2(52.0, 32.0), 20.0, 9.0, Color(0.55, 0.90, 0.37, 0.36))
		_fill_ellipse(img, Vector2(36.0, 40.0), 11.0, 5.0, Color(0.32, 0.70, 0.24, 0.28))
		_draw_grass_tuft(img, Vector2(28.0, 36.0), 0.9)
		_draw_grass_tuft(img, Vector2(61.0, 35.0), 0.95)
		_draw_flower(img, Vector2(45.0, 30.0), Color(0.98, 0.96, 0.86))
		_draw_flower(img, Vector2(53.0, 42.0), Color(0.98, 0.78, 0.84))
	elif variant == 2:
		_fill_ellipse(img, Vector2(46.0, 36.0), 23.0, 10.5, Color(0.49, 0.87, 0.35, 0.34))
		_fill_ellipse(img, Vector2(38.0, 29.0), 9.0, 4.0, Color(0.30, 0.66, 0.23, 0.26))
		_draw_grass_tuft(img, Vector2(40.0, 30.0), 1.0)
		_draw_grass_tuft(img, Vector2(57.0, 40.0), 0.85)
		_fill_ellipse(img, Vector2(33.0, 41.0), 2.4, 1.3, Color(0.56, 0.60, 0.58, 0.85))
		_fill_ellipse(img, Vector2(36.5, 42.5), 1.5, 0.9, Color(0.45, 0.49, 0.48, 0.85))
	else:
		_fill_ellipse(img, Vector2(43.0, 31.0), 22.0, 10.0, Color(0.55, 0.90, 0.37, 0.36))
		_fill_ellipse(img, Vector2(58.0, 41.0), 12.0, 5.5, Color(0.32, 0.70, 0.24, 0.26))
		_draw_grass_tuft(img, Vector2(32.0, 33.0), 0.95)
		_draw_grass_tuft(img, Vector2(56.0, 29.0), 0.85)
		_draw_grass_tuft(img, Vector2(46.0, 43.0), 1.0)

	return ImageTexture.create_from_image(img)


static func _draw_pine_tree(img: Image, base: Vector2, scale: float) -> void:
	# Ground shadow
	_fill_ellipse(img, base + Vector2(1.5 * scale, 0.8 * scale), 6.2 * scale, 3.0 * scale, Color(0.11, 0.28, 0.12, 0.38))

	# Small brown trunk (lit left, shaded right)
	var trunk_h := 4.5 * scale
	var trunk_w := 1.6 * scale
	_fill_poly(img, PackedVector2Array([
		base + Vector2(-trunk_w, 0.5 * scale),
		base + Vector2(-trunk_w, -trunk_h),
		base + Vector2(0.3 * scale, -trunk_h),
		base + Vector2(0.3 * scale, 0.5 * scale),
	]), Color(0.49, 0.31, 0.17))
	_fill_poly(img, PackedVector2Array([
		base + Vector2(0.0, 0.5 * scale),
		base + Vector2(0.0, -trunk_h),
		base + Vector2(trunk_w, -trunk_h),
		base + Vector2(trunk_w, 0.5 * scale),
	]), Color(0.34, 0.20, 0.10))

	# Three stylized Polytopia-style triangular layered tiers
	var tiers := [
		{"y_bot": -3.2, "y_top": -12.5, "w": 8.6, "lit": Color(0.19, 0.66, 0.30), "dark": Color(0.09, 0.40, 0.18)},
		{"y_bot": -8.2, "y_top": -18.0, "w": 7.0, "lit": Color(0.24, 0.74, 0.35), "dark": Color(0.11, 0.46, 0.21)},
		{"y_bot": -13.6, "y_top": -23.5, "w": 5.0, "lit": Color(0.32, 0.83, 0.41), "dark": Color(0.14, 0.53, 0.24)},
	]

	for tier in tiers:
		var y_top: float = tier["y_top"]
		var y_bot: float = tier["y_bot"]
		var w: float = tier["w"]
		var lit_col: Color = tier["lit"]
		var dark_col: Color = tier["dark"]
		var apex := base + Vector2(0.0, y_top * scale)
		var bot_c := base + Vector2(0.0, (y_bot + 1.5) * scale)
		var bot_l := base + Vector2(-w * scale, y_bot * scale)
		var bot_r := base + Vector2(w * scale, y_bot * scale)

		# Lit left facet (extended slightly past center to avoid seam)
		_fill_poly(img, PackedVector2Array([apex, bot_c + Vector2(0.5, 0.0), bot_l]), lit_col)
		# Shaded right facet
		_fill_poly(img, PackedVector2Array([apex, bot_r, bot_c]), dark_col)
		# Crisp left-edge emerald rim highlight
		_draw_line_aa(img, apex + Vector2(-0.3, 0.6), bot_l + Vector2(0.6, -0.3), Color(0.55, 0.95, 0.55, 0.45), 0.9)


static func _build_forest(variant: int = 0) -> ImageTexture:
	var img := _new_image()
	_draw_diamond(
		img,
		DIAMOND_CENTER,
		DIAMOND_HALF_W,
		DIAMOND_HALF_H,
		Color(0.37, 0.76, 0.29),
		Color(0.57, 0.38, 0.23),
		Color(0.41, 0.26, 0.15),
		BLOCK_DEPTH,
		Color(0.64, 0.92, 0.42, 0.65)
	)
	_draw_turf_overhang(img, DIAMOND_CENTER, DIAMOND_HALF_W, DIAMOND_HALF_H, Color(0.28, 0.62, 0.21), Color(0.20, 0.48, 0.16), 2.1)

	# Soft mossy forest floor
	_fill_ellipse(img, Vector2(48.0, 35.0), 25.0, 12.0, Color(0.23, 0.55, 0.21, 0.45))

	# Back-to-front painter's order for pine grove variants
	if variant == 1:
		_draw_pine_tree(img, Vector2(47.0, 26.0), 0.84)
		_draw_pine_tree(img, Vector2(31.0, 35.0), 0.92)
		_draw_pine_tree(img, Vector2(63.0, 35.0), 0.90)
		_draw_pine_tree(img, Vector2(48.0, 44.0), 1.02)
	elif variant == 2:
		_draw_grass_tuft(img, Vector2(58.0, 38.0), 0.9)
		_draw_pine_tree(img, Vector2(37.0, 32.0), 1.04)
		_draw_pine_tree(img, Vector2(56.0, 31.0), 0.95)
	else:
		_draw_pine_tree(img, Vector2(33.0, 31.0), 0.92)
		_draw_pine_tree(img, Vector2(61.0, 30.0), 0.88)
		_draw_pine_tree(img, Vector2(47.0, 42.0), 1.06)

	return ImageTexture.create_from_image(img)


static func _build_mountain(variant: int = 0) -> ImageTexture:
	var img := _new_image()
	_draw_diamond(
		img,
		DIAMOND_CENTER,
		DIAMOND_HALF_W,
		DIAMOND_HALF_H,
		Color(0.44, 0.56, 0.44),
		Color(0.46, 0.49, 0.53),
		Color(0.32, 0.35, 0.39),
		BLOCK_DEPTH,
		Color(0.64, 0.74, 0.64, 0.55)
	)
	_draw_turf_overhang(img, DIAMOND_CENTER, DIAMOND_HALF_W, DIAMOND_HALF_H, Color(0.37, 0.46, 0.38), Color(0.28, 0.35, 0.30), 1.8)

	# Rocky scree base shadow
	_fill_ellipse(img, Vector2(49.0, 39.0), 27.0, 12.0, Color(0.28, 0.34, 0.32, 0.45))

	# Secondary left shoulder peak
	var s_apex := Vector2(31.0, 14.0)
	var s_left := Vector2(15.0, 35.0)
	var s_mid := Vector2(32.0, 40.0)
	var s_right := Vector2(46.0, 32.0)
	_fill_poly(img, PackedVector2Array([s_apex, s_mid + Vector2(0.6, 0.0), s_left]), Color(0.56, 0.61, 0.65))
	_fill_poly(img, PackedVector2Array([s_apex, s_right, s_mid]), Color(0.35, 0.40, 0.46))

	# Secondary snowcap
	_fill_poly(img, PackedVector2Array([
		s_apex,
		Vector2(31.5, 24.0),
		Vector2(27.0, 21.5),
		Vector2(24.5, 22.8),
	]), Color(0.96, 0.98, 1.0))
	_fill_poly(img, PackedVector2Array([
		s_apex,
		Vector2(37.0, 21.2),
		Vector2(34.0, 22.8),
		Vector2(31.5, 24.0),
	]), Color(0.75, 0.85, 0.94))

	# Main tall faceted low-poly mountain peak
	var x_shift := -3.0 if variant == 1 else (2.5 if variant == 2 else 0.0)
	var y_shift := -1.5 if variant == 1 else (1.5 if variant == 2 else 0.0)
	var m_apex := Vector2(51.0 + x_shift, 3.0 + y_shift)
	var m_left := Vector2(23.0 + x_shift * 0.5, 41.0)
	var m_ridge := Vector2(48.0 + x_shift * 0.7, 48.0)
	var m_right := Vector2(78.0, 36.0)

	# Lit left face (tucked past center ridge to avoid seam)
	var rock_lit := Color(0.56, 0.60, 0.66) if variant == 1 else Color(0.62, 0.67, 0.71)
	var rock_dark := Color(0.28, 0.33, 0.40) if variant == 1 else Color(0.33, 0.38, 0.45)
	_fill_poly(img, PackedVector2Array([m_apex, m_ridge + Vector2(0.6, 0.0), m_left]), rock_lit)
	# Subtle lower rock facet on left
	_fill_poly(img, PackedVector2Array([Vector2(37.0 + x_shift * 0.6, 22.0), m_ridge + Vector2(0.6, 0.0), m_left]), Color(0.54, 0.59, 0.64))
	# Shaded right face
	_fill_poly(img, PackedVector2Array([m_apex, m_right, m_ridge]), rock_dark)
	# Subtle deep crevice facet on right
	_fill_poly(img, PackedVector2Array([m_apex, m_right, Vector2(63.0, 42.0), m_ridge]), Color(0.30, 0.35, 0.42, 0.5))

	# Crisp jagged snowcap at the top
	var snow_l := Vector2(40.0 + x_shift * 0.8, 18.0 + y_shift * 0.5)
	var snow_l_notch := Vector2(44.5 + x_shift * 0.8, 16.2 + y_shift * 0.5)
	var snow_c := Vector2(49.8 + x_shift * 0.8, 20.5 + y_shift * 0.5)
	var snow_r_notch := Vector2(56.0 + x_shift * 0.8, 16.0 + y_shift * 0.5)
	var snow_r := Vector2(61.5 + x_shift * 0.8, 16.0 + y_shift * 0.5)

	_fill_poly(img, PackedVector2Array([m_apex, snow_c + Vector2(0.5, 0.0), snow_l_notch, snow_l]), Color(0.98, 0.99, 1.0))
	_fill_poly(img, PackedVector2Array([m_apex, snow_r, snow_r_notch, snow_c]), Color(0.77, 0.87, 0.96))

	# Crisp sunlit ridge highlights
	_draw_line_aa(img, m_apex + Vector2(-0.4, 0.8), m_left + Vector2(0.8, -0.8), Color(0.88, 0.94, 0.98, 0.55), 1.0)
	_draw_line_aa(img, m_apex + Vector2(0.0, 1.0), m_ridge + Vector2(0.0, -1.0), Color(0.85, 0.92, 0.98, 0.45), 0.9)

	return ImageTexture.create_from_image(img)


static func _build_water(variant: int = 0) -> ImageTexture:
	var img := _new_image()
	var water_center := DIAMOND_CENTER + Vector2(0.0, 4.0)
	var water_depth := 6.0

	_draw_diamond(
		img,
		water_center,
		DIAMOND_HALF_W,
		DIAMOND_HALF_H,
		Color(0.14, 0.55, 0.88),
		Color(0.09, 0.36, 0.67),
		Color(0.06, 0.24, 0.49),
		water_depth,
		Color(0.45, 0.84, 0.99, 0.72)
	)

	# Water surface depth gradient and sunlit shimmer
	_fill_ellipse(img, water_center + Vector2(-4.0 + float(variant) * 3.0, -3.5), 24.0, 10.5, Color(0.27, 0.70, 0.96, 0.42))
	_fill_ellipse(img, water_center + Vector2(10.0 - float(variant) * 3.0, 5.0), 14.0, 5.5, Color(0.10, 0.44, 0.78, 0.35))

	# Crisp light-blue wave/ripple highlights aligned to isometric axes
	var wave_hi := Color(0.72, 0.93, 1.0, 0.88)
	var wave_mid := Color(0.46, 0.82, 0.99, 0.72)

	if variant == 1:
		_draw_line_aa(img, Vector2(36.0, 35.0), Vector2(46.0, 30.0), wave_hi, 1.4)
		_draw_line_aa(img, Vector2(46.0, 30.0), Vector2(54.0, 34.0), wave_mid, 1.2)
		_draw_line_aa(img, Vector2(28.0, 45.0), Vector2(38.0, 40.0), wave_mid, 1.3)
		_draw_line_aa(img, Vector2(54.0, 44.0), Vector2(64.0, 39.0), wave_hi, 1.3)
	elif variant == 2:
		_draw_line_aa(img, Vector2(26.0, 36.0), Vector2(35.0, 31.5), wave_mid, 1.3)
		_draw_line_aa(img, Vector2(47.0, 32.0), Vector2(57.0, 27.0), wave_hi, 1.4)
		_draw_line_aa(img, Vector2(39.0, 46.0), Vector2(49.0, 41.0), wave_hi, 1.3)
	else:
		_draw_line_aa(img, Vector2(31.0, 32.0), Vector2(40.0, 27.5), wave_hi, 1.4)
		_draw_line_aa(img, Vector2(40.0, 27.5), Vector2(47.0, 31.0), wave_mid, 1.2)

		_draw_line_aa(img, Vector2(51.0, 38.0), Vector2(61.0, 33.0), wave_hi, 1.4)
		_draw_line_aa(img, Vector2(61.0, 33.0), Vector2(67.0, 36.0), wave_mid, 1.2)

		_draw_line_aa(img, Vector2(26.0, 43.0), Vector2(35.0, 38.5), wave_mid, 1.3)
		_draw_line_aa(img, Vector2(42.0, 48.5), Vector2(52.0, 43.5), wave_hi, 1.4)
		_draw_line_aa(img, Vector2(52.0, 43.5), Vector2(58.0, 46.5), wave_mid, 1.1)

	# Subtle bevel sparkle along bottom-left and bottom-right water edges
	_draw_line_aa(img, Vector2(12.0, 44.0), Vector2(28.0, 52.0), Color(0.32, 0.74, 0.97, 0.45), 1.0)
	_draw_line_aa(img, Vector2(64.0, 54.0), Vector2(80.0, 46.0), Color(0.22, 0.58, 0.86, 0.40), 1.0)

	return ImageTexture.create_from_image(img)


static func _build_fog(variant: int = 0) -> ImageTexture:
	var img := _new_image()
	_draw_diamond(
		img,
		DIAMOND_CENTER,
		DIAMOND_HALF_W,
		DIAMOND_HALF_H,
		Color(0.55, 0.67, 0.81),
		Color(0.41, 0.52, 0.67),
		Color(0.31, 0.41, 0.56),
		BLOCK_DEPTH,
		Color(0.72, 0.83, 0.94, 0.6)
	)

	# Soft mist shadow on the slate-blue base
	_fill_ellipse(img, Vector2(49.0, 38.0), 27.0, 12.5, Color(0.42, 0.54, 0.70, 0.48))

	# Fluffy layered Polytopia-style cloud puffs (under-shadow -> light-blue body -> bright white crown)
	var dx := 2.0 if variant == 1 else 0.0
	var dy := -1.5 if variant == 1 else 0.0
	var puffs := [
		{"pos": Vector2(33.0 + dx, 28.0 + dy), "r": 7.5},
		{"pos": Vector2(61.0 - dx, 28.5 - dy), "r": 7.2},
		{"pos": Vector2(47.0, 26.5 + dy), "r": 8.6},
		{"pos": Vector2(27.0 + dx, 35.5), "r": 6.4},
		{"pos": Vector2(67.0 - dx, 35.5), "r": 6.2},
		{"pos": Vector2(38.0 - dx * 0.5, 38.0), "r": 8.2},
		{"pos": Vector2(56.5 + dx * 0.5, 37.5), "r": 8.0},
		{"pos": Vector2(47.5, 35.5 - dy), "r": 9.8},
	]

	# Layer 1: Soft slate-blue under-shadow
	for puff in puffs:
		var pos: Vector2 = puff["pos"]
		var r: float = puff["r"]
		_fill_circle(img, pos + Vector2(0.8, 2.2), r * 1.02, Color(0.67, 0.79, 0.92, 0.85))

	# Layer 2: Cool light-blue cloud midtone
	for puff in puffs:
		var pos: Vector2 = puff["pos"]
		var r: float = puff["r"]
		_fill_circle(img, pos + Vector2(0.0, 0.6), r, Color(0.86, 0.93, 0.99))

	# Layer 3: Crisp sunlit white cloud crowns
	for puff in puffs:
		var pos: Vector2 = puff["pos"]
		var r: float = puff["r"]
		_fill_circle(img, pos + Vector2(-1.1, -1.3), r * 0.78, Color(0.98, 0.99, 1.0))

	return ImageTexture.create_from_image(img)
