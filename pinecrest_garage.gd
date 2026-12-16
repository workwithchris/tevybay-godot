extends RefCounted

const TUNE_COST := 225
const RADIUS := 18.0
var spent := 0
var tuned: Dictionary = {}
var save_path := "user://pinecrest_garage.cfg"

func load_profile(path: String) -> void:
	save_path = path
	var saved := ConfigFile.new()
	if saved.load(path) != OK: return
	spent = maxi(0, int(saved.get_value("garage", "spent", 0)))
	var bought: Variant = saved.get_value("garage", "tuned", {})
	if bought is Dictionary: tuned = bought

func install(model: String, earned: int) -> String:
	if tuned.has(model): return "This model already has a tune"
	if earned - spent < TUNE_COST: return "Tuning costs $225"
	var bought := tuned.duplicate()
	bought[model] = true
	var saved := ConfigFile.new()
	saved.set_value("garage", "spent", spent + TUNE_COST)
	saved.set_value("garage", "tuned", bought)
	if saved.save(save_path) != OK: return "Tune not installed: could not save"
	spent += TUNE_COST
	tuned = bought
	return "Tune installed · −$225"
