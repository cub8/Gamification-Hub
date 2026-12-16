# frozen_string_literal: true

require 'test_helper'

class ActivityGroupRewardGranterTest < ActiveSupport::TestCase
  HALF = BigDecimal('0.5')

  setup do
    @teacher        = FactoryBot.create(:user, :teacher)
    @story_group    = FactoryBot.create(:story_group)
    @activity_group = FactoryBot.create(:activity_group, story_group: @story_group)
    @category       = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 10)
    @three          = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 3,
                                                                  position: 1,)
    @one            = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 1,
                                                                  position: 2,)
    @four           = FactoryBot.create(:activity_group_category, activity_group: @activity_group, reward: 4,
                                                                  position: 3,)
    user            = FactoryBot.create(:user, :student)
    @student        = FactoryBot.create(:story_group_student,
                                        user:             user,
                                        story_group:      @story_group,
                                        current_currency: 0,
                                        total_currency:   0,)
    @granter = ActivityGroupRewardGranter.new(activity_group: @activity_group, story_group: @story_group,
                                              granted_by: @teacher,)
  end

  test 'save creates StudentsActivityGroupCategory for new pairs' do
    assert_difference('StudentsActivityGroupCategory.count', 1) do
      @granter.save(Set[[@category.id, @student.id]])
    end
  end

  test 'save creates CurrencyTransaction for new pairs' do
    assert_difference('CurrencyTransaction.count', 1) do
      @granter.save(Set[[@category.id, @student.id]])
    end

    transaction = CurrencyTransaction.last!
    assert_equal @student, transaction.student
    assert_equal @category, transaction.transactionable
    assert_equal 10, transaction.amount
    assert_equal 'reward', transaction.kind
    assert_equal @teacher, transaction.granted_by_user
    assert_equal 1, transaction.reward_multiplier
  end

  test 'save increments student currency' do
    @granter.save(Set[[@category.id, @student.id]])

    @student.reload
    assert_equal 10, @student.current_currency
    assert_equal 10, @student.total_currency
  end

  test 'without a multiplier the award is a snapshot of the reward at 1x' do
    result = @granter.save(Set[[@category.id, @student.id]])
    award  = StudentsActivityGroupCategory.last!

    assert_equal [10, 1, 10], [award.base_reward, award.reward_multiplier, award.points]
    assert_equal 10, result.total
    assert_equal 0, result.multiplied
  end

  test 'a multiplier scales the award, the transaction and the balance' do
    result = @granter.save(Set[[@category.id, @student.id]], { [@category.id, @student.id] => BigDecimal(3) })
    award  = StudentsActivityGroupCategory.last!

    assert_equal [10, 3, 30], [award.base_reward, award.reward_multiplier, award.points]
    assert_equal 30, CurrencyTransaction.last!.amount
    assert_equal 3, CurrencyTransaction.last!.reward_multiplier
    assert_equal [30, 30], [@student.reload.current_currency, @student.total_currency]
    assert_equal [30, 1], [result.total, result.multiplied]
  end

  test 'a half multiplier rounds up' do
    @granter.save(Set[[@three.id, @student.id]], { [@three.id, @student.id] => HALF })

    award = StudentsActivityGroupCategory.last!
    assert_equal [3, 2], [award.base_reward, award.points]
    assert_equal 2, @student.reload.total_currency
  end

  test 'later edits of the column reward leave the award alone' do
    @granter.save(Set[[@category.id, @student.id]], { [@category.id, @student.id] => BigDecimal(2) })
    @category.update!(reward: 99)

    award = StudentsActivityGroupCategory.last!
    assert_equal [10, 20], [award.base_reward, award.points]
  end

  test 'save does not grant reward twice for already completed pair' do
    StudentsActivityGroupCategory.create!(activity_group_category_id: @category.id, student_id: @student.id)

    assert_no_difference('CurrencyTransaction.count') do
      result = @granter.save(Set[[@category.id, @student.id]], { [@category.id, @student.id] => BigDecimal(5) })

      assert_equal 1, result.skipped
      assert_not result.any?
    end

    assert_equal 1, StudentsActivityGroupCategory.last!.reward_multiplier
  end

  test 'a pair awarded after the granter was built is skipped, not an error' do
    other = @four
    ActivityGroupRewardGranter.new(activity_group: @activity_group, story_group: @story_group)
                              .save(Set[[@category.id, @student.id]])

    result = @granter.save(Set[[@category.id, @student.id], [other.id, @student.id]],
                           { [@category.id, @student.id] => BigDecimal(9) })

    assert_equal [[other.id, @student.id]], result.pairs
    assert_equal 1, result.skipped
    assert_equal 14, @student.reload.total_currency
    assert_equal 1, StudentsActivityGroupCategory.find_by!(activity_group_category_id: @category.id).reward_multiplier
  end

  test 'a multiplier off the list rejects the whole batch' do
    other = @four
    pairs = Set[[@category.id, @student.id], [other.id, @student.id]]

    assert_no_difference(['StudentsActivityGroupCategory.count', 'CurrencyTransaction.count']) do
      assert_raises(ActivityGroupRewardGranter::InvalidMultiplier) do
        @granter.save(pairs, { [other.id, @student.id] => nil })
      end
    end

    assert_equal 0, @student.reload.total_currency
  end

  test 'a locked multiplier rejects the whole batch' do
    one   = @one
    pairs = Set[[@category.id, @student.id], [one.id, @student.id]]

    assert_no_difference(['StudentsActivityGroupCategory.count', 'CurrencyTransaction.count']) do
      assert_raises(ActivityGroupRewardGranter::BlockedMultiplier) do
        @granter.save(pairs, { [one.id, @student.id] => HALF })
      end
    end

    assert_equal 0, @student.reload.total_currency
  end

  test 'a multiplier for a pair that is not granted is ignored' do
    assert_nothing_raised do
      @granter.save(Set.new, { [@category.id, @student.id] => nil })
    end
  end

  test 'save ignores pairs with unknown category' do
    assert_no_difference('CurrencyTransaction.count') do
      @granter.save(Set[[0, @student.id]])
    end
  end

  test 'save ignores pairs with unknown student' do
    assert_no_difference('CurrencyTransaction.count') do
      @granter.save(Set[[@category.id, 0]])
    end
  end
end
