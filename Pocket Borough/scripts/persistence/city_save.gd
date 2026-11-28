extends ConfigFile

const City = preload("res://scripts/simulation/city.gd")
const DEFAULT_PATH := "user://boroughs-v1.cfg"
const CITY_FIELDS := [
	"structures", "funds", "day", "elapsed", "density", "traffic_buffer", "blocked",
	"inlets", "tax_rate", "educated", "sick", "waste", "loan", "ledger", "milestone",
	"districts", "policies", "lot_rects",
]

func load_game(path: String) -> Error:
	var result := self.load(path)
	if result == ERR_FILE_NOT_FOUND and path == DEFAULT_PATH:
		var parent := OS.get_user_data_dir().get_base_dir()
		var previous := parent.path_join("เมืองจิ๋ว · Pocket Borough").path_join(path.get_file())
		if FileAccess.file_exists(previous):
			return self.load(previous)
	return result

func open_city(id: int) -> City:
	var city := City.new(id)
	var section := "map%d" % id
	if not has_section_key(section, "structures"):
		return city
	# Pre-footprint saves occupied only their anchor cells.
	city.lot_rects.clear()
	for key: String in CITY_FIELDS:
		if has_section_key(section, key):
			city.set(key, get_value(section, key))
	city.tax_rate = clampi(city.tax_rate, 6, 16)
	if not has_section_key(section, "inlets"):
		city.development.migrate_inlets(city)
	city.reconnect()
	return city

func write_game(path: String, active_region: int, regions: Dictionary) -> Error:
	set_value("view", "map", active_region)
	for id: int in regions:
		var city: City = regions[id]
		var section := "map%d" % id
		for key: String in CITY_FIELDS:
			set_value(section, key, city.get(key))
	var temp := path + ".tmp"
	var result := save(temp)
	if result != OK:
		return result
	return DirAccess.rename_absolute(temp, path)
