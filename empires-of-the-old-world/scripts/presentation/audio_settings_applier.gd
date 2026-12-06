class_name AudioSettingsApplier
extends RefCounted
## Applies volume settings to the audio buses defined in audio/default_bus_layout.tres.

## Settings key -> audio bus name.
const BUS_BY_SETTING: Dictionary[String, StringName] = {
	"master_volume": &"Master",
	"music_volume": &"Music",
	"sfx_volume": &"SFX",
}
const MUTE_THRESHOLD: float = 0.001


## Returns the names of buses that could not be found (empty when all applied).
static func apply(settings: SettingsData) -> PackedStringArray:
	var missing: PackedStringArray = []
	for setting_key: String in BUS_BY_SETTING:
		var bus_name: StringName = BUS_BY_SETTING[setting_key]
		var bus_index: int = AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			missing.append(bus_name)
			continue
		var volume: float = settings.get_volume(setting_key)
		AudioServer.set_bus_mute(bus_index, volume <= MUTE_THRESHOLD)
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(volume, MUTE_THRESHOLD)))
	return missing
