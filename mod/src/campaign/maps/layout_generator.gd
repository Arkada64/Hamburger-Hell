class_name CampaignLayoutGenerator
extends RefCounted

# Seeded 12-province campaign layout generator.
# It builds map centers, province mask, neighbor links, coast flags, and a
# matching painting from one seed. The province names, owners, income, and
# garrisons still come from Granovia's base province table.
#
# Generated layouts use ids like "seed-123456". The generator caches the
# layout JSON and PNG images in user://campaign_layouts/ so saves and the map
# view reuse the same result. Change a tunable below and the cache key changes.
# Campaigns pin their layout into a "saved-" snapshot so later tunable changes
# do not change the map or art of an existing save.

const ENABLED: = true
const VERSION: = 7
const PREFIX: = "seed-"
const SAVED_PREFIX: = "saved-"

const MAP_WIDTH: = 440
const MAP_HEIGHT: = 328
const PROVINCE_COUNT: = 12
const CACHE_ROOT: = "user://campaign_layouts/"

# Map center conversion, matching Granovia.CENTER_ORIGIN and CENTER_SCALE.
const CENTER_ORIGIN: = Vector2(20, 4)
const CENTER_SCALE: = 1.25

# Sea shape. Sea is always along the bottom edge. One or both sides and the
# top may also be sea, with optional bays.
const BOTTOM_DEPTH: Array[float] = [30.0, 78.0]
const SIDE_DEPTH: Array[float] = [22.0, 68.0]
const TOP_DEPTH: Array[float] = [18.0, 52.0]
const SIDE_SEA_CHANCE: = 0.75
const BOTH_SIDES_CHANCE: = 0.22
const TOP_SEA_CHANCE: = 0.22
const BOTTOM_WITH_TOP_DEPTH: Array[float] = [24.0, 58.0]
const SIDE_DEPTH_BOTH: Array[float] = [18.0, 52.0]
const BAY_COUNT: Array[int] = [1, 2]
const BAY_DEPTH: Array[float] = [10.0, 26.0]
const BAY_WIDTH: Array[float] = [20.0, 46.0]
const COAST_WAVE: = 12.0
const COAST_NOISE: = 8.0
const COAST_NOISE_FREQUENCY: = 0.014
const MIN_BOTTOM_DEPTH: = 8.0
const MAX_BOTTOM_DEPTH: = 112.0
const MIN_SIDE_DEPTH: = 8.0
const MAX_SIDE_DEPTH: = 88.0
const MIN_TOP_DEPTH: = 6.0
const MAX_TOP_DEPTH: = 64.0

# Province centers and borders.
const CENTER_EDGE_MARGIN: = 18.0
const CENTER_WATER_MARGIN: = 16
const CENTER_CANDIDATES: = 64
const BORDER_WARP: = 7.0
const BORDER_WARP_MIN: = 3.0
const BORDER_WARP_FREQUENCY: = 0.028
const GENERATION_ATTEMPTS: = 12

# Painting.
const SHORE_SAND_WIDTH: = 10.0
const FIELD_STRIDE: = 4
const FIELD_ROW: = 8
const TERRAIN_FREQUENCY: Array[float] = [0.016, 0.03]
const DETAIL_FREQUENCY: Array[float] = [0.08, 0.14]
const SEA_BASE: Array[float] = [0.12, 0.27, 0.45]
const SAND_COLOR: Array[float] = [0.69, 0.64, 0.48]
const ROCK_COLOR: Array[float] = [0.52, 0.48, 0.42]
const FOREST_COLOR: Array[float] = [0.22, 0.34, 0.21]
const REGION_TINTS: Array[Color] = [
	Color(0.62, 0.58, 0.43),
	Color(0.48, 0.58, 0.36),
	Color(0.42, 0.55, 0.32),
	Color(0.36, 0.46, 0.29),
	Color(0.50, 0.45, 0.38),
]
const PROVINCE_REGION: Array[int] = [0, 0, 1, 1, 2, 2, 3, 3, 3, 4, 4, 4]

static var _cache: Dictionary[String, Dictionary] = {}


static func layout_id_for(seed: int) -> StringName:
	return StringName(PREFIX + str(maxi(seed, 0)))


static func is_generated(layout_id: StringName) -> bool:
	return seed_of(layout_id) >= 0 or is_saved(layout_id)


