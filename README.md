# MVP «Сервіс виклику побутових майстрів»

Практична робота 6 · Бузова Кіра, Рябоконь Катерина, Васильчук Іванна

Працюючий прототип архітектури, яку ми спроєктували: усі 8 контейнерів рівня 2, усі 27 компонентів Backend API з рівня 3 і всі 43 функції логічної діаграми.

- **Мобільний застосунок** (Flutter) — для клієнта й майстра. Для демонстрації збирається як веб-версія за посиланням.
- **Веб-панель персоналу** (React + TypeScript, компоненти shadcn/ui на Tailwind) — для оператора підтримки й адміністратора.
- **Backend API** (Python, FastAPI), **PostgreSQL**, **Redis**, **Сервіс сповіщень** (Celery worker), **Планувальник фонових задач** (Celery beat), **файлове сховище** (S3).

Дизайн мобільного застосунку повторює прототипи ПР 3 (палітра Lightsteel Blue / Chocolate / Ink, шрифт Montserrat, екрани трьох use-case’ів). Веб-панель — у тій самій палітрі.

## Посилання

| Що | Адреса |
|---|---|
| Стартова сторінка MVP | https://ivanna-vasylchuk.github.io/master-call-service/ |
| Мобільний застосунок (веб-збірка Flutter) | https://ivanna-vasylchuk.github.io/master-call-service/app/ |
| Веб-панель персоналу | https://ivanna-vasylchuk.github.io/master-call-service/staff/ |
| Backend API і документація | https://api-production-eb13a869.up.railway.app/docs |

## Демо-акаунти

| Роль | Email | Пароль | 2FA |
|---|---|---|---|
| Клієнт Олексій Коваленко | client@test.ua | client123 | — |
| Майстер Олег Литвиненко (Сантехніка, Ремонт техніки · Оболонський, Шевченківський) | master1@test.ua | master123 | — |
| Майстер Ігор Бондар (Сантехніка, Електрика · Оболонський, Подільський) | master2@test.ua | master123 | — |
| Майстер Андрій Ткаченко (анкета на розгляді) | master3@test.ua | master123 | — |
| Оператор підтримки | operator@test.ua | operator123 | секрет `KZXW6YTBOJSWG33NNVQXEZLSMFZWK3TF` |
| Адміністратор | admin@test.ua | admin123 | секрет `MFSG22LJNZ2W4ZLSORUW63TFNBXW4ZLT` |

Для персоналу ввімкнено TOTP-2FA (АЗВ-6). Для демо на сторінці входу веб-панелі є кнопки «Оператор» і «Адміністратор»: вони підставляють пароль і рахують поточний код 2FA з тестового секрету, а сервер перевіряє код так само, як при ручному вводі. Додайте секрет у Google Authenticator або іншу програму («Ввести ключ вручну») і вводьте 6-значний код при вході у веб-панель.

Як у прототипі: промокод `MASTER10` (−10 %), місто Київ з 10 районами, 8 категорій послуг з екрана «Крок 1/4. Категорія». Діапазон ціни категорії — від найдешевшої до найдорожчої роботи прототипу (наприклад, Сантехніка 300–1500 грн).

## Відповідність діаграмам C4

### Контейнери (рівень 2)

| Контейнер | Технологія | Де в репозиторії | Де працює |
|---|---|---|---|
| Мобільний застосунок | Flutter, Dart | `mobile_app/` | GitHub Pages, `/app/` |
| Веб-панель персоналу | React, TypeScript, shadcn/ui | `staff_panel/` | GitHub Pages, `/staff/` |
| Backend API | Python, FastAPI | `backend/app/` (`Dockerfile`) | Railway: `api` |
| База даних | PostgreSQL | `backend/app/models.py` | Railway: Postgres |
| Файлове сховище | S3-сумісне | `adapters/file_storage_adapter.py` | Railway: Bucket |
| Черга завдань | Redis | — | Railway: Redis |
| Сервіс сповіщень | Python, Celery worker | `backend/notification_service/worker.py` (`Dockerfile.worker`) | Railway: `notification-worker` |
| Планувальник фонових задач | Python, Celery beat | `backend/scheduler/beat.py` (`Dockerfile.scheduler`) | Railway: `scheduler` |

### Компоненти Backend API (рівень 3)

