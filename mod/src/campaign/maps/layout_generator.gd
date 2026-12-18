class_name CampaignLayoutGenerator
extends RefCounted

# Seeded campaign layout generator. It builds province centers, a province
# mask with sea, inlets, lakes, and coast, neighbor links, coast flags, and a
# matching painted map from one seed and one province count.
# The first twelve province ids stay Granovia's base places. Larger maps add
# locations from LocationCatalog. Generated campaigns pin a "saved-" snapshot
# so later tunable changes do not change existing saves.

const ENABLED: = true
const VERSION: = 8
const PREFIX: = "seed-"
const SAVED_PREFIX: = "saved-"

const BASE_WIDTH: = 440
const BASE_HEIGHT: = 328
const BASE_PROVINCES: = 12
const MAX_PROVINCES: = 36
const CACHE_ROOT: = "user://campaign_layouts/"

# Map center conversion, matching Granovia.CENTER_ORIGIN and CENTER_SCALE.
const CENTER_ORIGIN: = Vector2(20, 4)
const CENTER_SCALE: = 1.25

# Sea shape. Sea is always along the bottom edge. One or both sides and the
# top may also be sea, with big inlets, headlands, bays, and inland lakes.
const BOTTOM_DEPTH: Array[float] = [30.0, 78.0]
const SIDE_DEPTH: Array[float] = [22.0, 68.0]
const TOP_DEPTH: Array[float] = [18.0, 52.0]
const SIDE_SEA_CHANCE: = 0.75
const BOTH_SIDES_CHANCE: = 0.22
const TOP_SEA_CHANCE: = 0.30
const BOTTOM_WITH_TOP_DEPTH: Array[float] = [24.0, 58.0]
const SIDE_DEPTH_BOTH: Array[float] = [18.0, 52.0]
const INLET_COUNT: Array[int] = [1, 2]
const INLET_DEPTH: Array[float] = [28.0, 86.0]
const INLET_WIDTH: Array[float] = [0.10, 0.24]
const BAY_COUNT: Array[int] = [1, 3]
const BAY_DEPTH: Array[float] = [8.0, 26.0]
const BAY_WIDTH: Array[float] = [16.0, 46.0]
const PENINSULA_CHANCE: = 0.55
const PENINSULA_WIDTH: Array[float] = [0.08, 0.22]
const LAKE_COUNT: Array[int] = [0, 3]
const LAKE_RADIUS: Array[float] = [14.0, 42.0]
const CHANNEL_CHANCE: = 0.45
const CHANNEL_WIDTH: Array[float] = [2.0, 4.0]
const COAST_WAVE: = 12.0
const COAST_NOISE: = 9.0
const COAST_NOISE_FREQUENCY: = 0.014
const MIN_BOTTOM_DEPTH: = 8.0
const MIN_SIDE_DEPTH: = 8.0
const MIN_TOP_DEPTH: = 6.0

# Province centers and borders.
const CENTER_EDGE_MARGIN: = 18.0
const CENTER_WATER_MARGIN: = 14
const CENTER_CANDIDATES: = 72
const BORDER_WARP: = 7.0
const BORDER_WARP_MIN: = 3.0
const BORDER_WARP_FREQUENCY: = 0.028
const GENERATION_ATTEMPTS: = 16

# Painting.
const SHORE_SAND_WIDTH: = 10.0
const FIELD_STRIDE: = 4
const FIELD_ROW: = 8
const TERRAIN_FREQUENCY: Array[float] = [0.016, 0.03]
const DETAIL_FREQUENCY: Array[float] = [0.08, 0.14]
const RIDGE_FREQUENCY: = 0.021
const SEA_BASE: Array[float] = [0.12, 0.27, 0.45]
const SAND_COLOR: Array[float] = [0.69, 0.64, 0.48]
const ROCK_COLOR: Array[float] = [0.52, 0.48, 0.42]
const FOREST_COLOR: Array[float] = [0.22, 0.34, 0.21]
const ROAD_COLOR: Array[float] = [0.60, 0.51, 0.35]
const RIVER_COLOR: Array[float] = [0.16, 0.34, 0.52]
const REGION_TINTS: Array[Color] = [
	Color(0.62, 0.58, 0.43),
	Color(0.48, 0.58, 0.36),
	Color(0.42, 0.55, 0.32),
	Color(0.36, 0.46, 0.29),
	Color(0.50, 0.45, 0.38),
]
const PROVINCE_REGION: Array[int] = [0, 0, 1, 1, 2, 2, 3, 3, 3, 4, 4, 4]