static func is_saved(layout_id: StringName) -> bool:
	var text: = String(layout_id)
	if not text.begins_with(SAVED_PREFIX):
		return false
	var rest: = text.substr(SAVED_PREFIX.length())
	return not rest.is_empty() and not rest.contains("/")\
		and not rest.contains("\\") and not rest.contains("..")


static func seed_of(layout_id: StringName) -> int:
	var text: = String(layout_id)
	if not text.begins_with(PREFIX):
		return -1
	var digits: = text.substr(PREFIX.length())
	if digits.is_empty() or not digits.is_valid_int():
		return -1
	var value: = digits.to_int()
	return value if value >= 0 else -1


static func ensure(layout_id: StringName) -> Dictionary:
	if is_saved(layout_id):
		var saved_key: = "saved|" + String(layout_id)
		if _cache.has(saved_key):
			return _cache[saved_key]
		var saved_dir: = _saved_dir(layout_id)
		if not _complete(saved_dir):
			return {}
		var saved: = _load(layout_id, saved_dir + "layout.json", saved_dir + "mask.png",
			saved_dir + "painting.png")
		if not saved.is_empty():
			_cache[saved_key] = saved
		return saved
	var seed: = seed_of(layout_id)
	if seed < 0:
		return {}
	var key: = _cache_key(layout_id)
	if _cache.has(key):
		return _cache[key]
	var dir: = _cache_dir(layout_id)
	if not _complete(dir):
		dir = _find_cached_dir(layout_id)
	if not dir.is_empty():
		var loaded: = _load(layout_id, dir + "layout.json", dir + "mask.png", dir + "painting.png")
		if not loaded.is_empty():
			_cache[key] = loaded
			return loaded
	dir = _cache_dir(layout_id)
	var layout: = _generate(seed, layout_id)
	if layout.is_empty():
		push_error("Campaign layout generator failed for seed %d" % seed)
		return {}
	_write(dir, layout)
	_cache[key] = layout
	return layout


# Copy a generated layout and its art into a stable snapshot. Saved campaigns
# use the returned id so generator tunable changes cannot alter them.
static func pin(layout_id: StringName) -> StringName:
	if is_saved(layout_id):
		return layout_id if not ensure(layout_id).is_empty() else &""
	if seed_of(layout_id) < 0:
		return &""
	var layout: = ensure(layout_id)
	if layout.is_empty():
		return &""
	var source: = _cache_dir(layout_id)
	if not _complete(source):
		source = _find_cached_dir(layout_id)
	var tag: = source.get_base_dir().get_file() if not source.is_empty() else _settings_key()
	if tag.begins_with(String(layout_id) + "_"):
		tag = tag.substr(String(layout_id).length() + 1)
	var saved_id: = StringName(SAVED_PREFIX + str(seed_of(layout_id)) + "_" + tag)
	var dir: = _saved_dir(saved_id)
	if not _complete(dir):
		var copy: = layout.duplicate()
		copy["id"] = saved_id
		_write(dir, copy)
		if not _complete(dir):
			push_error("Could not save campaign layout snapshot %s" % saved_id)
			return &""
	return saved_id


static func apply(map: WorldMap, layout_id: StringName) -> bool:
	var layout: = ensure(layout_id)
	if layout.is_empty():
		return false
	var centers: Array = layout["centers"]
	var neighbors: Array = layout["neighbors"]
	var coastal: Array = layout["coastal"]
	if centers.size() != map.provinces.size() or neighbors.size() != map.provinces.size():
		push_error("Generated layout has the wrong province count: %s" % layout_id)
		return false
	for id in map.provinces.size():
		var point: Vector2 = centers[id]
		var province: = map.provinces[id]
		province.center = (point - CENTER_ORIGIN) / CENTER_SCALE
		province.neighbors.assign(neighbors[id])
		province.coast = id in coastal
	var problems: = map.validate()
	if not problems.is_empty():
		push_error("Invalid generated campaign layout %s: %s" % [layout_id, "; ".join(problems)])
		return false
	return true


static func _cache_key(layout_id: StringName) -> String:
	return "%s|%s" % [layout_id, _settings_key()]


static func _cache_dir(layout_id: StringName) -> String:
	return "%s%s_%s/" % [CACHE_ROOT, String(layout_id), _settings_key()]


static func _saved_dir(layout_id: StringName) -> String:
	return "%s%s/" % [CACHE_ROOT, String(layout_id)]


