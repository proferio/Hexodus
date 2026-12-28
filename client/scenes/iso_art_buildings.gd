class_name IsoArtBuildings
extends RefCounted

const TEX_SIZE := 64
const OUTLINE := Color("#1b1e28")
const SHADOW_COLOR := Color(0.06, 0.08, 0.14, 0.30)

# Neutral tint-ready palette for progressive cities
const C_TOP := Color("#ffffff")
const C_LIGHT := Color("#edf1f7")
const C_MID := Color("#d2d9e4")
const C_SHADE := Color("#aeb7c7")
const C_DARK := Color("#7b8599")
const C_DOOR := Color("#232836")


static func build_all() -> Dictionary:
	return {
		"city_1": _build_city_1(),
		"city_2": _build_city_2(),
		"city_3": _build_city_3(),
		"city_4": _build_city_4(),
		"wall": _build_wall(),
		"ruins": _build_ruins(),
		"monument": _build_monument(),
		"fruit": _build_fruit(),
		"animal": _build_animal(),
		"ore": _build_ore(),
		"fish": _build_fish(),
		"whale": _build_whale(),
		"crops": _build_crops(),
		"lumber_hut": _build_lumber_hut(),
		"farm": _build_farm(),
		"mine": _build_mine(),
		"port": _build_port(),
		"sawmill": _build_sawmill(),
		"windmill": _build_windmill(),
		"forge": _build_forge(),
		"market": _build_market(),
	}


# ============================================================================
# Rasterization & Isometric Geometry Helpers
# ============================================================================

static func _new_img(w: int = TEX_SIZE, h: int = TEX_SIZE) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


static func _finish(img: Image, add_outline: bool = true) -> ImageTexture:
	if add_outline:
		_add_silhouette_outline(img, OUTLINE)
	return ImageTexture.create_from_image(img)


