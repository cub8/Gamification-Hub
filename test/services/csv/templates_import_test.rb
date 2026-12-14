# frozen_string_literal: true

require 'test_helper'

module Csv
  class TemplatesImportTest < ActiveSupport::TestCase
    test 'groups rows by nr_szablonu into separate templates, ordered by pozycja' do
      file = StringIO.new(<<~CSV)
        nr_szablonu,szablon,pozycja,opis_dydaktyczny,opis_fabularny,nagroda
        1,Laboratoria,1,Zadanie,,10
        1,Laboratoria,0,Obecność,,5
        2,Wykłady,0,Quiz,,3
      CSV

      templates = TemplatesImport.new(file: file).call

      assert_equal 2, templates.size

      first = templates[0]
      assert_equal 'Laboratoria', first.name
      assert_equal %w[Obecność Zadanie], first.categories.map(&:didactic_description)

      second = templates[1]
      assert_equal 'Wykłady', second.name
      assert_equal ['Quiz'], second.categories.map(&:didactic_description)
    end

    test 'a template with a single blank category row parses as zero categories' do
      file = StringIO.new(<<~CSV)
        nr_szablonu,szablon,pozycja,opis_dydaktyczny,opis_fabularny,nagroda
        1,Pusty,,,,
      CSV

      template = TemplatesImport.new(file: file).call.first

      assert_equal 'Pusty', template.name
      assert_empty template.categories
    end

    test 'raises Csv::MalformedFile for content that is not valid CSV' do
      file = StringIO.new(%("unterminated quote,next))

      assert_raises(Csv::MalformedFile) { TemplatesImport.new(file: file).call }
    end

    test 'reads the tag, taking the first filled value of the template rows' do
      file = StringIO.new(<<~CSV)
        nr_szablonu,szablon,pozycja,opis_dydaktyczny,opis_fabularny,nagroda,tag
        1,Laboratoria,0,Obecność,,5,
        1,Laboratoria,1,Zadanie,,10,  Big   labs
        2,Wykłady,0,Quiz,,3,
      CSV

      importer = TemplatesImport.new(file: file)
      first, second = importer.call

      assert_equal 'Big labs', first.tag
      assert_nil second.tag
      assert_empty importer.warnings
    end

    test 'a file without the tag column still imports, with no tags' do
      file = StringIO.new(<<~CSV)
        nr_szablonu,szablon,pozycja,opis_dydaktyczny,opis_fabularny,nagroda
        1,Laboratoria,0,Obecność,,5
      CSV

      importer = TemplatesImport.new(file: file)

      assert_nil importer.call.first.tag
      assert_empty importer.warnings
    end

    test 'understands the English column name' do
      file = StringIO.new(<<~CSV)
        template_number,template,position,didactic_description,story_description,reward,tag
        1,Labs,0,Attendance,,5,Practice
      CSV

      assert_equal 'Practice', TemplatesImport.new(file: file).call.first.tag
    end

    test 'skips a tag that is too long and warns about it' do
      long_tag = 'a' * (SheetTaggable::MAX_TAG_LENGTH + 1)
      file = StringIO.new(<<~CSV)
        nr_szablonu,szablon,pozycja,opis_dydaktyczny,opis_fabularny,nagroda,tag
        1,Laboratoria,0,Obecność,,5,#{long_tag}
      CSV

      importer = TemplatesImport.new(file: file)
      template = importer.call.first

      assert_nil template.tag
      assert_equal 1, importer.warnings.size
      assert_equal 'Obecność', template.categories.first.didactic_description
    end
  end
end
