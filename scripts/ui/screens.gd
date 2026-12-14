class_name Screens
extends Control
## Modal screens built in code from UiKit: phone app, dialogues, kitchen wait, door + stairs, shops, summary, pause.

var world: Node
var stack: Array = []        # [{name, node}]
var _phone_tab = "orders"
var phone_body: ScrollContainer   # the scrolling list of the open phone tab


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if not Game.is_tv or not world.started or not event.is_action_pressed("tv_back"):
		return
	get_viewport().set_input_as_handled()
	match top_name():
		"":
			open_pause()
		"pause":
			_save_and_return_to_title()
		_:
			close_top()


func _save_and_return_to_title() -> void:
	Game.save_game()
	get_tree().paused = false
	world.to_menu()


func top_name() -> String:
	return "" if stack.is_empty() else stack[stack.size() - 1]["name"]


func push(name: String, node: Control, pause = false) -> void:
	if Game.is_tv and not stack.is_empty():
		stack.back()["focus"] = get_viewport().gui_get_focus_owner()
		stack.back()["node"].hide()
	add_child(node)
	stack.append({"name": name, "node": node, "pause": pause})
	if Game.is_tv:
		UiKit.focus_first.call_deferred(node)
	world.release_mouse()
	if pause:
		get_tree().paused = true
	if Game.is_touch() and world.touch:
		world.touch.release_all()


func close_top() -> void:
	if stack.is_empty():
		return
	var s: Dictionary = stack.pop_back()
	if Game.is_tv:
		s["node"].hide()
	s["node"].queue_free()
	if s["pause"]:
		var still = false
		for x in stack:
			still = still or x["pause"]
		get_tree().paused = still
	if stack.is_empty():
		world._capture_mouse()
	elif Game.is_tv:
		var previous: Dictionary = stack.back()
		previous["node"].show()
		var focus = previous.get("focus")
		if is_instance_valid(focus) and focus.is_visible_in_tree():
			focus.grab_focus()
		else:
			UiKit.focus_first.call_deferred(previous["node"])


func close_all() -> void:
	while not stack.is_empty():
		close_top()


func close_named(name: String) -> void:
	if Game.is_tv and top_name() == name:
		close_top()
		return
	for i in range(stack.size() - 1, -1, -1):
		if stack[i]["name"] == name:
			stack[i]["node"].queue_free()
			stack.remove_at(i)
	if stack.is_empty():
		get_tree().paused = false
		world._capture_mouse()


func _modal(min_size: Vector2, bg = UiKit.CREAM, dim = 0.45) -> Array:
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	if dim > 0.0:
		UiKit.dim(root, dim)
	var p = UiKit.panel(min_size, bg)
	UiKit.center(root, p)
	var v = UiKit.vbox(12)
	p.add_child(v)
	return [root, v, p]


# ---------------------------------------------------------------- dialogue
func open_dialog(who: String, text: String, options: Array) -> void:
	var m = _modal(Vector2(820, 0), UiKit.CREAM, 0.25)
	var v: VBoxContainer = m[1]
	var head = UiKit.label(who, 30, UiKit.TURQ_D)
	v.add_child(head)
	var t = UiKit.label(Game.control_hint(text), 25, UiKit.INK, true)
	t.custom_minimum_size = Vector2(760, 0)
	v.add_child(t)
	var first: Button
	for opt in options:
		var cb: Callable = opt[1]
		var b = UiKit.button(opt[0], func():
			close_named("dialog")
			cb.call(), 760)
		v.add_child(b)
		if first == null:
			first = b
	push("dialog", m[0])
	if first:
		first.grab_focus.call_deferred()


# ---------------------------------------------------------------- phone app «Хоп!»
func open_phone(tab = "") -> void:
	# a refresh (new offer, «Скрыть») keeps the list where the player scrolled it; another tab starts at the top
	var keep_scroll = 0
	var previous_focus = get_viewport().gui_get_focus_owner() as Button
	var focus_text = previous_focus.text if is_instance_valid(previous_focus) and top_name() == "phone" else ""
	if (tab == "" or tab == _phone_tab) and is_instance_valid(phone_body) and top_name() == "phone":
		keep_scroll = phone_body.scroll_vertical
	if tab != "":
		_phone_tab = tab
	close_named("phone")
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var phone = PanelContainer.new()
	phone.add_theme_stylebox_override("panel", UiKit.box(Color("2f2a33"), UiKit.INK, 6, 46, 18))
	phone.custom_minimum_size = Vector2(560, 800 if Game.is_tv else 830)
	UiKit.place(phone, Control.PRESET_CENTER_RIGHT, Vector2(-640, -400) if Game.is_tv else Vector2(-600, -415))
	root.add_child(phone)
	var screen = PanelContainer.new()
	screen.add_theme_stylebox_override("panel", UiKit.box(UiKit.CREAM, Color("2f2a33"), 0, 32, 14))
	phone.add_child(screen)
	var v = UiKit.vbox(10)
	screen.add_child(v)
	var head = UiKit.hbox(10)
	var logo = UiKit.label(Game.loc("Хоп!"), 40, UiKit.TURQ_D)
	head.add_child(logo)
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(UiKit.label(Game.loc("рейтинг %.1f · тел. %d%%") % [Game.state["rating"], int(world.player.phone)], 20))
	v.add_child(head)
	var tabs = UiKit.hbox(6)
	for tb in [["orders", Game.loc("Заказы")], ["active", Game.loc("Мои")], ["map", Game.loc("Карта")], ["profile", Game.loc("Профиль")]]:
		var id: String = tb[0]
		var b = UiKit.button(tb[1], func(): open_phone(id), 118, UiKit.TURQ if _phone_tab == id else Color("e8dcc4"))
		b.custom_minimum_size = Vector2(118, 46)
		b.add_theme_font_size_override("font_size", 20)
		tabs.add_child(b)
	v.add_child(tabs)
	var body = ScrollContainer.new()
	body.custom_minimum_size = Vector2(520, 565 if Game.is_tv else 600)
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.follow_focus = true     # keyboard / gamepad focus on a lower card scrolls it into view
	v.add_child(body)
	phone_body = body
	var list = UiKit.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(list)
	match _phone_tab:
		"orders":
			_phone_orders(list)
		"active":
			_phone_active(list)
		"map":
			_phone_map(list)
		"profile":
			_phone_profile(list)
	var close = UiKit.button(Game.loc("Закрыть") if Game.is_tv else Game.loc("Закрыть (Tab)"), func(): close_named("phone"), 520, Color("e8dcc4"))
	v.add_child(close)
	push("phone", root)
	if Game.is_tv and focus_text != "":
		for button in root.find_children("*", "Button", true, false):
			if button.text == focus_text and not button.disabled:
				button.grab_focus.call_deferred()
				break
	elif keep_scroll > 0:
		(func(): if is_instance_valid(body): body.scroll_vertical = keep_scroll).call_deferred()
	if not world.orders.changed.is_connected(_phone_refresh):
		world.orders.changed.connect(_phone_refresh)