Папки за шарами: `routers/` — представлення, `services/` — бізнес-логіка, `repositories/` і `adapters/` — дані та інтеграції. Контролер викликає лише сервіс, сервіс — репозиторії й адаптери; викликів угору й в обхід шару немає.

| Шар | Компонент на діаграмі | Файл |
|---|---|---|
| Представлення | Контролер автентифікації | `routers/auth_router.py` |
| Представлення | Модуль автентифікації та авторизації | `security/auth_dependency.py` |
| Представлення | Контролер заявок | `routers/requests_router.py` |
| Представлення | Контролер майстрів | `routers/masters_router.py` |
| Представлення | Контролер платежів | `routers/payments_router.py` |
| Представлення | Контролер відгуків | `routers/reviews_router.py` |
| Представлення | Контролер підтримки | `routers/support_router.py` |
| Представлення | Контролер адміністрування | `routers/admin_router.py` |
| Бізнес-логіка | Сервіс користувачів | `services/user_service.py` |
| Бізнес-логіка | Сервіс заявок | `services/request_service.py` |
| Бізнес-логіка | Сервіс підбору майстрів | `services/matching_service.py` |
| Бізнес-логіка | Сервіс верифікації | `services/verification_service.py` |
| Бізнес-логіка | Сервіс платежів | `services/payment_service.py` |
| Бізнес-логіка | Сервіс рейтингу і відгуків | `services/rating_service.py` |
| Бізнес-логіка | Сервіс підтримки | `services/support_service.py` |
| Бізнес-логіка | Сервіс адміністрування | `services/admin_service.py` |
| Бізнес-логіка | Журнал аудиту | `services/audit_log.py` |
| Дані та інтеграції | Репозиторій користувачів і майстрів | `repositories/user_repository.py` |
| Дані та інтеграції | Репозиторій заявок | `repositories/request_repository.py` |
| Дані та інтеграції | Репозиторій каталогу | `repositories/catalog_repository.py` |
| Дані та інтеграції | Репозиторій платежів | `repositories/payment_repository.py` |
| Дані та інтеграції | Репозиторій відгуків і звернень | `repositories/review_support_repository.py` |
| Дані та інтеграції | Репозиторій журналу аудиту | `repositories/audit_repository.py` |
| Дані та інтеграції | Публікатор завдань | `adapters/task_publisher.py` |
| Дані та інтеграції | Адаптер файлового сховища | `adapters/file_storage_adapter.py` |
| Дані та інтеграції | Адаптер геокодування | `adapters/geocoding_adapter.py` |
| Дані та інтеграції | Адаптер LiqPay | `adapters/liqpay_adapter.py` |

Документація API з групами за контролерами: `https://<адреса-api>/docs`.

## Функції логічної діаграми → код → екран

