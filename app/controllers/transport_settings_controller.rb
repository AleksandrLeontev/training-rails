class TransportSettingsController < ApplicationController
  before_action :authenticate_user!

  def update
    Setting.task_creation_transport = params[:task_creation_transport]
    redirect_back fallback_location: tasks_path, notice: "Транспорт изменён: #{TaskCreation.transport}"
  rescue ArgumentError
    redirect_back fallback_location: tasks_path, alert: "Неизвестный транспорт"
  end
end
