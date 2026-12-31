class CreateEmailCooldowns < ActiveRecord::Migration[8.1]
  def change
    create_table :email_cooldowns, primary_key: [:user_id, :key] do |t|
      t.references :user, null: false, index: false, foreign_key: {on_delete: :cascade}
      t.string :key, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end
  end
end
