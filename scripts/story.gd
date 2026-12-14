class_name Story
extends Node
## Chapters 1-5, the mentor's tutorial, regular customers' quests in three districts, daily tasks, objectives text.
## Ch1 «Первая смена» and ch2 «Свой самокат» — Old Town; ch3 «Деловой центр» — «Сити» across the bridge;
## ch4 «Ночные смены» — «Берёзки»; ch5 «Ресторан мечты» — buy the empty shop on the square, feed the critic.
## Run 3: «Гастроквартал и Большой парк» opens with chapter 4 (west end of the avenue); snow days from day 3.

const MENTOR = "Михалыч"
const CITY_GOAL = 5
const NIGHT_GOAL = 4
const NIGHT_FROM = 20.0

## quest -> district where it is offered
const QUEST_HOME = {"cake": "old_town", "office_lunch": "old_town", "critic": "old_town",
	"guard_coffee": "city", "board_lunch": "city",
	"night_gamers": "berezki", "hidden_corpus": "berezki", "no_lift": "berezki",
	"market_fish": "gastro", "park_picnic": "gastro", "skater_cocoa": "gastro"}

## Short calls from Михалыч during a shift (voiced, shown as a toast; see tools/voice_lines.py).
const BANTER = [
	"Михалыч на связи! Не гони, а то суп в сумке превратится в компот.",
	"Слушай анекдот: курьер приехал вовремя. Всё, конец анекдота. Шучу, ты молодец!",
	"Я тут кофе пью, а ты работаешь. Это называется наставничество, учись!",
	"Если клиент не открывает — не грусти. Постучи, позвони, станцуй под окном. Шучу. Наверное.",
	"Помню, в девяностые мы пиццу на санках возили. По асфальту. Летом. Эх, молодость!",
	"Дождь, снег, метель — а заказы сами себя не довезут. Держись, боец!",
	"Голубей не дави, они тут местные. У них профсоюз.",
	"Чаевые — это как грибы: где вежливость, там и растут.",
	"Звоню просто так. Скучно. Ладно, работай, работай.",
	"Говорят, повар из «Сугои» рамен варит двое суток. А ты его довези за десять минут, ага.",
	"На рынке тётя Галя опять всех кормит пробниками. Не задерживайся, а то вернёшься круглым.",
	"Если устал — посиди на скамейке. Скамейка не уволит, а клиент подождёт. Немного.",
	"Знаешь главное правило курьера? Сумку закрывай! Вчера один голубь уехал в «Берёзки» с пельменями.",
	"Мой самокат в молодости назывался «ноги». И ничего, до сих пор ездят!",
	"Говорят, в парке на пруду кто-то сделал тройной тулуп с шаурмой в руках. Это был не ты?",
	"Электромобиль, конечно, вещь. Но настоящий курьер должен хоть раз промокнуть до нитки. Для характера!",
]

var world: Node
var forced_given = false
var _banter_left = []


func setup(w: Node) -> void:
	world = w
	if Game.state.get("daily", []).is_empty() or int(Game.state.get("daily_day", 0)) != int(Game.state["day"]):
		new_daily()
	if int(Game.state.get("week", -1)) != week():
		new_weekly()
	# saves from v0.1 that already finished chapter 2: open the bridge
	if chapter() >= 3 and not Game.unlocked("city"):
		Game.state["unlocked"]["city"] = true
	if chapter() >= 4 and not Game.unlocked("berezki"):
		Game.state["unlocked"]["berezki"] = true
	if chapter() >= 4 and not Game.unlocked("gastro"):
		Game.state["unlocked"]["gastro"] = true


func step() -> int:
	return int(Game.state["tutorial"])


func chapter() -> int:
	return int(Game.state["chapter"])


func here() -> String:
	return Game.district()


func progress(k: String) -> int:
	return int(Game.state.get("progress", {}).get(k, 0))


func _add_progress(k: String) -> int:
	if not Game.state.has("progress"):
		Game.state["progress"] = {}
	Game.state["progress"][k] = progress(k) + 1
	return progress(k)


func offers_allowed() -> bool:
	return step() >= 5


func events_allowed() -> bool:
	return step() >= 5


