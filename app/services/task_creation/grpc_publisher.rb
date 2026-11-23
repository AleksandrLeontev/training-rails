require "grpc"
require_relative "../../../lib/grpc/tasks_services_pb"

module TaskCreation
  class GrpcPublisher
    def self.publish(payload)
      stub = Tasks::TaskService::Stub.new(ENV.fetch("GRPC_TASK_SERVER", "localhost:50051"), :this_channel_is_insecure)
      request = Tasks::CreateTaskRequest.new(
        id: payload.fetch(:id).to_s,
        title: payload.fetch(:title).to_s,
        description: payload.fetch(:description).to_s,
        priority: payload.fetch(:priority).to_s,
        creator_type: payload.fetch(:creator_type).to_s,
        creator_id: payload.fetch(:creator_id).to_i
      )
      response = stub.create_task(request)
      Rails.logger.info("gRPC CreateTask response received: id=#{response.id}")
      response
    rescue GRPC::BadStatus => error
      raise DeliveryError, "gRPC request failed: #{error.message}"
    end
  end
end
