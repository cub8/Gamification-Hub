# frozen_string_literal: true

require 'test_helper'

class StudentSheetListTest < ActiveSupport::TestCase
  setup do
    @story_group    = FactoryBot.create(:story_group)
    @activity_group = FactoryBot.create(:activity_group, story_group: @story_group)
    @multiplied     = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 3)
    @plain          = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 2,
                                                                  position: 1,)
    @open           = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 4,
                                                                  position: 2,)
    @student        = FactoryBot.create(:story_group_student, story_group: @story_group)
    StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @multiplied,
                                          reward_multiplier: BigDecimal(2),)
    StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @plain)
  end

  test 'earned adds up what the awards paid, the maximum stays the sum of the rewards' do
    sheet = StudentSheetList.new(story_group: @story_group, membership: @student).sheets.first

    assert_equal 8, sheet.earned
    assert_equal 9, sheet.max_reward
    assert_not sheet.complete?
  end

  test 'a category shows the multiplier it was earned with' do
    categories = StudentSheetList.new(story_group: @story_group, membership: @student).sheets.first.categories
    multiplied, plain, open = categories

    assert multiplied.multiplied?
    assert_equal [3, 2, 6], [multiplied.base_reward, multiplied.multiplier, multiplied.points]
    assert_not plain.multiplied?
    assert_equal [4, false], [open.points, open.earned?]
  end

  test 'what was earned does not change when the column reward is edited' do
    @multiplied.update!(reward: 50)

    sheet = StudentSheetList.new(story_group: @story_group, membership: @student).sheets.first

    assert_equal 8, sheet.earned
  end
end
