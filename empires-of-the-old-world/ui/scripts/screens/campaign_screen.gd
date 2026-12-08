class_name CampaignScreen
extends PanelContainer
## The campaigns (F9, CAMPAIGN.md §5), a page at a time: the list (one per
## civilization: emblem, protagonist, period, missions won), a campaign's map
## with its chapters (summary and missions of the selected chapter), the
## briefing of a mission and the Codex (entries unlocked by missions). Fed with
## the defs and plain statuses by the application; emits intents only.

signal mission_requested(mission_id: StringName, difficulty: int)
signal back_requested

enum Page { LIST, CAMPAIGN, BRIEFING, CODEX }

## Per mission status (CampaignMapView.LOCKED, AVAILABLE, COMPLETED).
const STATUS_KEYS: PackedStringArray = ["CAMPAIGN_LOCKED", "CAMPAIGN_AVAILABLE", "CAMPAIGN_COMPLETED"]
const STATUS_ICONS: Array[StringName] = [&"cancel", &"sword", &"star"]

var briefing: BriefingPanel = BriefingPanel.new()
var map_view: CampaignMapView = CampaignMapView.new()
var codex_button: Button = Button.new()
var back_button: Button = Button.new()
## One button per campaign on the list page (in list order).
var campaign_buttons: Array[Button] = []
## One button per mission of the selected chapter.
var mission_buttons: Array[Button] = []

var _campaigns: Array[CampaignDef] = []
var _statuses: Dictionary[StringName, int] = {}
var _codex: Array[CodexEntryDef] = []
var _codex_total: int = 0
var _campaign: CampaignDef = null
var _difficulty: int = 1
var _page: Page = Page.LIST
var _pages: Dictionary[Page, Control] = {}
var _list: VBoxContainer = VBoxContainer.new()
var _chapter_info: VBoxContainer = VBoxContainer.new()
var _campaign_title: Label = Label.new()
var _codex_list: ItemList = ItemList.new()
var _codex_card: HistoryCard = HistoryCard.new(false)
var _codex_count: Label = Label.new()


func _ready() -> void:
	var stack: Control = Control.new()
	add_child(stack)
	_pages = {Page.LIST: _build_list(), Page.CAMPAIGN: _build_campaign(), Page.BRIEFING: briefing, Page.CODEX: _build_codex()}
	for page: Page in _pages:
		_pages[page].set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(_pages[page])
	briefing.start_requested.connect(func(mission_id: StringName, difficulty: int) -> void:
		_difficulty = difficulty
		mission_requested.emit(mission_id, difficulty))
	briefing.back_requested.connect(show_page.bind(Page.CAMPAIGN))
	map_view.chapter_selected.connect(_show_chapter)
	show_page(Page.LIST)


## `statuses`: mission id -> CampaignProgress.Status as int; `codex`: unlocked entries of `codex_total`.
func set_campaigns(campaigns: Array[CampaignDef], statuses: Dictionary[StringName, int],
		codex: Array[CodexEntryDef], codex_total: int) -> void:
	_campaigns = campaigns
	_statuses = statuses
	_codex = codex
	_codex_total = codex_total
	_fill_list()
	if _campaign != null and _page != Page.LIST:
		open_campaign(_campaign.id)


func show_page(page: Page) -> void:
	_page = page
	for each: Page in _pages:
		_pages[each].visible = each == page
	UIAnim.fade_in(_pages[page])
	focus_default()


func get_page() -> Page:
	return _page


func open_campaign(campaign_id: StringName) -> void:
	for campaign: CampaignDef in _campaigns:
		if campaign.id == campaign_id:
			_campaign = campaign
	if _campaign == null:
		return
	_campaign_title.text = _campaign.title_key
	map_view.show_campaign(_campaign, _statuses)
	show_page(Page.CAMPAIGN)
	map_view.select(_first_open_chapter())


func open_briefing(mission: MissionDef) -> void:
	briefing.show_mission(mission, _difficulty)
	show_page(Page.BRIEFING)


func open_codex() -> void:
	_codex_list.clear()
	for entry: CodexEntryDef in _codex:
		_codex_list.add_item(tr(entry.title_key))
	_codex_count.text = tr("CODEX_COUNT") % [_codex.size(), _codex_total]
	_codex_card.visible = not _codex.is_empty()
	if not _codex.is_empty():
		_codex_list.select(0)
		_show_codex_entry(0)
	show_page(Page.CODEX)


func focus_default() -> void:
	if not is_inside_tree():
		return
	match _page:
		Page.LIST:
			if not campaign_buttons.is_empty():
				campaign_buttons[0].grab_focus()
		Page.CAMPAIGN:
			if not mission_buttons.is_empty() and not mission_buttons[0].disabled:
				mission_buttons[0].grab_focus()
		Page.BRIEFING:
			briefing.focus_default()
		Page.CODEX:
			_codex_list.grab_focus()


