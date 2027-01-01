class_name BoardView
extends Node2D

const ModernStyle := preload("res://scenes/board_style_modern.gd")

const TILE_W := 96.0
const TILE_H := 48.0
const TILE_SIZE := 72.0 # Legacy reference kept for compatibility

enum VisualStyle {
	CLASSIC,
	MODERN,
}

var visual_style: int = VisualStyle.MODERN
var state: GameState
var selected_pos := Vector2i(-1, -1)
var tutorial_target_pos := Vector2i(-1, -1)
var hovered_pos := Vector2i(-1, -1)
var pinned_preview_pos := Vector2i(-1, -1)
var kbd_target_pos := Vector2i(-1, -1)
var valid_moves: Array[Vector2i] = []
var attack_targets: Array[Vector2i] = []
var threat_moves: Array[Vector2i] = []
var threat_attacks: Array[Vector2i] = []
var _ready_unit_ids: Dictionary = {}
var _city_unit_counts: Dictionary = {}
var _valid_moves_set: Dictionary = {}
var _attack_targets_set: Dictionary = {}
var _threat_moves_set: Dictionary = {}
var _threat_attacks_set: Dictionary = {}
var _anim_time: float = 0.0
var _idle_redraw_accum: float = 0.0

class BoardUnitsLayer extends Node2D:
	var owner_view: BoardView
	func _draw() -> void:
		if owner_view != null:
			owner_view._draw_units(self)

class BoardOverlay extends Node2D:
	var owner_view: BoardView
	func _draw() -> void:
		if owner_view != null:
			owner_view._draw_overlay(self)

var _units_layer: BoardUnitsLayer
var _overlay: BoardOverlay
var _font: Font = ThemeDB.fallback_font
var _atlas: IsoArtAtlas
var _float_texts: Array[Dictionary] = []
var _burst_particles: Array[Dictionary] = []
var _unit_offsets: Dictionary = {} # unit.id -> Vector2
var _unit_flashes: Dictionary = {} # unit.id -> float
var _custom_base_imgs: Dictionary = {} # key -> Image
var _custom_base_bboxes: Dictionary = {} # key -> Rect2i
var _custom_tex_cache: Dictionary = {} # cache_key -> ImageTexture

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if visual_style == VisualStyle.CLASSIC else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_atlas = IsoArtAtlas.new()
	if visual_style == VisualStyle.MODERN:
		ModernStyle.ensure_baked_tiles()
	_units_layer = BoardUnitsLayer.new()
	_units_layer.owner_view = self
	_units_layer.z_index = 1
	add_child(_units_layer)
	_overlay = BoardOverlay.new()
	_overlay.owner_view = self
	_overlay.z_index = 2
	add_child(_overlay)
	_load_custom_sprite("city_1", "res://assets/sprites/city_1.png")
	_load_custom_sprite("city_2", "res://assets/sprites/city_2.png")
	_load_custom_sprite("city_castle", "res://assets/sprites/city_castle.png")
	_load_custom_sprite("city_4", "res://assets/sprites/city_4.png")
	for u_key: String in ["warrior", "rider", "archer", "defender", "swordsman", "knight", "catapult", "mind_bender", "giant", "cloak", "dagger", "airship", "boat", "scout_ship", "submarine", "bomber_ship"]:
		_load_custom_sprite("unit_" + u_key, "res://assets/sprites/unit_" + u_key + ".png")
	for b_key: String in ["port", "farm", "mine", "windmill", "lumber_hut", "sawmill", "forge", "market", "temple", "monument", "bridge"]:
		_load_custom_sprite("bldg_" + b_key, "res://assets/sprites/bldg_" + b_key + ".png")
	for r_key: String in ["fruit", "animal", "ore", "fish", "crops", "whale"]:
		_load_custom_sprite("res_" + r_key, "res://assets/sprites/res_" + r_key + ".png")
	_load_custom_sprite("prop_ruins", "res://assets/sprites/prop_ruins.png")
	_load_custom_sprite("prop_ruins_water", "res://assets/sprites/prop_ruins_water.png")
	_load_custom_sprite("prop_wall", "res://assets/sprites/prop_wall.png")

func _queue_units_redraw() -> void:
	if _units_layer != null:
		_units_layer.queue_redraw()

func _queue_overlay_redraw() -> void:
	if _overlay != null:
		_overlay.queue_redraw()

func set_visual_style(style: int) -> void:
	visual_style = clampi(style, VisualStyle.CLASSIC, VisualStyle.MODERN)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if visual_style == VisualStyle.CLASSIC else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if visual_style == VisualStyle.MODERN:
		ModernStyle.ensure_baked_tiles()
	queue_redraw()
	_queue_units_redraw()
	_queue_overlay_redraw()


func _load_custom_sprite(key: String, res_path: String) -> void:
	var img: Image = null
	if ResourceLoader.exists(res_path):
		var tex: Resource = load(res_path)
		if tex is Texture2D:
			img = (tex as Texture2D).get_image()
	elif FileAccess.file_exists(res_path):
		img = Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		_custom_base_imgs[key] = img
		var w: int = img.get_width()
		var h: int = img.get_height()
		var min_x: int = w
		var min_y: int = h
		var max_x: int = -1
		var max_y: int = -1
		for py: int in range(h):
			for px: int in range(w):
				if img.get_pixel(px, py).a > 0.06:
					if px < min_x: min_x = px
					if py < min_y: min_y = py
					if px > max_x: max_x = px
					if py > max_y: max_y = py
		if max_x >= min_x and max_y >= min_y:
			_custom_base_bboxes[key] = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
		else:
			_custom_base_bboxes[key] = Rect2i(0, 0, w, h)

func _draw_custom_sprite(tex: Texture2D, key: String, ground_pos: Vector2, target_h: float, max_w: float, tint: Color = Color.WHITE, target: CanvasItem = self) -> void:
	if tex == null:
		return
	var tex_size: Vector2 = tex.get_size()
	var bbox: Rect2i = _custom_base_bboxes.get(key, Rect2i(0, 0, int(tex_size.x), int(tex_size.y)))
	var bw: float = maxf(1.0, float(bbox.size.x))
	var bh: float = maxf(1.0, float(bbox.size.y))
	var sc: float = minf(max_w / bw, target_h / bh)
	var draw_size: Vector2 = tex_size * sc
	var anchor := Vector2((float(bbox.position.x) + bw * 0.5) * sc, float(bbox.position.y + bbox.size.y) * sc)
	target.draw_texture_rect(tex, Rect2(ground_pos - anchor, draw_size), false, tint)

func _get_custom_sprite(key: String, owner_id: int, owner_color: Color) -> ImageTexture:
	if not _custom_base_imgs.has(key):
		return null
	var cache_key: String = "%s_%d_%s" % [key, owner_id, owner_color.to_html(false)]
	if _custom_tex_cache.has(cache_key):
		return _custom_tex_cache[cache_key]
	var base: Image = _custom_base_imgs[key]
	var out: Image = base.duplicate()
	var is_default_blue := owner_color == Color.WHITE or owner_color.is_equal_approx(GameTypes.TRIBE_INFO[GameTypes.TribeId.AZURE]["color"])
	if owner_id == -1 or not is_default_blue:
		var w: int = out.get_width()
		var h: int = out.get_height()
		for py: int in range(h):
			for px: int in range(w):
				var c: Color = out.get_pixel(px, py)
				if c.a > 0.1 and c.b > c.r * 1.30 and c.b > c.g * 1.15:
					var lum: float = clampf(c.b * 1.25, 0.25, 1.0)
					if owner_id == -1:
						out.set_pixel(px, py, Color(lum * 0.72, lum * 0.65, lum * 0.55, c.a))
					else:
						out.set_pixel(px, py, Color(
							minf(1.0, owner_color.r * lum * 1.15),
							minf(1.0, owner_color.g * lum * 1.15),
							minf(1.0, owner_color.b * lum * 1.15),
							c.a
						))
	var tex := ImageTexture.create_from_image(out)
	_custom_tex_cache[cache_key] = tex
	return tex

func _process(delta: float) -> void:
	_anim_time += delta
	var units_dirty := false
	var overlay_dirty := false
	if not _float_texts.is_empty():
		var i := _float_texts.size() - 1
		while i >= 0:
			_float_texts[i]["age"] += delta
			if _float_texts[i]["age"] >= _float_texts[i]["duration"]:
				_float_texts.remove_at(i)
			i -= 1
		overlay_dirty = true

	if not _burst_particles.is_empty():
		var pi := _burst_particles.size() - 1
		while pi >= 0:
			var p: Dictionary = _burst_particles[pi]
			p["age"] += delta
			if p["age"] >= p["duration"]:
				_burst_particles.remove_at(pi)
			else:
				p["pos"] = p["pos"] + p["vel"] * delta
				p["vel"] = p["vel"] * maxf(0.0, 1.0 - delta * 4.5) + Vector2(0.0, 60.0 * delta)
			pi -= 1
		overlay_dirty = true

	if not _unit_offsets.is_empty():
		for uid: int in _unit_offsets.keys():
			var off: Vector2 = _unit_offsets[uid]
			off = off.lerp(Vector2.ZERO, minf(1.0, delta * 18.0))
			if off.length() < 0.6:
				_unit_offsets.erase(uid)
			else:
				_unit_offsets[uid] = off
		units_dirty = true

	if not _unit_flashes.is_empty():
		for uid: int in _unit_flashes.keys():
			var rem: float = _unit_flashes[uid] - delta
			if rem <= 0.0:
				_unit_flashes.erase(uid)
			else:
				_unit_flashes[uid] = rem
		units_dirty = true

	if units_dirty:
		_idle_redraw_accum = 0.0
		_queue_units_redraw()
	if overlay_dirty:
		_queue_overlay_redraw()

	# Lightweight 24 FPS ambient life loop (breathing units, shimmering water, smoke, drifting clouds)
	if state != null and DisplayServer.get_name() != "headless":
		_idle_redraw_accum += delta
		if _idle_redraw_accum >= 0.042:
			_idle_redraw_accum = 0.0
			if not units_dirty:
				_queue_units_redraw()
			if not overlay_dirty:
				_queue_overlay_redraw()

