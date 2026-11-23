class Task < ApplicationRecord
  belongs_to :creator, polymorphic: true
  belongs_to :manager, optional: true

  enum :priority, { low: 0, med: 1, high: 2 }, default: :med, validate: true
  enum :status, { open: 0, in_progress: 1, solved: 2 }, default: :open, validate: true

  validates :title, presence: true
  validates :description, presence: true
end
