# frozen_string_literal: true

module Csv
  class MissingColumn < MalformedFile
    attr_reader :column

    def initialize(column)
      @column = column
      super("Missing CSV column: #{column}")
    end
  end
end
