class_name UIAnim
extends RefCounted
## Small interface animations shared by the screens and the HUD (F8,
## ART_GUIDELINES §7.6): every one is a short Tween on the control itself, so it
## follows the control's pause mode and dies with it. Each returns its Tween
## (tests await `finished`). Durations are kept short (≤0.35 s) so feedback
## never delays play.

const FADE_SECONDS: float = 0.18
const POP_SECONDS: float = 0.22
const SHAKE_SECONDS: float = 0.3
const SHAKE_PIXELS: float = 4.0
const FLASH_SECONDS: float = 0.5
const META_REST: StringName = &"ui_anim_rest"
const META_SHAKE: StringName = &"ui_anim_shake"
const META_FLASH: StringName = &"ui_anim_flash"


## Fades a control in from transparent (screens and panels when they open).
static func fade_in(control: Control, seconds: float = FADE_SECONDS) -> Tween:
	control.modulate.a = 0.0
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "modulate:a", 1.0, seconds)
	return tween


## A short scale bounce around the control's centre (something new appeared).
static func pop(control: Control, strength: float = 0.12) -> Tween:
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2.ONE * (1.0 + strength)
	var tween: Tween = control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween


## A horizontal shake that ends where it started (a refusal). Shaking a control
## that is still shaking restarts from its resting place, never from mid-swing.
static func shake(control: Control, pixels: float = SHAKE_PIXELS) -> Tween:
	var rest: float = control.get_meta(META_REST, control.position.x)
	control.set_meta(META_REST, rest)
	var tween: Tween = _restart(control, META_SHAKE)
	var step: float = SHAKE_SECONDS / 5.0
	for offset: float in [pixels, -pixels, pixels * 0.5, -pixels * 0.5]:
		tween.tween_property(control, "position:x", rest + offset, step)
	tween.tween_property(control, "position:x", rest, step)
	tween.tween_callback(func() -> void: control.remove_meta(META_REST))
	return tween


## Tints a label's font colour with `colour`, then back to `rest` (a value changed).
static func flash_label(label: Label, colour: Color, rest: Color) -> Tween:
	var tween: Tween = _restart(label, META_FLASH)
	tween.tween_method(func(tint: Color) -> void: label.add_theme_color_override(&"font_color", tint),
		colour, rest, FLASH_SECONDS)
	return tween


## A new tween for `control` under `key`, killing the one it replaces.
static func _restart(control: Control, key: StringName) -> Tween:
	if control.has_meta(key):
		var previous: Tween = control.get_meta(key)
		if previous != null and previous.is_valid():
			previous.kill()
	var tween: Tween = control.create_tween()
	control.set_meta(key, tween)
	return tween
