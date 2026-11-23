class Manager < ApplicationRecord
  has_secure_password

  has_many :created_tasks, as: :creator, class_name: "Task", dependent: :destroy
  has_many :assigned_tasks, class_name: "Task", foreign_key: :manager_id, inverse_of: :manager, dependent: :nullify

  validates :email, presence: true, uniqueness: { case_sensitive: false }
  normalizes :email, with: ->(email) { email.strip.downcase }
end
