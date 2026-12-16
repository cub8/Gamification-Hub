# frozen_string_literal: true

class CreateGroupSectionsAndMaterials < ActiveRecord::Migration[8.1]
  def change
    create_table :group_sections do |t|
      t.references :story_group, null: false, foreign_key: true
      t.string :heading
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    create_table :group_materials do |t|
      t.references :group_section, null: false, foreign_key: true

      t.timestamps
    end
  end
end
