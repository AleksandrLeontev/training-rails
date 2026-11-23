require "grpc"
require_relative "../../../lib/grpc/tasks_services_pb"

module TaskCreation
  # gRPC-клиент: вызывает удалённый метод CreateTask так, будто это обычный Ruby-метод.
  class GrpcPublisher
    def self.publish(payload)
      # Stub сгенерирован из proto/tasks.proto. Незашифрованный канал используется только для локального примера.
      stub = Tasks::TaskService::Stub.new(ENV.fetch("GRPC_TASK_SERVER", "localhost:50051"), :this_channel_is_insecure)
      # В отличие от Kafka здесь данные кодируются protobuf-классом, а не JSON.
      request = Tasks::CreateTaskRequest.new(
        id: payload.fetch(:id).to_s,
        title: payload.fetch(:title).to_s,
        description: payload.fetch(:description).to_s,
        priority: payload.fetch(:priority).to_s,
        creator_type: payload.fetch(:creator_type).to_s,
        creator_id: payload.fetch(:creator_id).to_i
      )
      # Unary RPC: клиент ждёт, пока сервер сохранит задачу и вернёт CreateTaskResponse.
      response = stub.create_task(request)
      Rails.logger.info("gRPC CreateTask response received: id=#{response.id}")
      response
    rescue GRPC::BadStatus => error
      raise DeliveryError, "gRPC request failed: #{error.message}"
    end
  end
end