static var _cache: Dictionary[String, Dictionary] = {}


static func layout_id_for(seed: int, province_count: = BASE_PROVINCES) -> StringName:
	var base: = PREFIX + str(maxi(seed, 0))
	var count: = clampi(province_count, BASE_PROVINCES, MAX_PROVINCES)
	if count == BASE_PROVINCES:
		return StringName(base)
	return StringName("%s-%d" % [base, count])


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
	var rest: = text.substr(PREFIX.length())
	var dash: = rest.find("-")
	var digits: = rest if dash < 0 else rest.substr(0, dash)
	if digits.is_empty() or not digits.is_valid_int():
		return -1
	var value: = digits.to_int()
	return value if value >= 0 else -1


static func count_of(layout_id: StringName) -> int:
	var text: = String(layout_id)
	if not text.begins_with(PREFIX):
		return BASE_PROVINCES
	var rest: = text.substr(PREFIX.length())
	var dash: = rest.find("-")
	if dash < 0 or dash + 1 >= rest.length():
		return BASE_PROVINCES
	var digits: = rest.substr(dash + 1)
	if not digits.is_valid_int():
		return BASE_PROVINCES
	return clampi(digits.to_int(), BASE_PROVINCES, MAX_PROVINCES)


static func map_size(province_count: int) -> Vector2i:
	var scale: = sqrt(float(clampi(province_count, BASE_PROVINCES, MAX_PROVINCES)) / float(BASE_PROVINCES))
	return Vector2i(roundi(BASE_WIDTH * scale), roundi(BASE_HEIGHT * scale))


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
	if _complete(dir):
		var cached: = _load(layout_id, dir + "layout.json", dir + "mask.png", dir + "painting.png")
		if not cached.is_empty():
			_cache[key] = cached
			return cached
	var count: = count_of(layout_id)
	var layout: = _generate(seed, layout_id, count)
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
	var source: = _cache_dir(layout_id)
	if layout.is_empty():
		source = _find_cached_dir(layout_id)
		if source.is_empty():
			return &""
		layout = _load(layout_id, source + "layout.json", source + "mask.png",
			source + "painting.png")
		if layout.is_empty():
			return &""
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
	for name: String in root.get_directories():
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
		str(VERSION), str(BASE_WIDTH), str(BASE_HEIGHT), str(BASE_PROVINCES), str(MAX_PROVINCES),
		str(CENTER_ORIGIN), str(CENTER_SCALE),
		str(BOTTOM_DEPTH), str(SIDE_DEPTH), str(TOP_DEPTH), str(SIDE_SEA_CHANCE),
		str(BOTH_SIDES_CHANCE), str(TOP_SEA_CHANCE), str(BOTTOM_WITH_TOP_DEPTH),
		str(SIDE_DEPTH_BOTH), str(INLET_COUNT), str(INLET_DEPTH), str(INLET_WIDTH),
		str(BAY_COUNT), str(BAY_DEPTH), str(BAY_WIDTH), str(PENINSULA_CHANCE),
		str(PENINSULA_WIDTH), str(LAKE_COUNT), str(LAKE_RADIUS), str(CHANNEL_CHANCE),
		str(CHANNEL_WIDTH), str(COAST_WAVE), str(COAST_NOISE), str(COAST_NOISE_FREQUENCY),
		str(MIN_BOTTOM_DEPTH), str(MIN_SIDE_DEPTH), str(MIN_TOP_DEPTH),
		str(CENTER_EDGE_MARGIN), str(CENTER_WATER_MARGIN), str(CENTER_CANDIDATES),
		str(BORDER_WARP), str(BORDER_WARP_MIN), str(BORDER_WARP_FREQUENCY), str(GENERATION_ATTEMPTS),
		str(SHORE_SAND_WIDTH), str(FIELD_STRIDE), str(FIELD_ROW),
		str(TERRAIN_FREQUENCY), str(DETAIL_FREQUENCY), str(RIDGE_FREQUENCY),
		str(SEA_BASE), str(SAND_COLOR), str(ROCK_COLOR), str(FOREST_COLOR),
		str(ROAD_COLOR), str(RIVER_COLOR), str(REGION_TINTS), str(PROVINCE_REGION),
	]
	return "v%d-%d" % [VERSION, "|".join(values).hash()]


