# frozen_string_literal: true

class PurchaseEligibilityService
  Reason = Data.define(:kind, :record)

  class Result
    attr_reader :errors, :reasons

    def initialize(errors, reasons = [])
      @errors  = errors
      @reasons = reasons
    end

    def eligible?
      @errors.empty?
    end
  end

  def initialize(student:, item:)
    @student = student
    @item = item
    @errors = []
    @reasons = []
  end

  def call
    check_lives!
    check_rank!
    check_badges!
    check_limit!

    Result.new(@errors, @reasons)
  end

  private

  def check_limit!
    limit = @item.purchase_limit
    return if limit.nil?
    return if @student.students_items.where(item_id: @item.id).count < limit

    @errors << I18n.t('shop.errors.limit_reached', limit: limit)
    @reasons << Reason.new(:limit, nil)
  end

  def check_lives!
    return unless @student.lives == 0 && !@item.can_buy_at_0_lives

    @errors << I18n.t('shop.errors.no_lives')
    @reasons << Reason.new(:lives, nil)
  end

  def check_rank!
    return unless @item.unlock_rank.present?

    return unless @student.rank.nil? || @student.total_currency < @item.unlock_rank.required_currency_value

    @errors << I18n.t('shop.errors.rank_required', rank: @item.unlock_rank.name)
    @reasons << Reason.new(:rank, @item.unlock_rank)
  end

  def check_badges!
    return if @item.unlock_badges.none?

    missing_badges = @item.unlock_badges - @student.badges

    return if missing_badges.none?

    badge_names = missing_badges.map(&:name).join(', ')
    @errors << I18n.t('shop.errors.badges_missing', badges: badge_names)
    # One reason per badge, unlike the single error above: a card lists them as
    # separate lines and the seal names only the first.
    missing_badges.sort_by { |badge| badge.name.to_s }
                  .each { |badge| @reasons << Reason.new(:badge, badge) }
  end
end