func _build_list() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 8)
	var title: Label = Label.new()
	title.text = "CAMPAIGN_TITLE"
	title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	page.add_child(title)
	_list.add_theme_constant_override(&"separation", 6)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_list)
	var footer: HBoxContainer = HBoxContainer.new()
	back_button.text = "SETUP_BACK"
	back_button.icon = UIAtlas.icon(&"retreat")
	back_button.pressed.connect(back_requested.emit)
	footer.add_child(back_button)
	codex_button.text = "CODEX_TITLE"
	codex_button.icon = UIAtlas.icon(&"book")
	codex_button.pressed.connect(open_codex)
	footer.add_child(codex_button)
	page.add_child(footer)
	return page


func _fill_list() -> void:
	for child: Node in _list.get_children():
		child.queue_free()
	campaign_buttons.clear()
	for campaign: CampaignDef in _campaigns:
		var missions: Array[MissionDef] = campaign.get_missions()
		var won: int = missions.filter(func(mission: MissionDef) -> bool:
			return _statuses.get(mission.id, 0) == CampaignMapView.COMPLETED).size()
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(0, 40)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = UIAtlas.icon(StringName("civ_" + String(campaign.civ).trim_prefix("civ.")))
		button.expand_icon = false
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.text = "%s — %s (%s)   %s" % [tr(campaign.title_key), tr(campaign.protagonist_key), tr(campaign.date_key),
			tr("CAMPAIGN_PROGRESS") % [won, missions.size()]]
		button.tooltip_text = campaign.intro_key
		button.pressed.connect(open_campaign.bind(campaign.id))
		_list.add_child(button)
		campaign_buttons.append(button)


func _build_campaign() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 6)
	var head: HBoxContainer = HBoxContainer.new()
	var back: Button = Button.new()
	back.text = "SETUP_BACK"
	back.icon = UIAtlas.icon(&"retreat")
	back.pressed.connect(show_page.bind(Page.LIST))
	head.add_child(back)
	_campaign_title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	head.add_child(_campaign_title)
	page.add_child(head)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 10)
	var frame: PanelContainer = PanelContainer.new()
	frame.theme_type_variation = UIThemeBuilder.INSET_PANEL
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_child(map_view)
	body.add_child(frame)
	_chapter_info.custom_minimum_size = Vector2(220, 0)
	_chapter_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_info.add_theme_constant_override(&"separation", 4)
	body.add_child(_chapter_info)
	page.add_child(body)
	return page


func _show_chapter(index: int) -> void:
	for child: Node in _chapter_info.get_children():
		child.queue_free()
	mission_buttons.clear()
	if _campaign == null or index < 0 or index >= _campaign.chapters.size():
		return
	var chapter: ChapterDef = _campaign.chapters[index]
	_chapter_info.add_child(_label(chapter.title_key, UIThemeBuilder.GOLD_LABEL))
	_chapter_info.add_child(_label(chapter.date_key, UIThemeBuilder.DIM_LABEL))
	var summary: Label = _label(chapter.summary_key, &"")
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size = Vector2(220, 0)
	_chapter_info.add_child(summary)
	if chapter.missions.is_empty():
		_chapter_info.add_child(_label("CAMPAIGN_IN_PREPARATION", UIThemeBuilder.DIM_LABEL))
	for mission: MissionDef in chapter.missions:
		var status: int = _statuses.get(mission.id, CampaignMapView.LOCKED)
		var button: Button = Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.text = "%s · %s" % [tr(mission.title_key), tr(STATUS_KEYS[status])]
		button.icon = UIAtlas.icon(STATUS_ICONS[status])
		button.disabled = status == CampaignMapView.LOCKED
		button.tooltip_text = "CAMPAIGN_LOCKED_HINT" if button.disabled else ""
		button.pressed.connect(open_briefing.bind(mission))
		_chapter_info.add_child(button)
		mission_buttons.append(button)


func _first_open_chapter() -> int:
	var last_open: int = 0
	for index: int in _campaign.chapters.size():
		var status: int = CampaignMapView.chapter_status(_campaign.chapters[index], _statuses)
		if status == CampaignMapView.AVAILABLE:
			return index
		if status == CampaignMapView.COMPLETED:
			last_open = index
	return last_open


func _build_codex() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 6)
	var head: HBoxContainer = HBoxContainer.new()
	var back: Button = Button.new()
	back.text = "SETUP_BACK"
	back.icon = UIAtlas.icon(&"retreat")
	back.pressed.connect(show_page.bind(Page.LIST))
	head.add_child(back)
	head.add_child(_label("CODEX_TITLE", UIThemeBuilder.TITLE_LABEL))
	_codex_count.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_codex_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_codex_count)
	page.add_child(head)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_list.custom_minimum_size = Vector2(240, 0)
	_codex_list.item_selected.connect(_show_codex_entry)
	body.add_child(_codex_list)
	_codex_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_codex_card)
	page.add_child(body)
	return page


func _show_codex_entry(index: int) -> void:
	if index < 0 or index >= _codex.size():
		return
	var entry: CodexEntryDef = _codex[index]
	_codex_card.show_entry(entry.status, entry.title_key, "", entry.body_key, entry.source_key)


func _label(key: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = key
	label.theme_type_variation = variation
	return label