static func _generate(seed: int, layout_id: StringName, count: int) -> Dictionary:
	var size: = map_size(count)
	for attempt in GENERATION_ATTEMPTS:
		var attempt_seed: = seed + attempt * 7919
		var result: = _attempt(attempt_seed, size.x, size.y, count)
		if not result.is_empty():
			result["id"] = layout_id
			return result
	return {}


static func _attempt(seed: int, width: int, height: int, count: int) -> Dictionary:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed & 0x7fffffff
	var size: = width * height
	var coast_noise: = FastNoiseLite.new()
	coast_noise.seed = rng.randi() & 0x7fffffff
	coast_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	coast_noise.frequency = COAST_NOISE_FREQUENCY * (BASE_WIDTH / float(width))
	coast_noise.fractal_octaves = 2

	var top_sea: = rng.randf() < TOP_SEA_CHANCE
	var bottom_range: = BOTTOM_WITH_TOP_DEPTH if top_sea else BOTTOM_DEPTH
	var bottom_base: = rng.randf_range(bottom_range[0], bottom_range[1])
	var bottom_depth: = PackedFloat32Array()
	bottom_depth.resize(width)
	_fill_edge(bottom_depth, width, bottom_base, rng, coast_noise, 0.0, 0.0, width, 0.0)
	var max_bottom: = height * 0.58
	var min_bottom: = MIN_BOTTOM_DEPTH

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
	var max_side: = width * 0.55
	var left_depth: = PackedFloat32Array()
	var right_depth: = PackedFloat32Array()
	left_depth.resize(height)
	right_depth.resize(height)
	if left_sea:
		_fill_edge(left_depth, height, rng.randf_range(side_range[0], side_range[1]), rng,
			coast_noise, 0.0, 0.0, width, 0.0)
	if right_sea:
		_fill_edge(right_depth, height, rng.randf_range(side_range[0], side_range[1]), rng,
			coast_noise, 0.0, float(width), width, 0.0)
	var max_top: = height * 0.45
	var top_depth: = PackedFloat32Array()
	top_depth.resize(width)
	if top_sea:
		_fill_edge(top_depth, width, rng.randf_range(TOP_DEPTH[0], TOP_DEPTH[1]), rng,
			coast_noise, 0.0, float(height), width, 0.0)

	# Big inlets cut deep into the landmass from an edge.
	for i in rng.randi_range(INLET_COUNT[0], INLET_COUNT[1]):
		var edges: Array[int] = [0]
		if left_sea:
			edges.append(1)
		if right_sea:
			edges.append(2)
		if top_sea:
			edges.append(3)
		var edge: int = edges[rng.randi_range(0, edges.size() - 1)]
		var depth: = rng.randf_range(INLET_DEPTH[0], minf(INLET_DEPTH[1], height * 0.48))
		var span: = width if edge == 0 or edge == 3 else height
		var span_ratio: = rng.randf_range(INLET_WIDTH[0], INLET_WIDTH[1])
		if edge == 0 or edge == 3:
			_cut_inlet(bottom_depth if edge == 0 else top_depth, width, depth,
				span_ratio * width, max_bottom if edge == 0 else max_top)
		else:
			_cut_inlet(left_depth if edge == 1 else right_depth, height, depth,
				span_ratio * height, max_side)

	# Headlands push land back out into the sea.
	if rng.randf() < PENINSULA_CHANCE:
		var p_center: = rng.randf_range(0.12, 0.88) * width
		var p_width: = rng.randf_range(PENINSULA_WIDTH[0], PENINSULA_WIDTH[1]) * width
		var p_cut: = rng.randf_range(0.3, 0.75)
		for x in width:
			var offset: = (x - p_center) / p_width
			bottom_depth[x] = maxf(min_bottom, bottom_depth[x] * (1.0 - p_cut * exp(-offset * offset)))

	# Small bays on random sea edges.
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
					bottom_depth[x] = minf(max_bottom, bottom_depth[x] + cut)
				else:
					top_depth[x] = minf(max_top, top_depth[x] + cut)
		else:
			var center: = rng.randf_range(0.0, float(height - 1))
			for y in height:
				var offset: = (y - center) / bay_width
				var cut: = bay_depth * exp(-offset * offset)
				if edge == 1:
					left_depth[y] = minf(max_side, left_depth[y] + cut)
				else:
					right_depth[y] = minf(max_side, right_depth[y] + cut)

	# Base sea from the edge profiles.
	var water: = PackedByteArray()
	water.resize(size)
	for y in height:
		for x in width:
			var is_water: = false
			if y >= height - int(round(bottom_depth[x])):
				is_water = true
			elif top_sea and y < int(round(top_depth[x])):
				is_water = true
			elif left_sea and x < int(round(left_depth[y])):
				is_water = true
			elif right_sea and x >= width - int(round(right_depth[y])):
				is_water = true
			water[y * width + x] = 1 if is_water else 0

	# Inland lakes and channels add landlocked water and river mouths.
	var lakes: Array[Vector3] = []
	for i in rng.randi_range(LAKE_COUNT[0], LAKE_COUNT[1]):
		var lx: = rng.randf_range(0.16, 0.84) * width
		var ly: = rng.randf_range(0.16, 0.80) * height
		var radius: = rng.randf_range(LAKE_RADIUS[0], minf(LAKE_RADIUS[1], minf(width, height) * 0.14))
		lakes.append(Vector3(lx, ly, radius))
		_mark_lake(water, width, height, lx, ly, radius, coast_noise)
	if not lakes.is_empty():
		for lake: Vector3 in lakes:
			if rng.randf() < CHANNEL_CHANCE:
				var target: = Vector2(lake.x, lake.y)
				var distances: Array[float] = [lake.y, height - 1 - lake.y, lake.x, width - 1 - lake.x]
				var side: = 0
				for k in distances.size():
					if distances[k] < distances[side]:
						side = k
				match side:
					0: target = Vector2(lake.x, 0)
					1: target = Vector2(lake.x, height - 1)
					2: target = Vector2(0, lake.y)
					_: target = Vector2(width - 1, lake.y)
				_mark_channel(water, width, height, Vector2(lake.x, lake.y), target,
					rng.randf_range(CHANNEL_WIDTH[0], CHANNEL_WIDTH[1]), coast_noise)

	# Distance from every land pixel to water.
	var water_dist: = PackedInt32Array()
	water_dist.resize(size)
	water_dist.fill(-1)
	var queue: = PackedInt32Array()
	for index in size:
		if water[index] == 1:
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

	var margin: = int(CENTER_EDGE_MARGIN)
	var eligible: = PackedInt32Array()
	for y in range(margin, height - margin):
		for x in range(margin, width - margin):
			var index: = y * width + x
			if water_dist[index] >= CENTER_WATER_MARGIN:
				eligible.append(index)
	if eligible.size() < count * 4:
		return {}
	var centers: = _pick_centers(rng, eligible, width, count)
	if centers.size() != count:
		return {}
	centers.sort_custom(_south_to_north)

	var warp_scale: = rng.randf_range(BORDER_WARP_MIN, BORDER_WARP)
	var warp: = _warp_params(rng)
	var warp_freq: = BORDER_WARP_FREQUENCY * (BASE_WIDTH / float(width))
	var mask_bytes: = PackedByteArray()
	mask_bytes.resize(size)
	mask_bytes.fill(255)
	for y in height:
		for x in width:
			var index: = y * width + x
			if water[index] == 1:
				continue
			var wx: = x + sin(y * warp_freq + warp[0]) * warp_scale\
				+ sin((x + y) * warp_freq * 0.7 + warp[1]) * warp_scale * 0.4
			var wy: = y + sin(x * warp_freq + warp[2]) * warp_scale\
				+ sin((x - y) * warp_freq * 0.7 + warp[3]) * warp_scale * 0.4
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
	present.resize(count)
	coastal_flags.resize(count)
	present.fill(false)
	coastal_flags.fill(false)
	var contacts: Dictionary[int, int] = {}
	for y in height:
		for x in width:
			var index: = y * width + x
			var a: = mask_bytes[index]
			if a >= count:
				continue
			present[a] = true
			var touching_water: = false
			if x + 1 < width:
				var b: = mask_bytes[index + 1]
				if b >= count:
					touching_water = true
				elif b != a:
					_add_contact(contacts, a, b, count)
			if x > 0 and mask_bytes[index - 1] >= count:
				touching_water = true
			if y + 1 < height:
				var b: = mask_bytes[index + width]
				if b >= count:
					touching_water = true
				elif b != a:
					_add_contact(contacts, a, b, count)
			if y > 0 and mask_bytes[index - width] >= count:
				touching_water = true
			if touching_water:
				coastal_flags[a] = true
	if not _valid_graph(present, coastal_flags, contacts, count):
		return {}
	var neighbors: Array = []
	for id in count:
		neighbors.append([])
	for key: int in contacts:
		var a: = key / count
		var b: = key % count
		neighbors[a].append(b)
		neighbors[b].append(a)
	var coastal: Array[int] = []
	for id in count:
		neighbors[id].sort()
		if coastal_flags[id]:
			coastal.append(id)

	var defs: Array[Dictionary] = []
	var region_by_id: Array[int] = []
	for id in mini(count, PROVINCE_REGION.size()):
		region_by_id.append(PROVINCE_REGION[id])
	var extras: = LocationCatalog.choose(seed, count)
	for i in extras.size():
		var source: Dictionary = extras[i]
		var id: = BASE_PROVINCES + i
		var def: = source.duplicate()
		def["id"] = id
		def["income"] = rng.randi_range(4, 10)
		def["garrison"] = rng.randi_range(8, 22)
		def["road"] = rng.randf() < 0.7
		def["river"] = rng.randf() < 0.45
		def["trail"] = rng.randf() < 0.4
		defs.append(def)
		region_by_id.append(int(source.get("region", Province.Region.DELTA)))

	var mask_image: = Image.create_from_data(width, height, false, Image.FORMAT_L8, mask_bytes)
	var painting: = _paint(rng, mask_bytes, water_dist, width, height, region_by_id,
		centers, neighbors)
	return {
		"centers": centers, "neighbors": neighbors, "coastal": coastal,
		"mask": mask_image, "painting": painting,
		"width": width, "height": height, "provinces": defs,
	}


