# frozen_string_literal: true

require 'test_helper'

class StudentsActivityGroupCategoryTest < ActiveSupport::TestCase
  setup do
    @category = FactoryBot.create(:activity_group_category, reward: 3)
    @student  = FactoryBot.create(:story_group_student)
  end

  test 'creating an award snapshots the reward and the points at 1x' do
    award = StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category)

    assert_equal [3, 1, 3], [award.base_reward, award.reward_multiplier, award.points]
    assert_not award.multiplied?
  end

  test 'a multiplier is applied with rounding up' do
    award = StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category,
                                                  reward_multiplier: BigDecimal('0.5'),)

    assert_equal [3, 2], [award.base_reward, award.points]
    assert award.multiplied?
  end

  test 'the snapshot survives a later change of the reward' do
    award = StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category)
    @category.update!(reward: 50)

    award.reload
    assert_equal [3, 3], [award.base_reward, award.points]
  end

  test 'a multiplier off the list is invalid' do
    award = StudentsActivityGroupCategory.new(student: @student, activity_group_category: @category,
                                              reward_multiplier: BigDecimal('1.5'),)

    assert_not award.valid?
    assert award.errors.of_kind?(:reward_multiplier, :inclusion)
  end

  test 'a multiplier that pays what 1x pays is invalid' do
    one   = FactoryBot.create(:activity_group_category, reward: 1)
    award = StudentsActivityGroupCategory.new(student: @student, activity_group_category: one,
                                              reward_multiplier: BigDecimal('0.5'),)

    assert_not award.valid?
    assert award.errors.of_kind?(:reward_multiplier, :blocked)
  end

  test 'one award per student and column' do
    StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category)

    assert_not StudentsActivityGroupCategory.new(student: @student, activity_group_category: @category).valid?
  end
end
