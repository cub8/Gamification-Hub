# frozen_string_literal: true

module InstructionsHelper
  # Guide text comes from our own locale files and may bold a UI label or
  # link to another guide.
  def gh_guide_text(text)
    sanitize(text, tags: %w[b a], attributes: %w[href])
  end
end