static func _plot(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or x >= img.get_width() or y < 0 or y >= img.get_height():
		return
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
		return
	if c.a <= 0.001:
		return
	var dst := img.get_pixel(x, y)
	var sa := c.a
	var da := dst.a
	var oa := sa + da * (1.0 - sa)
	if oa <= 0.0001:
		return
	var inv := 1.0 - sa
	var r := (c.r * sa + dst.r * da * inv) / oa
	var g := (c.g * sa + dst.g * da * inv) / oa
	var b := (c.b * sa + dst.b * da * inv) / oa
	img.set_pixel(x, y, Color(r, g, b, oa))


static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(img.get_width(), x + w)
	var y1 := mini(img.get_height(), y + h)
	for py in range(y0, y1):
		for px in range(x0, x1):
			_plot(img, px, py, c)


static func _fill_poly(img: Image, pts: PackedVector2Array, c: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var min_y := pts[0].y
	var max_y := pts[0].y
	for i in range(1, n):
		min_y = minf(min_y, pts[i].y)
		max_y = maxf(max_y, pts[i].y)
	var y0 := maxi(0, floori(min_y))
	var y1 := mini(img.get_height() - 1, ceili(max_y))
	var xs: Array[float] = []
	for py in range(y0, y1 + 1):
		xs.clear()
		var sy := float(py) + 0.5
		for i in range(n):
			var p0 := pts[i]
			var p1 := pts[(i + 1) % n]
			if (p0.y <= sy and p1.y > sy) or (p1.y <= sy and p0.y > sy):
				var ix := p0.x + (sy - p0.y) * (p1.x - p0.x) / (p1.y - p0.y)
				xs.append(ix)
		if xs.size() < 2:
			continue
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			var px0 := maxi(0, ceili(xs[i] - 0.5))
			var px1 := mini(img.get_width() - 1, floori(xs[i + 1] - 0.5))
			for px in range(px0, px1 + 1):
				_plot(img, px, py, c)


static func _draw_line(img: Image, p0: Vector2, p1: Vector2, c: Color, radius: float = 0.65) -> void:
	var min_x := maxi(0, floori(minf(p0.x, p1.x) - radius - 1.0))
	var max_x := mini(img.get_width() - 1, ceili(maxf(p0.x, p1.x) + radius + 1.0))
	var min_y := maxi(0, floori(minf(p0.y, p1.y) - radius - 1.0))
	var max_y := mini(img.get_height() - 1, ceili(maxf(p0.y, p1.y) + radius + 1.0))
	var ab := p1 - p0
	var len_sq := ab.length_squared()
	var r_sq := radius * radius
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			var pt := Vector2(float(px) + 0.5, float(py) + 0.5)
			var t := 0.0 if len_sq <= 0.0001 else clampf((pt - p0).dot(ab) / len_sq, 0.0, 1.0)
			var closest := p0 + ab * t
			if pt.distance_squared_to(closest) <= r_sq:
				_plot(img, px, py, c)


static func _stroke_poly(img: Image, pts: PackedVector2Array, c: Color, radius: float = 0.6) -> void:
	var n := pts.size()
	for i in range(n):
		_draw_line(img, pts[i], pts[(i + 1) % n], c, radius)


static func _fill_circle(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	var x0 := maxi(0, floori(cx - r))
	var x1 := mini(img.get_width() - 1, ceili(cx + r))
	var y0 := maxi(0, floori(cy - r))
	var y1 := mini(img.get_height() - 1, ceili(cy + r))
	var r_sq := r * r
	for py in range(y0, y1 + 1):
		var dy := (float(py) + 0.5) - cy
		for px in range(x0, x1 + 1):
			var dx := (float(px) + 0.5) - cx
			if dx * dx + dy * dy <= r_sq:
				_plot(img, px, py, c)


static func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var x0 := maxi(0, floori(cx - rx))
	var x1 := mini(img.get_width() - 1, ceili(cx + rx))
	var y0 := maxi(0, floori(cy - ry))
	var y1 := mini(img.get_height() - 1, ceili(cy + ry))
	for py in range(y0, y1 + 1):
		var ny := ((float(py) + 0.5) - cy) / ry
		for px in range(x0, x1 + 1):
			var nx := ((float(px) + 0.5) - cx) / rx
			if nx * nx + ny * ny <= 1.0:
				_plot(img, px, py, c)


static func _add_silhouette_outline(img: Image, outline_c: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in range(h):
		for x in range(w):
			solid[y * w + x] = 1 if img.get_pixel(x, y).a >= 0.72 else 0
	for y in range(h):
		for x in range(w):
			if solid[y * w + x] == 1:
				continue
			var has_neighbor := false
			if x > 0 and solid[y * w + x - 1] == 1:
				has_neighbor = true
			elif x + 1 < w and solid[y * w + x + 1] == 1:
				has_neighbor = true
			elif y > 0 and solid[(y - 1) * w + x] == 1:
				has_neighbor = true
			elif y + 1 < h and solid[(y + 1) * w + x] == 1:
				has_neighbor = true
			if has_neighbor:
				_plot(img, x, y, outline_c)


static func _iso_prism(
	img: Image,
	cx: float,
	base_y: float,
	w_left: float,
	w_right: float,
	h: float,
	top_c: Color,
	left_c: Color,
	right_c: Color,
	edge_c: Color = Color(0, 0, 0, 0),
	bevel_c: Color = Color(0, 0, 0, 0)
) -> void:
	var s := Vector2(cx, base_y)
	var w := Vector2(cx - w_left, base_y - w_left * 0.5)
	var e := Vector2(cx + w_right, base_y - w_right * 0.5)
	var n := Vector2(cx - w_left + w_right, base_y - (w_left + w_right) * 0.5)
	var up := Vector2(0.0, -h)
	var ts := s + up
	var tw := w + up
	var te := e + up
	var tn := n + up

	_fill_poly(img, PackedVector2Array([tw, ts, s, w]), left_c)
	_fill_poly(img, PackedVector2Array([ts, te, e, s]), right_c)
	_fill_poly(img, PackedVector2Array([tn, te, ts, tw]), top_c)

	if bevel_c.a > 0.01:
		_draw_line(img, tw, ts, bevel_c, 0.55)
		_draw_line(img, ts, te, bevel_c, 0.55)
	if edge_c.a > 0.01:
		_draw_line(img, ts, s, edge_c, 0.55)
		_draw_line(img, tw, w, edge_c, 0.55)
		_draw_line(img, te, e, edge_c, 0.55)
		_draw_line(img, w, s, edge_c, 0.55)
		_draw_line(img, s, e, edge_c, 0.55)
		_draw_line(img, tn, tw, edge_c, 0.55)
		_draw_line(img, tn, te, edge_c, 0.55)


static func _iso_pyramid(
	img: Image,
	cx: float,
	base_y: float,
	w_left: float,
	w_right: float,
	peak_h: float,
	left_c: Color,
	right_c: Color,
	edge_c: Color = Color(0, 0, 0, 0)
) -> void:
	var s := Vector2(cx, base_y)
	var w := Vector2(cx - w_left, base_y - w_left * 0.5)
	var e := Vector2(cx + w_right, base_y - w_right * 0.5)
	var n := Vector2(cx - w_left + w_right, base_y - (w_left + w_right) * 0.5)
	var p := (w + e) * 0.5 + Vector2(0.0, -peak_h)
	_fill_poly(img, PackedVector2Array([w, n, p]), left_c.darkened(0.08))
	_fill_poly(img, PackedVector2Array([n, e, p]), right_c.darkened(0.08))
	_fill_poly(img, PackedVector2Array([w, s, p]), left_c)
	_fill_poly(img, PackedVector2Array([s, e, p]), right_c)
	if edge_c.a > 0.01:
		_draw_line(img, s, p, edge_c, 0.55)
		_draw_line(img, w, s, edge_c, 0.55)
		_draw_line(img, s, e, edge_c, 0.55)
		_draw_line(img, w, p, edge_c, 0.55)
		_draw_line(img, e, p, edge_c, 0.55)


static func _iso_gable_roof(
	img: Image,
	cx: float,
	base_y: float,
	w_left: float,
	w_right: float,
	peak_h: float,
	ridge_along_left: bool,
	front_c: Color,
	back_c: Color,
	gable_c: Color,
	edge_c: Color = Color(0, 0, 0, 0)
) -> void:
	var s := Vector2(cx, base_y)
	var w := Vector2(cx - w_left, base_y - w_left * 0.5)
	var e := Vector2(cx + w_right, base_y - w_right * 0.5)
	var n := Vector2(cx - w_left + w_right, base_y - (w_left + w_right) * 0.5)
	if ridge_along_left:
		var p_se := (s + e) * 0.5 + Vector2(0.0, -peak_h)
		var p_nw := (w + n) * 0.5 + Vector2(0.0, -peak_h)
		_fill_poly(img, PackedVector2Array([e, n, p_nw, p_se]), back_c)
		_fill_poly(img, PackedVector2Array([s, e, p_se]), gable_c)
		_fill_poly(img, PackedVector2Array([w, s, p_se, p_nw]), front_c)
		if edge_c.a > 0.01:
			_draw_line(img, p_nw, p_se, edge_c, 0.55)
			_draw_line(img, s, p_se, edge_c, 0.55)
			_draw_line(img, e, p_se, edge_c, 0.55)
			_draw_line(img, w, s, edge_c, 0.55)
	else:
		var p_sw := (w + s) * 0.5 + Vector2(0.0, -peak_h)
		var p_ne := (n + e) * 0.5 + Vector2(0.0, -peak_h)
		_fill_poly(img, PackedVector2Array([w, n, p_ne, p_sw]), back_c)
		_fill_poly(img, PackedVector2Array([w, s, p_sw]), gable_c)
		_fill_poly(img, PackedVector2Array([s, e, p_ne, p_sw]), front_c)
		if edge_c.a > 0.01:
			_draw_line(img, p_sw, p_ne, edge_c, 0.55)
			_draw_line(img, w, p_sw, edge_c, 0.55)
			_draw_line(img, s, p_sw, edge_c, 0.55)
			_draw_line(img, s, e, edge_c, 0.55)


static func _iso_door(img: Image, cx: float, base_y: float, on_right: bool, w: float, h: float, c: Color) -> void:
	var slope := -0.5 if on_right else 0.5
	var p0 := Vector2(cx - w * 0.5, base_y - w * 0.5 * slope)
	var p1 := Vector2(cx + w * 0.5, base_y + w * 0.5 * slope)
	var p2 := p1 + Vector2(0.0, -h)
	var p3 := p0 + Vector2(0.0, -h)
	_fill_poly(img, PackedVector2Array([p0, p1, p2, p3]), c)


static func _draw_banner(img: Image, top_pt: Vector2, dir: float, c: Color) -> void:
	var pole_top := top_pt + Vector2(0.0, -5.0)
	_draw_line(img, top_pt, pole_top, OUTLINE, 0.55)
	var flag := PackedVector2Array([
		pole_top,
		pole_top + Vector2(6.5 * dir, 1.3),
		pole_top + Vector2(4.6 * dir, 2.6),
		pole_top + Vector2(6.5 * dir, 3.9),
		pole_top + Vector2(0.0, 3.9),
	])
	_fill_poly(img, flag, c)
	_stroke_poly(img, flag, OUTLINE, 0.45)


# ============================================================================
# 1. Progressive Cities (Tint-Ready: White / Light Grey / #1b1e28 Outline)
# ============================================================================

static func _build_city_1() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 52.0, 19.0, 8.0, SHADOW_COLOR)

	# Stone foundation plinth
	_iso_prism(img, 32.0, 55.0, 15.0, 16.0, 4.0, C_MID, C_MID, C_DARK, OUTLINE)
	# Main village hut body
	_iso_prism(img, 32.0, 51.0, 13.0, 14.0, 13.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)

	# Cozy arched gate on front-left face
	_iso_door(img, 25.5, 47.8, false, 4.8, 7.2, C_DOOR)
	# Light stone gate frame
	_draw_line(img, Vector2(23.0, 46.5), Vector2(23.0, 39.5), C_TOP, 0.55)
	_draw_line(img, Vector2(23.0, 39.5), Vector2(28.0, 42.0), C_TOP, 0.55)

	# Window on front-right face
	_iso_door(img, 39.0, 45.0, true, 3.5, 3.8, C_DOOR)
	_iso_door(img, 39.0, 45.6, true, 4.2, 0.8, C_TOP)

	# Pitched overhanging roof
	_iso_gable_roof(img, 32.0, 39.5, 15.5, 16.5, 12.5, true, C_TOP, C_MID, C_LIGHT, OUTLINE)
	# Highlight ridge
	_draw_line(img, Vector2(24.8, 15.1), Vector2(40.2, 22.9), C_TOP, 0.7)
	# Small chimney peeking from roof
	_iso_prism(img, 27.0, 23.5, 2.3, 2.3, 6.0, C_MID, C_MID, C_DARK, OUTLINE)
	return _finish(img)


static func _build_city_2() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 22.0, 9.0, SHADOW_COLOR)

	# Base courtyard plinth
	_iso_prism(img, 32.0, 56.0, 19.0, 19.0, 3.5, C_MID, C_MID, C_DARK, OUTLINE)

	# Central town hall
	_iso_prism(img, 32.0, 48.0, 12.0, 12.0, 15.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	_iso_gable_roof(img, 32.0, 33.0, 13.0, 13.0, 9.0, true, C_TOP, C_MID, C_LIGHT, OUTLINE)

	# Left tower
	_iso_prism(img, 20.0, 50.0, 6.5, 6.5, 21.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 20.0, 29.0, 7.5, 7.5, 10.0, C_TOP, C_MID, OUTLINE)
	_iso_door(img, 17.5, 42.0, false, 2.0, 3.5, C_DOOR)

	# Right tower
	_iso_prism(img, 44.0, 50.0, 6.5, 6.5, 21.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 44.0, 29.0, 7.5, 7.5, 10.0, C_TOP, C_MID, OUTLINE)
	_iso_door(img, 46.5, 42.0, true, 2.0, 3.5, C_DOOR)

	# Front central archway gatehouse
	_iso_prism(img, 32.0, 54.0, 7.5, 7.5, 12.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_door(img, 28.5, 52.2, false, 4.6, 7.5, C_DOOR)
	_iso_door(img, 35.5, 52.2, true, 3.2, 4.0, C_DOOR)
	# Small central spire finial
	_fill_circle(img, 20.0, 15.5, 1.2, C_TOP)
	_fill_circle(img, 44.0, 15.5, 1.2, C_TOP)
	return _finish(img)


static func _build_city_3() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 54.0, 24.0, 10.0, SHADOW_COLOR)

	# Outer fortified stone keep base
	_iso_prism(img, 32.0, 56.0, 20.0, 20.0, 12.0, C_MID, C_LIGHT, C_SHADE, OUTLINE)

	# Central tall fortified keep + spire
	_iso_prism(img, 32.0, 44.0, 10.5, 10.5, 18.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	# Keep battlements along front edges
	for i in range(3):
		var d := 2.0 + float(i) * 3.5
		_iso_prism(img, 32.0 - d, 26.0 - d * 0.5, 1.6, 1.6, 2.4, C_TOP, C_TOP, C_MID, OUTLINE)
		_iso_prism(img, 32.0 + d, 26.0 - d * 0.5, 1.6, 1.6, 2.4, C_TOP, C_TOP, C_MID, OUTLINE)
	_iso_pyramid(img, 32.0, 24.0, 8.8, 8.8, 11.5, C_TOP, C_MID, OUTLINE)
	_draw_banner(img, Vector2(32.0, 8.1), 1.0, C_TOP)

	# Left bastion turret
	_iso_prism(img, 16.0, 48.0, 6.0, 6.0, 17.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_prism(img, 13.5, 31.0, 2.0, 2.0, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)
	_iso_prism(img, 18.5, 31.0, 2.0, 2.0, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)

	# Right bastion turret
	_iso_prism(img, 48.0, 48.0, 6.0, 6.0, 17.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_prism(img, 45.5, 31.0, 2.0, 2.0, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)
	_iso_prism(img, 50.5, 31.0, 2.0, 2.0, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)

	# Front gatehouse & battlement merlons
	_iso_prism(img, 32.0, 57.0, 7.5, 7.5, 13.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_door(img, 28.5, 55.2, false, 4.8, 8.2, C_DOOR)
	# Portcullis bars
	_draw_line(img, Vector2(27.0, 53.5), Vector2(27.0, 47.2), C_MID, 0.45)
	_draw_line(img, Vector2(29.8, 55.0), Vector2(29.8, 48.6), C_MID, 0.45)
	# Wall merlons along front edges
	for k in [1, 2]:
		var d := float(k) * 5.0
		_iso_prism(img, 32.0 - 7.5 - d, 44.0 - 3.7 - d * 0.5, 1.8, 1.8, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)
		_iso_prism(img, 32.0 + 7.5 + d, 44.0 - 3.7 - d * 0.5, 1.8, 1.8, 2.5, C_TOP, C_TOP, C_MID, OUTLINE)

	# Arrow slit windows
	_iso_door(img, 28.0, 35.0, false, 1.6, 4.0, C_DOOR)
	_iso_door(img, 36.0, 35.0, true, 1.6, 4.0, C_DOOR)
	return _finish(img)


static func _build_city_4() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 55.0, 25.0, 10.5, SHADOW_COLOR)

	# Grand stepped citadel terrace
	_iso_prism(img, 32.0, 58.0, 23.0, 23.0, 6.0, C_MID, C_LIGHT, C_DARK, OUTLINE)
	_iso_prism(img, 32.0, 52.0, 18.5, 18.5, 12.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)

	# Left spire tower
	_iso_prism(img, 18.0, 47.0, 6.0, 6.0, 20.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 18.0, 27.0, 6.8, 6.8, 10.0, C_TOP, C_MID, OUTLINE)
	_draw_banner(img, Vector2(18.0, 13.6), -1.0, C_TOP)

	# Right spire tower
	_iso_prism(img, 46.0, 47.0, 6.0, 6.0, 20.0, C_LIGHT, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 46.0, 27.0, 6.8, 6.8, 10.0, C_TOP, C_MID, OUTLINE)
	_draw_banner(img, Vector2(46.0, 13.6), 1.0, C_TOP)

	# Towering central palace citadel + main spire
	_iso_prism(img, 32.0, 43.0, 9.0, 9.0, 20.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 32.0, 23.0, 9.2, 9.2, 11.0, C_TOP, C_MID, OUTLINE)
	_draw_banner(img, Vector2(32.0, 7.4), 1.0, C_TOP)

	# Ornate front palace portico
	_iso_prism(img, 32.0, 58.0, 8.5, 8.5, 13.0, C_TOP, C_LIGHT, C_SHADE, OUTLINE)
	_iso_pyramid(img, 32.0, 45.0, 8.5, 8.5, 5.5, C_TOP, C_MID, OUTLINE)
	_iso_door(img, 28.0, 56.0, false, 4.6, 8.0, C_DOOR)
	_iso_door(img, 36.0, 56.0, true, 4.6, 8.0, C_DOOR)

	# Palace colonnade windows
	_iso_door(img, 22.0, 46.0, false, 2.2, 4.8, C_DOOR)
	_iso_door(img, 42.0, 46.0, true, 2.2, 4.8, C_DOOR)
	_iso_door(img, 29.0, 32.0, false, 2.2, 5.0, C_DOOR)
	_iso_door(img, 35.0, 32.0, true, 2.2, 5.0, C_DOOR)
	return _finish(img)


static func _build_wall() -> ImageTexture:
	var img := _new_img()
	var w_top := Color("#f0f4fa")
	var w_left := Color("#d8e0ec")
	var w_right := Color("#9ea9bc")
	var w_dark := Color("#747e91")

	# Draw back walls (NW & NE) leaving center open for the city
	for i in range(4):
		var t := float(i) * 5.2
		_iso_prism(img, 12.0 + t, 36.0 - t * 0.5, 2.6, 2.6, 7.0, w_top, w_left, w_right, OUTLINE)
		if i % 2 == 0:
			_iso_prism(img, 12.0 + t, 29.0 - t * 0.5, 2.0, 2.0, 2.5, w_top, w_left, w_right, OUTLINE)
		_iso_prism(img, 52.0 - t, 36.0 - t * 0.5, 2.6, 2.6, 7.0, w_top, w_left, w_right, OUTLINE)
		if i % 2 == 0:
			_iso_prism(img, 52.0 - t, 29.0 - t * 0.5, 2.0, 2.0, 2.5, w_top, w_left, w_right, OUTLINE)

	# Back corner bastion
	_iso_prism(img, 32.0, 26.0, 3.6, 3.6, 9.0, w_top, w_left, w_right, OUTLINE)

	# Side corner bastions (West & East)
	_iso_prism(img, 9.0, 38.0, 3.8, 3.8, 9.5, w_top, w_left, w_right, OUTLINE)
	_iso_prism(img, 55.0, 38.0, 3.8, 3.8, 9.5, w_top, w_left, w_right, OUTLINE)

	# Front walls (SW & SE) with stone battlements
	for i in range(1, 5):
		var t := float(i) * 4.8
		_iso_prism(img, 10.0 + t, 38.5 + t * 0.5, 2.7, 2.7, 7.5, w_top, w_left, w_right, OUTLINE)
		if i % 2 == 1:
			_iso_prism(img, 10.0 + t, 31.0 + t * 0.5, 2.0, 2.0, 2.5, w_top, w_left, w_right, OUTLINE)
		_iso_prism(img, 54.0 - t, 38.5 + t * 0.5, 2.7, 2.7, 7.5, w_top, w_left, w_right, OUTLINE)
		if i % 2 == 1:
			_iso_prism(img, 54.0 - t, 31.0 + t * 0.5, 2.0, 2.0, 2.5, w_top, w_left, w_right, OUTLINE)

	# Front gate bastion at South
	_iso_prism(img, 32.0, 50.0, 4.2, 4.2, 10.0, w_top, w_left, w_right, OUTLINE)
	_iso_door(img, 30.2, 49.0, false, 3.0, 5.2, w_dark)
	return _finish(img)


static func _build_ruins() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 22.0, 9.0, SHADOW_COLOR)

	var st_top := Color("#b8c0cc")
	var st_left := Color("#9ba3b2")
	var st_right := Color("#6f7887")
	var gold_hi := Color("#fff0a8")
	var gold_mid := Color("#f4c438")
	var gold_dark := Color("#c48b1c")
	var moss_hi := Color("#78c958")
	var moss_mid := Color("#4c963c")
	var moss_dark := Color("#326928")

	# Weathered stepped temple platform
	_iso_prism(img, 32.0, 56.0, 19.0, 19.0, 4.5, st_top, st_left, st_right, OUTLINE)
	_iso_prism(img, 32.0, 51.5, 13.5, 13.5, 3.5, st_top, st_left, st_right, OUTLINE)

	# Broken back-left & front-right columns
	_iso_prism(img, 18.0, 45.0, 3.2, 3.2, 13.0, st_top, st_left, st_right, OUTLINE)
	_iso_prism(img, 45.0, 45.0, 3.2, 3.2, 17.0, st_top, st_left, st_right, OUTLINE)
	_iso_prism(img, 45.0, 28.0, 3.8, 3.8, 2.2, gold_hi, gold_mid, gold_dark, OUTLINE)

	# Central ancient obelisk
	_iso_prism(img, 32.0, 47.0, 5.8, 5.8, 22.0, st_top, st_left, st_right, OUTLINE)
	# Gold collar trim band
	_iso_prism(img, 32.0, 28.0, 6.2, 6.2, 2.5, gold_hi, gold_mid, gold_dark, OUTLINE)
	# Golden pyramidion capstone
	_iso_pyramid(img, 32.0, 25.0, 6.0, 6.0, 9.5, gold_mid, gold_dark, OUTLINE)
	_draw_line(img, Vector2(32.0, 25.0), Vector2(32.0, 15.5), gold_hi, 0.55)

	# Carved stone cracks / runes
	_draw_line(img, Vector2(29.0, 33.0), Vector2(29.0, 41.0), Color("#464d59"), 0.55)
	_draw_line(img, Vector2(35.0, 34.0), Vector2(35.0, 42.0), Color("#464d59"), 0.55)

	# Fallen stone block in front
	_iso_prism(img, 24.0, 54.0, 3.0, 3.5, 3.0, st_top, st_left, st_right, OUTLINE)

	# Creeping emerald moss clusters
	_fill_circle(img, 18.0, 45.0, 3.2, moss_mid)
	_fill_circle(img, 17.0, 44.0, 1.8, moss_hi)
	_fill_circle(img, 21.0, 52.0, 2.8, moss_dark)
	_fill_circle(img, 22.0, 51.0, 2.0, moss_mid)
	_fill_circle(img, 39.0, 50.0, 3.0, moss_mid)
	_fill_circle(img, 38.0, 49.0, 1.6, moss_hi)
	_fill_circle(img, 32.0, 44.0, 2.5, moss_mid)
	_fill_circle(img, 45.0, 43.0, 2.4, moss_dark)
	return _finish(img)

static func _build_monument() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 54.0, 21.0, 8.5, SHADOW_COLOR)

	var m_top := Color("#f7f9fc")
	var m_left := Color("#dde4ef")
	var m_right := Color("#aeb9cc")
	var g_hi := Color("#fff3b0")
	var g_mid := Color("#f5c236")
	var g_dark := Color("#bf8418")
	var gem_hi := Color("#9cf8ff")
	var gem_mid := Color("#30a8f0")

	# Two-tier white marble plinth
	_iso_prism(img, 32.0, 56.0, 18.0, 18.0, 4.5, m_top, m_left, m_right, OUTLINE)
	_iso_prism(img, 32.0, 51.5, 13.0, 13.0, 4.0, m_top, m_left, m_right, OUTLINE)

	# Four small corner gold finials
	_iso_prism(img, 18.5, 49.0, 2.4, 2.4, 5.0, g_hi, g_mid, g_dark, OUTLINE)
	_iso_prism(img, 45.5, 49.0, 2.4, 2.4, 5.0, g_hi, g_mid, g_dark, OUTLINE)

	# Tall golden obelisk shaft + stepped collar + glowing apex
	_iso_prism(img, 32.0, 47.5, 6.8, 6.8, 25.0, g_hi, g_mid, g_dark, OUTLINE)
	_iso_prism(img, 32.0, 24.5, 7.6, 7.6, 2.5, m_top, m_left, m_right, OUTLINE)
	_iso_pyramid(img, 32.0, 22.0, 6.8, 6.8, 12.0, g_mid, g_dark, OUTLINE)
	_draw_line(img, Vector2(32.0, 22.0), Vector2(32.0, 10.0), g_hi, 0.7)

	# Glowing sapphire crest inlaid on front pedestal
	_fill_circle(img, 32.0, 39.0, 2.8, OUTLINE)
	_fill_circle(img, 32.0, 39.0, 2.0, gem_mid)
	_fill_circle(img, 31.3, 38.3, 0.9, gem_hi)
	return _finish(img)


# ============================================================================
# 2. Resources (64x64 Transparent Overlays)
# ============================================================================

static func _build_fruit() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 50.0, 17.0, 7.0, SHADOW_COLOR)

	# Woody stem base
	_fill_rect(img, 30, 44, 4, 7, Color("#6e4425"))

	# Lush overlapping bush canopy
	var leaf_dark := Color("#2a6e31")
	var leaf_mid := Color("#45a846")
	var leaf_hi := Color("#7ad45a")

	_fill_circle(img, 23.0, 39.0, 10.5, leaf_dark)
	_fill_circle(img, 41.0, 39.0, 10.5, leaf_dark)
	_fill_circle(img, 32.0, 33.0, 12.5, leaf_dark)
	_fill_circle(img, 32.0, 41.0, 11.5, leaf_dark)

	_fill_circle(img, 22.5, 37.5, 8.8, leaf_mid)
	_fill_circle(img, 40.5, 37.5, 8.8, leaf_mid)
	_fill_circle(img, 32.0, 31.5, 10.8, leaf_mid)
	_fill_circle(img, 32.0, 39.5, 9.5, leaf_mid)

	_fill_circle(img, 29.0, 27.0, 6.2, leaf_hi)
	_fill_circle(img, 21.0, 34.0, 4.5, leaf_hi)
	_fill_circle(img, 38.0, 33.0, 4.2, leaf_hi)

	# Bright red & orange-red berries with glossy glints
	var berries := [
		[22.0, 35.0, Color("#e83333")],
		[31.0, 28.0, Color("#ff661a")],
		[38.0, 34.0, Color("#e83333")],
		[28.0, 40.0, Color("#ff5722")],
		[36.0, 42.0, Color("#e83333")],
		[19.0, 42.0, Color("#ff7043")],
		[43.0, 40.0, Color("#ff5722")],
	]
	for b in berries:
		var bx: float = b[0]
		var by: float = b[1]
		var bc: Color = b[2]
		_fill_circle(img, bx, by, 3.1, OUTLINE)
		_fill_circle(img, bx, by, 2.3, bc)
		_plot(img, int(bx - 1.0), int(by - 1.0), Color("#ffd7c4"))
	return _finish(img)


static func _build_animal() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 52.0, 16.0, 6.0, SHADOW_COLOR)

	var fur_dark := Color("#6b3e1b")
	var fur_mid := Color("#995c2b")
	var fur_hi := Color("#c47e43")
	var cream := Color("#f2e3c6")
	var antler_c := Color("#e8d4ae")
	var hoof_c := Color("#261c16")

	# Back legs (drawn first)
	_draw_line(img, Vector2(23.0, 39.0), Vector2(21.0, 51.0), fur_dark, 1.35)
	_draw_line(img, Vector2(36.0, 40.0), Vector2(34.0, 51.0), fur_dark, 1.35)
	_fill_rect(img, 20, 50, 2, 2, hoof_c)
	_fill_rect(img, 33, 50, 2, 2, hoof_c)

	# White fluffy tail
	_fill_ellipse(img, 18.0, 34.0, 3.0, 2.2, cream)

	# Body torso
	_fill_ellipse(img, 29.0, 37.0, 10.5, 5.6, fur_mid)
	_fill_ellipse(img, 29.5, 39.5, 7.5, 2.8, cream)
	_fill_ellipse(img, 28.5, 34.5, 8.5, 2.5, fur_hi)

	# Front legs
	_draw_line(img, Vector2(25.0, 39.0), Vector2(25.5, 52.5), fur_mid, 1.45)
	_draw_line(img, Vector2(38.0, 39.0), Vector2(39.5, 52.5), fur_mid, 1.45)
	_fill_rect(img, 24, 51, 3, 2, hoof_c)
	_fill_rect(img, 38, 51, 3, 2, hoof_c)

	# Graceful neck & chest
	var neck := PackedVector2Array([
		Vector2(34.0, 38.0),
		Vector2(40.0, 35.0),
		Vector2(44.5, 25.0),
		Vector2(40.5, 23.5),
		Vector2(35.0, 33.0),
	])
	_fill_poly(img, neck, fur_mid)
	_draw_line(img, Vector2(39.5, 34.5), Vector2(42.5, 26.5), cream, 1.1)

	# Head, ear, snout
	_fill_ellipse(img, 44.5, 23.5, 5.2, 3.2, fur_hi)
	_fill_poly(img, PackedVector2Array([
		Vector2(41.5, 21.5),
		Vector2(39.5, 17.5),
		Vector2(43.2, 20.5),
	]), fur_mid)
	_plot(img, 45, 23, OUTLINE)
	_plot(img, 49, 24, hoof_c)

	# Branching antlers
	_draw_line(img, Vector2(42.0, 20.5), Vector2(39.0, 12.0), antler_c, 0.9)
	_draw_line(img, Vector2(40.5, 16.5), Vector2(36.0, 15.0), antler_c, 0.75)
	_draw_line(img, Vector2(39.5, 13.5), Vector2(42.0, 10.0), antler_c, 0.75)
	_draw_line(img, Vector2(44.0, 20.5), Vector2(46.0, 11.5), antler_c, 0.9)
	_draw_line(img, Vector2(45.2, 15.5), Vector2(49.0, 13.5), antler_c, 0.75)
	_draw_line(img, Vector2(45.5, 13.0), Vector2(43.5, 9.5), antler_c, 0.75)
	return _finish(img)


static func _build_ore() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 52.0, 20.0, 7.5, SHADOW_COLOR)

	var rock_hi := Color("#747e91")
	var rock_mid := Color("#515968")
	var rock_dark := Color("#333945")
	var cyan_core := Color("#d4ffff")
	var cyan_hi := Color("#29f0ff")
	var cyan_mid := Color("#00a8cc")

	# Left dark rock outcrop
	_fill_poly(img, PackedVector2Array([
		Vector2(13.0, 47.0), Vector2(16.0, 32.0), Vector2(25.0, 27.0),
		Vector2(31.0, 38.0), Vector2(28.0, 51.0),
	]), rock_mid)
	_fill_poly(img, PackedVector2Array([
		Vector2(16.0, 32.0), Vector2(25.0, 27.0), Vector2(26.0, 36.0), Vector2(18.0, 40.0),
	]), rock_hi)

	# Right & front main rock formation
	_fill_poly(img, PackedVector2Array([
		Vector2(24.0, 52.0), Vector2(28.0, 30.0), Vector2(38.0, 23.0),
		Vector2(49.0, 33.0), Vector2(51.0, 48.0), Vector2(36.0, 54.0),
	]), rock_dark)
	_fill_poly(img, PackedVector2Array([
		Vector2(24.0, 52.0), Vector2(28.0, 30.0), Vector2(38.0, 23.0),
		Vector2(36.0, 44.0), Vector2(36.0, 54.0),
	]), rock_mid)
	_fill_poly(img, PackedVector2Array([
		Vector2(28.0, 30.0), Vector2(38.0, 23.0), Vector2(43.0, 30.0), Vector2(34.0, 37.0),
	]), rock_hi)

	# Glowing cyan crystal shards jutting out
	var crystals := [
		PackedVector2Array([Vector2(31.0, 34.0), Vector2(29.0, 19.0), Vector2(34.0, 17.0), Vector2(36.0, 33.0)]),
		PackedVector2Array([Vector2(20.0, 39.0), Vector2(16.0, 25.0), Vector2(21.0, 24.0), Vector2(25.0, 38.0)]),
		PackedVector2Array([Vector2(40.0, 41.0), Vector2(46.0, 26.0), Vector2(50.0, 29.0), Vector2(45.0, 44.0)]),
		PackedVector2Array([Vector2(29.0, 49.0), Vector2(24.0, 41.0), Vector2(28.0, 39.0), Vector2(33.0, 48.0)]),
	]
	for cr in crystals:
		_fill_poly(img, cr, cyan_mid)
		var hi_pts := PackedVector2Array([cr[0], cr[1], (cr[1] + cr[2]) * 0.5, (cr[0] + cr[3]) * 0.5])
		_fill_poly(img, hi_pts, cyan_hi)
		_draw_line(img, cr[1], (cr[0] + cr[3]) * 0.5, cyan_core, 0.55)
		_stroke_poly(img, cr, OUTLINE, 0.5)

	# Glowing cyan ore veins across rock
	_draw_line(img, Vector2(36.0, 42.0), Vector2(43.0, 46.0), cyan_hi, 0.65)
	_draw_line(img, Vector2(20.0, 44.0), Vector2(25.0, 47.0), cyan_hi, 0.65)
	return _finish(img)


static func _build_whale() -> ImageTexture:
	var img := _new_img()
	# Water ripple ring
	_fill_ellipse(img, 32.0, 44.0, 22.0, 9.0, Color(0.70, 0.90, 1.0, 0.45))
	# Whale body & tail fluke
	var body_dark := Color("#2a4d7a")
	var body_hi := Color("#4676b2")
	var belly := Color("#e6f0fa")
	_fill_ellipse(img, 30.0, 39.0, 15.0, 8.5, body_dark)
	_fill_ellipse(img, 29.0, 36.5, 13.0, 5.5, body_hi)
	_fill_ellipse(img, 28.0, 43.0, 10.0, 3.2, belly)
	# Tail fluke
	_fill_poly(img, PackedVector2Array([Vector2(42, 39), Vector2(53, 30), Vector2(50, 39), Vector2(54, 46)]), body_dark)
	# Eye
	_fill_circle(img, 20.0, 37.5, 1.5, OUTLINE)
	# Water spout
	_draw_line(img, Vector2(24.0, 31.0), Vector2(21.0, 20.0), Color("#d8f0ff"), 1.3)
	_draw_line(img, Vector2(24.0, 31.0), Vector2(27.0, 20.0), Color("#d8f0ff"), 1.3)
	_fill_circle(img, 19.5, 19.0, 2.2, Color("#ffffff"))
	_fill_circle(img, 28.5, 19.0, 2.2, Color("#ffffff"))
	return _finish(img)

static func _build_fish() -> ImageTexture:
	var img := _new_img()

	# Concentric water ripple ellipses
	_fill_ellipse(img, 32.0, 48.0, 20.0, 7.5, Color(0.75, 0.95, 1.0, 0.55))
	_fill_ellipse(img, 32.0, 48.0, 14.0, 5.0, Color(0.25, 0.68, 0.92, 0.65))
	_fill_ellipse(img, 32.0, 48.0, 9.5, 3.2, Color("#ffffff"))

	# White splash arc & droplets
	var splash := PackedVector2Array([
		Vector2(17.0, 44.0), Vector2(19.0, 36.0), Vector2(23.0, 39.0),
		Vector2(24.0, 45.0), Vector2(20.0, 47.0),
	])
	_fill_poly(img, splash, Color("#dff8ff"))
	_fill_circle(img, 15.0, 34.0, 1.8, Color("#ffffff"))
	_fill_circle(img, 21.0, 29.0, 1.5, Color("#ffffff"))
	_fill_circle(img, 45.0, 41.0, 1.7, Color("#ffffff"))

	# Tail fin
	var tail := PackedVector2Array([
		Vector2(24.0, 39.0), Vector2(16.0, 46.0), Vector2(20.0, 41.0), Vector2(18.0, 35.0),
	])
	_fill_poly(img, tail, Color("#ff6b2b"))

	# Dorsal fin
	var dorsal := PackedVector2Array([
		Vector2(26.0, 27.0), Vector2(32.0, 20.0), Vector2(37.0, 25.0),
	])
	_fill_poly(img, dorsal, Color("#ff6b2b"))

	# Arched fish body (orange-coral back + silver belly)
	var body := PackedVector2Array([
		Vector2(22.0, 39.0), Vector2(25.0, 29.0), Vector2(33.0, 24.0),
		Vector2(43.0, 26.0), Vector2(48.0, 33.0), Vector2(44.0, 38.0),
		Vector2(36.0, 35.0), Vector2(29.0, 37.0),
	])
	_fill_poly(img, body, Color("#ff7b36"))
	var belly := PackedVector2Array([
		Vector2(24.0, 38.5), Vector2(30.0, 32.0), Vector2(38.0, 30.0),
		Vector2(47.0, 33.5), Vector2(44.0, 38.0), Vector2(36.0, 35.0), Vector2(29.0, 37.0),
	])
	_fill_poly(img, belly, Color("#e8f2f8"))
	_draw_line(img, Vector2(28.0, 29.0), Vector2(40.0, 27.0), Color("#ffb066"), 0.7)

	# Side fin & crisp eye
	_fill_poly(img, PackedVector2Array([
		Vector2(36.0, 33.0), Vector2(33.0, 39.0), Vector2(38.0, 38.0),
	]), Color("#ff8a47"))
	_fill_circle(img, 43.0, 30.0, 1.3, OUTLINE)
	_plot(img, 43, 29, Color("#ffffff"))
	return _finish(img)


static func _build_crops() -> ImageTexture:
	var img := _new_img()
	var soil_top := Color("#734b2c")
	var soil_furrow := Color("#54341c")
	var wheat_dark := Color("#c78e1e")
	var wheat_mid := Color("#f0be35")
	var wheat_hi := Color("#ffe67d")

	# Isometric tilled earth bed
	var s := Vector2(32.0, 56.0)
	var w := Vector2(10.0, 45.0)
	var n := Vector2(32.0, 34.0)
	var e := Vector2(54.0, 45.0)
	_fill_poly(img, PackedVector2Array([n, e, s, w]), soil_top)
	for i in range(1, 4):
		var t := float(i) * 0.25
		_draw_line(img, w.lerp(n, t), s.lerp(e, t), soil_furrow, 0.8)

	# Three neat isometric rows of golden wheat stalks
	for row in range(3):
		for col in range(5):
			var u := 0.16 + float(row) * 0.30
			var v := 0.14 + float(col) * 0.18
			var base := w.lerp(s, u).lerp(n.lerp(e, u), v)
			var tip := base + Vector2(1.5, -10.5)
			_draw_line(img, base, tip, wheat_dark, 0.75)
			_fill_ellipse(img, tip.x, tip.y, 1.8, 3.0, wheat_mid)
			_plot(img, int(tip.x), int(tip.y - 1.5), wheat_hi)
	return _finish(img)


# ============================================================================
# 3. Buildings (64x64 Transparent Overlays)
# ============================================================================

static func _build_lumber_hut() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 52.0, 21.0, 8.5, SHADOW_COLOR)

	var log_top := Color("#a86e40")
	var log_left := Color("#915930")
	var log_right := Color("#6b4021")
	var roof_front := Color("#b55032")
	var roof_back := Color("#853721")
	var roof_gable := Color("#d4734e")
	var cut_end := Color("#f0cca0")

	# Cabin body
	_iso_prism(img, 34.0, 50.0, 13.0, 13.0, 11.5, log_top, log_left, log_right, OUTLINE)
	# Log plank lines
	for k in [3.5, 7.0]:
		_draw_line(img, Vector2(21.0, 43.5 - k), Vector2(34.0, 50.0 - k), log_right, 0.55)
		_draw_line(img, Vector2(34.0, 50.0 - k), Vector2(47.0, 43.5 - k), Color("#4a2b14"), 0.55)

	# Doorway
	_iso_door(img, 40.5, 46.8, true, 4.0, 6.8, Color("#241911"))

	# Pitched wooden shingle roof
	_iso_gable_roof(img, 34.0, 38.5, 14.5, 14.5, 10.5, true, roof_front, roof_back, roof_gable, OUTLINE)

	# Stone chimney peeking above roof
	_iso_prism(img, 29.0, 23.0, 2.4, 2.4, 6.0, Color("#a3abb8"), Color("#848d9c"), Color("#5f6775"), OUTLINE)

	# Stacked cut logs beside the cabin (front-left)
	for row in range(2):
		var count := 3 - row
		for idx in range(count):
			var lx := 14.5 + float(idx) * 3.8 + float(row) * 1.9
			var ly := 51.0 - float(row) * 3.1 + float(idx) * 1.2
			_iso_prism(img, lx, ly, 4.0, 1.8, 2.2, log_top, log_left, log_right, OUTLINE)
			_fill_circle(img, lx + 1.2, ly - 1.2, 1.5, cut_end)
	return _finish(img)


