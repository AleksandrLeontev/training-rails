class CreateTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :tasks, id: :uuid do |t|
      t.string :title, null: false
      t.text :description, null: false
      t.integer :priority, null: false, default: 1
      t.integer :status, null: false, default: 0
      t.references :creator, polymorphic: true, null: false
      t.references :manager, foreign_key: true
      t.timestamps
    end
  end
end
