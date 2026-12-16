# frozen_string_literal: true

# One-off: gives every award made before reward multipliers existed its snapshot (base_reward, points,
# reward_multiplier = 1). Step 2 of the rollout in docs/sheet-multipliers.md, between the
# AddRewardMultiplierColumns and FinalizeRewardMultiplierColumns migrations.
#
#   bin/rails runner script/backfill_reward_multipliers.rb              # dry run: report only, nothing written
#   APPLY=1 bin/rails runner script/backfill_reward_multipliers.rb      # writes
#
# or from `bin/rails console`: load 'script/backfill_reward_multipliers.rb' (ENV['APPLY'] = '1' to write).
#
# The points an old award paid are the amount of its reward transaction, never the column's current reward:
# a sheet's reward can be edited after awarding. Nothing is guessed: when any award has no single matching
# transaction, it prints the ids and writes nothing at all. Transactions and balances are never touched.
# Safe to run again: it only picks awards with points IS NULL.

apply = ENV['APPLY'] == '1'

match = <<~SQL.squish
  ct.student_id = students_activity_group_categories.student_id
  AND ct.transactionable_type = 'ActivityGroupCategory'
  AND ct.transactionable_id = students_activity_group_categories.activity_group_category_id
  AND ct.kind = #{CurrencyTransaction.kinds['reward']}
SQL

# [award id, number of matching transactions, amount of the lowest one, current reward of the column]
# Uncached: a second run in the same console session must see what the first one wrote.
rows = StudentsActivityGroupCategory.uncached do
  StudentsActivityGroupCategory
    .where(points: nil)
    .joins('INNER JOIN activity_group_categories agc ' \
           'ON agc.id = students_activity_group_categories.activity_group_category_id')
    .joins("LEFT JOIN currency_transactions ct ON #{match}")
    .group('students_activity_group_categories.id', 'agc.reward')
    .order('students_activity_group_categories.id')
    .pluck(Arel.sql('students_activity_group_categories.id'), Arel.sql('COUNT(ct.id)'),
           Arel.sql('MIN(ct.amount)'), Arel.sql('agc.reward'),)
end

without_transaction = rows.filter_map { |id, count, *| id if count.zero? }
with_several        = rows.filter_map { |id, count, *| id if count > 1 }
below_one           = rows.filter_map { |id, count, amount, _| id if count == 1 && amount < 1 }
edited              = rows.count { |_, count, amount, reward| count == 1 && amount != reward }

puts "#{rows.size} award(s) without a snapshot; #{edited} paid an amount that differs from the column's reward now"

problems = {
  'no transaction'       => without_transaction,
  'several transactions' => with_several,
  'amount below 1'       => below_one,
}.reject { |_, ids| ids.empty? }

if problems.any?
  problems.each { |reason, ids| puts "#{reason}: #{ids.size} award(s), ids #{ids.first(50).inspect}" }
  abort 'STOPPED, nothing was written.'
end

if apply
  updated = ActiveRecord::Base.transaction do
    rows.map(&:first).each_slice(1000).sum do |ids|
      sql = ActiveRecord::Base.sanitize_sql_array([<<~SQL.squish, ids])
        UPDATE students_activity_group_categories
        SET base_reward = ct.amount, points = ct.amount, reward_multiplier = 1
        FROM currency_transactions ct
        WHERE students_activity_group_categories.id IN (?)
          AND students_activity_group_categories.points IS NULL
          AND #{match}
      SQL

      ActiveRecord::Base.connection.exec_update(sql, 'backfill_reward_multipliers')
    end
  end

  puts "Updated #{updated} row(s)."
else
  puts 'DRY RUN. Run again with APPLY=1 to write.'
end
