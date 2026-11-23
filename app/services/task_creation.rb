module TaskCreation
  class Error < StandardError; end
  class DeliveryError < Error; end

  def self.transport
    Setting.task_creation_transport
  end
end
