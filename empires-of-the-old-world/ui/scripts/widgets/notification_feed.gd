class_name NotificationFeed
extends VBoxContainer
## Short list of what just happened to the player (F8): research done, a new
## age, a building completed or lost, an attack. Each line has an icon, slides
## in, stays for LIFETIME seconds and fades out; at most MAX_LINES, the newest
## at the bottom.

const MAX_LINES: int = 5
const LIFETIME: float = 6.0
const FADE: float = 0.6
const SLIDE: float = 12.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 2)


func post(text: String, icon_id: StringName = &"", colour: Color = UISkin.INK_LIGHT) -> void:
	while get_child_count() >= MAX_LINES:
		var oldest: Node = get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var line: PanelContainer = PanelContainer.new()
	line.theme_type_variation = UIThemeBuilder.INSET_PANEL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	line.add_child(row)
	if not icon_id.is_empty():
		var picture: PixelPicture = PixelPicture.new()
		picture.texture = UIAtlas.icon(icon_id)
		row.add_child(picture)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_color_override(&"font_color", colour)
	row.add_child(label)
	add_child(line)
	_animate(line)


## Texts shown now, oldest first (tests).
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for line: Node in get_children():
		if line.is_queued_for_deletion():
			continue
		var labels: Array[Node] = line.find_children("*", "Label", true, false)
		if not labels.is_empty():
			texts.append((labels[0] as Label).text)
	return texts


func _animate(line: Control) -> void:
	if not is_inside_tree():
		return
	line.modulate.a = 0.0
	var tween: Tween = line.create_tween()
	tween.tween_property(line, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_method(func(offset: float) -> void: line.position.x = offset, -SLIDE, 0.0, 0.15)
	tween.tween_interval(LIFETIME)
	tween.tween_property(line, "modulate:a", 0.0, FADE)
	tween.tween_callback(line.queue_free)
