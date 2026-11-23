require "kafka"

module TaskCreation
  # Kafka-продюсер: сериализует задачу в JSON и отправляет её брокеру, но сам не обращается к БД.
  class KafkaPublisher
    def self.publish(payload)
      # Начальный адрес брокера. В Docker это kafka:9092, на хосте по умолчанию localhost:9092.
      kafka = Kafka.new(
        seed_brokers: ENV.fetch("KAFKA_BROKERS", "localhost:9092").split(","),
        client_id: "training-rails-publisher"
      )
      producer = kafka.producer
      # produce кладёт сообщение в буфер продюсера. Одинаковый key попадает в одну партицию.
      producer.produce(payload.to_json, topic: topic, key: payload.fetch(:id).to_s)
      # deliver_messages отправляет буфер и ждёт подтверждения брокера. После этого задача ещё может быть не в БД.
      producer.deliver_messages
      Rails.logger.info("Kafka message published: topic=#{topic} key=#{payload.fetch(:id)}")
      true
    rescue Kafka::Error => error
      raise DeliveryError, "Kafka publish failed: #{error.message}"
    ensure
      # Закрываем сетевые соединения продюсера даже при ошибке доставки.
      producer&.shutdown
    end

    # Продюсер и consumer должны использовать один и тот же topic.
    def self.topic
      ENV.fetch("KAFKA_TASKS_TOPIC", "tasks.create")
    end
  end
end
