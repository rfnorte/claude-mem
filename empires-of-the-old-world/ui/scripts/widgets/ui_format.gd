class_name UIFormat
extends RefCounted
## Small text formats shared by the screens and the HUD.


## "07:42", or "1:07:42" past the hour.
static func clock(seconds: int) -> String:
	var total: int = maxi(seconds, 0)
	if total >= 3600:
		return "%d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]
	return "%02d:%02d" % [total / 60, total % 60]


## Seconds of `ticks` simulation ticks, rounded.
static func ticks_to_seconds(ticks: int) -> int:
	return roundi(ticks * SimClock.TICK_SECONDS)
