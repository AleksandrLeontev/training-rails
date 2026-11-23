require "grpc"
require_relative "../../../lib/grpc/tasks_services_pb"

module TaskCreation
  class GrpcServer
    # Реализация сервиса, сгенерированного из proto/tasks.proto.
    class TaskService < Tasks::TaskService::Service
      # Этот метод вызывается gRPC-сервером на каждый удалённый CreateTask.
      def create_task(request, _call)
        Rails.logger.info("gRPC CreateTask received: id=#{request.id}")
        # Сохраняем через общий Creator, чтобы поведение не отличалось от direct и Kafka.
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
        # При повторном UUID created=false, а существующая задача не дублируется.
        Tasks::CreateTaskResponse.new(id: task.id, created: task.previously_new_record?)
      rescue ActiveRecord::RecordInvalid, KeyError => error
        # Ошибка валидации превращается в понятный gRPC-статус INVALID_ARGUMENT для клиента.
        raise GRPC::InvalidArgument.new(error.message)
      end
    end

    def self.run
      # Это отдельный HTTP/2-сервер, а не endpoint внутри Puma/Rails.
      server = GRPC::RpcServer.new
      address = ENV.fetch("GRPC_TASK_SERVER_BIND", "0.0.0.0:50051")
      server.add_http2_port(address, :this_port_is_insecure)
      # Регистрируем реализацию TaskService и блокируем процесс в цикле обработки RPC.
      server.handle(TaskService.new)
      Rails.logger.info("gRPC task server listening on #{address}")
      server.run_till_terminated
    end
  end
end
