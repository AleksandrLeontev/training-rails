module TaskCreation
  module Publisher
    def self.publish(attributes)
      payload = attributes.symbolize_keys.slice(:id, :title, :description, :priority, :creator_type, :creator_id)
      payload[:id] ||= SecureRandom.uuid

      case TaskCreation.transport
      when :direct
        Creator.call(payload)
      when :kafka
        KafkaPublisher.publish(payload)
      when :grpc
        GrpcPublisher.publish(payload)
      else
        raise Error, "Unknown TASK_CREATION_TRANSPORT: #{TaskCreation.transport}"
      end
    end
  end
end