func objective() -> String:
	match step():
		0:
			return Game.loc("Поговори с наставником %s (подойди и нажми %s)") % [Game.loc(MENTOR), "OK" if Game.is_tv else "E"]
		1:
			return Game.loc("Открой «Хоп!» из меню смены и прими первый заказ") if Game.is_tv else Game.loc("Открой приложение «Хоп!» (Tab) и прими первый заказ")
		2:
			return Game.loc("Езжай в ресторан по зелёной линии GPS и забери заказ (%s у окна выдачи)") % ("OK" if Game.is_tv else "E")
		3:
			return Game.loc("Довези заказ: номер дома и подъезд — на табличке у двери")
		4:
			return Game.loc("Вернись к %s у кафе курьеров") % Game.loc(MENTOR)
	match chapter():
		2:
			if not Game.state["owned"].get("scooter", false):
				return Game.loc("Глава 2. Накопи на свой самокат: %s / %d монет (мастерская)") % [Game.money_text(), Game.ui_shop["scooter"]["price"]]
			return Game.loc("Глава 2 пройдена! Свободная смена")
		3:
			if here() != "city":
				return Game.loc("Глава 3. Мост открыли! Езжай в «Сити» — мост на набережной (GPS)")
			var t = Game.loc("Глава 3. Доставь заказы в «Сити»: %d / %d") % [progress("city"), CITY_GOAL]
			if not Game.state.get("pass", false):
				t += Game.loc(". Без пропуска охрана в башнях задерживает")
			return t
		4:
			if here() != "berezki":
				return Game.loc("Глава 4. Езжай в «Берёзки» — восточный конец проспекта (GPS)")
			return Game.loc("Глава 4. Ночные заказы в «Берёзках» (после 20:00): %d / %d") % [progress("night"), NIGHT_GOAL]
		5:
			if Game.state.get("dream", "locked") != "open":
				return Game.loc("Глава 5. Ресторан мечты: накопи %s / %d монет и рейтинг %.1f / %.1f — помещение на Часовой площади") % [
					Game.money_text(), Game.DREAM_PRICE, float(Game.state["rating"]), Game.DREAM_RATING]
			if Game.quest_state("critic") != "done":
				if here() != "old_town":
					return Game.loc("Глава 5. Критик ждёт ужин из твоего ресторана — возвращайся в Старый город")
				return Game.loc("Глава 5. Ужин для критика: забери заказ в своём ресторане и довези идеально")
	return Game.loc("Свободная игра: твой ресторан работает, город твой!")


func chapter_title() -> String:
	var names: Array = Game.events_data.get("chapters", [Game.loc("Первая смена"), Game.loc("Свой самокат"), Game.loc("Деловой центр"), Game.loc("Ночные смены"), Game.loc("Ресторан мечты")])
	var c = chapter()
	return Game.loc("Глава %d. %s") % [c, names[clamp(c - 1, 0, names.size() - 1)]]


## Where the GPS points when there is no order: the way to the next chapter's district.
func guide_target() -> Dictionary:
	if step() < 5:
		return {}
	var want = ""
	if chapter() == 3 and here() != "city":
		want = "city"
	elif chapter() == 4 and here() != "berezki":
		want = "berezki"
	elif chapter() == 5 and here() != "old_town" and (Game.state.get("dream", "locked") != "open" or Game.quest_state("critic") != "done"):
		want = "old_town"
	elif chapter() == 5 and here() == "old_town" and Game.state.get("dream", "locked") != "open" and _dream_affordable():
		var dr: Dictionary = Game.orders_data["restaurants"].get("dream", {})
		if not dr.is_empty():
			return {"pos": Vector3(dr["pickup"][0], 0, dr["pickup"][2]), "label": Game.loc("Помещение «Сдаётся»"), "kind": "dream"}
	if want == "":
		return {}
	for e in Game.layout.get("district", {}).get("exits", []):
		if e["to"] == want:
			var a: Array = e["rect"][0]
			var b: Array = e["rect"][1]
			return {"pos": Vector3((a[0] + b[0]) * 0.5, 0, (a[2] + b[2]) * 0.5), "label": e["label"], "kind": "exit"}
	# no direct road (e.g. «Сити» -> «Берёзки» is open, the Old Town has both) — any open exit
	return {}


