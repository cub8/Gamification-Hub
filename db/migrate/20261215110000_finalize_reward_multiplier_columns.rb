# frozen_string_literal: true

# Step 3 of 3 (see AddRewardMultiplierColumns). Run it only after script/backfill_reward_multipliers.rb
# has left no award without points: NOT NULL fails loudly on any row that was missed, and nothing is changed.
# The allowed multipliers and the positive reward are business rules, kept in the app (RewardMultiplier and the
# model validations), not in the database.
class FinalizeRewardMultiplierColumns < ActiveRecord::Migration[8.1]
  def change
    change_column_null :students_activity_group_categories, :base_reward, false
    change_column_null :students_activity_group_categories, :points, false
  end
end
