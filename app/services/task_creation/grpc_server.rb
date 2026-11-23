require "grpc"
require_relative "../../../lib/grpc/tasks_services_pb"

module TaskCreation
  class GrpcServer
    class TaskService < Tasks::TaskService::Service
      def create_task(request, _call)
        Rails.logger.info("gRPC CreateTask received: id=#{request.id}")
        task = Rails.application.executor.wrap do
          Creator.call(
            id: request.id,
            title: request.title,
            description: request.description,
            priority: request.priority,
            creator_type: request.creator_type,
            creator_id: request.creator_id
          )
        end
        Tasks::CreateTaskResponse.new(id: task.id, created: task.previously_new_record?)
      rescue ActiveRecord::RecordInvalid, KeyError => error
        raise GRPC::InvalidArgument.new(error.message)
      end
    end

    def self.run
      server = GRPC::RpcServer.new
      address = ENV.fetch("GRPC_TASK_SERVER_BIND", "0.0.0.0:50051")
      server.add_http2_port(address, :this_port_is_insecure)
      server.handle(TaskService.new)
      Rails.logger.info("gRPC task server listening on #{address}")
      server.run_till_terminated
    end
  end
end