func start_day() -> void:
	if step() == 0 and int(Game.state["day"]) == 1:
		world.banner(Game.loc("Глава 1. Первая смена"), Game.loc("Ты приехал в большой город с мечтой о своём ресторане. Начнём с доставки!"))
	elif chapter() == 3 and here() == "old_town" and not Game.state.get("ch3_called", false):
		_start_chapter3()
	elif chapter() == 3 and here() == "city" and progress("city") == 0:
		world.banner(Game.loc("Деловой центр «Сити»"), Game.loc("Стеклянные башни, обеденный пик и щедрые чаевые. Но на входе — охрана, а у дверей — красная разметка: эвакуатор!"))
	elif chapter() == 4 and here() == "berezki" and progress("night") == 0:
		world.banner(Game.loc("Спальный район «Берёзки»"), Game.loc("Одинаковые панельки, «корпус 3 строение 2» и лифты, которые ломаются. Ночью заказы дороже!"))
	elif chapter() >= 4 and here() == "old_town" and not Game.state.get("gastro_called", false):
		_gastro_call()
	elif here() == "gastro" and progress("gastro") == 0 and not Game.state.get("gastro_seen", false):
		Game.state["gastro_seen"] = true
		world.banner(Game.loc("Гастроквартал и Большой парк"), Game.loc("Крытый рынок, пельмени, рамен и блины, а за дорогой — парк с прудом. В парк на моторе нельзя: паркуйся у ворот!"))
	if world.daynight.snow_cover > 0.5 and not Game.state.get("snow_called", false) and step() >= 5:
		Game.state["snow_called"] = true
		world.get_tree().create_timer(5.0).timeout.connect(func(): mentor_call(Game.loc("Видал, какой снег навалил? Первый в этом году! Скользко — тормози заранее, на самокате вообще аккуратнее. Еда стынет быстрее, зато за снег доплачивают. И перчатки купи, руки отморозишь!"),
			Game.loc("Снегопад!"), Game.loc("Скользко, еда остывает быстрее, батареи садятся. Зато оплата выше.")))
	_check_quests()


# ---------------------------------------------------------------- mentor
func talk_mentor() -> void:
	match step():
		0:
			world.dialog(MENTOR, Game.loc("О, новенький! Я Михалыч, тридцать лет в доставке. Видишь велик? Это твой боевой конь. Скрипит, зато не разряжается!"), [
				[Game.loc("Здравствуйте! Научите?"), func(): _mentor_1()],
				[Game.loc("А можно сразу самокат?"), func(): world.dialog(MENTOR, Game.loc("Ха! Самокат надо заработать. Или арендовать в мастерской. Но сначала — первый заказ!"), [[Game.loc("Ладно, давай заказ"), func(): _mentor_1()]])],
			])
		4:
			world.dialog(MENTOR, Game.loc("Ну как, жив? Клиент поставил оценку — это твой рейтинг. Выше рейтинг — дороже заказы. Ниже 3 — предупреждение, ниже 2,5 — бан на день."), [
				[Game.loc("А что дальше?"), func(): _mentor_5()],
			])
		_:
			var tips = [
				Game.loc("Брусчатка трясёт торты. Если везёшь торт — по асфальту или медленно."),
				Game.loc("Через парк и по лестницам на велике короче. Самокат по лестнице не поедет!"),
				Game.loc("Замок купи. В этом районе велики уводят — моргнуть не успеешь."),
				Game.loc("Звонить клиенту (C) можно, но некоторые просили не звонить. Читай заметки в заказе!"),
				Game.loc("На станциях у кафе зарядка самоката бесплатная. Телефон заряжай в кафе."),
				Game.loc("Полиция штрафует за езду по тротуару и на красный. Рядом с постом — по правилам!"),
				Game.loc("Дождь — надбавка к оплате, но еда мокнет. Непромокаемая сумка окупается за два дня."),
				Game.loc("Бабушка Зина печёт лучшие пирожки... а заказывает торты. Будь с ней ласковым."),
			]
			if chapter() >= 3:
				tips += [Game.loc("В «Сити» не бросай самокат на красной разметке у башен — эвакуатор быстрее тебя."),
					Game.loc("Охранник Виктор любит буррито. Подружишься — пропустит без звонков."),
					Game.loc("В «Берёзках» номера домов придумывал шутник. Смотри на большие цифры на стенах."),
					Game.loc("Ночью в «Берёзках» лифты ломаются чаще. Энергетик в сумке — твой лучший друг.")]
			if chapter() >= 5:
				pass
			tips += [Game.loc("Электровелосипед — для ленивых умников: едет быстро, а ноги почти не устают."),
				Game.loc("Мопед хорош на брусчатке, но в парк и на тротуар на нём нельзя — оштрафуют."),
				Game.loc("На электромобиле не промокнешь, но парковаться придётся у тротуара и топать пешком.")]
			if Game.unlocked("gastro"):
				tips += [Game.loc("На рынке рыбу дают во льду. Не тяни — лёд тает, клиент ругается."),
					Game.loc("В Большом парке заказ ждут прямо у скамейки. Паркуйся у ворот и иди пешком.")]
			if world.daynight.snow_cover > 0.5:
				tips += [Game.loc("В снег на самокате — как на коньках. Широкие шины спасают!"),
					Game.loc("Холодно — батареи садятся быстрее. Заряжайся почаще.")]
			if chapter() >= 5:
				tips += [Game.loc("Своё дело — это тоже доставка, только наоборот. Горжусь тобой, %s!") % (Game.loc("сынок") if Game.state["look"].get("gender", "m") == "m" else Game.loc("дочка"))]
			var t: String = tips[randi() % tips.size()]
			var opts = [[Game.loc("Спасибо, Михалыч!"), func(): pass]]
			if Game.quest_state("cake") == "offered":
				t = Game.loc("Бабушка Зина опять заказала торт для внука. Кондитерская «Вишенка», не тряси!")
			if chapter() == 5 and Game.state.get("dream", "locked") != "open":
				t = Game.loc("Видишь пустое помещение рядом с кондитерской? «Сдаётся». Собери %d монет и держи рейтинг от %.1f — и это будет твой ресторан.") % [Game.DREAM_PRICE, Game.DREAM_RATING]
			world.dialog(MENTOR, t, opts)


