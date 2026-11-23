class Client < ApplicationRecord
  has_secure_password

  has_many :tasks, as: :creator, dependent: :destroy

  validates :email, presence: true, uniqueness: { case_sensitive: false }
  normalizes :email, with: ->(email) { email.strip.downcase }
end