static func _complete(dir: String) -> bool:
	return not dir.is_empty() and FileAccess.file_exists(dir + "layout.json")\
		and FileAccess.file_exists(dir + "mask.png")\
		and FileAccess.file_exists(dir + "painting.png")


static func _find_cached_dir(layout_id: StringName) -> String:
	var root: = DirAccess.open(CACHE_ROOT)
	if root == null:
		return ""
	var prefix: = String(layout_id) + "_"
	var best: = ""
	var best_time: = -1
	for name in root.get_directories():
		if not name.begins_with(prefix):
			continue
		var dir: = CACHE_ROOT + name + "/"
		if not _complete(dir):
			continue
		var time: = FileAccess.get_modified_time(dir + "layout.json")
		if time > best_time:
			best_time = time
			best = dir
	return best


static func _settings_key() -> String:
	var values: Array[String] = [
		str(VERSION), str(MAP_WIDTH), str(MAP_HEIGHT), str(PROVINCE_COUNT),
		str(CENTER_ORIGIN), str(CENTER_SCALE),
		str(BOTTOM_DEPTH), str(SIDE_DEPTH), str(TOP_DEPTH), str(SIDE_SEA_CHANCE),
		str(BOTH_SIDES_CHANCE), str(TOP_SEA_CHANCE), str(BOTTOM_WITH_TOP_DEPTH),
		str(SIDE_DEPTH_BOTH), str(BAY_COUNT), str(BAY_DEPTH), str(BAY_WIDTH),
		str(COAST_WAVE), str(COAST_NOISE), str(COAST_NOISE_FREQUENCY),
		str(MIN_BOTTOM_DEPTH), str(MAX_BOTTOM_DEPTH), str(MIN_SIDE_DEPTH), str(MAX_SIDE_DEPTH),
		str(MIN_TOP_DEPTH), str(MAX_TOP_DEPTH),
		str(CENTER_EDGE_MARGIN), str(CENTER_WATER_MARGIN), str(CENTER_CANDIDATES),
		str(BORDER_WARP), str(BORDER_WARP_MIN), str(BORDER_WARP_FREQUENCY), str(GENERATION_ATTEMPTS),
		str(SHORE_SAND_WIDTH), str(FIELD_STRIDE), str(FIELD_ROW),
		str(TERRAIN_FREQUENCY), str(DETAIL_FREQUENCY),
		str(SEA_BASE), str(SAND_COLOR), str(ROCK_COLOR), str(FOREST_COLOR),
		str(REGION_TINTS), str(PROVINCE_REGION),
	]
	return "v%d-%d" % [VERSION, "|".join(values).hash()]


static func _generate(seed: int, layout_id: StringName) -> Dictionary:
	for attempt in GENERATION_ATTEMPTS:
		var attempt_seed: = seed + attempt * 7919
		var result: = _attempt(attempt_seed)
		if not result.is_empty():
			result["id"] = layout_id
			return result
	return {}


