extends Control

const City = preload("res://scripts/simulation/city.gd")
const Catalog = preload("res://scripts/ui/tool_catalog.gd")
const CitySave = preload("res://scripts/persistence/city_save.gd")
const Board = preload("res://scripts/board/board.gd")
const Radar = preload("res://scripts/ui/traffic_radar.gd")
const Utility = preload("res://scripts/ui/utility_radar.gd")
const TABLE = preload("res://assets/shaders/survey_table.gdshader")
const ORIGIN := Vector2(26, 138)
const PAPER := Color("#edf2f4")
const INK := Color("#192f40")
const MUTED := Color("#425d6e")
const BUILD_SOUNDS := {
	"road": "road", "bridge": "bridge", "stop": "stop", "airport": "airport",
	"power": "power", "water": "water", "remove": "remove",
}
var policy_buttons: Array[Button] = []
var budget := AcceptDialog.new()
var accounts := Label.new()
var loan_button := Button.new()
var speed_button: Button
var speed := 1
var group := 1
var tab_buttons: Array[Button] = []
var demand_bars := {}
var tax_controls: Array[Control] = []
var save_file := CitySave.DEFAULT_PATH
var playtest := "--playtest" in OS.get_cmdline_user_args()

var city: City
var board := Board.new()
var camera_drag := MOUSE_BUTTON_NONE
var regions: Dictionary = {}
var font_regular := SystemFont.new()
var font_bold := SystemFont.new()
var tool := "bridge"
var labels := {}
var tool_buttons: Dictionary = {}
var map_buttons: Array[Button] = []
var audio := preload("res://scripts/audio/city_sound.gd").new()
var sound_button: Button
var sound_enabled := true
var pause_button: Button
var dragging := false
var last_cell := Vector2i(-1, -1)
var paused := false
var message := ""
var message_timer := 0.0
var save_timer := -1.0
var settings := CitySave.new()
var traffic_button: Button
var radar := Radar.new()
var radar_buttons: Dictionary = {}
var progress: ProgressBar
var save_failed := false

func _ready() -> void:
	font_regular.font_names = PackedStringArray(["Thonburi", "Noto Sans Thai", "Leelawadee UI", "sans-serif"])
	font_bold.font_names = font_regular.font_names
	font_bold.font_weight = 700
	var status := OK if playtest else settings.load_game(save_file)
	if status != OK and status != ERR_FILE_NOT_FOUND:
		push_warning("อ่านเซฟเมืองไม่ได้")
	sound_enabled = bool(settings.get_value("view","sound",true))
	add_child(audio)
	make_interface()
	select_region(clampi(int(settings.get_value("view", "map", 0)), 0, 2))
	select_group(1)
	if playtest:
		get_window().title = "ย่านรุ่ง · รอบลองเล่น (ไม่บันทึกเมือง)"
		toggle_pause()

func panel(rect: Rect2, color: Color) -> void:
	var node := ColorRect.new()
	node.color = color
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)

func label_at(value: String, rect: Rect2, font_size: int, color: Color, bold := false) -> Label:
	var node := Label.new()
	node.text = value
	node.position = rect.position
	node.size = rect.size
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font", font_bold if bold else font_regular)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node