static func _build_farm() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 22.0, 9.0, SHADOW_COLOR)

	# Golden wheat patch on front-right
	var s := Vector2(42.0, 56.0)
	var w := Vector2(28.0, 49.0)
	var n := Vector2(42.0, 42.0)
	var e := Vector2(56.0, 49.0)
	_fill_poly(img, PackedVector2Array([n, e, s, w]), Color("#734b2c"))
	for r in range(3):
		for c in range(3):
			var u := 0.2 + float(r) * 0.28
			var v := 0.2 + float(c) * 0.28
			var base := w.lerp(s, u).lerp(n.lerp(e, u), v)
			_draw_line(img, base, base + Vector2(1.0, -7.5), Color("#c78e1e"), 0.7)
			_fill_ellipse(img, base.x + 1.0, base.y - 7.5, 1.5, 2.5, Color("#f5c842"))

	# Classic red barn on back-left
	var barn_red := Color("#d93b3b")
	var barn_shade := Color("#a12323")
	var roof_c := Color("#4f5766")
	var roof_shade := Color("#353b47")
	var white_trim := Color("#f5f0e6")

	_iso_prism(img, 24.0, 48.0, 12.0, 12.0, 12.0, barn_red, barn_red, barn_shade, OUTLINE)
	# White barn X-door on front-right face
	_iso_door(img, 30.0, 45.0, true, 5.2, 7.2, Color("#6b1b1b"))
	_draw_line(img, Vector2(27.6, 46.2), Vector2(32.4, 36.8), white_trim, 0.55)
	_draw_line(img, Vector2(32.4, 43.8), Vector2(27.6, 39.2), white_trim, 0.55)
	_iso_gable_roof(img, 24.0, 36.0, 13.5, 13.5, 9.5, false, roof_c, roof_shade, barn_red, OUTLINE)
	_draw_line(img, Vector2(30.0, 31.0), Vector2(30.0, 29.0), white_trim, 0.7)
	return _finish(img)


