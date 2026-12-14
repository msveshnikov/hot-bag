class_name Hud
extends Control
## Gameplay HUD in the concept/ui/hud.png style: money + rating, clock + timer, minimap, gauges, food meters,
## interaction prompt, toasts and banners.

var world: Node
var money_l: Label
var star_row: HBoxContainer
var rating_l: Label
var clock_l: Label
var obj_l: Label
var prompt: PanelContainer
var prompt_l: Label
var toasts: VBoxContainer
var banner_p: PanelContainer
var banner_t: Label
var banner_b: Label
var banner_time = 0.0
var bars = {}
var food_box: VBoxContainer
var minimap: Control
var speed_l: Label
var weather_l: Label
var _food_t = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	# top-left: money + rating
	var tl = UiKit.panel(Vector2(0, 0), Color(1, 1, 1, 0.92))
	tl.position = Vector2(18, 16)
	tl.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.CREAM, 0.94), UiKit.INK, 4, 22, 10))
	var tlv = UiKit.vbox(2)
	tl.add_child(tlv)
	money_l = UiKit.label("0", 34, Color("c98a00"))
	rating_l = UiKit.label("4.0", 24, UiKit.INK)
	var mr = UiKit.hbox(8)
	mr.add_child(Icon.make("coin", 30.0))
	mr.add_child(money_l)
	tlv.add_child(mr)
	var rr = UiKit.hbox(6)
	star_row = Icon.stars(4.0, 22.0)
	rr.add_child(star_row)
	rr.add_child(rating_l)
	tlv.add_child(rr)
	add_child(tl)
	# top-centre: clock + objective
	var tc = VBoxContainer.new()
	tc.custom_minimum_size = Vector2(840, 0)
	UiKit.place(tc, Control.PRESET_CENTER_TOP, Vector2(-420, 12))
	tc.alignment = BoxContainer.ALIGNMENT_BEGIN
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tc)
	var ch = HBoxContainer.new()
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_theme_constant_override("separation", 18)
	clock_l = UiKit.hud_label("08:00", 36)
	weather_l = UiKit.hud_label("", 26, Color("bfe3f5"))
	ch.add_child(clock_l)
	ch.add_child(weather_l)
	tc.add_child(ch)
	obj_l = UiKit.hud_label("", 22, Color("fff3c4"))
	obj_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tc.add_child(obj_l)
	toasts = VBoxContainer.new()
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	toasts.add_theme_constant_override("separation", 6)
	tc.add_child(toasts)
	# top-right: minimap
	minimap = Minimap.new()
	minimap.world = world
	minimap.custom_minimum_size = Vector2(232, 232)
	minimap.size = Vector2(232, 232)
	UiKit.place(minimap, Control.PRESET_TOP_RIGHT, Vector2(-250, 16))
	add_child(minimap)
	# bottom-left gauges
	var bl = UiKit.panel(Vector2(0, 0))
	bl.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.CREAM, 0.9), UiKit.INK, 4, 22, 12))
	UiKit.place(bl, Control.PRESET_BOTTOM_LEFT, Vector2(18, -24))
	var blv = UiKit.vbox(6)
	bl.add_child(blv)
	for k in [["battery", Game.loc("Заряд"), Color("3bd16a")], ["stamina", Game.loc("Силы"), Color("f6c945")], ["hunger", Game.loc("Сытость"), Color("ef8f3a")], ["phone", Game.loc("Телефон"), Color("7ec3e8")]]:
		var row = UiKit.hbox(8)
		var l = UiKit.label(k[1], 18)
		l.custom_minimum_size = Vector2(92, 0)
		row.add_child(l)
		var b = UiKit.bar(1.0, k[2], 150, 18)
		row.add_child(b)
		blv.add_child(row)
		bars[k[0]] = [row, b]
	speed_l = UiKit.label("", 18, Color("5d6670"))
	blv.add_child(speed_l)
	add_child(bl)
	# bottom-right: carried food
	food_box = VBoxContainer.new()
	food_box.custom_minimum_size = Vector2(310, 0)
	UiKit.place(food_box, Control.PRESET_BOTTOM_RIGHT, Vector2(-330, -30))
	food_box.alignment = BoxContainer.ALIGNMENT_END
	food_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(food_box)
	# prompt
	prompt = PanelContainer.new()
	prompt.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.TURQ, 0.95), UiKit.INK, 4, 20, 10))
	prompt.custom_minimum_size = Vector2(600, 0)
	UiKit.place(prompt, Control.PRESET_CENTER_BOTTOM, Vector2(-300, -150))
	prompt_l = UiKit.label("", 24, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER)
	prompt_l.add_theme_constant_override("outline_size", 6)
	prompt_l.add_theme_color_override("font_outline_color", UiKit.INK)
	prompt.add_child(prompt_l)
	prompt.visible = false
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)
	# banner
	banner_p = PanelContainer.new()
	banner_p.add_theme_stylebox_override("panel", UiKit.box(UiKit.SUN, UiKit.INK, 5, 26, 18))
	banner_p.custom_minimum_size = Vector2(760, 0)
	UiKit.place(banner_p, Control.PRESET_CENTER_TOP, Vector2(-380, 150))
	var bv = UiKit.vbox(6)
	banner_t = UiKit.title("", 38)
	banner_b = UiKit.label("", 24, UiKit.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(banner_t)
	bv.add_child(banner_b)
	banner_p.add_child(bv)
	banner_p.visible = false
	banner_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_p)
	if Game.is_tv:
		tl.position = Vector2(80, 45)
		UiKit.place(tc, Control.PRESET_CENTER_TOP, Vector2(-420, 45))
		UiKit.place(minimap, Control.PRESET_TOP_RIGHT, Vector2(-312, 45))
		UiKit.place(bl, Control.PRESET_BOTTOM_LEFT, Vector2(80, -45))
		UiKit.place(food_box, Control.PRESET_BOTTOM_RIGHT, Vector2(-390, -45))
		var controls = UiKit.hud_label(Game.loc("Назад — меню смены"), 23)
		controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		controls.custom_minimum_size = Vector2(440, 35)
		UiKit.place(controls, Control.PRESET_CENTER_BOTTOM, Vector2(-220, -80))
		add_child(controls)
	if Game.is_touch():
		UiKit.place(bl, Control.PRESET_TOP_LEFT, Vector2(18, 130))
		UiKit.place(food_box, Control.PRESET_TOP_LEFT, Vector2(18, 380))
		food_box.grow_vertical = Control.GROW_DIRECTION_END