func _phone_refresh() -> void:
	if top_name() == "phone" and _phone_tab in ["orders", "active"]:
		open_phone()


func _card(bg = Color("ffffff")) -> Array:
	var c = PanelContainer.new()
	c.add_theme_stylebox_override("panel", UiKit.box(bg, UiKit.INK, 3, 18, 12))
	var v = UiKit.vbox(4)
	c.add_child(v)
	return [c, v]


const TRAIT_NOTE = {"polite": "", "capricious": "привередливый клиент!", "no_call": "просит НЕ звонить",
	"leave_at_door": "просит оставить у двери"}
const FOOD_ICON = {"pizza": "🍕", "burger": "🍔", "drink": "🥤", "sushi": "🍣", "coffee": "☕", "icecream": "🍦",
	"cake": "🎂", "lunch": "📦"}


func _phone_orders(list: VBoxContainer) -> void:
	var offers: Array = world.orders.offers
	if world.player.phone <= 0.0:
		list.add_child(UiKit.label(Game.loc("Телефон разряжен."), 24, UiKit.CORAL, true))
		return
	if offers.is_empty():
		list.add_child(UiKit.label(Game.loc("Новых заказов пока нет. Они приходят каждые 10–20 секунд — с уведомлением."), 22, UiKit.INK, true))
		if not world.story.offers_allowed() and world.story.step() == 0:
			list.add_child(UiKit.label(Game.loc("Сначала поговори с наставником Михалычем."), 22, Color("5d6670"), true))
	for o in offers:
		var c = _card(Color("fffdf6") if o.get("quest", "") == "" else Color("fff1c2"))
		var v: VBoxContainer = c[1]
		var row = UiKit.hbox(8)
		row.add_child(UiKit.label(o["rest_name"], 22, UiKit.TURQ_D))
		var sp = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
		row.add_child(UiKit.label(Game.loc("%d мон.") % int(round(o["pay"])), 26, Color("c98a00")))
		v.add_child(row)
		v.add_child(UiKit.label("%s  »  %s" % [o["item"][1], o["door"]["label"]], 20, UiKit.INK, true))
		var info = Game.loc("%d м · %d:%02d на доставку · этаж %d · риск: %s") % [int(o["dist"]), int(o["limit"]) / 60, int(o["limit"]) % 60, int(o["floor"]), o["risk"]]
		v.add_child(UiKit.label(info, 17, Color("5d6670"), true))
		var note: String = Game.loc(TRAIT_NOTE.get(o["customer"].get("trait", "polite"), ""))
		if o["customer"].get("id", "") != "":
			note = Game.loc("Постоянный клиент: %s  %s") % [o["customer"]["name"], note]
		if o.get("quest", "") != "":
			note = Game.loc("КВЕСТ: ") + Game.orders_data["quests"][o["quest"]]["title"] + (Game.loc("  (нужен багажник)") if o.get("needs", "") == "rack" else "")
		if note != "":
			v.add_child(UiKit.label(note, 17, UiKit.CORAL, true))
		if o["expires"] < 900:
			v.add_child(UiKit.label(Game.loc("Исчезнет через %d с") % int(o["expires"]), 16, Color("8f8a80")))
		var br = UiKit.hbox(8)
		var od: Dictionary = o
		br.add_child(UiKit.button(Game.loc("Принять"), func():
			if world.orders.accept(od):
				open_phone("active"), 250, Color("3bd16a")))
		br.add_child(UiKit.button(Game.loc("Скрыть"), func(): world.orders.decline(od); open_phone(), 200, Color("e8dcc4")))
		v.add_child(br)
		list.add_child(c[0])


func _phone_active(list: VBoxContainer) -> void:
	if world.orders.active.is_empty():
		list.add_child(UiKit.label(Game.loc("Активных заказов нет. Загляни во вкладку «Заказы»."), 22, UiKit.INK, true))
	for o in world.orders.active:
		var c = _card()
		var v: VBoxContainer = c[1]
		v.add_child(UiKit.label("%s — %s" % [o["item"][1], o["rest_name"]], 22, UiKit.TURQ_D, true))
		v.add_child(UiKit.label(Game.loc("Клиент: %s · %s · этаж %d") % [o["customer"].get("name", ""), o["door"]["label"], int(o["floor"])], 19, UiKit.INK, true))
		var tl: float = world.orders.time_left(o)
		var st = {"to_restaurant": Game.loc("Едь в ресторан"), "waiting": Game.loc("Кухня готовит"), "carrying": Game.loc("Вези клиенту")}.get(o["state"], "")
		v.add_child(UiKit.label(Game.loc("%s · %s %d:%02d · оплата %d мон.") % [st, Game.loc("осталось") if tl >= 0 else Game.loc("опоздание"), int(abs(tl)) / 60, int(abs(tl)) % 60, int(o["pay"])], 18, Color("5d6670"), true))
		var note: String = Game.loc(TRAIT_NOTE.get(o["customer"].get("trait", "polite"), ""))
		if note != "":
			v.add_child(UiKit.label(note, 17, UiKit.CORAL))
		var br = UiKit.hbox(8)
		var od: Dictionary = o
		if o["state"] == "carrying":
			br.add_child(UiKit.button(Game.loc("Позвонить"), func(): close_named("phone"); world.call_customer(), 220, UiKit.TURQ))
		br.add_child(UiKit.button(Game.loc("Отменить"), func():
			world.orders.cancel(od, Game.loc("отказ курьера"))
			open_phone("active"), 200, UiKit.CORAL))
		v.add_child(br)
		list.add_child(c[0])


func _phone_map(list: VBoxContainer) -> void:
	var mp = PhoneMap.new()
	mp.world = world
	mp.custom_minimum_size = Vector2(510, 560)
	list.add_child(mp)
	var legend = Game.loc("Зелёная линия — твой маршрут. Красная точка — цель.")
	if not world.events.roadblock_nodes.is_empty():
		legend += Game.loc(" Красный крест — перекрытие: GPS ведёт в объезд.")
	list.add_child(UiKit.label(legend, 18, Color("5d6670"), true))


