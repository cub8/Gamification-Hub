# frozen_string_literal: true

class GroupMaterialDownloadsController < ApplicationController
  include StoryGroupAuthorization
  include ActiveStorage::Streaming

  before_action :set_story_group
  before_action :authorize_story_group_read!

  def show
    material = @story_group.group_materials.find(params.expect(:group_material_id))

    send_blob_stream material.file, disposition: :attachment
  end

  private

  def set_story_group
    @story_group = StoryGroup.find(params.expect(:story_group_id))
  end
end
