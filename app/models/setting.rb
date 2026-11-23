# EAV-хранилище: key — имя настройки, value — её строковое значение.
class Setting < ApplicationRecord
  TASK_CREATION_TRANSPORT_KEY = "task_creation_transport"
  TASK_CREATION_TRANSPORTS = %w[direct kafka amqp grpc].freeze

  validates :key, presence: true, uniqueness: true

  def self.get(key)
    find_by(key: key)&.value
  end

  def self.set(key, value)
    setting = find_or_initialize_by(key: key)
    setting.update!(value: value.to_s)
    setting
  end

  # Намеренно не кэшируем значение: изменение в UI видно следующему HTTP-запросу без рестарта.
  def self.task_creation_transport
    value = get(TASK_CREATION_TRANSPORT_KEY)
    TASK_CREATION_TRANSPORTS.include?(value) ? value.to_sym : :direct
  end

  def self.task_creation_transport=(transport)
    value = transport.to_s
    raise ArgumentError, "Unknown task creation transport" unless TASK_CREATION_TRANSPORTS.include?(value)

    set(TASK_CREATION_TRANSPORT_KEY, value)
  end
end