func animate_unit_move(unit_id: int, from_pos: Vector2i, to_pos: Vector2i) -> void:
	_unit_offsets[unit_id] = tile_to_world(from_pos) - tile_to_world(to_pos)
	_queue_units_redraw()

func animate_unit_hit(unit_id: int) -> void:
	_unit_flashes[unit_id] = 0.20
	_queue_units_redraw()

func add_floating_text(tile_pos: Vector2i, text: String, color: Color = Color.WHITE) -> void:
	_float_texts.append({
		"pos": tile_to_world(tile_pos) + Vector2(0.0, -24.0),
		"text": text,
		"color": color,
		"age": 0.0,
		"duration": 1.15,
	})
	_queue_overlay_redraw()

func spawn_burst(tile_pos: Vector2i, color: Color, count: int = 10, spread: float = 64.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var origin := tile_to_world(tile_pos) + Vector2(0.0, -10.0)
	for _i: int in range(count):
		var ang := randf() * TAU
		var spd := randf_range(spread * 0.45, spread * 1.15)
		_burst_particles.append({
			"pos": origin + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0)),
			"vel": Vector2(cos(ang), sin(ang) * 0.72) * spd + Vector2(0.0, -24.0),
			"color": color,
			"size": randf_range(2.2, 4.2),
			"age": 0.0,
			"duration": randf_range(0.32, 0.56),
		})
	_queue_overlay_redraw()

func set_state(p_state: GameState) -> void:
	state = p_state
	_rebuild_draw_caches()
	queue_redraw()
	_queue_units_redraw()
	_queue_overlay_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state != null:
		var m_tile := screen_to_tile(get_local_mouse_position())
		if m_tile != hovered_pos:
			hovered_pos = m_tile
			_queue_overlay_redraw()

func set_pinned_preview(p_pos: Vector2i) -> void:
	if pinned_preview_pos != p_pos:
		pinned_preview_pos = p_pos
		_queue_overlay_redraw()

func set_kbd_target(pos: Vector2i) -> void:
	kbd_target_pos = pos
	pinned_preview_pos = pos if (pos in attack_targets) else Vector2i(-1, -1)
	_queue_overlay_redraw()

func set_selection(p_pos: Vector2i, p_moves: Array[Vector2i], p_targets: Array[Vector2i], rebuild_caches: bool = true) -> void:
	selected_pos = p_pos
	pinned_preview_pos = Vector2i(-1, -1)
	kbd_target_pos = Vector2i(-1, -1)
	valid_moves = p_moves
	attack_targets = p_targets
	_valid_moves_set.clear()
	for m: Vector2i in p_moves:
		_valid_moves_set[m] = true
	_attack_targets_set.clear()
	for t: Vector2i in p_targets:
		_attack_targets_set[t] = true
	if rebuild_caches:
		_rebuild_draw_caches()
		queue_redraw()
		_queue_units_redraw()
	_queue_overlay_redraw()

func set_threat_preview(p_moves: Array[Vector2i], p_attacks: Array[Vector2i]) -> void:
	threat_moves = p_moves
	threat_attacks = p_attacks
	_threat_moves_set.clear()
	for m: Vector2i in p_moves:
		_threat_moves_set[m] = true
	_threat_attacks_set.clear()
	for a: Vector2i in p_attacks:
		_threat_attacks_set[a] = true
	_queue_overlay_redraw()

func _rebuild_draw_caches() -> void:
	_ready_unit_ids.clear()
	_city_unit_counts.clear()
	if state == null:
		return
	for u: UnitModel in state.units.values():
		if u.home_city_pos != Vector2i(-1, -1):
			_city_unit_counts[u.home_city_pos] = int(_city_unit_counts.get(u.home_city_pos, 0)) + 1
		if u.owner_id == state.current_player_id and (not u.has_moved or GameEngine.get_attackable_targets(state, u).size() > 0):
			_ready_unit_ids[u.id] = true

func tile_to_world(pos: Vector2i) -> Vector2:
	return Vector2((pos.x - pos.y) * (TILE_W * 0.5), (pos.x + pos.y) * (TILE_H * 0.5))

func screen_to_tile(world_pos: Vector2) -> Vector2i:
	var nx := world_pos.x / (TILE_W * 0.5)
	var ny := world_pos.y / (TILE_H * 0.5)
	return Vector2i(roundi((nx + ny) * 0.5), roundi((ny - nx) * 0.5))

func get_board_center() -> Vector2:
	if state == null:
		return Vector2.ZERO
	return tile_to_world(Vector2i(state.width / 2, state.height / 2))

var forced_view_player_id: int = -1

func get_view_player_id() -> int:
	if forced_view_player_id >= 0:
		return forced_view_player_id
	if state == null:
		return 0
	if state.get_current_player().is_ai:
		return 0
	return state.current_player_id

func _diamond_pts(c: Vector2, scale: float = 1.0) -> PackedVector2Array:
	var hw := TILE_W * 0.5 * scale
	var hh := TILE_H * 0.5 * scale
	return PackedVector2Array([
		c + Vector2(0.0, -hh),
		c + Vector2(hw, 0.0),
		c + Vector2(0.0, hh),
		c + Vector2(-hw, 0.0),
	])

func _draw_shadow_ellipse(center: Vector2, rx: float, ry: float, alpha: float = 0.32, target: CanvasItem = self) -> void:
	var pts := PackedVector2Array()
	for i: int in range(12):
		var ang := (TAU * float(i)) / 12.0
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	target.draw_colored_polygon(pts, Color(0.03, 0.06, 0.10, alpha))

func _draw_text_shadow(pos: Vector2, text: String, size: int, col: Color, target: CanvasItem = self) -> void:
	target.draw_string(_font, pos + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.0, 0.0, 0.0, 0.85))
	target.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _get_tile_owner_id(tile: TileModel) -> int:
	if tile == null or tile.territory_city_pos == Vector2i(-1, -1):
		return -1
	var oc: TileModel = state.get_tile(tile.territory_city_pos)
	return oc.owner_id if oc != null else -1

func _tile_overlay_pos(pos: Vector2i) -> Vector2:
	var c := tile_to_world(pos)
	var t: TileModel = state.get_tile(pos) if state != null else null
	if t != null and t.terrain == GameTypes.Terrain.WATER:
		return c + Vector2(0.0, 4.0)
	return c

