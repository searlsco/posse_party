class AddCrosspostRetention < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :auto_delete_crossposts, :boolean, null: false, default: false
    add_column :accounts, :delete_after_days, :integer, null: false, default: 28
    add_column :accounts, :keep_if_likes, :integer, default: 5
    add_column :accounts, :keep_if_reposts, :integer, default: 5

    add_column :crossposts, :keep_forever, :boolean, null: false, default: false
    add_column :crossposts, :retry_deletion_at, :datetime
    add_column :crossposts, :remote_deleted_at, :datetime
  end
end
