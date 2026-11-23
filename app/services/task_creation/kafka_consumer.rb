require "kafka"

module TaskCreation
  # Бесконечный цикл отдельного процесса: читает сообщения Kafka и превращает их обратно в задачи.
  class KafkaConsumer
    def self.run
      new.run
    end

    def run
      kafka = Kafka.new(
        seed_brokers: ENV.fetch("KAFKA_BROKERS", "localhost:9092").split(","),
        client_id: "training-rails-consumer"
      )
      # Consumer group хранит offset: после перезапуска чтение продолжится с непрочитанного сообщения.
      consumer = kafka.consumer(group_id: ENV.fetch("KAFKA_CONSUMER_GROUP", "training-rails-task-creators"))
      # start_from_beginning действует только если у этой группы ещё нет сохранённого offset.
      consumer.subscribe(KafkaPublisher.topic, start_from_beginning: true)

      Rails.logger.info("Kafka consumer subscribed to #{KafkaPublisher.topic}")
      consumer.each_message do |message|
        Rails.logger.info("Kafka message received: topic=#{message.topic} partition=#{message.partition} offset=#{message.offset}")
        # message.value — это JSON, который KafkaPublisher отправил в topic.
        payload = JSON.parse(message.value)
        # Тот же Creator используется и в direct, и в gRPC. Executor освобождает соединения Rails после сообщения.
        Rails.application.executor.wrap { Creator.call(payload) }
      end
    ensure
      # Корректно закрываем consumer при остановке процесса.
      consumer&.stop
    end
  end
end
