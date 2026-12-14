# frozen_string_literal: true

module SheetTaggable
  extend ActiveSupport::Concern

  MAX_TAG_LENGTH = 40

  included do
    before_validation :normalize_tag

    validates :tag, length: { maximum: MAX_TAG_LENGTH }
  end

  private

  def normalize_tag
    cleaned = tag.to_s.squish.presence
    self.tag = cleaned && canonical_tag(cleaned)
  end

  def canonical_tag(cleaned)
    story_group&.sheet_tags&.find { |existing| existing.casecmp?(cleaned) } || cleaned
  end
end