func _phone_profile(list: VBoxContainer) -> void:
	var s: Dictionary = Game.state["stats"]
	list.add_child(UiKit.label(world.story.chapter_title(), 26, UiKit.TURQ_D, true))
	list.add_child(UiKit.label(world.story.objective(), 20, UiKit.INK, true))
	list.add_child(UiKit.label(Game.loc("Рейтинг: %.2f из 5   (ниже 3,0 — предупреждение, ниже 2,5 — блокировка)") % Game.state["rating"], 19, UiKit.INK, true))
	var r = Game.rank()
	list.add_child(UiKit.label(Game.loc("Звание: %s") % Game.rank_title(), 24, UiKit.TURQ_D, true))
	list.add_child(UiKit.bar(Game.rank_progress(), UiKit.SUN, 480, 16))
	if r < Game.RANKS.size() - 1:
		list.add_child(UiKit.label(Game.loc("Опыт %d / %d до «%s»: %s") % [int(Game.state.get("xp", 0)), int(Game.ui_ranks[r + 1]["xp"]), Game.ui_ranks[r + 1]["title"], Game.ui_ranks[r + 1]["perk"]], 17, Color("5d6670"), true))
	else:
		list.add_child(UiKit.label(Game.loc("Высшее звание! Опыт: %d") % int(Game.state.get("xp", 0)), 17, Color("5d6670"), true))
	list.add_child(UiKit.label(Game.loc("Доставлено: %d · опозданий: %d · чаевые: %d · штрафы: %d · падения: %d") % [int(s["delivered"]), int(s["late"]), int(s["tips"]), int(s["fines"]), int(s["falls"])], 18, Color("5d6670"), true))
	list.add_child(UiKit.label(Game.loc("Задания дня"), 24, UiKit.TURQ_D))
	for t in Game.state["daily"]:
		list.add_child(UiKit.label("%s %s — %d/%d (+%d)" % [Game.loc("[готово]") if t["done"] else "•", Game.task_text(t, t in Game.state.get("weekly", [])), min(int(t["have"]), int(t["goal"])), int(t["goal"]), int(t["reward"])], 19, UiKit.INK if not t["done"] else Color("17807b"), true))
	list.add_child(UiKit.label(Game.loc("Задания недели (неделя %d)") % (world.story.week() + 1), 24, UiKit.TURQ_D))
	for t in Game.state.get("weekly", []):
		list.add_child(UiKit.label("%s %s — %d/%d (+%d)" % [Game.loc("[готово]") if t["done"] else "•", Game.task_text(t, t in Game.state.get("weekly", [])), min(int(t["have"]), int(t["goal"])), int(t["goal"]), int(t["reward"])], 19, UiKit.INK if not t["done"] else Color("17807b"), true))
	var ks: Array = Game.state.get("keepsakes", [])
	list.add_child(UiKit.label(Game.loc("Подарки для ресторана: %d / %d") % [ks.size(), Game.KEEPSAKES.size()], 24, UiKit.TURQ_D))
	if ks.is_empty():
		list.add_child(UiKit.label(Game.loc("Постоянные клиенты дарят их за выполненные квесты. Каждый подарок — +6 монет в день, когда ресторан откроется."), 17, Color("5d6670"), true))
	for q in ks:
		list.add_child(UiKit.label("• %s — %s" % Game.ui_keepsakes[q], 17, UiKit.INK, true))
	list.add_child(UiKit.label(Game.loc("Сумка: перекус %d · энергетик %d · павербанк %d · ремкомплект %d") % [Game.item_count("snack"), Game.item_count("energy_drink"), Game.item_count("powerbank"), Game.item_count("repair_kit")], 18, UiKit.INK, true))
	list.add_child(UiKit.button(Game.loc("Использовать предмет") if Game.is_tv else Game.loc("Использовать предмет (X)"), func(): close_named("phone"); quick_item(), 480))


class PhoneMap:
	extends Control
	var world: Node

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var lv: Level = world.level
		if lv.map_tex == null:
			return
		var r = Rect2(Vector2.ZERO, size)
		var ts = Vector2(lv.map_tex.get_width(), lv.map_tex.get_height())
		var k: float = min(r.size.x / ts.x, r.size.y / ts.y)
		var dr = Rect2(Vector2.ZERO, ts * k)
		draw_texture_rect(lv.map_tex, dr, false)
		var mr: Rect2 = lv.map_rect
		var f = func(p: Vector3) -> Vector2:
			return Vector2((p.x - mr.position.x) / mr.size.x, (p.z - mr.position.y) / mr.size.y) * dr.size
		if not world.events.roadblock_nodes.is_empty():
			# road works / closures (ТЗ §7: traffic map in the app) - red hatched box
			var rr2: Rect2 = world.events.roadblock_rect
			var p0: Vector2 = f.call(Vector3(rr2.position.x, 0, rr2.position.y))
			var p1: Vector2 = f.call(Vector3(rr2.end.x, 0, rr2.end.y))
			var box = Rect2(p0, p1 - p0).abs().grow(5.0)
			draw_rect(box, Color(0.93, 0.25, 0.2, 0.45))
			draw_rect(box, Color(0.85, 0.15, 0.1), false, 3.0)
			draw_line(box.position, box.end, Color(0.85, 0.15, 0.1), 3.0)
			draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), Color(0.85, 0.15, 0.1), 3.0)
		var path: PackedVector3Array = world.gps_path()
		if path.size() > 1:
			var pts = PackedVector2Array()
			for q in path:
				pts.append(f.call(q))
			draw_polyline(pts, Color(0.15, 0.85, 0.45), 4.0, true)
		for k2 in Game.orders_data["restaurants"].keys():
			var rr: Dictionary = Game.orders_data["restaurants"][k2]
			draw_circle(f.call(Vector3(rr["pickup"][0], 0, rr["pickup"][2])), 6.0, UiKit.SUN)
		draw_circle(f.call(world.people.mentor.position), 6.0, UiKit.TURQ)
		var tgt: Dictionary = world.gps_target
		if not tgt.is_empty():
			draw_circle(f.call(tgt["pos"]), 9.0, UiKit.CORAL)
		var c: Vector2 = f.call(world.player.global_position)
		draw_circle(c, 8.0, UiKit.TURQ_D)
		draw_arc(c, 8.0, 0, TAU, 16, Color.WHITE, 2.0)


# ---------------------------------------------------------------- kitchen wait
func open_wait(o: Dictionary) -> void:
	var m = _modal(Vector2(640, 0), UiKit.CREAM, 0.2)
	var v: VBoxContainer = m[1]
	v.add_child(UiKit.label(o["rest_name"], 30, UiKit.TURQ_D))
	var txt = Game.loc("Повар: «Ещё чуть-чуть! Ваш %s почти готов».") % o["item"][1]
	if o["flags"].get("delay"):
		txt = Game.loc("Повар машет руками: «Завал на кухне! Ещё пару минут!» Можно подождать, отменить или взять второй заказ рядом.")
	v.add_child(UiKit.label(txt, 22, UiKit.INK, true))
	var bar = UiKit.bar(0.0, UiKit.TURQ, 560, 26)
	v.add_child(bar)
	var take = UiKit.button(Game.loc("Забрать заказ"), func():
		close_named("wait")
		world.take_when_ready(o), 560, Color("3bd16a"))
	take.disabled = true
	v.add_child(take)
	v.add_child(UiKit.button(Game.loc("Отойти (заказ подождёт)"), func(): o["state"] = "to_restaurant"; close_named("wait"), 560, Color("e8dcc4")))
	v.add_child(UiKit.button(Game.loc("Отменить заказ"), func():
		close_named("wait")
		world.orders.cancel(o, Game.loc("долго готовили")), 560, UiKit.CORAL))
	var total: float = max(1.0, float(o["cook_left"]))
	var tw = m[0].create_tween().set_loops()
	tw.tween_callback(func():
		if not is_instance_valid(bar):
			return
		bar.value = 1.0 - float(o["cook_left"]) / total
		take.disabled = float(o["cook_left"]) > 0.5
		if not take.disabled and take.text == Game.loc("Забрать заказ"):
			take.text = Game.loc("Готово! Забрать заказ")
			Sfx.play("notify", 0.6)
			take.grab_focus()).set_delay(0.2)
	push("wait", m[0])


