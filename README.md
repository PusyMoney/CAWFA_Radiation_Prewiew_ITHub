# Учёт радиации игроков на сервере DayZ

Автор проекта и мода `CAWFA_Radiation` — **PussyMoney**.

Учебный проект по мотивам авторского мода CAWFA_Radiation. Администратор видит последнюю дозу игрока и может заказать её сброс. Игровой сервер периодически забирает команды, применяет сброс в игре, передаёт новую дозу и подтверждает команду. Пока сервер не прислал обновление, администратор видит прежнее значение и ожидающую команду.

Исходный мод использует HTTP-мост на Express и MySQL. В учебной версии этот сценарий реализован на ASP.NET Core 8 и PostgreSQL 16. На защите роль игрового сервера выполняет curl. Для подключения действующего мода потребуется адаптировать его HTTP-клиент к приведённым ниже маршрутам. Уникальность темы в группе подтверждает преподаватель по списку работ.

## Контрольная точка Git

Тема и критерии сброса описаны в [проектных заметках](project-notes.md), маршруты — в [плане API](api-plan.md). Ветки администратора и игрового сервера независимо уточнили один критерий. При слиянии в main обе проверки объединили вручную. Третья ветка добавила материалы для защиты.

[Разбор конфликта и команды для проверки](git-conflict.md) · [Граф веток GitHub Network](https://github.com/PusyMoney/CAWFA_Radiation_Prewiew_ITHub/network)

## Контрольная точка «Контейнер»

[Текстовый протокол сборки, запуска и запросов](docs/container-output.txt) · [Проверка на Ubuntu в GitHub Actions](https://github.com/PusyMoney/CAWFA_Radiation_Prewiew_ITHub/actions/runs/48339187336)

В сервисе администратора DayZ маршрут `GET /health` показывает, что HTTP-процесс запущен. Проверка выполняется автономно. Маршруты карточки игрока и сброса дозы используют полный стенд Compose.

**Локально без Docker.** Из корня репозитория запустите приложение с .NET SDK 8:

```bash
dotnet run --project admin/Service.csproj --urls http://127.0.0.1:5080
```

Во втором терминале выполните `curl -i http://127.0.0.1:5080/health`. Ожидается HTTP 200 и JSON `{"service":"dayz-radiation-admin","status":"ok"}`. Первый терминал можно остановить сочетанием Ctrl+C.

**В одном контейнере.** Из корня репозитория на Linux выполните:

```bash
docker build -t dayz-radiation-admin:checkpoint ./admin
docker run -d --name dayz-admin-demo -p 127.0.0.1:8080:8080 dayz-radiation-admin:checkpoint
docker ps --filter name=dayz-admin-demo
curl -i --retry 10 --retry-all-errors --retry-delay 1 http://127.0.0.1:8080/health
docker logs dayz-admin-demo
docker stop dayz-admin-demo
docker rm dayz-admin-demo
```

Порт 8080 хоста направлен на порт 8080 приложения в контейнере. Если порт хоста уже занимает NGINX из Compose, используйте `-p 127.0.0.1:8084:8080` и обращайтесь к `http://127.0.0.1:8084/health`.

В [Dockerfile](admin/Dockerfile) первая стадия копирует файл проекта, восстанавливает зависимости, затем копирует исходник и публикует приложение. Вторая стадия получает опубликованные файлы, переключается на пользователя app и запускает Service.dll. Инструкция EXPOSE указывает внутренний порт, а параметр `docker run -p` публикует его на хосте. [Исходный код API](admin/Program.cs)

## Запуск всей системы

Учебная работа с файлами, правами и пакетами в Ubuntu представлена в [отчёте по Linux](linux-report.md). В нём собраны команды и снимки терминала VirtualBox.

На Linux понадобятся Git, Docker Engine и Docker Compose. Для проверки API установите также Bash, curl и jq.

```bash
git clone https://github.com/PusyMoney/CAWFA_Radiation_Prewiew_ITHub.git microservices-project
cd microservices-project
docker compose up --build
```

Оставьте терминал с логами открытым. Во втором терминале перейдите в папку `microservices-project` и проверьте состояние контейнеров.

```bash
docker compose ps
```

Если у вас отдельная команда `docker-compose`, используйте `docker-compose up --build` и `docker-compose ps`.

Первый запуск загружает образы и пакет Npgsql. Compose создаёт сеть radiation и именованный том db_data. При создании базы PostgreSQL выполняет db/init.sql. Сервисы находят друг друга по DNS-именам Compose. NGINX принимает запросы на `http://127.0.0.1:8080`. Учётные данные базы предназначены для локального стенда.

| Сервис | Доступ | Ответственность |
|---|---|---|
| gateway | 127.0.0.1:8080 | NGINX направляет запрос по префиксу пути и удаляет префикс перед передачей сервису. |
| doses | /doses/ | Хранит последний снимок дозы игрока. |
| commands | /commands/ | Ставит команду в очередь, выдаёт её игровому серверу и принимает подтверждение. |
| admin | /admin/ | Получает дозу и состояние команды по внутренней сети, принимает запрос на сброс. |
| db | db:5432 в сети Compose | PostgreSQL хранит дозы и команды на томе db_data. |

У каждого приложения есть свой Dockerfile. Первая стадия восстанавливает зависимости и публикует приложение через SDK. Финальная стадия запускает сборку в образе ASP.NET под пользователем app.

## Проверка работы на Linux

### Контрольная точка Compose

Сущность CRUD — последний снимок дозы радиации игрока. Его ключ — `player_id` в таблице `doses.snapshots`. Внешний маршрут NGINX — `/doses/players/{id}/dose`. Сервис doses получает строку подключения из `ConnectionStrings__Store` и обращается к `db:5432` в сети radiation. PostgreSQL использует `POSTGRES_DB`, `POSTGRES_USER` и `POSTGRES_PASSWORD` из Compose; doses стартует после успешной проверки готовности db. Том `db_data` смонтирован в `/var/lib/postgresql/data`.

Для ручной проверки выполните команды в Bash из корня репозитория. Переменная url сохраняет один идентификатор игрока на весь прогон. Между запуском контейнеров и первым запросом API может потребоваться несколько секунд.

```bash
docker compose up --build -d
docker compose ps
url="http://127.0.0.1:8080/doses/players/$(date +%s%6N)/dose"
curl -i -X POST "$url" -H 'Content-Type: application/json' -d '{"value":12}'
curl -i "$url"
curl -i -X PUT "$url" -H 'Content-Type: application/json' -d '{"value":37.5}'
docker compose down
docker compose up -d
curl -fi --retry 20 --retry-all-errors --retry-delay 1 "$url"
curl -i -X DELETE "$url"
curl -i "$url"
docker compose logs --no-color --tail=80 db doses gateway
```

POST создаёт снимок (201), повторный POST возвращает 409. GET показывает исходную дозу 12. PUT заменяет её на 37.5; после пересоздания контейнеров GET возвращает 37.5 для того же игрока. DELETE возвращает 204, следующий GET — 404. Игровой клиент также может отправить первый снимок через PUT.

### Автоматическая демонстрация

Из корня репозитория запустите сценарий целиком:

```bash
./demo.sh
```

Скрипт запускает Compose, проверяет CRUD, очередь сброса и сохранность данных после пересоздания контейнеров. В конце он удаляет свой тестовый снимок, проверяет HTTP 404 и выводит журналы. Успешный прогон заканчивается строкой PASS. [Протокол Compose, curl и логов](docs/demo-output.txt).

Пример ручного прогона для Bash:

```bash
curl -fsS -X PUT http://127.0.0.1:8080/doses/players/42/dose -H 'Content-Type: application/json' -d '{"value":37.5}'
curl -fsS http://127.0.0.1:8080/admin/players/42
curl -fsS -X POST -d '' http://127.0.0.1:8080/admin/players/42/reset
curl -fsS http://127.0.0.1:8080/commands/players/42/pending
docker compose down
docker compose up -d
# После готовности приложений карточка содержит 37.5 и прежний pendingCommandId.
curl -fsS http://127.0.0.1:8080/admin/players/42
curl -fsS -X PUT http://127.0.0.1:8080/doses/players/42/dose -H 'Content-Type: application/json' -d '{"value":0}'
# Подставьте commandId из ответа очереди.
curl -i -X POST -d '' http://127.0.0.1:8080/commands/commands/COMMAND_ID/ack
curl -fsS http://127.0.0.1:8080/admin/players/42
```

В итоговой карточке dose равна 0, pendingCommandId равен null. Повторный запрос сброса до подтверждения возвращает ту же команду. При остановке используйте `docker compose down`. Флаг `-v` удаляет том с данными.

## Архитектура C4

[Описание архитектуры и сценарий защиты](docs/architecture.md) · [Редактируемая схема draw.io](docs/architecture.drawio) · [Экспорт PNG](docs/architecture.png)

Context показывает администратора, сервер DayZ и систему учёта радиации. Container показывает шлюз NGINX, три сервиса и PostgreSQL. Component раскрывает обработчики очереди commands.
