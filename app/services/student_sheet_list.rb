# frozen_string_literal: true

class StudentSheetList
  Category = Data.define(:record, :award) do
    def description = record.didactic_description
    def story       = record.story_description.presence
    def reward      = record.reward.to_i
    def earned?     = !award.nil?
    def points      = award&.points || reward
    def multiplier  = award&.reward_multiplier || RewardMultiplier::DEFAULT
    def multiplied? = earned? && award.multiplied?
    def base_reward = award&.base_reward || reward
  end

  Sheet = Data.define(:record, :categories) do
    def id         = record.id
    def name       = record.name
    def max_reward = categories.sum(&:reward)
    def earned     = categories.select(&:earned?).sum(&:points)
    def complete?  = categories.all?(&:earned?)
  end

  attr_reader :story_group, :membership

  def initialize(story_group:, membership:)
    @story_group = story_group
    @membership  = membership
  end

  def sheets
    @sheets ||= sheet_records.filter_map do |record|
      categories = record.activity_group_categories.reject(&:hidden?).map do |category|
        Category.new(record: category, award: awards[category.id])
      end

      Sheet.new(record: record, categories: categories) if categories.any?
    end
  end

  def any? = sheets.any?

  private

  def sheet_records
    @sheet_records ||= story_group.activity_groups.kept.newest_first.includes(:activity_group_categories).to_a
  end

  def awards
    @awards ||= membership.students_activity_group_categories.index_by(&:activity_group_category_id)
  end
end