func _mentor_1() -> void:
	Game.state["tutorial"] = 1
	world.dialog(MENTOR, Game.loc("Заказы приходят в приложение «Хоп!» на телефоне (Tab). Выбирай: ближний и дешёвый или дальний и выгодный. Вот, лови первый — пицца, тут рядом."), [
		[Game.loc("Открыть приложение"), func(): world.open_phone()],
	])
	_give_forced()


func _give_forced() -> void:
	if forced_given:
		return
	forced_given = true
	var o: Dictionary = world.orders.make_offer("pizza", _near_door("pizza"))
	if o.is_empty():
		o = world.orders.make_offer("pizza")
	o["expires"] = 99999.0
	o["limit"] = float(o["limit"]) + 60.0
	o["customer"]["trait"] = "polite"
	o["customer"]["lines"] = [Game.loc("Ура, пицца! Спасибо, курьер!"), Game.loc("Как быстро! Держи на чай.")]
	o["customer"]["tip"] = 1.0
	o["tutorial"] = true
	world.orders.offers.append(o)
	world.orders.changed.emit()
	Sfx.play("notify")


func _near_door(rest: String) -> String:
	var r: Dictionary = Game.orders_data["restaurants"][rest]
	var pk = Vector3(r["pickup"][0], 0, r["pickup"][2])
	var best = ""
	var bd = 1e9
	for d in Game.orders_data["doors"]:
		var dist = pk.distance_to(Vector3(d["pos"][0], 0, d["pos"][2]))
		if dist > 40.0 and dist < bd:
			bd = dist
			best = d["id"]
	return best


func _mentor_5() -> void:
	Game.state["tutorial"] = 5
	Game.state["chapter"] = 2
	Game.save_game()
	world.dialog(MENTOR, Game.loc("Дальше — сам. Цель простая: накопи 300 монет на свой самокат. Он быстрее, но его надо заряжать — станции вон там. А пока можно арендовать в мастерской за %d в день. Удачи, и не давай «Молнии» хватать твои заказы!") % Game.SCOOTER_RENT, [
		[Game.loc("Погнали!"), func(): world.banner(Game.loc("Глава 2. Свой самокат"), Game.loc("Копи монеты, береги рейтинг, обходи неприятности."))],
	])
	Sfx.play("level_up")