static func _fill_edge(depth: PackedFloat32Array, span: int, base: float,
		rng: RandomNumberGenerator, noise: FastNoiseLite, at_x: float, at_y: float,
		width: int, _unused: float) -> void:
	var a: = rng.randf_range(4.0, COAST_WAVE)
	var b: = rng.randf_range(2.0, COAST_WAVE * 0.55)
	var fa: = rng.randf_range(0.012, 0.026)
	var fb: = rng.randf_range(0.035, 0.065)
	var pa: = rng.randf_range(0.0, TAU)
	var pb: = rng.randf_range(0.0, TAU)
	for i in span:
		var wave: = sin(i * fa + pa) * a + sin(i * fb + pb) * b
		var n: = noise.get_noise_2d(float(at_x + i), float(at_y)) * COAST_NOISE
		depth[i] = maxf(4.0, base + wave + n)


static func _cut_inlet(depth: PackedFloat32Array, span: int, cut_depth: float,
		cut_width: float, cap: float) -> void:
	if span <= 0:
		return
	var rng: = RandomNumberGenerator.new()
	rng.seed = int(depth[0] * 1000.0) ^ int(cut_depth * 97.0) ^ span
	var center: = rng.randf_range(cut_width * 0.35, float(span) - cut_width * 0.35)
	var asym: = rng.randf_range(0.85, 1.15)
	for i in span:
		var offset: = (i - center) / maxf(1.0, cut_width)
		var weight: = exp(-offset * offset * asym)
		depth[i] = minf(cap, depth[i] + cut_depth * weight)