static func _attempt(seed: int) -> Dictionary:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed & 0x7fffffff
	var width: = MAP_WIDTH
	var height: = MAP_HEIGHT
	var size: = width * height
	var noise: = FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = COAST_NOISE_FREQUENCY
	noise.fractal_octaves = 2

	var top_sea: = rng.randf() < TOP_SEA_CHANCE
	var bottom_range: = BOTTOM_WITH_TOP_DEPTH if top_sea else BOTTOM_DEPTH
	var bottom_base: = rng.randf_range(bottom_range[0], bottom_range[1])
	var bottom_a: = rng.randf_range(5.0, COAST_WAVE)
	var bottom_b: = rng.randf_range(2.0, COAST_WAVE * 0.55)
	var bottom_fa: = rng.randf_range(0.012, 0.026)
	var bottom_fb: = rng.randf_range(0.035, 0.065)
	var bottom_pa: = rng.randf_range(0.0, TAU)
	var bottom_pb: = rng.randf_range(0.0, TAU)
	var bottom_depth: = PackedFloat32Array()
	bottom_depth.resize(width)
	for x in width:
		var wave: = sin(x * bottom_fa + bottom_pa) * bottom_a + sin(x * bottom_fb + bottom_pb) * bottom_b
		bottom_depth[x] = clampf(bottom_base + wave + noise.get_noise_2d(x, 0.0) * COAST_NOISE,
			MIN_BOTTOM_DEPTH, MAX_BOTTOM_DEPTH)

	var left_sea: = false
	var right_sea: = false
	if rng.randf() < SIDE_SEA_CHANCE:
		if rng.randf() < 0.5:
			left_sea = true
		else:
			right_sea = true
		if rng.randf() < BOTH_SIDES_CHANCE:
			left_sea = true
			right_sea = true
	var side_range: = SIDE_DEPTH_BOTH if left_sea and right_sea else SIDE_DEPTH
	var left_depth: = PackedFloat32Array()
	var right_depth: = PackedFloat32Array()
	left_depth.resize(height)
	right_depth.resize(height)
	for which in 2:
		if (which == 0 and not left_sea) or (which == 1 and not right_sea):
			continue
		var side_base: = rng.randf_range(side_range[0], side_range[1])
		var side_a: = rng.randf_range(4.0, COAST_WAVE * 0.8)
		var side_b: = rng.randf_range(2.0, COAST_WAVE * 0.45)
		var side_fa: = rng.randf_range(0.016, 0.034)
		var side_fb: = rng.randf_range(0.045, 0.08)
		var side_pa: = rng.randf_range(0.0, TAU)
		var side_pb: = rng.randf_range(0.0, TAU)
		for y in height:
			var wave: = sin(y * side_fa + side_pa) * side_a + sin(y * side_fb + side_pb) * side_b
			var depth: = clampf(side_base + wave + noise.get_noise_2d(float(which * width), float(y)) * COAST_NOISE,
				MIN_SIDE_DEPTH, MAX_SIDE_DEPTH)
			if which == 0:
				left_depth[y] = depth
			else:
				right_depth[y] = depth

	var top_depth: = PackedFloat32Array()
	top_depth.resize(width)
	if top_sea:
		var top_base: = rng.randf_range(TOP_DEPTH[0], TOP_DEPTH[1])
		var top_a: = rng.randf_range(3.0, COAST_WAVE * 0.6)
		var top_b: = rng.randf_range(1.5, COAST_WAVE * 0.3)
		var top_fa: = rng.randf_range(0.014, 0.03)
		var top_fb: = rng.randf_range(0.04, 0.072)
		var top_pa: = rng.randf_range(0.0, TAU)
		var top_pb: = rng.randf_range(0.0, TAU)
		for x in width:
			var wave: = sin(x * top_fa + top_pa) * top_a + sin(x * top_fb + top_pb) * top_b
			top_depth[x] = clampf(top_base + wave + noise.get_noise_2d(float(x), float(height)) * COAST_NOISE,
				MIN_TOP_DEPTH, MAX_TOP_DEPTH)

	for i in rng.randi_range(BAY_COUNT[0], BAY_COUNT[1]):
		var edges: Array[int] = [0]
		if left_sea:
			edges.append(1)
		if right_sea:
			edges.append(2)
		if top_sea:
			edges.append(3)
		var edge: int = edges[rng.randi_range(0, edges.size() - 1)]
		var bay_depth: = rng.randf_range(BAY_DEPTH[0], BAY_DEPTH[1])
		var bay_width: = rng.randf_range(BAY_WIDTH[0], BAY_WIDTH[1])
		if edge == 0 or edge == 3:
			var center: = rng.randf_range(0.0, float(width - 1))
			for x in width:
				var offset: = (x - center) / bay_width
				var cut: = bay_depth * exp(-offset * offset)
				if edge == 0:
					bottom_depth[x] = minf(MAX_BOTTOM_DEPTH, bottom_depth[x] + cut)
				else:
					top_depth[x] = minf(MAX_TOP_DEPTH, top_depth[x] + cut)
		else:
			var center: = rng.randf_range(0.0, float(height - 1))
			for y in height:
				var offset: = (y - center) / bay_width
				var cut: = bay_depth * exp(-offset * offset)
				if edge == 1:
					left_depth[y] = minf(MAX_SIDE_DEPTH, left_depth[y] + cut)
				else:
					right_depth[y] = minf(MAX_SIDE_DEPTH, right_depth[y] + cut)

	var mask_bytes: = PackedByteArray()
	mask_bytes.resize(size)
	mask_bytes.fill(255)
	var water_dist: = PackedInt32Array()
	water_dist.resize(size)
	water_dist.fill(-1)
	var queue: = PackedInt32Array()
	for y in height:
		for x in width:
			var water: = false
			if y >= height - int(round(bottom_depth[x])):
				water = true
			elif top_sea and y < int(round(top_depth[x])):
				water = true
			elif left_sea and x < int(round(left_depth[y])):
				water = true
			elif right_sea and x >= width - int(round(right_depth[y])):
				water = true
			var index: = y * width + x
			if water:
				water_dist[index] = 0
				queue.append(index)
	var head: = 0
	while head < queue.size():
		var index: = queue[head]
		head += 1
		var px: = index % width
		var py: = index / width
		var next_dist: = water_dist[index] + 1
		for offset: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx: = px + offset.x
			var ny: = py + offset.y
			if nx < 0 or nx >= width or ny < 0 or ny >= height:
				continue
			var next: = ny * width + nx
			if water_dist[next] < 0:
				water_dist[next] = next_dist
				queue.append(next)

	var eligible: = PackedInt32Array()
	for y in range(int(CENTER_EDGE_MARGIN), height - int(CENTER_EDGE_MARGIN)):
		for x in range(int(CENTER_EDGE_MARGIN), width - int(CENTER_EDGE_MARGIN)):
			var index: = y * width + x
			if water_dist[index] >= CENTER_WATER_MARGIN:
				eligible.append(index)
	if eligible.size() < PROVINCE_COUNT * 2:
		return {}
	var centers: = _pick_centers(rng, eligible)
	if centers.size() != PROVINCE_COUNT:
		return {}
	centers.sort_custom(_south_to_north)

	var warp_scale: = rng.randf_range(BORDER_WARP_MIN, BORDER_WARP)
	var warp := _warp_params(rng)
	for y in height:
		for x in width:
			var index: = y * width + x
			if water_dist[index] == 0:
				continue
			var wx: = x + sin(y * BORDER_WARP_FREQUENCY + warp[0]) * warp_scale \
				+ sin((x + y) * BORDER_WARP_FREQUENCY * 0.7 + warp[1]) * warp_scale * 0.4
			var wy: = y + sin(x * BORDER_WARP_FREQUENCY + warp[2]) * warp_scale \
				+ sin((x - y) * BORDER_WARP_FREQUENCY * 0.7 + warp[3]) * warp_scale * 0.4
			var nearest: = 0
			var best: = INF
			for id in centers.size():
				var center: Vector2 = centers[id]
				var distance: = Vector2(wx, wy).distance_squared_to(center)
				if distance < best:
					best = distance
					nearest = id
			mask_bytes[index] = nearest

	var present: Array[bool] = []
	var coastal_flags: Array[bool] = []
	present.resize(PROVINCE_COUNT)
	coastal_flags.resize(PROVINCE_COUNT)
	present.fill(false)
	coastal_flags.fill(false)
	var contacts: Dictionary[int, int] = {}
	for y in height:
		for x in width:
			var index: = y * width + x
			var a: = mask_bytes[index]
			if a >= PROVINCE_COUNT:
				continue
			present[a] = true
			var touching_water: = false
			if x + 1 < width:
				var b: = mask_bytes[index + 1]
				if b >= PROVINCE_COUNT:
					touching_water = true
				elif b != a:
					_add_contact(contacts, a, b)
			if x > 0 and mask_bytes[index - 1] >= PROVINCE_COUNT:
				touching_water = true
			if y + 1 < height:
				var b: = mask_bytes[index + width]
				if b >= PROVINCE_COUNT:
					touching_water = true
				elif b != a:
					_add_contact(contacts, a, b)
			if y > 0 and mask_bytes[index - width] >= PROVINCE_COUNT:
				touching_water = true
			if touching_water:
				coastal_flags[a] = true
	if not _valid_graph(present, coastal_flags, contacts):
		return {}
	var neighbors: Array = []
	for id in PROVINCE_COUNT:
		neighbors.append([])
	for key: int in contacts:
		var a: = key / PROVINCE_COUNT
		var b: = key % PROVINCE_COUNT
		neighbors[a].append(b)
		neighbors[b].append(a)
	var coastal: Array[int] = []
	for id in PROVINCE_COUNT:
		neighbors[id].sort()
		if coastal_flags[id]:
			coastal.append(id)
	var mask_image: = Image.create_from_data(width, height, false, Image.FORMAT_L8, mask_bytes)
	var painting: = _paint(rng, mask_bytes, water_dist)
	return {
		"centers": centers, "neighbors": neighbors, "coastal": coastal,
		"mask": mask_image, "painting": painting,
	}