static func _build_mine() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 21.0, 8.5, SHADOW_COLOR)

	# Rock mountain mound behind mine entrance
	var r_hi := Color("#788296")
	var r_mid := Color("#535b6b")
	var r_dark := Color("#373d4a")
	_fill_poly(img, PackedVector2Array([
		Vector2(10.0, 45.0), Vector2(15.0, 25.0), Vector2(29.0, 16.0),
		Vector2(45.0, 24.0), Vector2(50.0, 43.0), Vector2(31.0, 50.0),
	]), r_dark)
	_fill_poly(img, PackedVector2Array([
		Vector2(10.0, 45.0), Vector2(15.0, 25.0), Vector2(29.0, 16.0),
		Vector2(30.0, 38.0), Vector2(31.0, 50.0),
	]), r_mid)
	_fill_poly(img, PackedVector2Array([
		Vector2(15.0, 25.0), Vector2(29.0, 16.0), Vector2(36.0, 23.0), Vector2(24.0, 32.0),
	]), r_hi)

	# Dark recessed tunnel mouth & timber arch frame
	var timber := Color("#996236")
	var timber_hi := Color("#bd7f48")
	_iso_door(img, 36.0, 46.0, true, 9.0, 11.0, Color("#151821"))
	_draw_line(img, Vector2(31.5, 48.0), Vector2(31.5, 37.0), timber_hi, 1.0)
	_draw_line(img, Vector2(40.5, 43.5), Vector2(40.5, 32.5), timber, 1.0)
	_draw_line(img, Vector2(30.5, 37.5), Vector2(41.5, 32.0), timber_hi, 1.1)

	# Isometric mine rails leading out front-right
	_draw_line(img, Vector2(34.0, 46.5), Vector2(51.0, 55.0), Color("#98a4b8"), 0.65)
	_draw_line(img, Vector2(38.0, 44.5), Vector2(55.0, 53.0), Color("#98a4b8"), 0.65)

	# Wooden ore cart filled with glowing cyan ore
	_iso_prism(img, 42.0, 52.0, 5.5, 4.5, 5.0, Color("#402a1a"), timber_hi, timber, OUTLINE)
	_fill_circle(img, 42.0, 45.0, 2.8, Color("#00c4eb"))
	_fill_circle(img, 40.0, 46.0, 2.2, Color("#33f2ff"))
	_fill_circle(img, 44.0, 46.0, 2.0, Color("#8cf9ff"))
	_fill_circle(img, 39.0, 52.5, 1.5, Color("#2a303d"))
	_fill_circle(img, 45.5, 51.0, 1.5, Color("#2a303d"))
	return _finish(img)


