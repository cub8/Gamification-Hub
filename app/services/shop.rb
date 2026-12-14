# frozen_string_literal: true

class Shop
  ZONES = %i[afford save sealed].freeze

  KIND_ORDER = { rank: 0, badge: 1, lives: 2, limit: 3 }.freeze

  Zone = Data.define(:key, :label, :offers)

  attr_reader :story_group, :student

  def initialize(story_group:, student:)
    @story_group = story_group
    @student     = student
  end

  def zones
    @zones ||= ZONES.filter_map do |key|
      found = offers.select { |offer| state_of(offer.item) == key }

      Zone.new(key: key, label: I18n.t("shop.zones.#{key}"), offers: found) if found.any?
    end
  end

  def any? = items.any?

  def size = items.size

  def affordable = offers.count { |offer| state_of(offer.item) == :afford }

  def balance = student.current_currency.to_i

  def total = student.total_currency.to_i

  def state_for(item) = state_of(item)

  def offer_for(item) = offers_by_item_id[item.id]

  def discount_badges
    return @discount_badges if defined?(@discount_badges)

    discounted = student.badges.select { |badge| badge.discount.to_i.positive? }
    @discount_badges = discounted.sort_by { |badge| badge.name.to_s }
  end

  private

  def offers
    @offers ||= items.map { |item| build_offer(item) }
  end

  def offers_by_item_id = @offers_by_item_id ||= offers.index_by { |offer| offer.item.id }

  def build_offer(item)
    discount = item.discount_info_for(student)
    price    = PriceCalculatorService.new(price: item.price, discount: discount).calculate

    ItemOffer.new(card:     ItemCard.new(item, ranks: ranks),
                  price:    price,
                  discount: discount,
                  unmet:    unmet_for(item),
                  student:  student,
                  bought:   bought_by_item_id.fetch(item.id, 0),)
  end

  def state_of(item)
    return :sealed if unmet_for(item).any?

    offers_by_item_id[item.id].price <= balance ? :afford : :save
  end

  def unmet_for(item)
    @unmet_for ||= {}
    @unmet_for[item.id] ||= eligibility_for(item).reasons
                                                 .sort_by { |reason| KIND_ORDER.fetch(reason.kind, 9) }
                                                 .map { |reason| requirement_for(reason) }
  end

  def requirement_for(reason)
    return RequirementPhrasing::LIVES if reason.kind == :lives
    return RequirementPhrasing::LIMIT if reason.kind == :limit

    RequirementPhrasing::Requirement.new(reason.kind, reason.record.name)
  end

  def eligibility_for(item)
    @eligibility_for ||= {}
    @eligibility_for[item.id] ||= PurchaseEligibilityService.new(student: student, item: item).call
  end

  def bought_by_item_id
    @bought_by_item_id ||= student.students_items.group(:item_id).count
  end

  def ranks
    @ranks ||= story_group.ranks.by_threshold.to_a
  end

  def items
    @items ||= story_group.items
                          .kept
                          .with_attached_icon
                          .includes(:unlock_rank, :min_rank_for_discount, :unlock_badges, :discount_badges)
                          .by_price
                          .to_a
  end
end
