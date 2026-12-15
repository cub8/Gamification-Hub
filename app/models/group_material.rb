# frozen_string_literal: true

class GroupMaterial < ApplicationRecord
  MAX_FILE_SIZE = 20.megabytes
  LATEST_COUNT  = 3

  ICON_EXTENSIONS = {
    'fa-file-pdf'        => %w[pdf],
    'fa-file-word'       => %w[doc docx odt],
    'fa-file-excel'      => %w[xls xlsx ods csv],
    'fa-file-powerpoint' => %w[ppt pptx odp],
    'fa-file-zipper'     => %w[zip],
    'fa-file-image'      => %w[png jpg jpeg gif],
    'fa-file-lines'      => %w[txt],
  }.freeze

  ICONS = ICON_EXTENSIONS
          .invert
          .flat_map { |extensions, icon| extensions.product([icon]) }
          .to_h
          .freeze

  ACCEPTED_EXTENSIONS = ICONS.keys.freeze

  ACCEPTED_CONTENT_TYPES = %w[
    application/pdf
    application/msword
    application/vnd.openxmlformats-officedocument.wordprocessingml.document
    application/vnd.ms-excel
    application/vnd.openxmlformats-officedocument.spreadsheetml.sheet
    application/vnd.ms-powerpoint
    application/vnd.openxmlformats-officedocument.presentationml.presentation
    application/vnd.oasis.opendocument.text
    application/vnd.oasis.opendocument.spreadsheet
    application/vnd.oasis.opendocument.presentation
    application/x-ole-storage
    application/zip
    text/plain
    text/csv
    image/png
    image/jpeg
    image/gif
  ].freeze

  belongs_to :group_section

  has_one_attached :file

  validate :file_present
  validate :file_acceptable

  scope :newest_first, -> { order(id: :desc) }

  def name = file.filename.to_s

  def extension = File.extname(name).delete_prefix('.').downcase

  def icon = ICONS.fetch(extension, 'fa-file')

  private

  def file_present
    errors.add(:file, :blank) unless file.attached?
  end

  def file_acceptable
    return unless file.attached?

    errors.add(:file, :too_big, max: MAX_FILE_SIZE / 1.megabyte) if file.blob.byte_size > MAX_FILE_SIZE
    return if ACCEPTED_EXTENSIONS.include?(extension) && ACCEPTED_CONTENT_TYPES.include?(file.blob.content_type)

    errors.add(:file, :type)
  end
end
