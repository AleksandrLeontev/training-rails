require "kafka"

module TaskCreation
  class KafkaPublisher
    def self.publish(payload)
      kafka = Kafka.new(
        seed_brokers: ENV.fetch("KAFKA_BROKERS", "localhost:9092").split(","),
        client_id: "training-rails-publisher"
      )
      producer = kafka.producer
      producer.produce(payload.to_json, topic: topic, key: payload.fetch(:id).to_s)
      producer.deliver_messages
      Rails.logger.info("Kafka message published: topic=#{topic} key=#{payload.fetch(:id)}")
      true
    rescue Kafka::Error => error
      raise DeliveryError, "Kafka publish failed: #{error.message}"
    ensure
      producer&.shutdown
    end

    def self.topic
      ENV.fetch("KAFKA_TASKS_TOPIC", "tasks.create")
    end
  end
end
