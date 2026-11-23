module TaskCreation
  module Creator
    def self.call(payload)
      attributes = payload.symbolize_keys
      creator_class = { "Client" => Client, "Manager" => Manager }.fetch(attributes.fetch(:creator_type).to_s)
      creator = creator_class.find(attributes.fetch(:creator_id))

      task = Task.find_or_create_by!(id: attributes.fetch(:id)) do |new_task|
        new_task.title = attributes.fetch(:title)
        new_task.description = attributes.fetch(:description)
        new_task.priority = attributes.fetch(:priority)
        new_task.creator = creator
      end
      Rails.logger.info("Task persisted: id=#{task.id} title=#{task.title}")
      task
    end
  end
end