## The mentor rings the courier's phone (chapters 3-5 happen away from his cafe).
func mentor_call(text: String, title: String, sub: String) -> void:
	Sfx.play("ring")
	world.dialog(MENTOR + Game.loc(" (звонок)"), text, [[Game.loc("Понял, Михалыч!"), func(): world.banner(title, sub)]])


# ---------------------------------------------------------------- chapters 3-5
func _start_chapter3() -> void:
	Game.state["chapter"] = 3
	Game.state["unlocked"]["city"] = true
	Game.state["ch3_called"] = true
	Game.save_game()
	Sfx.play("level_up")
	mentor_call(Game.loc("Алло! Слыхал? Мост через реку починили! За ним «Сити» — стекло, бетон и офисы. Там обед в полдень, чаевые щедрые, но на входе охрана. Сгоняй, покажи себя: пять доставок — и ты там свой."),
		Game.loc("Глава 3. Деловой центр"), Game.loc("Мост на набережной открыт. Доставь %d заказов в «Сити».") % CITY_GOAL)


func _start_chapter4() -> void:
	Game.state["chapter"] = 4
	Game.state["unlocked"]["berezki"] = true
	Game.state["unlocked"]["gastro"] = true
	Game.save_game()
	Sfx.play("level_up")
	mentor_call(Game.loc("Ну ты даёшь, «Сити» покорил! Теперь ночные смены. Дорогу на «Берёзки» открыли — это за восточным концом проспекта. Ночью заказы дороже, но дворы тёмные, лифты ломаются, а номера домов... сам увидишь. Четыре ночные доставки — и поговорим о твоей мечте."),
		Game.loc("Глава 4. Ночные смены"), Game.loc("Дорога в «Берёзки» открыта. Ночью (после 20:00) — %d доставок.") % NIGHT_GOAL)


func _gastro_call() -> void:
	Game.state["gastro_called"] = true
	Game.state["unlocked"]["gastro"] = true
	Game.save_game()
	mentor_call(Game.loc("Слушай, на западном конце проспекта открыли Гастроквартал! Крытый рынок, пельменная, раменная, гриль, блинная — заказов море. А рядом Большой парк: там люди пикники устраивают, а зимой на пруду каток. Только на мопеде или машине в парк не пустят — пешком или на велике!"),
		Game.loc("Гастроквартал открыт"), Game.loc("Езжай на запад по проспекту: рынок, рестораны и Большой парк."))


func _start_chapter5() -> void:
	Game.state["chapter"] = 5
	Game.save_game()
	Sfx.play("level_up")
	mentor_call(Game.loc("Слушай внимательно. На Часовой площади, рядом с «Вишенкой», сдаётся помещение. Я договорился с хозяином: %d монет — и оно твоё. Только рейтинг держи от %.1f, он справки наводит. Пора открывать свой ресторан!") % [Game.DREAM_PRICE, Game.DREAM_RATING],
		Game.loc("Глава 5. Ресторан мечты"), Game.loc("Накопи %d монет и рейтинг %.1f. Помещение — на Часовой площади.") % [Game.DREAM_PRICE, Game.DREAM_RATING])


func _dream_affordable() -> bool:
	return float(Game.state["money"]) >= Game.DREAM_PRICE and float(Game.state["rating"]) >= Game.DREAM_RATING


func dream_label() -> String:
	var st: String = Game.state.get("dream", "locked")
	if st == "open":
		return ""
	if chapter() < 5:
		return Game.loc("Помещение «Сдаётся»... Тут бы ресторан открыть")
	return Game.loc("Купить помещение под ресторан: %d мон. (рейтинг от %.1f)") % [Game.DREAM_PRICE, Game.DREAM_RATING]


func dream_action() -> void:
	if chapter() < 5:
		world.toast(Game.loc("Дверь заколочена. Табличка: «Сдаётся». Когда-нибудь..."), 2.5)
		return
	if not _dream_affordable():
		world.toast(Game.loc("Нужно %d монет (у тебя %s) и рейтинг от %.1f (у тебя %.2f).") % [Game.DREAM_PRICE, Game.money_text(), Game.DREAM_RATING, float(Game.state["rating"])], 3.0)
		Sfx.play("fail")
		return
	world.dialog(Game.loc("Хозяин помещения"), Game.loc("— Михалыч за тебя поручился. %d монет — и ключи твои. По рукам?") % Game.DREAM_PRICE, [
		[Game.loc("По рукам!"), func(): buy_dream()],
		[Game.loc("Ещё подумаю"), func(): pass],
	])


