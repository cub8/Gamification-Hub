# frozen_string_literal: true

module RequirementPhrasing
  Requirement = Data.define(:kind, :name) do
    def rank?  = kind == :rank
    def badge? = kind == :badge
    def lives? = kind == :lives
    def limit? = kind == :limit
  end

  LIVES = Requirement.new(:lives, nil).freeze
  LIMIT = Requirement.new(:limit, nil).freeze

  def seal_label_for(requirement)
    return if requirement.nil?
    return I18n.t('items.labels.seal_lives') if requirement.lives?
    return I18n.t('items.labels.seal_limit') if requirement.limit?

    key = requirement.rank? ? 'items.labels.seal_rank' : 'items.labels.seal_badge'
    I18n.t(key, name: requirement.name)
  end

  # [lead, name] pairs; the view sets the name in bold after the lead.
  def requirement_lines_for(requirements)
    requirements.map do |requirement|
      case requirement.kind
      when :rank  then [I18n.t('items.labels.requires_rank'),  requirement.name]
      when :badge then [I18n.t('items.labels.requires_badge'), requirement.name]
      when :limit then [I18n.t('items.labels.requires_limit'), nil]
      else             [I18n.t('items.labels.requires_life'),  nil]
      end
    end
  end
end