| Функція | Код (сервіс) | Екран |
|---|---|---|
| 1.1 Реєстрація і вхід | `user_service.register/login` | застосунок: вхід; панель: вхід з 2FA |
| 1.2 Керування профілем | `user_service.update_profile` | застосунок: Профіль → Особисті дані |
| 1.3 Ролі та права доступу | `security/auth_dependency.require_roles` | усі маршрути |
| 1.4 Навички й райони майстра | `user_service.update_master_profile` | застосунок майстра: Профіль → Навички й райони |
| 2.1 Створення заявки | `request_service.create` | застосунок: Головна → «Створити заявку», 4 кроки |
| 2.2 Фото несправності | `request_service.photo_upload_url` → сховище напряму | застосунок: крок 3 «Опис і фото» |
| 2.3 Діапазон цін категорії | `request_service.catalog_data`, `create` | застосунок: крок 2 «Ціни», категорії на головній |
| 2.4 Статус заявки | `request_repository.set_status` | застосунок: бейдж статусу, деталі заявки (історія статусів) |
| 2.5 Історія заявок | `request_service.history_for` | застосунок: Мої заявки / Мої роботи (Активні · Виконані · Оплачені) |
| 2.6 Скасування заявки | `request_service.cancel` | застосунок: «Скасувати» в картці або деталях заявки |
| 2.7 Адреса і зона обслуговування | `request_service.create` + Адаптер геокодування | застосунок: крок 4 «Адреса»: карта районів Києва з прототипу, помилка поза зоною |
| 2.8 Виконано й остаточна ціна | `request_service.complete` | застосунок майстра: «Роботу виконано» |
| 3.1 Список майстрів району | `matching_service.masters_of_district`, `candidates` | застосунок: деталі заявки → Кандидати; панель: Заявки без майстра |
| 3.2 Вибір майстра клієнтом | `matching_service.choose` | застосунок: Кандидати → «Обрати» |
| 3.3 Прийняття / відхилення | `matching_service.accept/decline` | застосунок майстра: «Прийняти» / «Ігнорувати» |
| 3.4 Орієнтовний час робіт | `matching_service.accept(eta_hours)` | застосунок майстра: панель «Скільки часу займе робота?» |
| 3.5 Узгодження часу в чаті | `request_service.send_message` | застосунок: Чат |
| 3.6 Ручне призначення | `matching_service.assign_manually` | панель: Заявки без майстра |
| 3.7 Нові заявки за навичками й районом | `matching_service.new_requests_for` | застосунок майстра: Заявки (фільтр за навичками й районами) |
| 3.8 Контакти лише обраному майстру | `request_service.contacts_visible` | застосунок майстра: «Клієнт обрав вас!» з телефоном |
| 4.1 Подання анкети | `verification_service.submit` | застосунок майстра: Профіль → Верифікація |
| 4.2 Розгляд анкети | `verification_service.decide` | панель: Анкети майстрів |
| 4.3 Позначка верифікації | `verification_service.decide`, перевірка в підборі | панель + застосунок |
| 5.1 Онлайн-оплата | `payment_service.checkout`, `handle_callback` | застосунок: Деталі оплати → LiqPay → Обробка платежу → Оплата успішна |
| 5.2 Комісія сервісу | `payment_service.quote` | панель: Платежі |
| 5.3 Виплати майстрам | `payment_service.payout` | панель: Платежі (адміністратор) |
| 5.4 Повернення коштів | `payment_service.refund` | панель: Платежі |
| 5.5 Застосування промокоду | `payment_service.quote` | застосунок: Деталі оплати → Промокод |
| 5.6 Квитанція про оплату | `payment_service.receipt` | застосунок: Квитанція |
| 6.1 Відгук і оцінка | `rating_service.leave_review` | застосунок: «Оцініть роботу майстра» після оплати |
| 6.2 Розрахунок рейтингу | `rating_service.leave_review` | — |
| 6.3 Перегляд рейтингу | `rating_service.master_reviews` | застосунок: Кандидати → Профіль майстра |
| 7.1 Звернення | `support_service.create` | застосунок: Профіль → Підтримка |
| 7.2 Обробка, консультації | `support_service.reply` | панель: Звернення |
| 7.3 Скарги й гарантії | `support_service.create` (перевіряє початкову заявку) | застосунок + панель |
| 8.1 Каталог послуг і цін | `admin_service.save_category/add_city/add_district` | панель: Каталог і райони |
| 8.2 Акції та промокоди | `admin_service.save_promo` | панель: Промокоди |
| 8.3 Блокування користувачів | `admin_service.set_blocked` | панель: Користувачі |
| 10.1 Зміна статусу — клієнту | Публікатор у сервісах заявок, підбору, платежів | застосунок: Сповіщення |
| 10.2 Нова заявка — майстру | `matching_service.announce_new_request` | застосунок майстра: Сповіщення |
| 10.3 Вибір клієнта — майстру | `matching_service._assign` | застосунок майстра: Сповіщення |
| 10.4 Нове повідомлення в чаті | `request_service.send_message` | застосунок: Сповіщення |
| 10.5 Заявка без майстра 30 хв — оператору | Планувальник → `matching_service.escalate_unassigned` | панель: Заявки без майстра |
| Журнал аудиту дій | `services/audit_log.py` | панель: Журнал аудиту |
| Резервне копіювання 30 днів | `scheduler/beat.py: backup_database` | — |
| Моніторинг доступності | `GET /health`, метрики Railway | — |

## АЗВ у MVP

Як АЗВ з презентації видно в робочому MVP:

