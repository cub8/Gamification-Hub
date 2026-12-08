# frozen_string_literal: true

DESCRIPTION = <<~DESC
  Przykładowa grupa z neutralnym zestawem rang, odznak, przedmiotów i szablonem arkusza ocen.
  Zbieraj punkty za aktywność na zajęciach, awansuj na kolejne rangi i wydawaj je w sklepie grupy.
DESC

user = User.find_by # find your user in production

story_group = StoryGroup.create!(
  owner:         user,
  name:          'Przykładowa grupa',
  description:   DESCRIPTION,
  currency_name: 'Punktów',
  default_lives: 3,
)

StarterPackBuilder.new(story_group: story_group, pack: 'neutral', classes: StarterPack::DEFAULT_CLASSES).call
