class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_client, :current_manager, :current_user

  private

  def current_client
    @current_client ||= Client.find_by(id: session[:client_id]) if session[:client_id]
  end

  def current_manager
    @current_manager ||= Manager.find_by(id: session[:manager_id]) if session[:manager_id]
  end

  def current_user
    current_client || current_manager
  end

  def authenticate_user!
    redirect_to login_path, alert: "Сначала войдите в систему" unless current_user
  end

  def require_manager!
    redirect_to tasks_path, alert: "Это действие доступно только менеджеру" unless current_manager
  end
end
