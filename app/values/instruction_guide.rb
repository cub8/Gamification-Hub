# frozen_string_literal: true

# The user guides behind InstructionsController. Their wording, including the
# YouTube ids of the videos, lives in config/locales/views/instructions.*.yml;
# this class only decides which guides exist and who sees which tab.
class InstructionGuide
  # Tab order. "login" explains signing in, so only guests get that tab.
  KEYS = %w[login student teacher course].freeze
  GUEST_ONLY = %w[login].freeze

  attr_reader :key

  class << self
    def find(key)
      new(key) if KEYS.include?(key.to_s)
    end

    # The guide a user lands on from the dashboard banner and the account menu.
    # Admins run groups too, so they get the teacher's guide.
    def default_for(user)
      return new('login') if user.nil?

      new(user.student? ? 'student' : 'teacher')
    end

    def tabs_for(user)
      keys = user ? KEYS - GUEST_ONLY : KEYS
      keys.map { |key| new(key) }
    end
  end

  def initialize(key)
    @key = key
  end

  def to_param = key

  def ==(other)
    other.is_a?(self.class) && other.key == key
  end

  def tab_label = I18n.t("instructions.guides.#{key}.tab")
  def title = I18n.t("instructions.guides.#{key}.title")
  def lead = I18n.t("instructions.guides.#{key}.lead")
  def sections = I18n.t("instructions.guides.#{key}.sections")
end
