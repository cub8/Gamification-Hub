# frozen_string_literal: true

module Seeds
  class StoryGroups < Base
    GROUP_NAME = 'Przykładowa grupa'

    DESCRIPTION = <<~DESC
      Przykładowa grupa z neutralnym zestawem rang, odznak, przedmiotów i szablonem arkusza ocen.
      Zbieraj punkty za aktywność na zajęciach, awansuj na kolejne rangi i wydawaj je w sklepie grupy.
    DESC

    def call
      log_start 'story group'
      build_story_group
      log_finish 'story group'
    end

    private

    def build_story_group
      return if StoryGroup.exists?(name: GROUP_NAME)

      owner = User.find_by!(email: 'tomasz.nowakowski@example.com')
      teachers = [
        User.find_by!(email: 'barbara.kowalczyk@example.com'),
        User.find_by!(email: 'andrzej.wozniak@example.com'),
      ]
      students = User.where(role: :student).first(15) + [User.where(role: :teacher).last!]

      story_group = FactoryBot.create(
        :story_group,
        owner:         owner,
        name:          GROUP_NAME,
        description:   DESCRIPTION,
        currency_name: 'Punkty',
        default_lives: 3,
      )

      story_group.teachers << teachers
      story_group.students << students

      StarterPackBuilder.new(story_group: story_group, pack: 'neutral',
                             classes: StarterPack::DEFAULT_CLASSES,).call
    end
  end
end
