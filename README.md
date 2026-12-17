# Тайловий сервіс Martin на Windows

Цей каталог є еталонним прикладом розгортання тайлового сервісу на Vesta. Martin 2.1.0 читає архів OpenMapTiles `merged.osm.pmtiles`, віддає векторні тайли MVT і рендерить PNG розміром 256 × 256 пікселів у трьох стилях. IIS приймає HTTPS-запити на `vesta.xenon.local` і передає їх до Martin на `127.0.0.1:3003`. Portal for ArcGIS 10.7.1 використовує PNG як підкладку.

| Ресурс | URL |
| --- | --- |
| Перевірка стану Martin на сервері | `http://127.0.0.1:3003/tms/health` |
| TileJSON | `https://vesta.xenon.local/tms/osm` |
| Векторні тайли MVT | `https://vesta.xenon.local/tms/osm/{z}/{x}/{y}` |

| Стиль | MapLibre | PNG для Portal |
| --- | --- | --- |
| `osm` — OSM OpenMapTiles | `https://vesta.xenon.local/tms/style/osm` | `https://vesta.xenon.local/tms/style/osm/{level}/{col}/{row}.png` |
| `light` — Positron | `https://vesta.xenon.local/tms/style/light` | `https://vesta.xenon.local/tms/style/light/{level}/{col}/{row}.png` |
| `dark` — Dark Matter | `https://vesta.xenon.local/tms/style/dark` | `https://vesta.xenon.local/tms/style/dark/{level}/{col}/{row}.png` |

## 1. Підготуйте сервер

На Vesta каталог розміщено в `D:\xenon\tms`. Для розгортання на іншому сервері скопіюйте каталог зі збереженням структури.

```text
D:\xenon\tms\
├── iis\
│   ├── requestRouter_amd64.msi
│   ├── rewrite_amd64_en-US.msi
│   └── web.config
├── styles\
│   ├── dark-icons\
│   ├── dark.json
│   ├── light-icons\
│   ├── light.json
│   ├── osm-icons\
│   └── osm.json
├── LICENSES
├── martin.exe
├── martin.yaml
├── merged.osm.pmtiles
├── README.md
└── start.bat
```

[start.bat](start.bat) переходить у власний каталог і запускає `martin.exe` з [martin.yaml](martin.yaml). Конфігурація використовує відносні шляхи до `merged.osm.pmtiles`, стилів і піктограм, а також абсолютні шляхи до чотирьох накреслень Arial у `C:\Windows\Fonts`. Якщо файли шрифтів розташовано в іншому місці, оновіть `fonts.paths`. Архів займає близько 13 ГіБ і містить тайли для масштабів `z=0–14`.