static func _build_port() -> ImageTexture:
	var img := _new_img()

	# Water ripple base
	_fill_ellipse(img, 32.0, 49.0, 24.0, 9.0, Color(0.25, 0.68, 0.94, 0.55))
	_fill_ellipse(img, 34.0, 50.0, 18.0, 6.5, Color(0.65, 0.92, 1.0, 0.55))

	var wood_top := Color("#c2874e")
	var wood_left := Color("#996234")
	var wood_right := Color("#734722")
	var post_c := Color("#663d1e")

	# Support pilings in the water
	for pt in [Vector2(16.0, 44.0), Vector2(28.0, 50.0), Vector2(40.0, 55.0), Vector2(51.0, 49.0)]:
		_fill_rect(img, int(pt.x) - 1, int(pt.y) - 6, 3, 9, post_c)

	# Isometric wooden pier deck
	_iso_prism(img, 35.0, 52.0, 20.0, 14.0, 3.0, wood_top, wood_left, wood_right, OUTLINE)
	# Deck plank grooves
	for i in range(1, 5):
		var t := float(i) * 0.2
		var p0 := Vector2(15.0, 39.0).lerp(Vector2(35.0, 49.0), t)
		var p1 := Vector2(29.0, 32.0).lerp(Vector2(49.0, 42.0), t)
		_draw_line(img, p0, p1, wood_right, 0.5)

	# Mooring bollard & coiled rope
	_iso_prism(img, 43.0, 46.0, 2.0, 2.0, 6.0, wood_top, wood_left, post_c, OUTLINE)
	_fill_ellipse(img, 43.0, 44.0, 2.8, 1.4, Color("#e3c791"))

	# Cargo crates & barrel on pier
	_iso_prism(img, 24.0, 40.0, 4.0, 4.0, 5.5, Color("#deb073"), Color("#bd8748"), Color("#8f602e"), OUTLINE)
	_iso_prism(img, 31.0, 39.0, 3.2, 3.2, 4.5, Color("#deb073"), Color("#bd8748"), Color("#8f602e"), OUTLINE)
	# Small dock lantern post
	_draw_line(img, Vector2(20.0, 37.0), Vector2(20.0, 24.0), post_c, 0.85)
	_draw_line(img, Vector2(20.0, 24.0), Vector2(24.0, 26.0), post_c, 0.7)
	_fill_circle(img, 24.0, 27.5, 2.0, Color("#ffd54f"))
	return _finish(img)


