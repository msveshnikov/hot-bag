# Персонажи из Tripo (2026-12-19)

Отправлены в Tripo Studio: text_to_model, Smart Mesh Nexus v2 (`Nexus-v2.0-20260801`), текстура, symmetry, A-поза, мультяшный низкополигональный стиль.
Ключ идемпотентности: `hotbag-<имя>-v1`.

| Персонаж | task_id |
|---|---|
| courier_m | 01a29015-eee7-7d6d-ac2e-1ee5197cf26a |
| courier_f | 01a29016-0f9d-729e-ad6c-679c94b0d768 |
| mentor (Михалыч) | 01a29016-1218-799d-a621-17940e8788f0 |
| guard | 01a29016-148c-780a-a6b7-cda17f78a04f |
| oldman | 01a29016-65a4-799c-8a42-b59539281e40 |
| office | ~~01a29016-680c-78d2-b517-71e0de81120c~~ (6 рук) → v2: 01a29023-271a-79bb-9659-cab2b7874ca3 |
| student | 01a29016-6b02-7b67-89e2-b91501aecca7 |
| mom | 01a29016-6dba-7d3c-b009-a00cc47eb321 |
| grandma | 01a29016-7028-7d73-8e9d-c1eb692afa5c |
| tourist | 01a29016-72da-7d70-9100-e721b3992ad1 |
| cook | 01a29016-758e-772c-bf79-f62c089acd25 |
| police | 01a29016-7848-7ec3-8561-359fe242d323 |
| thief | 01a29016-7af5-7cdf-943d-6b0105b20283 |

Курьеры перегенерированы без кепки и сумки (их надевает игра): courier_m v2, courier_f v3 (ключи `-v2`/`-v3`;
в v2 у девушки всё равно был рюкзак, в v3 промпт описывает «гладкую спину» без слова backpack).

## Как это собрано
1. `tripo_rig_model` (biped, mixamo) → `tripo_export_model` (glb, текстура 1024) → `blender/tripo_src/<имя>.glb`.
2. `blender -b --factory-startup -P build_tripo_chars.py [-- --only a,b --anims idle,walk --no-render]`:
   поворот и масштаб под рост из `CHARS`, руки в A-позу, перенос на наш 20-костный скелет (веса mixamo → наши
   кости), 40 процедурных анимаций из `build_characters.LIB`, экспорт `assets/characters/<имя>.gltf`.
3. Курьеры: кепка, шлемы, сумка, коробка и телефон — старые (из `build_characters`), подогнаны под новую голову
   (масштаб по черепу) и спину; лямки сумки строятся заново по поверхности куртки (`fit_straps`). На каждый головной убор — shape key `fit_ACC_<убор>`: волосы уходят под него,
   игра включает нужный (`Chars.fit_hats`). Куртка перекрашивается шейдером `assets/characters/jacket.gdshader`
   по маске `chr_courier_<m|f>_mask.png` (R — куртка, G — яркость складок).
4. Причёски курьеров теперь часть модели: выбор причёски из мастерской убран.
