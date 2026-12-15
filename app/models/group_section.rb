# frozen_string_literal: true

class GroupSection < ApplicationRecord
  HEADING_LIMIT = 100

  belongs_to :story_group

  has_many :materials, -> { newest_first }, class_name: 'GroupMaterial', dependent: :destroy

  validates :heading, length: { maximum: HEADING_LIMIT }

  scope :in_order, -> { order(:position, :id) }

  def display_heading = heading.presence || I18n.t('group_sections.default_heading')
end
