# Training Rails: задачи, Kafka и gRPC

Обычное Rails-приложение с ERB и cookie-сессиями. `Client` и `Manager` — разные таблицы. Клиент видит только свои задачи, менеджер видит все, может создавать задачи, брать их в работу и отмечать решёнными.

У задачи есть `title`, `description`, `priority` (`low`, `med`, `high`) и `status`.

## Быстрый запуск без Kafka и gRPC

Нужен Docker. Все команды выполняются из корня проекта.

```bash
docker compose up --build
docker compose exec web bin/rails db:seed
```

Откройте http://localhost:3000. Тестовые пользователи:

- клиент: `client@example.com` / `password`;
- менеджер: `manager@example.com` / `password`.

По умолчанию `TASK_CREATION_TRANSPORT=direct`: контроллер сразу вызывает тот же `TaskCreation::Creator`, которым пользуются внешние потребители. Это удобно для изучения сайта и тестов.

## Kafka

Остановите предыдущие контейнеры и запустите web, Kafka и consumer:

```bash
docker compose down
TASK_CREATION_TRANSPORT=kafka docker compose --profile kafka up --build
```

В другом терминале, если ещё не созданы пользователи:

```bash
docker compose exec web bin/rails db:seed
```

Теперь создание задачи работает так:

1. `TasksController` валидирует форму и вызывает `TaskCreation::Publisher`.
2. `TaskCreation::KafkaPublisher` отправляет JSON в topic `tasks.create`.
3. Отдельный процесс `bin/kafka_consumer` получает сообщение.
4. `TaskCreation::KafkaConsumer` вызывает `TaskCreation::Creator`, который вставляет задачу в PostgreSQL.

Смотрите отправку и приём в логах:

```bash
docker compose logs -f web kafka_consumer
```

Обновите список задач после отправки формы: вставка асинхронная, поэтому задача может появиться через мгновение. Kafka настроена без ZooKeeper (KRaft), с одним broker и автоматическим созданием topic. Для локального Ruby-процесса broker доступен как `localhost:9092`, внутри Docker — как `kafka:9092`.

## gRPC

Остановите предыдущие контейнеры и запустите web и gRPC-сервер:

```bash
docker compose down
TASK_CREATION_TRANSPORT=grpc docker compose --profile grpc up --build
```

Здесь поток синхронный:

1. `TaskCreation::GrpcPublisher` создаёт stub по адресу `grpc_server:50051`.
2. Клиент вызывает RPC `TaskService.CreateTask` с protobuf-сообщением `CreateTaskRequest`.
3. `bin/grpc_server` принимает вызов в `TaskCreation::GrpcServer::TaskService`.
4. Сервер вызывает `TaskCreation::Creator`, сохраняет задачу и возвращает `CreateTaskResponse`.

Запрос и ответ видны в логах: `docker compose logs -f web grpc_server`.

Контракт находится в `proto/tasks.proto`. Сгенерированные Ruby-файлы лежат в `lib/grpc`. После изменения контракта сгенерируйте их заново:

```bash
docker compose run --rm web bundle exec grpc_tools_ruby_protoc \
  -I proto --ruby_out=lib/grpc --grpc_out=lib/grpc proto/tasks.proto
```

## Переменные окружения

| Переменная | Значение по умолчанию | Назначение |
| --- | --- | --- |
| `TASK_CREATION_TRANSPORT` | `direct` | `direct`, `kafka` или `grpc` |
| `KAFKA_BROKERS` | `localhost:9092` | Список Kafka brokers через запятую |
| `KAFKA_TASKS_TOPIC` | `tasks.create` | Topic для создания задач |
| `KAFKA_CONSUMER_GROUP` | `training-rails-task-creators` | Consumer group |
| `GRPC_TASK_SERVER` | `localhost:50051` | Адрес gRPC-клиента |
| `GRPC_TASK_SERVER_BIND` | `0.0.0.0:50051` | Адрес, который слушает gRPC-сервер |

В `compose.yaml` адреса автоматически заменены на имена Docker-сервисов.

## Тест Capybara

Системный тест `test/system/manager_creates_task_test.rb` проходит сценарий: менеджер вошёл → открыл форму → создал задачу → увидел её в списке. Тест использует `direct`, поэтому Kafka и gRPC не нужны.

```bash
docker compose run --rm -e RAILS_ENV=test web bin/rails test test/system/manager_creates_task_test.rb
```

Все тесты:

```bash
docker compose run --rm -e RAILS_ENV=test web bin/rails test:all
```

## Запуск процессов на хосте

Если установлены Ruby 4.0.10 и PostgreSQL, можно не запускать Rails в Docker. PostgreSQL из Compose опубликован на порту `5433`, чтобы не конфликтовать с локальным PostgreSQL: для подключения к нему задайте `DATABASE_HOST=localhost`, `DATABASE_PORT=5433`, `DATABASE_USERNAME=postgres` и `DATABASE_PASSWORD=postgres`.

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
TASK_CREATION_TRANSPORT=kafka bin/rails server
bin/kafka_consumer
```

`bin/rails server` и `bin/kafka_consumer` должны работать в разных терминалах. Для gRPC вместо consumer запустите `bin/grpc_server`, а web-процессу задайте `TASK_CREATION_TRANSPORT=grpc`.
