class_name CostRow
extends RefCounted
## A cost as a row of resource icons and amounts ("[food] 60  [gold] 20"), in
## ResourceStock order; on parchment (dark ink) or on wood (light ink).


static func build(cost: Dictionary[StringName, int], on_parchment: bool = false) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	for resource_type: StringName in ResourceStock.TYPES:
		var amount: int = cost.get(resource_type, 0)
		if amount <= 0:
			continue
		var icon: PixelPicture = PixelPicture.new()
		icon.texture = UIAtlas.icon(resource_type)
		row.add_child(icon)
		var label: Label = Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.text = str(amount)
		if on_parchment:
			label.add_theme_color_override(&"font_color", UISkin.INK_DARK)
			label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
		row.add_child(label)
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(4, 0)
		row.add_child(gap)
	return row
