# frozen_string_literal: true

require 'test_helper'

class TeacherOverviewTest < ActiveSupport::TestCase
  setup do
    @teacher        = FactoryBot.create(:user, :teacher)
    @story_group    = FactoryBot.create(:story_group, owner: @teacher)
    @activity_group = FactoryBot.create(:activity_group, story_group: @story_group)
    @category       = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 5)
    @winner         = FactoryBot.create(:story_group_student, story_group: @story_group)
    @runner_up      = FactoryBot.create(:story_group_student, story_group: @story_group)
  end

  test 'the podium ranks students by the points their awards paid' do
    StudentsActivityGroupCategory.create!(student: @winner, activity_group_category: @category,
                                          reward_multiplier: BigDecimal(3),)
    StudentsActivityGroupCategory.create!(student: @runner_up, activity_group_category: @category)

    podium = TeacherOverview.new(story_group: @story_group).load.recent_sheets.first.podium

    assert_equal [@winner, @runner_up], podium.map(&:student)
    assert_equal [15, 5], podium.map(&:points)
  end

  test 'editing the column reward afterwards does not change the podium' do
    StudentsActivityGroupCategory.create!(student: @winner, activity_group_category: @category,
                                          reward_multiplier: BigDecimal(2),)
    @category.update!(reward: 1)

    podium = TeacherOverview.new(story_group: @story_group).load.recent_sheets.first.podium

    assert_equal [10], podium.map(&:points)
  end
end