func buy_dream() -> void:
	Game.spend(float(Game.DREAM_PRICE))
	Game.state["dream"] = "open"
	Game.save_game()
	world.apply_dream()
	Sfx.play("level_up")
	world.banner(Game.loc("Ресторан «Горячая сумка» открыт!"), Game.loc("Вывеска горит, повар на месте. Первый заказ — от самого строгого критика города..."))
	world.get_tree().create_timer(4.0).timeout.connect(func(): _check_quests())


func restaurant_income() -> int:
	var inc = int(40 + max(0.0, float(Game.state["rating"]) - 4.0) * 60.0 + 6 * Game.state.get("keepsakes", []).size())
	Game.earn(float(inc))
	return inc


func on_hour(h: int) -> void:
	_check_quests()
	if step() >= 5 and h >= 9 and h <= 21 and randf() < 0.35 and world.screens.top_name() == "":
		banter()


func banter() -> void:
	if _banter_left.is_empty():
		_banter_left = Game.loc_tree(BANTER).duplicate()
		_banter_left.shuffle()
	var line: String = _banter_left.pop_back()
	Sfx.play("ring", 0.5)
	world.toast(Game.loc(MENTOR) + ": " + line, 6.0)
	Sfx.say("mikhalych", line)


# ---------------------------------------------------------------- order hooks
func on_accept(_o: Dictionary) -> void:
	if step() == 1:
		Game.state["tutorial"] = 2


func on_pickup(_o: Dictionary) -> void:
	if step() == 2:
		Game.state["tutorial"] = 3


func on_deliver(o: Dictionary, res: Dictionary) -> void:
	if step() == 3:
		Game.state["tutorial"] = 4
	var q: String = o.get("quest", "")
	if q != "":
		Game.state["quests"][q] = "done"
		var qd: Dictionary = Game.orders_data["quests"][q]
		Game.earn(float(qd["reward"]))
		var ks = Game.ui_keepsakes.get(q, [])
		if not ks.is_empty() and not (q in Game.state["keepsakes"]):
			Game.state["keepsakes"].append(q)
			world.banner(Game.loc("Квест выполнен: ") + qd["title"], Game.loc("+%d монет и подарок для будущего ресторана: «%s».") % [int(qd["reward"]), ks[0]])
		else:
			world.banner(Game.loc("Квест выполнен: ") + qd["title"], Game.loc("Награда +%d монет. Клиент тебя запомнил!") % int(qd["reward"]))
		_weekly_add("quest", 1)
		Sfx.play("level_up")
		if q == "guard_coffee":
			Game.state["pass"] = true
			world.get_tree().create_timer(3.0).timeout.connect(func(): world.banner(Game.loc("Пропуск получен!"), Game.loc("Виктор выписал тебе пропуск во все башни «Сити». Больше никаких проверок на входе.")))
		if q == "critic":
			Game.state["ending_seen"] = true
			Game.save_game()
			world.get_tree().create_timer(1.5).timeout.connect(func(): world.screens.open_ending())
	# chapter progress
	if here() == "berezki":
		_add_progress("berezki")
	if here() == "gastro":
		_add_progress("gastro")
	if chapter() == 3 and here() == "city":
		if _add_progress("city") >= CITY_GOAL:
			world.get_tree().create_timer(2.5).timeout.connect(func(): _start_chapter4())
		else:
			world.toast(Game.loc("Глава 3: доставок в «Сити» %d / %d") % [progress("city"), CITY_GOAL], 2.5)
	if chapter() == 4 and here() == "berezki" and world.daynight.hour >= NIGHT_FROM:
		if _add_progress("night") >= NIGHT_GOAL:
			world.get_tree().create_timer(2.5).timeout.connect(func(): _start_chapter5())
		else:
			world.toast(Game.loc("Глава 4: ночных доставок %d / %d") % [progress("night"), NIGHT_GOAL], 2.5)
	_daily_progress(res)
	_check_quests()


