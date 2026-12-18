class_name LocationCatalog
extends RefCounted

# Extra generated campaign locations. The first twelve province ids stay the
# base Granovia places so openings and story missions still work. Bigger maps
# add these places on top, with region and faction home.
# home: -1 = no fixed faction, otherwise Soldier.Faction value.

const REGION_CITY: = Province.Region.PORT_ALRIN
const REGION_DELTA: = Province.Region.DELTA
const REGION_PLANTATION: = Province.Region.PLANTATION
const REGION_HIGHLANDS: = Province.Region.HIGHLANDS
const REGION_BORDER: = Province.Region.BORDER

const NONE: = -1

const LOCATIONS: Array[Dictionary] = [
	{"name": "Hue Citadel", "region": REGION_CITY, "home": Soldier.Faction.GPA},
	{"name": "Da Nang", "region": REGION_CITY, "home": Soldier.Faction.US},
	{"name": "Cam Ranh", "region": REGION_CITY, "home": Soldier.Faction.US},
	{"name": "Nha Trang", "region": REGION_CITY, "home": Soldier.Faction.GPA},
	{"name": "Vung Tau", "region": REGION_CITY, "home": Soldier.Faction.GPA},
	{"name": "Qui Nhon", "region": REGION_CITY, "home": NONE},
	{"name": "Tuy Hoa", "region": REGION_CITY, "home": NONE},
	{"name": "Phan Thiet", "region": REGION_CITY, "home": NONE},
	{"name": "My Tho", "region": REGION_DELTA, "home": Soldier.Faction.GPA},
	{"name": "Ben Tre", "region": REGION_DELTA, "home": NONE},
	{"name": "Can Tho", "region": REGION_DELTA, "home": Soldier.Faction.GPA},
	{"name": "Vinh Long", "region": REGION_DELTA, "home": NONE},
	{"name": "Rach Gia", "region": REGION_DELTA, "home": NONE},
	{"name": "Ca Mau", "region": REGION_DELTA, "home": NONE},
	{"name": "Chau Doc", "region": REGION_DELTA, "home": Soldier.Faction.WARLORD},
	{"name": "Ha Tien", "region": REGION_DELTA, "home": Soldier.Faction.WARLORD},
	{"name": "Dong Tam", "region": REGION_PLANTATION, "home": NONE},
	{"name": "Cu Chi", "region": REGION_PLANTATION, "home": Soldier.Faction.WARLORD},
	{"name": "Tay Ninh", "region": REGION_PLANTATION, "home": Soldier.Faction.WARLORD},
	{"name": "Loc Ninh", "region": REGION_PLANTATION, "home": Soldier.Faction.WARLORD},
	{"name": "An Loc", "region": REGION_PLANTATION, "home": NONE},
	{"name": "Bien Hoa", "region": REGION_PLANTATION, "home": Soldier.Faction.US},
	{"name": "Long Binh", "region": REGION_PLANTATION, "home": Soldier.Faction.US},
	{"name": "Xuan Loc", "region": REGION_PLANTATION, "home": NONE},
	{"name": "Phuoc Long", "region": REGION_PLANTATION, "home": NONE},
	{"name": "Khe Sanh", "region": REGION_HIGHLANDS, "home": Soldier.Faction.US},
	{"name": "Dak To", "region": REGION_HIGHLANDS, "home": Soldier.Faction.WARLORD},
	{"name": "Kon Tum", "region": REGION_HIGHLANDS, "home": NONE},
	{"name": "Pleiku", "region": REGION_HIGHLANDS, "home": Soldier.Faction.US},
	{"name": "An Khe", "region": REGION_HIGHLANDS, "home": Soldier.Faction.US},
	{"name": "Ia Drang", "region": REGION_HIGHLANDS, "home": NONE},
	{"name": "Ban Me Thuot", "region": REGION_HIGHLANDS, "home": NONE},
	{"name": "Dak Song", "region": REGION_HIGHLANDS, "home": NONE},
	{"name": "Da Lat", "region": REGION_HIGHLANDS, "home": NONE},
	{"name": "Quang Tri", "region": REGION_BORDER, "home": Soldier.Faction.GPA},
	{"name": "Dong Ha", "region": REGION_BORDER, "home": NONE},
	{"name": "Phu Bai", "region": REGION_BORDER, "home": NONE},
	{"name": "Chu Lai", "region": REGION_BORDER, "home": Soldier.Faction.US},
	{"name": "Lang Vei", "region": REGION_BORDER, "home": NONE},
	{"name": "Ban Don", "region": REGION_BORDER, "home": Soldier.Faction.WARLORD},
	{"name": "Buon Ho", "region": REGION_BORDER, "home": NONE},
	{"name": "Cheo Reo", "region": REGION_BORDER, "home": NONE},
	{"name": "Duc Lap", "region": REGION_BORDER, "home": NONE},
	{"name": "Gia Nghia", "region": REGION_BORDER, "home": NONE},
	{"name": "Binh Dinh", "region": REGION_BORDER, "home": NONE},
	{"name": "Ninh Hoa", "region": REGION_BORDER, "home": NONE},
	{"name": "Phan Rang", "region": REGION_BORDER, "home": NONE},
	{"name": "An Nhon", "region": REGION_PLANTATION, "home": NONE},
	{"name": "Hau Nghia", "region": REGION_PLANTATION, "home": NONE},
]

const PROVINCE_COUNTS: Array[int] = [12, 20, 28, 36]
const MIN_PROVINCES: = 12
const MAX_PROVINCES: = 36


static func choose(seed: int, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wanted: = clampi(count, MIN_PROVINCES, MAX_PROVINCES) - MIN_PROVINCES
	if wanted <= 0:
		return out
	var pool: Array[Dictionary] = LOCATIONS.duplicate()
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("locations:%d" % seed).hash()
	for i in range(pool.size() - 1, 0, -1):
		var j: = rng.randi_range(0, i)
		var swap: = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	for i in mini(wanted, pool.size()):
		out.append(pool[i])
	return out
