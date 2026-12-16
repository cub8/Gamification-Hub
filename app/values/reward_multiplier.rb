# frozen_string_literal: true

# What a reward multiplier does to a column's reward. The server's twin of
# app/javascript/utils/reward_multiplier.ts: both read test/fixtures/files/reward_multiplier_cases.json.
#
#   points  = ceil(reward × multiplier)
#   blocked = a multiplier below 1× that pays what 1× pays (today: 0.5× on a reward of +1).
#             The rule is general, not "reward == 1", because rewards are set per sheet.
module RewardMultiplier
  ALLOWED = %w[0.5 1 2 3 4 5 6 7 8 9]
            .map { |value| BigDecimal(value) }
            .freeze
  DEFAULT = BigDecimal(1)

  class << self
    # "0.5" -> 0.5, "3" -> 3; nil for anything off the list, so a bad value never reaches the database.
    def parse(raw)
      value = BigDecimal(raw.to_s, exception: false)

      value if value && ALLOWED.include?(value)
    end

    def points(reward, multiplier)
      (BigDecimal(reward) * multiplier).ceil
    end

    def blocked?(reward, multiplier)
      multiplier < DEFAULT && points(reward, multiplier) == points(reward, DEFAULT)
    end
  end
end
