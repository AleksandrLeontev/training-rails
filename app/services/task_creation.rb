module TaskCreation
  class Error < StandardError; end
  class DeliveryError < Error; end

  def self.transport
    ENV.fetch("TASK_CREATION_TRANSPORT", "direct").to_sym
  end
end
