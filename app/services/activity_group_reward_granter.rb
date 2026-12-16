# frozen_string_literal: true

# Awards marked cells of a grading sheet. Nothing here can be taken back, so a batch either goes through whole
# or not at all: one multiplier that is off the list, or locked for its column, rejects every pair.
class ActivityGroupRewardGranter
  class Error < StandardError; end
  class InvalidMultiplier < Error; end
  class BlockedMultiplier < Error; end

  # pairs: [category_id, student_id] granted now. skipped: pairs somebody else awarded in the meantime.
  Result = Data.define(:pairs, :total, :students, :multiplied, :skipped) do
    def any? = pairs.any?
  end

  def initialize(activity_group:, story_group:, granted_by: nil)
    @categories = activity_group.activity_group_categories.reject(&:hidden?).index_by(&:id)
    @students   = story_group.student_memberships.index_by(&:id)
    @granted_by = granted_by
  end

  # completed_pairs: Set of [category_id, student_id]. multipliers: { [category_id, student_id] => BigDecimal },
  # a missing pair means 1×; nil or a value off RewardMultiplier::ALLOWED is rejected.
  def save(completed_pairs, multipliers = {})
    ActiveRecord::Base.transaction do
      candidates = completed_pairs.select { |category_id, student_id| valid_pair?(category_id, student_id) }
      candidates = candidates.sort

      # Who is awarded to whom is read only once the students are locked: two teachers saving the same
      # sheet are served one after the other, and the second sees what the first did.
      lock_students(candidates)
      existing = existing_rewards
      pending  = candidates.reject { |pair| existing.include?(pair) }

      validate_multipliers!(pending, multipliers)
      grant_all(pending, multipliers, skipped: candidates.size - pending.size)
    end
  end

  private

  def valid_pair?(category_id, student_id)
    @categories[category_id] && @students[student_id]
  end

  # In id order, so two requests locking overlapping students cannot wait on each other.
  def lock_students(pairs)
    StoryGroupStudent.where(id: pairs.map(&:last).uniq).order(:id).lock.pluck(:id)
  end

  def existing_rewards
    StudentsActivityGroupCategory
      .where(activity_group_category_id: @categories.keys)
      .pluck(:activity_group_category_id, :student_id)
      .to_set
  end

  def validate_multipliers!(pairs, multipliers)
    pairs.each do |pair|
      multiplier = multipliers.fetch(pair, RewardMultiplier::DEFAULT)

      raise InvalidMultiplier, "#{multiplier.inspect} for #{pair.inspect}" unless RewardMultiplier::ALLOWED.include?(multiplier)
      next unless RewardMultiplier.blocked?(@categories[pair.first].reward, multiplier)

      raise BlockedMultiplier, "#{multiplier.to_s('F')}× changes nothing for #{pair.inspect}"
    end
  end

  def grant_all(pairs, multipliers, skipped:)
    awards = pairs.map do |category_id, student_id|
      grant(category: @categories[category_id], student: @students[student_id],
            multiplier: multipliers.fetch([category_id, student_id], RewardMultiplier::DEFAULT),)
    end

    Result.new(pairs:      pairs,
               total:      awards.sum(&:points),
               students:   pairs.map(&:last).uniq.size,
               multiplied: awards.count(&:multiplied?),
               skipped:    skipped,)
  end

  def grant(category:, student:, multiplier:)
    award = StudentsActivityGroupCategory.create!(
      activity_group_category_id: category.id,
      student_id:                 student.id,
      reward_multiplier:          multiplier,
    )

    CurrencyTransaction.create!(
      student:           student,
      amount:            award.points,
      kind:              :reward,
      transactionable:   category,
      reward_multiplier: multiplier,
      granted_by_user:   @granted_by,
    )

    student.increment!(:current_currency, award.points)
    student.increment!(:total_currency, award.points)

    award
  end
end