func _process(delta: float) -> void:
	if world == null or not world.started:
		return
	visible = world.screens.top_name() in ["", "phone"] or true
	money_l.text = Game.money_text()
	var r = float(Game.state["rating"])
	rating_l.text = "%.1f" % r
	Icon.set_stars(star_row, r)
	rating_l.add_theme_color_override("font_color", UiKit.INK if r >= 3.0 else UiKit.CORAL)
	clock_l.text = Game.loc("День %d · %s") % [int(Game.state["day"]), world.daynight.clock_text()]
	var w = ""
	if world.daynight.rain > 0.4:
		w = Game.loc("дождь")
	elif world.daynight.heat > 0.5:
		w = Game.loc("жара")
	elif world.daynight.is_night():
		w = Game.loc("ночь")
	weather_l.text = w
	var tgt: Dictionary = world.gps_target
	var obj: String = world.story.objective()
	if not tgt.is_empty() and tgt.has("order"):
		var o: Dictionary = tgt["order"]
		var tl: float = world.orders.time_left(o)
		var tm = "%d:%02d" % [int(abs(tl)) / 60, int(abs(tl)) % 60]
		obj = ("» %s · %s %s" % [tgt["label"], Game.loc("опоздание") if tl < 0 else Game.loc("осталось"), tm])
		if tgt["kind"] == "door" and int(o["floor"]) > 0:
			obj += Game.loc(" · этаж %d") % int(o["floor"])
	obj_l.text = obj
	var p: Player = world.player
	var cv: String = world.current_vehicle()
	var show_bat: bool = cv != "" and Game.is_electric(cv)
	bars["battery"][0].visible = show_bat
	bars["battery"][1].value = world.battery / 100.0
	bars["stamina"][1].value = p.stamina / 100.0
	bars["hunger"][1].value = 1.0 - p.hunger / 100.0
	bars["phone"][1].value = p.phone / 100.0
	speed_l.text = Game.loc("%d км/ч%s") % [int(abs(p.speed) * 3.6), Game.loc("  · прокол!") if world.events.flat else ""]
	# prompt
	var f: Dictionary = world.focus
	if not f.is_empty() and world.ui_free():
		prompt.visible = true
		var key = "E" if f.get("kind", "") != "vehicle" else "F"
		if Game.is_tv:
			prompt_l.text = "OK — " + String(f["text"]).replace(" (F)", "").split("  ·  L")[0]
		else:
			prompt_l.text = (Game.loc("Нажми ") + key + " — " if not Game.is_touch() else "") + String(f["text"])
	else:
		prompt.visible = false
	banner_time -= delta
	if banner_time <= 0.0:
		banner_p.visible = false
	_food_t -= delta
	if _food_t <= 0.0:
		_food_t = 0.25
		_update_food()


func refresh_orders() -> void:
	_food_t = 0.0


var _food_sig = ""


