# frozen_string_literal: true

require 'test_helper'

module Csv
  class ItemsImportTest < ActiveSupport::TestCase
    setup do
      @ranks = [RanksImport::Row.new(index: 0, name: 'Złoto', threshold: '500', discount: '10', icon_glyph: nil)]
      @badges = [
        BadgesImport::Row.new(index: 0, name: 'Zuch', didactic_description: '', story_description: nil,
                              discount: '5', icon_glyph: nil,),
        BadgesImport::Row.new(index: 1, name: 'Asceta', didactic_description: '', story_description: nil,
                              discount: '5', icon_glyph: nil,),
      ]
    end

    test 'resolves rank and badge labels to indexes among the already-parsed rows' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,tak,shield,Złoto (500),Złoto (500),Zuch,Zuch;Asceta,
      CSV

      row = ItemsImport.new(file: file, ranks: @ranks, badges: @badges).call.first

      assert_equal 'Tarcza', row.name
      assert_equal '42', row.price
      assert_equal true, row.can_buy_at_0_lives
      assert_equal 0, row.unlock_rank
      assert_equal 0, row.min_rank_for_discount
      assert_equal [0], row.unlock_badges
      assert_equal [0, 1], row.discount_badges
    end

    HEADER = 'nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,' \
             'ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki'

    test 'reads the purchase limit column' do
      file = StringIO.new("#{HEADER},limit_zakupów\nTarcza,Opis,,42,nie,shield,,,,,3\n")

      importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)

      assert_equal 3, importer.call.first.purchase_limit
      assert_empty importer.warnings
    end

    test 'also accepts the English purchase limit header' do
      file = StringIO.new("name,didactic_description,price,purchase_limit\nShield,Desc,42,2\n")

      assert_equal 2, ItemsImport.new(file: file).call.first.purchase_limit
    end

    test 'a file without the limit column is rejected, naming the missing column' do
      file = StringIO.new("#{HEADER}\nTarcza,Opis,,42,nie,shield,,,,\n")

      error = assert_raises(Csv::MissingColumn) { ItemsImport.new(file: file, ranks: @ranks, badges: @badges).call }

      assert_equal 'limit_zakupów', error.column
      assert_kind_of Csv::MalformedFile, error
    end

    test 'an English file without the limit column is rejected too' do
      file = StringIO.new("name,didactic_description,price\nShield,Desc,42\n")

      assert_raises(Csv::MissingColumn) { ItemsImport.new(file: file).call }
    end

    test 'an empty file is not reported as a missing column' do
      assert_empty ItemsImport.new(file: StringIO.new('')).call
    end

    test 'a blank limit cell means no limit and raises no warning' do
      file = StringIO.new("#{HEADER},limit_zakupów\nTarcza,Opis,,42,nie,shield,,,,,\n")

      importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)

      assert_nil importer.call.first.purchase_limit
      assert_empty importer.warnings
    end

    test 'an unusable limit is skipped with a warning instead of failing the import' do
      ['abc', '0', '-1', '2.5', '1001', '99999999999999'].each do |bad|
        file = StringIO.new("#{HEADER},limit_zakupów\nTarcza,Opis,,42,nie,shield,,,,,#{bad}\n")

        importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)
        row = importer.call.first

        assert_nil row.purchase_limit, "limit #{bad.inspect} should be dropped"
        assert_equal 1, importer.warnings.size, "limit #{bad.inspect} should warn"
        assert_includes importer.warnings.first, 'Tarcza'
      end
    end

    test 'a limit with surrounding spaces is accepted' do
      file = StringIO.new("#{HEADER},limit_zakupów\nTarcza,Opis,,42,nie,shield,,,,, 4 \n")

      assert_equal 4, ItemsImport.new(file: file, ranks: @ranks, badges: @badges).call.first.purchase_limit
    end

    test 'also accepts English column headers and the "yes" boolean, regardless of the current locale' do
      file = StringIO.new(<<~CSV)
        name,didactic_description,story_description,price,can_buy_at_0_lives,icon,unlock_rank,min_rank_for_discount,unlock_badges,discount_badges,purchase_limit
        Shield,Desc,,42,yes,shield,Złoto (500),Złoto (500),Zuch,Zuch;Asceta,
      CSV

      row = ItemsImport.new(file: file, ranks: @ranks, badges: @badges).call.first

      assert_equal 'Shield', row.name
      assert_equal '42', row.price
      assert_equal true, row.can_buy_at_0_lives
      assert_equal 0, row.unlock_rank
    end

    test 'blank rank/badge columns and "nie" boolean parse to empty/false' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Zwykły,Opis,,10,nie,shield,,,,,
      CSV

      row = ItemsImport.new(file: file, ranks: @ranks, badges: @badges).call.first

      assert_equal false, row.can_buy_at_0_lives
      assert_nil row.unlock_rank
      assert_nil row.min_rank_for_discount
      assert_empty row.unlock_badges
      assert_empty row.discount_badges
    end

    test 'skips a rank label not among the parsed ranks, leaving it blank, and records a warning' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,nie,shield,Srebro (200),,,,
      CSV

      importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)
      row = importer.call.first

      assert_nil row.unlock_rank
      assert_equal 1, importer.warnings.size
    end

    test 'skips a rank label in an unrecognized format, leaving it blank, and records a warning' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,nie,shield,Srebro,,,,
      CSV

      importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)
      row = importer.call.first

      assert_nil row.unlock_rank
      assert_equal 1, importer.warnings.size
    end

    test 'skips a badge name not among the parsed badges, leaving it out, and records a warning' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,nie,shield,,,Nieznana,,
      CSV

      importer = ItemsImport.new(file: file, ranks: @ranks, badges: @badges)
      row = importer.call.first

      assert_empty row.unlock_badges
      assert_equal 1, importer.warnings.size
    end

    test 'raises Csv::MalformedFile for content that is not valid CSV' do
      file = StringIO.new(%("unterminated quote,next))

      assert_raises(Csv::MalformedFile) { ItemsImport.new(file: file).call }
    end

    test 'falls back to a default glyph for a blank icon cell' do
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Zwykły,Opis,,10,nie,,,,,,
      CSV

      row = ItemsImport.new(file: file).call.first

      assert_equal Glyphs::ITEM.first, row.icon_glyph
    end

    test 'resolves a rank/badge reference against the story group when not present in this batch' do
      story_group = FactoryBot.create(:story_group)
      rank = FactoryBot.create(:rank, story_group: story_group, name: 'Adept',
                                      required_currency_value: 40,)
      badge = FactoryBot.create(:badge, story_group: story_group, name: 'Zuch')
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,nie,shield,Adept (40),,Zuch,,
      CSV

      row = ItemsImport.new(file: file, story_group: story_group).call.first

      assert_equal rank, row.unlock_rank
      assert_equal [badge], row.unlock_badges
    end

    test 'still skips the reference, with a warning, when absent from both the batch and the story group' do
      story_group = FactoryBot.create(:story_group)
      file = StringIO.new(<<~CSV)
        nazwa,opis_dydaktyczny,opis_fabularny,cena,można_kupić_przy_0_życiach,ikona,ranga_odblokowująca,ranga_minimalna_dla_zniżki,odznaki_odblokowujące,odznaki_dla_zniżki,limit_zakupów
        Tarcza,Opis,,42,nie,shield,Widmo (999),,,,
      CSV

      importer = ItemsImport.new(file: file, story_group: story_group)
      row = importer.call.first

      assert_nil row.unlock_rank
      assert_equal 1, importer.warnings.size
    end
  end
end
