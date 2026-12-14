# frozen_string_literal: true

require 'test_helper'

class ActivityGroupsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @teacher = FactoryBot.create(:user, :teacher)
    @story_group = FactoryBot.create(:story_group, owner: @teacher)
    @template = FactoryBot.create(:activity_group_template, story_group: @story_group, base_name: 'Lab')
    @template_category = FactoryBot.create(:activity_group_template_category,
                                           activity_group_template: @template,
                                           didactic_description:    'Task 1',
                                           reward:                  10,
                                           position:                0,)
    @activity_group = FactoryBot.create(:activity_group,
                                        story_group:             @story_group,
                                        activity_group_template: @template,
                                        name:                    'Lab 1',)
    @category = FactoryBot.create(:activity_group_category, activity_group: @activity_group)
    sign_in @teacher
  end

  test 'should get index' do
    get story_group_activity_groups_url(@story_group)
    assert_response :success
  end

  test 'should get edit' do
    get edit_story_group_activity_group_url(@story_group, @activity_group)
    assert_response :success
  end

  test 'should get the create dialog for a template' do
    get new_story_group_activity_group_url(@story_group, template_id: @template.id)

    assert_response :success
    assert_select 'h2', 'Nowy arkusz z szablonu Lab'
  end

  test 'should create activity group with auto-generated name' do
    assert_difference('ActivityGroup.count', 1) do
      post story_group_activity_groups_url(@story_group),
           params: { activity_group: { activity_group_template_id: @template.id } }
    end

    assert_equal 'Lab 2', ActivityGroup.last!.name
    assert_turbo_redirected_to story_group_activity_groups_url(@story_group)
  end

  test 'creating leaves the dialog through a turbo-stream redirect' do
    post story_group_activity_groups_url(@story_group),
         params:  { activity_group: { activity_group_template_id: @template.id } },
         headers: { 'Turbo-Frame' => 'modal' }

    assert_turbo_redirected_to story_group_activity_groups_url(@story_group)
  end

  test 'a refused creation also leaves the dialog' do
    @template_category.update_column(:didactic_description, nil)

    post story_group_activity_groups_url(@story_group),
         params:  { activity_group: { activity_group_template_id: @template.id } },
         headers: { 'Turbo-Frame' => 'modal' }

    assert_turbo_redirected_to story_group_activity_groups_url(@story_group)
    assert_match(/Podaj, za co jest nagroda\./, flash[:alert])
  end

  test 'should create activity group with provided name' do
    assert_difference('ActivityGroup.count', 1) do
      post story_group_activity_groups_url(@story_group),
           params: { activity_group: { activity_group_template_id: @template.id, name: 'Custom Name' } }
    end

    assert_equal 'Custom Name', ActivityGroup.last!.name
  end

  test 'should create several groups when the dialog is in bulk mode' do
    assert_difference('ActivityGroup.count', 3) do
      post story_group_activity_groups_url(@story_group),
           params: {
             activity_group: { activity_group_template_id: @template.id, mode: 'many' },
             count:          3,
           }
    end

    assert_equal ['Lab 2', 'Lab 3', 'Lab 4'],
                 ActivityGroup.where(activity_group_template: @template).order(:id).last(3).map(&:name)
    assert_turbo_redirected_to story_group_activity_groups_url(@story_group)
  end

  test 'should copy categories from template on create' do
    post story_group_activity_groups_url(@story_group),
         params: { activity_group: { activity_group_template_id: @template.id } }
    group = ActivityGroup.last!

    assert_equal @template.categories.count, group.activity_group_categories.count
    assert_equal 'Task 1', group.activity_group_categories.first.didactic_description
    assert_equal 10, group.activity_group_categories.first.reward
  end

  test 'should update activity group' do
    patch story_group_activity_group_url(@story_group, @activity_group),
          params: { activity_group: { name: 'Updated Lab' } }

    assert_equal 'Updated Lab', @activity_group.reload.name
    assert_redirected_to story_group_activity_groups_url(@story_group)
  end

  test 'should refuse a sheet left without a single visible column' do
    patch story_group_activity_group_url(@story_group, @activity_group),
          params: {
            activity_group: {
              name:                                 'Lab 1',
              activity_group_categories_attributes: {
                '0' => { id: @category.id, _destroy: '1' },
              },
            },
          }

    assert_response :unprocessable_content
    assert_predicate @category.reload, :persisted?
  end

  test 'should stamp columns_modified_at only when the columns change' do
    patch story_group_activity_group_url(@story_group, @activity_group),
          params: { activity_group: { name: 'Renamed' } }
    assert_nil @activity_group.reload.columns_modified_at

    patch story_group_activity_group_url(@story_group, @activity_group),
          params: {
            activity_group: {
              activity_group_categories_attributes: {
                '0' => { id: @category.id, didactic_description: 'Something else' },
              },
            },
          }
    assert_not_nil @activity_group.reload.columns_modified_at
  end

  test 'should hide rather than destroy a column that has already been awarded' do
    student = FactoryBot.create(:story_group_student, story_group: @story_group,
                                                      user:        FactoryBot.create(:user),)
    FactoryBot.create(:students_activity_group_category, student: student, activity_group_category: @category)
    other = FactoryBot.create(:activity_group_category, activity_group: @activity_group, position: 1)

    assert_no_difference('ActivityGroupCategory.count') do
      patch story_group_activity_group_url(@story_group, @activity_group),
            params: {
              activity_group: {
                activity_group_categories_attributes: {
                  '0' => { id: @category.id, _destroy: '1' },
                },
              },
            }
    end

    assert_predicate @category.reload, :hidden?
    assert_not other.reload.hidden?
  end

  test 'should soft delete activity group' do
    assert_no_difference('ActivityGroup.count') do
      delete story_group_activity_group_url(@story_group, @activity_group)
    end

    assert_predicate @activity_group.reload, :deleted?
    assert_empty @story_group.activity_groups.kept
  end

  test 'a deleted sheet is gone from the index and unreachable' do
    @activity_group.soft_delete!

    get story_group_activity_groups_url(@story_group)
    assert_response :success
    assert_select '.gh-sheet-row-name b', false

    get edit_story_group_activity_group_url(@story_group, @activity_group)
    assert_redirected_to root_url
  end

  test 'a student sees visible categories, their rewards and what they earned' do
    student_user = FactoryBot.create(:user)
    student = FactoryBot.create(:story_group_student, story_group: @story_group, user: student_user)
    @category.update!(didactic_description: 'Report', reward: 7)
    FactoryBot.create(:activity_group_category, activity_group: @activity_group, position: 1,
                                                didactic_description: 'Secret', hidden: true,)
    FactoryBot.create(:students_activity_group_category, student: student, activity_group_category: @category)
    sign_out
    sign_in student_user

    get story_group_activity_groups_url(@story_group)

    assert_response :success
    assert_select '.gh-student-sheet h2', 'Lab 1'
    assert_select '.gh-student-sheet-category--earned b', 'Report'
    assert_select '.gh-student-sheet-reward', /\+7/
    assert_select 'b', text: 'Secret', count: 0
    assert_select '.gh-template-panel', false
  end

  test 'a student sees the multiplier an award was paid with and the base reward' do
    student_user = FactoryBot.create(:user)
    student = FactoryBot.create(:story_group_student, story_group: @story_group, user: student_user)
    @category.update!(didactic_description: 'Report', reward: 7)
    StudentsActivityGroupCategory.create!(student: student, activity_group_category: @category,
                                          reward_multiplier: BigDecimal(3),)
    @category.update!(reward: 1)
    sign_out
    sign_in student_user

    get story_group_activity_groups_url(@story_group)

    assert_select '.gh-student-sheet-reward', /\+21/
    assert_select '.gh-student-sheet-reward .gh-tag[title*="+7"][title*="3×"][title*="+21"]', 1
    assert_select '.gh-student-sheet-reward .gh-tag', text: /×3/
  end

  test 'a student can not open sheet management' do
    student_user = FactoryBot.create(:user)
    FactoryBot.create(:story_group_student, story_group: @story_group, user: student_user)
    sign_out
    sign_in student_user

    get edit_story_group_activity_group_url(@story_group, @activity_group)
    assert_redirected_to root_url
  end

  test 'should not access groups for story group not managed by teacher' do
    other_story_group = FactoryBot.create(:story_group)
    get story_group_activity_groups_url(other_story_group)
    assert_redirected_to root_url
  end

  test 'should not create group without authentication' do
    sign_out
    assert_no_difference('ActivityGroup.count') do
      post story_group_activity_groups_url(@story_group),
           params: { activity_group: { activity_group_template_id: @template.id } }
    end
  end

  test 'should set and clear the tag of a sheet' do
    patch story_group_activity_group_url(@story_group, @activity_group),
          params: { activity_group: { name: 'Lab 1', tag: 'Labs' } }

    assert_equal 'Labs', @activity_group.reload.tag

    patch story_group_activity_group_url(@story_group, @activity_group),
          params: { activity_group: { name: 'Lab 1', tag: '' } }

    assert_nil @activity_group.reload.tag
  end

  test 'should refuse a too long tag' do
    patch story_group_activity_group_url(@story_group, @activity_group),
          params: { activity_group: { name: 'Lab 1', tag: 'a' * 41 } }

    assert_response :unprocessable_content
    assert_nil @activity_group.reload.tag
  end

  test 'should create sheets tagged like their template' do
    @template.update!(tag: 'Labs')

    post story_group_activity_groups_url(@story_group),
         params: { activity_group: { activity_group_template_id: @template.id, name: 'Lab 2' } }

    assert_equal 'Labs', @story_group.activity_groups.find_by!(name: 'Lab 2').tag
  end

  test 'should show the tag and offer existing tags in the edit form' do
    @activity_group.update!(tag: 'Labs')

    get edit_story_group_activity_group_url(@story_group, @activity_group)

    assert_select 'input[name="activity_group[tag]"][value="Labs"]'
    assert_select 'datalist#gh-sheet-tags option[value="Labs"]'
  end

  test 'should show the tag on the sheet list' do
    @activity_group.update!(tag: 'Labs')

    get story_group_activity_groups_url(@story_group)

    assert_select '.gh-sheet-row .gh-tag', text: 'Labs'
  end

  test 'should show the tag to a student' do
    student = FactoryBot.create(:user)
    FactoryBot.create(:story_group_student, story_group: @story_group, user: student)
    @activity_group.update!(tag: 'Labs')
    sign_out
    sign_in student

    get story_group_activity_groups_url(@story_group)

    assert_select '.gh-student-sheet-heading .gh-tag', text: 'Labs'
  end
end
