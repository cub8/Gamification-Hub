# frozen_string_literal: true

# Nullable with no default: Postgres adds such a column without rewriting the
# table, and NULL keeps meaning "no limit" for every existing item.
class AddPurchaseLimitToItems < ActiveRecord::Migration[8.1]
  def change
    add_column :items, :purchase_limit, :integer
  end
end
