# frozen_string_literal: true

category = ActivityGroupCategory.find_by!(didactic_description: command_options['description'])

category.update!(reward: command_options['reward'])
