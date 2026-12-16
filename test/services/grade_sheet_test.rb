# frozen_string_literal: true

require 'test_helper'

class GradeSheetTest < ActiveSupport::TestCase
  # The multiplier list lives twice, in Ruby (it builds the bar) and in TypeScript (it does the maths).
  # This keeps them from drifting apart.
  test 'MULTIPLIERS matches the TypeScript list' do
    source = Rails.root.join('app/javascript/utils/reward_multiplier.ts').read
    typescript = source[/MULTIPLIERS = \[([^\]]+)\] as const/, 1].split(',').map { |value| Float(value) }

    assert_equal typescript, GradeSheet::MULTIPLIERS.map(&:to_f)
  end

  test 'totals and multipliers come from the awards, not from the current column reward' do
    story_group    = FactoryBot.create(:story_group)
    activity_group = FactoryBot.create(:activity_group, story_group: story_group)
    category       = FactoryBot.create(:activity_group_category, activity_group: activity_group, reward: 7)
    open_category  = FactoryBot.create(:activity_group_category, activity_group: activity_group, reward: 2, position: 1)
    student        = FactoryBot.create(:story_group_student, story_group: story_group)
    StudentsActivityGroupCategory.create!(student: student, activity_group_category: category,
                                          reward_multiplier: BigDecimal(3),)
    category.update!(reward: 100)

    sheet = GradeSheet.new(activity_group.reload)

    assert sheet.awarded?(student, category)
    assert_not sheet.awarded?(student, open_category)
    assert_equal 21, sheet.awarded_total(student)
    assert_equal 3, sheet.awarded_multiplier(student, category)
    assert_equal 1, sheet.awarded_multiplier(student, open_category)
  end
end