func style(bg: Color, outline: Color, radius: int = 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 10
	box.content_margin_right = 10
	return box

func button_at(value: String, rect: Rect2, callback: Callable, font_size := 16) -> Button:
	var node := Button.new()
	node.text = value
	node.position = rect.position
	node.size = rect.size
	node.add_theme_font_override("font", font_bold)
	node.add_theme_font_size_override("font_size", font_size)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(callback)
	add_child(node)
	paint_button(node, false)
	return node

func paint_button(button: Button, selected: bool) -> void:
	var fill := Color("#196b83") if selected else Color("#ffffff")
	var fg := Color("#fff4cd") if selected else INK
	button.add_theme_stylebox_override("normal", style(fill, Color("#196b83") if selected else Color("#c9c6b1")))
	button.add_theme_stylebox_override("hover", style(fill.lightened(0.08) if selected else Color("#d5eaf1"), Color("#749785")))
	button.add_theme_stylebox_override("pressed", style(Color("#196b83"), Color("#196b83")))
	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", fg)
	button.add_theme_color_override("font_pressed_color", PAPER)

func make_interface() -> void:
	panel(Rect2(0, 0, 1120, 720), PAPER)
	panel(Rect2(0, 0, 1120, 79), INK)
	panel(Rect2(0, 77, 1120, 3), Color("#ff9f53"))
	label_at("ย่านรุ่ง", Rect2(23, 4, 188, 44), 29, PAPER, true)
	label_at("DAWN DISTRICT", Rect2(25, 45, 175, 20), 13, Color("#bddbe5"), true)
	sound_button = button_at("เสียงเปิด" if sound_enabled else "ปิดเสียง",Rect2(213,22,79,35),toggle_sound,14)
	sound_button.tooltip_text = "เปิดหรือปิดเสียงก่อสร้างและเสียงแจ้งเหตุการณ์"
	var metrics := [["funds", "เงินในคลัง"], ["people", "ชาวเมือง"], ["jobs", "มีงานทำ"], ["day", "วันในเมือง"]]
	for i in metrics.size():
		var x := 323 + i * 155
		panel(Rect2(x - 16, 16, 1, 46), Color("#537069"))
		label_at(metrics[i][1], Rect2(x, 8, 138, 28), 15, Color("#bddbe5"))
		labels[metrics[i][0]] = label_at("", Rect2(x, 32, 140, 40), 24, Color("#ffcd78") if i == 0 else PAPER, true)
	pause_button = button_at("พักเวลา", Rect2(952, 21, 140, 38), toggle_pause)
	label_at("แผนที่", Rect2(26, 91, 68, 37), 19, INK, true)
	for i in City.MAP_NAMES.size():
		map_buttons.append(button_at(City.MAP_NAMES[i], Rect2(101 + i * 102, 92, 93, 35), select_region.bind(i), 15))
	button_at("↶", Rect2(425,92,46,35), turn_camera.bind(-PI/8), 21).tooltip_text = "หมุนกล้องซ้าย [Q]"
	button_at("↷", Rect2(476,92,46,35), turn_camera.bind(PI/8), 21).tooltip_text = "หมุนกล้องขวา [E]"
	button_at("จัดมุมเดิม", Rect2(528,92,99,35), reset_view, 15).tooltip_text = "กลับไปดูทั้งเมือง [R]"
	speed_button = button_at("1×",Rect2(633,92,50,35),cycle_speed,15)
	speed_button.tooltip_text = "ความเร็วเวลาจำลอง"
	labels.seed = label_at("", Rect2(686, 93, 108, 34), 14, MUTED)
	labels.seed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel(Rect2(23, 135, 774, 518), Color("#718b77"))
	var table := ColorRect.new()
	table.position = ORIGIN
	table.size = Vector2(768,512)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface := ShaderMaterial.new()
	surface.shader = TABLE
	table.material = surface
	add_child(table)
	board.position = ORIGIN
	add_child(board)
	labels.bearing = label_at("", Rect2(38,145,145,28), 14, Color("#f5e8c7"), true)
	labels.bearing.add_theme_constant_override("outline_size", 4)
	labels.bearing.add_theme_color_override("font_outline_color", Color("#274547"))
	panel(Rect2(819, 91, 1, 608), Color("#d3cdbb"))
	button_at("บัญชีเมือง",Rect2(998,88,96,32),open_budget,15)
	setup_budget()
	labels.sidebar = label_at("บริหารเมือง", Rect2(845, 84, 150, 40), 25, INK, true)
	for i in 4:
		tab_buttons.append(button_at(["ทาง","โซน","บริการ","เขต"][i], Rect2(845+i*63,126,61,31),select_group.bind(i),15))
	for area in [1,2]:
		policy_buttons.append(button_at("",Rect2(845,296+(area-1)*39,249,33),cycle_policy.bind(area),15))
	for key: String in Catalog.ITEMS:
		var item: Dictionary = Catalog.ITEMS[key]
		var caption: String = item.label + ("   ·   ฿%d" % City.PRICE[key] if key != "remove" else "   ·   คืน 50%")
		if City.DISTRICT_BRUSH.has(key):
			caption = item.label
		var button := button_at(caption, Rect2(845, 166, 249, 31), select_tool.bind(key), 16)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = load("res://assets/ui/tools/%s.png" % key)
		button.add_theme_constant_override("icon_max_width",26)
		button.add_theme_constant_override("h_separation",8)
		var shortcut := Catalog.HOTKEYS.find(key)
		button.tooltip_text = item.hint + ("  [%d]" % (shortcut + 1) if shortcut >= 0 else "")
		tool_buttons[key] = button
	for i in Catalog.DEMAND_BARS.size():
		var definition: Dictionary = Catalog.DEMAND_BARS[i]
		var bar := ProgressBar.new()
		bar.show_percentage = false
		var tint: Color = definition.color
		bar.add_theme_stylebox_override("background",style(Color("#d7e2e5"),Color("#d7e2e5"),2))
		bar.add_theme_stylebox_override("fill",style(tint,tint,2))
		add_child(bar)
		bar.position = Vector2(936,339+i*22)
		bar.size = Vector2(157,8)
		demand_bars[definition.zone] = [label_at(definition.label, Rect2(845,329+i*22,90,25),14,MUTED),bar]
	labels.demand = label_at("ความต้องการก่อสร้าง",Rect2(845,303,245,25),15,INK,true)
	tax_controls.append(button_at("−",Rect2(845,648,42,32),adjust_tax.bind(-1),16))
	tax_controls.append(label_at("",Rect2(898,648,142,32),16,INK,true))
	tax_controls.append(button_at("+",Rect2(1051,648,42,32),adjust_tax.bind(1),16))
	traffic_button = button_at("เปิด Radar", Rect2(845,412,249,33), toggle_traffic, 15)
	labels.goal = label_at("", Rect2(845,455,249,28), 16, INK, true)
	progress = ProgressBar.new()
	progress.position = Vector2(845,487)
	progress.show_percentage = false
	progress.max_value = 8
	progress.add_theme_stylebox_override("background", style(Color("#d3dde0"), Color("#d3dde0"), 3))
	progress.add_theme_stylebox_override("fill", style(Color("#167e91"), Color("#167e91"), 3))
	add_child(progress)
	progress.size = Vector2(249,7)
	labels.tip = label_at("", Rect2(845,500,254,82), 15, MUTED)
	labels.income = label_at("", Rect2(845,588,258,51), 15, INK, true)
	labels.controls = label_at("ลากขวา หมุน  ·  ล้อเมาส์ ซูม\nShift + ลากขวา เลื่อนมุมมอง", Rect2(845,653,250,57), 14, MUTED)
	panel(Rect2(26, 668, 5, 27), Color("#c48454"))
	labels.hint = label_at("", Rect2(41, 663, 755, 40), 16, INK)
	for layer in [Radar.Layer.TRAFFIC, Radar.Layer.POWER, Radar.Layer.WATER]:
		var title: String = "จราจร" if layer == Radar.Layer.TRAFFIC else ["ไฟฟ้า", "ประปา"][layer]
		var rect := Rect2(845 + (layer + 1) * 84, 166, 81, 29)
		radar_buttons[layer] = button_at(title, rect, select_radar_layer.bind(layer), 15)
		radar_buttons[layer].hide()
	radar.position = Vector2(845, 206)
	radar.size = Vector2(249, 184)
	radar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	radar.cell_selected.connect(select_radar_cell)
	radar.hide()
	add_child(radar)
	board.camera_changed.connect(sync_radar_camera)
	labels.radar_scale = label_at("0%  รถน้อย", Rect2(845, 389, 125, 27), 13, MUTED)
	labels.radar_max = label_at("หนาแน่น  100%", Rect2(969, 389, 125, 27), 13, MUTED)
	labels.radar_max.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	labels.radar_segment = label_at("", Rect2(845, 432, 249, 28), 19, INK, true)
	labels.radar_details = label_at("", Rect2(845, 469, 249, 111), 15, MUTED)
	labels.radar_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var legend := RichTextLabel.new()
	legend.position = Vector2(845, 380)
	legend.size = Vector2(249, 42)
	legend.bbcode_enabled = true
	legend.scroll_active = false
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_font_override("normal_font", font_regular)
	legend.add_theme_font_size_override("normal_font_size", 13)
	legend.add_theme_color_override("default_color", MUTED)
	add_child(legend)
	labels.radar_legend = legend
	for key in ["radar_scale", "radar_max", "radar_segment", "radar_details", "radar_legend"]:
		labels[key].hide()

func select_region(id: int) -> void:
	dragging = false
	message_timer = 0
	if not regions.has(id):
		regions[id] = settings.open_city(id)
	city = regions[id]
	radar.selected = Board.INVALID
	camera_drag = MOUSE_BUTTON_NONE
	board.set_hover(Board.INVALID, tool)
	board.set_city(city)
	board.clock = (city.day-1)*City.DAY_LENGTH + city.elapsed
	reset_view()
	for i in map_buttons.size():
		paint_button(map_buttons[i], i == id)
	labels.seed.text = "ผัง %d" % city.map_seed
	refresh()
	save_timer = 0.6

func cycle_speed() -> void:
	speed = 1 if speed == 4 else speed*2
	speed_button.text = "%d×" % speed

func setup_budget() -> void:
	budget.title = "บัญชีเมือง"
	budget.exclusive = true
	budget.get_ok_button().text = "ปิด"
	budget.get_ok_button().add_theme_font_override("font",font_regular)
	add_child(budget)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	budget.add_child(column)
	accounts.add_theme_font_override("font",font_regular)
	accounts.add_theme_font_size_override("font_size",17)
	column.add_child(accounts)
	loan_button.add_theme_font_override("font",font_bold)
	loan_button.pressed.connect(change_loan)
	column.add_child(loan_button)

func open_budget() -> void:
	update_accounts()
	budget.popup_centered(Vector2i(430,485))

func change_loan() -> void:
	if city.finance_loan():
		refresh()
		save_timer = 0.2

func update_accounts() -> void:
	var lines := PackedStringArray(["เงินในคลัง   ฿%d       ภาษี %d%%" % [city.funds,city.tax_rate],
		"ดอกเบี้ย ฿%d/วัน     สุทธิ ฿%d/วัน" % [2 if city.loan else 0,city.income()],
		"ผู้มีงานที่ผ่านโรงเรียน %d คน   ·   ป่วย %d คน" % [city.development.educated_workers,city.sick.size()*2],
		"จุดรอเก็บขยะ %d   ·   จัดรถแล้ว %d จุด" % [city.waste.size(),city.development.pickups.size()],
		"", "วัน       สุทธิ      รางวัลเติบโต      เงินปิดบัญชี"])
	for row: Dictionary in city.ledger:
		lines.append("%02d       ฿%d          ฿%d             ฿%d" % [row.day,row.net,row.grant,row.funds])
	if city.ledger.is_empty():
		lines.append("บัญชีแรกจะปิดเมื่อขึ้นวันที่ 2")
	accounts.text = "\n".join(lines)
	loan_button.text = "คืนเงินกู้ ฿50" if city.loan else "กู้ ฿50 · ดอกเบี้ย ฿2 ต่อวัน"
	loan_button.disabled = city.loan > 0 and city.funds < city.loan

func cycle_policy(area: int) -> void:
	city.policies[area] = (city.policies[area]+1)%City.POLICIES.size()
	city.reconnect()
	board.update_transport()
	refresh()
	save_timer = 0.2

func adjust_tax(amount: int) -> void:
	city.tax_rate = clampi(city.tax_rate+amount,6,16)
	city.development.demand_update(city)
	refresh()
	save_timer = 0.3

func select_group(id: int) -> void:
	group = id
	select_tool(Catalog.GROUPS[id][0])

func select_tool(key: String) -> void:
	if board.show_radar:
		toggle_traffic()
	if key not in Catalog.GROUPS[group]:
		for i in Catalog.GROUPS.size():
			if key in Catalog.GROUPS[i]:
				group = i
				break
	board.planning_view = group
	board.update_overlay()
	tool = key
	board.set_hover(board.hovered, key)
	dragging = false
	message_timer = 0.0
	update_sidebar()
	refresh()

func update_sidebar() -> void:
	var inspecting := board.show_radar
	labels.sidebar.text = "Radar เมือง" if inspecting else "บริหารเมือง"
	for i in tab_buttons.size():
		paint_button(tab_buttons[i], not inspecting and i == group)
	for key: String in tool_buttons:
		var index: int = Catalog.GROUPS[group].find(key)
		tool_buttons[key].visible = not inspecting and index >= 0
		tool_buttons[key].position.y = 162 + maxi(index, 0) * 35
		paint_button(tool_buttons[key], key == tool)
	for nodes: Array in demand_bars.values():
		for node: Control in nodes:
			node.visible = not inspecting and group == 1
	labels.demand.visible = not inspecting and group == 1
	for button in policy_buttons:
		button.visible = not inspecting and group == 3
	for node in tax_controls:
		node.visible = not inspecting and group != 0
	labels.controls.visible = not inspecting and group == 0
	for key in ["goal", "tip", "income"]:
		labels[key].visible = not inspecting
	progress.visible = not inspecting
	radar.visible = inspecting
	for key in ["radar_segment", "radar_details"]:
		labels[key].visible = inspecting
	update_radar_layers()
	traffic_button.position.y = 652 if inspecting else 412
	traffic_button.text = "กลับไปสร้างเมือง" if inspecting else "เปิด Radar"
	paint_button(traffic_button, inspecting)

func toggle_sound() -> void:
	sound_enabled = not sound_enabled
	sound_button.text = "เสียงเปิด" if sound_enabled else "ปิดเสียง"
	if not sound_enabled:
		audio.stop()
	settings.set_value("view","sound",sound_enabled)
	save_timer = 0.2

func toggle_traffic() -> void:
	board.show_radar = not board.show_radar
	radar.selected = Board.INVALID
	dragging = false
	update_sidebar()
	board.update_overlay()
	board.update_preview()
	sync_radar_camera()
	if not board.show_radar:
		board.draw_traffic_trace(Board.INVALID, [])
	refresh()

func select_radar_layer(layer: int) -> void:
	radar.layer = layer
	board.radar_layer = layer
	update_radar_layers()
	board.update_overlay()
	refresh_radar()
	update_hint()

func update_radar_layers() -> void:
	for layer: int in radar_buttons:
		radar_buttons[layer].visible = radar.visible
		paint_button(radar_buttons[layer], radar.layer == layer)
	var traffic := radar.layer == Radar.Layer.TRAFFIC
	labels.radar_scale.visible = radar.visible and traffic
	labels.radar_max.visible = radar.visible and traffic
	labels.radar_legend.visible = radar.visible and not traffic
	if labels.radar_legend.visible:
		labels.radar_legend.text = ("[color=#%s]●[/color] แหล่งจ่าย    [color=#%s]●[/color] สำรอง    [color=#%s]●[/color] เต็ม\n" +
			"[color=#%s]●[/color] แปลงขาด    [color=#%s]●[/color] ยังไม่ได้เชื่อมบริการ") % [
			Utility.SOURCE.darkened(0.32).to_html(false), Utility.AVAILABLE[radar.layer].darkened(0.25).to_html(false),
			Utility.FULL.darkened(0.21).to_html(false), Utility.MISSING.darkened(0.15).to_html(false), Utility.DISCONNECTED.to_html(false)]

func sync_radar_camera() -> void:
	if radar.visible:
		radar.view_corners = board.view_corners()
		radar.queue_redraw()

func select_radar_cell(cell: Vector2i) -> void:
	board.focus_on(cell)
	inspect_radar_cell(cell)

func inspect_radar_cell(cell: Vector2i) -> void:
	radar.selected = city.lot_owner(cell)
	refresh_radar()

func refresh_radar() -> void:
	radar.city = city
	radar.paths.clear()
	if radar.layer == Radar.Layer.TRAFFIC:
		refresh_traffic_details()
	else:
		refresh_utility_details()
		board.draw_utility_overlay(radar.selected)
	board.draw_traffic_trace(radar.selected, radar.paths)
	radar.queue_redraw()

func refresh_traffic_details() -> void:
	if not city.is_route(radar.selected):
		radar.selected = Board.INVALID
		labels.radar_segment.text = "เลือกช่วงถนน"
		labels.radar_details.text = "คลิกแผนที่ย่อเพื่อเลื่อนกล้อง\nคลิกถนนเพื่อดูเส้นทางที่ผ่าน"
	else:
		var counts := {"car": 0, "bus": 0, "truck": 0, "garbage": 0}
		for service: Dictionary in city.services:
			if counts.has(service.mode) and radar.selected in service.path:
				radar.paths.append(service)
				counts[service.mode] += int(service.vehicles)
		var cell := radar.selected
		var status := "ปิดทาง" if city.blocked.has(cell) else "%d%%" % city.density.get(cell, 0)
		labels.radar_segment.text = "ช่วง (%d, %d)   ·   %s" % [cell.x, cell.y, status]
		labels.radar_details.text = "รถที่จัดผ่านช่วงนี้ (คัน)\nรถยนต์ %d     รถเมล์ %d\nรถบรรทุก %d     รถเก็บขยะ %d" % [
			counts.car, counts.bus, counts.truck, counts.garbage]
		if not radar.paths.is_empty():
			labels.radar_details.text += "\n\nเส้นสีขาวแสดงเส้นทางที่ใช้ช่วงนี้"

func refresh_utility_details() -> void:
	var layer := radar.layer
	var cell := radar.selected
	var service_name: String = Utility.NAMES[layer]
	if not Utility.has_cell(city, cell, layer):
		radar.selected = Board.INVALID
		labels.radar_segment.text = "เลือกจุดตรวจ" + service_name
		labels.radar_details.text = "คลิกถนน แหล่งจ่าย หรือแปลง\nเพื่อดูกำลังของโครงข่าย"
		return
	labels.radar_segment.text = "%s  ·  (%d, %d)" % [service_name, cell.x, cell.y]
	var details := Utility.cell_status(city, cell, layer)
	var root := Utility.network(city, cell)
	if root != Utility.NONE:
		var capacity: Vector2i = city.development.capacity[root]
		var remaining: Vector2i = city.development.spare[root]
		details += "\n\nกำลังจ่ายทั้งโครงข่าย %d หน่วย\nใช้แล้ว %d หน่วย   ·   สำรอง %d หน่วย" % [
			capacity[layer], capacity[layer] - remaining[layer], remaining[layer]]
	labels.radar_details.text = details

func toggle_pause() -> void:
	paused = not paused
	pause_button.text = "เดินเวลาต่อ" if paused else "พักเวลา"

func refresh() -> void:
	labels.funds.text = "฿ %d" % city.funds
	labels.people.text = "%d คน" % city.population
	labels.jobs.text = "%d / %d" % [city.workers(), city.population]
	labels.day.text = "%02d" % city.day
	labels.income.text = "สุทธิ   ฿%d / วัน\nขนส่ง ฿%d   บริการ ฿%d / วัน" % [city.income(),city.operating_cost,city.development.upkeep]
	for i in policy_buttons.size():
		policy_buttons[i].text = "นโยบายเขต %d · %s" % [i+1,City.POLICIES[city.policies[i+1]]]
	tax_controls[1].text = "ภาษีเมือง  %d%%" % city.tax_rate
	for definition: Dictionary in Catalog.DEMAND_BARS:
		var demand: int = city.development.demand[definition.zone]
		var controls: Array = demand_bars[definition.zone]
		controls[1].value = demand
		controls[0].text = "%s  %d" % [definition.label, demand]
	var target: int = City.TARGETS[mini(city.milestone,City.TARGETS.size()-1)]
	progress.max_value = target
	progress.value = city.workers()
	labels.goal.text = "คนมีงาน   %d / %d" % [city.workers(),target] if city.milestone < City.TARGETS.size() else "ครบทุกเป้าหมาย · %d คนมีงาน" % city.workers()
	if budget.visible:
		update_accounts()
	var riders := city.ridership
	var peak := 0
	for level: int in city.density.values():
		peak = maxi(peak,level)
	labels.tip.text = "ผู้ใช้แต่ละวิธีเดินทาง (คน)\nเดิน %d   รถยนต์ %d   รถเมล์ %d   บิน %d\nถนนหนาแน่นสูงสุด %d%%" % [riders.walk,riders.car,riders.bus,riders.air,peak]
	if group != 0 and not board.show_radar:
		var pending := 0
		for kind: String in city.structures.values():
			if City.Development.GROW.has(kind):
				pending += 1
		labels.tip.text = "แปลงรอสร้าง %d   ·   มีปัญหา %d\nส่งสินค้าสำเร็จ %d คู่   ·   ฿%d / วัน\nชี้แปลงเพื่อดูน้ำ ไฟ และการเติบโต" % [pending,city.development.problems.size(),city.development.deliveries,4*city.development.deliveries]
	if board.show_radar:
		refresh_radar()
	update_hint()

func update_hint() -> void:
	if not city:
		return
	var lot := city.lot_owner(board.hovered)
	if save_failed:
		labels.hint.text = "บันทึกลงเครื่องไม่สำเร็จ เมืองยังเล่นต่อได้ในรอบนี้"
	elif board.show_radar:
		labels.hint.text = traffic_hint() if radar.layer == Radar.Layer.TRAFFIC else utility_hint(lot)
	elif message_timer > 0.0:
		labels.hint.text = message
	elif City.BOUNDS.has_point(board.hovered) and tool == "remove":
		var reason := city.problem(board.hovered,tool)
		labels.hint.text = reason if not reason.is_empty() else "คลิกเพื่อรื้อ  ·  รับคืน ฿%d" % city.refund(board.hovered)
	elif group == 3 and City.BOUNDS.has_point(board.hovered):
		var area: int = city.districts.get(board.hovered,0)
		var reason := city.problem(board.hovered,tool)
		var detail: String = "เขต %d · %s" % [area,City.POLICIES[city.policy_at(board.hovered)]] if area else Catalog.ITEMS[tool].hint
		labels.hint.text = reason + "  ·  " + detail if not reason.is_empty() else detail
	elif group != 0 and not board.show_radar and tool != "remove" and city.structures.has(lot):
		var reason := city.problem(board.hovered,tool)
		var status := city.development.lot_status(city,lot)
		labels.hint.text = reason + "  ·  " + status if not reason.is_empty() else status
	elif City.BOUNDS.has_point(board.hovered):
		var reason := city.problem(board.hovered, tool)
		var unit := " / แห่ง" if City.LOT_SIZES.has(tool) else " / ช่อง"
		labels.hint.text = reason if not reason.is_empty() else "%s  ·  ฿%d%s" % [Catalog.ITEMS[tool].hint,City.PRICE[tool],unit]
	else:
		labels.hint.text = Catalog.ITEMS[tool].hint

func traffic_hint() -> String:
	var cell := board.hovered
	if city.is_route(cell):
		var status := "ถนนปิดทาง" if city.blocked.has(cell) else "ความหนาแน่นถนน %d%%" % city.density.get(cell, 0)
		return status + "   ·   คลิกเพื่อดูเส้นทาง"
	if city.structures.get(cell) not in City.Development.HOMES:
		return "คลิกถนนบนกระดานหรือแผนที่ย่อเพื่อดูการเดินทาง"
	if not city.routes.has(cell):
		return "ยังเดินทางไปทำงานไม่ได้"
	var names := {"walk": "เดิน", "car": "รถยนต์", "bus": "รถเมล์", "air": "เครื่องบิน"}
	var parts := PackedStringArray()
	for mode: String in city.modes[cell]:
		if parts.is_empty() or parts[-1] != names[mode]:
			parts.append(names[mode])
	return "ไปที่ทำงาน %s   ·   %s" % [city.routes[cell][-1], " → ".join(parts)]

func utility_hint(cell: Vector2i) -> String:
	if Utility.has_cell(city, cell, radar.layer):
		return Utility.cell_status(city, cell, radar.layer) + "   ·   คลิกเพื่อดูโครงข่าย"
	return "คลิกถนน แหล่งจ่าย หรือแปลงเพื่อดูข้อมูล" + Utility.NAMES[radar.layer]

func _process(delta: float) -> void:
	if not paused:
		board.clock += delta*speed
		var revision := city.town_revision
		var day_before := city.day
		var milestone_before := city.milestone
		if city.advance(delta*speed):
			if city.town_revision != revision:
				board.rebuild_town()
			else:
				board.update_transport()
			if sound_enabled and city.day != day_before:
				var cue := "morning"
				if city.milestone > milestone_before:
					cue = "milestone"
				elif city.town_revision != revision:
					cue = "growth"
				audio.play_action(cue)
			refresh()
			save_timer = 0.0
	if camera_drag == MOUSE_BUTTON_NONE and not dragging:
		var axis := int(Input.is_physical_key_pressed(KEY_E)) - int(Input.is_physical_key_pressed(KEY_Q))
		if axis != 0:
			turn_camera(axis * delta * 1.55)
	board.activity.animate(board.clock)
	var local := get_local_mouse_position() - ORIGIN
	board.set_hover(board.cell_at(local) if camera_drag == MOUSE_BUTTON_NONE else Board.INVALID, tool)
	message_timer = maxf(0, message_timer - delta)
	update_hint()
	if save_timer >= 0:
		save_timer -= delta
		if save_timer <= 0:
			save_game()
			save_timer = -1

func place(cell: Vector2i, notify_failure := true) -> void:
	var reason := city.problem(cell, tool)
	if not reason.is_empty():
		message = reason
		message_timer = 0.9
		if sound_enabled and notify_failure:
			audio.play_action("blocked")
		return
	var workers_before := city.workers()
	if city.build(cell, tool):
		if sound_enabled:
			var cue: String = BUILD_SOUNDS.get(tool, "build")
			if City.Development.GROW.has(tool) or City.DISTRICT_BRUSH.has(tool):
				cue = "zone"
			audio.play_action("connect" if city.workers() > workers_before else cue)
		board.rebuild_town()
		message_timer = 0.0
		refresh()
		save_timer = 0.5

func turn_camera(amount: float) -> void:
	dragging = false
	board.orbit(amount)
	update_bearing()

func reset_view() -> void:
	dragging = false
	board.reset_camera()
	update_bearing()

func update_bearing() -> void:
	var heading := posmod(roundi(-rad_to_deg(board.angle)),360)
	var compass := ["N","NE","E","SE","S","SW","W","NW"]
	labels.bearing.text = "%s   %03d°" % [compass[roundi(heading/45.0) % 8],heading]

func _input(event: InputEvent) -> void:
	if not city:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_7:
			select_tool(Catalog.HOTKEYS[event.keycode - KEY_1])
		elif event.keycode == KEY_SPACE:
			toggle_pause()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R:
			reset_view()
	if event is InputEventMagnifyGesture:
		var local: Vector2 = event.position - ORIGIN
		if Rect2(Vector2.ZERO,board.size).has_point(local):
			dragging = false
			board.zoom_at(1.0/event.factor,local)
			get_viewport().set_input_as_handled()
	elif event is InputEventPanGesture:
		if Rect2(ORIGIN,board.size).has_point(event.position):
			dragging = false
			board.pan(-event.delta*12)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var local: Vector2 = event.position - ORIGIN
		var inside := Rect2(Vector2.ZERO,board.size).has_point(local)
		if event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed and inside:
				camera_drag = event.button_index
				dragging = false
			elif not event.pressed and camera_drag == event.button_index:
				camera_drag = MOUSE_BUTTON_NONE
			else:
				return
		elif inside and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			dragging = false
			board.zoom_at(pow(1.13, -event.factor if event.button_index == MOUSE_BUTTON_WHEEL_UP else event.factor),local)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			dragging = false
			if not event.pressed or not inside or camera_drag != MOUSE_BUTTON_NONE:
				return
			var cell := board.cell_at(local)
			if board.show_radar:
				inspect_radar_cell(cell)
				get_viewport().set_input_as_handled()
				return
			if City.BOUNDS.has_point(cell):
				place(cell)
				last_cell = cell
				dragging = tool in ["road", "bridge"] or City.Development.GROW.has(tool) or City.DISTRICT_BRUSH.has(tool)
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and camera_drag != MOUSE_BUTTON_NONE:
		var mask := MOUSE_BUTTON_MASK_RIGHT if camera_drag == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_MIDDLE
		if not (event.button_mask & mask):
			camera_drag = MOUSE_BUTTON_NONE
		elif camera_drag == MOUSE_BUTTON_MIDDLE or event.shift_pressed:
			board.pan(event.relative)
		else:
			turn_camera(-event.relative.x * 0.009)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging:
		var cell := board.cell_at(event.position-ORIGIN)
		if not City.BOUNDS.has_point(cell) or not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			dragging = false
			return
		# Fill each crossed cell even when the pointer moves faster than the frame rate.
		while last_cell != cell:
			var distance := cell - last_cell
			if absi(distance.x) >= absi(distance.y):
				last_cell.x += signi(distance.x)
			else:
				last_cell.y += signi(distance.y)
			place(last_cell, false)

func save_game() -> void:
	if playtest or not city:
		return
	save_failed = settings.write_game(save_file, city.region, regions) != OK

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dragging = false
		camera_drag = MOUSE_BUTTON_NONE
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
