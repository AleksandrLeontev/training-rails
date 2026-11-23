require "bunny"

module TaskCreation
  # Отдельный AMQP-цикл: получает задачи из RabbitMQ и подтверждает сообщения после записи в PostgreSQL.
  class AmqpConsumer
    def self.run
      new.run
    end

    def run
      connection = Bunny.new(ENV.fetch("RABBITMQ_URL", "amqp://guest:guest@localhost:5672"))
      connection.start
      channel = connection.create_channel
      # Берём следующее сообщение только после подтверждения предыдущего.
      channel.prefetch(1)
      queue = channel.queue(AmqpPublisher.queue_name, durable: true)

      Rails.logger.info("AMQP consumer subscribed to #{AmqpPublisher.queue_name}")
      queue.subscribe(manual_ack: true, block: true) do |delivery_info, _properties, body|
        Rails.logger.info(
          "AMQP message received: exchange=#{delivery_info.exchange} " \
          "routing_key=#{delivery_info.routing_key} delivery_tag=#{delivery_info.delivery_tag}"
        )
        payload = JSON.parse(body)
        Rails.application.executor.wrap { Creator.call(payload) }
        # Ack отправляется только после успешной записи. При падении до ack RabbitMQ вернёт сообщение в очередь.
        channel.ack(delivery_info.delivery_tag)
      end
    ensure
      # Если процесс завершился без ack, RabbitMQ сможет повторно доставить сообщение.
      connection&.close
    end
  end
end
