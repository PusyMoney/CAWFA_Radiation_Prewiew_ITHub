# Учёт радиации игроков на сервере DayZ

Автор проекта и мода `CAWFA_Radiation` — **PussyMoney**.

Учебный проект по мотивам авторского мода CAWFA_Radiation. Администратор видит последнюю дозу игрока и может заказать её сброс. Игровой сервер периодически забирает команды, применяет сброс в игре, передаёт новую дозу и подтверждает команду. Пока сервер не прислал обновление, администратор видит прежнее значение и ожидающую команду.

Исходный мод использует HTTP-мост на Express и MySQL. В учебной версии этот сценарий реализован на ASP.NET Core 8 и PostgreSQL 16. На защите роль игрового сервера выполняет curl. Для подключения действующего мода потребуется адаптировать его HTTP-клиент к приведённым ниже маршрутам. Уникальность темы в группе подтверждает преподаватель по списку работ.

## Запуск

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

Первый запуск загружает образы и пакет Npgsql. Compose создаёт сеть radiation и именованный том db_data. При создании базы PostgreSQL выполняет db/init.sql. Сервисы находят друг друга по DNS-именам Compose. Демонстрационные HTTP-порты привязаны к 127.0.0.1. Учётные данные базы предназначены для локального стенда.

| Сервис | Порт хоста | Ответственность и API |
|---|---:|---|
| doses | 8081 | Хранит последний снимок дозы. PUT и GET /players/{id}/dose |
| commands | 8082 | Ставит команду в очередь через POST /players/{id}/reset, отдаёт её через GET /players/{id}/pending и принимает POST /commands/{id}/ack |
| admin | 8083 | Собирает карточку через GET /players/{id} и принимает POST /players/{id}/reset. По HTTP проверяет игрока в doses и обращается к commands |
| db | внутренний 5432 | PostgreSQL хранит снимки в doses.snapshots и команды в commands.resets на томе db_data |

У каждого приложения есть свой Dockerfile. Первая стадия восстанавливает зависимости и публикует приложение через SDK. Финальная стадия запускает сборку в образе ASP.NET под пользователем app.

## Проверка работы на Linux

Из корня репозитория запустите сценарий целиком:

```bash
./demo.sh
```

Скрипт сам запускает Compose, выводит список контейнеров и через curl записывает дозу 37.5 для нового игрока. Затем запрашивает сброс, пересоздаёт контейнеры с сохранением тома и сверяет дозу и номер команды. В конце он передаёт дозу 0 и подтверждает сброс. При успехе последняя строка содержит PASS. Команды и ответы сохраняются в `docs/demo-output.txt` для сдачи, стенд остаётся запущенным.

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

[Описание архитектуры и сценарий защиты](docs/architecture.md) · [Редактируемая схема draw.io](docs/architecture.drawio) · [Экспорт PNG](docs/architecture.png)

Context показывает администратора, сервер DayZ и систему учёта радиации. Container показывает целевой шлюз NGINX, три сервиса и PostgreSQL. Component раскрывает обработчики очереди commands. В учебной сборке запросы идут напрямую на порты сервисов. На схеме части 2 для внешних запросов предусмотрен единый вход через NGINX.
