class CreateClientsAndManagers < ActiveRecord::Migration[8.1]
  def change
    create_table :clients do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.timestamps
    end

    add_index :clients, "lower(email)", unique: true

    create_table :managers do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.timestamps
    end

    add_index :managers, "lower(email)", unique: true
  end
end