static func _build_sawmill() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 21.0, 8.5, SHADOW_COLOR)

	var wood_top := Color("#c48952")
	var wood_left := Color("#a86e3e")
	var wood_right := Color("#7d4f2a")
	var roof_front := Color("#6a7587")
	var roof_back := Color("#4c5563")

	# Mill building
	_iso_prism(img, 29.0, 51.0, 14.0, 12.0, 13.0, wood_top, wood_left, wood_right, OUTLINE)
	_iso_door(img, 23.0, 48.0, false, 4.2, 6.8, Color("#241911"))
	_iso_gable_roof(img, 29.0, 38.0, 15.0, 13.0, 9.5, true, roof_front, roof_back, wood_left, OUTLINE)

	# Stacked lumber planks in front-left
	_iso_prism(img, 18.0, 54.0, 5.5, 2.5, 3.2, Color("#edd0a3"), Color("#d4ab74"), Color("#a67c49"), OUTLINE)

	# Large circular steel sawblade on the right side
	var scx := 44.0
	var scy := 42.0
	_fill_circle(img, scx, scy, 9.2, OUTLINE)
	# Saw teeth around circumference
	for i in range(12):
		var ang := float(i) * TAU / 12.0
		var tx := scx + cos(ang) * 10.0
		var ty := scy + sin(ang) * 10.0
		_fill_circle(img, tx, ty, 1.3, Color("#dce4f0"))
	_fill_circle(img, scx, scy, 7.6, Color("#b8c4d4"))
	_fill_circle(img, scx - 1.0, scy - 1.0, 5.4, Color("#e8eff7"))
	_fill_circle(img, scx, scy, 2.2, Color("#3a4252"))
	return _finish(img)


