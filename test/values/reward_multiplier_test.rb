# frozen_string_literal: true

require 'test_helper'

class RewardMultiplierTest < ActiveSupport::TestCase
  CASES = JSON.parse(Rails.root.join('test/fixtures/files/reward_multiplier_cases.json').read)

  CASES.each do |example|
    test "reward #{example['reward']} at #{example['multiplier']}x pays #{example['points']}" do
      multiplier = BigDecimal(example['multiplier'])

      assert_equal example['points'], RewardMultiplier.points(example['reward'], multiplier)
      assert_equal example['blocked'], RewardMultiplier.blocked?(example['reward'], multiplier)
    end
  end

  test 'allows exactly 0.5 and 1 to 9' do
    assert_equal [0.5, 1, 2, 3, 4, 5, 6, 7, 8, 9], RewardMultiplier::ALLOWED.map(&:to_f)
    assert_equal 1, RewardMultiplier::DEFAULT
  end

  test 'parse accepts only the allowed values' do
    assert_equal BigDecimal('0.5'), RewardMultiplier.parse('0.5')
    assert_equal BigDecimal(3), RewardMultiplier.parse('3')
    assert_equal BigDecimal(9), RewardMultiplier.parse(9)

    ['10', '1.5', '0', '-1', '', 'abc', 'NaN', nil].each do |raw|
      assert_nil RewardMultiplier.parse(raw), "expected #{raw.inspect} to be rejected"
    end
  end

  test 'a multiplier above 1x is never blocked' do
    above_one = RewardMultiplier::ALLOWED.select { |value| value > 1 }

    above_one.each { |multiplier| assert_not RewardMultiplier.blocked?(1, multiplier) }
  end

  test '0.5x is blocked exactly for the rewards it does not change' do
    blocked = (1..10).select { |reward| RewardMultiplier.blocked?(reward, BigDecimal('0.5')) }

    assert_equal [1], blocked
  end

  test 'rounds each field on its own, not the sum' do
    half = BigDecimal('0.5')

    assert_equal 4, RewardMultiplier.points(3, half) + RewardMultiplier.points(3, half)
  end
end
