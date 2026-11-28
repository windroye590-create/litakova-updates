# Літакова: пілот Supabase

Окремий дослідний проєкт для перевірки затримки «Почати» та «Завершити».
Робочий Google Apps Script, таблиці, `source/`, `updates.txt` та stable EXE не змінюються.
Усі питання, група й облікові записи — умовні. Дані з Razom не читаються.

Стан на 2026-11-28: 29 локальних перевірок пройшли (11 API/контролер,
5 PostgreSQL/доступ/таймер, 6 реальний інтерфейс Chromium, 7 Edge gateway).
Далі 11 API/контролер і 6 браузерних сценаріїв пройшли з реальним Supabase.
Користувач створив порожній проєкт **Litakova** (`htzcazedeekoleakdvfq`)
усередині організації **Razom**, Free, регіон **eu-west-1**. Пілот розгорнуто
в ньому. Окрему організацію не створено; наявний проєкт Razom не змінювався.

Навантажувальний тест: 50 одночасних курсантів, 550 успішних HTTP-запитів,
0 помилок; 204 результати = 204 унікальні пари курсант/тест, 25 200 відповідей
оцінено. Умовні відповіді зіставлено з очікуваним результатом 100%.

| Тест, 50 одночасних курсантів | Початок p50 / p95 | Завершення p50 / p95 |
| --- | --- | --- |
| Тренування, 50 питань | 0,936 / 1,298 с | 0,667 / 0,898 с |
| Іспит, 50 питань | 0,496 / 0,689 с | 0,710 / 0,911 с |
| Тренування, 200 питань | 0,634 / 0,841 с | 2,409 / 3,643 с |
| Іспит, 200 питань | 0,655 / 0,847 с | 2,516 / 3,929 с |

Це end-to-end RPC заміри із Codex cloud через його HTTPS proxy до реального
Supabase. Це не замір із ПК користувача, не одночасне випробування 50 Windows
EXE і не порівняння зі швидкістю робочого Google. 50/200 питань — текстові
умовні приклади; фото, великі реальні матеріали та довгий простій Free не тестувалися.
Файли доказів — `evidence/live-*.json`; ключів і паролів у них немає.
Security advisor: лише INFO про RLS без політик у закритій private-схемі
([пояснення](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy)).
Це очікуваний default deny; клієнтські ролі не мають ні schema/table доступу,
ні EXECUTE на privileged RPC. Performance advisor: INFO про ще не використані
індекси нової бази ([пояснення](https://supabase.com/docs/guides/database/database-linter?lint=0005_unused_index)).

Сам Windows EXE пройшов 5 нативних перевірок: запуск, окремий порт/папка,
вимкнений updater, реальний WinHTTP запит до Supabase та передача відмови
автентифікації. Canary у папці робочої програми залишився незмінним.
[Успішний CI](https://github.com/windroye590-create/litakova-updates/actions/runs/46179056380).
У приватний ZIP для користувача покладено саме EXE з цього CI; SHA-256:
`b43aae43f38d1cd5a2fd015a77a166820137f835742c99f885ec2c57a09326c4`.
Демоакаунт `pilot-cadet` після перевірок очищено від його двох умовних робіт
і підготовлено для пробного проходження. Пароль є тільки у приватній інструкції;
публічний репозиторій його не містить. Інші результати навантажувальних
перевірок збережено як умовну історію інструктору.

Пілот підтримує вхід, приватне локальне сховище, каталог, тренування,
іспит із серверним таймером, збереження/передачу між ПК, оцінювання,
повторну доставку результату та перегляд результатів.
Редагування курсантів, банк питань, письмова перевірка, друк, імпорт,
видалення й автоматичні оновлення не перенесено. Це не повна заміна робочого сервера.

Схема private + RLS не доступна анонімному клієнту. Публічна Edge Function
використовує чинний challenge/proof протокол застосунку; кожну сесію та
доступ до роботи перевіряє транзакційний SQL router. RPC доступний тільки
server-side service role. `SECURITY DEFINER` не використовується.
Підтримано новий server-side secret key і старий service_role env як fallback;
жоден із них не потрапляє у клієнт або Git. На ПК дані пілота мають окрему
папку та локальний порт. Вбудований stable updater фізично замінено заглушкою.

## Відтворення локально

```sh
docker run -d --name litakova-pilot-postgres -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine
node supabase-pilot/tools/seed.mjs
python3 supabase-pilot/tools/local-db.py --initialize
node supabase-pilot/tests/core.mjs
python3 supabase-pilot/tools/prepare-client.py --local-fixture
LITAKOVA_CHROMIUM_EXECUTABLE=/usr/bin/chromium node supabase-pilot/tests/ui.mjs
node supabase-pilot/tests/database.mjs
node supabase-pilot/tests/edge.mjs
python3 supabase-pilot/build/client/build_windows.py
python3 supabase-pilot/tests/client.py
```

Docker fixture не публікує порт; `trust` застосовується тільки всередині цього контейнера.
Тест `--initialize` очищає тільки цей локальний контейнер.
Повторний запуск core/UI потребує чистого seed, бо один тест допускає одну спробу.
Результати локальних перевірок **не є** замірами швидкості Supabase через інтернет.
Endpoint без секретів збережено в `project.json`; приватний override допускається
у `.private/project.json`. Без обох конфігурацій генератор дозволяє тільки `--local-fixture`;
EXE з такого запуску перевіряє пакування, але його не можна видавати за готовий
хмарний клієнт або надсилати користувачам для роботи.

## Перевірка хмари

Після створення окремого безкоштовного проєкту в обраній користувачем
організації: перевірити `ACTIVE_HEALTHY`, структуру й відсутність робочих даних;
застосувати перевірений SQL, завантажити умовний seed, розгорнути `pilot-api`
з `verify_jwt=false` (застосунок перевіряє свої сесії), виконати security/performance
advisors. Зберегти endpoint у `.private/project.json`, формат:
`{"endpoint":"https://PROJECT_REF.supabase.co/functions/v1/pilot-api"}`.

```sh
PILOT_LIVE=1 node supabase-pilot/tests/core.mjs
python3 supabase-pilot/tools/prepare-client.py
PILOT_LIVE=1 LITAKOVA_CHROMIUM_EXECUTABLE=/usr/bin/chromium node supabase-pilot/tests/ui.mjs
PILOT_LIVE=1 node supabase-pilot/tests/load.mjs
python3 supabase-pilot/build/client/build_windows.py
```

Не запускати production `release.yml` для цього пілота. Не переносити дані
або користувачів до завершення окремої оцінки сумісності/відновлення/резервних копій.
Free може засинати після бездіяльності та має квоти; холодний запуск оцінюється окремо.