static func _pick_centers(rng: RandomNumberGenerator, eligible: PackedInt32Array) -> Array[Vector2]:
	var width: = MAP_WIDTH
	var centers: Array[Vector2] = []
	for i in PROVINCE_COUNT:
		var best_point: = Vector2.ZERO
		var best_index: = -1
		var best_score: = -1.0
		for sample in CENTER_CANDIDATES:
			var candidate_index: = eligible[rng.randi_range(0, eligible.size() - 1)]
			var point: = Vector2(candidate_index % width, candidate_index / width)
			if centers.has(point):
				continue
			var nearest: = INF
			if centers.is_empty():
				nearest = rng.randf_range(0.5, 1.0)
			else:
				for other in centers:
					nearest = minf(nearest, point.distance_squared_to(other))
			if nearest > best_score:
				best_score = nearest
				best_index = candidate_index
				best_point = point
		if best_index < 0:
			return []
		centers.append(best_point)
	return centers


static func _south_to_north(a: Vector2, b: Vector2) -> bool:
	if absf(a.y - b.y) > 0.01:
		return a.y > b.y
	return a.x > b.x


static func _warp_params(rng: RandomNumberGenerator) -> Array[float]:
	var out: Array[float] = []
	for i in 4:
		out.append(rng.randf_range(0.0, TAU))
	return out


