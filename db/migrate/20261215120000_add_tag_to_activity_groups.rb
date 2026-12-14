# frozen_string_literal: true

class AddTagToActivityGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :activity_group_templates, :tag, :string
    add_column :activity_groups, :tag, :string
  end
end
