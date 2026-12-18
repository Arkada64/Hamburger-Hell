// The campaign map's board under MapView's counters (The map in docs/strategy-map.md):
// the painting, or a flat stand-in in dark region tones until one is installed, and on
// it what the province mask and the campaign say. Each province is washed lightly in its
// owner's color, so the paint shows through, and its owner's band runs just inside its
// outline wherever it meets another owner's ground or the coast; a dashed pale line runs
// where two provinces of one owner meet, and a dark one along the coast. A contest
// stripes the province in its contester's color, and a rim (a pending defense's) takes
// the outline's place. The selected province wears a solid amber rim with a dark edge
// outside it, so it reads on any ground (Wes, 2026-10-22), unlike the hover's whitened band.
// A dimmed province (MapView._dimmed: one the selected squad can do nothing to, or once it
// has a pick, any but the pick and its own ground) is all darkened but for the band under
// the mouse, which goes a little white. The water drifts: the sea tile twice over, averaged, one copy creeping east
// and the other, flipped over its diagonal, creeping north. Everything is worked out per
// whole pixel of the mask, so the board stays crisp at any whole-number scale. MapView
// sets the uniforms.
shader_type canvas_item;

// Ids in the mask: provinces from 0 up to 35, the water 255.
const int PROVINCES = 40;
const int WATER = 255;
// How far the band under the mouse goes toward white.
const float HOVER = 0.35;
// MapView.Rim.
const int MARCH = 1;
const int DROP = 3;
const int AMBER = 4;
// How much of the owner's color goes over the painting or the stand-in: a tint, so the
// paint reads through it, while the bands say who holds what. A contest's stripes are
// HATCH apart.
const float WASH = 0.2;
const int HATCH = 4;
// A rim is a band this many pixels deep inside the outline, the hovered province's the
// same again inside it, or in its place when there is no rim.
const int RIM = 2;
// The selected province's rim: its outermost pixel dark, then amber to this depth; the
// band under the mouse goes inside it.
const int SELECT = 3;
// The owner's band is this many pixels deep, inside the dark coast on a shore.
const int BAND = 2;
// A border is dashed DASH pixels on, GAP off, along whichever way it runs. A drop's rim
// is a checker of 2x2 blocks, which reads as dashes whichever way the outline runs.
const int DASH = 3;
const int GAP = 2;
// How much of its light a dimmed province keeps.
const float SHADE = 0.45;
// The stand-in: the layout diagram's tones by Province.Region, greyed and darkened, and
// the water.
const vec3 REGION_TONES[5] = vec3[5](
		vec3(0.40, 0.39, 0.35), vec3(0.36, 0.39, 0.30), vec3(0.22, 0.27, 0.18),
		vec3(0.11, 0.16, 0.11), vec3(0.25, 0.24, 0.23));
const vec3 WATER_TONE = vec3(0.05, 0.07, 0.11);
const vec3 SHORE = vec3(0.03, 0.04, 0.05);
const ivec2 SIDES[4] = ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));

uniform sampler2D mask : filter_nearest;
uniform sampler2D painting : filter_nearest;
uniform bool painted = false;
// The sea tile, square and seamless, and how many seconds each copy takes to creep a
// pixel; with none set the painting's own water shows, and a step of 0 holds it still.
uniform sampler2D sea : filter_nearest;
uniform bool has_sea = false;
uniform float sea_step = 0.0;
// By province id: owner and contester as a Soldier.Faction or -1, the region as a
// Province.Region, the rim as a MapView.Rim, and whether it is dimmed.
uniform int owners[PROVINCES];
uniform int contesters[PROVINCES];
uniform int regions[PROVINCES];
uniform int rims[PROVINCES];
uniform bool dimmed[PROVINCES];
uniform int hovered = -1;
// MapView.selected_province, rimmed in amber.
uniform int selected = -1;
// The picked target (MapView.picked), banded as if hovered so the order's ground shows.
uniform int marked = -1;
// A takeover (MapView.show_takeovers): each province's owner before it, NO_CHANGE where
// it kept its owner; its point and the farthest of its pixels from it; and how far the
// new owner has spread, 0 to 1 of that reach. TAKEOVER_EDGE pixels at the front glow.
const int NO_CHANGE = -2;
const float TAKEOVER_EDGE = 3.0;
// The newly taken ground's wash starts this much stronger and settles back as it spreads.
const float TAKEOVER_FLASH = 0.35;
uniform int old_owners[PROVINCES];
uniform vec2 points[PROVINCES];
uniform float reaches[PROVINCES];
uniform float takeover = 1.0;
// MapView.FACTION_COLORS, then MenuStyle.TEXT, MenuStyle.ACCENT and MapView.ATTACK_RING.
uniform vec4 faction_colors[3];
uniform vec4 pale;
uniform vec4 amber;
uniform vec4 red;

// The id at `p`, or -1 off the board.
int id_at(ivec2 p) {
	if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, textureSize(mask, 0)))) {
		return -1;
	}
	return int(round(texelFetch(mask, p, 0).r * 255.0));
}

// How deep `p` lies in province `id`: 1 on its outermost pixels, up to `reach`, else 0.
int depth(ivec2 p, int id, int reach) {
	for (int d = 1; d <= reach; d++) {
		for (int i = -d; i <= d; i++) {
			if (id_at(p + ivec2(i, -d)) != id || id_at(p + ivec2(i, d)) != id
					|| id_at(p + ivec2(-d, i)) != id || id_at(p + ivec2(d, i)) != id) {
				return d;
			}
		}
	}
	return 0;
}