static func _add_contact(contacts: Dictionary[int, int], a: int, b: int) -> void:
	if a > b:
		var swap: = a
		a = b
		b = swap
	var key: = a * PROVINCE_COUNT + b
	contacts[key] = contacts.get(key, 0) + 1


static func _valid_graph(present: Array[bool], coastal: Array[bool],
		contacts: Dictionary[int, int]) -> bool:
	var neighbors: Array = []
	for id in PROVINCE_COUNT:
		neighbors.append([])
		if not present[id]:
			return false
	for key: int in contacts:
		var a: = key / PROVINCE_COUNT
		var b: = key % PROVINCE_COUNT
		neighbors[a].append(b)
		neighbors[b].append(a)
	for id in PROVINCE_COUNT:
		if neighbors[id].is_empty():
			return false
	var has_coast: = false
	for id in PROVINCE_COUNT:
		has_coast = has_coast or coastal[id]
	if not has_coast:
		return false
	var seen: Array[bool] = []
	seen.resize(PROVINCE_COUNT)
	seen.fill(false)
	var stack: Array[int] = [0]
	seen[0] = true
	while not stack.is_empty():
		var here: int = stack.pop_back()
		for other: int in neighbors[here]:
			if not seen[other]:
				seen[other] = true
				stack.append(other)
	for id in PROVINCE_COUNT:
		if not seen[id]:
			return false
	return true