| АЗВ | Що працює в MVP | Чого немає і чому |
|---|---|---|
| АЗВ-1. Відповідь < 500 мс | Індекси на статусі, ролі й зовнішніх ключах; сповіщення через чергу; фото напряму у сховище за pre-signed URL; перевірка — `backend/loadtest/locustfile.py` | Другий екземпляр API — Railway → `api` → Settings → Replicas = 2 (лише разом із кошиком сховища) |
| АЗВ-2. Майстри ≤ 3 с | Навички й райони — довідники, рейтинг — готове поле | — |
| АЗВ-3. Сповіщення ≤ 10 с | Публікатор → Redis → Сервіс сповіщень (видно в логах воркера), сповіщення в застосунку | Push на телефон — лише з ключем Firebase (`FCM_CREDENTIALS_JSON`) |
| АЗВ-4. Доступність | `/health`, балансування й TLS від Railway, оновлення без зупинки | Репліка PostgreSQL і алерти — платна хмара |
| АЗВ-5. Цілісність платежів | Картка лише на сторінці LiqPay, перевірка підпису й суми callback, одна транзакція, блок повторної оплати, щогодинна звірка | Без sandbox-ключів відкривається тестова сторінка оплати з тим самим підписом |
| АЗВ-6. Ролі, 2FA, приватність | JWT і роль на кожному маршруті, TOTP-2FA для персоналу, bcrypt, телефон лише обраному майстру, HTTPS | Refresh-токена немає, токен живе 12 год |
| АЗВ-7. Журнал і бекапи | Журнал аудиту (лише додавання), щоденний `pg_dump` у кошик, папка `backups/`, 30 днів | Бекап працює, коли підключено кошик сховища |
| АЗВ-8. Нове місто без коду | Панель → Каталог і райони → «Місто» | — |
| АЗВ-9. Команда й бюджет | Моноліт + керовані сервіси Railway, один Flutter-застосунок | — |

## Зовнішні системи й демо-режим

Кожен адаптер працює зі справжнім сервісом, якщо задано ключ, і має запасний режим, щоб демо не ламалося:

- **LiqPay** (`LIQPAY_PUBLIC_KEY`, `LIQPAY_PRIVATE_KEY`, тестовий режим sandbox). Без ключів відкривається тестова сторінка оплати, яка надсилає callback з таким самим підписом; решта коду однакова.
- **Google Maps** (`GOOGLE_MAPS_API_KEY`). З ключем Адаптер геокодування визначає за адресою координати й район і перевіряє зону обслуговування. Без ключа клієнт обирає район на схематичній карті Києва з прототипу ПР 3 або зі списку.
- **Firebase Cloud Messaging** (`FCM_CREDENTIALS_JSON` — JSON сервісного акаунта Firebase). Сервіс сповіщень завжди зберігає сповіщення в таблицю, і застосунок показує їх у розділі «Сповіщення»; якщо FCM налаштовано, додатково надсилає push на зареєстровані пристрої.

## Що з архітектури зроблено інакше і чому

- **Мобільний застосунок** для демонстрації зібрано як веб-версію Flutter, щоб відкрити за посиланням. Push у застосунок через FCM потребує налаштування Firebase в самому застосунку, тому в MVP сповіщення показуються в розділі «Сповіщення».
- **Виплати майстрам (5.3)**: тестовий режим LiqPay не переказує кошти на картку, тому виплата фіксується зі статусом «Очікує переказу». Це наше відкрите питання з презентації (API виплат LiqPay чи ручний банківський переказ).
- **Діаграма розгортання.** Серверні контейнери (Backend API, Сервіс сповіщень, Планувальник фонових задач, PostgreSQL, Redis) працюють на Railway, балансування й TLS дає сама платформа. Обидва клієнтські контейнери — статичні файли, тому їх роздає GitHub Pages (статичний хостинг з CDN, як вузол «CDN — файли веб-панелі» на діаграмі). На пробному плані Railway немає репліки PostgreSQL з автоматичним перемиканням і алертів моніторингу, а другий екземпляр API залежить від плану: ці елементи є на діаграмі як рішення для продакшн-хмари (АЗВ-4).
- **Ціни (2.3).** У прототипі ціна показана для кожного виду роботи (заміна змішувача 400–700 грн); у MVP каталог зберігає діапазон для категорії, як у таблиці «Репозиторій каталогу — категорії, ціни». Остаточна ціна так само не може вийти за діапазон.
- **Сповіщення майстрам про нову заявку (10.2)**: Сервіс заявок викликає Сервіс підбору майстрів у межах шару бізнес-логіки, а той ставить завдання через Публікатор — як на діаграмі «Сервіс підбору → Публікатор: сповіщає майстрів».