## Order cards: rebuilt only when something shown on them changes (not 4 times a second regardless) —
## fewer controls, text buffers and canvas items created and destroyed over a long shift.
func _update_food() -> void:
	var sig = ""
	for o in world.orders.active:
		sig += "%s|%s|%d|%d|%d|%d|%s;" % [o["item"][1], o["state"], int(o["condition"]) / 4, int(o["temp"]) / 4,
			int(o["wet"]) if o["wet"] > 10.0 else 0, int(o["cook_left"]) if o["cook_left"] > 0.5 else -1, o["item"][2]]
	if sig == _food_sig:
		return
	_food_sig = sig
	for c in food_box.get_children():
		c.queue_free()
	for o in world.orders.active:
		var pnl = PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.CREAM, 0.92), UiKit.INK, 4, 18, 10))
		var v = UiKit.vbox(4)
		pnl.add_child(v)
		var st = {"to_restaurant": Game.loc("едем в ресторан"), "waiting": Game.loc("готовится"), "carrying": Game.loc("в сумке")}.get(o["state"], "")
		v.add_child(UiKit.label("%s · %s" % [o["item"][1], st], 20))
		if o["state"] == "carrying":
			var row = UiKit.hbox(6)
			row.add_child(UiKit.label(Game.loc("Целость"), 16))
			row.add_child(UiKit.bar(o["condition"] / 100.0, Color("8fd3b0") if o["condition"] > 60 else UiKit.CORAL, 110, 14))
			v.add_child(row)
			var k: String = o["item"][2]
			if k in ["hot", "frozen", "cold", "drink_hot"]:
				var row2 = UiKit.hbox(6)
				row2.add_child(UiKit.label(Game.loc("Горячее") if k in ["hot", "drink_hot"] else Game.loc("Холод"), 16))
				row2.add_child(UiKit.bar(o["temp"] / 100.0, Color("ef6a5b") if k in ["hot", "drink_hot"] else Color("7ec3e8"), 110, 14))
				v.add_child(row2)
			if o["wet"] > 10.0:
				v.add_child(UiKit.label(Game.loc("Промокло: %d%%") % int(o["wet"]), 16, Color("3f7fc9")))
		elif o["state"] == "waiting" or o["state"] == "to_restaurant":
			if o["cook_left"] > 0.5:
				v.add_child(UiKit.label(Game.loc("Кухня: ещё %d с") % int(o["cook_left"]), 16, Color("5d6670")))
			else:
				v.add_child(UiKit.label(Game.loc("Готово, забирай!"), 16, Color("17807b")))
		food_box.add_child(pnl)


func toast(text: String, secs = 2.5) -> void:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color(0.13, 0.14, 0.2, 0.86), UiKit.TURQ, 3, 16, 8))
	var l = UiKit.label(text, 22, UiKit.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.add_child(p)
	while toasts.get_child_count() > 3:
		toasts.get_child(0).queue_free()
		toasts.remove_child(toasts.get_child(0))
	var tw = p.create_tween()
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func banner(title: String, text: String) -> void:
	banner_t.text = title
	banner_b.text = text
	banner_p.visible = true
	banner_time = 4.5
	banner_p.modulate.a = 1.0
	Sfx.play("notify", 0.5)


class Minimap:
	extends Control
	var world: Node
	var span = 110.0   # metres shown edge to edge
	var _frame: StyleBoxFlat

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if world == null or world.level == null or world.level.map_tex == null:
			return
		var sz = size
		if _frame == null:
			_frame = UiKit.box(Color(UiKit.CREAM, 0.95), UiKit.INK, 4, 26, 0)
		draw_style_box(_frame, Rect2(Vector2.ZERO, sz))
		var lv: Level = world.level
		var mr: Rect2 = lv.map_rect
		var tex: Texture2D = lv.map_tex
		var pp: Vector3 = world.player.global_position
		var ts = Vector2(tex.get_width(), tex.get_height())
		var ppx = Vector2((pp.x - mr.position.x) / mr.size.x, (pp.z - mr.position.y) / mr.size.y) * ts
		var half = span / mr.size.x * ts.x * 0.5
		var src = Rect2(ppx - Vector2(half, half), Vector2(half, half) * 2.0)
		var inner = Rect2(Vector2(8, 8), sz - Vector2(16, 16))
		draw_texture_rect_region(tex, inner, src)
		var to_ui = func(p: Vector3) -> Vector2:
			var t = Vector2((p.x - mr.position.x) / mr.size.x, (p.z - mr.position.y) / mr.size.y) * ts
			return inner.position + (t - src.position) / src.size * inner.size
		var path: PackedVector3Array = world.gps_path()
		if path.size() > 1:
			var pts = PackedVector2Array()
			for q in path:
				pts.append(to_ui.call(q))
			draw_polyline(pts, Color(0.15, 0.85, 0.45), 4.0, true)
		var tgt: Dictionary = world.gps_target
		if not tgt.is_empty():
			var tp: Vector2 = to_ui.call(tgt["pos"])
			tp = tp.clamp(inner.position + Vector2(6, 6), inner.end - Vector2(6, 6))
			draw_circle(tp, 8.0, Color("ef6a5b"))
			draw_arc(tp, 8.0, 0, TAU, 16, UiKit.INK, 2.0)
		var c: Vector2 = to_ui.call(pp)
		var h: float = world.player.heading
		var f = Vector2(sin(h), cos(h))
		var r = Vector2(-f.y, f.x)
		var tri = PackedVector2Array([c + f * 11.0, c - f * 7.0 + r * 7.0, c - f * 7.0 - r * 7.0])
		draw_colored_polygon(tri, UiKit.TURQ)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), UiKit.INK, 2.0)
		draw_string(get_theme_default_font(), Vector2(sz.x * 0.5 - 6, 26), Game.loc("С"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.INK)
