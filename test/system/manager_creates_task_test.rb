require "application_system_test_case"

class ManagerCreatesTaskTest < ApplicationSystemTestCase
  setup do
    @previous_transport = TaskCreation.transport
    Setting.task_creation_transport = :direct
  end

  teardown do
    Setting.task_creation_transport = @previous_transport
  end

  test "manager signs in and creates a task" do
    manager = managers(:one)

    assert_difference("Task.count", 1) do
      visit login_path
      select "Менеджер", from: "Тип аккаунта"
      fill_in "Email", with: manager.email
      fill_in "Пароль", with: "password"
      click_button "Войти"

      assert_text "Вы вошли в систему"
      choose "direct"
      click_button "Применить"
      assert_text "Транспорт изменён: direct"

      click_link "Новая задача"
      fill_in "Название", with: "Проверить работу площадки"
      fill_in "Описание", with: "Проверить создание задачи менеджером"
      select "Высокий", from: "Приоритет"
      click_button "Создать задачу"

      assert_text "Задача создана"
      assert_text "Проверить работу площадки"
      assert_text "Высокий"
    end

    task = Task.order(:created_at).last
    assert_equal manager, task.creator
    assert_equal "high", task.priority
  end
end