## Локальний запуск

Потрібен Docker.

```bash
cp .env.example .env   # за бажанням впишіть ключі
docker compose up --build
```

- Мобільний застосунок: http://localhost:8080
- Веб-панель персоналу: http://localhost:8081
- API і документація: http://localhost:8000/docs
- Консоль MinIO (сховище): http://localhost:9001 (minio / minio12345)

Тести бекенду (без Docker):

```bash
cd backend && pip install -r requirements.txt && pytest -q
```

## Розгортання

Серверна частина — на Railway (кожен серверний контейнер з діаграми — окремий сервіс), клієнтська — на GitHub Pages.

### Railway

Новий акаунт має 30-денний trial з кредитом $5, картка не потрібна; trial дозволяє 5 сервісів у проєкті, тому фронтенди винесено на GitHub Pages.

1. **New Project → Deploy from GitHub repo** → цей репозиторій. Сервіс назвати `api`, у **Settings → Root Directory** — `backend`.
2. **+ Add → Database → PostgreSQL** і **+ Add → Database → Redis**.
3. Ще два сервіси з того самого репозиторію (**+ Add → GitHub Repo**), Root Directory `backend`: `notification-worker` і `scheduler`.
4. Файлове сховище: **+ Add → Bucket**. Один кошик ділять фото, документи й бекапи (бекапи лежать у папці `backups/`).
5. Для `api`: **Settings → Networking → Generate Domain**. Коли підключено кошик, можна поставити **Settings → Replicas = 2** — два екземпляри API, як на діаграмі розгортання (trial дозволяє 2).
6. Змінні (**Variables → Raw Editor**). Значення з `${{...}}` Railway підставляє сам; ключі кошика — з вкладки **Credentials** кошика.

`api`:
```
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
JWT_SECRET=<довгий випадковий рядок>
SERVICE_TOKEN=<інший випадковий рядок>
CORS_ORIGINS=*
PUBLIC_API_URL=https://api-production-eb13a869.up.railway.app
MOBILE_APP_URL=https://ivanna-vasylchuk.github.io/master-call-service/app/
S3_ENDPOINT_URL=<endpoint кошика>
S3_PUBLIC_ENDPOINT_URL=<той самий endpoint>
S3_ACCESS_KEY=<ключ кошика>
S3_SECRET_KEY=<секрет кошика>
S3_BUCKET=<назва кошика>
S3_REGION=auto
LIQPAY_PUBLIC_KEY=<sandbox, необов'язково>
LIQPAY_PRIVATE_KEY=<sandbox, необов'язково>
GOOGLE_MAPS_API_KEY=<необов'язково>
```

`notification-worker`:
```
RAILWAY_DOCKERFILE_PATH=Dockerfile.worker
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
FCM_CREDENTIALS_JSON=<необов'язково>
```

`scheduler`:
```
RAILWAY_DOCKERFILE_PATH=Dockerfile.scheduler
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
SERVICE_TOKEN=<той самий, що в api>
API_INTERNAL_URL=https://api-production-eb13a869.up.railway.app
S3_ENDPOINT_URL=<endpoint кошика>
S3_ACCESS_KEY=<ключ кошика>
S3_SECRET_KEY=<секрет кошика>
BACKUP_BUCKET=<назва кошика>
```

Перевірка: `https://api-production-eb13a869.up.railway.app/health` → `{"status":"ok"}`.

### GitHub Pages

`.github/workflows/pages.yml` на кожен коміт у `main` збирає веб-панель (`npm run build`) і Flutter-застосунок (`flutter build web`) з адресою API і публікує їх: `/staff/` і `/app/`. Одноразово: **Settings → Pages → Source: GitHub Actions**. Адреса API задається в змінній `API_URL` на початку workflow.

## Перевірка АЗВ-1 (час відповіді)

```bash
pip install locust
locust -f backend/loadtest/locustfile.py --host https://<домен api> --users 50 --spawn-rate 10 --run-time 1m --headless
```

Результати (95-й перцентиль часу відповіді) запишіть сюди перед захистом.