func _draw() -> void:
	if state == null or _atlas == null:
		return

	var is_modern := visual_style == VisualStyle.MODERN
	var view_pid := get_view_player_id()
	var season_tint := Color.WHITE
	if GameTypes.SEASONS_ENABLED:
		if state.season == GameTypes.Season.HARVEST_MOON:
			season_tint = Color(1.06, 1.01, 0.90)
		elif state.season == GameTypes.Season.STORM:
			season_tint = Color(0.84, 0.89, 0.98)

	# Back-to-front isometric Painter's Algorithm (cached on GPU between game-state changes)
	for sum in range(state.width + state.height - 1):
		var x_start := maxi(0, sum - state.height + 1)
		var x_end := mini(state.width - 1, sum)
		for x in range(x_start, x_end + 1):
			var y := sum - x
			var pos := Vector2i(x, y)
			var c := tile_to_world(pos)
			var tile_rect := Rect2(c - Vector2(48.0, 35.0), Vector2(96.0, 72.0))

			if not GameEngine.is_tile_explored(state, view_pid, pos):
				if is_modern:
					ModernStyle.draw_fog(self, c, pos, season_tint)
				else:
					var fog_tex := _atlas.get_fog_variant(pos)
					if fog_tex != null:
						draw_texture_rect(fog_tex, tile_rect, false, season_tint)
					else:
						draw_colored_polygon(_diamond_pts(c), Color(0.18, 0.22, 0.30))
				continue

			var tile: TileModel = state.get_tile(pos)
			var ter_tex := _atlas.get_terrain_variant(tile.terrain, pos)
			var tile_tint := season_tint
			var water_off := Vector2(0.0, 4.0) if tile.terrain == GameTypes.Terrain.WATER else Vector2.ZERO
			var tc := c + water_off
			var card_dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
			var d_edge_pts := _diamond_pts(tc, 0.96)
			var has_land_nb := false
			if tile.terrain == GameTypes.Terrain.WATER:
				for d_vec: Vector2i in card_dirs:
					var nb_p := pos + d_vec
					if state.in_bounds(nb_p) and state.get_tile(nb_p).terrain != GameTypes.Terrain.WATER:
						has_land_nb = true
						break

			if is_modern:
				ModernStyle.draw_terrain(self, tile, pos, c, tc, season_tint, has_land_nb)
			else:
				if tile.terrain == GameTypes.Terrain.WATER and not has_land_nb:
					tile_tint = season_tint * Color(0.84, 0.91, 1.0)

				if ter_tex != null:
					draw_texture_rect(ter_tex, tile_rect, false, tile_tint)

				# Coastline foam + subtle animated water shimmer
				if tile.terrain == GameTypes.Terrain.WATER:
					for ei: int in range(4):
						var nb_p := pos + card_dirs[ei]
						if state.in_bounds(nb_p) and state.get_tile(nb_p).terrain != GameTypes.Terrain.WATER:
							draw_line(d_edge_pts[ei], d_edge_pts[(ei + 1) % 4], Color(0.86, 0.96, 1.0, 0.62), 2.4, true)
					var glint := 0.5 + 0.5 * sin(_anim_time * 2.2 + float(pos.x) * 1.7 + float(pos.y) * 2.3)
					if glint > 0.62:
						var g_a := (glint - 0.62) * 0.55
						draw_line(tc + Vector2(-8.0, -2.0), tc + Vector2(-1.0, -5.5), Color(0.85, 0.97, 1.0, g_a), 1.4, true)

			# Outer-perimeter territory wash & clean empire borders
			var tile_owner := _get_tile_owner_id(tile)
			if tile_owner != -1:
				var t_col: Color = state.players[tile_owner].color
				var edge_col := t_col.lightened(0.42) if tile.terrain == GameTypes.Terrain.WATER else t_col
				var wash_alpha := 0.15 if tile.terrain == GameTypes.Terrain.WATER else 0.11
				draw_colored_polygon(d_edge_pts, Color(edge_col.r, edge_col.g, edge_col.b, wash_alpha))
				for ei: int in range(4):
					var nb_p := pos + card_dirs[ei]
					var nb_owner := _get_tile_owner_id(state.get_tile(nb_p)) if state.in_bounds(nb_p) else -2
					if nb_owner != tile_owner:
						var p_a := d_edge_pts[ei]
						var p_b := d_edge_pts[(ei + 1) % 4]
						draw_line(p_a, p_b, Color(edge_col.r, edge_col.g, edge_col.b, 0.30), 4.0, true)
						draw_line(p_a, p_b, Color(edge_col.r, edge_col.g, edge_col.b, 0.92), 2.2, true)

			# Isometric stone road (no circles/dots; bridges render their own plank deck)
			if tile.has_road and tile.building != GameTypes.BuildingType.BRIDGE:
				var edge_col := Color(0.42, 0.33, 0.22)
				var road_col := Color(0.82, 0.72, 0.54)
				var has_neighbor := false
				for dir: Vector2i in GameEngine.DIRECTIONS:
					var nb := pos + dir
					if state.in_bounds(nb):
						var nt := state.get_tile(nb)
						if nt.has_road or nt.is_city:
							has_neighbor = true
							var mid := tc.lerp(tile_to_world(nb), 0.5)
							draw_line(tc, mid, edge_col, 7.0, true)
							draw_line(tc, mid, road_col, 3.8, true)
				if not has_neighbor:
					var slab := _diamond_pts(tc, 0.26)
					draw_colored_polygon(slab, road_col)
					slab.append(slab[0])
					draw_polyline(slab, edge_col, 1.5, true)

			# Resource sprite
			if tile.resource != GameTypes.ResourceType.NONE:
				if is_modern:
					if tile.resource != GameTypes.ResourceType.FISH and tile.resource != GameTypes.ResourceType.WHALE:
						_draw_shadow_ellipse(tc + Vector2(0.0, 5.0), 10.0, 4.5, 0.22)
					ModernStyle.draw_resource(self, tile.resource, tc)
				else:
					var r_key := _get_resource_sprite_key(tile.resource)
					var custom_r_key := ("res_" + r_key) if r_key != "" else ""
					if custom_r_key != "" and _custom_base_imgs.has(custom_r_key):
						var cr_tex: ImageTexture = _get_custom_sprite(custom_r_key, 0, Color.WHITE)
						if cr_tex != null:
							if tile.resource == GameTypes.ResourceType.FISH:
								var fbob := sin(_anim_time * 2.0 + float(pos.x + pos.y)) * 1.2
								_draw_custom_sprite(cr_tex, custom_r_key, tc + Vector2(0.0, 5.0 + fbob), 18.0, 22.0)
							elif tile.resource == GameTypes.ResourceType.WHALE:
								var wbob := sin(_anim_time * 1.8 + float(pos.x + pos.y)) * 1.2
								_draw_custom_sprite(cr_tex, custom_r_key, tc + Vector2(0.0, 6.0 + wbob), 26.0, 30.0)
							else:
								_draw_shadow_ellipse(tc + Vector2(0.0, 5.0), 11.0, 5.0, 0.24)
								_draw_custom_sprite(cr_tex, custom_r_key, tc + Vector2(0.0, 8.0), 26.0, 30.0)
					else:
						var res_tex := _atlas.get_resource(tile.resource)
						if res_tex != null:
							draw_texture_rect(res_tex, Rect2(tc - Vector2(22.0, 28.0), Vector2(44.0, 44.0)), false)

			# Building sprite
			if tile.building != GameTypes.BuildingType.NONE:
				if tile.building == GameTypes.BuildingType.BRIDGE:
					var axis: Vector2i = _pick_bridge_axis(pos)
					var step_vec: Vector2 = (tile_to_world(pos + axis) - tile_to_world(pos)) * 0.54
					var deck_center: Vector2 = c + Vector2(0.0, 2.0)
					_draw_bridge_span(deck_center - step_vec, deck_center + step_vec)
				elif is_modern:
					var mb_owner: int = tile_owner
					var mb_col: Color = Color(0.32, 0.60, 0.94) if mb_owner < 0 or mb_owner >= state.players.size() else state.players[mb_owner].color
					if tile.building != GameTypes.BuildingType.PORT:
						_draw_shadow_ellipse(tc + Vector2(0.0, 6.0), 15.0, 6.5, 0.24)
					ModernStyle.draw_building(self, tile, tc, mb_col)
				elif tile.building == GameTypes.BuildingType.TEMPLE:
					if _custom_base_imgs.has("bldg_temple"):
						_draw_shadow_ellipse(tc + Vector2(0.0, 7.0), 17.0, 7.5, 0.28)
						var ct_tex: ImageTexture = _get_custom_sprite("bldg_temple", 0, Color.WHITE)
						if ct_tex != null:
							_draw_custom_sprite(ct_tex, "bldg_temple", tc + Vector2(0.0, 12.0), 40.0, 44.0)
					else:
						var t_tex := _atlas.get_named("ruins")
						if t_tex != null:
							draw_texture_rect(t_tex, Rect2(tc - Vector2(24.0, 32.0), Vector2(48.0, 48.0)), false, Color(1.0, 0.88, 0.45))
					_draw_text_shadow(tc + Vector2(-8.0, 8.0), "T%d" % tile.temple_level, 10, Color.GOLD)
				elif tile.building == GameTypes.BuildingType.MONUMENT:
					if _custom_base_imgs.has("bldg_monument"):
						_draw_shadow_ellipse(tc + Vector2(0.0, 7.0), 17.0, 7.5, 0.28)
						var cm_tex: ImageTexture = _get_custom_sprite("bldg_monument", 0, Color.WHITE)
						if cm_tex != null:
							_draw_custom_sprite(cm_tex, "bldg_monument", tc + Vector2(0.0, 12.0), 44.0, 46.0)
					else:
						var m_tex := _atlas.get_named("monument")
						if m_tex != null:
							draw_texture_rect(m_tex, Rect2(tc - Vector2(28.0, 42.0), Vector2(56.0, 56.0)), false)
				else:
					var b_key := _get_building_sprite_key(tile.building)
					var custom_b_key: String = "bldg_" + b_key
					if b_key != "" and _custom_base_imgs.has(custom_b_key):
						_draw_shadow_ellipse(tc + Vector2(0.0, 7.0), 17.0, 7.5, 0.28)
						var b_owner: int = 0
						if tile.territory_city_pos != Vector2i(-1, -1):
							var oc: TileModel = state.get_tile(tile.territory_city_pos)
							if oc != null:
								b_owner = oc.owner_id
						var b_col: Color = Color.WHITE if b_owner < 0 or b_owner >= state.players.size() else state.players[b_owner].color
						var cb_tex: ImageTexture = _get_custom_sprite(custom_b_key, b_owner, b_col)
						if cb_tex != null:
							_draw_custom_sprite(cb_tex, custom_b_key, tc + Vector2(0.0, 12.0), 38.0, 44.0)
					else:
						var b_tex := _atlas.get_named(b_key) if b_key != "" else null
						if b_tex != null:
							draw_texture_rect(b_tex, Rect2(tc - Vector2(24.0, 32.0), Vector2(48.0, 48.0)), false)

			# Ruins / Water Treasure sprite
			if tile.has_ruins:
				if is_modern:
					ModernStyle.draw_ruins(self, tc, tile.terrain == GameTypes.Terrain.WATER)
				else:
					var ruin_key := "prop_ruins_water" if (tile.terrain == GameTypes.Terrain.WATER and _custom_base_imgs.has("prop_ruins_water")) else "prop_ruins"
					if _custom_base_imgs.has(ruin_key):
						var custom_ruin: ImageTexture = _get_custom_sprite(ruin_key, 0, Color.WHITE)
						if custom_ruin != null:
							_draw_custom_sprite(custom_ruin, ruin_key, tc + Vector2(0.0, 12.0), 38.0, 44.0)
					else:
						var ruin_tex := _atlas.get_named("ruins")
						if ruin_tex != null:
							draw_texture_rect(ruin_tex, Rect2(tc - Vector2(24.0, 32.0), Vector2(48.0, 48.0)), false)

			# City sprite
			if tile.is_city:
				_draw_shadow_ellipse(tc + Vector2(0.0, 7.0), 20.0, 8.5, 0.34)
				var city_color := Color(0.90, 0.90, 0.92) if tile.owner_id == -1 else state.players[tile.owner_id].color
				if is_modern:
					ModernStyle.draw_city(self, tile, tc, city_color)
				else:
					var has_custom_wall := tile.has_wall and _custom_base_imgs.has("prop_wall")
					if has_custom_wall:
						var cw_tex: ImageTexture = _get_custom_sprite("prop_wall", 0, Color.WHITE)
						if cw_tex != null:
							_draw_custom_sprite(cw_tex, "prop_wall", tc + Vector2(0.0, 14.0), 50.0, 62.0, Color(0.95, 0.97, 1.0, 0.94))
					var city_lvl := clampi(tile.city_level, 1, 4)
					var city_sprite_key := "city_1" if city_lvl == 1 else ("city_2" if city_lvl == 2 else ("city_castle" if city_lvl == 3 else "city_4"))
					var custom_city: ImageTexture = _get_custom_sprite(city_sprite_key, tile.owner_id, city_color)
					if custom_city != null:
						var c_target_h := 42.0 + float(city_lvl - 1) * 6.5
						_draw_custom_sprite(custom_city, city_sprite_key, tc + Vector2(0.0, 12.0), c_target_h, c_target_h * 1.15)
					else:
						var tier_key := "city_%d" % clampi(tile.city_level, 1, 4)
						var city_tex := _atlas.get_named(tier_key)
						if city_tex == null:
							city_tex = _atlas.get_named("city")
						if city_tex != null:
							var c_size := 50.0 + float(clampi(tile.city_level, 1, 4) - 1) * 8.0
							draw_texture_rect(city_tex, Rect2(tc - Vector2(c_size * 0.5, c_size * 0.68), Vector2(c_size, c_size)), false, city_color)
					if tile.has_wall and not has_custom_wall:
						var wall_tex := _atlas.get_named("wall")
						if wall_tex != null:
							draw_texture_rect(wall_tex, Rect2(tc - Vector2(30.0, 36.0), Vector2(60.0, 52.0)), false, Color(0.88, 0.90, 0.95))

	# Top overlay pass: City bars & ruin badges (cached with board)
	for sum in range(state.width + state.height - 1):
		var x_start := maxi(0, sum - state.height + 1)
		var x_end := mini(state.width - 1, sum)
		for x in range(x_start, x_end + 1):
			var y := sum - x
			var pos := Vector2i(x, y)
			if not GameEngine.is_tile_explored(state, view_pid, pos):
				continue
			var tile: TileModel = state.get_tile(pos)
			var tc := tile_to_world(pos) + (Vector2(0.0, 4.0) if tile.terrain == GameTypes.Terrain.WATER else Vector2.ZERO)

			if tile.has_ruins:
				var ruin_u: UnitModel = state.get_unit_at(pos)
				if ruin_u != null and ruin_u.is_hidden and ruin_u.owner_id != view_pid and not GameEngine.is_at_peace(state, view_pid, ruin_u.owner_id):
					ruin_u = null
				if ruin_u != null:
					var r_pts := _diamond_pts(tc, 0.90)
					r_pts.append(r_pts[0])
					draw_polyline(r_pts, Color(1.0, 0.85, 0.22, 0.95), 2.5, true)
					var can_ex := ruin_u.owner_id == view_pid and GameEngine.can_examine_ruins(state, ruin_u)
					var badge_txt := "RUIN!" if can_ex else "RUIN"
					var badge_bg := Color(0.55, 0.38, 0.05, 0.94) if can_ex else Color(0.22, 0.18, 0.10, 0.88)
					var badge_border := Color(1.0, 0.86, 0.25) if can_ex else Color(0.85, 0.68, 0.25)
					var badge_col := Color(1.0, 0.95, 0.55) if can_ex else Color(0.95, 0.82, 0.45)
					var b_rect := Rect2(tc + Vector2(-20.0, -48.0), Vector2(40.0, 14.0))
					draw_rect(b_rect, badge_bg, true)
					draw_rect(b_rect, badge_border, false, 1.5)
					draw_string(_font, b_rect.position + Vector2(5.0, 11.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_col)
				else:
					var r_pts := _diamond_pts(tc, 0.72)
					r_pts.append(r_pts[0])
					draw_polyline(r_pts, Color(1.0, 0.84, 0.25, 0.55), 1.5, true)

			if tile.resource == GameTypes.ResourceType.WHALE:
				var whale_u: UnitModel = state.get_unit_at(pos)
				if whale_u != null and whale_u.is_hidden and whale_u.owner_id != view_pid and not GameEngine.is_at_peace(state, view_pid, whale_u.owner_id):
					whale_u = null
				if whale_u != null:
					var can_hunt := whale_u.owner_id == view_pid and GameEngine.can_harvest(state, pos)
					var w_pts := _diamond_pts(tc, 0.90)
					w_pts.append(w_pts[0])
					draw_polyline(w_pts, Color(1.0, 0.86, 0.20, 0.98) if can_hunt else Color(0.45, 0.90, 1.0, 0.85), 3.0 if can_hunt else 2.2, true)
				else:
					var w_pts := _diamond_pts(tc, 0.72)
					w_pts.append(w_pts[0])
					draw_polyline(w_pts, Color(0.45, 0.92, 1.0, 0.50), 1.5, true)

			if tile.is_city:
				var city_color := Color(0.85, 0.85, 0.85) if tile.owner_id == -1 else state.players[tile.owner_id].color
				var occ := state.get_unit_at(pos)
				var is_sieged := occ != null and occ.owner_id != tile.owner_id
				var bar_bg := Rect2(tc + Vector2(-32.0, 10.0), Vector2(64.0, 14.0))
				draw_rect(bar_bg, Color(0.06, 0.08, 0.12, 0.94), true)
				draw_rect(bar_bg, Color(1.0, 0.30, 0.20) if is_sieged else city_color, false, 2.0 if is_sieged else 1.5)
				var lvl_str := ("★%d" % tile.city_level) if tile.is_capital else ("L%d" % tile.city_level)
				_draw_text_shadow(bar_bg.position + Vector2(3.0, 11.0), lvl_str, 10, Color.GOLD if tile.is_capital else Color.WHITE)

				var needed := tile.get_pop_needed()
				var city_units := int(_city_unit_counts.get(pos, 0)) if tile.owner_id != -1 else 0
				var seg_x := bar_bg.position.x + 23.0
				var seg_w := maxf(3.0, (bar_bg.size.x - 26.0 - float(needed - 1) * 1.5) / float(needed))
				for i in range(needed):
					var sx := seg_x + float(i) * (seg_w + 1.5)
					draw_rect(Rect2(Vector2(sx, bar_bg.position.y + 3.0), Vector2(seg_w, 8.0)), Color(0.25, 0.85, 1.0) if i < tile.population else Color(0.22, 0.26, 0.34), true)
					if i < city_units:
						draw_circle(Vector2(sx + seg_w * 0.5, bar_bg.position.y + 7.0), 1.8, Color(0.05, 0.08, 0.12) if i < tile.population else Color(0.95, 0.95, 0.98))

				if tile.has_wall:
					var w_rect := Rect2(bar_bg.position + Vector2(bar_bg.size.x + 2.0, 0.0), Vector2(16.0, 14.0))
					draw_rect(w_rect, Color(0.14, 0.22, 0.36, 0.95), true)
					draw_rect(w_rect, Color(0.65, 0.82, 1.0), false, 1.2)
					draw_string(_font, w_rect.position + Vector2(3.0, 11.0), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.94, 1.0))

				if is_sieged:
					var s_rect := Rect2(tc + Vector2(-24.0, -45.0), Vector2(48.0, 14.0))
					draw_rect(s_rect, Color(0.82, 0.18, 0.06, 0.96), true)
					draw_rect(s_rect, Color(1.0, 0.72, 0.35), false, 1.0)
					draw_string(_font, s_rect.position + Vector2(7.0, 11.0), "SIEGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _draw_units(ul: CanvasItem) -> void:
	if state == null or _atlas == null:
		return
	var is_modern := visual_style == VisualStyle.MODERN
	var view_pid := get_view_player_id()
	var unit_positions: Array[Vector2i] = []
	for p: Vector2i in state.units.keys():
		unit_positions.append(p)
	unit_positions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var sa := a.x + a.y
		var sb := b.x + b.y
		return a.y < b.y if sa == sb else sa < sb
	)
	for pos: Vector2i in unit_positions:
		if not GameEngine.is_tile_explored(state, view_pid, pos):
			continue
		var unit: UnitModel = state.units[pos]
		if unit.is_hidden and unit.owner_id != view_pid and not GameEngine.is_at_peace(state, view_pid, unit.owner_id):
			continue
		var tile: TileModel = state.get_tile(pos)
		var tc := tile_to_world(pos) + (Vector2(0.0, 4.0) if tile.terrain == GameTypes.Terrain.WATER else Vector2.ZERO)
		var on_water := tile.terrain == GameTypes.Terrain.WATER and tile.building != GameTypes.BuildingType.BRIDGE
		var p_color: Color = state.players[unit.owner_id].color
		var is_friendly := unit.owner_id == state.current_player_id
		var has_action := is_friendly and bool(_ready_unit_ids.get(unit.id, false))
		var is_dimmed := is_friendly and not has_action

		var unit_key := _atlas.get_unit_key(unit.unit_type)
		if on_water and unit.unit_type != GameTypes.UnitType.AIRSHIP:
			match unit.ship_type:
				GameTypes.ShipType.BOMBER:
					unit_key = "bomber_ship"
				GameTypes.ShipType.SUBMARINE:
					unit_key = "submarine"
				GameTypes.ShipType.SCOUT:
					unit_key = "scout_ship"
				_:
					unit_key = "boat"
		var u_tex: Texture2D = null
		var custom_unit: bool = false
		if not is_modern:
			var custom_unit_key: String = "unit_" + unit_key
			if _custom_base_imgs.has(custom_unit_key):
				u_tex = _get_custom_sprite(custom_unit_key, unit.owner_id, p_color)
				custom_unit = u_tex != null
			if u_tex == null:
				u_tex = _atlas.get_unit_colored(unit_key, p_color, is_dimmed)

		var tint := Color(1.0, 0.45, 0.45) if _unit_flashes.has(unit.id) else (Color(0.62, 0.62, 0.66) if (custom_unit and is_dimmed) else Color.WHITE)
		if unit.is_hidden:
			tint.a = 0.55

		var is_airship := unit.unit_type == GameTypes.UnitType.AIRSHIP
		var bob := 0.0
		if is_airship:
			bob = sin(_anim_time * 2.8 + float(pos.x + pos.y)) * 2.2 - 3.0
		elif on_water:
			bob = sin(_anim_time * 2.4 + float(pos.x * 1.3 + pos.y)) * 1.5

		var base_uc: Vector2 = tc + (_unit_offsets.get(unit.id, Vector2.ZERO) as Vector2)
		_draw_shadow_ellipse(base_uc + Vector2(0.0, 6.0 if is_airship else 4.0), 14.0 if is_airship else 12.0, 5.5, 0.26 if is_airship else 0.34, ul)
		if has_action:
			var ring_pts := PackedVector2Array()
			var ring_c := base_uc + Vector2(0.0, 4.5)
			for ri: int in range(17):
				var rang := (TAU * float(ri % 16)) / 16.0
				ring_pts.append(ring_c + Vector2(cos(rang) * 15.0, sin(rang) * 7.2))
			ul.draw_polyline(ring_pts, Color(0.35, 0.96, 1.0, 0.92), 2.0, true)
		var uc: Vector2 = base_uc + Vector2(0.0, bob)
		var is_giant: bool = unit.unit_type == GameTypes.UnitType.GIANT and not on_water
		if is_modern:
			ModernStyle.draw_unit(ul, unit, unit_key, uc + Vector2(0.0, 4.0), p_color, is_dimmed, _unit_flashes.has(unit.id))
		elif custom_unit and u_tex != null:
			var custom_unit_key: String = "unit_" + unit_key
			var target_uh: float = 37.0
			var max_uw: float = 38.0
			if is_giant:
				target_uh = 50.0
				max_uw = 46.0
			elif on_water:
				if unit_key == "bomber_ship":
					target_uh = 48.0
					max_uw = 50.0
				elif unit_key == "scout_ship":
					target_uh = 40.0
					max_uw = 42.0
				elif unit_key == "boat":
					target_uh = 26.0
					max_uw = 29.0
				else:
					target_uh = 32.0
					max_uw = 36.0
			elif unit_key == "rider":
				target_uh = 34.0
				max_uw = 37.0
			elif unit_key == "knight":
				target_uh = 44.0
				max_uw = 48.0
			elif unit_key == "catapult":
				target_uh = 39.0
				max_uw = 42.0
			_draw_custom_sprite(u_tex, custom_unit_key, uc + Vector2(0.0, 6.0), target_uh, max_uw, tint, ul)
		elif u_tex != null:
			var u_size := 58.0 if is_giant else 50.0
			var u_rect := Rect2(uc - Vector2(u_size * 0.5, u_size * 0.78), Vector2(u_size, u_size))
			ul.draw_texture_rect(u_tex, u_rect, false, tint)
		else:
			ul.draw_circle(uc - Vector2(0, 12), 14.0, p_color)
		if not is_modern and unit_key == "bomber_ship":
			var bomb_c := uc + Vector2(-15.0, -14.0)
			ul.draw_circle(bomb_c, 4.4, Color(0.10, 0.12, 0.16, tint.a) if not is_dimmed else Color(0.18, 0.20, 0.24, tint.a))
			ul.draw_arc(bomb_c, 4.4, 0.0, TAU, 12, Color(0.98, 0.80, 0.25, tint.a), 1.2, true)
			ul.draw_circle(bomb_c + Vector2(2.6, -3.4), 2.0, Color(1.0, 0.52, 0.12, tint.a))
		if on_water and unit.unit_type in [GameTypes.UnitType.MIND_BENDER, GameTypes.UnitType.CLOAK]:
			_draw_ship_passenger_badge(ul, unit, uc, is_dimmed, tint.a)

		if has_action:
			var dot_pos := uc + Vector2(14.0, -30.0)
			ul.draw_circle(dot_pos, 5.0, Color(0.1, 0.15, 0.22))
			ul.draw_circle(dot_pos, 3.5, Color(0.35, 0.95, 1.0))

		var hp_bg := Rect2(uc + Vector2(6.0, -6.0), Vector2(22.0, 13.0))
		ul.draw_rect(hp_bg, Color(0.06, 0.08, 0.12, 0.80 if is_dimmed else 0.92), true)
		ul.draw_rect(hp_bg, Color(0.22, 0.28, 0.38, 0.70) if is_dimmed else Color(0.28, 0.36, 0.48, 0.85), false, 1.0)
		var hp_col := (Color(0.62, 0.66, 0.72) if is_dimmed else Color.WHITE) if unit.hp > unit.max_hp / 2 else Color(1.0, 0.55, 0.35)
		_draw_text_shadow(hp_bg.position + Vector2(3.0, 10.0), str(unit.hp), 10, hp_col, ul)
		if unit.is_veteran:
			_draw_text_shadow(uc + Vector2(-20.0, -26.0), "★", 12, Color.GOLD, ul)
		if tile.resource == GameTypes.ResourceType.WHALE:
			var can_hunt := unit.owner_id == view_pid and GameEngine.can_harvest(state, pos)
			var w_txt := "HUNT +10★!" if can_hunt else "WHALE +10★"
			var tw := _font.get_string_size(w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var bw := maxf(66.0, tw + 10.0)
			var w_rect := Rect2(uc + Vector2(-bw * 0.5, -50.0), Vector2(bw, 15.0))
			var w_bg := Color(0.68, 0.44, 0.04, 0.96) if can_hunt else Color(0.10, 0.24, 0.36, 0.92)
			var w_border := Color(1.0, 0.90, 0.28) if can_hunt else Color(0.45, 0.88, 1.0)
			var w_col := Color(1.0, 0.97, 0.65) if can_hunt else Color(0.82, 0.95, 1.0)
			ul.draw_rect(w_rect, w_bg, true)
			ul.draw_rect(w_rect, w_border, false, 1.8 if can_hunt else 1.3)
			ul.draw_string(_font, w_rect.position + Vector2((bw - tw) * 0.5, 11.5), w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, w_col)


func _draw_ship_passenger_badge(ul: CanvasItem, unit: UnitModel, uc: Vector2, is_dimmed: bool, alpha: float) -> void:
	if unit.unit_type != GameTypes.UnitType.MIND_BENDER and unit.unit_type != GameTypes.UnitType.CLOAK:
		return
	var bc := uc + Vector2(-17.0, -4.0)
	var dim_f := 0.72 if is_dimmed else 1.0
	if unit.unit_type == GameTypes.UnitType.MIND_BENDER:
		var bg_col := Color(0.24 * dim_f, 0.14 * dim_f, 0.44 * dim_f, 0.94 * alpha)
		var rim_col := Color(0.42 * dim_f, 0.96 * dim_f, 1.0 * dim_f, 0.96 * alpha)
		var cross_col := Color(0.82 * dim_f, 1.0 * dim_f, 0.96 * dim_f, alpha)
		ul.draw_circle(bc, 8.2, bg_col)
		ul.draw_arc(bc, 8.2, 0.0, TAU, 16, rim_col, 1.6, true)
		ul.draw_line(bc + Vector2(-4.4, 0.0), bc + Vector2(4.4, 0.0), cross_col, 2.4, true)
		ul.draw_line(bc + Vector2(0.0, -4.4), bc + Vector2(0.0, 4.4), cross_col, 2.4, true)
	else:
		var bg_col := Color(0.10 * dim_f, 0.12 * dim_f, 0.18 * dim_f, 0.95 * alpha)
		var rim_col := Color(0.96 * dim_f, 0.78 * dim_f, 0.28 * dim_f, 0.96 * alpha)
		var hood_col := Color(0.32 * dim_f, 0.36 * dim_f, 0.46 * dim_f, alpha)
		var slit_col := Color(0.05, 0.06, 0.09, alpha)
		var eye_col := Color(0.98 * dim_f, 0.82 * dim_f, 0.28 * dim_f, alpha)
		ul.draw_circle(bc, 8.2, bg_col)
		ul.draw_arc(bc, 8.2, 0.0, TAU, 16, rim_col, 1.6, true)
		ul.draw_colored_polygon(PackedVector2Array([
			bc + Vector2(-4.8, 3.6), bc + Vector2(-3.2, -2.0), bc + Vector2(0.0, -5.2),
			bc + Vector2(3.2, -2.0), bc + Vector2(4.8, 3.6),
		]), hood_col)
		ul.draw_colored_polygon(PackedVector2Array([
			bc + Vector2(-3.0, 1.8), bc + Vector2(-2.2, -1.6), bc + Vector2(0.0, -2.8),
			bc + Vector2(2.2, -1.6), bc + Vector2(3.0, 1.8),
		]), slit_col)
		ul.draw_circle(bc + Vector2(-1.6, -0.4), 1.1, eye_col)
		ul.draw_circle(bc + Vector2(1.6, -0.4), 1.1, eye_col)

func _draw_overlay(ov: CanvasItem) -> void:
	if state == null:
		return
	var view_pid := get_view_player_id()

	# Ambient board life (shimmering water glints, city/forge chimney smoke, wonder/ruin sparkles, drifting fog clouds)
	if DisplayServer.get_name() != "headless":
		_draw_ambient_life(ov, view_pid)

	# Enemy threat preview (sparse)
	for pos: Vector2i in threat_moves:
		if not GameEngine.is_tile_explored(state, view_pid, pos):
			continue
		var tc := _tile_overlay_pos(pos)
		var tm_pts := _diamond_pts(tc, 0.86)
		ov.draw_colored_polygon(tm_pts, Color(1.0, 0.62, 0.18, 0.18))
		tm_pts.append(tm_pts[0])
		ov.draw_polyline(tm_pts, Color(1.0, 0.68, 0.22, 0.72), 2.0, true)
	for pos: Vector2i in threat_attacks:
		if _threat_moves_set.has(pos) or not GameEngine.is_tile_explored(state, view_pid, pos):
			continue
		var tc := _tile_overlay_pos(pos)
		var ta_pts := _diamond_pts(tc, 0.88)
		ta_pts.append(ta_pts[0])
		ov.draw_polyline(ta_pts, Color(1.0, 0.35, 0.18, 0.58), 1.8, true)

	# Valid move highlights (clean modern translucent tile tint + crisp center marker)
	for pos: Vector2i in valid_moves:
		if not GameEngine.is_tile_explored(state, view_pid, pos):
			continue
		var tc := _tile_overlay_pos(pos)
		if pos == tutorial_target_pos:
			var g_pts := _diamond_pts(tc, 0.86)
			ov.draw_colored_polygon(g_pts, Color(0.25, 1.0, 0.50, 0.30))
			g_pts.append(g_pts[0])
			ov.draw_polyline(g_pts, Color(0.32, 1.0, 0.56, 0.96), 2.6, true)
			ov.draw_circle(tc, 6.0, Color(0.35, 1.0, 0.58, 0.98))
		else:
			var is_hov_m := (pos == hovered_pos) or (pos == kbd_target_pos)
			var m_tile := _diamond_pts(tc, 0.84)
			ov.draw_colored_polygon(m_tile, Color(0.26, 0.88, 0.96, 0.24 if is_hov_m else 0.14))
			m_tile.append(m_tile[0])
			ov.draw_polyline(m_tile, Color(0.45, 0.95, 1.0, 0.88 if is_hov_m else 0.45), 2.2 if is_hov_m else 1.4, true)
			var dot_r := 5.2 if is_hov_m else 3.8
			ov.draw_circle(tc + Vector2(0.0, 1.0), dot_r + 1.0, Color(0.04, 0.12, 0.18, 0.38))
			ov.draw_circle(tc, dot_r, Color(0.88, 0.99, 1.0, 0.95))
			ov.draw_arc(tc, dot_r + 2.2, 0.0, TAU, 16, Color(0.32, 0.92, 1.0, 0.72), 1.4, true)

	# Tutorial tap highlight
	if state.in_bounds(tutorial_target_pos) and GameEngine.is_tile_explored(state, view_pid, tutorial_target_pos):
		var tc := _tile_overlay_pos(tutorial_target_pos)
		var tt_pts := _diamond_pts(tc, 1.02)
		ov.draw_colored_polygon(tt_pts, Color(0.22, 1.0, 0.45, 0.24))
		tt_pts.append(tt_pts[0])
		ov.draw_polyline(tt_pts, Color(0.25, 1.0, 0.45, 1.0), 3.5, true)
		ov.draw_string(_font, tc + Vector2(-24.0, -34.0), "TAP HERE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.40, 1.0, 0.55))

	# Auto-Explore badges on friendly units
	for au: UnitModel in state.units.values():
		if au.owner_id == view_pid and au.auto_explore:
			var atc := _tile_overlay_pos(au.pos)
			var abg := Rect2(atc + Vector2(-17.0, -34.0), Vector2(34.0, 13.0))
			ov.draw_rect(abg, Color(0.05, 0.14, 0.22, 0.92), true)
			ov.draw_rect(abg, Color(0.28, 0.92, 1.0, 0.95), false, 1.1)
			ov.draw_string(_font, abg.position + Vector2(3.5, 10.0), "AUTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.45, 0.96, 1.0))

	# Natural Wonders landmarks (visible in both Modern & Classic)
	for wt: TileModel in state.tiles.values():
		if wt.wonder == GameTypes.WonderType.NONE or not GameEngine.is_tile_explored(state, view_pid, wt.pos):
			continue
		var winfo: Dictionary = GameTypes.WONDER_INFO.get(wt.wonder, {})
		var wcol: Color = winfo.get("color", Color(1.0, 0.85, 0.30))
		var wtc := _tile_overlay_pos(wt.pos)
		var w_pts := _diamond_pts(wtc, 0.78)
		ov.draw_colored_polygon(w_pts, Color(wcol.r, wcol.g, wcol.b, 0.22))
		w_pts.append(w_pts[0])
		ov.draw_polyline(w_pts, wcol, 2.4, true)
		if visual_style == VisualStyle.MODERN and wt.wonder == GameTypes.WonderType.ANCIENT_LIGHTHOUSE:
			var lh_tex := BoardStyleModern.get_diorama_texture("wonder_lighthouse")
			if lh_tex != null:
				BoardStyleModern._draw_diorama_sprite(ov, lh_tex, wtc + Vector2(0.0, 22.0), 74.0)
				continue
		var badge_pos := wtc + Vector2(0.0, -14.0)
		ov.draw_circle(badge_pos, 9.0, Color(0.05, 0.08, 0.14, 0.92))
		ov.draw_arc(badge_pos, 9.0, 0.0, TAU, 20, wcol, 2.0, true)
		ov.draw_string(_font, badge_pos + Vector2(-4.5, 4.5), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, wcol)

	# Keyboard tactical target reticle (arrow keys + Space)
	if state.in_bounds(kbd_target_pos) and (kbd_target_pos in valid_moves or kbd_target_pos in attack_targets):
		var ktc := _tile_overlay_pos(kbd_target_pos)
		var is_atk := kbd_target_pos in attack_targets
		var col := Color(1.0, 0.86, 0.25, 1.0) if is_atk else Color(0.28, 0.96, 1.0, 1.0)
		var k_fill := _diamond_pts(ktc, 0.86)
		ov.draw_colored_polygon(k_fill, Color(col.r, col.g, col.b, 0.22))
		var k_outer := _diamond_pts(ktc, 0.98)
		k_outer.append(k_outer[0])
		ov.draw_polyline(k_outer, col, 3.6, true)
		var k_inner := _diamond_pts(ktc, 0.72)
		k_inner.append(k_inner[0])
		ov.draw_polyline(k_inner, Color(1.0, 1.0, 1.0, 0.9), 1.8, true)
		if state.in_bounds(selected_pos):
			_draw_tactical_arrow(ov, _tile_overlay_pos(selected_pos), ktc, is_atk)

	# Desktop hover highlight, movement path preview & mini-tooltip
	var is_desktop_hover := not (OS.get_name() in ["iOS", "Android"]) and DisplayServer.get_name() != "headless"
	if is_desktop_hover and state.in_bounds(hovered_pos) and GameEngine.is_tile_explored(state, view_pid, hovered_pos):
		var htc := _tile_overlay_pos(hovered_pos)
		if hovered_pos != selected_pos:
			var h_pts := _diamond_pts(htc, 0.93)
			h_pts.append(h_pts[0])
			ov.draw_polyline(h_pts, Color(0.85, 0.95, 1.0, 0.58), 2.0, true)
		if state.in_bounds(selected_pos) and (_valid_moves_set.has(hovered_pos) or _attack_targets_set.has(hovered_pos)):
			_draw_tactical_arrow(ov, _tile_overlay_pos(selected_pos), htc, _attack_targets_set.has(hovered_pos))
		if not _attack_targets_set.has(hovered_pos):
			var ht: TileModel = state.get_tile(hovered_pos)
			if ht != null:
				var parts: Array[String] = []
				if ht.is_city:
					var owner_lbl := state.players[ht.owner_id].name if (ht.owner_id >= 0 and ht.owner_id < state.players.size()) else "Village"
					parts.append("%s Lv.%d (%s)" % [ht.city_name, ht.city_level, owner_lbl])
				else:
					parts.append(str(GameTypes.TERRAIN_NAMES.get(ht.terrain, "Land")))
				if ht.wonder != GameTypes.WonderType.NONE:
					var wi: Dictionary = GameTypes.WONDER_INFO.get(ht.wonder, {})
					parts.append("★ %s (%s)" % [str(wi.get("name", "Wonder")), str(wi.get("short", "+2★/t"))])
				elif ht.has_ruins:
					parts.append("Ruins")
				elif ht.building != GameTypes.BuildingType.NONE:
					parts.append(str(GameTypes.BUILDING_NAMES.get(ht.building, "")))
				elif ht.resource != GameTypes.ResourceType.NONE:
					parts.append(str(GameTypes.RESOURCE_NAMES.get(ht.resource, "")))
				var def_l := GameEngine.get_tile_defense_label(state, hovered_pos, view_pid)
				if def_l != "":
					parts.append("Def " + def_l)
				var tip_str := " · ".join(parts)
				if tip_str != "":
					var tw := _font.get_string_size(tip_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
					var t_bg := Rect2(htc + Vector2(-tw * 0.5, -42.0), Vector2(tw, 17.0))
					ov.draw_rect(t_bg, Color(0.05, 0.08, 0.14, 0.90), true)
					ov.draw_rect(t_bg, Color(0.42, 0.62, 0.88, 0.78), false, 1.0)
					ov.draw_string(_font, t_bg.position + Vector2(6.0, 12.5), tip_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 0.95, 1.0))

	# Selected tile highlight (clean soft pulsing double-halo ivory-gold frame) + owning city glow
	if state.in_bounds(selected_pos) and GameEngine.is_tile_explored(state, view_pid, selected_pos):
		var tc := _tile_overlay_pos(selected_pos)
		var pulse := 0.5 + 0.5 * sin(_anim_time * 3.6)
		var s_fill := _diamond_pts(tc, 0.92)
		ov.draw_colored_polygon(s_fill, Color(1.0, 0.94, 0.68, 0.11 + 0.07 * pulse))
		var s_glow := _diamond_pts(tc, 0.98)
		s_glow.append(s_glow[0])
		ov.draw_polyline(s_glow, Color(1.0, 0.86, 0.36, 0.42 + 0.25 * pulse), 5.0, true)
		var s_pts := _diamond_pts(tc, 0.94)
		s_pts.append(s_pts[0])
		ov.draw_polyline(s_pts, Color(1.0, 0.98, 0.88, 0.98), 2.4, true)
		var sel_tile: TileModel = state.get_tile(selected_pos)
		if sel_tile != null and sel_tile.territory_city_pos != Vector2i(-1, -1) and sel_tile.territory_city_pos != selected_pos:
			var oc_pos := sel_tile.territory_city_pos
			if GameEngine.is_tile_explored(state, view_pid, oc_pos):
				var oc_world := tile_to_world(oc_pos)
				var glow_pts := _diamond_pts(oc_world, 0.96)
				ov.draw_colored_polygon(glow_pts, Color(0.25, 0.88, 1.0, 0.24))
				glow_pts.append(glow_pts[0])
				ov.draw_polyline(glow_pts, Color(0.35, 0.95, 1.0, 0.98), 3.2, true)
				var outer_pts := _diamond_pts(oc_world, 1.05)
				outer_pts.append(outer_pts[0])
				ov.draw_polyline(outer_pts, Color(1.0, 1.0, 1.0, 0.65), 1.5, true)

	# Attack highlights & combat previews (sparse)
	var sel_unit: UnitModel = state.get_unit_at(selected_pos) if state.in_bounds(selected_pos) else null
	var hovered_atk_pos := Vector2i(-1, -1)
	for pos: Vector2i in attack_targets:
		if not GameEngine.is_tile_explored(state, view_pid, pos):
			continue
		var tc := _tile_overlay_pos(pos)
		var a_fill := _diamond_pts(tc, 0.88)
		ov.draw_colored_polygon(a_fill, Color(1.0, 0.28, 0.26, 0.22))
		var a_pts := _diamond_pts(tc, 0.92)
		a_pts.append(a_pts[0])
		ov.draw_polyline(a_pts, Color(1.0, 0.34, 0.30, 0.96), 2.8, true)
		if sel_unit != null:
			if pos == hovered_pos or pos == pinned_preview_pos:
				hovered_atk_pos = pos
				continue
			var prev: Dictionary = GameEngine.preview_attack(state, sel_unit, pos)
			var is_infil: bool = bool(prev.get("infiltrate", false))
			var is_conv: bool = bool(prev.get("convert", false))
			var is_kills: bool = bool(prev.get("kills", false))
			var deal_v: int = int(prev.get("deal", 0))
			var retal_v: int = int(prev.get("retaliate", 0))
			var p_text := "INFIL!" if is_infil else ("CONV!" if is_conv else ("KILL -%d" % deal_v if is_kills else "-%d / -%d" % [deal_v, retal_v]))
			var box_w := maxf(58.0, _font.get_string_size(p_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0)
			var p_bg := Rect2(tc + Vector2(-box_w * 0.5, -48.0), Vector2(box_w, 15.0))
			ov.draw_rect(p_bg, Color(0.18, 0.04, 0.05, 0.96), true)
			ov.draw_rect(p_bg, Color(1.0, 0.82, 0.30) if (is_kills or is_conv or is_infil) else Color(1.0, 0.35, 0.35), false, 1.2)
			ov.draw_string(_font, p_bg.position + Vector2(5.0, 11.5), p_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.88, 0.35) if (is_kills or is_conv or is_infil) else Color.WHITE)

	if hovered_atk_pos != Vector2i(-1, -1) and sel_unit != null:
		var tc := _tile_overlay_pos(hovered_atk_pos)
		var prev: Dictionary = GameEngine.preview_attack(state, sel_unit, hovered_atk_pos)
		var def_u: UnitModel = state.get_unit_at(hovered_atk_pos)
		var is_infil: bool = bool(prev.get("infiltrate", false))
		var is_conv: bool = bool(prev.get("convert", false))
		var is_kills: bool = bool(prev.get("kills", false))
		var attacker_dies: bool = bool(prev.get("attacker_dies", false))
		var deal_v: int = int(prev.get("deal", 0))
		var retal_v: int = int(prev.get("retaliate", 0))
		var hp_after: int = int(prev.get("defender_hp_after", 0))
		var def_label: String = str(prev.get("def_label", ""))
		var is_splash: bool = bool(prev.get("splash", false))

		var line1 := ""
		var line2 := ""
		var border_col := Color(1.0, 0.35, 0.35)
		var line1_col := Color.WHITE
		if is_infil:
			line1 = "INFILTRATE CITY"
			line2 = "Spawns Daggers"
			border_col = Color(1.0, 0.82, 0.30)
			line1_col = Color(1.0, 0.88, 0.35)
		elif is_conv:
			line1 = "CONVERT UNIT"
			line2 = "Joins your tribe"
			border_col = Color(1.0, 0.82, 0.30)
			line1_col = Color(1.0, 0.88, 0.35)
		else:
			if is_kills:
				line1 = "LETHAL! -%d" % deal_v
				border_col = Color(1.0, 0.82, 0.30)
				line1_col = Color(1.0, 0.88, 0.35)
			elif attacker_dies:
				line1 = "Deal %d | Take %d (DIES!)" % [deal_v, retal_v]
				border_col = Color(1.0, 0.25, 0.25)
				line1_col = Color(1.0, 0.42, 0.42)
			elif retal_v == 0:
				line1 = "Deal %d | Safe (0 retal)" % deal_v
				border_col = Color(0.35, 0.90, 0.48)
				line1_col = Color(0.55, 1.0, 0.65)
			else:
				line1 = "Deal %d | Take %d" % [deal_v, retal_v]

			var parts: Array[String] = []
			if def_u != null:
				parts.append("HP %d->%d" % [def_u.hp, hp_after])
			if def_label != "":
				parts.append(def_label)
			if is_splash:
				parts.append("Splash")
			line2 = " · ".join(parts)

		var w1: float = _font.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var w2: float = _font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var box_w: float = maxf(98.0, maxf(w1, w2) + 14.0)
		var box_h: float = 30.0
		var p_bg := Rect2(tc + Vector2(-box_w * 0.5, -58.0), Vector2(box_w, box_h))
		ov.draw_rect(p_bg, Color(0.10, 0.04, 0.06, 0.97), true)
		ov.draw_rect(p_bg, border_col, false, 1.5)
		ov.draw_string(_font, p_bg.position + Vector2(6.0, 12.0), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, line1_col)
		if line2 != "":
			ov.draw_string(_font, p_bg.position + Vector2(6.0, 24.5), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82, 0.90, 0.98))

	# Burst particles (combat / capture / level-up juice)
	for bp: Dictionary in _burst_particles:
		var pt: float = bp["age"] / bp["duration"]
		var bc: Color = bp["color"]
		bc.a = (1.0 - pt) * 0.95
		var sz: float = float(bp["size"]) * (1.0 - pt * 0.45)
		ov.draw_circle(bp["pos"], sz, bc)

	# Floating damage / action numbers
	for ft: Dictionary in _float_texts:
		var t: float = ft["age"] / ft["duration"]
		var draw_pos: Vector2 = ft["pos"] + Vector2(-14.0, -32.0 * t)
		var col: Color = ft["color"]
		col.a = 1.0 - t
		ov.draw_string(_font, draw_pos + Vector2(1, 1), ft["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0, 0, 0, col.a))
		ov.draw_string(_font, draw_pos, ft["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

func _draw_ambient_life(ov: CanvasItem, view_pid: int) -> void:
	for tile: TileModel in state.tiles.values():
		var pos := tile.pos
		var phase := float(pos.x * 13 + pos.y * 29) * 0.37
		if not GameEngine.is_tile_explored(state, view_pid, pos):
			# Gentle drifting cloud puffs on ~18% of fog tiles (Polytopia feel)
			if ((pos.x * 7 + pos.y * 11) % 6) == 0:
				var fc := tile_to_world(pos)
				var drift := sin(_anim_time * 0.38 + phase) * 14.0
				var bob_c := cos(_anim_time * 0.25 + phase) * 2.5
				var cc := fc + Vector2(drift, -6.0 + bob_c)
				ov.draw_circle(cc + Vector2(-7.0, 1.0), 7.5, Color(1.0, 1.0, 1.0, 0.18))
				ov.draw_circle(cc + Vector2(2.0, -2.0), 9.5, Color(1.0, 1.0, 1.0, 0.22))
				ov.draw_circle(cc + Vector2(10.0, 1.5), 6.5, Color(1.0, 1.0, 1.0, 0.16))
			continue

		var tc := _tile_overlay_pos(pos)
		if tile.terrain == GameTypes.Terrain.WATER:
			# Subtle sunlit water shimmer ripples
			if ((pos.x + pos.y * 3) & 1) == 0:
				var wave := sin(_anim_time * 1.45 + phase)
				var shimmer_a := clampf(0.12 + 0.20 * (0.5 + 0.5 * wave), 0.0, 0.36)
				var wx := wave * 6.5
				ov.draw_line(tc + Vector2(-10.0 + wx, -2.0), tc + Vector2(2.0 + wx, -2.0), Color(0.92, 0.99, 1.0, shimmer_a), 1.6, true)
				ov.draw_line(tc + Vector2(-2.0 - wx * 0.7, 6.0), tc + Vector2(9.0 - wx * 0.7, 6.0), Color(0.86, 0.98, 1.0, shimmer_a * 0.75), 1.3, true)
		elif tile.is_city or tile.building == GameTypes.BuildingType.FORGE:
			# Cozy rising chimney smoke wisps on cities and forges
			var base_off := Vector2(6.0, -26.0) if tile.is_city else Vector2(4.0, -20.0)
			for si: int in range(2):
				var st := fmod(_anim_time * 0.45 + phase * 0.2 + float(si) * 0.5, 1.0)
				var sp := tc + base_off + Vector2(sin(_anim_time * 1.4 + float(si) * 2.1 + phase) * 3.5 + st * 4.0, -st * 18.0)
				var sa := sin(st * PI) * (0.28 if tile.is_city else 0.36)
				var scol := Color(0.98, 0.97, 0.94, sa) if tile.is_city else Color(0.88, 0.84, 0.80, sa)
				ov.draw_circle(sp, 2.2 + st * 3.2, scol)
		if tile.has_ruins:
			# Subtle golden mystery glint on unexplored ruins
			var gl := 0.5 + 0.5 * sin(_anim_time * 2.8 + phase)
			ov.draw_circle(tc + Vector2(0.0, -14.0), 2.0 + gl * 1.8, Color(1.0, 0.90, 0.42, 0.25 + 0.45 * gl))
		if tile.wonder != GameTypes.WonderType.NONE:
			var wp := 0.5 + 0.5 * sin(_anim_time * 2.4 + phase)
			if tile.wonder == GameTypes.WonderType.ANCIENT_LIGHTHOUSE:
				var beam_ang := _anim_time * 0.9 + phase
				var lantern := tc + Vector2(0.0, -34.0)
				var beam_end := lantern + Vector2(cos(beam_ang) * 26.0, sin(beam_ang) * 10.0)
				ov.draw_line(lantern, beam_end, Color(1.0, 0.94, 0.55, 0.32), 4.0, true)
				ov.draw_circle(lantern, 3.5 + wp * 2.0, Color(1.0, 0.95, 0.62, 0.55))
			elif tile.wonder == GameTypes.WonderType.OBSIDIAN_VOLCANO:
				for ei: int in range(2):
					var et := fmod(_anim_time * 0.65 + phase + float(ei) * 0.5, 1.0)
					var ep := tc + Vector2(sin(_anim_time * 2.2 + float(ei) * 3.0) * 5.0, -14.0 - et * 20.0)
					ov.draw_circle(ep, 2.4 * (1.0 - et * 0.5), Color(1.0, 0.48, 0.16, sin(et * PI) * 0.85))
			elif tile.wonder == GameTypes.WonderType.SACRED_OASIS:
				ov.draw_arc(tc + Vector2(0.0, -4.0), 10.0 + wp * 5.0, 0.0, TAU, 18, Color(0.40, 0.98, 0.68, 0.35 * (1.0 - wp)), 1.6, true)

func _draw_tactical_arrow(ov: CanvasItem, from_pos: Vector2, to_pos: Vector2, is_attack: bool) -> void:
	var start_p := from_pos + Vector2(0.0, -6.0)
	var end_p := to_pos + Vector2(0.0, -6.0)
	var span := end_p - start_p
	var dist := span.length()
	if dist < 8.0:
		return
	# Gentle upward quadratic Bezier arc for isometric depth
	var lift := clampf(dist * 0.22, 14.0, 44.0)
	var ctrl := (start_p + end_p) * 0.5 + Vector2(0.0, -lift)
	var steps := clampi(int(dist / 10.0), 10, 24)
	var pts := PackedVector2Array()
	for i: int in range(steps + 1):
		var t := float(i) / float(steps)
		var inv := 1.0 - t
		pts.append(inv * inv * start_p + 2.0 * inv * t * ctrl + t * t * end_p)

	var main_col := Color(1.0, 0.36, 0.28, 0.95) if is_attack else Color(0.32, 0.95, 0.72, 0.95)
	var glow_col := Color(1.0, 0.76, 0.28, 0.45) if is_attack else Color(0.36, 1.0, 0.88, 0.40)
	var shadow_col := Color(0.02, 0.04, 0.08, 0.65)

	# Grounded shadow + outer soft glow + crisp inner arc
	var shadow_pts := PackedVector2Array()
	for p: Vector2 in pts:
		shadow_pts.append(p + Vector2(0.0, 3.0))
	ov.draw_polyline(shadow_pts, shadow_col, 6.0, true)
	ov.draw_polyline(pts, glow_col, 7.0, true)
	ov.draw_polyline(pts, main_col, 3.0, true)

	# Subtle bright chevron dots along the arc
	var dot_count := clampi(int(dist / 28.0), 2, 6)
	for d: int in range(1, dot_count):
		var dt := float(d) / float(dot_count)
		var inv := 1.0 - dt
		var dp := inv * inv * start_p + 2.0 * inv * dt * ctrl + dt * dt * end_p
		ov.draw_circle(dp, 2.6, Color(1.0, 1.0, 1.0, 0.85))

	# Clean directional arrowhead + destination target ring
	var prev_p := pts[pts.size() - 2]
	var dir := (end_p - prev_p).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var tip := end_p + dir * 2.0
	var base := tip - dir * 13.0
	var head := PackedVector2Array([tip, base + perp * 7.0, base - perp * 7.0])
	var head_shadow := PackedVector2Array([tip + Vector2(0.0, 2.5), base + perp * 7.0 + Vector2(0.0, 2.5), base - perp * 7.0 + Vector2(0.0, 2.5)])
	ov.draw_colored_polygon(head_shadow, shadow_col)
	ov.draw_colored_polygon(head, main_col)
	ov.draw_arc(end_p, 8.5, 0.0, TAU, 20, main_col, 2.0, true)
	ov.draw_circle(start_p, 4.0, main_col)

func _get_building_sprite_key(b_type: int) -> String:
	match b_type:
		GameTypes.BuildingType.LUMBER_HUT:
			return "lumber_hut"
		GameTypes.BuildingType.FARM:
			return "farm"
		GameTypes.BuildingType.MINE:
			return "mine"
		GameTypes.BuildingType.PORT:
			return "port"
		GameTypes.BuildingType.SAWMILL:
			return "sawmill"
		GameTypes.BuildingType.WINDMILL:
			return "windmill"
		GameTypes.BuildingType.FORGE:
			return "forge"
		GameTypes.BuildingType.MARKET:
			return "market"
		_:
			return ""

func _get_resource_sprite_key(r_type: int) -> String:
	match r_type:
		GameTypes.ResourceType.FRUIT:
			return "fruit"
		GameTypes.ResourceType.ANIMAL:
			return "animal"
		GameTypes.ResourceType.ORE:
			return "ore"
		GameTypes.ResourceType.FISH:
			return "fish"
		GameTypes.ResourceType.CROPS:
			return "crops"
		GameTypes.ResourceType.WHALE:
			return "whale"
		_:
			return ""


func _bridge_anchor_score(nb: Vector2i) -> int:
	if not state.in_bounds(nb):
		return -1
	var nt: TileModel = state.get_tile(nb)
	var is_land: bool = nt.terrain != GameTypes.Terrain.WATER
	var is_link: bool = nt.building == GameTypes.BuildingType.BRIDGE or nt.has_road or nt.is_city
	if not is_land and not is_link:
		return -1
	return (3 if is_link else 0) + (1 if is_land else 0)


func _score_bridge_axis_pair(pos: Vector2i, d: Vector2i) -> int:
	var sa: int = _bridge_anchor_score(pos - d)
	var sb: int = _bridge_anchor_score(pos + d)
	var total: int = (sa if sa >= 0 else 0) + (sb if sb >= 0 else 0)
	if sa >= 0 and sb >= 0:
		total += 10
	return total


func _pick_bridge_axis(pos: Vector2i) -> Vector2i:
	var best_card := Vector2i(1, 0)
	var best_card_score := _score_bridge_axis_pair(pos, best_card)
	var alt_card := Vector2i(0, 1)
	var alt_card_score := _score_bridge_axis_pair(pos, alt_card)
	if alt_card_score > best_card_score:
		best_card = alt_card
		best_card_score = alt_card_score
	if best_card_score >= 10:
		return best_card
	var best_diag := Vector2i(1, 1)
	var best_diag_score := _score_bridge_axis_pair(pos, best_diag)
	var alt_diag := Vector2i(1, -1)
	var alt_diag_score := _score_bridge_axis_pair(pos, alt_diag)
	if alt_diag_score > best_diag_score:
		best_diag = alt_diag
		best_diag_score = alt_diag_score
	if best_diag_score >= 10:
		return best_diag
	return best_card


func _draw_bridge_span(a: Vector2, b: Vector2) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 1.0:
		return
	var dir := delta / length
	var perp := Vector2(-dir.y, dir.x)
	# Soft shadow cast onto water below
	draw_line(a + Vector2(0.0, 4.0), b + Vector2(0.0, 4.0), Color(0.04, 0.10, 0.18, 0.42), 14.0, true)
	# Stone abutment piers at both shore ends
	var pier_inset := minf(3.5, length * 0.2)
	for pier_pt: Vector2 in [a + dir * pier_inset, b - dir * pier_inset]:
		var pier_pts := PackedVector2Array([
			pier_pt + perp * 7.5 + Vector2(0.0, -2.0),
			pier_pt - perp * 7.5 + Vector2(0.0, -2.0),
			pier_pt - perp * 6.5 + Vector2(0.0, 5.5),
			pier_pt + perp * 6.5 + Vector2(0.0, 5.5),
		])
		draw_colored_polygon(pier_pts, Color(0.46, 0.48, 0.52))
		pier_pts.append(pier_pts[0])
		draw_polyline(pier_pts, Color(0.24, 0.25, 0.28), 1.4, true)
	# Dark timber border rails & warm wooden plank deck
	draw_line(a, b, Color(0.30, 0.19, 0.10), 13.0, true)
	draw_line(a, b, Color(0.62, 0.43, 0.25), 9.5, true)
	# Individual cross-plank seams
	var steps := maxi(2, int(length / 5.5))
	for i: int in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		draw_line(p - perp * 4.5, p + perp * 4.5, Color(0.38, 0.24, 0.13), 1.3, true)
	# Raised side handrail highlights and 3 wooden rail posts per side
	draw_line(a + perp * 5.2, b + perp * 5.2, Color(0.76, 0.56, 0.34), 1.8, true)
	draw_line(a - perp * 5.2, b - perp * 5.2, Color(0.44, 0.29, 0.16), 1.8, true)
	for t: float in [0.2, 0.5, 0.8]:
		var center_p := a.lerp(b, t)
		for side: float in [5.2, -5.2]:
			var post_base := center_p + perp * side
			draw_line(post_base, post_base + Vector2(0.0, -3.5), Color(0.28, 0.17, 0.09), 2.2, true)
			draw_line(post_base + Vector2(0.0, -1.5), post_base + Vector2(0.0, -3.5), Color(0.78, 0.58, 0.36), 1.4, true)
