# frozen_string_literal: true

require 'test_helper'

class CurrencyLedgerMultiplierTest < ActionDispatch::IntegrationTest
  setup do
    @teacher     = FactoryBot.create(:user, :teacher)
    @story_group = FactoryBot.create(:story_group, owner: @teacher)
    sheet        = FactoryBot.create(:activity_group, story_group: @story_group)
    @category    = FactoryBot.create(:activity_group_category, activity_group: sheet, reward: 4)
    @student     = FactoryBot.create(:story_group_student, story_group: @story_group,
                                                           user:        FactoryBot.create(:user, :student),)
    ActivityGroupRewardGranter.new(activity_group: sheet, story_group: @story_group, granted_by: @teacher)
                              .save(Set[[@category.id, @student.id]], { [@category.id, @student.id] => BigDecimal(5) })
  end

  test 'a reward paid with a multiplier shows it next to the amount, a plain one does not' do
    other = FactoryBot.create(:activity_group_category, activity_group: @category.activity_group, reward: 2,
                                                        position: 1,)
    ActivityGroupRewardGranter.new(activity_group: @category.activity_group.reload, story_group: @story_group)
                              .save(Set[[other.id, @student.id]])
    sign_in @student.user

    get story_group_student_currency_transactions_path(@story_group, @student)

    assert_response :success
    assert_select '.gh-ledger-amount', text: '+20'
    assert_select '.gh-ledger-source .gh-tag', count: 1, text: /×5/
  end
end
