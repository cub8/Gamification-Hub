# frozen_string_literal: true

FactoryBot.define do
  factory :group_material do
    association :group_section

    transient do
      filename { 'instruction.pdf' }
    end

    after(:build) do |material, evaluator|
      next if material.file.attached?

      material.file.attach(io: StringIO.new("%PDF-1.4\n%%EOF\n"), filename: evaluator.filename,
                           content_type: 'application/pdf',)
    end
  end
end
