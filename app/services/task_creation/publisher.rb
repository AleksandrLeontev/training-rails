module TaskCreation
  module Publisher
    def self.publish(attributes)
      payload = attributes.symbolize_keys.slice(:id, :title, :description, :priority, :creator_type, :creator_id)
      payload[:id] ||= SecureRandom.uuid

      # Транспорт хранится в settings, поэтому выбор применяется к следующему запросу без рестарта Rails.
      case TaskCreation.transport
      when :direct
        # Без инфраструктуры: сохраняем задачу в этом же процессе и сразу возвращаем Active Record-объект.
        Creator.call(payload)
      when :kafka
        # Только публикуем JSON. Запись в БД позже выполнит отдельный Kafka consumer.
        KafkaPublisher.publish(payload)
      when :amqp
        # Публикуем JSON в RabbitMQ. Отдельный AMQP consumer сохранит задачу и отправит ack.
        AmqpPublisher.publish(payload)
      when :grpc
        # Синхронно вызываем gRPC-сервер и ждём, пока он сохранит задачу и вернёт ответ.
        GrpcPublisher.publish(payload)
      else
        raise Error, "Unknown task creation transport: #{TaskCreation.transport}"
      end
    end
  end
end
