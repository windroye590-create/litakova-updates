# Літакова: пілот Supabase

Окремий дослідний проєкт для перевірки затримки «Почати» та «Завершити».
Робочий Google Apps Script, таблиці, `source/`, `updates.txt` та stable EXE не змінюються.
Усі питання, група й облікові записи — умовні. Дані з Razom не читаються.

Стан на 2026-11-28: 29 локальних перевірок пройшли (11 API/контролер,
5 PostgreSQL/доступ/таймер, 6 реальний інтерфейс Chromium, 7 Edge gateway),
окремо перевірено пакування та ізоляцію Windows EXE. Хмарного проєкту ще
немає: чекаємо створення користувачем організації «Комісії». Хмарні заміри
й навантажувальний тест 50 одночасних курсантів **ще не виконано**.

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
Без `.private/project.json` генератор дозволяє тільки явний режим `--local-fixture`;
EXE з такого запуску перевіряє пакування, але його не можна видавати за готовий
хмарний клієнт або надсилати користувачам для роботи.

## Перевірка хмари

Після створення окремого безкоштовного проєкту в обраній користувачем
організації: перевірити `ACTIVE_HEALTHY`, структуру й відсутність робочих даних;
застосувати перевірений SQL, завантажити умовний seed, розгорнути `pilot-api`
з `verify_jwt=false` (застосунок перевіряє свої сесії), виконати security/performance
advisors. Зберегти лише endpoint у `.private/project.json`, формат:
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
