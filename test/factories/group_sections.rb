# frozen_string_literal: true

FactoryBot.define do
  factory :group_section do
    association :story_group
    sequence(:position) { |n| n }
  end
end
