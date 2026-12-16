# frozen_string_literal: true

# The grading table — "Ocenianie". One PATCH grants every marked cell at once,
# and nothing here can take an award back.
class StudentsActivityGroupCategoriesController < ApplicationController
  include StoryGroupAuthorization

  before_action :set_story_group
  before_action :authorize_story_group_manage!
  before_action :set_activity_group

  # GET .../activity_groups/:activity_group_id/students_activity_group_categories/edit
  def edit
    @sheet = GradeSheet.new(@activity_group)

    # Cells granted by the request that just redirected here, so they can play
    # the stamp animation instead of simply being locked on arrival.
    @awarded_pairs = Array(flash[:awarded_pairs]).to_set { |pair| pair.map(&:to_i) }

  end

  # PATCH .../activity_groups/:activity_group_id/students_activity_group_categories
  def update
    result = ActivityGroupRewardGranter.new(activity_group: @activity_group, story_group: @story_group,
                                            granted_by: current_user,)
                                       .save(parsed_reward_params, parsed_multiplier_params)

    flash[:awarded_pairs] = result.pairs
    redirect_to grading_path, notice: award_notice(result), status: :see_other
  rescue ActivityGroupRewardGranter::InvalidMultiplier
    redirect_to grading_path, status: :see_other,
                              alert:  t('students_activity_group_categories.flash.invalid_multiplier')
  rescue ActivityGroupRewardGranter::BlockedMultiplier
    redirect_to grading_path, status: :see_other,
                              alert:  t('students_activity_group_categories.flash.blocked_multiplier')
  end

  private

  def set_story_group
    @story_group = StoryGroup.find(params.expect(:story_group_id))
  end

  def set_activity_group
    @activity_group = @story_group.activity_groups.kept.find(params.expect(:activity_group_id))
  end

  def grading_path
    edit_story_group_activity_group_students_activity_group_categories_path(@story_group, @activity_group)
  end

  def award_notice(result)
    return nothing_notice(result) if result.pairs.none?

    scope = 'students_activity_group_categories.flash'

    [
      t("#{scope}.awarded", total: result.total, currency: @story_group.currency_name, count: result.students),
      (t("#{scope}.with_multiplier", count: result.multiplied) if result.multiplied.positive?),
      (t("#{scope}.skipped", count: result.skipped) if result.skipped.positive?),
    ].compact.join(' ')
  end

  def nothing_notice(result)
    return t('students_activity_group_categories.flash.only_skipped') if result.skipped.positive?

    t('students_activity_group_categories.flash.nothing')
  end

  # `completions[student_id][category_id]`. A missing key is not a revocation —
  # submitting nothing grants nothing, it does not clear the sheet. There is no
  # way to un-grant, by design.
  def parsed_reward_params
    set = Set.new
    params.expect(completions: {}).each do |student_id, category_hash|
      category_hash.each_key { |category_id| set.add([category_id.to_i, student_id.to_i]) }
    end
    set
  rescue ActionController::ParameterMissing
    set
  end

  # `multipliers[student_id][category_id]`, as the grading table sends it for fields marked with a multiplier
  # other than 1×. A missing pair means 1×; a value off the list becomes nil, which the granter rejects.
  def parsed_multiplier_params
    raw = params[:multipliers]
    return {} unless raw.respond_to?(:to_unsafe_h)

    raw.to_unsafe_h.each_with_object({}) do |(student_id, category_hash), parsed|
      next unless category_hash.is_a?(Hash)

      category_hash.each do |category_id, value|
        parsed[[category_id.to_i, student_id.to_i]] = RewardMultiplier.parse(value)
      end
    end
  end
end
