require "bunny"

module TaskCreation
  # AMQP-продюсер: отправляет JSON в RabbitMQ, но сам не обращается к БД.
  class AmqpPublisher
    def self.publish(payload)
      # На хосте используется guest:guest@localhost, а в Compose URL приходит из переменной RABBITMQ_URL.
      connection = Bunny.new(ENV.fetch("RABBITMQ_URL", "amqp://guest:guest@localhost:5672"))
      connection.start
      channel = connection.create_channel
      # Durable queue переживает перезапуск RabbitMQ. Создание очереди идемпотентно.
      queue = channel.queue(queue_name, durable: true)
      # Default exchange доставляет сообщение в очередь с таким же именем, как routing key.
      # persistent просит RabbitMQ сохранить сообщение на диск, message_id помогает искать его в UI.
      queue.publish(payload.to_json, persistent: true, message_id: payload.fetch(:id).to_s)
      Rails.logger.info("AMQP message published: queue=#{queue_name} message_id=#{payload.fetch(:id)}")
      true
    rescue Bunny::Exception => error
      raise DeliveryError, "AMQP publish failed: #{error.message}"
    ensure
      # Закрытие соединения также закрывает открытый канал.
      connection&.close
    end

    def self.queue_name
      ENV.fetch("RABBITMQ_TASKS_QUEUE", "tasks.create")
    end
  end
end
