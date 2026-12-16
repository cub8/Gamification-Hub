# frozen_string_literal: true

class AddRewardMultiplierColumns < ActiveRecord::Migration[8.1]
  def change
    change_table :students_activity_group_categories, bulk: true do |t|
      t.integer :base_reward
      t.integer :points
      t.decimal :reward_multiplier, precision: 3, scale: 1, null: false, default: 1.0
    end

    add_column :currency_transactions, :reward_multiplier, :decimal, precision: 3, scale: 1, null: false, default: 1.0
  end
end
