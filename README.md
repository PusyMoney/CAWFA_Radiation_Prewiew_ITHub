# Учёт радиации игроков на сервере DayZ

Автор проекта и мода `CAWFA_Radiation` — **PussyMoney**.

Учебный проект по мотивам авторского мода CAWFA_Radiation. Администратор видит последнюю дозу игрока и может заказать её сброс. Игровой сервер периодически забирает команды, применяет сброс в игре, передаёт новую дозу и подтверждает команду. Пока сервер не прислал обновление, администратор видит прежнее значение и ожидающую команду.

Исходный мод использует HTTP-мост на Express и MySQL. В учебной версии этот сценарий реализован на ASP.NET Core 8 и PostgreSQL 16. На защите роль игрового сервера выполняет curl. Для подключения действующего мода потребуется адаптировать его HTTP-клиент к приведённым ниже маршрутам. Уникальность темы в группе подтверждает преподаватель по списку работ.

## Запуск

Для запуска нужны Git и Docker с поддержкой Linux-контейнеров. В первой команде замените `URL_РЕПОЗИТОРИЯ` на HTTPS-адрес проекта на GitHub.

```bash
git clone "URL_РЕПОЗИТОРИЯ" microservices-project
cd microservices-project
docker-compose up --build
```

Если Compose установлен как плагин Docker, используйте `docker compose up --build`. Оставьте терминал с логами открытым. Чтобы проверить состояние контейнеров, откройте второй терминал в папке `microservices-project` и выполните команду для своей установки Compose.

```bash
docker compose ps
```

Для отдельной команды `docker-compose` используйте `docker-compose ps`.

Первый запуск загружает образы и пакет Npgsql. Compose создаёт сеть radiation и именованный том db_data. При создании базы PostgreSQL выполняет db/init.sql. Сервисы находят друг друга по DNS-именам Compose. Демонстрационные HTTP-порты привязаны к 127.0.0.1. Учётные данные базы предназначены для локального стенда.

| Сервис | Порт хоста | Ответственность и API |
|---|---:|---|
| doses | 8081 | Хранит последний снимок дозы. PUT и GET /players/{id}/dose |
| commands | 8082 | Ставит команду в очередь через POST /players/{id}/reset, отдаёт её через GET /players/{id}/pending и принимает POST /commands/{id}/ack |
| admin | 8083 | Собирает карточку через GET /players/{id} и принимает POST /players/{id}/reset. По HTTP проверяет игрока в doses и обращается к commands |
| db | внутренний 5432 | PostgreSQL хранит снимки в doses.snapshots и команды в commands.resets на томе db_data |

У каждого приложения есть свой Dockerfile. Первая стадия восстанавливает зависимости и публикует приложение через SDK. Финальная стадия запускает сборку в образе ASP.NET под пользователем app.

## Проверка на защите

В Windows из корня проекта запустите `./demo.ps1` в PowerShell. Скрипт вызывает curl.exe, проверяет ответы и записывает команды и результаты в `docs/demo-output.txt`. Для каждой демонстрации используется новый тестовый идентификатор. Во время проверки скрипт пересоздаёт контейнеры этого проекта и оставляет стенд запущенным. Успешная проверка заканчивается строкой PASS. После запуска добавьте полученный протокол в репозиторий.

Пример ручного прогона для Bash:

```bash
curl -fsS -X PUT http://localhost:8081/players/42/dose -H 'Content-Type: application/json' -d '{"value":37.5}'
curl -fsS http://localhost:8083/players/42
curl -fsS -X POST http://localhost:8083/players/42/reset
curl -fsS http://localhost:8082/players/42/pending
docker compose down
docker compose up -d
# После готовности приложений карточка содержит 37.5 и прежний pendingCommandId.
curl -fsS http://localhost:8083/players/42
curl -fsS -X PUT http://localhost:8081/players/42/dose -H 'Content-Type: application/json' -d '{"value":0}'
# Подставьте commandId из ответа очереди.
curl -i -X POST http://localhost:8082/commands/COMMAND_ID/ack
curl -fsS http://localhost:8083/players/42
```

В итоговой карточке dose равна 0, pendingCommandId равен null. Повторный запрос сброса до подтверждения возвращает ту же команду. При остановке используйте `docker compose down`. Флаг `-v` удаляет том с данными.

## Архитектура C4

[Редактируемая схема draw.io](docs/architecture.drawio) · [Экспорт PNG](docs/architecture.png)

Context показывает администратора и игровой сервер вокруг системы. Container раскрывает три приложения и PostgreSQL. Component раскрывает обработчики запросов внутри admin и их HTTP-зависимости. На защите проследите одну команду от запроса администратора до подтверждения игровым сервером.