# ---------------------------------------------------------------- door, stairs, customer
func open_door(o: Dictionary, door: Dictionary) -> void:
	var m = _modal(Vector2(700, 0), UiKit.CREAM, 0.2)
	var v: VBoxContainer = m[1]
	var cust: Dictionary = o["customer"]
	v.add_child(UiKit.label("%s, %s" % [door["label"], Game.loc("этаж %d") % int(o["floor"])], 26, UiKit.TURQ_D, true))
	v.add_child(UiKit.label(Game.loc("Клиент: %s. %s") % [cust.get("name", ""), Game.loc(TRAIT_NOTE.get(cust.get("trait", "polite"), ""))], 21, UiKit.INK, true))
	var tower = door.get("kind", "house") == "tower"
	if door["lift"] == false:
		v.add_child(UiKit.label(Game.loc("Лифта нет — пешком на %d этаж.") % int(o["floor"]), 19, Color("5d6670")))
	elif tower:
		v.add_child(UiKit.label(Game.loc("Бизнес-башня: лифты, на входе охрана%s.") % (Game.loc(" (у тебя пропуск)") if Game.state.get("pass", false) else ""), 19, Color("5d6670")))
	else:
		v.add_child(UiKit.label(Game.loc("В доме есть лифт. Если работает..."), 19, Color("5d6670")))
	var state = {"waited": 0.0}
	var info = UiKit.label("", 21, UiKit.CORAL, true)
	v.add_child(info)
	var od = o
	v.add_child(UiKit.button(Game.loc("Пройти через турникет") if tower else Game.loc("Позвонить в домофон"), func():
		if tower:
			close_named("door")
			_tower_entry(od, door)
			return
		Sfx.play("intercom")
		world.player._play("ring_intercom", true)
		if od["flags"].get("intercom") and not od["flags"].get("intercom_fixed"):
			info.text = Game.control_hint(Game.loc("Домофон молчит — сломан. Позвони клиенту (C), он откроет."))
			return
		if od["flags"].get("no_answer") and not od["flags"].get("answered"):
			info.text = Game.loc("Никто не отвечает... Позвони клиенту или подожди.")
			return
		close_named("door")
		_go_up(od, door), 640, UiKit.SUN))
	v.add_child(UiKit.button(Game.loc("Позвонить клиенту"), func():
		close_named("door")
		world.call_customer(), 640, UiKit.TURQ))
	var leave = UiKit.button(Game.loc("Оставить у двери"), func():
		close_named("door")
		_deliver(od, "door"), 640, Color("e8dcc4"))
	leave.disabled = cust.get("trait", "") != "leave_at_door" and not od["flags"].get("waited_long", false)
	v.add_child(leave)
	v.add_child(UiKit.button(Game.loc("Отойти"), func(): close_named("door"), 640, Color("e8dcc4")))
	var tw = m[0].create_tween().set_loops()
	tw.tween_callback(func():
		state["waited"] += 1.0
		if od["flags"].get("no_answer") and state["waited"] >= 8.0 and not od["flags"].get("answered"):
			od["flags"]["answered"] = true
			info.text = Game.loc("Щёлк! Дверь подъезда открылась — кто-то выходил. Можно подниматься.")
		if state["waited"] >= 20.0:
			od["flags"]["waited_long"] = true
			if is_instance_valid(leave):
				leave.disabled = false).set_delay(1.0)
	push("door", m[0])


## Business towers: the guard checks couriers without a pass; lifts take you up.
func _tower_entry(o: Dictionary, door: Dictionary) -> void:
	var cust: Dictionary = o["customer"]
	if cust.get("id", "") == "viktor":
		_customer(o)   # the guard himself is the customer
		return
	if Game.state.get("pass", false) or o["flags"].get("guard_ok", false):
		Sfx.play("ui")
		_go_up(o, door)
		return
	world.people_guard_look()
	open_dialog(Game.loc("Охранник"), Game.loc("— Стоп-стоп! Курьерам без пропуска наверх нельзя. Или клиент спускается, или звонит на пост."), [
		[Game.loc("Позвонить клиенту: пусть закажет пропуск"), func():
			o["flags"]["called"] = true
			Sfx.play("ring")
			o["elapsed"] = float(o["elapsed"]) + 20.0
			o["flags"]["guard_ok"] = true
			world.toast(Game.loc("Клиент позвонил на пост. Охранник кивает: проходи! (−20 с)"), 2.5)
			_go_up(o, door)],
		[Game.loc("Оставить на ресепшене"), func(): _deliver(o, "door")],
		[Game.loc("Отойти"), func(): pass],
	])


func _go_up(o: Dictionary, door: Dictionary) -> void:
	if door.get("lift", false) and not o["flags"].get("broken_lift", false):
		open_lift(o)
	else:
		if door.get("lift", false):
			world.banner(Game.loc("Лифт не работает"), Game.loc("Табличка «Лифт на ремонте». Опять. Только пешком!"))
		open_stairs(o)


## Lift and stairs are a 3D scene (Stairwell3D) with the player's own courier; the UI is just a strip on top.
func open_lift(o: Dictionary) -> void:
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art = Stairwell3D.make("lift", int(o["floor"]), world.daynight.is_night())
	root.add_child(art)
	var top = _ride_strip(root)
	var title = UiKit.title(Game.loc("Лифт: на %d этаж") % int(o["floor"]), 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	var dur = 1.6 + int(o["floor"]) * 0.18
	Sfx.play("ui")
	art.ride(dur, func():
		o["elapsed"] = float(o["elapsed"]) + dur * 2.0
		close_named("lift")
		_customer(o))
	push("lift", root)


## A cream strip at the top of the 3D ride with the title and hints.
func _ride_strip(root: Control) -> VBoxContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.CREAM, 0.92), UiKit.INK, 4, 22, 12))
	p.custom_minimum_size = Vector2(820, 0)
	UiKit.place(p, Control.PRESET_CENTER_TOP, Vector2(-410, 24))
	root.add_child(p)
	var top = UiKit.vbox(6)
	p.add_child(top)
	return top


