# frozen_string_literal: true

class AddInstructionsHiddenToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :instructions_hidden, :boolean, default: false, null: false
  end
end