func on_buy(id: String) -> void:
	if id == "scooter" and chapter() == 2:
		Game.state["chapter"] = 3
		world.banner(Game.loc("Глава 2 пройдена!"), Game.loc("Свой самокат! Михалыч сейчас позвонит..."))
		Sfx.play("level_up")
		world.get_tree().create_timer(3.5).timeout.connect(func(): _start_chapter3())
	if id == "rack":
		_check_quests()


## Offer at most one quest at a time in the current district when its conditions are met.
func _check_quests() -> void:
	var qs: Dictionary = Game.state["quests"]
	var data: Dictionary = Game.orders_data.get("quests", {})
	# the chapter 5 story quest never waits behind a side quest
	if data.has("critic") and here() == "old_town" and chapter() >= 5 and Game.state.get("dream", "locked") == "open" and Game.quest_state("critic") == "locked":
		qs["critic"] = "offered"
		_quest_offer("critic")
		return
	for q in data.keys():
		if Game.quest_state(q) == "offered":
			return
	var ch = chapter()
	var d = here()
	var rack = Game.upgrade_level("rack") > 0
	var hour: float = world.daynight.hour
	var avail = {
		"cake": d == "old_town" and ch >= 2 and int(Game.state["stats"]["delivered"]) >= 3,
		"office_lunch": d == "old_town" and ch >= 2 and rack,
		"critic": d == "old_town" and ch >= 5 and Game.state.get("dream", "locked") == "open",
		"guard_coffee": d == "city" and ch >= 3 and not Game.state.get("pass", false),
		"board_lunch": d == "city" and ch >= 3 and rack and progress("city") >= 2,
		"no_lift": d == "berezki" and ch >= 4,
		"hidden_corpus": d == "berezki" and ch >= 4 and progress("berezki") >= 1,
		"night_gamers": d == "berezki" and ch >= 4 and hour >= 21.0,
		"market_fish": d == "gastro" and ch >= 4,
		"park_picnic": d == "gastro" and ch >= 4 and progress("gastro") >= 1 and world.daynight.snow_cover < 0.5,
		"skater_cocoa": d == "gastro" and ch >= 4 and world.daynight.snow_cover > 0.5,
	}
	for q in ["critic", "guard_coffee", "cake", "no_lift", "night_gamers", "hidden_corpus", "office_lunch", "board_lunch",
			"market_fish", "skater_cocoa", "park_picnic"]:
		if data.has(q) and bool(avail.get(q, false)) and Game.quest_state(q) == "locked":
			qs[q] = "offered"
			_quest_offer(q)
			return


func _quest_offer(q: String) -> void:
	var qd: Dictionary = Game.orders_data["quests"][q]
	var o: Dictionary = world.orders.make_offer(qd["restaurant"], "", qd["giver"])
	if o.is_empty():
		return
	o["quest"] = q
	o["expires"] = 99999.0
	var r: Dictionary = Game.orders_data["restaurants"][qd["restaurant"]]
	for it in r["items"]:
		if it[0] == qd["item"]:
			o["item"] = it
	match q:
		"office_lunch", "board_lunch":
			o["item"] = ["lunch", Game.loc("Обед на 20 персон"), "drink", 3.0]
			o["pay"] = float(o["pay"]) * 2.5
			o["needs"] = "rack"
		"cake":
			o["item"] = ["cake", Game.loc("Торт на день рождения"), "fragile", 1.5]
		"no_lift":
			o["flags"]["broken_lift"] = true
			o["floor"] = int(o["door"]["floors"])
			o["limit"] = float(o["limit"]) + 40.0
		"night_gamers":
			o["limit"] = float(o["limit"]) * 0.75
		"hidden_corpus":
			o["flags"]["no_gps"] = true
			o["limit"] = float(o["limit"]) + 90.0
		"guard_coffee":
			o["floor"] = 1
		"market_fish":
			o["limit"] = float(o["limit"]) * 0.85
		"park_picnic":
			o["item"] = ["picnic", Game.loc("Шашлык для пикника"), "hot", 1.5]
		"skater_cocoa":
			o["item"] = ["cocoa", Game.loc("Какао на всю команду"), "drink_hot", 1.2]
		"critic":
			o["pay"] = float(o["pay"]) * 3.0
			o["limit"] = float(o["limit"]) + 30.0
			o["item"] = ["dream", Game.loc("Ужин для критика"), "hot", 2.0]
	world.orders.offers.append(o)
	world.orders.changed.emit()
	world.banner(Game.loc("Новый квест: ") + qd["title"], qd["text"])
	Sfx.play("notify")