// Whether `p` is in `owner`'s band: within BAND of a province someone else holds, or
// within BAND inside the coast's dark line, which takes the pixels beside the water. The
// board's edge is no edge.
bool in_band(ivec2 p, int owner) {
	for (int d = 1; d <= BAND + 1; d++) {
		for (int i = -d; i <= d; i++) {
			ivec2 ring[4] = ivec2[4](p + ivec2(i, -d), p + ivec2(i, d), p + ivec2(-d, i), p + ivec2(d, i));
			for (int k = 0; k < 4; k++) {
				int other = id_at(ring[k]);
				if (other == WATER || (d <= BAND && other >= 0 && other < PROVINCES && owners[other] != owner)) {
					return true;
				}
			}
		}
	}
	return false;
}

void fragment() {
	ivec2 mask_size = textureSize(mask, 0);
	ivec2 p = clamp(ivec2(UV * vec2(mask_size)), ivec2(0), max(mask_size - ivec2(1), ivec2(0)));
	int id = id_at(p);
	bool land = id >= 0 && id < PROVINCES;
	ivec2 paint_size = textureSize(painting, 0);
	ivec2 paint_p = clamp(p, ivec2(0), max(paint_size - ivec2(1), ivec2(0)));
	vec3 color = painted ? texelFetch(painting, paint_p, 0).rgb : (land ? REGION_TONES[regions[id]] : WATER_TONE);
	if (id == WATER && has_sea) {
		// The second copy half a step behind the first, so one of them moves every half
		// step.
		int tile = max(textureSize(sea, 0).x, 1);
		int east = sea_step > 0.0 ? ((int(floor(TIME / sea_step)) % tile) + tile) % tile : 0;
		int north = sea_step > 0.0 ? ((int(floor(TIME / sea_step + 0.5)) % tile) + tile) % tile : 0;
		vec3 first = texelFetch(sea, ivec2((p.x + tile - east) % tile, p.y % tile), 0).rgb;
		vec3 second = texelFetch(sea, ivec2((p.y + north) % tile, p.x % tile), 0).rgb;
		color = (first + second) / 2.0;
	}
	if (land) {
		int owner = owners[id];
		// Outside the spreading front the old owner still holds it, washed but not banded (the
		// band reads the new owners); on the front, a glow.
		bool front = false;
		bool held_before = false;
		if (old_owners[id] != NO_CHANGE && takeover < 1.0) {
			float spread = takeover * reaches[id];
			float from_point = distance(vec2(p), points[id]);
			if (from_point > spread) {
				owner = old_owners[id];
				held_before = true;
			} else {
				front = from_point > spread - TAKEOVER_EDGE;
			}
		}
		if (owner >= 0) {
			bool taken = old_owners[id] != NO_CHANGE && takeover < 1.0 && !held_before;
			color = mix(color, faction_colors[owner].rgb, WASH + (taken ? TAKEOVER_FLASH * (1.0 - takeover) : 0.0));
		}
		if (contesters[id] >= 0 && (p.x + p.y) % HATCH == 0) {
			color = faction_colors[contesters[id]].rgb;
		}
		int rim = rims[id];
		bool hover = id == hovered || id == marked;
		bool chosen = id == selected && rim == 0;
		int reach = chosen ? SELECT + (hover ? RIM : 0) : (rim > 0 && hover ? 2 * RIM : RIM);
		int d = rim > 0 || hover || chosen ? depth(p, id, reach) : 0;
		if (chosen && d > 0 && d <= SELECT) {
			color = d == 1 ? SHORE : amber.rgb;
		} else if (rim > 0 && d > 0 && d <= RIM) {
			// The rim takes the outline's place, a drop's on every other 2x2 block.
			if (rim != DROP || (p.x / 2 + p.y / 2) % 2 == 0) {
				color = rim == MARCH ? pale.rgb : (rim == AMBER ? amber.rgb : red.rgb);
			}
		} else {
			// The coast and the borders on the land side, a border between one owner's
			// provinces on its lower id's: dashed along x where it runs across, along y
			// where it runs down.
			bool shore = false;
			bool across = false;
			bool down = false;
			for (int i = 0; i < 4; i++) {
				int other = id_at(p + SIDES[i]);
				bool kin = other > id && other < PROVINCES && owners[other] == owner;
				shore = shore || other == WATER;
				across = across || (kin && SIDES[i].y != 0);
				down = down || (kin && SIDES[i].x != 0);
			}
			if (shore) {
				color = SHORE;
			} else if (owner >= 0 && rim == 0 && !held_before && in_band(p, owner)) {
				color = faction_colors[owner].rgb;
			} else if ((across || down) && (across ? p.x : p.y) % (DASH + GAP) < DASH) {
				color = mix(color, pale.rgb, 0.8);
			}
			// A dimmed province wears no rim, so all of it is here.
			if (dimmed[id]) {
				color *= SHADE;
			}
			if (hover && d > 0) {
				color = mix(color, vec3(1.0), HOVER);
			}
		}
		if (front && owner >= 0) {
			color = mix(faction_colors[owner].rgb, vec3(1.0), 0.5);
		}
	}
	COLOR = vec4(color, 1.0);
}