static func _build_windmill() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 55.0, 18.0, 7.5, SHADOW_COLOR)

	var wall_top := Color("#f5efe2")
	var wall_left := Color("#e8decb")
	var wall_right := Color("#bfb39d")
	var cap_left := Color("#cf4e38")
	var cap_right := Color("#993424")
	var sail_frame := Color("#6e4324")
	var sail_white := Color("#ffffff")
	var sail_shade := Color("#dce3ed")

	# Lower stone base + tapered tower tiers
	_iso_prism(img, 32.0, 56.0, 10.0, 10.0, 10.0, wall_top, Color("#b0b8c4"), Color("#868e9c"), OUTLINE)
	_iso_prism(img, 32.0, 46.0, 8.5, 8.5, 11.0, wall_top, wall_left, wall_right, OUTLINE)
	_iso_prism(img, 32.0, 35.0, 7.2, 7.2, 10.0, wall_top, wall_left, wall_right, OUTLINE)
	_iso_door(img, 28.0, 54.0, false, 3.8, 6.2, Color("#5c361b"))
	# Conical windmill cap
	_iso_pyramid(img, 32.0, 25.0, 8.0, 8.0, 10.0, cap_left, cap_right, OUTLINE)

	# 4 diagonal white sails centered at hub (30, 27)
	var hub := Vector2(30.0, 27.0)
	var dirs: Array[Vector2] = [
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized(),
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
	]
	for d: Vector2 in dirs:
		var tip := hub + d * 19.0
		var perp := Vector2(-d.y, d.x)
		var s0 := hub + d * 4.0
		var s1 := tip
		var s2 := tip + perp * 4.8
		var s3 := s0 + perp * 4.0
		_fill_poly(img, PackedVector2Array([s0, s1, s2, s3]), sail_white)
		_draw_line(img, s0 + perp * 2.0, s1 + perp * 2.2, sail_shade, 0.5)
		_stroke_poly(img, PackedVector2Array([s0, s1, s2, s3]), OUTLINE, 0.45)
		_draw_line(img, hub, tip, sail_frame, 0.85)
	_fill_circle(img, hub.x, hub.y, 2.3, sail_frame)
	return _finish(img)