Підготуйте Windows із IIS. На Vesta використовується **Default Web Site**. У **IIS Manager → Sites → назва сайту → Bindings** перевірте прив’язку HTTPS на порту 443 і сертифікат для `vesta.xenon.local`. Клієнти карти мають отримувати адресу цього імені через DNS і довіряти сертифікату. [Прив’язки сайтів IIS](https://learn.microsoft.com/en-us/iis/configuration/system.applicationhost/sites/site/bindings/)

## 2. Запустіть Martin і перевірте його локально

У PowerShell на сервері запустіть Martin і залиште вікно відкритим.

```powershell
Set-Location 'D:\xenon\tms'
.\martin.exe --version
.\start.bat
```

В іншому вікні PowerShell виконайте перевірки.

```powershell
curl.exe -fsS http://127.0.0.1:3003/tms/health
(curl.exe -fsS http://127.0.0.1:3003/tms/osm | ConvertFrom-Json).tiles
(curl.exe -fsS http://127.0.0.1:3003/tms/style/osm | ConvertFrom-Json).name
curl.exe -fsS -o NUL -w "HTTP %{http_code}, %{content_type}`n" http://127.0.0.1:3003/tms/sprite/osm.png
curl.exe -fsS -o NUL -w "HTTP %{http_code}, %{content_type}`n" http://127.0.0.1:3003/tms/style/osm/0/0/0.png
```

Очікувані результати в порядку команд — `OK`, шаблон тайлів із префіксом `/tms/osm`, назва стилю `OSM OpenMapTiles` та `HTTP 200, image/png` для набору піктограм і тайла. Після зміни `martin.yaml` або додавання джерела, стилю чи шрифту зупиніть Martin у його вікні через `Ctrl+C` і знову запустіть `start.bat`. Описаний запуск є ручним, тому після перезавантаження Windows запустіть Martin знову. [Стилі Martin](https://maplibre.org/martin/sources-styles/)

## 3. Увімкніть зворотний проксі в IIS

1. Якщо модулі ще не встановлено, з правами адміністратора запустіть [rewrite_amd64_en-US.msi](iis/rewrite_amd64_en-US.msi) для **IIS URL Rewrite x64**, потім [requestRouter_amd64.msi](iis/requestRouter_amd64.msi) для **Application Request Routing 3.0 x64**. [URL Rewrite](https://www.iis.net/downloads/microsoft/url-rewrite), [ARR 3.0](https://www.iis.net/downloads/microsoft/application-request-routing)
2. Відкрийте IIS Manager. На рівні сервера **VESTA** відкрийте **Application Request Routing Cache → Server Proxy Settings**, позначте **Enable proxy** і натисніть **Apply**. [Налаштування зворотного проксі IIS](https://learn.microsoft.com/en-us/iis/extensions/url-rewrite-module/reverse-proxy-with-url-rewrite-v2-and-application-request-routing)
3. У **Default Web Site → URL Rewrite → View Server Variables** дозвольте `HTTP_X_FORWARDED_PROTO` і `HTTP_X_FORWARDED_HOST`. Це потрібно, щоб правило могло встановити ці заголовки, а Martin повертав зовнішню адресу HTTPS у TileJSON і стилі. [Дозволені змінні URL Rewrite](https://learn.microsoft.com/en-us/iis/extensions/url-rewrite-module/url-rewrite-module-20-configuration-reference#setting-request-headers-and-server-variables)
4. Відкрийте корінь сайту через **Default Web Site → Explore**. На Vesta це `C:\inetpub\wwwroot`. Якщо в корені ще немає `web.config`, скопіюйте туди [iis/web.config](iis/web.config). Якщо файл уже існує, додайте правило **Martin OSM tiles** до секції `<configuration><system.webServer><rewrite><rules>` або оновіть наявне однойменне правило. Збережіть інші правила сайту. Якщо загальне правило перехоплює всі URL, розмістіть правило Martin вище.
5. Якщо повторюєте налаштування на іншому хості, замініть `vesta.xenon.local` у заголовку `HTTP_X_FORWARDED_HOST`, у регулярному виразі для `HTTP_HOST` і в URL для Portal. Якщо змінили порт Martin, також змініть порт у дії `Rewrite`.

Правило приймає HTTPS-запити до `/tms/osm` і його векторних тайлів, до JSON і PNG стилів у `/tms/style/`, гліфів у `/tms/font/` та піктограм у `/tms/sprite/`. IIS передає їх на `http://127.0.0.1:3003/{R:0}` разом із префіксом `/tms`. У полі **Match URL** початкового `/` немає, оскільки правило стоїть у корені сайту. Для серверного рендерингу Martin використовує локальні шрифти та піктограми. [Область дії правил URL Rewrite](https://learn.microsoft.com/en-us/iis/extensions/url-rewrite-module/url-rewrite-module-configuration-reference#rewrite-rules-scope)

## 4. Перевірте HTTPS

Виконайте команди на комп’ютері, з якого відкриваєте карту.

```powershell
(curl.exe -fsS https://vesta.xenon.local/tms/osm | ConvertFrom-Json).tiles
(curl.exe -fsS https://vesta.xenon.local/tms/style/osm | ConvertFrom-Json).sources.osm.url
curl.exe -fsS -o NUL -w "HTTP %{http_code}, %{content_type}`n" https://vesta.xenon.local/tms/osm/0/0/0
curl.exe -fsS -o NUL -w "HTTP %{http_code}, %{content_type}`n" https://vesta.xenon.local/tms/style/osm/0/0/0.png
```

Перші дві команди мають показати зовнішні адреси `https://vesta.xenon.local/tms/osm/{z}/{x}/{y}` та `https://vesta.xenon.local/tms/osm`. Обидва запити тайлів мають повернути `HTTP 200`. Для MVT очікується `application/x-protobuf`, для PNG — `image/png`. Для візуальної перевірки підписів відкрийте [тайл Києва з назвами вулиць](https://vesta.xenon.local/tms/style/osm/14/9581/5524.png) і [тайл із номерами будинків](https://vesta.xenon.local/tms/style/osm/16/38324/22098.png).

## 5. Додайте підкладку в Portal for ArcGIS 10.7.1

1. Відкрийте карту в Map Viewer і виберіть **Add → Add Layer from Web → A Tile Layer**.
2. У полі **URL** вставте шаблон PNG для вибраного стилю з таблиці на початку. Нижче наведено URL для `osm`. `{level}` відповідає масштабу `z`, `{col}` — координаті `x`, а `{row}` — координаті `y`.

   ```text
   https://vesta.xenon.local/tms/style/osm/{level}/{col}/{row}.png
   ```

3. У **Title** введіть назву вибраного стилю. У **Credits** вкажіть `© OpenMapTiles, © OpenStreetMap contributors`. Для Positron і Dark Matter вкажіть також назву стилю та авторів оформлення `Stamen Design і Paul Norman для CARTO`.
4. Позначте **Use as Basemap**, натисніть **Add Layer** і збережіть карту.

Для **A Tile Layer** використовуйте PNG у Web Mercator. URL MVT і TileJSON потрібні клієнтам, які підтримують ці формати. Якщо потрібен векторний шар саме в Portal 10.7.1, опублікуйте **Hosted Vector Tile Layer** з ArcGIS Pro або пакета `.vtpk`. [Додавання тайлового шару в Portal 10.7](https://enterprise.arcgis.com/en/portal/10.7/use/add-layers.htm), [публікація векторних тайлів](https://enterprise.arcgis.com/en/portal/10.6/use/publish-vector-tiles.htm)

## 6. Змінюйте підписи у стилі

Стиль `osm` зібрано з офіційних шарів OSM OpenMapTiles. Для локального розгортання джерело тайлів, шрифти й піктограми підключено через Martin. Для мовних підписів використовується `name:uk` перед `name`. Мінімальний масштаб номерів будинків і показ назв парків на детальних масштабах збережено з попереднього стилю. [Офіційний стиль](https://openmaptiles.org/styles/osm-openmaptiles/), [ліцензія OpenMapTiles](LICENSES).

Стиль `light` використовує палітру й шари Positron, локальні піктограми і шрифт Arial. Для назв збережено пріоритет `name:uk`. До підписів Positron додано назви річок, громадських місць і номери будинків із попередньої версії `light`. [Positron в OpenMapTiles](https://openmaptiles.org/styles/positron/), [ліцензії](LICENSES).

Стиль `dark` використовує палітру й шари Dark Matter, локальні піктограми та шрифт Arial. Він зберігає пріоритет `name:uk`, підписи річок, громадських місць і номери будинків. В обох темах для назв громадських місць задано `minzoom` 14, для номерів будинків 15. Назви громадських будівель беруться з точок інтересу `poi`. [Dark Matter в OpenMapTiles](https://openmaptiles.org/styles/dark-matter/), [ліцензії](LICENSES).

| Підписи | Шар OpenMapTiles | Мінімальний масштаб у стилі |
| --- | --- | --- |
| Населені пункти | `place` | `z=3` для столиць, `z=4` для міст, `z=6` для містечок, `z=8` для сіл |
| Назви доріг | `transportation_name` | `z=11` |
| Номери будинків | `housenumber` | `z=15` |
| Водойми | `water_name` | Залежить від геометрії підпису |
| Річки | `waterway` | `z=3` за наявності даних |
| Парки й природоохоронні території | `park` | `z=7` для національних парків, `z=9` для решти |
| Великі аеропорти | `aerodrome_label` | `z=8` |
| Гірські вершини | `mountain_peak` | Залежить від даних і рангу |
| Транспорт, заклади та інші орієнтири | `poi` | Залежить від категорії |

Щоб змінити масштаб появи, відредагуйте `minzoom` потрібного шару. Підписи з’являються там, де є відповідні дані в архіві й достатньо місця на карті. У перевіреному архіві TileJSON вказує максимальний нативний масштаб `z=14`. На більших масштабах Martin використовує вже наявні векторні дані і може показати номери будинків, якщо вони є в цих тайлах. Якщо браузер ще показує старі PNG, оновіть сторінку через `Ctrl+F5`. [Властивості шарів MapLibre](https://maplibre.org/maplibre-style-spec/layers/)

## Діагностика

| Симптом | Що перевірити |
| --- | --- |
| Локальний `/tms/health` недоступний | Перевірте вікно Martin, розташування архіву й конфігурації та порт `127.0.0.1:3003`. |
| Локальний тайл повертає `200`, через HTTPS отримуєте сторінку IIS `404` | Перевірте, що правило є у потрібному сайті та що ім’я хоста, прив’язка HTTPS і шаблон шляху збігаються. |
| `500.19`, код `0x8007000d` | Якщо деталі IIS повідомляють про відсутній кореневий тег, замініть окремий фрагмент `<rule>` повним `web.config` із коренем `<configuration>`. Якщо IIS повідомляє про невідому секцію `rewrite`, перевірте встановлення URL Rewrite. |
| IIS повідомляє, що змінну сервера не дозволено встановлювати | Додайте обидві змінні `HTTP_X_FORWARDED_*` із кроку 3 до **View Server Variables**. |
| `502` через IIS | Перевірте локальний `/tms/health`, порт у дії **Rewrite** та **Enable proxy** в ARR. |
| `404 No such style exists` від Martin | Перевірте запис вибраного стилю в `styles.sources` та наявність відповідного JSON у каталозі `styles`, потім перезапустіть Martin. |
| Стиль доступний, а PNG локально не віддається | Перевірте підтримку рендерингу в збірці Martin, `styles.rendering.enabled` і повідомлення в консолі. |
| PNG є, а підписів немає | Перевірте масштаб, шляхи до файлів Arial і чи є дані для вибраної ділянки. Після зміни списку шрифтів перезапустіть Martin. |

Команди для перевірки чинної конфігурації IIS з PowerShell на сервері.

```powershell
$iis = Join-Path $env:windir 'System32\inetsrv\appcmd.exe'
& $iis list site
& $iis list config /section:system.webServer/proxy
& $iis list config 'Default Web Site/' /section:system.webServer/rewrite/allowedServerVariables
& $iis list config 'Default Web Site/' /section:system.webServer/rewrite/rules
```
