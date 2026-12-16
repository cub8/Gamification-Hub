# frozen_string_literal: true

require 'test_helper'

class StudentsActivityGroupCategoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @teacher        = FactoryBot.create(:user, :teacher)
    @story_group    = FactoryBot.create(:story_group, owner: @teacher)
    @template       = FactoryBot.create(:activity_group_template, story_group: @story_group)
    @activity_group = FactoryBot.create(:activity_group,
                                        story_group:             @story_group,
                                        activity_group_template: @template,)
    @category       = FactoryBot.create(:activity_group_category,
                                        activity_group: @activity_group,
                                        reward:         3,)
    @single         = FactoryBot.create(:activity_group_category,
                                        activity_group: @activity_group,
                                        reward:         1,
                                        position:       1,)
    @student        = FactoryBot.create(:story_group_student,
                                        story_group:      @story_group,
                                        user:             FactoryBot.create(:user, :student),
                                        current_currency: 0,
                                        total_currency:   0,)
    sign_in @teacher
  end

  test 'the grading table offers every multiplier, with 1x pressed' do
    get edit_story_group_activity_group_students_activity_group_categories_url(@story_group, @activity_group)

    assert_response :success
    assert_select '.gh-multiplier-btn', 10
    assert_select '.gh-multiplier-btn', text: '0,5×'
    assert_select '.gh-multiplier-btn[aria-pressed=true]', count: 1, text: '1×'
    assert_select '.gh-grading-cell-mult[hidden]', 2
    assert_select '[data-action*="grading#hotkey"]', 1
  end

  test 'an awarded field shows the multiplier it was awarded with and its locked state' do
    StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category,
                                          reward_multiplier: BigDecimal(3),)

    get edit_story_group_activity_group_students_activity_group_categories_url(@story_group, @activity_group)

    assert_select '.gh-grading-cell--awarded .gh-grading-cell-mult', text: '×3'
    assert_select '.gh-grading-cell--awarded[aria-label*="mnożnik 3×"]', 1
    assert_select '.gh-grading-td-total .gh-grading-total-awarded', text: '9'
  end

  test 'update without multipliers pays the base reward' do
    assert_difference('CurrencyTransaction.count', 1) do
      patch grading_url, params: { completions: { @student.id => { @category.id => '1' } } }
    end

    assert_redirected_to grading_edit_url
    assert_equal 3, CurrencyTransaction.last!.amount
    assert_equal 1, CurrencyTransaction.last!.reward_multiplier
    assert_equal @teacher, CurrencyTransaction.last!.granted_by_user
  end

  test 'update pays the multiplied points and says how many fields had a multiplier' do
    patch grading_url, params: {
      completions: { @student.id => { @category.id => '1' } },
      multipliers: { @student.id => { @category.id => '3' } },
    }

    award = StudentsActivityGroupCategory.last!
    assert_equal [3, 3, 9], [award.base_reward, award.reward_multiplier, award.points]
    assert_equal 9, @student.reload.total_currency
    assert_match(/1 pole z mnożnikiem/, flash[:notice])
  end

  test 'update rounds a half multiplier up' do
    patch grading_url, params: {
      completions: { @student.id => { @category.id => '1' } },
      multipliers: { @student.id => { @category.id => '0.5' } },
    }

    assert_equal 2, StudentsActivityGroupCategory.last!.points
  end

  test 'update refuses a multiplier off the list and awards nothing' do
    assert_no_difference(['StudentsActivityGroupCategory.count', 'CurrencyTransaction.count']) do
      patch grading_url, params: {
        completions: { @student.id => { @category.id => '1' } },
        multipliers: { @student.id => { @category.id => '10' } },
      }
    end

    assert_redirected_to grading_edit_url
    assert_match(/niedozwolony/, flash[:alert])
    assert_equal 0, @student.reload.total_currency
  end

  test 'update refuses a locked multiplier and awards nothing, even for the other fields' do
    assert_no_difference(['StudentsActivityGroupCategory.count', 'CurrencyTransaction.count']) do
      patch grading_url, params: {
        completions: { @student.id => { @category.id => '1', @single.id => '1' } },
        multipliers: { @student.id => { @single.id => '0.5' } },
      }
    end

    assert_match(/nic nie zmienia/, flash[:alert])
  end

  test 'update ignores a malformed multipliers parameter' do
    assert_difference('StudentsActivityGroupCategory.count', 1) do
      patch grading_url, params: { completions: { @student.id => { @category.id => '1' } }, multipliers: 'x' }
    end

    assert_equal 3, StudentsActivityGroupCategory.last!.points
  end

  test 'an already awarded field is left alone and reported' do
    StudentsActivityGroupCategory.create!(student: @student, activity_group_category: @category)

    assert_no_difference('CurrencyTransaction.count') do
      patch grading_url, params: {
        completions: { @student.id => { @category.id => '1' } },
        multipliers: { @student.id => { @category.id => '9' } },
      }
    end

    assert_equal 1, StudentsActivityGroupCategory.last!.reward_multiplier
    assert_match(/były już przyznane/, flash[:notice])
  end

  test 'a student cannot award' do
    sign_out
    sign_in @student.user

    assert_no_difference('StudentsActivityGroupCategory.count') do
      patch grading_url, params: { completions: { @student.id => { @category.id => '1' } } }
    end
  end

  private

  def grading_url
    story_group_activity_group_students_activity_group_categories_url(@story_group, @activity_group)
  end

  def grading_edit_url
    edit_story_group_activity_group_students_activity_group_categories_url(@story_group, @activity_group)
  end
end
