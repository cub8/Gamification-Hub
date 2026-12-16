# frozen_string_literal: true

class GradeSheet
  MULTIPLIERS = RewardMultiplier::ALLOWED
                .map { |value| value == value.to_i ? value.to_i : value.to_f }
                .freeze

  def initialize(activity_group)
    @activity_group = activity_group
  end

  attr_reader :activity_group

  def story_group = activity_group.story_group

  def categories
    @categories ||= activity_group.activity_group_categories.visible.to_a
  end

  def students
    @students ||= story_group.student_memberships.with_user.sort_by { |student| sort_key(student) }
  end

  def awarded?(student, category) = awards.key?([category.id, student.id])

  def awarded_multiplier(student, category)
    awards[[category.id, student.id]]&.reward_multiplier || RewardMultiplier::DEFAULT
  end

  def awarded_total(student)
    categories.sum { |category| awards[[category.id, student.id]]&.points.to_i }
  end

  def max_reward = categories.sum { |category| category.reward.to_i }

  def gradeable? = categories.any? && students.any?

  private

  def awards
    @awards ||= StudentsActivityGroupCategory
                .where(activity_group_category_id: categories.map(&:id))
                .index_by { |award| [award.activity_group_category_id, award.student_id] }
  end

  def sort_key(student)
    name = student.full_name.to_s
    [ActiveSupport::Inflector.transliterate(name).downcase, name, student.id]
  end
end
