# frozen_string_literal: true

# One award: a student got a sheet column. It keeps what was paid at that moment, so later edits of the
# column's reward never change history: the reward then (`base_reward`), the multiplier and the points.
class StudentsActivityGroupCategory < ApplicationRecord
  belongs_to :student, class_name: 'StoryGroupStudent'
  belongs_to :activity_group_category

  before_validation :snapshot, on: :create

  validates :student_id, uniqueness: { scope: :activity_group_category_id }
  validates :reward_multiplier, inclusion: { in: RewardMultiplier::ALLOWED }
  validates :base_reward, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :points, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validate :multiplier_changes_the_result, if: -> { base_reward && reward_multiplier }

  def multiplied? = reward_multiplier != RewardMultiplier::DEFAULT

  private

  def snapshot
    self.base_reward ||= activity_group_category&.reward
    self.points      ||= RewardMultiplier.points(base_reward, reward_multiplier) if base_reward && reward_multiplier
  end

  def multiplier_changes_the_result
    errors.add(:reward_multiplier, :blocked) if RewardMultiplier.blocked?(base_reward, reward_multiplier)
  end
end