static func _mark_lake(water: PackedByteArray, width: int, height: int,
		cx: float, cy: float, radius: float, noise: FastNoiseLite) -> void:
	var bounds: = Rect2i(int(cx - radius * 1.3), int(cy - radius * 0.9),
		int(radius * 2.6), int(radius * 1.8))
	for y in range(maxi(0, bounds.position.y), mini(height, bounds.end.y)):
		for x in range(maxi(0, bounds.position.x), mini(width, bounds.end.x)):
			var dx: = (x - cx) / radius
			var dy: = (y - cy) / (radius * 0.72)
			var wobble: = noise.get_noise_2d(float(x) * 1.7, float(y) * 1.7) * 0.35
			if dx * dx + dy * dy + wobble < 1.0:
				water[y * width + x] = 1


static func _mark_channel(water: PackedByteArray, width: int, height: int,
		from: Vector2, to: Vector2, half_width: float, noise: FastNoiseLite) -> void:
	var delta: = to - from
	var length: = maxf(1.0, delta.length())
	var normal: = Vector2(-delta.y, delta.x) / length
	var steps: = int(length * 2.0) + 1
	for step in steps:
		var t: = step / float(maxi(1, steps - 1))
		var center: = from.lerp(to, t) + normal * noise.get_noise_2d(t * 90.0, 13.0) * 14.0 * sin(t * PI)
		var radius: = half_width * (0.75 + 0.35 * sin(t * PI))
		var left: = maxi(0, int(center.x - radius - 1.0))
		var right: = mini(width - 1, int(center.x + radius + 1.0))
		var top: = maxi(0, int(center.y - radius - 1.0))
		var bottom: = mini(height - 1, int(center.y + radius + 1.0))
		for y in range(top, bottom + 1):
			for x in range(left, right + 1):
				if Vector2(x, y).distance_to(center) <= radius:
					water[y * width + x] = 1


