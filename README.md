# Training Rails: задачи, Kafka, RabbitMQ и gRPC

Обычное Rails-приложение с ERB и cookie-сессиями. `Client` и `Manager` — разные таблицы. Клиент видит только свои задачи, менеджер видит все, может создавать задачи, брать их в работу и отмечать решёнными.

У задачи есть `title`, `description`, `priority` (`low`, `med`, `high`) и `status`.

## Полный запуск в Docker

Нужен только Docker. Одна команда поднимает PostgreSQL, Kafka и Kafka UI, RabbitMQ и management UI, Rails web, Kafka consumer, AMQP consumer, gRPC server и gRPC UI:

```bash
docker compose up --build -d
docker compose ps
```

Kafka consumer, AMQP consumer и gRPC server работают одновременно. Миграции и seeds выполняются автоматически при старте web. Переключение транспорта меняет только путь создания задачи и не требует остановки остальных сервисов.

Откройте http://localhost:3000. Тестовые пользователи:

- клиент: `client@example.com` / `password`;
- менеджер: `manager@example.com` / `password`.

Веб-интерфейсы инфраструктуры:

| Интерфейс | Адрес | Доступ |
| --- | --- | --- |
| Kafka UI | http://localhost:8080 | Без логина |
| gRPC UI | http://localhost:8081 | Без логина, proto уже подключён |
| RabbitMQ Management | http://localhost:15672 | `tasks` / `tasks` |

По умолчанию выбран `direct`: контроллер сразу вызывает тот же `TaskCreation::Creator`, которым пользуются внешние потребители. Это удобно для изучения сайта и тестов.

## Feature flag в UI

После входа в header доступны варианты `direct`, `kafka`, `amqp` и `grpc`. Выберите один и нажмите «Применить». Перезапускать сервер не нужно: `TaskCreation::Publisher` читает текущее значение при каждом создании задачи.

Настройка хранится в EAV-таблице `settings`: в `key` записано `task_creation_transport`, а в `value` — выбранный транспорт. `Setting.task_creation_transport` не кэширует значение. Все необходимые сервисы уже запущены через Compose.

## Kafka

Kafka broker и consumer уже запущены как сервисы `kafka` и `kafka_consumer`.

Выберите `kafka` в header и нажмите «Применить». Теперь создание задачи работает так:

1. `TasksController` валидирует форму и вызывает `TaskCreation::Publisher`.
2. `TaskCreation::KafkaPublisher` отправляет JSON в topic `tasks.create`.
3. Отдельный процесс `bin/kafka_consumer` получает сообщение.
4. `TaskCreation::KafkaConsumer` вызывает `TaskCreation::Creator`, который вставляет задачу в PostgreSQL.

Смотрите отправку и приём в логах:

```bash
docker compose logs -f web kafka_consumer
```

Обновите список задач после отправки формы: вставка асинхронная, поэтому задача может появиться через мгновение. Kafka настроена без ZooKeeper (KRaft), с одним broker и автоматическим созданием topic. Для локального Ruby-процесса broker доступен как `localhost:9092`, внутри Docker — как `kafka:9092`.

## AMQP / RabbitMQ

RabbitMQ и consumer уже запущены как сервисы `rabbitmq` и `amqp_consumer`.

Выберите `amqp` в header и нажмите «Применить». Поток создания задачи:

1. `TaskCreation::AmqpPublisher` подключается к RabbitMQ через Bunny.
2. Он публикует JSON в durable queue `tasks.create` с `persistent: true` и `message_id` равным UUID задачи.
3. `bin/amqp_consumer` получает сообщение с `manual_ack` и вызывает общий `TaskCreation::Creator`.
4. Только после успешной записи consumer отправляет ack. При падении до ack RabbitMQ может доставить сообщение повторно, а UUID защищает от дубликата.

Логи: `docker compose logs -f web amqp_consumer`. Через RabbitMQ Management на `15672` можно посмотреть очередь, сообщения и ack.

## gRPC

gRPC-сервер уже запущен как сервис `grpc_server`.