static func _build_forge() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 21.0, 8.5, SHADOW_COLOR)

	var st_top := Color("#9ca4b3")
	var st_left := Color("#838c9c")
	var st_right := Color("#5c6473")
	var roof_c := Color("#464d5c")
	var roof_shade := Color("#313642")

	# Stone smithy chimney + smoke puffs
	_iso_prism(img, 24.0, 32.0, 3.2, 3.2, 11.0, st_top, st_left, st_right, OUTLINE)
	_fill_circle(img, 23.0, 17.0, 2.8, Color(0.86, 0.89, 0.94, 0.88))
	_fill_circle(img, 26.0, 12.0, 3.3, Color(0.80, 0.84, 0.90, 0.78))

	# Smithy building
	_iso_prism(img, 29.0, 51.0, 13.5, 13.5, 13.0, st_top, st_left, st_right, OUTLINE)
	_iso_gable_roof(img, 29.0, 38.0, 14.5, 14.5, 8.0, false, roof_c, roof_shade, st_left, OUTLINE)

	# Glowing orange furnace mouth on front-left wall
	_iso_door(img, 23.5, 48.2, false, 6.0, 7.2, Color("#241510"))
	_iso_door(img, 23.5, 47.6, false, 4.6, 5.4, Color("#ff4500"))
	_iso_door(img, 23.5, 47.0, false, 3.0, 3.6, Color("#ffaa00"))
	_iso_door(img, 23.5, 46.5, false, 1.6, 2.0, Color("#fff380"))

	# Wooden stump + iron anvil on front-right
	_iso_prism(img, 45.0, 53.0, 3.2, 3.2, 4.0, Color("#b8824c"), Color("#8f5b30"), Color("#69401f"), OUTLINE)
	var anvil_dark := Color("#363d4a")
	var anvil_hi := Color("#667085")
	_fill_rect(img, 43, 46, 4, 4, anvil_dark)
	_fill_poly(img, PackedVector2Array([
		Vector2(39.0, 44.0), Vector2(51.0, 44.0), Vector2(49.0, 47.0), Vector2(42.0, 47.0),
	]), anvil_hi)
	return _finish(img)


static func _build_market() -> ImageTexture:
	var img := _new_img()
	_fill_ellipse(img, 32.0, 53.0, 21.0, 8.5, SHADOW_COLOR)

	var wood_top := Color("#c48952")
	var wood_left := Color("#9e6738")
	var wood_right := Color("#734824")
	var gold := Color("#f5c236")
	var cream := Color("#fff6db")
	var crimson := Color("#de3c3c")

	# Back support post
	_draw_line(img, Vector2(32.0, 31.0), Vector2(32.0, 16.0), wood_right, 0.85)

	# Isometric wooden merchant counter
	_iso_prism(img, 32.0, 54.0, 16.0, 16.0, 7.0, wood_top, wood_left, wood_right, OUTLINE)

	# Colorful market wares on the counter
	_fill_circle(img, 26.0, 39.0, 2.3, crimson)
	_fill_circle(img, 31.0, 41.0, 2.2, gold)
	_fill_circle(img, 37.0, 39.0, 2.3, Color("#43a047"))
	_fill_circle(img, 33.0, 36.0, 2.0, Color("#2196f3"))

	# Front corner support posts connecting counter to canopy
	for post in [
		[Vector2(17.0, 39.5), Vector2(17.0, 25.0)],
		[Vector2(32.0, 47.0), Vector2(32.0, 33.0)],
		[Vector2(47.0, 39.5), Vector2(47.0, 25.0)],
	]:
		_draw_line(img, post[0], post[1], wood_right, 0.9)

	# Striped gold & cream awning canopy
	_iso_gable_roof(img, 32.0, 33.0, 18.0, 18.0, 9.5, true, gold, crimson, cream, OUTLINE)
	# Alternating bright cream/crimson stripes across the front-left awning slope
	var w_pt := Vector2(14.0, 24.0)
	var s_pt := Vector2(32.0, 33.0)
	var p_nw := Vector2(23.0, 10.0)
	var p_se := Vector2(41.0, 19.0)
	for i in range(4):
		var t0 := float(i) * 0.25
		var t1 := t0 + 0.125
		var stripe_c := cream if i % 2 == 0 else crimson
		var quad := PackedVector2Array([
			w_pt.lerp(s_pt, t0),
			w_pt.lerp(s_pt, t1),
			p_nw.lerp(p_se, t1),
			p_nw.lerp(p_se, t0),
		])
		_fill_poly(img, quad, stripe_c)
	_draw_line(img, p_nw, p_se, OUTLINE, 0.55)
	_draw_line(img, s_pt, p_se, OUTLINE, 0.55)
	_draw_line(img, w_pt, s_pt, OUTLINE, 0.55)
	# Top gold finial pennant
	_draw_banner(img, Vector2(32.0, 14.5), 1.0, gold)
	return _finish(img)