static func _pick_centers(rng: RandomNumberGenerator, eligible: PackedInt32Array,
		width: int, count: int) -> Array[Vector2]:
	var centers: Array[Vector2] = []
	for i in count:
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


static func _add_contact(contacts: Dictionary[int, int], a: int, b: int, count: int) -> void:
	if a > b:
		var swap: = a
		a = b
		b = swap
	var key: = a * count + b
	contacts[key] = contacts.get(key, 0) + 1


static func _valid_graph(present: Array[bool], coastal: Array[bool],
		contacts: Dictionary[int, int], count: int) -> bool:
	var neighbors: Array = []
	for id in count:
		neighbors.append([])
		if not present[id]:
			return false
	for key: int in contacts:
		var a: = key / count
		var b: = key % count
		neighbors[a].append(b)
		neighbors[b].append(a)
	for id in count:
		if neighbors[id].is_empty():
			return false
	var has_coast: = false
	for id in count:
		has_coast = has_coast or coastal[id]
	if not has_coast:
		return false
	var seen: Array[bool] = []
	seen.resize(count)
	seen.fill(false)
	var stack: Array[int] = [0]
	seen[0] = true
	while not stack.is_empty():
		var here: int = stack.pop_back()
		for other: int in neighbors[here]:
			if not seen[other]:
				seen[other] = true
				stack.append(other)
	for id in count:
		if not seen[id]:
			return false
	return true