static func _paint(rng: RandomNumberGenerator, mask_bytes: PackedByteArray,
		water_dist: PackedInt32Array) -> Image:
	var width: = MAP_WIDTH
	var height: = MAP_HEIGHT
	var bytes: = PackedByteArray()
	bytes.resize(width * height * 3)
	var terrain_noise: = FastNoiseLite.new()
	terrain_noise.seed = rng.randi() & 0x7fffffff
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	terrain_noise.frequency = rng.randf_range(TERRAIN_FREQUENCY[0], TERRAIN_FREQUENCY[1])
	terrain_noise.fractal_octaves = 3
	var detail_noise: = FastNoiseLite.new()
	detail_noise.seed = rng.randi() & 0x7fffffff
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = rng.randf_range(DETAIL_FREQUENCY[0], DETAIL_FREQUENCY[1])
	detail_noise.fractal_octaves = 2
	var sea_phase: = rng.randf_range(0.0, TAU)
	for y in height:
		for x in width:
			var index: = y * width + x
			var id: = mask_bytes[index]
			var r: = 0.0
			var g: = 0.0
			var b: = 0.0
			if id >= PROVINCE_COUNT:
				var wave: = sin(x * 0.09 + y * 0.06 + sea_phase) * 0.025 \
					+ detail_noise.get_noise_2d(float(x), float(y)) * 0.03
				r = SEA_BASE[0] + wave
				g = SEA_BASE[1] + wave
				b = SEA_BASE[2] + wave
			else:
				var region: = PROVINCE_REGION[id]
				var tint: Color = REGION_TINTS[region]
				var elevation: = terrain_noise.get_noise_2d(float(x), float(y))
				var detail: = detail_noise.get_noise_2d(float(x), float(y))
				r = tint.r + detail * 0.045
				g = tint.g + detail * 0.045
				b = tint.b + detail * 0.045
				if elevation < -0.1:
					var forest: = clampf((-elevation - 0.1) * 1.2, 0.0, 0.55)
					r = lerpf(r, FOREST_COLOR[0], forest)
					g = lerpf(g, FOREST_COLOR[1], forest)
					b = lerpf(b, FOREST_COLOR[2], forest)
				elif elevation > 0.28:
					var rock: = clampf((elevation - 0.28) * 1.8, 0.0, 0.7)
					r = lerpf(r, ROCK_COLOR[0], rock)
					g = lerpf(g, ROCK_COLOR[1], rock)
					b = lerpf(b, ROCK_COLOR[2], rock)
				var depth: = water_dist[index]
				var sand_mix: = clampf(1.0 - float(depth - 1) / SHORE_SAND_WIDTH, 0.0, 1.0)
				r = lerpf(r, SAND_COLOR[0], sand_mix)
				g = lerpf(g, SAND_COLOR[1], sand_mix)
				b = lerpf(b, SAND_COLOR[2], sand_mix)
				if (region == 1 or region == 2) and depth > 8 and detail > -0.2 \
				and ((x / FIELD_STRIDE) + (y / FIELD_ROW) + id) % 2 == 0:
					r *= 0.94
					g *= 0.94
					b *= 0.94
			var offset: = index * 3
			bytes[offset] = clampi(int(round(clampf(r, 0.0, 1.0) * 255.0)), 0, 255)
			bytes[offset + 1] = clampi(int(round(clampf(g, 0.0, 1.0) * 255.0)), 0, 255)
			bytes[offset + 2] = clampi(int(round(clampf(b, 0.0, 1.0) * 255.0)), 0, 255)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes)


static func _write(dir: String, layout: Dictionary) -> void:
	var absolute_dir: = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	var centers: Array = []
	for point: Vector2 in layout["centers"]:
		centers.append([int(point.x), int(point.y)])
	var save_data: = {
		"id": String(layout.get("id", &"")),
		"centers": centers,
		"neighbors": layout["neighbors"],
		"coastal": layout["coastal"],
	}
	var file: = FileAccess.open(dir + "layout.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(save_data))
		file.close()
	var mask: Image = layout["mask"]
	var painting: Image = layout["painting"]
	if mask.save_png(dir + "mask.png") != OK:
		push_error("Could not save generated campaign mask to %smask.png" % dir)
	if painting.save_png(dir + "painting.png") != OK:
		push_error("Could not save generated campaign painting to %spainting.png" % dir)


static func _load(layout_id: StringName, layout_path: String, mask_path: String,
		painting_path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	if not data is Dictionary or not data.get("centers") is Array \
	or not data.get("neighbors") is Array or not data.get("coastal") is Array:
		return {}
	var raw_centers: Array = data["centers"]
	var raw_neighbors: Array = data["neighbors"]
	if raw_centers.size() != PROVINCE_COUNT or raw_neighbors.size() != PROVINCE_COUNT:
		return {}
	var centers: Array[Vector2] = []
	for point: Variant in raw_centers:
		if not point is Array or point.size() < 2:
			return {}
		centers.append(Vector2(float(point[0]), float(point[1])))
	var neighbors: Array = []
	for entry: Variant in raw_neighbors:
		if not entry is Array:
			return {}
		var links: Array[int] = []
		for value: Variant in entry:
			links.append(int(value))
		neighbors.append(links)
	var coastal: Array[int] = []
	for value: Variant in data["coastal"]:
		coastal.append(int(value))
	var mask_image: = Image.new()
	if mask_image.load(ProjectSettings.globalize_path(mask_path)) != OK:
		return {}
	mask_image.convert(Image.FORMAT_L8)
	var painting: = Image.new()
	if painting.load(ProjectSettings.globalize_path(painting_path)) != OK:
		return {}
	painting.convert(Image.FORMAT_RGB8)
	return {
		"id": layout_id, "centers": centers, "neighbors": neighbors, "coastal": coastal,
		"mask": mask_image, "painting": painting,
	}