Выберите `grpc` в header и нажмите «Применить». Здесь поток синхронный:

1. `TaskCreation::GrpcPublisher` создаёт stub по адресу `grpc_server:50051`.
2. Клиент вызывает RPC `TaskService.CreateTask` с protobuf-сообщением `CreateTaskRequest`.
3. `bin/grpc_server` принимает вызов в `TaskCreation::GrpcServer::TaskService`.
4. Сервер вызывает `TaskCreation::Creator`, сохраняет задачу и возвращает `CreateTaskResponse`.

Запрос и ответ видны в логах: `docker compose logs -f web grpc_server`.

Контракт находится в `proto/tasks.proto`. Сгенерированные Ruby-файлы уже сохранены в `lib/grpc`, поэтому для запуска генератор не нужен. `grpc-tools` содержит только x86/x86_64-бинарники: на ARM-компьютере выполняйте генерацию в x86_64-окружении (либо используйте уже сохранённые файлы). После изменения контракта команда для x86_64:

```bash
docker compose run --rm web bundle exec grpc_tools_ruby_protoc \
  -I proto --ruby_out=lib/grpc --grpc_out=lib/grpc proto/tasks.proto
```

## Переменные окружения

Адреса Kafka, RabbitMQ и gRPC настраиваются через окружение, а выбор транспорта находится только в таблице `settings`.

| Переменная | Значение по умолчанию | Назначение |
| --- | --- | --- |
| `KAFKA_BROKERS` | `localhost:9092` | Список Kafka brokers через запятую |
| `KAFKA_TASKS_TOPIC` | `tasks.create` | Topic для создания задач |
| `KAFKA_CONSUMER_GROUP` | `training-rails-task-creators` | Consumer group |
| `RABBITMQ_URL` | `amqp://guest:guest@localhost:5672` | AMQP URL |
| `RABBITMQ_TASKS_QUEUE` | `tasks.create` | Durable queue для создания задач |
| `GRPC_TASK_SERVER` | `localhost:50051` | Адрес gRPC-клиента |
| `GRPC_TASK_SERVER_BIND` | `0.0.0.0:50051` | Адрес, который слушает gRPC-сервер |

В `compose.yaml` адреса автоматически заменены на имена Docker-сервисов.

## Тест Capybara

Системный тест `test/system/manager_creates_task_test.rb` проходит сценарий: менеджер вошёл → выбрал `direct` в header → открыл форму → создал задачу → увидел её в списке. Тест не требует Kafka, RabbitMQ и gRPC.

```bash
docker compose run --rm -e RAILS_ENV=test web bin/rails test test/system/manager_creates_task_test.rb
```

Все тесты:

```bash
docker compose run --rm -e RAILS_ENV=test web bin/rails test:all
```

## Запуск процессов на хосте

Для локального запуска нужны Ruby 4.0.10 и PostgreSQL. Все переменные с примерами находятся в `.env.example`: адреса Rails, PostgreSQL, Kafka, RabbitMQ и gRPC, а также переменные Docker Compose. Скопируйте файл в `.env` и при необходимости измените значения. `.env` загружается через `dotenv-rails` и не коммитируется.

PostgreSQL из Compose опубликован на порту `5433`, поэтому пример настроен на него. Для PostgreSQL, запущенного прямо на хосте, обычно нужно поменять `DATABASE_PORT` на `5432` и указать своего пользователя.

Пример запуска с RVM. На macOS при отсутствии OpenSSL 3 сначала выполните `brew install openssl@3`.

```bash
source "$HOME/.rvm/scripts/rvm"
rvm 4.0.10
cp .env.example .env
# На macOS собираем openssl gem через OpenSSL 3, а не несовместимый OpenSSL 4:
bundle config set --local build.openssl --with-openssl-dir="$(brew --prefix openssl@3)"
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/rails server
bin/kafka_consumer
```

`bin/rails server` и consumers должны работать в разных терминалах. Для AMQP запустите `bin/amqp_consumer`, для gRPC — `bin/grpc_server`. После запуска процессов выберите нужный транспорт в header.