static func _paint(rng: RandomNumberGenerator, mask_bytes: PackedByteArray,
		water_dist: PackedInt32Array, width: int, height: int,
		region_by_id: Array[int], centers: Array[Vector2], neighbors: Array) -> Image:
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
	var ridge_noise: = FastNoiseLite.new()
	ridge_noise.seed = rng.randi() & 0x7fffffff
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.frequency = RIDGE_FREQUENCY
	ridge_noise.fractal_octaves = 3
	var sea_phase: = rng.randf_range(0.0, TAU)
	var tint_shift: = rng.randf_range(-0.045, 0.045)
	for y in height:
		for x in width:
			var index: = y * width + x
			var id: = mask_bytes[index]
			var r: = 0.0
			var g: = 0.0
			var b: = 0.0
			if id >= region_by_id.size():
				var wave: = sin(x * 0.09 + y * 0.06 + sea_phase) * 0.03\
					+ detail_noise.get_noise_2d(float(x), float(y)) * 0.035
				var deep: = 0.0
				if y < height:
					deep = clampf((float(y) / height - 0.55) * 0.12, 0.0, 0.12)
				r = SEA_BASE[0] + wave - deep
				g = SEA_BASE[1] + wave - deep * 0.7
				b = SEA_BASE[2] + wave - deep * 0.3
			else:
				var region: = clampi(region_by_id[id], 0, REGION_TINTS.size() - 1)
				var tint: Color = REGION_TINTS[region]
				var elevation: = terrain_noise.get_noise_2d(float(x), float(y))
				var ridge: = 1.0 - absf(ridge_noise.get_noise_2d(float(x), float(y)))
				var detail: = detail_noise.get_noise_2d(float(x), float(y))
				r = tint.r + detail * 0.045 + tint_shift
				g = tint.g + detail * 0.04 + tint_shift
				b = tint.b + detail * 0.03 + tint_shift
				if elevation < -0.06:
					var forest: = clampf((-elevation - 0.06) * 1.6 + detail * 0.15, 0.0, 0.72)
					r = lerpf(r, FOREST_COLOR[0], forest)
					g = lerpf(g, FOREST_COLOR[1], forest)
					b = lerpf(b, FOREST_COLOR[2], forest)
				if (region == 3 or region == 4) and ridge > 0.56:
					var rock: = clampf((ridge - 0.56) * 4.0, 0.0, 0.82)
					r = lerpf(r, ROCK_COLOR[0], rock)
					g = lerpf(g, ROCK_COLOR[1], rock)
					b = lerpf(b, ROCK_COLOR[2], rock)
				var depth: = water_dist[index]
				var sand_mix: = clampf(1.0 - float(depth - 1) / SHORE_SAND_WIDTH, 0.0, 1.0)
				r = lerpf(r, SAND_COLOR[0], sand_mix)
				g = lerpf(g, SAND_COLOR[1], sand_mix)
				b = lerpf(b, SAND_COLOR[2], sand_mix)
				if (region == 1 or region == 2) and depth > 7 and detail > -0.25\
					and ((x / FIELD_STRIDE) + (y / FIELD_ROW) + id) % 2 == 0:
					r *= 0.92
					g *= 0.94
					b *= 0.9
			var offset: = index * 3
			bytes[offset] = clampi(int(round(clampf(r, 0.0, 1.0) * 255.0)), 0, 255)
			bytes[offset + 1] = clampi(int(round(clampf(g, 0.0, 1.0) * 255.0)), 0, 255)
			bytes[offset + 2] = clampi(int(round(clampf(b, 0.0, 1.0) * 255.0)), 0, 255)

	# Draw road lines between some neighboring province centers.
	for id in centers.size():
		var links: Array = neighbors[id]
		for other: int in links:
			if other <= id:
				continue
			if (id * 7 + other * 13) % 3 == 0:
				continue
			_draw_road(bytes, mask_bytes, width, height, centers[id], centers[other])
	# A few river lines from highland centers down to nearby water.
	var rivers: = mini(4, centers.size())
	for i in rivers:
		var from_id: = (i * 3 + int(sea_phase * 10.0)) % centers.size()
		if from_id >= region_by_id.size() or region_by_id[from_id] < Province.Region.HIGHLANDS:
			continue
		var start: Vector2 = centers[from_id]
		var target: = _nearest_water(start, mask_bytes, width, height)
		if target.x >= 0.0:
			_draw_river(bytes, mask_bytes, width, height, start, target, detail_noise)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes)


static func _nearest_water(from: Vector2, mask_bytes: PackedByteArray, width: int,
		height: int) -> Vector2:
	var best: = Vector2(-1, -1)
	var best_dist: = INF
	var step: = 3
	var y: = 0
	while y < height:
		var x: = 0
		while x < width:
			if mask_bytes[y * width + x] >= 255:
				var p: = Vector2(x, y)
				var d: = p.distance_squared_to(from)
				if d < best_dist and d > 100.0:
					best_dist = d
					best = p
			x += step
		y += step
	return best


static func _paint_pixel(bytes: PackedByteArray, width: int, height: int, x: int, y: int,
		color: Array[float], strength: float = 0.7) -> void:
	if x < 0 or y < 0 or x >= width or y >= height:
		return
	var offset: = (y * width + x) * 3
	for c in 3:
		var current: = float(bytes[offset + c]) / 255.0
		bytes[offset + c] = clampi(int(round(lerpf(current, color[c], strength) * 255.0)), 0, 255)


