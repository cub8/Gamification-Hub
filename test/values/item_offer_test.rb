# frozen_string_literal: true

require 'test_helper'

class ItemOfferTest < ActiveSupport::TestCase
  setup do
    @item = FactoryBot.create(:item, purchase_limit: 2)
    @card = ItemCard.new(@item)
  end

  test 'a shopper sees how much of the limit is used' do
    offer = ItemOffer.new(card: @card, bought: 1)

    assert_equal 'Kupiono 1/2', offer.limit_label
  end

  test 'the teacher preview shows the bare limit' do
    assert_equal 'Limit: 2', ItemOffer.preview(@card).limit_label
  end

  test 'no label without a limit' do
    @item.update!(purchase_limit: nil)

    assert_nil ItemOffer.new(card: @card, bought: 3).limit_label
  end
end
