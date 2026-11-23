class SessionsController < ApplicationController
  def new
  end

  def create
    user_class = { "client" => Client, "manager" => Manager }[params[:role]]
    user = user_class&.find_by("lower(email) = ?", params[:email].to_s.downcase)

    if user&.authenticate(params[:password].to_s)
      reset_session
      session[session_key(user)] = user.id
      redirect_to tasks_path, notice: "Вы вошли в систему"
    else
      flash.now[:alert] = "Неверный email, пароль или тип аккаунта"
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Вы вышли из системы"
  end

  private

  def session_key(user)
    user.is_a?(Client) ? :client_id : :manager_id
  end
end
