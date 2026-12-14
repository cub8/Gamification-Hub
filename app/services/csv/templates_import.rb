# frozen_string_literal: true

module Csv
  class TemplatesImport
    include ParsesRows

    CSV_SCOPE = 'activity_group_templates'

    Template = Data.define(:index, :name, :categories, :tag) do
      def initialize(tag: nil, **rest)
        super
      end
    end
    Category = Data.define(:index, :didactic_description, :story_description, :reward)

    attr_reader :warnings

    def initialize(file:)
      @file = file
      @warnings = []
    end

    def call
      grouped.each_with_index.map { |(_number, rows), index| template_for(rows, index) }
    rescue ::CSV::MalformedCSVError
      raise Csv::MalformedFile
    end

    private

    def grouped
      rows.group_by { |row| column(row, :number).to_i }
          .sort.to_h
    end

    def template_for(rows, index)
      sorted = rows.sort_by { |row| column(row, :position).to_i }

      name = column(sorted.first, :name)

      Template.new(index: index, name: name, categories: categories_for(sorted), tag: tag_for(sorted, name))
    end

    def tag_for(rows, template_name)
      tags = rows.filter_map { |row| column(row, :tag).to_s.squish.presence }
      tag = tags.first
      return tag if tag.nil? || tag.length <= SheetTaggable::MAX_TAG_LENGTH

      warnings << I18n.t('shared.csv_import.template_tag_too_long',
                         tag: tag, name: template_name, max: SheetTaggable::MAX_TAG_LENGTH,)
      nil
    end

    def categories_for(rows)
      rows.each_with_index.filter_map { |row, index| category_for(row, index) }
    end

    def category_for(row, index)
      didactic_description = column(row, :didactic_description)
      reward = column(row, :reward)
      return if didactic_description.blank? && reward.blank?

      Category.new(
        index:                index,
        didactic_description: didactic_description,
        story_description:    column(row, :story_description).presence,
        reward:               reward,
      )
    end
  end
end
