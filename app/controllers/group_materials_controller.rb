# frozen_string_literal: true

class GroupMaterialsController < ApplicationController
  include StoryGroupAuthorization

  before_action :set_story_group
  before_action :authorize_story_group_read!,   only: :index
  before_action :authorize_story_group_manage!, except: :index
  before_action :set_presentation
  before_action :set_return_to
  before_action :set_material, only: %i[destroy confirm_destroy]

  def index
    @manage   = policy(@story_group).update?
    @sections = @story_group.group_sections.includes(materials: { file_attachment: :blob }).to_a
    @sections = @sections.select { |section| section.materials.any? } unless @manage
  end

  def new
    @material = GroupMaterial.new(group_section_id: requested_section_id)
  end

  def confirm_destroy; end

  def create
    @material = requested_section.materials.new(material_params)

    if @material.save
      redirect_outside_turbo_frame return_path, notice: t('group_materials.flash.created', name: @material.name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    name = @material.name
    @material.destroy

    redirect_outside_turbo_frame return_path, notice: t('group_materials.flash.destroyed', name: name)
  end

  private

  def set_story_group
    @story_group = StoryGroup.find(params.expect(:story_group_id))
  end

  def set_material
    @material = @story_group.group_materials.find(params.expect(:id))
  end

  def set_presentation
    @in_modal = turbo_frame_request_id == 'modal'
  end

  def set_return_to
    @return_to = 'index' if params[:return_to] == 'index'
  end

  def return_path
    return story_group_group_materials_path(@story_group) if @return_to

    story_group_path(@story_group)
  end

  def requested_section_id
    params[:group_section_id].presence || params.dig(:group_material, :group_section_id).presence
  end

  def requested_section
    section_id = requested_section_id
    return @story_group.group_sections.find(section_id) if section_id

    @story_group.default_material_section
  end

  def material_params
    file = params.dig(:group_material, :file)

    file.is_a?(ActionDispatch::Http::UploadedFile) ? { file: file } : {}
  end
end
