class TasksController < ApplicationController
  before_action :authenticate_user!
  before_action :require_manager!, only: %i[take solve]

  def index
    @tasks = if current_manager
      Task.includes(:creator, :manager).order(created_at: :desc)
    else
      current_client.tasks.includes(:creator, :manager).order(created_at: :desc)
    end
  end

  def new
    @task = Task.new
  end

  def create
    @task = Task.new(task_params.merge(creator: current_user))

    if @task.valid?
      # Publisher выберет direct, Kafka, AMQP или gRPC по текущему значению из таблицы settings.
      TaskCreation::Publisher.publish(
        @task.attributes.merge("creator_type" => current_user.class.name, "creator_id" => current_user.id)
      )
      redirect_to tasks_path, notice: creation_notice
    else
      render :new, status: :unprocessable_entity
    end
  rescue TaskCreation::DeliveryError => error
    @task.errors.add(:base, error.message)
    render :new, status: :service_unavailable
  end

  def take
    task = Task.find(params[:id])
    task.update!(manager: current_manager, status: :in_progress)
    redirect_to tasks_path, notice: "Задача взята в работу"
  end

  def solve
    task = current_manager.assigned_tasks.find(params[:id])
    task.update!(status: :solved)
    redirect_to tasks_path, notice: "Задача решена"
  end

  private

  def task_params
    params.expect(task: %i[title description priority])
  end

  def creation_notice
    if TaskCreation.transport == :direct
      "Задача создана"
    else
      "Задача отправлена на создание через #{TaskCreation.transport.to_s.upcase}"
    end
  end
end
