require "kafka"

module TaskCreation
  class KafkaConsumer
    def self.run
      new.run
    end

    def run
      kafka = Kafka.new(
        seed_brokers: ENV.fetch("KAFKA_BROKERS", "localhost:9092").split(","),
        client_id: "training-rails-consumer"
      )
      consumer = kafka.consumer(group_id: ENV.fetch("KAFKA_CONSUMER_GROUP", "training-rails-task-creators"))
      consumer.subscribe(KafkaPublisher.topic, start_from_beginning: true)

      Rails.logger.info("Kafka consumer subscribed to #{KafkaPublisher.topic}")
      consumer.each_message do |message|
        Rails.logger.info("Kafka message received: topic=#{message.topic} partition=#{message.partition} offset=#{message.offset}")
        payload = JSON.parse(message.value)
        Rails.application.executor.wrap { Creator.call(payload) }
      end
    ensure
      consumer&.stop
    end
  end
end