func resume_quests() -> void:
	# re-offer quests of this district that were offered but not finished when the game was saved
	var data: Dictionary = Game.orders_data.get("quests", {})
	for q in data.keys():
		if Game.quest_state(q) == "offered":
			_quest_offer(q)


# ---------------------------------------------------------------- ranks
func on_rank_up(r: int) -> void:
	var rk: Dictionary = Game.ui_ranks[r]
	Sfx.play("level_up")
	world.banner(Game.loc("Новое звание: %s!") % rk["title"], rk["perk"])
	if r == Game.RANKS.size() - 1:
		Game.state["look"]["bag"] = Game.BAG_GOLD
		world.player.apply_look()
		Game.save_game()
		world.get_tree().create_timer(4.0).timeout.connect(func(): mentor_call(
			Game.loc("Слышал? Весь город говорит: «Курьер-легенда»! Я тридцать лет до такого шёл, а ты — за пару недель. Держи золотую сумку, заслужил!"),
			Game.loc("Михалыч звонит"), Game.loc("Курьер-легенда")))


# ---------------------------------------------------------------- weekly tasks (ТЗ §9: daily and weekly tasks)
func week() -> int:
	return int((int(Game.state["day"]) - 1) / 7)


func new_weekly() -> void:
	var w = week()
	var k = 1.0 + 0.25 * w
	Game.state["weekly"] = [
		{"id": "deliver", "text": Game.loc("Доставь %d заказов за неделю") % int(25 * k), "goal": int(25 * k), "have": 0, "reward": int(80 * k), "done": false},
		{"id": "ontime", "text": Game.loc("Доставь %d заказов без опозданий") % int(18 * k), "goal": int(18 * k), "have": 0, "reward": int(60 * k), "done": false},
		{"id": "quest", "text": Game.loc("Выполни квест постоянного клиента"), "goal": 1, "have": 0, "reward": int(50 * k), "done": false},
	]
	Game.state["week"] = w


func _weekly_add(id: String, v: int) -> void:
	if int(Game.state.get("week", -1)) != week():
		new_weekly()
	for t in Game.state["weekly"]:
		if t["done"] or t["id"] != id:
			continue
		t["have"] = int(t["have"]) + v
		if int(t["have"]) >= int(t["goal"]):
			t["done"] = true
			Game.earn(float(t["reward"]))
			world.toast(Game.loc("Задание недели выполнено: %s (+%d)") % [Game.task_text(t, true), int(t["reward"])], 3.5)
			Sfx.play("level_up", 0.7)


# ---------------------------------------------------------------- daily tasks
func new_daily() -> void:
	Game.state["daily"] = [
		{"id": "deliver", "text": Game.loc("Доставь 4 заказа"), "goal": 4, "have": 0, "reward": 15, "done": false},
		{"id": "five", "text": Game.loc("Получи 3 оценки «5 звёзд»"), "goal": 3, "have": 0, "reward": 15, "done": false},
		{"id": "tips", "text": Game.loc("Собери 10 монет чаевых"), "goal": 10, "have": 0, "reward": 12, "done": false},
	]
	Game.state["daily_day"] = int(Game.state["day"])


func _daily_progress(res: Dictionary) -> void:
	_weekly_add("deliver", 1)
	if not res["late"]:
		_weekly_add("ontime", 1)
	for t in Game.state["daily"]:
		if t["done"]:
			continue
		match t["id"]:
			"deliver":
				t["have"] = int(t["have"]) + 1
			"five":
				if int(res["stars"]) >= 5:
					t["have"] = int(t["have"]) + 1
			"tips":
				t["have"] = int(t["have"]) + int(res["tip"])
		if int(t["have"]) >= int(t["goal"]):
			t["done"] = true
			Game.earn(float(t["reward"]))
			world.toast(Game.loc("Задание дня выполнено: %s (+%d)") % [Game.task_text(t, false), int(t["reward"])], 3.0)
			Sfx.play("level_up", 0.6)