func open_stairs(o: Dictionary) -> void:
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art = Stairwell3D.make("stairs", int(o["floor"]), world.daynight.is_night())
	root.add_child(art)
	var top = _ride_strip(root)
	var stair_word = Game.loc("Лестница (лифт сломан)") if o["door"].get("lift", false) else Game.loc("Подъезд без лифта")
	var title = UiKit.title(Game.loc("%s: этаж 1 из %d") % [stair_word, int(o["floor"])], 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	var hint = UiKit.label(Game.loc("Держи OK, чтобы подниматься. Силы тратятся!") if Game.is_tv else Game.loc("Держи E / пробел (или кнопку «Вверх!»), чтобы подниматься. Силы тратятся!"), 21, UiKit.INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	top.add_child(hint)
	var st_row = UiKit.hbox(10)
	st_row.alignment = BoxContainer.ALIGNMENT_CENTER
	st_row.add_child(UiKit.label(Game.loc("Силы"), 20, UiKit.INK))
	var st_bar = UiKit.bar(world.player.stamina / 100.0, UiKit.SUN, 380, 20)
	st_row.add_child(st_bar)
	top.add_child(st_row)
	var up = UiKit.button(Game.loc("Вверх!"), func(): pass, 300, UiKit.TURQ)
	up.custom_minimum_size = Vector2(300, 90)
	UiKit.place(up, Control.PRESET_CENTER_BOTTOM, Vector2(-150, -140))
	root.add_child(up)
	var s = {"progress": 0.0, "done": false, "step": 0.0}
	var last = float(int(o["floor"]) - 1)
	var proc = func(delta: float):
		if s["done"]:
			return
		var holding = Input.is_action_pressed("interact") or Input.is_action_pressed("brake") or up.button_pressed
		var spd = 0.0
		if holding:
			# ~2.7 s of delivery time and ~7 stamina per floor
			spd = 0.42 if world.player.stamina > 5.0 else 0.18
			s["progress"] = min(last, s["progress"] + delta * spd)
			# the player regains 6/s while standing (Player._stamina), so the net cost is ~3/s
			world.player.stamina = max(0.0, world.player.stamina - 9.0 * delta)
			o["elapsed"] += delta * 1.12
			s["step"] += delta * spd * 18.0
			if s["step"] >= 1.0:
				s["step"] -= 1.0
				Sfx.play("step", 0.45, randf_range(0.9, 1.1))
		art.moving = spd > 0.0
		art.tired = spd > 0.0 and spd < 0.3
		art.progress = s["progress"]
		var fl: int = min(int(o["floor"]), 1 + int(s["progress"] + 0.02))
		title.text = Game.loc("%s: этаж %d из %d") % [stair_word, fl, int(o["floor"])]
		st_bar.value = world.player.stamina / 100.0
		if s["progress"] >= last - 0.0001:
			s["done"] = true
			art.moving = false
			up.visible = false
			hint.text = Game.loc("Тук-тук! Квартира на %d этаже.") % int(o["floor"])
			art.arrive(func():
				close_named("stairs")
				_customer(o))
	art.proc = proc
	push("stairs", root)


func _customer(o: Dictionary) -> void:
	var cust: Dictionary = o["customer"]
	var lines: Array = cust.get("lines", [Game.loc("Спасибо!")])
	var greet: String = lines[0] if lines.size() > 0 else Game.loc("Спасибо!")
	var t: String = cust.get("trait", "polite")
	if t == "capricious":
		greet = lines[randi() % lines.size()]
	open_dialog(cust.get("name", Game.loc("Клиент")), "— " + greet, [
		[Game.loc("«Ваш заказ! Приятного аппетита!» (вежливо)"), func(): _deliver(o, "polite")],
		[Game.loc("«Доставка со скоростью ветра и ароматом кухни!» (шутка)"), func(): _deliver(o, "funny")],
		[Game.loc("«Держите.» (коротко)"), func(): _deliver(o, "curt")],
	])


func _deliver(o: Dictionary, reply: String) -> void:
	var res: Dictionary = world.orders.deliver(o, reply)
	world.player.carrying = false
	world.player._play("hand_over", true)
	world.player.busy = 0.8
	var cust: Dictionary = o["customer"]
	var lines: Array = cust.get("lines", [])
	var bye: String = lines[lines.size() - 1] if lines.size() > 1 else Game.loc("Спасибо!")
	var m = _modal(Vector2(620, 0), UiKit.CREAM, 0.2)
	var v: VBoxContainer = m[1]
	v.add_child(UiKit.title(Game.loc("Доставлено!") if not res["late"] else Game.loc("Доставлено с опозданием"), 36))
	v.add_child(UiKit.label("— " + bye, 22, UiKit.INK, true))
	var sc = CenterContainer.new()
	sc.add_child(Icon.stars(float(res["stars"]), 52.0))
	v.add_child(sc)
	v.add_child(UiKit.label(Game.loc("Оплата %d мон.   Чаевые %d мон.%s") % [int(res["pay"]), int(res["tip"]), (Game.loc("   Бонус %d мон.") % int(res["bonus"])) if res["bonus"] > 0 else ""], 24, UiKit.INK))
	v.add_child(UiKit.label(Game.loc("Рейтинг: %.2f") % Game.state["rating"], 20, Color("5d6670")))
	v.add_child(UiKit.button(Game.loc("Дальше"), func(): close_named("result"), 560))
	push("result", m[0])
	world.spawn_customer(o, res)


# ---------------------------------------------------------------- shops
func _shop_row(v: VBoxContainer, id: String, after: Callable) -> void:
	var it: Dictionary = Game.ui_shop[id]
	var c = _card()
	var cv: VBoxContainer = c[1]
	var row = UiKit.hbox(10)
	var name = UiKit.label(it["name"], 22, UiKit.TURQ_D)
	name.custom_minimum_size = Vector2(300, 0)
	row.add_child(name)
	var have = ""
	match it["kind"]:
		"upgrade":
			have = Game.loc("  ур. %d/%d") % [Game.upgrade_level(id), int(it.get("max", 1))]
		"gear", "helmet":
			have = Game.loc("  (есть)") if Game.has_gear(id) else ""
		"consumable":
			have = Game.loc("  в сумке: %d") % Game.item_count(id)
		"vehicle":
			have = Game.loc("  (свой)") if Game.state["owned"].get(id, false) else ""
	row.add_child(UiKit.label(have, 18, Color("17807b")))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var b = UiKit.button(Game.loc("%d мон.") % int(it["price"]), func():
		if Game.buy(id):
			Sfx.play("coin")
			world.story.on_buy(id)
			world.on_bought(id)
			after.call()
		else:
			Sfx.play("fail"), 130, Color("3bd16a"))
	b.disabled = not Game.can_buy(id)
	if it["kind"] == "helmet" and Game.has_gear(id):
		b.text = Game.loc("Надеть") if Game.state.get("helmet", "") != id else Game.loc("Снять")
		b.disabled = false
		b.pressed.connect(func():
			Game.state["helmet"] = "" if Game.state.get("helmet", "") == id else id
			world.player.apply_look()
			after.call())
	row.add_child(b)
	cv.add_child(row)
	cv.add_child(UiKit.label(it["desc"], 17, Color("5d6670"), true))
	v.add_child(c[0])


func _shop_window(title: String, sub: String, build: Callable, name: String) -> void:
	close_named(name)
	var m = _modal(Vector2(860, 0))
	var v: VBoxContainer = m[1]
	var head = UiKit.hbox(10)
	head.add_child(UiKit.label(title, 34, UiKit.TURQ_D))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(UiKit.label(Game.money_text() + Game.loc(" мон."), 32, Color("c98a00")))
	v.add_child(head)
	if sub != "":
		v.add_child(UiKit.label(sub, 19, Color("5d6670"), true))
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(820, 560)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list = UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	v.add_child(sc)
	build.call(list)
	v.add_child(UiKit.button(Game.loc("Закрыть"), func(): close_named(name), 820, Color("e8dcc4")))
	push(name, m[0])


var _garage_tab = "vehicle"


func open_garage(tab = "") -> void:
	if tab != "":
		_garage_tab = tab
	close_named("garage")
	GarageScreen.tab = _garage_tab
	var gs = GarageScreen.new()
	gs.world = world
	gs.screens = self
	push("garage", gs)


func _garage_build(list: VBoxContainer) -> void:
	var tabs = UiKit.hbox(6)
	for tb in [["vehicle", Game.loc("Транспорт")], ["upgrades", Game.loc("Улучшения")], ["gear", Game.loc("Экипировка")], ["look", Game.loc("Внешность")]]:
		var id: String = tb[0]
		var b = UiKit.button(tb[1], func(): open_garage(id), 190, UiKit.TURQ if _garage_tab == id else Color("e8dcc4"))
		tabs.add_child(b)
	list.add_child(tabs)
	var re = func(): open_garage()
	if _garage_tab == "vehicle":
		_garage_vehicle(list)
	elif _garage_tab == "upgrades":
		for id in ["battery", "motor", "tires", "brakes", "rack", "lock", "headlight", "mudguards"]:
			_shop_row(list, id, re)
	elif _garage_tab == "gear":
		for id in ["raincoat", "waterproof_bag", "cooling_pack", "cup_holder", "soft_bag", "helmet_bike", "helmet_half", "helmet_retro"]:
			_shop_row(list, id, re)
	else:
		_garage_look(list)


func _garage_vehicle(list: VBoxContainer) -> void:
	var owned_s: bool = Game.state["owned"].get("scooter", false)
	var rented: bool = Game.state.get("rented_today", false)
	var cur = world.current_vehicle()
	list.add_child(UiKit.label(Game.loc("Сейчас: %s") % (Game.loc("велосипед") if cur == "bicycle" else (Game.loc("самокат") if cur == "scooter" else Game.loc("нет (угнан?)"))), 22))
	var row = UiKit.hbox(10)
	row.add_child(UiKit.button(Game.loc("Взять велосипед"), func(): world.swap_vehicle("bicycle"); open_garage(), 380, UiKit.TURQ))
	var sb = UiKit.button(Game.loc("Взять самокат"), func(): world.swap_vehicle("scooter"); open_garage(), 380, UiKit.TURQ)
	sb.disabled = not (owned_s or rented)
	row.add_child(sb)
	list.add_child(row)
	if not owned_s:
		var rb = UiKit.button(Game.loc("Арендовать самокат на день — %d мон.") % Game.SCOOTER_RENT, func():
			if Game.state["money"] >= Game.SCOOTER_RENT:
				Game.spend(Game.SCOOTER_RENT)
				Game.state["rented_today"] = true
				Sfx.play("coin")
				world.swap_vehicle("scooter")
				open_garage()
			else:
				Sfx.play("fail"), 780, Color("3bd16a"))
		rb.disabled = rented
		list.add_child(rb)
	_shop_row(list, "scooter", func(): open_garage())
	if world.events.flat:
		list.add_child(UiKit.button(Game.loc("Заклеить прокол — 10 мон."), func():
			if Game.state["money"] >= 10:
				Game.spend(10)
				world.events.fix_flat()
				open_garage(), 780, UiKit.SUN))
	list.add_child(UiKit.label(Game.loc("Заряд самоката: %d%%. Станции зарядки — у кафе курьеров.") % int(world.battery), 18, Color("5d6670"), true))


## Switching the courier also switches to that model's signature hairstyle, otherwise
## the girl kept the boy's short haircut under the cap and looked the same.
func _set_gender(look: Dictionary, g: String) -> void:
	if look["gender"] == g:
		return
	look["gender"] = g
	if g == "f" and look["hair"] == "short":
		look["hair"] = "ponytail"
	elif g == "m" and look["hair"] in ["ponytail", "bun"]:
		look["hair"] = "short"
	Game.save_game()


func _garage_look(list: VBoxContainer) -> void:
	var look: Dictionary = Game.state["look"]
	var redo = func():
		world.player.build_model()
		open_garage()
	var r1 = UiKit.hbox(8)
	r1.add_child(UiKit.label(Game.loc("Курьер:"), 22))
	r1.add_child(UiKit.button(Game.loc("Парень"), func(): _set_gender(look, "m"); redo.call(), 180, UiKit.TURQ if look["gender"] == "m" else Color("e8dcc4")))
	r1.add_child(UiKit.button(Game.loc("Девушка"), func(): _set_gender(look, "f"); redo.call(), 180, UiKit.TURQ if look["gender"] == "f" else Color("e8dcc4")))
	list.add_child(r1)
	var r2 = UiKit.hbox(8)
	r2.add_child(UiKit.label(Game.loc("Причёска:"), 22))
	for h in [["short", Game.loc("Короткая")], ["ponytail", Game.loc("Хвост")], ["curly", Game.loc("Кудри")], ["bun", Game.loc("Пучок")]]:
		var hid: String = h[0]
		r2.add_child(UiKit.button(h[1], func(): look["hair"] = hid; redo.call(), 150, UiKit.TURQ if look["hair"] == hid else Color("e8dcc4")))
	list.add_child(r2)
	var r3 = UiKit.hbox(8)
	r3.add_child(UiKit.label(Game.loc("Куртка:"), 22))
	for c in Game.JACKETS:
		var cc: String = c
		var b = UiKit.button("  ", func(): look["jacket"] = cc; world.player.apply_look(), 64, Color(cc))
		r3.add_child(b)
	list.add_child(r3)
	list.add_child(UiKit.button(Game.loc("Кепка: ") + (Game.loc("да") if look.get("cap", true) else Game.loc("нет")), func(): look["cap"] = not look.get("cap", true); world.player.apply_look(); open_garage(), 300))
	list.add_child(UiKit.label(Game.loc("Шлемы покупаются во вкладке «Экипировка»."), 18, Color("5d6670")))


func open_kiosk() -> void:
	_shop_window(Game.loc("Ларёк «Перекус»"), Game.loc("Еда для курьера и полезное в сумку."), _kiosk_build, "kiosk")


func _kiosk_build(list: VBoxContainer) -> void:
	for id in ["snack", "energy_drink", "powerbank", "repair_kit"]:
		_shop_row(list, id, func(): open_kiosk())
	list.add_child(UiKit.button(Game.loc("Съесть шаурму прямо сейчас — 7 мон."), _eat_now, 780, UiKit.SUN))


func _eat_now() -> void:
	if Game.state["money"] >= 7:
		Game.spend(7)
		world.player.hunger = 0.0
		world.player._play("eat_snack", true)
		world.player.busy = 2.0
		Sfx.play("coin")
		close_named("kiosk")
		world.toast(Game.loc("Ням! Сытость восстановлена."), 1.8)
	else:
		Sfx.play("fail")


func open_cafe() -> void:
	_shop_window(Game.loc("Кафе курьеров"), Game.loc("Тут свои. Кофе, розетка и сплетни Михалыча."), _cafe_build, "cafe")


func _cafe_build(list: VBoxContainer) -> void:
	list.add_child(UiKit.button(Game.loc("Капучино (+50 сил) — 4 мон."), _coffee, 780, UiKit.SUN))
	list.add_child(UiKit.button(Game.loc("Зарядить телефон до 100% — 3 мон."), _charge_phone, 780, UiKit.TURQ))
	list.add_child(UiKit.button(Game.loc("Сохранить игру"), func(): Game.save_game(); world.toast(Game.loc("Игра сохранена."), 1.5), 780, Color("e8dcc4")))


func _coffee() -> void:
	if Game.state["money"] >= 4:
		Game.spend(4)
		world.player.stamina = min(100.0, world.player.stamina + 50.0)
		Sfx.play("coin")
		close_named("cafe")
		world.toast(Game.loc("Бодрость +50!"), 1.6)
	else:
		Sfx.play("fail")


func _charge_phone() -> void:
	if Game.state["money"] >= 3:
		Game.spend(3)
		world.player.phone = 100.0
		Sfx.play("coin")
		close_named("cafe")
		world.toast(Game.loc("Телефон заряжен!"), 1.6)
	else:
		Sfx.play("fail")


func quick_item() -> void:
	var p: Player = world.player
	var opts = []
	if Game.item_count("snack") > 0:
		opts.append([Game.loc("Перекус (%d) — сытость") % Game.item_count("snack"), func():
			Game.use_item("snack")
			p.hunger = max(0.0, p.hunger - 60.0)
			world.toast(Game.loc("Ням!"), 1.2)])
	if Game.item_count("energy_drink") > 0:
		opts.append([Game.loc("Энергетик (%d) — +60 сил") % Game.item_count("energy_drink"), func():
			Game.use_item("energy_drink")
			p.stamina = min(100.0, p.stamina + 60.0)
			p.hunger = min(100.0, p.hunger + 10.0)
			world.toast(Game.loc("Вжух! Силы +60"), 1.2)])
	if Game.item_count("powerbank") > 0:
		opts.append([Game.loc("Павербанк (%d) — телефон 100%%%s") % [Game.item_count("powerbank"), Game.loc(" и заряд транспорта +50%") if Game.is_electric(world.current_vehicle()) else ""], func():
			Game.use_item("powerbank")
			p.phone = 100.0
			if Game.is_electric(world.current_vehicle()):
				world.battery = min(100.0, world.battery + 50.0)
			world.toast(Game.loc("Заряжено!"), 1.2)])
	if Game.item_count("repair_kit") > 0 and world.events.flat:
		opts.append([Game.loc("Ремкомплект — заклеить прокол"), func():
			Game.use_item("repair_kit")
			world.events.fix_flat()])
	elif world.events.flat:
		opts.append([Game.loc("Вызвать мастера из мастерской — 25 мон."), func():
			if Game.state["money"] < 25:
				world.toast(Game.loc("Не хватает монет на выезд мастера."), 2.0)
				Sfx.play("fail")
				return
			Game.spend(25)
			world.toast(Game.loc("Мастер выехал! Подожди немного..."), 2.5)
			get_tree().create_timer(8.0).timeout.connect(func():
				world.events.fix_flat()
				world.toast(Game.loc("Мастер заклеил прокол: «Шины бы получше купил, а?»"), 3.0))])
	if opts.is_empty():
		world.toast(Game.loc("В сумке нет полезных предметов. Загляни в ларёк."), 2.0)
		return
	opts.append([Game.loc("Отмена"), func(): pass])
	open_dialog(Game.loc("Сумка курьера"), Game.loc("Что используем?"), opts)


# ---------------------------------------------------------------- end of shift, pause, settings, ban
func open_summary() -> void:
	var log: Array = world.orders.day_log
	var earned = 0.0
	var tips = 0.0
	var n = 0
	var five = 0
	for r in log:
		earned += float(r.get("total", 0.0))
		tips += float(r.get("tip", 0.0))
		if r.get("pay", 0.0) > 0.0:
			n += 1
		if int(r.get("stars", 0)) >= 5:
			five += 1
	var m = _modal(Vector2(780, 0), UiKit.CREAM, 0.6)
	var v: VBoxContainer = m[1]
	v.add_child(UiKit.title(Game.loc("Смена %d окончена") % int(Game.state["day"]), 42))
	v.add_child(UiKit.label(Game.loc("Доставлено заказов: %d   ·   пять звёзд: %d") % [n, five], 24))
	v.add_child(UiKit.label(Game.loc("Заработано: %d мон. (чаевые %d)") % [int(earned), int(tips)], 24))
	v.add_child(UiKit.label(Game.loc("Рейтинг: %.2f из 5") % Game.state["rating"], 24))
	if Game.state.get("dream", "locked") == "open":
		var inc = world.story.restaurant_income()
		v.add_child(UiKit.label(Game.loc("Твой ресторан «Горячая сумка» принёс за день: +%d мон.") % inc, 22, Color("17807b")))
	v.add_child(UiKit.label(Game.loc("Кошелёк: %s мон.") % Game.money_text(), 24, Color("c98a00")))
	for t in Game.state["daily"]:
		v.add_child(UiKit.label("%s %s" % [Game.loc("[готово]") if t["done"] else Game.loc("[нет]"), Game.task_text(t, false)], 19, Color("17807b") if t["done"] else Color("8f8a80")))
	v.add_child(UiKit.label(world.story.objective(), 20, UiKit.TURQ_D, true))
	v.add_child(UiKit.button(Game.loc("Следующий день"), func():
		get_tree().paused = false
		world.next_day(), 700, Color("3bd16a")))
	v.add_child(UiKit.button(Game.loc("Выйти в меню"), func():
		get_tree().paused = false
		Game.state["day"] = int(Game.state["day"]) + 1
		Game.save_game()
		world.to_menu(), 700, Color("e8dcc4")))
	push("summary", m[0], true)
	Sfx.play("level_up", 0.5)


## Chapter 5 finale: the critic loved the food, the restaurant is open.
func open_ending() -> void:
	var st: Dictionary = Game.state["stats"]
	var m = _modal(Vector2(860, 0), UiKit.CREAM, 0.7)
	var v: VBoxContainer = m[1]
	v.add_child(UiKit.title(Game.loc("Ресторан мечты открыт!"), 46, UiKit.TURQ_D))
	v.add_child(UiKit.label(Game.loc("Критик Аркадий Вилкин написал в колонке: «Лучший ужин сезона. Привёз его сам хозяин — на старом велике и с горячей сумкой за спиной».") , 22, UiKit.INK, true))
	v.add_child(UiKit.label(Game.loc("Ты приехал в большой город новичком с рейтингом 4,0 — а теперь у тебя свой ресторан на Часовой площади."), 21, UiKit.INK, true))
	v.add_child(UiKit.label(Game.loc("Дней в городе: %d   ·   доставок: %d   ·   чаевых: %d мон.   ·   падений: %d") % [int(Game.state["day"]), int(st["delivered"]), int(st["tips"]), int(st.get("falls", 0))], 20, Color("5d6670"), true))
	v.add_child(UiKit.label(Game.loc("Рейтинг: %.2f   ·   лучшая серия без опозданий: %d   ·   звание: %s") % [float(Game.state["rating"]), int(Game.state.get("best_streak", 0)), Game.rank_title()], 20, Color("5d6670"), true))
	var ks: Array = Game.state.get("keepsakes", [])
	if not ks.is_empty():
		var names = []
		for q in ks:
			names.append(Game.ui_keepsakes[q][0])
		v.add_child(UiKit.label(Game.loc("В зале — подарки постоянных клиентов: ") + ", ".join(names) + ".", 19, UiKit.INK, true))
	v.add_child(UiKit.label(Game.loc("Спасибо, что играл! Ресторан приносит доход каждый день, а заказы из него приходят в «Хоп!». Город твой — катайся дальше."), 21, UiKit.TURQ_D, true))
	var sc = CenterContainer.new()
	sc.add_child(Icon.stars(5.0, 56.0))
	v.add_child(sc)
	v.add_child(UiKit.button(Game.loc("Продолжить смену"), func():
		get_tree().paused = false
		close_named("ending"), 700, Color("3bd16a")))
	push("ending", m[0], true)
	Sfx.play("level_up")


func open_blocked() -> void:
	for o in world.orders.active.duplicate():
		world.orders.cancel(o, Game.loc("аккаунт заблокирован"))
	var m = _modal(Vector2(760, 0), Color("ffe0dc"), 0.6)
	var v: VBoxContainer = m[1]
	v.add_child(UiKit.title(Game.loc("Аккаунт заблокирован"), 42, UiKit.CORAL))
	v.add_child(UiKit.label(Game.loc("Приложение «Хоп!» считает, что курьеру нужен выходной: рейтинг упал ниже 2,5. Михалыч разводит руками: «Бывает. Завтра начнём с чистого листа — но аккуратнее!»"), 22, UiKit.INK, true))
	v.add_child(UiKit.button(Game.loc("Отдохнуть до завтра"), func():
		Game.state["rating"] = 3.2
		Game.state["votes"] = 5
		close_named("blocked")
		open_summary(), 700, UiKit.SUN))
	push("blocked", m[0], true)
	Sfx.play("fail")


func open_pause() -> void:
	var m = _modal(Vector2(520, 0), UiKit.CREAM, 0.55)
	var v: VBoxContainer = m[1]
	if Game.is_tv:
		v.add_theme_constant_override("separation", 8)
	v.add_child(UiKit.title(Game.loc("Пауза"), 44))
	v.add_child(UiKit.label(world.story.chapter_title(), 22, UiKit.TURQ_D, false, HORIZONTAL_ALIGNMENT_CENTER))
	var b = UiKit.button(Game.loc("Продолжить"), func(): close_named("pause"), 460)
	v.add_child(b)
	if Game.is_tv:
		v.add_child(UiKit.button(Game.loc("Телефон «Хоп!»"), func():
			close_top()
			world.open_phone(), 460, UiKit.TURQ))
		v.add_child(UiKit.button(Game.loc("Слезть") if world.player.riding() else Game.loc("Сесть на транспорт"), func():
			close_top()
			world.toggle_mount(), 460))
		if world.player.riding():
			v.add_child(UiKit.button(Game.loc("Звонок / гудок"), func():
				close_top()
				Sfx.play("bell" if world.player.mode == Player.Mode.BIKE else "horn", 0.7), 460))
		if Game.upgrade_level("lock") > 0:
			v.add_child(UiKit.button(Game.loc("Замок"), func():
				close_top()
				world.toggle_lock(), 460))
		v.add_child(UiKit.button(Game.loc("Позвонить клиенту"), func():
			close_top()
			world.call_customer(), 460))
		v.add_child(UiKit.button(Game.loc("Предмет из сумки"), func():
			close_top()
			quick_item(), 460))
	v.add_child(UiKit.button(Game.loc("Настройки"), func(): open_settings(), 460, UiKit.TURQ))
	v.add_child(UiKit.button(Game.loc("Управление"), func(): open_controls(), 460, Color("e8dcc4")))
	v.add_child(UiKit.button(Game.loc("Сохранить и выйти в меню"), _save_and_return_to_title, 460, UiKit.CORAL))
	push("pause", m[0], true)
	b.grab_focus.call_deferred()


func open_controls() -> void:
	var t = Game.loc("Движение — WASD / стик · Ускорение — Shift · Тормоз — пробел\nДействие — E · Сесть/слезть — F · Телефон «Хоп!» — Tab\nПозвонить клиенту — C · Замок — L · Звонок/гудок — R\nПредмет из сумки — X · Камера — мышь, V — сброс · Пауза — Esc")
	if Game.is_tv:
		t = Game.loc("Крестовина — движение и выбор в меню. Вниз на транспорте — тормоз и задний ход.\nOK — действие рядом с объектом. Без объекта OK открывает меню смены.\n«Назад» открывает меню смены или возвращает на предыдущий экран.\nТелефон, звонок клиенту и предметы доступны из меню смены.")
	elif Game.is_touch():
		t = Game.loc("Левый стик — движение (дальше от центра — быстрее).\nСвайп справа — камера. Кнопки: действие, сесть/слезть, тормоз, телефон, звонок, предмет.")
	open_dialog(Game.loc("Управление"), t, [[Game.loc("Понятно"), func(): pass]])


func open_settings() -> void:
	var m = _modal(Vector2(720, 0), UiKit.CREAM, 0.5)
	var first = SettingsPanel.fill(m[1], func():
		if world.daynight:
			world.daynight.apply_quality()
			world.player.apply_camera_fx(), func(): close_named("settings"))
	first.grab_focus.call_deferred()
	push("settings", m[0], true)