static func _draw_road(bytes: PackedByteArray, mask_bytes: PackedByteArray, width: int,
		height: int, from: Vector2, to: Vector2) -> void:
	var steps: = maxi(1, int(from.distance_to(to)))
	for i in steps + 1:
		var t: = i / float(steps)
		var p: = from.lerp(to, t) + Vector2(sin(t * PI * 3.0) * 4.0, cos(t * PI * 2.0) * 3.0)
		var x: = int(round(p.x))
		var y: = int(round(p.y))
		if x < 0 or y < 0 or x >= width or y >= height:
			continue
		var id: = mask_bytes[y * width + x]
		if id >= 255:
			continue
		_paint_pixel(bytes, width, height, x, y, ROAD_COLOR, 0.65)
		if (i / 3) % 2 == 0:
			_paint_pixel(bytes, width, height, x + 1, y, ROAD_COLOR, 0.35)


static func _draw_river(bytes: PackedByteArray, mask_bytes: PackedByteArray, width: int,
		height: int, from: Vector2, to: Vector2, noise: FastNoiseLite) -> void:
	var delta: = to - from
	var length: = maxf(1.0, delta.length())
	var normal: = Vector2(-delta.y, delta.x) / length
	var steps: = int(length * 1.5) + 1
	for i in steps + 1:
		var t: = i / float(maxi(1, steps))
		var p: = from.lerp(to, t) + normal * noise.get_noise_2d(t * 120.0, 5.0) * 18.0 * sin(t * PI)
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
			var x: = int(round(p.x)) + offset.x
			var y: = int(round(p.y)) + offset.y
			if x >= 0 and y >= 0 and x < width and y < height and mask_bytes[y * width + x] < 255:
				_paint_pixel(bytes, width, height, x, y, RIVER_COLOR, 0.62)


static func _write(dir: String, layout: Dictionary) -> void:
	var absolute_dir: = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	var centers: Array = []
	for point: Vector2 in layout["centers"]:
		centers.append([int(point.x), int(point.y)])
	var mask: Image = layout["mask"]
	var painting: Image = layout["painting"]
	var save_data: = {
		"id": String(layout.get("id", &"")),
		"centers": centers,
		"neighbors": layout["neighbors"],
		"coastal": layout["coastal"],
		"width": layout.get("width", mask.get_width()),
		"height": layout.get("height", mask.get_height()),
		"provinces": layout.get("provinces", []),
	}
	var file: = FileAccess.open(dir + "layout.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(save_data))
		file.close()
	if mask.save_png(dir + "mask.png") != OK:
		push_error("Could not save generated campaign mask to %smask.png" % dir)
	if painting.save_png(dir + "painting.png") != OK:
		push_error("Could not save generated campaign painting to %spainting.png" % dir)


static func _load(layout_id: StringName, layout_path: String, mask_path: String,
		painting_path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
	if not data is Dictionary or not data.get("centers") is Array\
	or not data.get("neighbors") is Array or not data.get("coastal") is Array:
		return {}
	var raw_centers: Array = data["centers"]
	var raw_neighbors: Array = data["neighbors"]
	if raw_centers.size() != raw_neighbors.size() or raw_centers.is_empty():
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
	var provinces: Array[Dictionary] = []
	var raw_defs: Variant = data.get("provinces", [])
	if raw_defs is Array:
		for entry: Variant in raw_defs:
			if entry is Dictionary:
				provinces.append(_clean_def(entry as Dictionary))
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
		"width": mask_image.get_width(), "height": mask_image.get_height(),
		"provinces": provinces,
	}


static func _clean_def(entry: Dictionary) -> Dictionary:
	return {
		"id": int(entry.get("id", 0)),
		"name": str(entry.get("name", "Province")),
		"region": int(entry.get("region", Province.Region.DELTA)),
		"home": int(entry.get("home", -1)),
		"income": int(entry.get("income", 5)),
		"garrison": int(entry.get("garrison", 12)),
		"road": entry.get("road", false) == true,
		"river": entry.get("river", false) == true,
		"trail": entry.get("trail", false) == true,
	}
